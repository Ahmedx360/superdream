package app.console;

import android.content.Context;
import android.net.ConnectivityManager;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.os.StatFs;

import net.i2p.crypto.eddsa.EdDSAEngine;
import net.i2p.crypto.eddsa.EdDSAPublicKey;
import net.i2p.crypto.eddsa.spec.EdDSANamedCurveTable;
import net.i2p.crypto.eddsa.spec.EdDSAPublicKeySpec;
import org.brotli.dec.BrotliInputStream;
import org.json.JSONArray;
import org.json.JSONObject;

import java.io.BufferedInputStream;
import java.io.BufferedOutputStream;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.DataInputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.concurrent.TimeUnit;

/**
 * Android counterpart of ios/Console/PackDownload.swift.
 *
 * The catalog is authenticated with the publisher's Ed25519 key before any
 * release metadata is trusted. Every downloaded part is SHA-256 checked,
 * transfer frames are expanded with strict length limits, and the completed
 * archive is independently checked by EnhancedPackStore before activation.
 */
final class GraphicsPackUpdater {
    private static final String RELEASES = "https://github.com/achimala/superdream/releases/";
    private static final String CATALOG = RELEASES + "download/graphics/packs.json";
    private static final byte[] PUBLISHER_KEY = android.util.Base64.decode(
        "wfqyA51vOWW5LnkB0OGNvDVgFoyLHmTCBrcvsbt3gk0=", android.util.Base64.DEFAULT);
    private static final long MAX_CATALOG = 256L << 10;
    private static final long MAX_PART = 2_147_483_647L;
    private static final long MAX_ARCHIVE = 8_589_934_592L;
    private static final int FRAME = 4 << 20;
    private static final long SAFETY_SPACE = 64L << 20;
    private static final String[] REDIRECT_HOSTS = {
        "github.com", "release-assets.githubusercontent.com", "objects.githubusercontent.com"
    };

    interface Listener {
        void onProgress(long transferred, long total, String currentPart);
    }

    static final class Outcome {
        final boolean installed;
        final String message;
        Outcome(boolean installed, String message) {
            this.installed = installed;
            this.message = message;
        }
    }

    private static final class Part {
        final String url, sha256;
        final long bytes, decodedBytes;
        Part(String url, String sha256, long bytes, long decodedBytes) {
            this.url = url;
            this.sha256 = sha256;
            this.bytes = bytes;
            this.decodedBytes = decodedBytes;
        }
    }

    private static final class Release {
        final String generation, sha256;
        final long bytes;
        final int graphicsVersion;
        final JSONObject rights;
        final List<Part> parts;
        Release(String generation, String sha256, long bytes, int graphicsVersion,
                JSONObject rights, List<Part> parts) {
            this.generation = generation;
            this.sha256 = sha256;
            this.bytes = bytes;
            this.graphicsVersion = graphicsVersion;
            this.rights = rights;
            this.parts = parts;
        }
    }

    private GraphicsPackUpdater() {}

    static boolean isUnmeteredWifi(Context context) {
        try {
            ConnectivityManager manager =
                (ConnectivityManager) context.getSystemService(Context.CONNECTIVITY_SERVICE);
            if (manager == null) return false;
            Network active = manager.getActiveNetwork();
            if (active == null) return false;
            NetworkCapabilities caps = manager.getNetworkCapabilities(active);
            return caps != null
                && caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)
                && caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
                && caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED);
        } catch (SecurityException e) {
            return false;
        }
    }

    static Outcome checkAndInstall(Context context, File appFiles, String revision,
                                   boolean automatic, Listener listener) throws Exception {
        if (!revision.matches("[0-9a-f]{40}")) throw new IOException("Invalid game revision.");
        if (automatic && !isUnmeteredWifi(context)) {
            return new Outcome(false, "Automatic graphics downloads only run on unmetered Wi-Fi.");
        }

        byte[] catalogBytes = fetchSmall(context, new URL(CATALOG), (int) MAX_CATALOG, false, automatic);
        byte[] signature = fetchSmall(context, new URL(CATALOG + ".sig"), 64, true, automatic);
        verifyCatalog(catalogBytes, signature);

        JSONObject catalog = new JSONObject(new String(catalogBytes, "UTF-8"));
        int catalogVersion = catalog.optInt("version", -1);
        if (catalogVersion != 1 && catalogVersion != 2) {
            throw new IOException("The graphics catalog needs a newer Android app.");
        }
        JSONObject packs = catalog.optJSONObject("packs");
        JSONObject entry = packs == null ? null : packs.optJSONObject(revision);
        if (entry == null) return new Outcome(false, "No official 3D graphics pack is published for this game.");

        Release release = parseRelease(context, entry, catalogVersion);
        String activeGeneration = EnhancedPackStore.activeGeneration(appFiles, revision);
        int activeVersion = EnhancedPackStore.activeVersion(appFiles, revision);
        if (release.generation.equals(activeGeneration)) {
            EnhancedPackStore.setActiveVersion(appFiles, revision, release.graphicsVersion);
            return new Outcome(false, "The installed 3D graphics pack is already current.");
        }
        if (activeGeneration != null && release.graphicsVersion <= activeVersion) {
            return new Outcome(false, "The installed graphics pack is not older than the published pack.");
        }

        long maxPart = 0;
        long transferTotal = 0;
        for (Part part : release.parts) {
            maxPart = Math.max(maxPart, part.bytes);
            transferTotal = safeAdd(transferTotal, part.bytes);
        }
        long needed = safeAdd(safeAdd(release.bytes, maxPart), SAFETY_SPACE);
        StatFs storage = new StatFs(appFiles.getAbsolutePath());
        if (storage.getAvailableBytes() < needed) {
            throw new IOException("Not enough free storage for the graphics download and safe installation.");
        }

        File tempRoot = new File(appFiles, "GraphicsDownloads");
        if (!tempRoot.isDirectory() && !tempRoot.mkdirs()) {
            throw new IOException("Couldn't create temporary graphics storage.");
        }
        File work = new File(tempRoot, ".install-" + Long.toHexString(System.nanoTime()));
        if (!work.mkdir()) throw new IOException("Couldn't create a temporary download folder.");
        File archive = new File(work, "graphics.prismpack");
        boolean installed = false;
        try {
            MessageDigest archiveHash = sha256();
            long offset = 0;
            try (FileOutputStream raw = new FileOutputStream(archive);
                 BufferedOutputStream output = new BufferedOutputStream(raw, 1 << 16)) {
                for (int i = 0; i < release.parts.size(); i++) {
                    if (automatic && !isUnmeteredWifi(context)) {
                        throw new IOException("Wi-Fi disconnected or became metered. The old graphics pack was kept.");
                    }
                    Part part = release.parts.get(i);
                    File transfer = new File(work, "part-" + i);
                    downloadWithRetry(context, part, transfer, automatic, offset, transferTotal, listener);
                    if (catalogVersion == 1) {
                        appendLiteral(transfer, output, archiveHash);
                    } else {
                        expandTransferPart(transfer, part, output, archiveHash);
                    }
                    offset += part.bytes;
                    if (!transfer.delete()) transfer.deleteOnExit();
                }
                output.flush();
                raw.getFD().sync();
            }
            if (archive.length() != release.bytes || !hex(archiveHash.digest()).equals(release.sha256)) {
                throw new IOException("The assembled graphics archive failed its SHA-256 check.");
            }
            if (automatic && !isUnmeteredWifi(context)) {
                throw new IOException("Wi-Fi disconnected before installation. The old graphics pack was kept.");
            }
            new EnhancedPackStore(appFiles).install(
                archive, revision, release.sha256, release.generation, release.rights,
                release.graphicsVersion);
            installed = true;
            return new Outcome(true, "Official 3D graphics downloaded, verified and installed.");
        } finally {
            deleteTree(work);
            if (!installed && archive.exists()) archive.delete();
        }
    }

    private static Release parseRelease(Context context, JSONObject value, int catalogVersion) throws Exception {
        String generation = value.getString("generation");
        String sha = value.getString("sha256");
        long bytes = value.getLong("bytes");
        int graphicsVersion = value.optInt("graphicsVersion", 0);
        int format = value.optInt("format", 1);
        JSONObject rights = value.optJSONObject("rights");
        JSONArray list = value.getJSONArray("parts");
        if (!digest(generation) || !digest(sha) || bytes < 1 || bytes > MAX_ARCHIVE
            || graphicsVersion < 0 || format != 1 || rights == null
            || list.length() < 1 || list.length() > 32) {
            throw new IOException("The signed graphics release metadata is invalid.");
        }
        validateRights(rights);
        validateMinimumApp(context, value.optString("minimumApp", null));
        List<Part> parts = new ArrayList<>();
        Set<String> urls = new HashSet<>();
        long sum = 0;
        for (int i = 0; i < list.length(); i++) {
            JSONObject item = list.getJSONObject(i);
            String url = item.getString("url");
            String partSha = item.getString("sha256");
            long partBytes = item.getLong("bytes");
            boolean hasDecoded = item.has("decodedBytes") && !item.isNull("decodedBytes");
            long decoded = hasDecoded ? item.getLong("decodedBytes") : -1;
            if (!digest(partSha) || !urls.add(url) || partBytes < 1 || partBytes > MAX_PART
                || hasDecoded != (catalogVersion == 2)) {
                throw new IOException("A graphics release part has invalid metadata.");
            }
            validatePartUrl(url);
            long expanded = hasDecoded ? decoded : partBytes;
            if (expanded < 1 || expanded > MAX_PART
                || partBytes > expanded + 5L * ((expanded + FRAME - 1) / FRAME)) {
                throw new IOException("A graphics release part has an invalid expanded size.");
            }
            sum = safeAdd(sum, expanded);
            parts.add(new Part(url, partSha, partBytes, decoded));
        }
        if (sum != bytes) throw new IOException("The graphics release part sizes do not match the archive.");
        return new Release(generation, sha, bytes, graphicsVersion, rights, parts);
    }

    private static void validateRights(JSONObject rights) throws IOException {
        String[] required = {"license", "attribution", "source", "scope"};
        Set<String> allowed = new HashSet<>();
        for (String key : required) allowed.add(key);
        allowed.add("notice");
        for (String key : required) {
            if (!rights.has(key) || rights.isNull(key)) throw new IOException("The graphics license information is incomplete.");
        }
        java.util.Iterator<String> keys = rights.keys();
        while (keys.hasNext()) {
            String key = keys.next();
            if (!allowed.contains(key) || !(rights.opt(key) instanceof String)) {
                throw new IOException("The graphics license information is invalid.");
            }
            String text = rights.optString(key);
            int limit = "license".equals(key) ? 128 : "attribution".equals(key) ? 4096
                : "source".equals(key) ? 2048 : "scope".equals(key) ? 1024 : 16384;
            if (text.getBytes("UTF-8").length > limit || text.trim().isEmpty()
                || text.matches(".*[\\x00-\\x08\\x0b-\\x1f\\x7f-\\x9f].*")) {
                throw new IOException("The graphics license information is invalid.");
            }
        }
        String source = rights.optString("source");
        if (!source.matches("https?://[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?(?:\\.[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?)+(?:[/?#][A-Za-z0-9._~:/?@!$&'()*+,;=%-]*)?")) {
            throw new IOException("The graphics source URL is invalid.");
        }
        String license = rights.optString("license");
        String identifier = license.startsWith("LicenseRef-") ? license.substring(11) : license;
        if (!identifier.matches("[A-Za-z0-9][A-Za-z0-9.-]*")) {
            throw new IOException("The graphics license identifier is invalid.");
        }
    }

    private static void validateMinimumApp(Context context, String minimum) throws Exception {
        if (minimum == null || minimum.isEmpty()) return;
        if (!minimum.matches("[0-9]{1,6}\\.[0-9]{1,6}\\.[0-9]{1,6}")) {
            throw new IOException("The graphics release has an invalid app requirement.");
        }
        String app;
        try {
            app = context.getPackageManager().getPackageInfo(context.getPackageName(), 0).versionName;
        } catch (Exception ignored) {
            app = "0.0.0";
        }
        if (app == null || !app.matches("[0-9]{1,6}\\.[0-9]{1,6}\\.[0-9]{1,6}")) app = "0.0.0";
        if (compareVersion(app, minimum) < 0) {
            throw new IOException("Update the Android app before installing this graphics pack.");
        }
    }

    private static int compareVersion(String a, String b) {
        String[] left = a.split("\\."), right = b.split("\\.");
        for (int i = 0; i < 3; i++) {
            int x = Integer.parseInt(left[i]), y = Integer.parseInt(right[i]);
            if (x != y) return x < y ? -1 : 1;
        }
        return 0;
    }

    private static void validatePartUrl(String text) throws IOException {
        String prefix = RELEASES + "download/";
        if (!text.startsWith(prefix)) throw new IOException("The graphics catalog contains an unexpected download URL.");
        String suffix = text.substring(prefix.length());
        if (suffix.split("/", -1).length != 2 || suffix.contains("?") || suffix.contains("#")
            || !suffix.matches("[A-Za-z0-9_.~-]+/[A-Za-z0-9_.~-]+")) {
            throw new IOException("The graphics catalog contains an invalid download URL.");
        }
        try {
            URL url = new URL(text);
            if (!safeHttps(url) || !"github.com".equalsIgnoreCase(url.getHost())) {
                throw new IOException("The graphics catalog contains an invalid download host.");
            }
        } catch (java.net.MalformedURLException e) {
            throw new IOException("The graphics catalog contains an invalid download URL.", e);
        }
    }

    private static void verifyCatalog(byte[] catalog, byte[] signature) throws Exception {
        if (signature.length != 64) throw new IOException("The graphics catalog signature is invalid.");
        EdDSAPublicKeySpec keySpec = new EdDSAPublicKeySpec(
            PUBLISHER_KEY, EdDSANamedCurveTable.getByName("Ed25519"));
        EdDSAEngine verifier = new EdDSAEngine();
        verifier.initVerify(new EdDSAPublicKey(keySpec));
        verifier.update(catalog);
        if (!verifier.verify(signature)) throw new IOException("The graphics catalog signature could not be verified. No files were installed.");
    }

    private static byte[] fetchSmall(Context context, URL url, int limit, boolean exact, boolean automatic) throws IOException {
        HttpURLConnection connection = open(context, url, automatic);
        try {
            long length = connection.getContentLengthLong();
            if (length > limit || (exact && length >= 0 && length != limit)) {
                throw new IOException("The graphics catalog response has an invalid size.");
            }
            byte[] data = readBounded(connection.getInputStream(), limit);
            if (data.length == 0 || (exact && data.length != limit)) {
                throw new IOException("The graphics catalog response is incomplete.");
            }
            return data;
        } finally {
            connection.disconnect();
        }
    }

    private static HttpURLConnection open(Context context, URL endpoint, boolean automatic) throws IOException {
        URL current = endpoint;
        Network boundNetwork = null;
        if (automatic) {
            ConnectivityManager manager = (ConnectivityManager) context.getSystemService(Context.CONNECTIVITY_SERVICE);
            Network active = manager == null ? null : manager.getActiveNetwork();
            NetworkCapabilities caps = active == null || manager == null ? null : manager.getNetworkCapabilities(active);
            if (active == null || caps == null || !caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)
                || !caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
                || !caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED)) {
                throw new IOException("Automatic graphics downloads require unmetered Wi-Fi.");
            }
            boundNetwork = active;
        }
        for (int redirects = 0; redirects <= 4; redirects++) {
            if (!safeHttps(current) || !allowedHost(current.getHost())) {
                throw new IOException("The graphics server redirected to an untrusted host.");
            }
            HttpURLConnection connection = (HttpURLConnection) (boundNetwork == null
                ? current.openConnection() : boundNetwork.openConnection(current));
            connection.setInstanceFollowRedirects(false);
            connection.setConnectTimeout(20000);
            connection.setReadTimeout(120000);
            connection.setRequestMethod("GET");
            connection.setUseCaches(false);
            connection.setRequestProperty("Accept-Encoding", "identity");
            connection.setRequestProperty("Cache-Control", "no-cache");
            connection.setRequestProperty("User-Agent", "superdream-android");
            int status = connection.getResponseCode();
            if (status == HttpURLConnection.HTTP_MOVED_PERM
                || status == HttpURLConnection.HTTP_MOVED_TEMP
                || status == HttpURLConnection.HTTP_SEE_OTHER
                || status == 307 || status == 308) {
                String location = connection.getHeaderField("Location");
                connection.disconnect();
                if (location == null || redirects == 4) throw new IOException("Too many or invalid graphics download redirects.");
                current = new URL(current, location);
                continue;
            }
            if (status != HttpURLConnection.HTTP_OK) {
                connection.disconnect();
                throw new IOException("Graphics server returned HTTP " + status + ".");
            }
            String encoding = connection.getHeaderField("Content-Encoding");
            if (encoding != null && !"identity".equalsIgnoreCase(encoding)) {
                connection.disconnect();
                throw new IOException("The graphics server used an unexpected content encoding.");
            }
            if (connection.getHeaderField("Content-Range") != null) {
                connection.disconnect();
                throw new IOException("The graphics server returned a partial response.");
            }
            return connection;
        }
        throw new IOException("Too many graphics download redirects.");
    }

    private static boolean allowedHost(String host) {
        for (String allowed : REDIRECT_HOSTS) if (allowed.equalsIgnoreCase(host)) return true;
        return false;
    }

    private static boolean safeHttps(URL url) {
        return "https".equalsIgnoreCase(url.getProtocol()) && url.getUserInfo() == null
            && url.getRef() == null && (url.getPort() == -1 || url.getPort() == 443)
            && url.getHost() != null && url.getHost().length() <= 253;
    }

    private static void downloadWithRetry(Context context, Part part, File output, boolean automatic,
                                          long offset, long total, Listener listener) throws Exception {
        long[] delays = {1000, 2000, 4000, 8000};
        IOException last = null;
        for (int attempt = 0; attempt <= delays.length; attempt++) {
            if (output.exists()) output.delete();
            try {
                if (automatic && !isUnmeteredWifi(context)) throw new IOException("Automatic graphics downloads require unmetered Wi-Fi.");
                downloadPart(context, part, output, automatic, offset, total, listener);
                return;
            } catch (IOException e) {
                last = e;
                if (attempt == delays.length) break;
                try { Thread.sleep(delays[attempt]); }
                catch (InterruptedException interrupted) {
                    Thread.currentThread().interrupt();
                    throw new IOException("Graphics download was interrupted.", interrupted);
                }
                if (automatic && !isUnmeteredWifi(context)) {
                    throw new IOException("Wi-Fi disconnected or became metered during the graphics download.", e);
                }
            }
        }
        throw last == null ? new IOException("Graphics part download failed.") : last;
    }

    private static void downloadPart(Context context, Part part, File output, boolean automatic,
                                     long offset, long total, Listener listener) throws IOException {
        HttpURLConnection connection = open(context, new URL(part.url), automatic);
        MessageDigest digest = sha256();
        long count = 0;
        try {
            long declared = connection.getContentLengthLong();
            if (declared >= 0 && declared != part.bytes) {
                throw new IOException("A graphics part has the wrong Content-Length.");
            }
            try (InputStream input = new BufferedInputStream(connection.getInputStream());
                 FileOutputStream raw = new FileOutputStream(output);
                 BufferedOutputStream out = new BufferedOutputStream(raw, 1 << 16)) {
                byte[] buffer = new byte[1 << 16];
                for (int n; (n = input.read(buffer)) != -1;) {
                    if (n == 0) continue;
                    count += n;
                    if (count > part.bytes) throw new IOException("A graphics part exceeded its signed size.");
                    digest.update(buffer, 0, n);
                    out.write(buffer, 0, n);
                    if (listener != null) listener.onProgress(offset + count, total, output.getName());
                }
                out.flush();
                raw.getFD().sync();
            }
            if (count != part.bytes || !hex(digest.digest()).equals(part.sha256)) {
                throw new IOException("A graphics part failed its SHA-256 or length check.");
            }
        } finally {
            connection.disconnect();
        }
    }

    private static void appendLiteral(File part, OutputStream output, MessageDigest archiveHash) throws IOException {
        try (InputStream input = new BufferedInputStream(new FileInputStream(part))) {
            byte[] buffer = new byte[1 << 16];
            for (int n; (n = input.read(buffer)) != -1;) {
                if (n == 0) continue;
                output.write(buffer, 0, n);
                archiveHash.update(buffer, 0, n);
            }
        }
    }

    private static void expandTransferPart(File file, Part part, OutputStream output,
                                           MessageDigest archiveHash) throws IOException {
        long remaining = part.decodedBytes;
        long consumed = 0;
        try (DataInputStream input = new DataInputStream(new BufferedInputStream(new FileInputStream(file), 1 << 16))) {
            while (remaining > 0) {
                int expected = (int) Math.min(FRAME, remaining);
                int mode;
                try { mode = input.readUnsignedByte(); }
                catch (IOException e) { throw new IOException("A graphics part has a truncated frame header.", e); }
                long length = readUInt32LE(input);
                consumed += 5;
                if (length < 1 || length > expected || length > part.bytes - consumed) {
                    throw new IOException("A graphics part has an invalid compressed frame length.");
                }
                byte[] body = new byte[(int) length];
                input.readFully(body);
                consumed += length;
                byte[] block;
                if (mode == 0) {
                    if (body.length != expected) throw new IOException("A literal graphics frame has the wrong size.");
                    block = body;
                } else if (mode == 1 || mode == 20) {
                    byte[] decoded = brotli(body, expected);
                    block = mode == 1 ? decoded : undoDelta(decoded, expected);
                } else {
                    throw new IOException("A graphics part uses an unknown frame encoding.");
                }
                output.write(block);
                archiveHash.update(block);
                remaining -= expected;
            }
            if (consumed != part.bytes || input.read() != -1) {
                throw new IOException("A graphics part contains trailing or missing frame data.");
            }
        }
    }

    private static byte[] brotli(byte[] compressed, int expected) throws IOException {
        try (BrotliInputStream input = new BrotliInputStream(new ByteArrayInputStream(compressed))) {
            byte[] result = new byte[expected];
            int at = 0;
            while (at < expected) {
                int n = input.read(result, at, expected - at);
                if (n < 0) throw new IOException("A Brotli frame expanded to too few bytes.");
                if (n == 0) continue;
                at += n;
            }
            if (input.read() != -1) throw new IOException("A Brotli frame expanded beyond its signed size.");
            return result;
        } catch (IOException e) {
            throw e;
        } catch (Exception e) {
            throw new IOException("A Brotli frame could not be decoded.", e);
        }
    }

    private static byte[] undoDelta(byte[] filtered, int expected) {
        int end = expected / 20 * 20;
        int rows = end / 20;
        byte[] output = new byte[expected];
        for (int lane = 0; lane < 20; lane++) {
            int previous = 0;
            int start = lane * rows;
            for (int row = 0; row < rows; row++) {
                int delta = filtered[start + row] & 255;
                int value = row == 0 ? delta : (previous + delta) & 255;
                output[row * 20 + lane] = (byte) value;
                previous = value;
            }
        }
        if (expected > end) System.arraycopy(filtered, end, output, end, expected - end);
        return output;
    }

    private static byte[] readBounded(InputStream input, int limit) throws IOException {
        try (InputStream in = input; ByteArrayOutputStream out = new ByteArrayOutputStream(Math.min(limit, 8192))) {
            byte[] buffer = new byte[8192];
            for (int n; (n = in.read(buffer)) != -1;) {
                if (n == 0) continue;
                if (out.size() > limit - n) throw new IOException("The graphics catalog is too large.");
                out.write(buffer, 0, n);
            }
            return out.toByteArray();
        }
    }

    private static long readUInt32LE(DataInputStream input) throws IOException {
        return ((long) input.readUnsignedByte()) | ((long) input.readUnsignedByte() << 8)
            | ((long) input.readUnsignedByte() << 16) | ((long) input.readUnsignedByte() << 24);
    }

    private static long safeAdd(long a, long b) throws IOException {
        if (b < 0 || a > Long.MAX_VALUE - b) throw new IOException("The graphics pack is too large.");
        return a + b;
    }

    private static boolean digest(String value) {
        return value != null && value.matches("[0-9a-f]{64}");
    }

    private static MessageDigest sha256() {
        try { return MessageDigest.getInstance("SHA-256"); }
        catch (Exception e) { throw new AssertionError(e); }
    }

    private static String hex(byte[] bytes) {
        StringBuilder result = new StringBuilder(bytes.length * 2);
        for (byte b : bytes) result.append(String.format(Locale.ROOT, "%02x", b & 255));
        return result.toString();
    }

    private static void deleteTree(File file) {
        if (file == null || !file.exists()) return;
        File[] children = file.listFiles();
        if (children != null) for (File child : children) deleteTree(child);
        file.delete();
    }
}
