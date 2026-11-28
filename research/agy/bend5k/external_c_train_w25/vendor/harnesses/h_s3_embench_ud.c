#include <stdint.h>
#include <stdio.h>
#include <time.h>

#define GLOBAL_SCALE_FACTOR 1
#define SUPPORT_H
#include "../embench-iot/src/ud/libud.c"

#define ROUNDS 30000

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec * 1e-6;
}

int main(void) {
  double t0 = now_ms();
  uint32_t acc = 2166136261u;
  int n = 5;
  for (int r = 0; r < ROUNDS; r++) {
    for (int i = 0; i <= n; i++) {
      long w = 0;
      for (int j = 0; j <= n; j++) {
        a[i][j] = (i + 1) + (j + 1) + ((r & 3) == 0 ? 0 : 1);
        if (i == j) a[i][j] *= 2;
        w += a[i][j];
      }
      b[i] = w;
    }
    ludcmp(20, n);
    for (int i = 0; i <= n; i++) {
      acc = (acc * 16777619u) ^ (uint32_t)x[i];
    }
  }
  double t1 = now_ms();
  printf("%u %.3f\n", acc, t1 - t0);
  return 0;
}
