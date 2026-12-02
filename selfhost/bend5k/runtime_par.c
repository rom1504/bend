/*
 * runtime_par.c — Cooperative Fork-Join & Parallel-For Thread Pool for bend5k.
 *
 * Linked alongside immutable runtime-agy.o when building with --par:
 *   gcc -O2 -no-pie prog.o runtime_par.o runtime-agy.o -pthread -lm -o prog
 *
 * Thread-safety invariant:
 *   Worker threads ONLY execute provably pure-scalar or disjoint-slice Array
 *   computations. Workers NEVER invoke runtime-agy.o's single-threaded heap
 *   allocator or refcount functions (p111_rt_ctor, p111_rt_keep, p111_rt_sink).
 *
 * Thread count configuration (default: 1, zero overhead when single-threaded):
 *   - Environment variable: BEND_THREADS=1|2|4|8 (clamped to [1, 64])
 *   - Command-line flag:    --threads N or --threads=N (overrides BEND_THREADS)
 */

#define _GNU_SOURCE
#include <pthread.h>
#include <sched.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

typedef uint64_t (*b5k_par_fn)(void *arg);
typedef void (*b5k_par_for_fn)(void *ctx, uint64_t start, uint64_t end);

/* Fast-path inline guard read by bend5k-compiled fork-join sites.
 * 0 when single-threaded or fork budget is exhausted -> ~0.3ns branch-out. */
volatile uint64_t b5k_par_budget = 0;

#define B5K_MAX_THREADS 64
#define B5K_MAX_TASKS   256

typedef struct b5k_task {
    b5k_par_fn fn;
    void *arg;
    uint64_t *res;
    int done;
} b5k_task_t;

static int g_nthreads = 1;
static int g_pool_started = 0;
static int g_workers_started = 0;
static int g_shutdown = 0;
static pthread_t g_workers[B5K_MAX_THREADS];
static pthread_mutex_t g_mu = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t g_cv_work = PTHREAD_COND_INITIALIZER;
static pthread_cond_t g_cv_done = PTHREAD_COND_INITIALIZER;
static pthread_once_t g_pool_once = PTHREAD_ONCE_INIT;

static b5k_task_t *g_ring[B5K_MAX_TASKS];
static int g_head = 0; /* oldest = largest subtree (stolen by workers) */
static int g_tail = 0; /* newest = smallest local task (popped by owner) */
static int g_count = 0;

static int b5k_parse_threads_str(const char *s, int fallback) {
    if (!s || s[0] == '\0') {
        return fallback;
    }
    char *end = NULL;
    long v = strtol(s, &end, 10);
    if (end == s || *end != '\0') {
        return fallback;
    }
    if (v < 1) {
        return 1;
    }
    if (v > B5K_MAX_THREADS) {
        return B5K_MAX_THREADS;
    }
    return (int)v;
}

static void b5k_apply_threads(int n) {
    if (n < 1) {
        n = 1;
    }
    if (n > B5K_MAX_THREADS) {
        n = B5K_MAX_THREADS;
    }
    g_nthreads = n;
    if (n > 1) {
        uint64_t budget = (uint64_t)(n * 8);
        if (budget > (uint64_t)(B5K_MAX_TASKS - 16)) {
            budget = (uint64_t)(B5K_MAX_TASKS - 16);
        }
        __atomic_store_n(&b5k_par_budget, budget, __ATOMIC_RELAXED);
    } else {
        __atomic_store_n(&b5k_par_budget, 0, __ATOMIC_RELAXED);
    }
}

static inline int b5k_q_push(b5k_task_t *t) {
    if (g_count >= B5K_MAX_TASKS) {
        return 0;
    }
    g_ring[g_tail] = t;
    g_tail = (g_tail + 1) % B5K_MAX_TASKS;
    g_count++;
    return 1;
}

static inline b5k_task_t *b5k_q_steal_oldest(void) {
    if (g_count == 0) {
        return NULL;
    }
    b5k_task_t *t = g_ring[g_head];
    g_head = (g_head + 1) % B5K_MAX_TASKS;
    g_count--;
    return t;
}

static inline b5k_task_t *b5k_q_pop_newest(void) {
    if (g_count == 0) {
        return NULL;
    }
    g_tail = (g_tail + B5K_MAX_TASKS - 1) % B5K_MAX_TASKS;
    g_count--;
    return g_ring[g_tail];
}

static void b5k_exec_task(b5k_task_t *t) {
    uint64_t r = t->fn(t->arg);
    if (t->res) {
        *t->res = r;
    }
    __atomic_store_n(&t->done, 1, __ATOMIC_RELEASE);
}

static void *b5k_worker_main(void *unused) {
    (void)unused;
    for (;;) {
        b5k_task_t *t = NULL;
        pthread_mutex_lock(&g_mu);
        while (g_count == 0 && !g_shutdown) {
            pthread_cond_wait(&g_cv_work, &g_mu);
        }
        if (g_count > 0) {
            t = b5k_q_steal_oldest();
        } else if (g_shutdown) {
            pthread_mutex_unlock(&g_mu);
            break;
        }
        pthread_mutex_unlock(&g_mu);

        if (t) {
            b5k_exec_task(t);
            pthread_mutex_lock(&g_mu);
            pthread_cond_broadcast(&g_cv_done);
            pthread_mutex_unlock(&g_mu);
        }
    }
    return NULL;
}

static void b5k_pool_init_once(void) {
    if (g_nthreads <= 1) {
        return;
    }
    int started = 0;
    for (int i = 1; i < g_nthreads; ++i) {
        if (pthread_create(&g_workers[started], NULL, b5k_worker_main, NULL) == 0) {
            started++;
        }
    }
    g_workers_started = started;
    g_pool_started = (started > 0) ? 1 : 0;
}

__attribute__((constructor))
static void b5k_par_ctor(int argc, char **argv) {
    int n = b5k_parse_threads_str(getenv("BEND_THREADS"), 1);
    if (argv != NULL && argc > 1) {
        for (int i = 1; i < argc; ++i) {
            const char *arg = argv[i];
            if (!arg) {
                continue;
            }
            if (strcmp(arg, "--threads") == 0 && (i + 1) < argc) {
                n = b5k_parse_threads_str(argv[i + 1], n);
                ++i;
            } else if (strncmp(arg, "--threads=", 10) == 0) {
                n = b5k_parse_threads_str(arg + 10, n);
            }
        }
    }
    b5k_apply_threads(n);
}

__attribute__((destructor))
static void b5k_par_dtor(void) {
    if (!g_pool_started) {
        return;
    }
    pthread_mutex_lock(&g_mu);
    g_shutdown = 1;
    pthread_cond_broadcast(&g_cv_work);
    pthread_mutex_unlock(&g_mu);
    for (int i = 0; i < g_workers_started; ++i) {
        pthread_join(g_workers[i], NULL);
    }
}

int b5k_par_num_threads(void) {
    return g_nthreads;
}

void b5k_par_set_threads(int n) {
    if (g_pool_started) {
        return;
    }
    b5k_apply_threads(n);
}

/* Try to decrement b5k_par_budget if > 0. Returns 1 if slot acquired, 0 otherwise. */
static inline int b5k_try_claim_budget(void) {
    uint64_t cur = __atomic_load_n(&b5k_par_budget, __ATOMIC_RELAXED);
    while (cur > 0) {
        if (__atomic_compare_exchange_n(&b5k_par_budget, &cur, cur - 1,
                                        1, __ATOMIC_ACQUIRE, __ATOMIC_RELAXED)) {
            return 1;
        }
    }
    return 0;
}

/*
 * Cooperative fork-join:
 *   Evaluates *r1 = fn1(a1) and *r2 = fn2(a2) concurrently when budget permits.
 *   Preserves exact deterministic results (*r1, *r2).
 *   Deadlock-free under arbitrary nesting via cooperative task stealing while waiting.
 */
void b5k_par_fork2(b5k_par_fn fn1, void *a1, b5k_par_fn fn2, void *a2,
                   uint64_t *r1, uint64_t *r2) {
    if (g_nthreads <= 1 || !b5k_try_claim_budget()) {
        *r1 = fn1(a1);
        *r2 = fn2(a2);
        return;
    }

    pthread_once(&g_pool_once, b5k_pool_init_once);

    b5k_task_t t1;
    t1.fn = fn1;
    t1.arg = a1;
    t1.res = r1;
    t1.done = 0;

    int pushed = 0;
    pthread_mutex_lock(&g_mu);
    if (b5k_q_push(&t1)) {
        pushed = 1;
        pthread_cond_signal(&g_cv_work);
    }
    pthread_mutex_unlock(&g_mu);

    if (!pushed) {
        __atomic_fetch_add(&b5k_par_budget, 1, __ATOMIC_RELEASE);
        *r1 = fn1(a1);
        *r2 = fn2(a2);
        return;
    }

    /* Run second branch inline on current thread. */
    *r2 = fn2(a2);

    /* Cooperatively help execute queued tasks until t1 completes. */
    while (!__atomic_load_n(&t1.done, __ATOMIC_ACQUIRE)) {
        b5k_task_t *stolen = NULL;
        pthread_mutex_lock(&g_mu);
        if (!__atomic_load_n(&t1.done, __ATOMIC_ACQUIRE)) {
            if (g_count > 0) {
                stolen = b5k_q_pop_newest();
            } else {
                pthread_cond_wait(&g_cv_done, &g_mu);
            }
        }
        pthread_mutex_unlock(&g_mu);
        if (stolen) {
            b5k_exec_task(stolen);
            if (stolen != &t1) {
                pthread_mutex_lock(&g_mu);
                pthread_cond_broadcast(&g_cv_done);
                pthread_mutex_unlock(&g_mu);
            }
        }
    }

    __atomic_fetch_add(&b5k_par_budget, 1, __ATOMIC_RELEASE);
}

/*
 * Parallel-for over [0, n) with dynamic chunk stealing.
 *   Each worker calls fn(ctx, start, end) on disjoint half-open slices.
 */
typedef struct b5k_pfor_state {
    b5k_par_for_fn fn;
    void *ctx;
    uint64_t n;
    uint64_t grain;
    volatile uint64_t next;
} b5k_pfor_state_t;

static uint64_t b5k_pfor_worker(void *arg) {
    b5k_pfor_state_t *st = (b5k_pfor_state_t *)arg;
    for (;;) {
        uint64_t s = __atomic_fetch_add(&st->next, st->grain, __ATOMIC_RELAXED);
        if (s >= st->n) {
            break;
        }
        uint64_t e = s + st->grain;
        if (e > st->n) {
            e = st->n;
        }
        st->fn(st->ctx, s, e);
    }
    return 0;
}

void b5k_par_for(b5k_par_for_fn fn, void *ctx, uint64_t n, uint64_t grain) {
    if (n == 0) {
        return;
    }
    if (g_nthreads <= 1) {
        fn(ctx, 0, n);
        return;
    }
    if (grain == 0) {
        uint64_t g = n / (uint64_t)(g_nthreads * 4);
        grain = g > 0 ? g : 1;
    }
    if (n <= grain) {
        fn(ctx, 0, n);
        return;
    }

    pthread_once(&g_pool_once, b5k_pool_init_once);

    b5k_pfor_state_t st;
    st.fn = fn;
    st.ctx = ctx;
    st.n = n;
    st.grain = grain;
    st.next = 0;

    int helpers = g_nthreads - 1;
    b5k_task_t tasks[B5K_MAX_THREADS];
    int n_pushed = 0;

    pthread_mutex_lock(&g_mu);
    for (int i = 0; i < helpers && g_count < B5K_MAX_TASKS; ++i) {
        tasks[n_pushed].fn = b5k_pfor_worker;
        tasks[n_pushed].arg = &st;
        tasks[n_pushed].res = NULL;
        tasks[n_pushed].done = 0;
        b5k_q_push(&tasks[n_pushed]);
        n_pushed++;
    }
    if (n_pushed > 0) {
        pthread_cond_broadcast(&g_cv_work);
    }
    pthread_mutex_unlock(&g_mu);

    /* Calling thread participates directly. */
    b5k_pfor_worker(&st);

    /* Wait for all pushed helpers (cooperatively draining if any never started). */
    for (int i = 0; i < n_pushed; ++i) {
        while (!__atomic_load_n(&tasks[i].done, __ATOMIC_ACQUIRE)) {
            b5k_task_t *stolen = NULL;
            pthread_mutex_lock(&g_mu);
            if (!__atomic_load_n(&tasks[i].done, __ATOMIC_ACQUIRE)) {
                if (g_count > 0) {
                    stolen = b5k_q_pop_newest();
                } else {
                    pthread_cond_wait(&g_cv_done, &g_mu);
                }
            }
            pthread_mutex_unlock(&g_mu);
            if (stolen) {
                b5k_exec_task(stolen);
                pthread_mutex_lock(&g_mu);
                pthread_cond_broadcast(&g_cv_done);
                pthread_mutex_unlock(&g_mu);
            }
        }
    }
}
