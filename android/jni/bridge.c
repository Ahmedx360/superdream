// JNI bridge over the upstream driver (ios/Platform/Core, MIT).
#include <jni.h>
#include <pthread.h>
#include "GameCore.h"

// The driver allows one owner at a time. Java calls arrive from the emulation, audio and UI threads.
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
#define FN(ret, name) JNIEXPORT ret JNICALL Java_app_console_Core_##name

FN(jint, boot)(JNIEnv *e, jclass c, jstring rom, jstring save) {
  const char *r = (*e)->GetStringUTFChars(e, rom, 0), *s = (*e)->GetStringUTFChars(e, save, 0);
  pthread_mutex_lock(&lock);
  int size = gameBoot(r, s);
  pthread_mutex_unlock(&lock);
  (*e)->ReleaseStringUTFChars(e, rom, r);
  (*e)->ReleaseStringUTFChars(e, save, s);
  return size;
}
FN(jboolean, recognizes)(JNIEnv *e, jclass c, jstring rom) {
  const char *r = (*e)->GetStringUTFChars(e, rom, 0);
  bool ok = gameRecognizes(r);
  (*e)->ReleaseStringUTFChars(e, rom, r);
  return ok;
}
FN(void, close)(JNIEnv *e, jclass c) { pthread_mutex_lock(&lock); gameClose(); gameClearAudio(); pthread_mutex_unlock(&lock); }
FN(jint, width)(JNIEnv *e, jclass c) { return gameWidth(); }
FN(jint, height)(JNIEnv *e, jclass c) { return gameHeight(); }
FN(jdouble, rate)(JNIEnv *e, jclass c) { return gameRate(); }
// Run one frame and copy the picture as ARGB_8888 ints.
FN(void, step)(JNIEnv *e, jclass c, jint keys, jintArray out) {
  pthread_mutex_lock(&lock);
  gameStep(keys);
  int n = gameWidth() * gameHeight();
  if ((*e)->GetArrayLength(e, out) >= n) {
    jint *dst = (*e)->GetPrimitiveArrayCritical(e, out, 0);
    const uint32_t *src = gameVideo();
    for (int i = 0; i < n; i++) { uint32_t p = src[i];   // core order is R,G,B,x in memory
      dst[i] = (jint)(0xff000000u | (p & 0xff) << 16 | (p & 0xff00) | (p >> 16 & 0xff)); }
    (*e)->ReleasePrimitiveArrayCritical(e, out, dst, 0);
  }
  pthread_mutex_unlock(&lock);
}
// Interleaved stereo PCM. Returns nothing: short supply is filled with silence by the driver.
FN(void, audio)(JNIEnv *e, jclass c, jshortArray out) {
  float l[512], r[512];
  int frames = (*e)->GetArrayLength(e, out) / 2;
  if (frames > 512) frames = 512;
  gameAudio(l, r, frames);
  jshort pcm[1024];
  for (int i = 0; i < frames; i++) { pcm[2*i] = (jshort)(l[i] * 32767.f); pcm[2*i+1] = (jshort)(r[i] * 32767.f); }
  (*e)->SetShortArrayRegion(e, out, 0, frames * 2, pcm);
}
FN(jbyteArray, saveState)(JNIEnv *e, jclass c, jint size) {
  jbyteArray a = (*e)->NewByteArray(e, size);
  if (!a) return 0;
  jbyte *p = (*e)->GetByteArrayElements(e, a, 0);
  pthread_mutex_lock(&lock);
  bool ok = gameSave(p);
  pthread_mutex_unlock(&lock);
  (*e)->ReleaseByteArrayElements(e, a, p, 0);
  return ok ? a : 0;
}
FN(jboolean, restore)(JNIEnv *e, jclass c, jbyteArray a) {
  jsize n = (*e)->GetArrayLength(e, a);
  jbyte *p = (*e)->GetByteArrayElements(e, a, 0);
  pthread_mutex_lock(&lock);
  bool ok = gameRestore(p, n);
  pthread_mutex_unlock(&lock);
  (*e)->ReleaseByteArrayElements(e, a, p, JNI_ABORT);
  return ok;
}
