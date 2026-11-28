#include <stdint.h>
#include <stdio.h>
#include <time.h>
#define assert_beebs(x) ((void)(x))
#include "../embench-iot/src/sglib-combined/sglib.h"

#define HEAP_N 256
#define ROUNDS 2000

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec * 1e-6;
}

int main(void) {
  int heap[HEAP_N + 1];
  double t0 = now_ms();
  uint32_t acc = 2166136261u;
  uint32_t seed = 987654321u;
  for (int r = 0; r < ROUNDS; r++) {
    int hn;
    SGLIB_HEAP_INIT(int, heap, hn);
    for (int i = 0; i < HEAP_N; i++) {
      seed = seed * 1664525u + 1013904223u;
      int v = (int)(seed & 0xFFFFu);
      SGLIB_HEAP_ADD(int, heap, v, hn, HEAP_N + 1, SGLIB_NUMERIC_COMPARATOR);
    }
    int k = 0;
    while (!SGLIB_HEAP_IS_EMPTY(int, heap, hn)) {
      int top = SGLIB_HEAP_FIRST_ELEMENT(int, heap, hn);
      if ((k & 15) == 0) acc = (acc * 16777619u) ^ (uint32_t)top;
      SGLIB_HEAP_DELETE(int, heap, hn, HEAP_N + 1, SGLIB_NUMERIC_COMPARATOR);
      k++;
    }
  }
  double t1 = now_ms();
  printf("%u %.3f\n", acc, t1 - t0);
  return 0;
}
