package app.console;

import android.content.ContentResolver;
import android.net.Uri;

import org.brotli.dec.BrotliInputStream;
import org.json.JSONArray;
import org.json.JSONException;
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
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.security.DigestInputStream;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.TreeMap;

/**
 * Transactional installer for PRSMN001 and SDREAM02 base graphics archives.
 * SDREAM02 stores a per-member length table and Brotli-compressed binary files;
 * installed files are expanded to the ordinary layout used by the scene loader.
 */
final class EnhancedPackStore {
    private static final byte[] PLAIN = new byte[] {'P','R','S','M','N','0','0','1'};
    private static final byte[] COMPACT = new byte[] {'S','D','R','E','A','M','0','2'};
    private static final byte[] BLOCK = new byte[] {'S','D','B','L','O','C','K','1'};
    private static final long MAX_INDEX = 8L << 20;
    private static final long MAX_FILE = 512L << 20;
    private static final long MAX_TOTAL = 16L << 30;
    private static final int MAX_FILES = 32768;
    private static final int FRAME = 4 << 20;
    private static final String EMERALD_REVISION = "f3ae088181bf583e55daf962a92bb46f4f1d07b7";

    private final File appFiles;
    EnhancedPackStore(File appFiles) { this.appFiles = appFiles; }

    static File activeRoot(File appFiles, String revision) {
        String generation = activeGeneration(appFiles, revision);
        if (generation == null) return null;
        File root = new File(new File(new File(appFiles, "Packs"), revision),
            "generations/" + generation);
        return new File(root, "scene.json").isFile() && new File(root, "scene.bin").isFile() ? root : null;
    }

    static String activeGeneration(File appFiles, String revision) {
        if (!EMERALD_REVISION.equals(revision)) return null;
        JSONObject pointer = readPointer(appFiles, revision);
        if (pointer == null) return null;
        String generation = pointer.optString("generation", "");
        if (!generation.matches("[0-9a-f]{64}")) return null;
        File root = new File(new File(new File(appFiles, "Packs"), revision), "generations/" + generation);
        return new File(root, "scene.json").isFile() && new File(root, "scene.bin").isFile()
            ? generation : null;
    }

    static int activeVersion(File appFiles, String revision) {
        JSONObject pointer = readPointer(appFiles, revision);
        return pointer == null ? 0 : Math.max(0, pointer.optInt("graphicsVersion", 0));
    }

    static void setActiveVersion(File appFiles, String revision, int version) throws IOException {
        String generation = activeGeneration(appFiles, revision);
        if (generation == null) return;
        writePointer(new File(new File(appFiles, "Packs"), revision), generation, version);
    }

    private static JSONObject readPointer(File appFiles, String revision) {
        if (!EMERALD_REVISION.equals(revision)) return null;
        File file = new File(new File(new File(appFiles, "Packs"), revision), "active.json");
        if (!file.isFile()) return null;
        try { return new JSONObject(readText(file)); }
        catch (Exception ignored) { return null; }
    }

    File install(ContentResolver resolver, Uri uri, String expectedRevision) throws IOException {
        InputStream raw = resolver.openInputStream(uri);
        if (raw == null) throw new IOException("Android couldn't open that graphics pack.");
        return install(raw, expectedRevision, null, null, null, 0);
    }

    File install(File archive, String expectedRevision, String expectedArchiveSha,
                 String expectedGeneration, JSONObject expectedRights, int graphicsVersion)
        throws IOException {
        return install(new FileInputStream(archive), expectedRevision, expectedArchiveSha,
            expectedGeneration, expectedRights, graphicsVersion);
    }

    private File install(InputStream raw, String expectedRevision, String expectedArchiveSha,
                         String expectedGeneration, JSONObject expectedRights, int graphicsVersion)
        throws IOException {
        if (!EMERALD_REVISION.equals(expectedRevision)) {
            raw.close();
            throw new IOException("This graphics pack is for Pokémon Emerald. Select the matching Emerald ROM first.");
        }
        if (expectedArchiveSha != null && !expectedArchiveSha.matches("[0-9a-f]{64}")) {
            raw.close();
            throw new IOException("The signed graphics archive hash is invalid.");
        }
        File parent = new File(new File(appFiles, "Packs"), expectedRevision);
        File generations = new File(parent, "generations");
        if (!generations.isDirectory() && !generations.mkdirs()) {
            raw.close();
            throw new IOException("Couldn't create graphics storage.");
        }
        File staging = new File(parent, ".import-" + Long.toHexString(System.nanoTime()));
        if (!staging.mkdir()) {
            raw.close();
            throw new IOException("Couldn't create a temporary import folder.");
        }
        boolean published = false;
        MessageDigest archiveDigest = sha256();
        try (DataInputStream in = new DataInputStream(new DigestInputStream(
                new BufferedInputStream(raw, 1 << 16), archiveDigest))) {
            byte[] magic = new byte[8];
            readFully(in, magic);
            boolean compact;
            if (matches(magic, PLAIN)) compact = false;
            else if (matches(magic, COMPACT)) compact = true;
            else throw new IOException("Unsupported graphics archive. Expected a PRSMN001 or SDREAM02 base pack.");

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
            if (expectedGeneration != null && !expectedGeneration.equals(generation)) {
                throw new IOException("The downloaded archive does not match its signed release generation.");
            }
            if (header.optJSONArray("remove") == null || header.getJSONArray("remove").length() != 0
                || header.optJSONArray("replace") == null || header.getJSONArray("replace").length() != 0) {
                throw new IOException("Only complete base graphics packs can be installed here.");
            }
            JSONObject archiveRights = header.optJSONObject("rights");
            if (expectedRights != null && (archiveRights == null || !rightsEqual(archiveRights, expectedRights))) {
                throw new IOException("The archive's license information does not match the signed catalog.");
            }
            JSONArray files = header.getJSONArray("files");
            if (files.length() < 1 || files.length() > MAX_FILES) {
                throw new IOException("The graphics pack contains an invalid number of files.");
            }

            TreeMap<String, Entry> entries = new TreeMap<>();
            List<Long> storedLengths = new ArrayList<>();
            Set<String> normalized = new HashSet<>();
            long total = 0;
            String previous = "";
            for (int i = 0; i < files.length(); i++) {
                JSONObject file = files.getJSONObject(i);
                String path = file.getString("path");
                validatePath(path);
                long size = file.getLong("bytes");
                String sha = file.getString("sha256");
                if (size <= 0 || size > MAX_FILE || !sha.matches("[0-9a-f]{64}")
                    || entries.containsKey(path) || path.compareTo(previous) <= 0
                    || !normalized.add(path.toLowerCase(Locale.ROOT))) {
                    throw new IOException("Invalid or unsorted graphics member: " + path);
                }
                previous = path;
                total = safeAdd(total, size);
                if (total > MAX_TOTAL) throw new IOException("The graphics pack exceeds the 16 GiB content limit.");
                entries.put(path, new Entry(path, size, sha));
            }
            validateGeneration(expectedRevision, entries, generation);

            byte[] table = new byte[compact ? files.length() * 4 : 0];
            if (compact) readFully(in, table);
            for (int i = 0; i < files.length(); i++) {
                Entry entry = entries.get(files.getJSONObject(i).getString("path"));
                long stored = compact ? readUInt32LE(table, i * 4) : entry.bytes;
                if (stored <= 0 || stored > entry.bytes
                    || (stored != entry.bytes && (!entry.path.endsWith(".bin") || stored < 18))) {
                    throw new IOException("Invalid stored length for graphics member: " + entry.path);
                }
                File output = new File(staging, entry.path);
                String canonical = output.getCanonicalPath();
                String root = staging.getCanonicalPath() + File.separator;
                if (!canonical.startsWith(root)) throw new IOException("Unsafe graphics path: " + entry.path);
                File folder = output.getParentFile();
                if (!folder.isDirectory() && !folder.mkdirs()) throw new IOException("Couldn't create graphics folder: " + entry.path);

                MessageDigest memberDigest = sha256();
                try (FileOutputStream file = new FileOutputStream(output);
                     BufferedOutputStream buffered = new BufferedOutputStream(file, 1 << 16)) {
                    if (stored == entry.bytes) {
                        copyExactly(in, stored, buffered, memberDigest);
                    } else {
                        expandCompactMember(in, stored, entry.bytes, buffered, memberDigest);
                    }
                    buffered.flush();
                    file.getFD().sync();
                }
                if (!entry.sha.equals(hex(memberDigest.digest()))) {
                    throw new IOException("Graphics checksum failed: " + entry.path);
                }
            }
            if (in.read() != -1) throw new IOException("The graphics pack contains unexpected trailing data.");
            if (expectedArchiveSha != null && !expectedArchiveSha.equals(hex(archiveDigest.digest()))) {
                throw new IOException("The complete graphics archive failed its SHA-256 check.");
            }
            requireCoreFiles(staging);

            File destination = new File(generations, generation);
            if (destination.exists()) {
                requireCoreFiles(destination);
                deleteTree(staging);
            } else if (!staging.renameTo(destination)) {
                throw new IOException("Couldn't publish the verified graphics generation.");
            }
            writePointer(parent, generation, Math.max(0, graphicsVersion));
            published = true;
            return destination;
        } catch (JSONException e) {
            throw new IOException("The graphics pack directory is incomplete.", e);
        } finally {
            if (!published) deleteTree(staging);
        }
    }

    private static boolean rightsEqual(JSONObject a, JSONObject b) {
        if (a.length() != b.length()) return false;
        java.util.Iterator<String> keys = a.keys();
        while (keys.hasNext()) {
            String key = keys.next();
            Object left = a.opt(key), right = b.opt(key);
            if (!(left instanceof String) || !(right instanceof String) || !left.equals(right)) return false;
        }
        return true;
    }

    private static void writePointer(File parent, String generation, int graphicsVersion) throws IOException {
        File pointer = new File(parent, "active.json");
        File draft = new File(parent, "active.json.new");
        try (FileOutputStream out = new FileOutputStream(draft)) {
            String json = "{\"generation\":\"" + generation + "\",\"graphicsVersion\":" + graphicsVersion + "}";
            out.write(json.getBytes("UTF-8"));
            out.getFD().sync();
        }
        try {
            Files.move(draft.toPath(), pointer.toPath(), StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING);
        } catch (java.nio.file.AtomicMoveNotSupportedException e) {
            Files.move(draft.toPath(), pointer.toPath(), StandardCopyOption.REPLACE_EXISTING);
        }
    }

    private static void expandCompactMember(DataInputStream in, long stored, long expected,
                                            OutputStream out, MessageDigest digest) throws IOException {
        long consumed = 0;
        byte[] magic = new byte[8];
        readFully(in, magic);
        consumed += 8;
        if (!matches(magic, BLOCK) || readUInt32LE(in) != expected) {
            throw new IOException("A compact binary member has an invalid header.");
        }
        consumed += 4;
        long remaining = expected;
        while (remaining > 0) {
            int wanted = (int) Math.min(FRAME, remaining);
            int mode = in.readUnsignedByte();
            long length = readUInt32LE(in);
            consumed += 5;
            if (length < 1 || length > wanted || length > stored - consumed) {
                throw new IOException("A compact binary member has an invalid frame size.");
            }
            byte[] body = new byte[(int) length];
            readFully(in, body);
            consumed += length;
            byte[] block;
            if (mode == 0) {
                if (body.length != wanted) throw new IOException("A literal binary frame has the wrong size.");
                block = body;
            } else if (mode == 1) {
                block = brotli(body, wanted);
            } else if (mode == 20) {
                block = undoDelta(brotli(body, wanted), wanted);
            } else {
                throw new IOException("A compact binary member uses an unknown encoding.");
            }
            out.write(block);
            digest.update(block);
            remaining -= wanted;
        }
        if (consumed != stored) throw new IOException("A compact binary member contains trailing data.");
    }

    /** Undo the 20-lane byte-plane delta filter used by compact .bin frames. */
    private static byte[] undoDelta(byte[] filtered, int expected) throws IOException {
        final int width = 20;
        if (filtered.length != expected) {
            throw new IOException("A delta-compressed binary frame has the wrong size.");
        }
        int end = expected / width * width;
        int rows = end / width;
        byte[] output = new byte[expected];
        for (int lane = 0; lane < width; lane++) {
            int previous = 0;
            int start = lane * rows;
            for (int row = 0; row < rows; row++) {
                int delta = filtered[start + row] & 255;
                int value = (previous + delta) & 255;
                output[row * width + lane] = (byte) value;
                previous = value;
            }
        }
        if (expected > end) {
            System.arraycopy(filtered, end, output, end, expected - end);
        }
        return output;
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
            if (input.read() != -1) throw new IOException("A Brotli frame expanded beyond its declared size.");
            return result;
        } catch (IOException e) {
            throw e;
        } catch (Exception e) {
            throw new IOException("A Brotli frame could not be decoded.", e);
        }
    }

    private static void copyExactly(InputStream in, long count, OutputStream out,
                                    MessageDigest digest) throws IOException {
        byte[] block = new byte[1 << 16];
        long left = count;
        while (left > 0) {
            int n = in.read(block, 0, (int) Math.min(block.length, left));
            if (n < 0) throw new IOException("The graphics pack is truncated.");
            if (n == 0) continue;
            out.write(block, 0, n);
            digest.update(block, 0, n);
            left -= n;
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
            if (scene.optJSONArray("chunks") == null
                || scene.optInt("bytes", -1) != new File(root, "scene.bin").length()
                || scene.optInt("textures", 0) < 1) {
                throw new IOException("The 3D scene manifest is incompatible.");
            }
        } catch (JSONException e) {
            throw new IOException("The 3D scene manifest is invalid.", e);
        }
    }

    private static void validateGeneration(String revision, TreeMap<String, Entry> entries,
                                           String expected) throws IOException {
        if (entries.size() == 1) {
            if (!entries.firstEntry().getValue().sha.equals(expected)) {
                throw new IOException("The base graphics generation hash is invalid.");
            }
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
        if (path == null || path.length() < 1 || path.length() > 240
            || path.startsWith("/") || path.indexOf('\\') >= 0) {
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

    private static long readUInt32LE(byte[] bytes, int offset) {
        return ((long) bytes[offset] & 255) | (((long) bytes[offset + 1] & 255) << 8)
            | (((long) bytes[offset + 2] & 255) << 16) | (((long) bytes[offset + 3] & 255) << 24);
    }

    private static long safeAdd(long a, long b) throws IOException {
        if (b < 0 || a > Long.MAX_VALUE - b) throw new IOException("The graphics pack is too large.");
        return a + b;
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
