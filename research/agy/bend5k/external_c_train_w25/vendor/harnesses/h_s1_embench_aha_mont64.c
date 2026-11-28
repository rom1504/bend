#include <stdint.h>
#include <stdio.h>
#include <time.h>

#define GLOBAL_SCALE_FACTOR 1
#define SUPPORT_H
#include "../embench-iot/src/aha-mont64/mont64.c"

#define ROUNDS 4000

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec * 1e-6;
}

int main(void) {
  uint64 m = 0xfae849273928f89fULL;
  uint64 b = 0x14736defb9330573ULL;
  uint64 a = 0x0549372187237fefULL;
  uint64 hr = 0x8000000000000000ULL;
  volatile uint64 rinv = 0, mprime = 0;
  double t0 = now_ms();
  uint32_t acc = 2166136261u;
  for (int r = 0; r < ROUNDS; r++) {
    uint64 aa = a ^ ((uint64)r * 0x0001000100010001ULL);
    uint64 bb = b ^ ((uint64)r * 0x0000010100000101ULL);
    if (aa >= m) aa -= m;
    if (bb >= m) bb -= m;
    xbinGCD(hr, m, &rinv, &mprime);
    uint64 abar = modul64(aa, 0, m);
    uint64 bbar = modul64(bb, 0, m);
    uint64 p = montmul(abar, bbar, m, mprime);
    p = montmul(p, p, m, mprime);
    p = montmul(p, p, m, mprime);
    uint64 phi, plo;
    mulul64(p, rinv, &phi, &plo);
    p = modul64(phi, plo, m);
    acc = (acc * 16777619u) ^ (uint32_t)(p & 0xFFFFFFFFu) ^ (uint32_t)(p >> 32);
  }
  double t1 = now_ms();
  printf("%u %.3f\n", acc, t1 - t0);
  return 0;
}
