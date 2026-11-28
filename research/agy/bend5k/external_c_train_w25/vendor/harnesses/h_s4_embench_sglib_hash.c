#include <stdint.h>
#include <stdio.h>
#include <time.h>
#define assert_beebs(x) ((void)(x))
#include "../embench-iot/src/sglib-combined/sglib.h"

#define HTAB_SIZE 64
#define N_KEYS 256
#define ROUNDS 3000

typedef struct hnode {
  uint32_t key;
  struct hnode *next;
} hnode;

#define HNODE_CMP(e1, e2) ((int)(e1)->key - (int)(e2)->key)
static unsigned int hnode_hash(hnode *e) { return e->key; }

SGLIB_DEFINE_LIST_PROTOTYPES(hnode, HNODE_CMP, next)
SGLIB_DEFINE_LIST_FUNCTIONS(hnode, HNODE_CMP, next)
SGLIB_DEFINE_HASHED_CONTAINER_PROTOTYPES(hnode, HTAB_SIZE, hnode_hash)
SGLIB_DEFINE_HASHED_CONTAINER_FUNCTIONS(hnode, HTAB_SIZE, hnode_hash)

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1000.0 + (double)ts.tv_nsec * 1e-6;
}

int main(void) {
  hnode *htab[HTAB_SIZE];
  hnode pool[N_KEYS];
  double t0 = now_ms();
  uint32_t acc = 2166136261u;
  uint32_t seed = 246813579u;
  for (int r = 0; r < ROUNDS; r++) {
    sglib_hashed_hnode_init(htab);
    int used = 0;
    for (int i = 0; i < N_KEYS; i++) {
      seed = seed * 1664525u + 1013904223u;
      hnode probe;
      probe.key = seed & 0x3FFu;
      if (sglib_hashed_hnode_find_member(htab, &probe) == NULL) {
        pool[used].key = probe.key;
        sglib_hashed_hnode_add(htab, &pool[used]);
        used++;
      }
    }
    uint32_t hits = 0;
    for (int q = 0; q < N_KEYS; q++) {
      hnode probe;
      probe.key = (uint32_t)((q * 5 + r) & 0x3FFu);
      hnode *found = sglib_hashed_hnode_find_member(htab, &probe);
      if (found != NULL) hits += found->key + 1u;
    }
    acc = (acc * 16777619u) ^ (uint32_t)used ^ hits;
  }
  double t1 = now_ms();
  printf("%u %.3f\n", acc, t1 - t0);
  return 0;
}
