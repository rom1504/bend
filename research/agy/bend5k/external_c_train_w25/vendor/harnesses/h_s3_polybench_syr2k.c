#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <time.h>

#define DATA_TYPE_IS_FLOAT
#define N 64
#define M 64
#define main polybench_syr2k_unused_main
#include "../PolyBenchC-4.2.1/linear-algebra/blas/syr2k/syr2k.c"
#undef main

#define ROUNDS 25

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
  static float C[N][N], C0[N][N], A[N][M], B[N][M];
  float alpha, beta;
  init_array(N, M, &alpha, &beta, C0, A, B);
  double t0 = now_ms();
  uint32_t acc = 2166136261u;
  for (int r = 0; r < ROUNDS; r++) {
    memcpy(C, C0, sizeof(C));
    kernel_syr2k(N, M, alpha, beta, C, A, B);
    for (int i = 0; i < N; i++) {
      acc = (acc * 16777619u) ^ f32_bits(C[i][i]);
    }
  }
  double t1 = now_ms();
  printf("%u %.3f\n", acc, t1 - t0);
  return 0;
}
