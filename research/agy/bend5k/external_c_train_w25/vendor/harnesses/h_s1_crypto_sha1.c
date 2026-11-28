#include <stdint.h>
#include <stdio.h>
#include <time.h>
#include "../crypto-algorithms/sha1.h"

#define BUF_LEN 1024
#define ROUNDS 3000

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec * 1e-6;
}

int main(void) {
  BYTE buf[BUF_LEN];
  BYTE digest[SHA1_BLOCK_SIZE];
  for (int i = 0; i < BUF_LEN; i++) {
    buf[i] = (BYTE)((i * 73 + 19) & 0xFF);
  }
  double t0 = now_ms();
  uint32_t acc = 2166136261u;
  for (int r = 0; r < ROUNDS; r++) {
    buf[0] = (BYTE)(r & 0xFF);
    buf[1] = (BYTE)((r >> 8) & 0xFF);
    SHA1_CTX ctx;
    sha1_init(&ctx);
    sha1_update(&ctx, buf, BUF_LEN);
    sha1_final(&ctx, digest);
    for (int k = 0; k < 20; k++) {
      acc = (acc * 16777619u) ^ (uint32_t)digest[k];
    }
  }
  double t1 = now_ms();
  printf("%u %.3f\n", acc, t1 - t0);
  return 0;
}
