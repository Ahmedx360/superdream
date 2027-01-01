package app.console;

import java.io.*;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.security.MessageDigest;
import java.util.*;

/**
 * Library and save rules, following ios/Platform/Engine/Session.swift (MIT).
 * Games are stored by SHA-1. A quick resume records which in-game save it was made with, so it can
 * never bring back progress older than that save.
 */
final class Saves {
    static final int MIN_ROM = 192, MAX_ROM = 32 << 20, MAX_BATTERY = 1 << 20;
    final File root, games;

    Saves(File root) {
        this.root = root;
        games = new File(root, "Games");
        games.mkdirs();
    }

    static final class Game {
        final String key, title;
        final File rom;
        Game(String key, String title, File rom) { this.key = key; this.title = title; this.rom = rom; }
    }

    static boolean supported(String ext) { return ext.equals("gb") || ext.equals("gbc") || ext.equals("gba"); }

    List<Game> list() {
        List<Game> out = new ArrayList<>();
        File[] files = games.listFiles();
        if (files == null) return out;
        for (File f : files) {
            String[] n = f.getName().split("\\.");
            if (n.length != 2 || !n[0].matches("[0-9a-f]{40}") || !supported(n[1])) continue;
            String title = n[0].substring(0, 10);
            try { title = new String(Files.readAllBytes(new File(f.getPath() + ".title").toPath()), "UTF-8"); }
            catch (IOException ignored) { }
            out.add(new Game(n[0], title, f));
        }
        Collections.sort(out, new Comparator<Game>() { public int compare(Game a, Game b) { return a.title.compareToIgnoreCase(b.title); } });
        return out;
    }

    interface Check { boolean recognizes(String path); }

    Game add(InputStream in, String name, Check core) throws IOException {
        int dot = name.lastIndexOf('.');
        String ext = name.substring(dot + 1).toLowerCase(Locale.ROOT);
        if (dot < 1 || !supported(ext)) throw new IOException("Choose an unzipped .gb, .gbc or .gba file.");
        byte[] data = read(in, MAX_ROM);
        if (data.length < MIN_ROM) throw new IOException("That file is too small to be a game.");
        File temp = new File(games, ".import." + ext);
        try {
            Files.write(temp.toPath(), data);
            if (!core.recognizes(temp.getPath())) throw new IOException("That file isn't a game this emulator can run.");
            String key = hex(digest("SHA-1", data, data.length));
            for (Game g : list()) if (g.key.equals(key)) return g;
            File rom = new File(games, key + "." + ext);
            String title = name.substring(0, dot);
            Files.write(new File(rom.getPath() + ".title").toPath(), title.getBytes("UTF-8"));
            move(temp, rom);
            return new Game(key, title, rom);
        } finally {
            temp.delete();
        }
    }

    File battery(Game g) { return new File(root, g.key + ".sav"); }
    File resume(Game g) { return new File(root, g.key + "-v1.state"); }

    void delete(Game g) {
        g.rom.delete();
        new File(g.rom.getPath() + ".title").delete();
        battery(g).delete();
        resume(g).delete();
    }

    /** Cartridges with a clock keep it at the end of the file, and it changes without an in-game save. */
    private static int clock(int size) {
        switch (size % 256) {
            case 72: return size == 72 ? 40 : 0;
            case 16: case 44: case 48: case 136: return size % 256;
            default: return 0;
        }
    }

    byte[] batteryDigest(Game g) throws IOException {
        File f = battery(g);
        byte[] data = f.exists() ? Files.readAllBytes(f.toPath()) : new byte[0];
        return digest("SHA-256", data, data.length - clock(data.length));
    }

    /** The stored state, or null if there is none or it is older than the in-game save. */
    byte[] readResume(Game g) throws IOException {
        if (!resume(g).exists()) return null;
        byte[] all = Files.readAllBytes(resume(g).toPath());
        if (all.length <= 32 || !Arrays.equals(Arrays.copyOf(all, 32), batteryDigest(g))) return null;
        return Arrays.copyOfRange(all, 32, all.length);
    }

    void writeResume(Game g, byte[] state, byte[] battery) throws IOException {
        File draft = new File(resume(g).getPath() + ".new");
        try (FileOutputStream out = new FileOutputStream(draft)) {
            out.write(battery);
            out.write(state);
            out.getFD().sync();
        }
        move(draft, resume(g));
    }

    void importBattery(Game g, InputStream in) throws IOException {
        byte[] data = read(in, MAX_BATTERY);
        if (data.length == 0) throw new IOException("That save file is empty.");
        File draft = new File(battery(g).getPath() + ".new");
        Files.write(draft.toPath(), data);
        move(draft, battery(g));
    }

    private static void move(File from, File to) throws IOException {
        Files.move(from.toPath(), to.toPath(), StandardCopyOption.REPLACE_EXISTING, StandardCopyOption.ATOMIC_MOVE);
    }

    static byte[] read(InputStream in, int limit) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        byte[] b = new byte[65536];
        for (int n; (n = in.read(b)) > 0; ) {
            if (out.size() + n > limit) throw new IOException("That file is too large.");
            out.write(b, 0, n);
        }
        return out.toByteArray();
    }

    private static byte[] digest(String kind, byte[] data, int length) {
        try {
            MessageDigest m = MessageDigest.getInstance(kind);
            m.update(data, 0, length);
            return m.digest();
        } catch (java.security.NoSuchAlgorithmException e) { throw new AssertionError(e); }
    }

    private static String hex(byte[] b) {
        StringBuilder s = new StringBuilder();
        for (byte v : b) s.append(String.format("%02x", v & 255));
        return s.toString();
    }
}
