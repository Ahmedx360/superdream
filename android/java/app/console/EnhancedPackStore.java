package app.console;

import android.content.ContentResolver;
import android.net.Uri;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;
import java.io.BufferedInputStream;
import java.io.BufferedOutputStream;
import java.io.DataInputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Locale;
import java.util.TreeMap;

/**
 * Safe installer for the uncompressed PRSMN001 base-pack format used by iOS.
 *
 * The iOS compact SDREAM02/Brotli container is deliberately rejected here rather than
 * partially unpacked. Each member is staged and SHA-256 checked before the active
 * generation pointer is switched, so a damaged import cannot replace a working pack.
 */
final class EnhancedPackStore {
    private static final byte[] PLAIN = new byte[] {'P','R','S','M','N','0','0','1'};
    private static final byte[] COMPACT = new byte[] {'S','D','R','E','A','M','0','2'};
    private static final long MAX_INDEX = 8L << 20;
    private static final long MAX_FILE = 512L << 20;
    private static final long MAX_TOTAL = 16L << 30;
    private static final int MAX_FILES = 32768;
    private static final String EMERALD_REVISION = "f3ae088181bf583e55daf962a92bb46f4f1d07b7";

    private final File appFiles;
    EnhancedPackStore(File appFiles) { this.appFiles = appFiles; }

    static File activeRoot(File appFiles, String revision) {
        if (!EMERALD_REVISION.equals(revision)) return null;
        File base = new File(new File(new File(appFiles, "Packs"), revision), "active.json");
        if (!base.isFile()) return null;
        try {
            JSONObject active = new JSONObject(readText(base));
            String generation = active.getString("generation");
            if (!generation.matches("[0-9a-f]{64}")) return null;
            File root = new File(new File(new File(appFiles, "Packs"), revision),
                "generations/" + generation);
            return new File(root, "scene.json").isFile() && new File(root, "scene.bin").isFile() ? root : null;
        } catch (Exception ignored) { return null; }
    }

    File install(ContentResolver resolver, Uri uri, String expectedRevision) throws IOException {
        if (!EMERALD_REVISION.equals(expectedRevision)) {
            throw new IOException("This graphics pack is for Pokémon Emerald. Select the matching Emerald ROM first.");
        }
        File parent = new File(new File(appFiles, "Packs"), expectedRevision);
        File generations = new File(parent, "generations");
        if (!generations.isDirectory() && !generations.mkdirs()) throw new IOException("Couldn't create graphics storage.");
        File staging = new File(parent, ".import-" + Long.toHexString(System.nanoTime()));
        if (!staging.mkdir()) throw new IOException("Couldn't create a temporary import folder.");
        boolean published = false;
        try (InputStream raw = resolver.openInputStream(uri)) {
            if (raw == null) throw new IOException("Android couldn't open that graphics pack.");
            DataInputStream in = new DataInputStream(new BufferedInputStream(raw, 1 << 16));
            byte[] magic = new byte[8];
            readFully(in, magic);
            if (matches(magic, COMPACT)) {
                throw new IOException("This is a compact iOS graphics pack. Android currently accepts the uncompressed .prismpack format.");
            }
            if (!matches(magic, PLAIN)) throw new IOException("Unsupported graphics pack. Choose an iOS .prismpack base archive.");
            long indexLength = readUInt32LE(in);
            if (indexLength < 1 || indexLength > MAX_INDEX) throw new IOException("The graphics pack directory is invalid.");
            byte[] index = new byte[(int) indexLength];
            readFully(in, index);
            JSONObject header;
            try { header = new JSONObject(new String(index, "UTF-8")); }
            catch (JSONException e) { throw new IOException("The graphics pack directory is not valid JSON.", e); }

            if (header.optInt("version", -1) != 1 || !"base".equals(header.optString("kind"))
                || !expectedRevision.equals(header.optString("revision"))) {
                throw new IOException("This graphics pack does not match the selected game.");
            }
            String generation = header.optString("generation");
            if (!generation.matches("[0-9a-f]{64}")) throw new IOException("The graphics pack generation is invalid.");
            if (header.optJSONArray("remove") == null || header.getJSONArray("remove").length() != 0
                || header.optJSONArray("replace") == null || header.getJSONArray("replace").length() != 0) {
                throw new IOException("Only complete base graphics packs can be imported here.");
            }
            JSONArray files = header.getJSONArray("files");
            if (files.length() < 1 || files.length() > MAX_FILES) throw new IOException("The graphics pack contains an invalid number of files.");

            TreeMap<String, Entry> entries = new TreeMap<>();
            long total = 0;
            for (int i = 0; i < files.length(); i++) {
                JSONObject file = files.getJSONObject(i);
                String path = file.getString("path");
                validatePath(path);
                long size = file.getLong("bytes");
                String sha = file.getString("sha256");
                if (size <= 0 || size > MAX_FILE || !sha.matches("[0-9a-f]{64}") || entries.containsKey(path)) {
                    throw new IOException("Invalid graphics member: " + path);
                }
                total += size;
                if (total > MAX_TOTAL) throw new IOException("The graphics pack exceeds the 16 GiB content limit.");
                entries.put(path, new Entry(path, size, sha));
            }
            validateGeneration(expectedRevision, entries, generation);

            for (Entry entry : entries.values()) {
                File output = new File(staging, entry.path);
                String canonical = output.getCanonicalPath();
                String root = staging.getCanonicalPath() + File.separator;
                if (!canonical.startsWith(root)) throw new IOException("Unsafe graphics path: " + entry.path);
                File folder = output.getParentFile();
                if (!folder.isDirectory() && !folder.mkdirs()) throw new IOException("Couldn't create graphics folder: " + entry.path);
                MessageDigest digest = sha256();
                try (FileOutputStream file = new FileOutputStream(output);
                     BufferedOutputStream buffered = new BufferedOutputStream(file, 1 << 16)) {
                    byte[] block = new byte[1 << 16];
                    long left = entry.bytes;
                    while (left > 0) {
                        int n = in.read(block, 0, (int) Math.min(block.length, left));
                        if (n < 0) throw new IOException("Truncated graphics member: " + entry.path);
                        if (n == 0) continue;
                        digest.update(block, 0, n);
                        buffered.write(block, 0, n);
                        left -= n;
                    }
                    buffered.flush();
                    file.getFD().sync();
                }
                if (!entry.sha.equals(hex(digest.digest()))) throw new IOException("Graphics checksum failed: " + entry.path);
            }
            if (in.read() != -1) throw new IOException("The graphics pack contains unexpected trailing data.");
            requireCoreFiles(staging);
            File destination = new File(generations, generation);
            if (destination.exists()) {
                requireCoreFiles(destination);
                deleteTree(staging);
            } else if (!staging.renameTo(destination)) {
                throw new IOException("Couldn't publish the verified graphics generation.");
            }
            File pointer = new File(parent, "active.json");
            File draft = new File(parent, "active.json.new");
            try (FileOutputStream out = new FileOutputStream(draft)) {
                out.write(("{\"generation\":\"" + generation + "\"}").getBytes("UTF-8"));
                out.getFD().sync();
            }
            try {
                Files.move(draft.toPath(), pointer.toPath(), StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING);
            } catch (java.nio.file.AtomicMoveNotSupportedException e) {
                Files.move(draft.toPath(), pointer.toPath(), StandardCopyOption.REPLACE_EXISTING);
            }
            published = true;
            return destination;
        } catch (JSONException e) {
            throw new IOException("The graphics pack directory is incomplete.", e);
        } finally {
            if (!published) deleteTree(staging);
        }
    }

    private static void requireCoreFiles(File root) throws IOException {
        String[] required = {"scene.json", "scene.bin", "sun.bin"};
        for (String name : required) {
            File f = new File(root, name);
            if (!f.isFile() || f.length() == 0) throw new IOException("The graphics pack is missing " + name + ".");
        }
        try {
            JSONObject scene = new JSONObject(readText(new File(root, "scene.json")));
            if (scene.optJSONArray("chunks") == null || scene.optInt("bytes", -1) != new File(root, "scene.bin").length()
                || scene.optInt("textures", 0) < 1) throw new IOException("The 3D scene manifest is incompatible.");
        } catch (JSONException e) { throw new IOException("The 3D scene manifest is invalid.", e); }
    }

    private static void validateGeneration(String revision, TreeMap<String, Entry> entries, String expected)
        throws IOException {
        if (entries.size() == 1) {
            if (!entries.firstEntry().getValue().sha.equals(expected)) throw new IOException("The base graphics generation hash is invalid.");
            return;
        }
        StringBuilder canonical = new StringBuilder("{\"files\":{");
        boolean first = true;
        for (Entry entry : entries.values()) {
            if (!first) canonical.append(',');
            first = false;
            canonical.append('"').append(entry.path).append("\":{\"bytes\":")
                .append(entry.bytes).append(",\"sha256\":\"").append(entry.sha).append("\"}");
        }
        canonical.append("},\"revision\":\"").append(revision).append("\",\"version\":1}");
        String actual = hex(digest("SHA-256", canonical.toString().getBytes(java.nio.charset.StandardCharsets.US_ASCII)).digest());
        if (!actual.equals(expected)) throw new IOException("The base graphics generation hash is invalid.");
    }

    private static void validatePath(String path) throws IOException {
        if (path == null || path.length() < 1 || path.length() > 240 || path.startsWith("/") || path.indexOf('\\') >= 0) {
            throw new IOException("Unsafe graphics file path.");
        }
        String[] parts = path.split("/", -1);
        if (parts.length > 8) throw new IOException("Graphics file path is too deep.");
        for (String part : parts) {
            if (part.length() < 1 || part.length() > 80 || part.contains("..")
                || part.endsWith(".") || !part.matches("[A-Za-z0-9][A-Za-z0-9._-]*")) {
                throw new IOException("Unsafe graphics file path: " + path);
            }
        }
        if (!(path.endsWith(".json") || path.endsWith(".png") || path.endsWith(".bin"))) {
            throw new IOException("Unsupported graphics file type: " + path);
        }
    }

    private static long readUInt32LE(DataInputStream in) throws IOException {
        return ((long) in.readUnsignedByte()) | ((long) in.readUnsignedByte() << 8)
            | ((long) in.readUnsignedByte() << 16) | ((long) in.readUnsignedByte() << 24);
    }
    private static void readFully(InputStream in, byte[] bytes) throws IOException {
        int at = 0;
        while (at < bytes.length) {
            int n = in.read(bytes, at, bytes.length - at);
            if (n < 0) throw new IOException("The graphics pack is truncated.");
            if (n > 0) at += n;
        }
    }
    private static boolean matches(byte[] a, byte[] b) {
        if (a.length != b.length) return false;
        for (int i = 0; i < a.length; i++) if (a[i] != b[i]) return false;
        return true;
    }
    private static String readText(File file) throws IOException {
        try (InputStream in = new FileInputStream(file)) {
            return new String(Saves.read(in, 8 << 20), "UTF-8");
        }
    }
    private static MessageDigest sha256() {
        try { return MessageDigest.getInstance("SHA-256"); }
        catch (NoSuchAlgorithmException e) { throw new AssertionError(e); }
    }
    private static MessageDigest digest(String kind, byte[] bytes) {
        try { MessageDigest d = MessageDigest.getInstance(kind); d.update(bytes); return d; }
        catch (NoSuchAlgorithmException e) { throw new AssertionError(e); }
    }
    private static String hex(byte[] value) {
        StringBuilder result = new StringBuilder(value.length * 2);
        for (byte b : value) result.append(String.format(Locale.ROOT, "%02x", b & 255));
        return result.toString();
    }
    private static void deleteTree(File file) {
        if (file == null || !file.exists()) return;
        File[] children = file.listFiles();
        if (children != null) for (File child : children) deleteTree(child);
        file.delete();
    }
    private static final class Entry {
        final String path, sha;
        final long bytes;
        Entry(String path, long bytes, String sha) { this.path = path; this.bytes = bytes; this.sha = sha; }
    }
}
