#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <time.h>

#define DATA_TYPE_IS_FLOAT
#define M 64
#define N 64
#define main polybench_trmm_unused_main
#include "../PolyBenchC-4.2.1/linear-algebra/blas/trmm/trmm.c"
#undef main

#define ROUNDS 35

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
  static float A[M][M], B[M][N], B0[M][N];
  float alpha;
  init_array(M, N, &alpha, A, B0);
  double t0 = now_ms();
  uint32_t acc = 2166136261u;
  for (int r = 0; r < ROUNDS; r++) {
    memcpy(B, B0, sizeof(B));
    kernel_trmm(M, N, alpha, A, B);
    for (int i = 0; i < M; i++) {
      acc = (acc * 16777619u) ^ f32_bits(B[i][i]);
    }
  }
  double t1 = now_ms();
  printf("%u %.3f\n", acc, t1 - t0);
  return 0;
}
