#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <time.h>

#define DATA_TYPE_IS_FLOAT
#define N 128
#define main polybench_mvt_unused_main
#include "../PolyBenchC-4.2.1/linear-algebra/kernels/mvt/mvt.c"
#undef main

#define ROUNDS 350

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
  static float A[N][N], x1[N], x2[N], y_1[N], y_2[N], x1_0[N], x2_0[N];
  init_array(N, x1_0, x2_0, y_1, y_2, A);
  double t0 = now_ms();
  uint32_t acc = 2166136261u;
  for (int r = 0; r < ROUNDS; r++) {
    memcpy(x1, x1_0, sizeof(x1));
    memcpy(x2, x2_0, sizeof(x2));
    kernel_mvt(N, x1, x2, y_1, y_2, A);
    acc = (acc * 16777619u) ^ f32_bits(x1[r & 127]) ^ f32_bits(x2[(r * 7) & 127]);
  }
  double t1 = now_ms();
  printf("%u %.3f\n", acc, t1 - t0);
  return 0;
}
