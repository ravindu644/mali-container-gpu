/* Zink on PanVK, smallest test: EGL surfaceless, an FBO, read back what was drawn.
 * Build in the guest: gcc -O1 zink-probe.c /usr/lib/aarch64-linux-gnu/libEGL.so.1
 *   /usr/lib/aarch64-linux-gnu/libGLESv2.so.2 -o zink-probe
 * No GL headers in the guest, so the few names it needs are declared here. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

typedef void *EGLDisplay, *EGLConfig, *EGLContext;
typedef int EGLint;
typedef unsigned int EGLBoolean, EGLenum, GLuint, GLenum, GLbitfield;
typedef int GLint, GLsizei;
typedef float GLfloat;
typedef unsigned char GLubyte;
EGLDisplay eglGetPlatformDisplay(EGLenum, void *, const long *);
EGLBoolean eglInitialize(EGLDisplay, EGLint *, EGLint *);
EGLBoolean eglBindAPI(EGLenum);
EGLBoolean eglChooseConfig(EGLDisplay, const EGLint *, EGLConfig *, EGLint, EGLint *);
EGLContext eglCreateContext(EGLDisplay, EGLConfig, EGLContext, const EGLint *);
EGLBoolean eglMakeCurrent(EGLDisplay, void *, void *, EGLContext);
EGLint eglGetError(void);
const GLubyte *glGetString(GLenum);
void glGenFramebuffers(GLsizei, GLuint *), glBindFramebuffer(GLenum, GLuint);
void glGenRenderbuffers(GLsizei, GLuint *), glBindRenderbuffer(GLenum, GLuint);
void glRenderbufferStorage(GLenum, GLenum, GLsizei, GLsizei);
void glFramebufferRenderbuffer(GLenum, GLenum, GLenum, GLuint);
GLenum glCheckFramebufferStatus(GLenum), glGetError(void);
void glViewport(GLint, GLint, GLsizei, GLsizei), glClearColor(GLfloat, GLfloat, GLfloat, GLfloat);
void glClear(GLbitfield), glFinish(void);
void glReadPixels(GLint, GLint, GLsizei, GLsizei, GLenum, GLenum, void *);
GLuint glCreateShader(GLenum), glCreateProgram(void);
void glShaderSource(GLuint, GLsizei, const char *const *, const GLint *), glCompileShader(GLuint);
void glGetShaderiv(GLuint, GLenum, GLint *), glGetShaderInfoLog(GLuint, GLsizei, GLsizei *, char *);
void glAttachShader(GLuint, GLuint), glLinkProgram(GLuint), glUseProgram(GLuint);
void glGetProgramiv(GLuint, GLenum, GLint *);
void glBindAttribLocation(GLuint, GLuint, const char *);
void glVertexAttribPointer(GLuint, GLint, GLenum, unsigned char, GLsizei, const void *);
void glEnableVertexAttribArray(GLuint), glDisableVertexAttribArray(GLuint), glDrawArrays(GLenum, GLint, GLsizei);

#define W 64
#define H 64

static int fails;

static void expect(const char *what, int x, int y, const GLubyte want[3]) {
  GLubyte p[4] = {0};
  glFinish();
  if (getenv("PROBE_SLEEP_MS")) /* is the GPU done when glFinish says so? */
    usleep(atoi(getenv("PROBE_SLEEP_MS")) * 1000);
  glReadPixels(x, y, 1, 1, 0x1908 /* RGBA */, 0x1401 /* UNSIGNED_BYTE */, p);
  int ok = 1;
  for (int i = 0; i < 3; i++)
    if (p[i] + 8 < want[i] || p[i] > want[i] + 8)
      ok = 0;
  printf("%-4s %-40s got %3d %3d %3d %3d, want %3d %3d %3d (gl error 0x%x)\n", ok ? "ok" : "FAIL", what,
         p[0], p[1], p[2], p[3], want[0], want[1], want[2], glGetError());
  fails += !ok;
}

static GLuint program(const char *vs, const char *fs) {
  const char *src[2] = {vs, fs};
  GLenum type[2] = {0x8B31, 0x8B30};
  GLuint prog = glCreateProgram();
  for (int i = 0; i < 2; i++) {
    GLuint s = glCreateShader(type[i]);
    glShaderSource(s, 1, &src[i], NULL);
    glCompileShader(s);
    GLint ok = 0;
    glGetShaderiv(s, 0x8B81, &ok);
    if (!ok) {
      char log[512] = "";
      glGetShaderInfoLog(s, sizeof(log), NULL, log);
      printf("shader %d does not compile: %s\n", i, log);
    }
    glAttachShader(prog, s);
  }
  glBindAttribLocation(prog, 0, "pos");
  glBindAttribLocation(prog, 1, "col");
  glLinkProgram(prog);
  GLint linked = 0;
  glGetProgramiv(prog, 0x8B82, &linked);
  if (!linked)
    printf("program does not link\n");
  return prog;
}

int main(void) {
  EGLDisplay dpy = eglGetPlatformDisplay(0x31DD /* SURFACELESS_MESA */, NULL, NULL);
  EGLint major, minor, n;
  if (!dpy || !eglInitialize(dpy, &major, &minor)) {
    printf("no EGL display: 0x%x\n", eglGetError());
    return 2;
  }
  eglBindAPI(0x30A0 /* OPENGL_ES_API */);
  const EGLint attribs[] = {0x3040 /* RENDERABLE_TYPE */, 4 /* ES2 */, 0x3038};
  EGLConfig cfg = NULL;
  eglChooseConfig(dpy, attribs, &cfg, 1, &n);
  const EGLint ctx_attribs[] = {0x3098 /* CLIENT_VERSION */, 2, 0x3038};
  EGLContext ctx = eglCreateContext(dpy, n ? cfg : NULL, NULL, ctx_attribs);
  if (!ctx || !eglMakeCurrent(dpy, NULL, NULL, ctx)) {
    printf("no context: 0x%x\n", eglGetError());
    return 2;
  }
  printf("renderer: %s\n", glGetString(0x1F01));

  GLuint fb, rb;
  glGenFramebuffers(1, &fb);
  glBindFramebuffer(0x8D40, fb);
  glGenRenderbuffers(1, &rb);
  glBindRenderbuffer(0x8D41, rb);
  glRenderbufferStorage(0x8D41, 0x8058 /* RGBA8 */, W, H);
  glFramebufferRenderbuffer(0x8D40, 0x8CE0, 0x8D41, rb);
  if (glCheckFramebufferStatus(0x8D40) != 0x8CD5)
    printf("framebuffer incomplete\n");
  glViewport(0, 0, W, H);

  glClearColor(1, 0, 0, 1);
  glClear(0x4000);
  expect("1 clear to red", W / 2, H / 2, (GLubyte[]){255, 0, 0});

  glClearColor(0, 0, 1, 1);
  glClear(0x4000);
  static const GLfloat tri[] = {-1, -1, 3, -1, -1, 3};
  GLuint solid = program("attribute vec2 pos; void main() { gl_Position = vec4(pos, 0.0, 1.0); }",
                         "precision mediump float; void main() { gl_FragColor = vec4(0.0, 1.0, 0.0, 1.0); }");
  glUseProgram(solid);
  glVertexAttribPointer(0, 2, 0x1406 /* FLOAT */, 0, 0, tri);
  glEnableVertexAttribArray(0);
  glDrawArrays(4 /* TRIANGLES */, 0, 3);
  expect("2 a green triangle over blue", W / 2, H / 2, (GLubyte[]){0, 255, 0});

  static const GLfloat col[] = {1, 1, 0, 1, 1, 0, 1, 1, 0};
  GLuint varying = program("attribute vec2 pos; attribute vec3 col; varying vec3 c;"
                           "void main() { c = col; gl_Position = vec4(pos, 0.0, 1.0); }",
                           "precision mediump float; varying vec3 c; void main() { gl_FragColor = vec4(c, 1.0); }");
  glUseProgram(varying);
  glVertexAttribPointer(1, 3, 0x1406, 0, 0, col);
  glEnableVertexAttribArray(1);
  glDrawArrays(4, 0, 3);
  expect("3 a yellow triangle from a varying", W / 2, H / 2, (GLubyte[]){255, 255, 0});
  static const GLubyte yellow[3] = {255, 255, 0};

  /* 4: a varying, one attribute */
  glDisableVertexAttribArray(1);
  glClearColor(0, 0, 1, 1);
  glClear(0x4000);
  glUseProgram(program("attribute vec2 pos; varying vec3 c;"
                       "void main() { c = vec3(1.0, 1.0, 0.0); gl_Position = vec4(pos, 0.0, 1.0); }",
                       "precision mediump float; varying vec3 c; void main() { gl_FragColor = vec4(c, 1.0); }"));
  glDrawArrays(4, 0, 3);
  expect("4 a varying, one attribute", W / 2, H / 2, yellow);

  /* 5: a second attribute, no varying: it moves the triangle */
  static const GLfloat zero[] = {0, 0, 0, 0, 0, 0};
  glClear(0x4000);
  glUseProgram(program("attribute vec2 pos; attribute vec2 col;"
                       "void main() { gl_Position = vec4(pos + col, 0.0, 1.0); }",
                       "precision mediump float; void main() { gl_FragColor = vec4(1.0, 1.0, 0.0, 1.0); }"));
  glVertexAttribPointer(1, 2, 0x1406, 0, 0, zero);
  glEnableVertexAttribArray(1);
  glDrawArrays(4, 0, 3);
  expect("5 a second attribute, no varying", W / 2, H / 2, yellow);

  /* 6: both attributes interleaved in one array */
  static const GLfloat both[] = {-1, -1, 1, 1, 0, 3, -1, 1, 1, 0, -1, 3, 1, 1, 0};
  glClear(0x4000);
  glUseProgram(varying);
  glVertexAttribPointer(0, 2, 0x1406, 0, 5 * sizeof(GLfloat), both);
  glVertexAttribPointer(1, 3, 0x1406, 0, 5 * sizeof(GLfloat), both + 2);
  glDrawArrays(4, 0, 3);
  expect("6 two attributes interleaved, a varying", W / 2, H / 2, yellow);
  return fails ? 1 : 0;
}
