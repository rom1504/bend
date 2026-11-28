#include <stdint.h>
#include <stdio.h>
#include <time.h>

#define GLOBAL_SCALE_FACTOR 1
#include "../embench-iot/src/depthconv/depthconv.c"

#define IH 16
#define IW 16
#define CH 8
#define FH 3
#define FW 3
#define OH 14
#define OW 14
#define ROUNDS 200

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec * 1e-6;
}

int main(void) {
  RuntimeShape in_sh = {{1, IH, IW, CH, 0, 0}, 4};
  RuntimeShape fl_sh = {{1, FH, FW, CH, 0, 0}, 4};
  RuntimeShape bi_sh = {{CH, 0, 0, 0, 0, 0}, 1};
  RuntimeShape out_sh = {{1, OH, OW, CH, 0, 0}, 4};
  int32_t mult[CH], shift[CH], bias[CH];
  int8_t inp[IH * IW * CH];
  int8_t flt[FH * FW * CH];
  int8_t out[OH * OW * CH];

  for (int c = 0; c < CH; c++) {
    mult[c] = 1152862902;
    shift[c] = -7;
    bias[c] = (c * 19 - 50);
  }
  for (int i = 0; i < IH * IW * CH; i++) {
    inp[i] = (int8_t)(((i * 37 + 13) & 255) - 128);
  }
  for (int i = 0; i < FH * FW * CH; i++) {
    flt[i] = (int8_t)(((i * 53 + 7) & 127) - 64);
  }

  double t0 = now_ms();
  uint32_t acc = 2166136261u;
  for (int r = 0; r < ROUNDS; r++) {
    inp[0] = (int8_t)((r & 127) - 64);
    DepthwiseConvPerChannel(&PARAMS, mult, shift, &in_sh, inp, &fl_sh, flt, &bi_sh, bias, &out_sh, out);
    for (int i = 0; i < OH * OW * CH; i += 16) {
      acc = (acc * 16777619u) ^ (uint32_t)(uint8_t)out[i];
    }
  }
  double t1 = now_ms();
  printf("%u %.3f\n", acc, t1 - t0);
  return 0;
}
