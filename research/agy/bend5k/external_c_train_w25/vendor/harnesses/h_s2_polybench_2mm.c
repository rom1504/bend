#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <time.h>

#define DATA_TYPE_IS_FLOAT
#define NI 64
#define NJ 64
#define NK 64
#define NL 64
#define main polybench_2mm_unused_main
#include "../PolyBenchC-4.2.1/linear-algebra/kernels/2mm/2mm.c"
#undef main

#define ROUNDS 15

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
  static float tmp[NI][NJ], A[NI][NK], B[NK][NJ], C[NJ][NL], D[NI][NL], D0[NI][NL];
  float alpha, beta;
  init_array(NI, NJ, NK, NL, &alpha, &beta, A, B, C, D0);
  double t0 = now_ms();
  uint32_t acc = 2166136261u;
  for (int r = 0; r < ROUNDS; r++) {
    memcpy(D, D0, sizeof(D));
    kernel_2mm(NI, NJ, NK, NL, alpha, beta, tmp, A, B, C, D);
    for (int i = 0; i < NI; i++) {
      acc = (acc * 16777619u) ^ f32_bits(D[i][i]);
    }
  }
  double t1 = now_ms();
  printf("%u %.3f\n", acc, t1 - t0);
  return 0;
}
