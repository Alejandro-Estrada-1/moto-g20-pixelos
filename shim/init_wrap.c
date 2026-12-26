/* Minimal static aarch64 /init wrapper: adds LD_PRELOAD=/system/lib64/libfixsocko.so
 * and execve's /system/bin/init with original argv and envp. Zero dependencies. */

#define SYS_execve 221
#define SYS_exit_group 94

static long sys3(long nr, long a0, long a1, long a2) {
    register long x8 __asm__("x8") = nr;
    register long x0 __asm__("x0") = a0;
    register long x1 __asm__("x1") = a1;
    register long x2 __asm__("x2") = a2;
    __asm__ volatile("svc #0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2) : "memory");
    return x0;
}

static int starts_with(const char *s, const char *p) {
    while (*p) {
        if (*s++ != *p++) return 0;
    }
    return 1;
}

void c_start(long *sp) {
    long argc = sp[0];
    char **argv = (char **)&sp[1];
    char **envp = (char **)&sp[argc + 2];

    char *new_envp[128];
    int n = 0;
    for (int i = 0; envp[i] && n < 125; i++) {
        if (starts_with(envp[i], "LD_PRELOAD=")) continue;
        new_envp[n++] = envp[i];
    }
    new_envp[n++] = "LD_PRELOAD=/system/lib64/libfixsocko.so";
    new_envp[n] = (char *)0;

    /* Primary exec with preload */
    sys3(SYS_execve, (long)"/system/bin/init", (long)argv, (long)new_envp);
    /* Fallback without preload */
    sys3(SYS_execve, (long)"/system/bin/init", (long)argv, (long)envp);
    sys3(SYS_exit_group, 127, 0, 0);
    for (;;) {}
}

__asm__(
    ".global _start\n"
    "_start:\n"
    "    mov x0, sp\n"
    "    b c_start\n"
);
