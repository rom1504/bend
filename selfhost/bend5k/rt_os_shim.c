/* rt_os_shim.c — Thin OS/libc syscall shim for Bend-emitted x86-64 runtime.
 * Contains ONLY OS syscalls, libm transcendental ops, and float text format/parse.
 * All heap, RC, ctor/take, closure, Array, Nat/U32/F32, show_val, and IO loop
 * logic lives in pure-Bend-emitted x86-64 machine code (rt_x64.bend -> rt_x64.o).
 */
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

void *b5k_os_mmap(uint64_t bytes) {
  void *p = mmap(NULL, (size_t)bytes, PROT_READ | PROT_WRITE,
                 MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE, -1, 0);
  return p == MAP_FAILED ? NULL : p;
}

void *b5k_os_alloc(uint64_t bytes) {
  return malloc(bytes ? (size_t)bytes : 1u);
}

void b5k_os_free(void *ptr) {
  free(ptr);
}

int64_t b5k_os_write_fd(int fd, const void *buf, uint64_t len) {
  const uint8_t *p = (const uint8_t *)buf;
  uint64_t at = 0;
  while (at < len) {
    ssize_t n;
    do {
      n = write(fd, p + at, (size_t)(len - at));
    } while (n < 0 && errno == EINTR);
    if (n < 0) return -(int64_t)errno;
    if (n == 0) return -(int64_t)EIO;
    at += (uint64_t)n;
  }
  return (int64_t)at;
}

int64_t b5k_os_open(const char *path, int flags) {
  int fd;
  do {
    fd = open(path, flags, 0644);
  } while (fd < 0 && errno == EINTR);
  return fd < 0 ? -(int64_t)errno : (int64_t)fd;
}

int64_t b5k_os_read_fd(int fd, void *buf, uint64_t max_len, int line_mode) {
  uint8_t *p = (uint8_t *)buf;
  uint64_t at = 0;
  while (at < max_len) {
    size_t want = line_mode ? 1u : (size_t)(max_len - at);
    ssize_t n;
    do {
      n = read(fd, p + at, want);
    } while (n < 0 && errno == EINTR);
    if (n < 0) return at > 0 ? (int64_t)at : -(int64_t)errno;
    if (n == 0) break;
    at += (uint64_t)n;
    if (line_mode && p[at - 1] == '\n') break;
  }
  return (int64_t)at;
}

int64_t b5k_os_fsize(int fd) {
  struct stat st;
  if (fstat(fd, &st) != 0) return -(int64_t)errno;
  if (st.st_size > (off_t)UINT32_MAX) return -(int64_t)EOVERFLOW;
  return (int64_t)st.st_size;
}

int b5k_os_close(int fd) {
  return close(fd);
}

uint64_t b5k_os_now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (uint64_t)ts.tv_sec * 1000ull + (uint64_t)(ts.tv_nsec / 1000000);
}

void b5k_os_exit(int code) {
  _exit(code);
}

void b5k_os_fail(const char *msg) {
  const char *s = msg ? msg : "runtime error";
  (void)b5k_os_write_fd(2, "bend: ", 6);
  (void)b5k_os_write_fd(2, s, strlen(s));
  (void)b5k_os_write_fd(2, "\n", 1);
  _exit(1);
}

const char *b5k_os_strerror(int errnum) {
  return strerror(errnum);
}

static float u32_to_f(uint32_t u) {
  float f;
  memcpy(&f, &u, sizeof f);
  return f;
}

static uint32_t f_to_u32(float f) {
  uint32_t u;
  memcpy(&u, &f, sizeof u);
  return u;
}

uint32_t b5k_os_f32_math(uint32_t op, uint32_t a, uint32_t b) {
  double x = (double)u32_to_f(a);
  double y = (double)u32_to_f(b);
  double r = 0.0;
  switch (op) {
    case 37: r = exp(x); break;
    case 38: r = log(x); break;
    case 39: r = log2(x); break;
    case 40: r = log10(x); break;
    case 41: r = sin(x); break;
    case 42: r = cos(x); break;
    case 43: r = tan(x); break;
    case 44: r = asin(x); break;
    case 45: r = acos(x); break;
    case 46: r = atan(x); break;
    case 47: r = sinh(x); break;
    case 48: r = cosh(x); break;
    case 49: r = tanh(x); break;
    case 50: r = floor(x); break;
    case 51: r = ceil(x); break;
    case 52: r = trunc(x); break;
    case 54: r = pow(x, y); break;
    case 55: r = atan2(x, y); break;
    case 56: r = fmod(x, y); break;
    default: return 0;
  }
  return f_to_u32((float)r);
}

uint32_t b5k_os_f32_fmt(uint32_t bits, char *out, int as_lit) {
  float v = u32_to_f(bits);
  char buf[48];
  int n = 0;
  if (v != v) {
    memcpy(out, "nan", 4);
    return 3;
  }
  int p = 0;
  for (; p < 9; p += 1) {
    n = snprintf(buf, sizeof buf, "%.*e", p, (double)v);
    if (strtof(buf, NULL) == v) break;
  }
  char *ep = strchr(buf, 'e');
  if (ep != NULL) {
    int ex = atoi(ep + 1);
    if (ex >= 21 || ex <= -7) {
      n = (int)(ep - buf) + sprintf(ep, "e%c%d", ex < 0 ? '-' : '+', abs(ex));
    } else if (ex <= p) {
      n = snprintf(buf, sizeof buf, "%.*f", p - ex, (double)v);
    } else {
      int s = buf[0] == '-';
      memmove(buf + s + 1, buf + s + 2, (size_t)p);
      memset(buf + s + 1 + p, '0', (size_t)(ex - p));
      n = s + 1 + ex;
      buf[n] = 0;
    }
  }
  if (as_lit && strpbrk(buf, ".ni") == NULL) {
    char *e2 = memchr(buf, 'e', (size_t)n);
    int m = e2 ? (int)(e2 - buf) : n;
    memcpy(out, buf, (size_t)m);
    out[m] = '.';
    out[m + 1] = '0';
    memcpy(out + m + 2, buf + m, (size_t)(n - m + 1));
    return (uint32_t)(n + 2);
  }
  memcpy(out, buf, (size_t)(n + 1));
  return (uint32_t)n;
}

int b5k_os_f32_parse(const char *s, uint64_t len, uint32_t *out_bits) {
  if (len == 0 || strpbrk(s, "xX(") != NULL) return 0;
  char *end = NULL;
  float v = strtof(s, &end);
  if ((uint64_t)(end - s) != len) return 0;
  *out_bits = f_to_u32(v);
  return 1;
}
