#include <stdint.h>
#include <stdio.h>
#include <time.h>
#include "../lz4/lib/lz4.h"

#define SRC_LEN 2048
#define DST_CAP 2560
#define ROUNDS 5000

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec * 1e-6;
}

int main(void) {
  char src[SRC_LEN];
  char cmp[DST_CAP];
  char dec[SRC_LEN];
  for (int i = 0; i < SRC_LEN; i++) {
    int blk = i & 63;
    src[i] = (char)((blk < 40) ? ('a' + (blk & 7)) : (32 + ((i * 31 + 7) & 63)));
  }
  double t0 = now_ms();
  uint32_t acc = 2166136261u;
  for (int r = 0; r < ROUNDS; r++) {
    src[0] = (char)('a' + (r & 15));
    src[1] = (char)('A' + ((r >> 4) & 15));
    int clen = LZ4_compress_default(src, cmp, SRC_LEN, DST_CAP);
    int dlen = LZ4_decompress_safe(cmp, dec, clen, SRC_LEN);
    if (dlen != SRC_LEN) return 2;
    for (int i = 0; i < SRC_LEN; i += 16) {
      acc = (acc * 16777619u) ^ (uint32_t)(unsigned char)dec[i];
    }
    acc = (acc * 16777619u) ^ (uint32_t)dlen;
  }
  double t1 = now_ms();
  printf("%u %.3f\n", acc, t1 - t0);
  return 0;
}
