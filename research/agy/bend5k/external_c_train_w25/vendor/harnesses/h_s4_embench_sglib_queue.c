#include <stdint.h>
#include <stdio.h>
#include <time.h>
#define assert_beebs(x) ((void)(x))
#include "../embench-iot/src/sglib-combined/sglib.h"

#define Q_CAP 257
#define OPS 512
#define ROUNDS 5000

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec * 1e-6;
}

int main(void) {
  uint32_t q[Q_CAP];
  double t0 = now_ms();
  uint32_t acc = 2166136261u;
  uint32_t seed = 135792468u;
  for (int r = 0; r < ROUNDS; r++) {
    int qi, qj;
    SGLIB_QUEUE_INIT(uint32_t, q, qi, qj);
    int cnt = 0;
    for (int i = 0; i < OPS; i++) {
      seed = seed * 1664525u + 1013904223u;
      uint32_t v = seed & 0xFFFFu;
      if (cnt < 200 && ((v & 3u) != 0u || cnt == 0)) {
        SGLIB_QUEUE_ADD(uint32_t, q, v, qi, qj, Q_CAP);
        cnt++;
      } else if (!SGLIB_QUEUE_IS_EMPTY(uint32_t, q, qi, qj)) {
        uint32_t x = SGLIB_QUEUE_FIRST_ELEMENT(uint32_t, q, qi, qj);
        SGLIB_QUEUE_DELETE(uint32_t, q, qi, qj, Q_CAP);
        cnt--;
        acc = (acc * 16777619u) ^ x;
      }
    }
    while (!SGLIB_QUEUE_IS_EMPTY(uint32_t, q, qi, qj)) {
      uint32_t x = SGLIB_QUEUE_FIRST_ELEMENT(uint32_t, q, qi, qj);
      SGLIB_QUEUE_DELETE(uint32_t, q, qi, qj, Q_CAP);
      acc = (acc * 16777619u) ^ x;
    }
  }
  double t1 = now_ms();
  printf("%u %.3f\n", acc, t1 - t0);
  return 0;
}
