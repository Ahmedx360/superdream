package app.console;

import android.app.Activity;
import android.app.ActivityManager;
import android.graphics.Color;
import android.graphics.Typeface;
import android.os.Bundle;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.TextView;
import android.widget.Toast;
import java.io.File;

/** Standalone orbit/pinch preview for the static Emerald world mesh in an installed base pack. */
public final class EnhancedPreviewActivity extends Activity {
    private EnhancedSceneView scene;

    private int dp(float value) { return Math.round(value * getResources().getDisplayMetrics().density); }

    @Override protected void onCreate(Bundle state) {
        super.onCreate(state);
        String revision = getIntent().getStringExtra("revision");
        ActivityManager manager = (ActivityManager) getSystemService(ACTIVITY_SERVICE);
        if (manager == null || manager.getDeviceConfigurationInfo().reqGlEsVersion < 0x00030000) {
            Toast.makeText(this, "This device does not support OpenGL ES 3.0.", Toast.LENGTH_LONG).show();
            finish();
            return;
        }
        File root = EnhancedPackStore.activeRoot(getFilesDir(), revision);
        if (root == null) {
            Toast.makeText(this, "Import a matching Emerald graphics pack first.", Toast.LENGTH_LONG).show();
            finish();
            return;
        }

        FrameLayout page = new FrameLayout(this);
        page.setBackgroundColor(Color.rgb(14, 20, 29));
        scene = new EnhancedSceneView(this, root, new EnhancedSceneView.ErrorListener() {
            @Override public void onRenderError(final String message) {
                runOnUiThread(new Runnable() {
                    @Override public void run() {
                        Toast.makeText(EnhancedPreviewActivity.this, message, Toast.LENGTH_LONG).show();
                    }
                });
            }
        });
        page.addView(scene, new FrameLayout.LayoutParams(-1, -1));

        LinearLayout header = new LinearLayout(this);
        header.setOrientation(LinearLayout.HORIZONTAL);
        header.setGravity(Gravity.CENTER_VERTICAL);
        header.setPadding(dp(12), dp(8), dp(12), dp(8));
        header.setBackgroundColor(0xcc171321);
        TextView title = new TextView(this);
        title.setText("Emerald · 3D world");
        title.setTextColor(Color.WHITE);
        title.setTextSize(17);
        title.setTypeface(Typeface.DEFAULT, Typeface.BOLD);
        header.addView(title, new LinearLayout.LayoutParams(0, -2, 1));
        Button reset = new Button(this);
        reset.setText("Reset view");
        reset.setAllCaps(false);
        reset.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) { scene.resetCamera(); }
        });
        header.addView(reset);
        Button close = new Button(this);
        close.setText("Close");
        close.setAllCaps(false);
        close.setOnClickListener(new View.OnClickListener() {
            @Override public void onClick(View v) { finish(); }
        });
        header.addView(close);
        FrameLayout.LayoutParams hp = new FrameLayout.LayoutParams(-1, -2, Gravity.TOP);
        page.addView(header, hp);

        TextView help = new TextView(this);
        help.setText("Drag to orbit  ·  Pinch to zoom  ·  Static world geometry preview");
        help.setTextColor(0xffe8e2f2);
        help.setTextSize(12);
        help.setGravity(Gravity.CENTER);
        help.setPadding(dp(10), dp(8), dp(10), dp(8));
        help.setBackgroundColor(0xcc171321);
        FrameLayout.LayoutParams fp = new FrameLayout.LayoutParams(-1, -2, Gravity.BOTTOM);
        page.addView(help, fp);
        setContentView(page);
    }

    @Override protected void onResume() {
        super.onResume();
        if (scene != null) scene.onResume();
    }
    @Override protected void onPause() {
        if (scene != null) scene.onPause();
        super.onPause();
    }
}
