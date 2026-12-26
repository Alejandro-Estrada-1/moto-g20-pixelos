typedef unsigned long u64;
typedef unsigned int u32;
typedef unsigned char u8;

int init_module(void) { return 0; }
void cleanup_module(void) {}

/* Dummy 1-byte executable sections required by ARM64 CONFIG_ARM64_MODULE_PLTS & DYNAMIC_FTRACE */
__asm__(
    ".section .plt, \"ax\", @progbits\n.balign 16\n.byte 0\n"
    ".section .init.plt, \"ax\", @progbits\n.byte 0\n"
    ".section .text.ftrace_trampoline, \"ax\", @progbits\n.byte 0\n"
    ".previous\n"
);

struct modversion_info {
    u64 crc;
    char name[56];
};

static const struct modversion_info ____versions[]
__attribute__((used, section("__versions"), aligned(8))) = {
    { 0x934d8f75ULL, "module_layout" },
};

static const char __modinfo_license[] __attribute__((used, section(".modinfo"), aligned(1))) = "license=GPL v2";
static const char __modinfo_vermagic[] __attribute__((used, section(".modinfo"), aligned(1))) = "vermagic=4.14.357-openela-java17 SMP preempt mod_unload modversions aarch64";
static const char __modinfo_name[] __attribute__((used, section(".modinfo"), aligned(1))) = "name=sprdwl_ng";
static const char __modinfo_depends[] __attribute__((used, section(".modinfo"), aligned(1))) = "depends=";

/* Exact struct module layout for 4.14.357-openela-java17 (size 0x380, name@0x18, init@0x150, exit@0x320) */
struct stub_module {
    u8 pad0[0x18];
    char name[56];
    u8 pad1[0x150 - 0x18 - 56];
    int (*init)(void);
    u8 pad2[0x320 - 0x150 - 8];
    void (*exit)(void);
    u8 pad3[0x380 - 0x320 - 8];
};

struct stub_module __this_module
__attribute__((used, section(".gnu.linkonce.this_module"), aligned(128))) = {
    .name = "sprdwl_ng",
    .init = init_module,
    .exit = cleanup_module,
};
