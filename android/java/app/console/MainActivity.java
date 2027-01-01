package app.console;

import android.app.Activity;
import android.app.AlertDialog;
import android.app.ProgressDialog;
import android.content.DialogInterface;
import android.content.Intent;
import android.content.SharedPreferences;
import android.database.Cursor;
import android.graphics.Typeface;
import android.graphics.drawable.GradientDrawable;
import android.net.Uri;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.provider.OpenableColumns;
import android.view.*;
import android.widget.*;
import java.io.*;
import java.nio.file.Files;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;

public final class MainActivity extends Activity {
    private static final int ROM = 1, SAVE_IN = 2, SAVE_OUT = 3, GRAPHICS_PACK = 4;
    private static final String EMERALD_REVISION = "f3ae088181bf583e55daf962a92bb46f4f1d07b7";
    private static final Saves.Check CORE = new Saves.Check() { public boolean recognizes(String path) { return Core.recognizes(path); } };
    private Saves saves;
    private Saves.Game chosen;   // Target of a pending save import or export.
    private Session session;
    private Player player;
    private boolean resumed;
    private boolean automaticGraphicsStarted;
    private boolean manualGraphicsRunning;
    private final Handler mainHandler = new Handler(Looper.getMainLooper());
    private final ExecutorService graphicsWorker = Executors.newSingleThreadExecutor();

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        saves = new Saves(getFilesDir());
        if (state != null) chosen = find(state.getString("chosen"));
        showLibrary();
        if (state != null) {
            Saves.Game playing = find(state.getString("playing"));
            if (playing != null) start(playing);
        }
    }

    private Saves.Game find(String key) {
        for (Saves.Game g : saves.list()) if (g.key.equals(key)) return g;
        return null;
    }

    private String playing;

    @Override protected void onSaveInstanceState(Bundle out) {
        super.onSaveInstanceState(out);
        out.putString("playing", playing);
        out.putString("chosen", chosen == null ? null : chosen.key);
    }

    // Library

    private int dp(float v) { return Math.round(v * getResources().getDisplayMetrics().density); }

    private static GradientDrawable pill(int color, float radius) {
        GradientDrawable g = new GradientDrawable();
        g.setColor(color);
        g.setCornerRadius(radius);
        return g;
    }

    private TextView text(String value, float size, int color) {
        TextView t = new TextView(this);
        t.setText(value);
        t.setTextSize(size);
        t.setTextColor(color);
        return t;
    }

    private Button button(String label, final Runnable action) {
        Button b = new Button(this);
        b.setText(label);
        b.setAllCaps(false);
        b.setTextColor(0xffffffff);
        b.setBackground(pill(0xff5b34a0, dp(14)));
        b.setOnClickListener(new View.OnClickListener() { public void onClick(View v) { action.run(); } });
        return b;
    }

    private void add(LinearLayout to, View v, int top) {
        LinearLayout.LayoutParams p = new LinearLayout.LayoutParams(-1, -2);
        p.topMargin = dp(top);
        to.addView(v, p);
    }

    private void showLibrary() {
        immersive(false);
        LinearLayout column = new LinearLayout(this);
        column.setOrientation(LinearLayout.VERTICAL);
        column.setPadding(dp(20), dp(24), dp(20), dp(24));
        TextView title = text("Console", 32, 0xffffffff);
        title.setTypeface(Typeface.DEFAULT_BOLD);
        add(column, title, 0);
        add(column, text("Game Boy, Game Boy Color and Game Boy Advance", 14, 0xffb9a8d9), 2);
        add(column, button("Import from Files", new Runnable() { public void run() { pick(ROM); } }), 20);
        if (saves.list().isEmpty()) {
            add(column, button("Add the Sunseed sample game", new Runnable() { public void run() { addSample(); } }), 10);
            add(column, text("Import a game you legally own. Your games and saves stay on this device.", 14, 0xffb9a8d9), 20);
        }
        for (final Saves.Game g : saves.list()) {
            LinearLayout row = new LinearLayout(this);
            row.setOrientation(LinearLayout.VERTICAL);
            row.setPadding(dp(18), dp(16), dp(18), dp(16));
            row.setBackground(pill(0xff2a1a4a, dp(18)));
            row.addView(text(g.title, 18, 0xffffffff));
            String kind = g.rom.getName().substring(41).toUpperCase(java.util.Locale.ROOT);
            String graphics = EMERALD_REVISION.equals(g.key)
                && EnhancedPackStore.activeRoot(getFilesDir(), g.key) != null ? " · 3D graphics ready" : "";
            row.addView(text(kind + (saves.resume(g).exists() ? " · Quick resume ready" : "") + graphics + " · Hold for saves", 12, 0xffb9a8d9));
            row.setOnClickListener(new View.OnClickListener() { public void onClick(View v) { start(g); } });
            row.setOnLongClickListener(new View.OnLongClickListener() { public boolean onLongClick(View v) { options(g); return true; } });
            add(column, row, 12);
        }
        add(column, button("Licences", new Runnable() { public void run() { licences(); } }), 24);
        ScrollView scroll = new ScrollView(this);
        scroll.setBackgroundColor(0xff160d29);
        scroll.setFitsSystemWindows(true);
        scroll.addView(column);
        setContentView(scroll);
        scheduleAutomaticGraphicsCheck();
    }

    private void options(final Saves.Game g) {
        final boolean emerald = EMERALD_REVISION.equals(g.key);
        String[] items = emerald
            ? new String[] {"Export .sav", "Import .sav", "Start from in-game save", "Delete game and saves", "Check GitHub for 3D graphics", "Import 3D graphics pack", "Preview 3D world"}
            : new String[] {"Export .sav", "Import .sav", "Start from in-game save", "Delete game and saves"};
        new AlertDialog.Builder(this).setTitle(g.title).setItems(items, new DialogInterface.OnClickListener() { public void onClick(DialogInterface dialog, int which) {
            chosen = g;
            if (which == 0) {
                if (!saves.battery(g).exists()) { say("There's no in-game save yet. Save inside the game first."); return; }
                Intent i = new Intent(Intent.ACTION_CREATE_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE)
                    .setType("application/octet-stream").putExtra(Intent.EXTRA_TITLE, g.title + ".sav");
                startActivityForResult(i, SAVE_OUT);
            } else if (which == 1) {
                confirm("Replace this game's save? The current one will be overwritten.", new Runnable() { public void run() { pick(SAVE_IN); } });
            } else if (which == 2) {
                confirm("Discard the quick resume?", new Runnable() { public void run() { saves.resume(g).delete(); showLibrary(); } });
            } else if (which == 3) {
                confirm("Delete " + g.title + " and its saves from this app?", new Runnable() { public void run() { saves.delete(g); showLibrary(); } });
            } else if (which == 4) {
                confirmGraphicsCheck(g);
            } else if (which == 5) {
                pick(GRAPHICS_PACK);
            } else if (which == 6) {
                preview3D(g);
            }
        } }).show();
    }


    private void scheduleAutomaticGraphicsCheck() {
        if (automaticGraphicsStarted || player != null || !GraphicsPackUpdater.isUnmeteredWifi(this)) return;
        Saves.Game emerald = null;
        for (Saves.Game game : saves.list()) {
            if (EMERALD_REVISION.equals(game.key)) { emerald = game; break; }
        }
        if (emerald == null) return;
        SharedPreferences preferences = getSharedPreferences("graphics-updates", MODE_PRIVATE);
        String key = "last-check-" + emerald.key;
        long now = System.currentTimeMillis() / 1000L;
        if (now - preferences.getLong(key, 0) < 86400L) return;
        final Saves.Game target = emerald;
        automaticGraphicsStarted = true;
        preferences.edit().putLong(key, now).apply();
        graphicsWorker.execute(new Runnable() {
            @Override public void run() {
                try {
                    GraphicsPackUpdater.Outcome outcome = GraphicsPackUpdater.checkAndInstall(
                        getApplicationContext(), getFilesDir(), target.key, true, null);
                    if (outcome.installed) {
                        mainHandler.post(new Runnable() {
                            @Override public void run() {
                                say("Official Emerald 3D graphics downloaded over Wi-Fi.");
                                if (player == null) showLibrary();
                            }
                        });
                    }
                } catch (Exception ignored) {
                    // Offline, interrupted, low-storage and verification failures are retried
                    // on a later daily check. The previous active generation is left untouched.
                }
            }
        });
    }

    private void confirmGraphicsCheck(final Saves.Game game) {
        confirm("Check the official graphics catalog and install a newer Emerald pack? "
            + "The download can be several hundred megabytes. Automatic downloads use unmetered Wi-Fi only; "
            + "this manual check uses your current connection.", new Runnable() {
                @Override public void run() { startManualGraphicsCheck(game); }
            });
    }

    private void startManualGraphicsCheck(final Saves.Game game) {
        if (manualGraphicsRunning) { say("A graphics download is already running."); return; }
        manualGraphicsRunning = true;
        final ProgressDialog progress = new ProgressDialog(this);
        progress.setTitle("3D graphics");
        progress.setMessage("Verifying the official graphics catalog…");
        progress.setProgressStyle(ProgressDialog.STYLE_HORIZONTAL);
        progress.setIndeterminate(true);
        progress.setMax(1000);
        progress.setCancelable(false);
        progress.show();
        graphicsWorker.execute(new Runnable() {
            @Override public void run() {
                GraphicsPackUpdater.Outcome outcome = null;
                String failure = null;
                try {
                    outcome = GraphicsPackUpdater.checkAndInstall(
                        getApplicationContext(), getFilesDir(), game.key, false,
                        new GraphicsPackUpdater.Listener() {
                            @Override public void onProgress(final long transferred, final long total,
                                                             final String currentPart) {
                                mainHandler.post(new Runnable() {
                                    @Override public void run() {
                                        if (!progress.isShowing()) return;
                                        progress.setIndeterminate(false);
                                        progress.setMax(1000);
                                        progress.setProgress(total <= 0 ? 0
                                            : (int) Math.min(1000L, transferred * 1000L / total));
                                        progress.setMessage("Downloading official graphics pack…");
                                    }
                                });
                            }
                        });
                } catch (Exception e) {
                    failure = e.getMessage() == null ? "Graphics download failed." : e.getMessage();
                }
                final GraphicsPackUpdater.Outcome result = outcome;
                final String error = failure;
                mainHandler.post(new Runnable() {
                    @Override public void run() {
                        manualGraphicsRunning = false;
                        if (progress.isShowing()) progress.dismiss();
                        if (error != null) say(error);
                        else if (result != null) {
                            say(result.message);
                            if (result.installed) showLibrary();
                        }
                    }
                });
            }
        });
    }

    private void preview3D(Saves.Game game) {
        File root = EnhancedPackStore.activeRoot(getFilesDir(), game.key);
        if (root == null) { say("Use “Check GitHub for 3D graphics” on an unmetered Wi-Fi connection, or import a matching pack."); return; }
        startActivity(new Intent(this, EnhancedPreviewActivity.class).putExtra("revision", game.key));
    }

    private void confirm(String message, final Runnable yes) {
        new AlertDialog.Builder(this).setMessage(message).setNegativeButton("Cancel", null)
            .setPositiveButton("OK", new DialogInterface.OnClickListener() { public void onClick(DialogInterface dialog, int w) { yes.run(); } }).show();
    }

    private void say(String message) { Toast.makeText(this, message, Toast.LENGTH_LONG).show(); }

    private void pick(int request) {
        startActivityForResult(new Intent(Intent.ACTION_OPEN_DOCUMENT).addCategory(Intent.CATEGORY_OPENABLE).setType("*/*"), request);
    }

    private String name(Uri uri) {
        try (Cursor c = getContentResolver().query(uri, new String[]{OpenableColumns.DISPLAY_NAME}, null, null, null)) {
            if (c != null && c.moveToFirst() && c.getString(0) != null) return c.getString(0);
        }
        String last = uri.getLastPathSegment();
        return last == null ? "" : last;
    }

    @Override protected void onActivityResult(int request, int result, Intent data) {
        if (result != RESULT_OK || data == null || data.getData() == null) return;
        Uri uri = data.getData();
        try {
            if (request == ROM) {
                try (InputStream in = getContentResolver().openInputStream(uri)) { saves.add(in, name(uri), CORE); }
            } else if (request == SAVE_IN && chosen != null) {
                try (InputStream in = getContentResolver().openInputStream(uri)) { saves.importBattery(chosen, in); }
                say("Save imported.");
            } else if (request == SAVE_OUT && chosen != null) {
                try (OutputStream out = getContentResolver().openOutputStream(uri, "wt")) {
                    Files.copy(saves.battery(chosen).toPath(), out);
                }
                say("Save exported.");
            } else if (request == GRAPHICS_PACK && chosen != null) {
                File root = new EnhancedPackStore(getFilesDir()).install(getContentResolver(), uri, chosen.key);
                say("3D graphics pack verified and installed.");
                startActivity(new Intent(this, EnhancedPreviewActivity.class).putExtra("revision", chosen.key));
            }
        } catch (IOException | SecurityException e) {
            say(e.getMessage());
        }
        if (player == null) showLibrary();
    }

    private void addSample() {
        try (InputStream in = getAssets().open("sample/Sunseed.gba")) {
            saves.add(in, "Sunseed.gba", CORE);
        } catch (IOException e) { say(e.getMessage()); }
        showLibrary();
    }

    private void licences() {
        StringBuilder all = new StringBuilder();
        try {
            for (String f : getAssets().list("licences")) {
                try (InputStream in = getAssets().open("licences/" + f)) {
                    all.append(f).append("\n\n").append(new String(Saves.read(in, 1 << 20), "UTF-8")).append("\n\n");
                }
            }
        } catch (IOException e) { all.append(e.getMessage()); }
        ScrollView s = new ScrollView(this);
        TextView t = text(all.toString(), 11, 0xffdddddd);
        t.setPadding(dp(20), dp(12), dp(20), dp(12));
        s.addView(t);
        new AlertDialog.Builder(this).setTitle("Licences").setView(s).setPositiveButton("Close", null).show();
    }

    // Playing

    private void start(Saves.Game g) {
        if (session != null) return;
        try {
            session = new Session(saves, g);
            player = new Player(this, session, new Runnable() { public void run() { stop(); } });
        } catch (IOException | org.json.JSONException e) {
            if (session != null) Core.close();
            session = null;
            say(e.getMessage());
            return;
        }
        playing = g.key;
        immersive(true);
        setContentView(player);
        player.requestFocus();
        if (session.notice != null) say(session.notice);
        if (resumed) player.resume();
    }

    private void stop() {
        if (session == null) return;
        player.pause();
        try { session.close(); } catch (IOException e) { say("Quick resume wasn't saved: " + e.getMessage()); }
        session = null;
        player = null;
        playing = null;
        showLibrary();
    }

    private void immersive(boolean on) {
        getWindow().getDecorView().setSystemUiVisibility(on
            ? View.SYSTEM_UI_FLAG_FULLSCREEN | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION | View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
            : 0);
    }

    @Override public void onWindowFocusChanged(boolean focus) {
        super.onWindowFocusChanged(focus);
        if (focus && player != null) immersive(true);
    }

    @Override protected void onResume() {
        super.onResume();
        resumed = true;
        if (player != null) player.resume();
        else scheduleAutomaticGraphicsCheck();
    }

    @Override protected void onPause() {
        resumed = false;
        if (player != null) {
            player.pause();
            try { session.save(); } catch (IOException e) { say("Quick resume wasn't saved: " + e.getMessage()); }
        }
        super.onPause();
    }

    @Override protected void onDestroy() {
        // The core is process-wide, so release it with the activity that owns it. onPause has saved.
        if (session != null) { player.pause(); Core.close(); session = null; player = null; }
        super.onDestroy();
    }

    @Override public void onBackPressed() {
        if (session != null) stop(); else super.onBackPressed();
    }
}
