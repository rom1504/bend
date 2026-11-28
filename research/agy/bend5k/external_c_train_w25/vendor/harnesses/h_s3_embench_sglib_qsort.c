#include <stdint.h>
#include <stdio.h>
#include <time.h>
#include "../embench-iot/src/sglib-combined/sglib.h"

#define ARR_N 256
#define ROUNDS 1500

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec * 1e-6;
}

int main(void) {
  int arr[ARR_N];
  double t0 = now_ms();
  uint32_t acc = 2166136261u;
  uint32_t seed = 123456789u;
  for (int r = 0; r < ROUNDS; r++) {
    for (int i = 0; i < ARR_N; i++) {
      seed = seed * 1664525u + 1013904223u;
      arr[i] = (int)(seed & 0xFFFFu);
    }
    SGLIB_ARRAY_SINGLE_QUICK_SORT(int, arr, ARR_N, SGLIB_NUMERIC_COMPARATOR);
    for (int i = 0; i < ARR_N; i += 16) {
      acc = (acc * 16777619u) ^ (uint32_t)arr[i];
    }
  }
  double t1 = now_ms();
  printf("%u %.3f\n", acc, t1 - t0);
  return 0;
}
