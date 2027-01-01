package app.console;

import android.content.Context;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.opengl.GLES30;
import android.opengl.GLSurfaceView;
import android.opengl.GLUtils;
import android.opengl.Matrix;
import android.view.MotionEvent;
import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.nio.ByteBuffer;
import java.nio.ByteOrder;
import java.nio.FloatBuffer;
import java.util.ArrayList;
import java.util.List;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

/**
 * Android OpenGL ES 3 renderer for the static scene geometry in an iOS Emerald
 * base graphics pack. The packed 20-byte vertex ABI and scene chunk offsets
 * match ios/Rendering/MetalCore/Mesh.h and TownAssets in Renderer.swift.
 */
final class EnhancedSceneView extends GLSurfaceView {
    interface ErrorListener { void onRenderError(String message); }
    private final SceneRenderer scene;

    EnhancedSceneView(Context context, File root, ErrorListener errors) {
        super(context);
        setEGLContextClientVersion(3);
        setEGLConfigChooser(8, 8, 8, 8, 16, 0);
        setPreserveEGLContextOnPause(true);
        scene = new SceneRenderer(root, errors);
        setRenderer(scene);
        setRenderMode(GLSurfaceView.RENDERMODE_CONTINUOUSLY);
        setFocusable(true);
    }

    void resetCamera() { queueEvent(new Runnable() { @Override public void run() { scene.resetCamera(); } }); }

    private float lastX, lastY, lastSpan;
    private boolean pinching;
    @Override public boolean onTouchEvent(MotionEvent e) {
        int action = e.getActionMasked();
        if (action == MotionEvent.ACTION_DOWN) {
            lastX = e.getX(); lastY = e.getY(); pinching = false; return true;
        }
        if (action == MotionEvent.ACTION_POINTER_DOWN && e.getPointerCount() >= 2) {
            lastSpan = span(e); pinching = true; return true;
        }
        if (action == MotionEvent.ACTION_MOVE) {
            if (e.getPointerCount() >= 2) {
                float next = span(e);
                if (lastSpan > 1 && next > 1) {
                    final float ratio = lastSpan / next;
                    queueEvent(new Runnable() { @Override public void run() { scene.zoom(ratio); } });
                }
                lastSpan = next; pinching = true;
            } else if (!pinching) {
                final float dx = e.getX() - lastX, dy = e.getY() - lastY;
                queueEvent(new Runnable() { @Override public void run() { scene.orbit(dx, dy); } });
                lastX = e.getX(); lastY = e.getY();
            }
            return true;
        }
        if (action == MotionEvent.ACTION_POINTER_UP) {
            int remaining = e.getActionIndex() == 0 ? 1 : 0;
            if (remaining < e.getPointerCount()) { lastX = e.getX(remaining); lastY = e.getY(remaining); }
            lastSpan = 0; pinching = false; return true;
        }
        if (action == MotionEvent.ACTION_UP || action == MotionEvent.ACTION_CANCEL) {
            pinching = false; performClick(); return true;
        }
        return true;
    }
    @Override public boolean performClick() { super.performClick(); return true; }
    private static float span(MotionEvent e) {
        float dx = e.getX(0) - e.getX(1), dy = e.getY(0) - e.getY(1);
        return (float) Math.sqrt(dx * dx + dy * dy);
    }

    private static final class SceneRenderer implements GLSurfaceView.Renderer {
        private static final int STRIDE = 20;
        private static final String VERTEX =
            "#version 300 es\n" +
            "layout(location=0) in vec3 aPosition;\n" +
            "layout(location=1) in vec2 aUv;\n" +
            "layout(location=2) in vec3 aNormal;\n" +
            "layout(location=3) in vec3 aColor;\n" +
            "uniform mat4 uMvp;\n" +
            "out vec2 vUv; out vec3 vNormal; out vec3 vColor; out vec3 vWorld;\n" +
            "void main(){ vec3 p=aPosition*(1.0/768.0); vWorld=p; vUv=aUv*(1.0/1024.0); " +
            "vNormal=normalize(aNormal-vec3(128.0)); vec3 c=aColor*(255.0/160.0); " +
            "vColor=c*c; gl_Position=uMvp*vec4(p,1.0); }\n";
        private static final String FRAGMENT =
            "#version 300 es\nprecision highp float;\n" +
            "in vec2 vUv; in vec3 vNormal; in vec3 vColor; in vec3 vWorld;\n" +
            "uniform sampler2D uTexture; uniform int uHasTexture; uniform vec3 uLight;\n" +
            "uniform vec3 uEye; uniform float uFogNear; uniform float uFogFar;\n" +
            "out vec4 outColor;\n" +
            "void main(){ vec3 base=max(vColor,vec3(0.0)); " +
            "if(uHasTexture==1) base*=texture(uTexture,vec2(vUv.x,1.0-vUv.y)).rgb; " +
            "vec3 n=normalize(vNormal); float diffuse=max(dot(n,normalize(uLight)),0.0); " +
            "float wrap=max(0.0,dot(n,normalize(uLight))*0.5+0.5); " +
            "vec3 color=base*(0.27+0.60*diffuse+0.18*wrap); " +
            "float distanceToEye=length(uEye-vWorld); " +
            "float fog=smoothstep(uFogNear,uFogFar,distanceToEye); " +
            "color=mix(color,vec3(0.20,0.30,0.40),fog*0.56); " +
            "outColor=vec4(color,1.0); }\n";

        private final File root;
        private final ErrorListener errors;
        private int program, meshBuffer;
        private int[] textures = new int[0];
        private final List<Chunk> chunks = new ArrayList<>();
        private final float[] projection = new float[16], view = new float[16], mvp = new float[16];
        private final float[] eye = new float[3];
        private int mvpLocation, textureLocation, hasTextureLocation, lightLocation, eyeLocation, fogNearLocation, fogFarLocation;
        private float centerX, centerY, centerZ, boundsRadius = 20, yaw = 0.72f, pitch = 0.72f, distance = 1;
        private int width = 1, height = 1;
        private boolean loaded, failed;
        private ByteBuffer vertexBytes;
        private int textureCount = 1;

        SceneRenderer(File root, ErrorListener errors) { this.root = root; this.errors = errors; }

        @Override public void onSurfaceCreated(javax.microedition.khronos.opengles.GL10 unused,
                                               javax.microedition.khronos.egl.EGLConfig config) {
            chunks.clear(); loaded = false; failed = false; meshBuffer = 0;
            GLES30.glClearColor(0.08f, 0.12f, 0.17f, 1);
            GLES30.glEnable(GLES30.GL_DEPTH_TEST);
            GLES30.glDepthFunc(GLES30.GL_LEQUAL);
            GLES30.glDisable(GLES30.GL_CULL_FACE);
            try {
                program = link(VERTEX, FRAGMENT);
                mvpLocation = GLES30.glGetUniformLocation(program, "uMvp");
                textureLocation = GLES30.glGetUniformLocation(program, "uTexture");
                hasTextureLocation = GLES30.glGetUniformLocation(program, "uHasTexture");
                lightLocation = GLES30.glGetUniformLocation(program, "uLight");
                eyeLocation = GLES30.glGetUniformLocation(program, "uEye");
                fogNearLocation = GLES30.glGetUniformLocation(program, "uFogNear");
                fogFarLocation = GLES30.glGetUniformLocation(program, "uFogFar");
                loadScene();
                loaded = true;
            } catch (Exception e) {
                failed = true;
                if (errors != null) errors.onRenderError(e.getMessage() == null ? "Could not load the 3D scene." : e.getMessage());
            }
        }

        private void loadScene() throws IOException, JSONException {
            File manifest = new File(root, "scene.json");
            JSONObject scene = new JSONObject(readText(manifest, 8 << 20));
            int declaredBytes = scene.getInt("bytes");
            File mesh = new File(root, "scene.bin");
            if (declaredBytes <= 0 || declaredBytes > (256 << 20) || mesh.length() != declaredBytes) {
                throw new IOException("The scene mesh size is not supported by this Android device.");
            }
            byte[] raw = readBytes(mesh, declaredBytes);
            JSONArray items = scene.getJSONArray("chunks");
            textureCount = scene.getInt("textures");
            if (textureCount < 1 || textureCount > 256) throw new IOException("The scene texture table is invalid.");
            float left = Float.POSITIVE_INFINITY, right = Float.NEGATIVE_INFINITY;
            float near = Float.POSITIVE_INFINITY, far = Float.NEGATIVE_INFINITY, top = 0;
            for (int i = 0; i < items.length(); i++) {
                JSONObject item = items.getJSONObject(i);
                Chunk c = new Chunk(item);
                long vertexEnd = c.vertex + (long)c.stride * c.poses;
                long indexEnd = (long)c.start + (long)c.count * 4;
                if (c.vertex < 0 || c.stride < STRIDE || c.stride % STRIDE != 0
                    || c.poses < 1 || vertexEnd > raw.length || c.start < 0
                    || c.count < 3 || c.count % 3 != 0 || c.count > 2_000_000
                    || indexEnd > raw.length || c.tex < 0 || c.tex >= textureCount) {
                    throw new IOException("A scene mesh section has invalid offsets.");
                }
                int vertices = c.stride / STRIDE;
                for (int n = 0; n < c.count; n++) {
                    long p = (long)c.start + (long)n * 4;
                    long index = ((long)raw[(int)p] & 255) | (((long)raw[(int)p + 1] & 255) << 8)
                        | (((long)raw[(int)p + 2] & 255) << 16) | (((long)raw[(int)p + 3] & 255) << 24);
                    if (index >= vertices) throw new IOException("A scene mesh index is out of range.");
                }
                chunks.add(c);
                if (c.actor == 0) {
                    left = Math.min(left, c.left); right = Math.max(right, c.right);
                    near = Math.min(near, c.near); far = Math.max(far, c.far);
                    top = Math.max(top, c.top);
                }
            }
            if (chunks.isEmpty() || !Float.isFinite(left) || !Float.isFinite(right)
                || !Float.isFinite(near) || !Float.isFinite(far)) throw new IOException("The graphics pack has no static world geometry.");
            centerX = (left + right) * 0.5f;
            centerZ = (near + far) * 0.5f;
            centerY = Math.max(0.25f, top * 0.22f);
            boundsRadius = Math.max(4, Math.max(right - left, Math.max(far - near, top)) * 0.62f);
            distance = boundsRadius * 2.8f;

            vertexBytes = ByteBuffer.allocateDirect(raw.length).order(ByteOrder.nativeOrder());
            vertexBytes.put(raw).position(0);
            int[] buffers = new int[1];
            GLES30.glGenBuffers(1, buffers, 0);
            meshBuffer = buffers[0];
            GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, meshBuffer);
            GLES30.glBufferData(GLES30.GL_ARRAY_BUFFER, raw.length, vertexBytes, GLES30.GL_STATIC_DRAW);
            GLES30.glBindBuffer(GLES30.GL_ELEMENT_ARRAY_BUFFER, meshBuffer);

            textures = new int[textureCount];
            GLES30.glGenTextures(textureCount, textures, 0);
            for (int id = 0; id < textureCount; id++) {
                GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, textures[id]);
                GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MIN_FILTER, GLES30.GL_LINEAR_MIPMAP_LINEAR);
                GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_MAG_FILTER, GLES30.GL_LINEAR);
                GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_WRAP_S, GLES30.GL_REPEAT);
                GLES30.glTexParameteri(GLES30.GL_TEXTURE_2D, GLES30.GL_TEXTURE_WRAP_T, GLES30.GL_REPEAT);
                ByteBuffer white = ByteBuffer.allocateDirect(4).order(ByteOrder.nativeOrder());
                white.put(new byte[] {(byte)255,(byte)255,(byte)255,(byte)255}).position(0);
                GLES30.glTexImage2D(GLES30.GL_TEXTURE_2D, 0, GLES30.GL_RGBA, 1, 1, 0, GLES30.GL_RGBA,
                    GLES30.GL_UNSIGNED_BYTE, white);
                if (id > 0) {
                    File image = new File(root, "t" + id + ".png");
                    if (image.isFile()) {
                        Bitmap bitmap = BitmapFactory.decodeFile(image.getAbsolutePath());
                        if (bitmap != null) {
                            GLUtils.texImage2D(GLES30.GL_TEXTURE_2D, 0, bitmap, 0);
                            GLES30.glGenerateMipmap(GLES30.GL_TEXTURE_2D);
                            bitmap.recycle();
                        }
                    }
                }
                GLES30.glGenerateMipmap(GLES30.GL_TEXTURE_2D);
            }
        }

        @Override public void onSurfaceChanged(javax.microedition.khronos.opengles.GL10 unused, int w, int h) {
            width = Math.max(1, w); height = Math.max(1, h);
            GLES30.glViewport(0, 0, width, height);
            Matrix.perspectiveM(projection, 0, 43f, (float)width / height, 0.1f, Math.max(1000f, distance * 12f));
        }

        @Override public void onDrawFrame(javax.microedition.khronos.opengles.GL10 unused) {
            GLES30.glClear(GLES30.GL_COLOR_BUFFER_BIT | GLES30.GL_DEPTH_BUFFER_BIT);
            if (!loaded || failed || meshBuffer == 0) return;
            float cp = (float)Math.cos(pitch);
            eye[0] = centerX + distance * cp * (float)Math.sin(yaw);
            eye[1] = centerY + distance * (float)Math.sin(pitch);
            eye[2] = centerZ + distance * cp * (float)Math.cos(yaw);
            Matrix.setLookAtM(view, 0, eye[0], eye[1], eye[2], centerX, centerY, centerZ, 0, 1, 0);
            Matrix.multiplyMM(mvp, 0, projection, 0, view, 0);
            GLES30.glUseProgram(program);
            GLES30.glUniformMatrix4fv(mvpLocation, 1, false, mvp, 0);
            GLES30.glUniform3f(lightLocation, -0.42f, 0.84f, -0.34f);
            GLES30.glUniform3fv(eyeLocation, 1, eye, 0);
            GLES30.glUniform1f(fogNearLocation, boundsRadius * 2.0f);
            GLES30.glUniform1f(fogFarLocation, boundsRadius * 6.0f);
            GLES30.glBindBuffer(GLES30.GL_ARRAY_BUFFER, meshBuffer);
            GLES30.glBindBuffer(GLES30.GL_ELEMENT_ARRAY_BUFFER, meshBuffer);
            GLES30.glEnableVertexAttribArray(0);
            GLES30.glEnableVertexAttribArray(1);
            GLES30.glEnableVertexAttribArray(2);
            GLES30.glEnableVertexAttribArray(3);
            for (Chunk c : chunks) {
                // Actor chunks require the Emerald live-pose, rig and skinning system.
                // Draw the authored static world on Android; never fake animated actors.
                if (c.actor != 0) continue;
                GLES30.glVertexAttribPointer(0, 3, GLES30.GL_SHORT, false, STRIDE, c.vertex);
                GLES30.glVertexAttribPointer(1, 2, GLES30.GL_SHORT, false, STRIDE, c.vertex + 6);
                GLES30.glVertexAttribPointer(2, 3, GLES30.GL_UNSIGNED_BYTE, false, STRIDE, c.vertex + 10);
                GLES30.glVertexAttribPointer(3, 3, GLES30.GL_UNSIGNED_BYTE, true, STRIDE, c.vertex + 14);
                int tex = c.tex > 0 && c.tex < textures.length ? c.tex : 0;
                GLES30.glActiveTexture(GLES30.GL_TEXTURE0);
                GLES30.glBindTexture(GLES30.GL_TEXTURE_2D, textures[tex]);
                GLES30.glUniform1i(textureLocation, 0);
                GLES30.glUniform1i(hasTextureLocation, tex == 0 ? 0 : 1);
                GLES30.glDrawElements(GLES30.GL_TRIANGLES, c.count, GLES30.GL_UNSIGNED_INT, c.start);
            }
            GLES30.glDisableVertexAttribArray(0);
            GLES30.glDisableVertexAttribArray(1);
            GLES30.glDisableVertexAttribArray(2);
            GLES30.glDisableVertexAttribArray(3);
        }

        void orbit(float dx, float dy) {
            yaw += dx * 0.008f;
            pitch = clamp(pitch + dy * 0.006f, 0.18f, 1.38f);
        }
        void zoom(float factor) { distance = clamp(distance * factor, boundsRadius * 0.45f, boundsRadius * 12f); }
        void resetCamera() { yaw = 0.72f; pitch = 0.72f; distance = boundsRadius * 2.8f; }

        private static int link(String vertex, String fragment) throws IOException {
            int vs = compile(GLES30.GL_VERTEX_SHADER, vertex);
            int fs = compile(GLES30.GL_FRAGMENT_SHADER, fragment);
            int program = GLES30.glCreateProgram();
            GLES30.glAttachShader(program, vs); GLES30.glAttachShader(program, fs);
            GLES30.glLinkProgram(program);
            int[] status = new int[1]; GLES30.glGetProgramiv(program, GLES30.GL_LINK_STATUS, status, 0);
            String log = GLES30.glGetProgramInfoLog(program);
            GLES30.glDeleteShader(vs); GLES30.glDeleteShader(fs);
            if (status[0] == 0) { GLES30.glDeleteProgram(program); throw new IOException("3D shader link failed: " + log); }
            return program;
        }
        private static int compile(int type, String source) throws IOException {
            int shader = GLES30.glCreateShader(type);
            GLES30.glShaderSource(shader, source); GLES30.glCompileShader(shader);
            int[] status = new int[1]; GLES30.glGetShaderiv(shader, GLES30.GL_COMPILE_STATUS, status, 0);
            if (status[0] == 0) {
                String log = GLES30.glGetShaderInfoLog(shader); GLES30.glDeleteShader(shader);
                throw new IOException("3D shader compilation failed: " + log);
            }
            return shader;
        }
        private static String readText(File file, int limit) throws IOException {
            try (FileInputStream in = new FileInputStream(file)) { return new String(Saves.read(in, limit), "UTF-8"); }
        }
        private static byte[] readBytes(File file, int expected) throws IOException {
            byte[] bytes = new byte[expected];
            try (FileInputStream in = new FileInputStream(file)) {
                int at = 0;
                while (at < expected) {
                    int n = in.read(bytes, at, expected - at);
                    if (n < 0) throw new IOException("The scene mesh is truncated.");
                    if (n > 0) at += n;
                }
                if (in.read() != -1) throw new IOException("The scene mesh contains trailing bytes.");
            }
            return bytes;
        }
        private static float clamp(float x, float low, float high) { return Math.max(low, Math.min(high, x)); }

        private static final class Chunk {
            final int start, count, vertex, stride, poses, tex, material, actor;
            final float left, right, near, far, top;
            Chunk(JSONObject j) throws JSONException {
                start=j.getInt("start"); count=j.getInt("count"); vertex=j.getInt("vertex");
                stride=j.getInt("stride"); poses=j.getInt("poses"); tex=j.getInt("tex");
                material=j.getInt("material"); actor=j.getInt("actor");
                left=(float)j.getDouble("left"); right=(float)j.getDouble("right");
                near=(float)j.getDouble("near"); far=(float)j.getDouble("far");
                top=(float)j.getDouble("top");
            }
        }
    }
}
