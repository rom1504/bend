#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <time.h>

#define DATA_TYPE_IS_FLOAT
#define TMAX 20
#define NX 64
#define NY 64
#define main polybench_fdtd2d_unused_main
#include "../PolyBenchC-4.2.1/stencils/fdtd-2d/fdtd-2d.c"
#undef main

#define ROUNDS 30

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec * 1e-6;
}

static uint32_t f32_bits(float x) {
  uint32_t u;
  memcpy(&u, &x, sizeof(u));
  return u;
}

int main(void) {
  static float ex[NX][NY], ey[NX][NY], hz[NX][NY], _fict_[TMAX];
  static float ex0[NX][NY], ey0[NX][NY], hz0[NX][NY];
  init_array(TMAX, NX, NY, ex0, ey0, hz0, _fict_);
  double t0 = now_ms();
  uint32_t acc = 2166136261u;
  for (int r = 0; r < ROUNDS; r++) {
    memcpy(ex, ex0, sizeof(ex));
    memcpy(ey, ey0, sizeof(ey));
    memcpy(hz, hz0, sizeof(hz));
    kernel_fdtd_2d(TMAX, NX, NY, ex, ey, hz, _fict_);
    for (int i = 0; i < NX; i++) {
      acc = (acc * 16777619u) ^ f32_bits(hz[i][i]);
    }
  }
  double t1 = now_ms();
  printf("%u %.3f\n", acc, t1 - t0);
  return 0;
}
