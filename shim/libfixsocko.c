/* Shim de primera etapa para el Moto G20 (java).
 *
 * init_wrap.c lo carga con LD_PRELOAD en el init de fabrica (Android 11). Intercepta
 * el execv() hacia el init de la GSI y, antes de dejarlo seguir:
 *   1. cuenta los arranques de una actualizacion sin confirmar y, si fallan
 *      MAX_INTENTOS seguidos, regresa al sistema anterior;
 *   2. agrega java-g20.rc al final de /system/etc/init/phh-ota.rc (montaje bind).
 * No modifica ninguna particion de sistema. Sin libc: solo llamadas al kernel.
 */

#include "generado.h" /* RC_APPEND, SCRIPT y, si se pidio, ADB_PUBKEY */

#define MAX_INTENTOS 3
#define AT_FDCWD (-100)
#define O_RDONLY 0
#define O_WRONLY 1
#define O_CREAT 0100
#define O_TRUNC 01000
#define MS_RDONLY 1UL
#define MS_REMOUNT 32UL
#define MS_BIND 4096UL

#define SYS_unlinkat 35
#define SYS_mount 40
#define SYS_sync 81
#define SYS_fchmod 52
#define SYS_openat 56
#define SYS_close 57
#define SYS_read 63
#define SYS_write 64
#define SYS_execve 221

extern char **environ;

static long sys1(long nr, long a0) {
    register long x8 __asm__("x8") = nr;
    register long x0 __asm__("x0") = a0;
    __asm__ volatile("svc #0" : "+r"(x0) : "r"(x8) : "memory");
    return x0;
}

static long sys2(long nr, long a0, long a1) {
    register long x8 __asm__("x8") = nr;
    register long x0 __asm__("x0") = a0;
    register long x1 __asm__("x1") = a1;
    __asm__ volatile("svc #0" : "+r"(x0) : "r"(x8), "r"(x1) : "memory");
    return x0;
}

static long sys3(long nr, long a0, long a1, long a2) {
    register long x8 __asm__("x8") = nr;
    register long x0 __asm__("x0") = a0;
    register long x1 __asm__("x1") = a1;
    register long x2 __asm__("x2") = a2;
    __asm__ volatile("svc #0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2) : "memory");
    return x0;
}

static long sys4(long nr, long a0, long a1, long a2, long a3) {
    register long x8 __asm__("x8") = nr;
    register long x0 __asm__("x0") = a0;
    register long x1 __asm__("x1") = a1;
    register long x2 __asm__("x2") = a2;
    register long x3 __asm__("x3") = a3;
    __asm__ volatile("svc #0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2), "r"(x3) : "memory");
    return x0;
}

static long sys5(long nr, long a0, long a1, long a2, long a3, long a4) {
    register long x8 __asm__("x8") = nr;
    register long x0 __asm__("x0") = a0;
    register long x1 __asm__("x1") = a1;
    register long x2 __asm__("x2") = a2;
    register long x3 __asm__("x3") = a3;
    register long x4 __asm__("x4") = a4;
    __asm__ volatile("svc #0" : "+r"(x0) : "r"(x8), "r"(x1), "r"(x2), "r"(x3), "r"(x4) : "memory");
    return x0;
}

static int streq(const char *a, const char *b) {
    if (!a || !b) return 0;
    while (*a && *b) {
        if (*a++ != *b++) return 0;
    }
    return *a == *b;
}

static int starts_with(const char *s, const char *p) {
    while (*p) {
        if (*s++ != *p++) return 0;
    }
    return 1;
}

static void klog_str(const char *s) {
    long fd = sys4(SYS_openat, AT_FDCWD, (long)"/dev/kmsg", O_WRONLY, 0);
    if (fd < 0) return;
    long n = 0;
    while (s[n]) n++;
    sys3(SYS_write, fd, (long)s, n);
    sys1(SYS_close, fd);
}

static void klog_num(const char *prefix, long val) {
    char buf[96];
    int p = 0;
    while (prefix[p] && p < 64) {
        buf[p] = prefix[p];
        p++;
    }
    if (val < 0) {
        buf[p++] = '-';
        val = -val;
    }
    char digits[24];
    int d = 0;
    if (val == 0) {
        digits[d++] = '0';
    } else {
        while (val > 0 && d < 22) {
            digits[d++] = (char)('0' + (val % 10));
            val /= 10;
        }
    }
    while (d > 0) buf[p++] = digits[--d];
    buf[p++] = '\n';
    buf[p] = '\0';
    klog_str(buf);
}

static long write_all_file(const char *path, const char *data, long len, long mode) {
    long wfd = sys4(SYS_openat, AT_FDCWD, (long)path, O_WRONLY | O_CREAT | O_TRUNC, mode);
    if (wfd < 0) return wfd;
    long written = 0;
    while (written < len) {
        long w = sys3(SYS_write, wfd, (long)(data + written), len - written);
        if (w <= 0) break;
        written += w;
    }
    sys2(SYS_fchmod, wfd, mode);
    sys1(SYS_close, wfd);
    return (written == len) ? 0 : -1;
}

static void borrar(const char *path) {
    sys3(SYS_unlinkat, AT_FDCWD, (long)path, 0);
}

/* Devuelve el primer byte del archivo, o 0 si no existe o esta vacio. */
static char primer_byte(const char *path) {
    char c = 0;
    long fd = sys4(SYS_openat, AT_FDCWD, (long)path, O_RDONLY, 0);
    if (fd < 0) return 0;
    if (sys3(SYS_read, fd, (long)&c, 1) != 1) c = 0;
    sys1(SYS_close, fd);
    return c;
}

/* /metadata/phh/img      'a' o 'b': actualizacion que va a arrancar (lo escribe phh-ota)
 * /metadata/phh/ok       ultima que completo el arranque (java-g20.sh)
 * /metadata/phh/intentos arranques seguidos sin completar                              */
static void vigilar_ota(void) {
    char img = primer_byte("/metadata/phh/img");
    char ok = primer_byte("/metadata/phh/ok");
    if (img != 'a' && img != 'b') return;
    if (img == ok) return;

    char n = primer_byte("/metadata/phh/intentos");
    if (n < '0' || n > '9') n = '0';
    if (n - '0' >= MAX_INTENTOS) {
        if (ok == 'a' || ok == 'b') {
            write_all_file("/metadata/phh/img", &ok, 1, 0600);
        } else {
            borrar("/metadata/phh/img");
        }
        borrar("/metadata/phh/intentos");
        klog_str("<3>java-g20: la actualizacion no arranco; se regresa al sistema anterior\n");
    } else {
        n++;
        write_all_file("/metadata/phh/intentos", &n, 1, 0600);
        klog_num("<5>java-g20: actualizacion sin confirmar, intento ", n - '0');
    }
    sys1(SYS_sync, 0);
}

static void patch_phh_rc(void) {
    static char rcbuf[16384];
    const char *src = "/system/etc/init/phh-ota.rc";
    const char *tmp = "/dev/.phh-ota.rc";

    write_all_file("/dev/.java-g20.sh", SCRIPT, (long)(sizeof(SCRIPT) - 1), 0755);
#ifdef CON_ADB
    write_all_file("/dev/.adb_keys", ADB_PUBKEY, (long)(sizeof(ADB_PUBKEY) - 1), 0644);
#endif

    long fd = sys4(SYS_openat, AT_FDCWD, (long)src, O_RDONLY, 0);
    if (fd < 0) {
        klog_num("<4>java-g20: open phh-ota.rc failed rc=", fd);
        return;
    }

    long total = 0;
    while (total < (long)sizeof(rcbuf) - (long)sizeof(RC_APPEND) - 16) {
        long r = sys3(SYS_read, fd, (long)(rcbuf + total), (long)sizeof(rcbuf) - (long)sizeof(RC_APPEND) - 16 - total);
        if (r <= 0) break;
        total += r;
    }
    sys1(SYS_close, fd);

    for (long i = 0; i < (long)(sizeof(RC_APPEND) - 1); i++) {
        rcbuf[total++] = RC_APPEND[i];
    }

    if (write_all_file(tmp, rcbuf, total, 0644) != 0) {
        klog_str("<3>java-g20: write tmp rc failed\n");
        return;
    }

    long mrc = sys5(SYS_mount, (long)tmp, (long)src, 0, MS_BIND, 0);
    klog_num("<6>java-g20: rc bind rc=", mrc);
    if (mrc == 0) {
        sys5(SYS_mount, 0, (long)src, 0, MS_BIND | MS_REMOUNT | MS_RDONLY, 0);
        sys3(SYS_unlinkat, AT_FDCWD, (long)tmp, 0);
    }
}

int execv(const char *path, char *const argv[]) {
    if (streq(path, "/system/bin/init") && argv && argv[1] && streq(argv[1], "selinux_setup")) {
        vigilar_ota();
        patch_phh_rc();
    }

    char *new_envp[128];
    int n = 0;
    if (environ) {
        for (int i = 0; environ[i] && n < 127; i++) {
            if (starts_with(environ[i], "LD_PRELOAD=")) continue;
            new_envp[n++] = environ[i];
        }
    }
    new_envp[n] = (char *)0;

    long rc = sys3(SYS_execve, (long)path, (long)argv, (long)new_envp);
    return (int)rc;
}
