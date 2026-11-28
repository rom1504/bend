#include <stdint.h>
#include <stdio.h>
#include <time.h>
#include "../crypto-algorithms/arcfour.h"

#define STREAM_LEN 2048
#define ROUNDS 1200

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec * 1e-6;
}

int main(void) {
  BYTE key[16];
  BYTE state[256];
  BYTE out[STREAM_LEN];
  for (int i = 0; i < 16; i++) key[i] = (BYTE)((i * 29 + 7) & 0xFF);
  double t0 = now_ms();
  uint32_t acc = 2166136261u;
  for (int r = 0; r < ROUNDS; r++) {
    key[0] = (BYTE)(r & 0xFF);
    key[1] = (BYTE)((r >> 8) & 0xFF);
    arcfour_key_setup(state, key, 16);
    arcfour_generate_stream(state, out, STREAM_LEN);
    for (int i = 0; i < STREAM_LEN; i++) {
      acc = (acc * 16777619u) ^ (uint32_t)out[i];
    }
  }
  double t1 = now_ms();
  printf("%u %.3f\n", acc, t1 - t0);
  return 0;
}
