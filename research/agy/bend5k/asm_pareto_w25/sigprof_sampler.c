#define _GNU_SOURCE
#include <dlfcn.h>
#include <elf.h>
#include <link.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>
#include <time.h>
#include <ucontext.h>

#define HT_BITS 16
#define HT_SIZE (1u << HT_BITS)
#define HT_MASK (HT_SIZE - 1u)
#define MAX_SOS 64

typedef struct {
    uintptr_t pc;
    uint64_t count;
} PcSlot;

typedef struct {
    uintptr_t lo;
    uintptr_t hi;
    uintptr_t base;
    uint64_t count;
    char name[128];
} SoRange;

static PcSlot g_ht[HT_SIZE];
static SoRange g_sos[MAX_SOS];
static int g_num_sos = 0;

static uintptr_t g_main_base = 0;
static uintptr_t g_main_lo = 0;
static uintptr_t g_main_hi = 0;

static volatile uint64_t g_total_samples = 0;
static volatile uint64_t g_main_samples = 0;
static volatile uint64_t g_ext_samples = 0;
static volatile uint64_t g_overflow_samples = 0;
static int g_active = 0;
static int g_use_posix_timer = 0;
static timer_t g_timerid;
static char g_out_path[512];

static int phdr_cb(struct dl_phdr_info *info, size_t size, void *data) {
    (void)size;
    (void)data;
    uintptr_t lo = (uintptr_t)-1;
    uintptr_t hi = 0;
    for (int i = 0; i < info->dlpi_phnum; i++) {
        const ElfW(Phdr) *ph = &info->dlpi_phdr[i];
        if (ph->p_type == PT_LOAD && (ph->p_flags & PF_X)) {
            uintptr_t seg_lo = info->dlpi_addr + ph->p_vaddr;
            uintptr_t seg_hi = seg_lo + ph->p_memsz;
            if (seg_lo < lo) lo = seg_lo;
            if (seg_hi > hi) hi = seg_hi;
        }
    }
    if (lo >= hi) return 0;

    if (info->dlpi_name == NULL || info->dlpi_name[0] == '\0') {
        if (g_main_hi == 0) {
            g_main_base = info->dlpi_addr;
            g_main_lo = lo;
            g_main_hi = hi;
        }
    } else if (g_num_sos < MAX_SOS) {
        SoRange *s = &g_sos[g_num_sos++];
        s->lo = lo;
        s->hi = hi;
        s->base = info->dlpi_addr;
        s->count = 0;
        const char *bn = strrchr(info->dlpi_name, '/');
        bn = bn ? bn + 1 : info->dlpi_name;
        strncpy(s->name, bn, sizeof(s->name) - 1);
        s->name[sizeof(s->name) - 1] = '\0';
    }
    return 0;
}

static inline void ht_inc(uintptr_t elf_pc) {
    uint64_t h = (uint64_t)elf_pc * 11400714819323198485ULL;
    uint32_t idx = (uint32_t)(h >> (64 - HT_BITS));
    for (uint32_t probe = 0; probe < 128; probe++) {
        uint32_t slot = (idx + probe) & HT_MASK;
        uintptr_t cur = g_ht[slot].pc;
        if (cur == elf_pc) {
            g_ht[slot].count++;
            return;
        }
        if (cur == 0) {
            g_ht[slot].pc = elf_pc;
            g_ht[slot].count = 1;
            return;
        }
    }
    g_overflow_samples++;
}

static void sigprof_handler(int sig, siginfo_t *si, void *uctx) {
    (void)sig;
    (void)si;
    ucontext_t *uc = (ucontext_t *)uctx;
    uintptr_t pc = (uintptr_t)uc->uc_mcontext.gregs[REG_RIP];
    g_total_samples++;
    if (pc >= g_main_lo && pc < g_main_hi) {
        g_main_samples++;
        uintptr_t elf_pc = pc - g_main_base;
        if (elf_pc != 0) ht_inc(elf_pc);
    } else {
        g_ext_samples++;
        for (int i = 0; i < g_num_sos; i++) {
            if (pc >= g_sos[i].lo && pc < g_sos[i].hi) {
                g_sos[i].count++;
                return;
            }
        }
    }
}

__attribute__((constructor))
static void sigprof_init(void) {
    const char *out = getenv("SIGPROF_OUT");
    if (!out || !out[0]) return;
    strncpy(g_out_path, out, sizeof(g_out_path) - 1);
    g_out_path[sizeof(g_out_path) - 1] = '\0';

    long usec = 250;
    const char *uenv = getenv("SIGPROF_USEC");
    if (uenv && uenv[0]) {
        long v = strtol(uenv, NULL, 10);
        if (v >= 50 && v <= 100000) usec = v;
    }

    dl_iterate_phdr(phdr_cb, NULL);

    struct sigaction sa;
    memset(&sa, 0, sizeof(sa));
    sa.sa_sigaction = sigprof_handler;
    sa.sa_flags = SA_SIGINFO | SA_RESTART;
    sigemptyset(&sa.sa_mask);
    if (sigaction(SIGPROF, &sa, NULL) != 0) return;

    struct sigevent sev;
    memset(&sev, 0, sizeof(sev));
    sev.sigev_notify = SIGEV_SIGNAL;
    sev.sigev_signo = SIGPROF;
    if (timer_create(CLOCK_MONOTONIC, &sev, &g_timerid) == 0) {
        struct itimerspec its;
        its.it_interval.tv_sec = 0;
        its.it_interval.tv_nsec = usec * 1000L;
        its.it_value.tv_sec = 0;
        its.it_value.tv_nsec = usec * 1000L;
        if (timer_settime(g_timerid, 0, &its, NULL) == 0) {
            g_use_posix_timer = 1;
            g_active = 1;
            return;
        }
        timer_delete(g_timerid);
    }

    struct itimerval it;
    it.it_interval.tv_sec = 0;
    it.it_interval.tv_usec = usec;
    it.it_value.tv_sec = 0;
    it.it_value.tv_usec = usec;
    if (setitimer(ITIMER_PROF, &it, NULL) != 0) return;

    g_active = 1;
}

__attribute__((destructor))
static void sigprof_fini(void) {
    if (!g_active) return;
    g_active = 0;

    if (g_use_posix_timer) {
        struct itimerspec zero;
        memset(&zero, 0, sizeof(zero));
        timer_settime(g_timerid, 0, &zero, NULL);
        timer_delete(g_timerid);
    } else {
        struct itimerval zero;
        memset(&zero, 0, sizeof(zero));
        setitimer(ITIMER_PROF, &zero, NULL);
    }

    FILE *fp = fopen(g_out_path, "w");
    if (!fp) return;

    fprintf(fp, "# total_samples %llu\n", (unsigned long long)g_total_samples);
    fprintf(fp, "# main_samples %llu\n", (unsigned long long)g_main_samples);
    fprintf(fp, "# ext_samples %llu\n", (unsigned long long)g_ext_samples);
    fprintf(fp, "# overflow_samples %llu\n", (unsigned long long)g_overflow_samples);
    fprintf(fp, "# main_base 0x%llx\n", (unsigned long long)g_main_base);
    fprintf(fp, "# main_range 0x%llx 0x%llx\n",
            (unsigned long long)(g_main_lo - g_main_base),
            (unsigned long long)(g_main_hi - g_main_base));
    for (int i = 0; i < g_num_sos; i++) {
        if (g_sos[i].count > 0) {
            fprintf(fp, "# ext %s %llu\n", g_sos[i].name, (unsigned long long)g_sos[i].count);
        }
    }
    for (uint32_t i = 0; i < HT_SIZE; i++) {
        if (g_ht[i].pc != 0 && g_ht[i].count > 0) {
            fprintf(fp, "0x%llx %llu\n",
                    (unsigned long long)g_ht[i].pc,
                    (unsigned long long)g_ht[i].count);
        }
    }
    fclose(fp);
}
