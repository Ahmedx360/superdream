package app.console;

import java.util.LinkedHashMap;
import java.util.Map;

/**
 * Port of DeckPlan (ios/Console/Library/DeckShell.swift, MIT), without the foldable "book" form.
 * All coordinates are density-independent units. No Android types, so it can be tested on a desktop.
 */
final class Deck {
    static final class Box {
        final float x, y, w, h;
        Box(float x, float y, float w, float h) { this.x = x; this.y = y; this.w = w; this.h = h; }
        float right() { return x + w; }
        float bottom() { return y + h; }
        boolean has(float px, float py) { return px >= x && px < right() && py >= y && py < bottom(); }
        Box cut(Box o) {
            float l = Math.max(x, o.x), t = Math.max(y, o.y);
            return new Box(l, t, Math.max(0, Math.min(right(), o.right()) - l), Math.max(0, Math.min(bottom(), o.bottom()) - t));
        }
    }

    /** One photographed form, as described by deck.json. */
    static final class Form {
        float width, height;
        float[] screen;                                          // LCD opening in the photo, may be null
        final Map<String, float[]> keys = new LinkedHashMap<>(); // x, y, touch width, touch height
        final Map<String, float[]> patches = new LinkedHashMap<>(); // x, y, w, h of each pressed photo
    }

    static final class Slice {
        final Box source, target;                                // source in photo units
        Slice(Box s, Box t) { source = s; target = t; }
    }

    String style;
    Box picture;
    final java.util.List<Slice> slices = new java.util.ArrayList<>();
    final Map<String, Box> keys = new LinkedHashMap<>();         // touch areas
    final Map<String, Box> plates = new LinkedHashMap<>();       // where pressed photos go

    static String styleFor(float w, float h) {
        if (w >= h) return w / h > 1.94f ? "wide" : w / h > 1.59f ? "short" : "duo";
        if (w >= 580) return "open";
        return h < w * 1.84f ? "closed" : "tall";
    }

    private void piece(Form f, Box region, float k, float tx, float ty, Box crop) {
        Box t = new Box(region.x * k + tx, region.y * k + ty, region.w * k, region.h * k).cut(crop);
        if (t.w <= 0 || t.h <= 0) return;
        slices.add(new Slice(new Box((t.x - tx) / k, (t.y - ty) / k, t.w / k, t.h / k), t));
    }

    static Deck plan(float w, float h, Map<String, Form> forms) {
        Deck d = new Deck();
        d.style = styleFor(w, h);
        Form p = forms.get(d.style);
        Box area = new Box(0, 0, w, h), whole = new Box(0, 0, p.width, p.height);
        float k, tx, ty;
        if (w >= h) {
            float[] s = p.screen, pad = p.keys.get("pad"), a = p.keys.get("a");
            float initial = Math.min(w / p.width, h / p.height);
            float top = max(0, 22 - p.keys.get("l")[1] * initial, -s[1] * initial);
            float bottom = max(0, 22 - (p.height - p.keys.get("start")[1]) * initial, -(p.height - s[1] - s[3]) * initial + 1);
            float leading = max(0, 30 - pad[0] * initial, -s[0] * initial + 4);
            float trailing = Math.max(0, 26 - (p.width - a[0]) * initial);
            k = Math.min((w - leading - trailing) / p.width, (h - top - bottom) / p.height);
            tx = (w + leading - trailing) / 2 - k * p.width / 2;
            ty = (h + top - bottom - k * p.height) / 2;
            d.picture = new Box(s[0] * k + tx, s[1] * k + ty, s[2] * k, s[3] * k);
            d.piece(p, whole, k, tx, ty, area);
        } else if (d.style.equals("open")) {
            float[] s = p.screen;
            float split = h * .496f, top = 3, high = split - 14 - top;
            float ow = Math.min(w - 32, high * 1.5f);
            d.picture = new Box((w - ow) / 2, top + (high - ow / 1.5f) / 2, ow, ow / 1.5f);
            float lid = d.picture.w / s[2];
            d.piece(p, whole, lid, d.picture.x - s[0] * lid, d.picture.y - s[1] * lid, new Box(0, 0, w, split));
            k = Math.min(w / p.width, (h - split) / 438);
            tx = (w - k * p.width) / 2;
            ty = split - 467 * k;
            d.piece(p, whole, k, tx, ty, new Box(0, split, w, h - split));
        } else if (d.style.equals("closed")) {
            float[] s = p.screen;
            k = Math.min(w / p.width, (h - 44) / 585);
            tx = (w - k * p.width) / 2;
            ty = max(0, 22 - 44 * k, Math.min((h - p.height * k) / 2, h - 22 - 629 * k));
            d.picture = new Box(s[0] * k + tx, s[1] * k + ty, s[2] * k, s[3] * k);
            d.piece(p, whole, k, tx, ty, area);
        } else {
            float top = 8, high = w / 1.5f;
            k = Math.min(w / p.width, (h - top - high) / 433);
            float grip = Math.max(top + high + 3, h - k * p.height);
            d.picture = new Box(0, (top + grip - high) / 2, w, high);
            tx = (w - k * p.width) / 2;
            ty = grip;
            d.piece(p, whole, k, tx, ty, area);
        }
        for (Map.Entry<String, float[]> e : p.keys.entrySet()) {
            float[] v = e.getValue();
            float cw = Math.max(44, v[2] * k), ch = Math.max(44, v[3] * k);
            d.keys.put(e.getKey(), new Box(v[0] * k + tx - cw / 2, v[1] * k + ty - ch / 2, cw, ch));
        }
        for (Map.Entry<String, float[]> e : p.patches.entrySet()) {
            float[] v = e.getValue();
            d.plates.put(e.getKey(), new Box(v[0] * k + tx, v[1] * k + ty, v[2] * k, v[3] * k));
        }
        return d;
    }

    /** The button under a finger. Where two areas overlap, the nearer centre wins. */
    String keyAt(float x, float y) {
        String best = null;
        float score = Float.MAX_VALUE;
        for (Map.Entry<String, Box> e : keys.entrySet()) {
            Box b = e.getValue();
            if (!b.has(x, y) || e.getKey().equals("flip")) continue;
            float dx = (x - b.x) / b.w - .5f, dy = (y - b.y) / b.h - .5f, q = dx * dx + dy * dy;
            if (q < score) { score = q; best = e.getKey(); }
        }
        return best;
    }

    static final String[] WAYS = {"right", "downright", "down", "downleft", "left", "upleft", "up", "upright"};
    static final int[] WAY_BITS = {16, 16 | 128, 128, 128 | 32, 32, 32 | 64, 64, 64 | 16};

    /** DeckCross.aim: eight directions, straight on is wider than across. -1 is centred. */
    static int aim(float dx, float dy, float size, int way) {
        if (Math.hypot(dx, dy) <= size * (way < 0 ? .06f : .035f)) return way;
        double a = Math.atan2(dy, dx) / (Math.PI / 4);
        double off = way < 0 ? 9 : Math.abs(Math.IEEEremainder(a - way, 8));
        if (way >= 0 && off <= .62 && !(way % 2 == 1 && off > .42)) return way;
        double straight = Math.rint(a / 2) * 2;
        int next = (int) (Math.abs(a - straight) < .62 ? straight : Math.floor(a / 2) * 2 + 1);
        return ((next % 8) + 8) % 8;
    }

    private static float max(float a, float b, float c) { return Math.max(a, Math.max(b, c)); }
}
