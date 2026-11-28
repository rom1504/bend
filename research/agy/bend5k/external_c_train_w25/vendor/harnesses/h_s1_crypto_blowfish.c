#include <stdint.h>
#include <stdio.h>
#include <time.h>
#include "../crypto-algorithms/blowfish.h"

#define ROUNDS 80000

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec * 1e-6;
}

int main(void) {
  BYTE key[16];
  for (int i = 0; i < 16; i++) key[i] = (BYTE)((i * 37 + 11) & 0xFF);
  BLOWFISH_KEY ks;
  double t0 = now_ms();
  blowfish_key_setup(key, &ks, 16);
  BYTE blk[8] = {0x12, 0x34, 0x56, 0x78, 0x9a, 0xbc, 0xde, 0xf0};
  BYTE out[8];
  BYTE dec[8];
  uint32_t acc = 2166136261u;
  for (int r = 0; r < ROUNDS; r++) {
    blowfish_encrypt(blk, out, &ks);
    blowfish_decrypt(out, dec, &ks);
    uint32_t w0 = ((uint32_t)out[0] << 24) | ((uint32_t)out[1] << 16) | ((uint32_t)out[2] << 8) | out[3];
    uint32_t w1 = ((uint32_t)dec[4] << 24) | ((uint32_t)dec[5] << 16) | ((uint32_t)dec[6] << 8) | dec[7];
    acc = (acc * 16777619u) ^ w0 ^ w1;
    for (int i = 0; i < 8; i++) blk[i] = out[i];
  }
  double t1 = now_ms();
  printf("%u %.3f\n", acc, t1 - t0);
  return 0;
}
