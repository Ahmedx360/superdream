package app.console;

import java.io.IOException;
import java.util.Arrays;

/** One running game. Call step from a single thread, and save or close only while that thread is stopped. */
final class Session {
    private final Saves saves;
    private final Saves.Game game;
    private final int size;
    private byte[] saved;
    private int sinceResume;
    final int width, height;
    final double rate;
    final String notice;

    Session(Saves saves, Saves.Game game) throws IOException {
        this.saves = saves;
        this.game = game;
        // Check before opening the core, which can create or resize the battery file.
        boolean found = saves.resume(game).exists();
        byte[] state = saves.readResume(game);
        String path = game.rom.getPath(), battery = saves.battery(game).getPath();
        size = Core.boot(path, battery);
        if (size <= 0) throw new IOException("This game couldn't be started.");
        String message = found && state == null
            ? "Your quick resume was older than your in-game save, so the game started from your in-game save." : null;
        if (state != null && (state.length != size || !Core.restore(state))) {
            if (Core.boot(path, battery) != size) throw new IOException("This game couldn't be restarted.");
            message = "Your quick resume couldn't be opened, so the game started from your in-game save.";
        }
        notice = message;
        width = Core.width();
        height = Core.height();
        rate = Core.rate();
        saved = saves.batteryDigest(game);
    }

    void step(int keys, int[] argb) {
        Core.step(keys, argb);
        // The core writes battery RAM straight to its file, which makes the last quick resume outdated.
        // Replace it, leaving about five seconds between replacements.
        if (++sinceResume < 300 || sinceResume % 30 != 0) return;
        try { if (!Arrays.equals(saved, saves.batteryDigest(game))) save(); }
        catch (IOException ignored) { }
    }

    void save() throws IOException {
        sinceResume = 0;
        byte[] now = saves.batteryDigest(game);
        byte[] state = Core.saveState(size);
        if (state == null) throw new IOException("Couldn't capture the game state.");
        saves.writeResume(game, state, now);
        saved = now;
    }

    void close() throws IOException {
        try { save(); } finally { Core.close(); }
    }
}
