#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <time.h>

unsigned char neccblk1, neccblk2, datablkw, eccblkwid, VERSION, ECCLEVEL, WD, WDB;
unsigned char *rlens, *framebase, *framask, *strinbuf, *qrframe;
#include "../embench-iot/src/qrduino/qrencode.c"

#define DLEN 64
#define ECLEN 20
#define ROUNDS 2500

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec * 1e-6;
}

int main(void) {
  unsigned char genpoly[ECLEN + 1];
  unsigned char data[DLEN];
  unsigned char ecbuf[ECLEN];
  double t0 = now_ms();
  initrspoly(ECLEN, genpoly);
  uint32_t acc = 2166136261u;
  for (int r = 0; r < ROUNDS; r++) {
    for (int i = 0; i < DLEN; i++) {
      data[i] = (unsigned char)((i * 37 + r * 13 + 5) & 0xFF);
    }
    appendrs(data, DLEN, ecbuf, ECLEN, genpoly);
    for (int j = 0; j < ECLEN; j++) {
      acc = (acc * 16777619u) ^ (uint32_t)ecbuf[j];
    }
  }
  double t1 = now_ms();
  printf("%u %.3f\n", acc, t1 - t0);
  return 0;
}
