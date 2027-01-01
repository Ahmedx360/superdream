package app.console;

/** The mGBA driver. One game at a time. */
final class Core {
    static { System.loadLibrary("console"); }
    static native int boot(String rom, String save);
    static native boolean recognizes(String rom);
    static native void close();
    static native int width();
    static native int height();
    static native double rate();
    static native void step(int keys, int[] argb);
    static native void audio(short[] stereo);
    // Read-only GBA memory snapshots. Areas: work RAM, palette, VRAM, OAM, save data.
    static native int memorySize(int area);
    static native boolean copyMemory(int area, int offset, byte[] destination);
    static native byte[] saveState(int size);
    static native boolean restore(byte[] state);
}
