package app.console;

import android.content.Context;
import android.content.res.AssetManager;
import android.graphics.*;
import android.media.*;
import android.view.*;
import java.io.IOException;
import java.io.InputStream;
import java.util.*;
import org.json.*;

/** The handheld: photographed hardware, the LCD, multitouch keys, and the emulation and audio threads. */
final class Player extends View {
    private final Session session;
    private final Runnable exit;
    private final Map<String, Deck.Form> forms;
    private final Map<String, Bitmap> photos = new HashMap<>();
    private Deck deck;
    private final Bitmap frame;
    private final int[] pixels = new int[256 * 224];
    private final Paint smooth = new Paint(Paint.FILTER_BITMAP_FLAG), sharp = new Paint(), fill = new Paint();

    private final Map<Integer, String> fingers = new HashMap<>();  // pointer id to key name
    private final Map<Integer, Integer> hardware = new HashMap<>();
    private int padFinger = -1, way = -1, stick;
    private volatile int keys, taps;
    private volatile boolean running;
    private Thread emulation, audio;

    Player(Context c, Session session, Runnable exit) throws IOException, JSONException {
        super(c);
        this.session = session;
        this.exit = exit;
        forms = forms(c.getAssets());
        frame = Bitmap.createBitmap(session.width, session.height, Bitmap.Config.ARGB_8888);
        setKeepScreenOn(true);
        setFocusable(true);
        setFocusableInTouchMode(true);
    }

    private static Map<String, Deck.Form> forms(AssetManager assets) throws IOException, JSONException {
        JSONObject all;
        try (InputStream in = assets.open("deck/deck.json")) {
            all = new JSONObject(new String(Saves.read(in, 65536), "UTF-8"));
        }
        Map<String, Deck.Form> out = new HashMap<>();
        for (Iterator<String> i = all.keys(); i.hasNext(); ) {
            String name = i.next();
            JSONObject j = all.getJSONObject(name);
            Deck.Form f = new Deck.Form();
            f.width = (float) j.getDouble("width");
            f.height = (float) j.getDouble("height");
            if (!j.isNull("screen")) f.screen = floats(j.getJSONArray("screen"));
            JSONObject keys = j.getJSONObject("keys"), patches = j.getJSONObject("patches");
            for (Iterator<String> k = keys.keys(); k.hasNext(); ) {
                String id = k.next();
                float[] at = floats(keys.getJSONObject(id).getJSONArray("at"));
                float[] touch = floats(keys.getJSONObject(id).getJSONArray("touch"));
                f.keys.put(id, new float[]{at[0], at[1], touch[0], touch[1]});
            }
            for (Iterator<String> k = patches.keys(); k.hasNext(); ) {
                String id = k.next();
                f.patches.put(id, floats(patches.getJSONArray(id)));
            }
            out.put(name, f);
        }
        return out;
    }

    private static float[] floats(JSONArray a) throws JSONException {
        float[] f = new float[a.length()];
        for (int i = 0; i < f.length; i++) f[i] = (float) a.getDouble(i);
        return f;
    }

    // Threads

    void resume() {
        if (running) return;
        running = true;
        emulation = new Thread(new Runnable() { public void run() { emulate(); } }, "emulation");
        audio = new Thread(new Runnable() { public void run() { play(); } }, "audio");
        emulation.start();
        audio.start();
    }

    void pause() {
        if (!running) return;
        running = false;
        try { emulation.join(); audio.join(); } catch (InterruptedException e) { Thread.currentThread().interrupt(); }
        releaseKeys();
    }

    private void emulate() {
        long next = System.nanoTime(), period = (long) (1e9 / session.rate);
        while (running) {
            int input = keys | taps;
            taps = 0;
            session.step(input, pixels);
            synchronized (frame) { frame.setPixels(pixels, 0, session.width, 0, 0, session.width, session.height); }
            postInvalidate();
            next += period;
            long wait = next - System.nanoTime();
            if (wait < -50_000_000L) next = System.nanoTime();
            else if (wait > 0) java.util.concurrent.locks.LockSupport.parkNanos(wait);
        }
    }

    private void play() {
        int min = AudioTrack.getMinBufferSize(48000, AudioFormat.CHANNEL_OUT_STEREO, AudioFormat.ENCODING_PCM_16BIT);
        AudioTrack track = null;
        try {
            track = new AudioTrack(AudioManager.STREAM_MUSIC, 48000, AudioFormat.CHANNEL_OUT_STEREO,
                AudioFormat.ENCODING_PCM_16BIT, Math.max(min, 8192), AudioTrack.MODE_STREAM);
            track.play();
            short[] pcm = new short[1024];
            while (running) {
                Core.audio(pcm);
                if (track.write(pcm, 0, pcm.length) < 0) break;
            }
        } catch (IllegalArgumentException | IllegalStateException e) {
            android.util.Log.w("console", "Audio unavailable", e);
        } finally {
            if (track != null) track.release();
        }
    }

    // Layout and drawing

    @Override protected void onSizeChanged(int w, int h, int oldW, int oldH) {
        releaseKeys();
        photos.clear();
        float d = getResources().getDisplayMetrics().density;
        deck = w > 0 && h > 0 ? Deck.plan(w / d, h / d, forms) : null;
    }

    private Bitmap photo(String name) {
        Bitmap b = photos.get(name);
        if (b != null || photos.containsKey(name)) return b;
        try (InputStream in = getContext().getAssets().open("deck/" + deck.style + "/" + name + ".webp")) {
            b = BitmapFactory.decodeStream(in);
        } catch (IOException ignored) { }  // Not every form has glass and shade.
        photos.put(name, b);
        return b;
    }

    private static RectF rect(Deck.Box b, float d) { return new RectF(b.x * d, b.y * d, b.right() * d, b.bottom() * d); }

    @Override protected void onDraw(Canvas c) {
        if (deck == null) return;
        float d = getResources().getDisplayMetrics().density;
        fill.setShader(new LinearGradient(getWidth() * .3f, 0, getWidth() * .65f, getHeight(),
            new int[]{0xff24163c, 0xff462771, 0xff241642, 0xff190e2d}, null, Shader.TileMode.CLAMP));
        c.drawPaint(fill);
        fill.setShader(null);
        Bitmap rest = photo("rest");
        RectF picture = rect(deck.picture, d);
        if (rest != null) {
            float photoWidth = forms.get(deck.style).width;
            float s = rest.getWidth() / photoWidth;
            for (Deck.Slice part : deck.slices) {
                Rect from = new Rect(Math.round(part.source.x * s), Math.round(part.source.y * s),
                    Math.round(part.source.right() * s), Math.round(part.source.bottom() * s));
                c.drawBitmap(rest, from, rect(part.target, d), smooth);
            }
        }
        fill.setColor(0xff0b0814);
        c.drawRect(picture, fill);
        float k = Math.min(picture.width() / session.width, picture.height() / session.height);
        float w = session.width * k, h = session.height * k;
        RectF lcd = new RectF(picture.centerX() - w / 2, picture.centerY() - h / 2, picture.centerX() + w / 2, picture.centerY() + h / 2);
        synchronized (frame) { c.drawBitmap(frame, null, lcd, sharp); }
        overlay(c, "shade", picture);

        plate(c, "no-flip", d);  // No 3D side on Android, so the case has no such key.
        int held = keys;
        for (String id : fingers.values()) plate(c, id, d);
        if (padFinger >= 0 && way >= 0) plate(c, "pad-" + Deck.WAYS[way], d);
        else if (held != 0) {
            for (int i = 0; i < 8; i++) if ((held & 240) == Deck.WAY_BITS[i]) plate(c, "pad-" + Deck.WAYS[i], d);
        }
    }

    private void overlay(Canvas c, String name, RectF where) {
        Bitmap b = photo(name);
        if (b != null) c.drawBitmap(b, null, where, smooth);
    }

    private void plate(Canvas c, String id, float d) {
        Deck.Box box = deck.plates.get(id);
        if (box == null) return;
        int save = c.save();
        c.clipRect(rect(deck.picture, d), Region.Op.DIFFERENCE);  // A plate must never hide game pixels.
        overlay(c, id, rect(box, d));
        c.restoreToCount(save);
    }

    // Input

    private static int bit(String id) {
        switch (id) {
            case "a": return 1;
            case "b": return 2;
            case "select": return 4;
            case "start": return 8;
            case "r": return 256;
            case "l": return 512;
            default: return 0;
        }
    }

    private void update() {
        int mask = stick | (way >= 0 ? Deck.WAY_BITS[way] : 0);
        for (String id : fingers.values()) mask |= bit(id);
        for (int v : hardware.values()) mask |= v;
        taps |= mask & ~keys;  // A tap shorter than a frame still counts.
        keys = mask;
        invalidate();
    }

    private void releaseKeys() {
        fingers.clear();
        hardware.clear();
        padFinger = way = -1;
        stick = keys = taps = 0;
    }

    private void steer(float x, float y) {
        Deck.Box p = deck.keys.get("pad");
        int next = Deck.aim(x - p.x - p.w / 2, y - p.y - p.h / 2, p.w, way);
        if (next != way) { way = next; tick(); }
    }

    private void tick() { performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY); }

    @Override public boolean onTouchEvent(MotionEvent e) {
        if (deck == null) return false;
        float d = getResources().getDisplayMetrics().density;
        int action = e.getActionMasked(), index = e.getActionIndex(), pointer = e.getPointerId(index);
        if (action == MotionEvent.ACTION_DOWN || action == MotionEvent.ACTION_POINTER_DOWN) {
            float x = e.getX(index) / d, y = e.getY(index) / d;
            String id = deck.keyAt(x, y);
            if ("pad".equals(id)) {
                if (padFinger < 0) { padFinger = pointer; steer(x, y); }
            } else if (id != null) {
                fingers.put(pointer, id);
                tick();
            }
        } else if (action == MotionEvent.ACTION_MOVE) {
            for (int i = 0; i < e.getPointerCount(); i++) {
                int p = e.getPointerId(i);
                float x = e.getX(i) / d, y = e.getY(i) / d;
                if (p == padFinger) steer(x, y);
                else if (fingers.containsKey(p)) {  // A thumb may roll from B to A.
                    String id = deck.keyAt(x, y), old = fingers.get(p);
                    if ((old.equals("a") || old.equals("b")) && ("a".equals(id) || "b".equals(id)) && !id.equals(old)) {
                        fingers.put(p, id);
                        tick();
                    }
                }
            }
        } else if (action == MotionEvent.ACTION_UP || action == MotionEvent.ACTION_POINTER_UP) {
            if (pointer == padFinger) padFinger = way = -1;
            else if ("library".equals(fingers.remove(pointer))
                    && "library".equals(deck.keyAt(e.getX(index) / d, e.getY(index) / d))) {
                post(exit);
            }
        } else if (action == MotionEvent.ACTION_CANCEL) {
            fingers.clear();
            padFinger = way = -1;
        }
        update();
        return true;
    }

    private static int pad(int code) {
        switch (code) {
            case KeyEvent.KEYCODE_BUTTON_A: case KeyEvent.KEYCODE_X: return 1;
            case KeyEvent.KEYCODE_BUTTON_B: case KeyEvent.KEYCODE_Z: return 2;
            case KeyEvent.KEYCODE_BUTTON_SELECT: return 4;
            case KeyEvent.KEYCODE_BUTTON_START: case KeyEvent.KEYCODE_ENTER: return 8;
            case KeyEvent.KEYCODE_DPAD_RIGHT: return 16;
            case KeyEvent.KEYCODE_DPAD_LEFT: return 32;
            case KeyEvent.KEYCODE_DPAD_UP: return 64;
            case KeyEvent.KEYCODE_DPAD_DOWN: return 128;
            case KeyEvent.KEYCODE_BUTTON_R1: return 256;
            case KeyEvent.KEYCODE_BUTTON_L1: return 512;
            default: return 0;
        }
    }

    @Override public boolean onKeyDown(int code, KeyEvent e) {
        int bit = pad(code);
        if (bit == 0) return super.onKeyDown(code, e);
        hardware.put(code, bit);
        update();
        return true;
    }

    @Override public boolean onKeyUp(int code, KeyEvent e) {
        if (hardware.remove(code) == null) return super.onKeyUp(code, e);
        update();
        return true;
    }

    @Override public boolean onGenericMotionEvent(MotionEvent e) {
        if ((e.getSource() & InputDevice.SOURCE_JOYSTICK) != InputDevice.SOURCE_JOYSTICK) return super.onGenericMotionEvent(e);
        float x = e.getAxisValue(MotionEvent.AXIS_HAT_X) + e.getAxisValue(MotionEvent.AXIS_X);
        float y = e.getAxisValue(MotionEvent.AXIS_HAT_Y) + e.getAxisValue(MotionEvent.AXIS_Y);
        stick = (x > .4f ? 16 : x < -.4f ? 32 : 0) | (y > .4f ? 128 : y < -.4f ? 64 : 0);
        update();
        return true;
    }
}
