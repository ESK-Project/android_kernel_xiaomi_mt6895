# Plato hardening progress

Branch: `hardening/plato`. Baseline: `dc538c086bc0263b515f60ada0ccd8daaa53135a`, Linux 5.10.275. All three supplied kernel Git repositories are shallow snapshots; original patch authors and individual change commits are unavailable locally. No remote changes or flashing were performed.

## Implemented

- SLUB boot-time debug settings are read-only after initialization, following the GrapheneOS 5.10 snapshot. This affects builds with `CONFIG_SLUB_DEBUG`; the generated plato configuration has it disabled.
- SLUB allocation-order limits, minimum object count and memcg sysfs toggle are read-only after initialization; the changed `mm/slub.o` compiled successfully. These settings are written only during boot.
- Plato enables the existing `INIT_ON_FREE_DEFAULT_ON`; generated configuration retains both allocation and free initialization. Page and slab allocator paths have existing mechanisms to avoid redundant initialization. Actual overhead and device compatibility remain unmeasured.
- Baseline configuration generated from `gki_defconfig`, `vendor/xiaomi_mt6895.config`, and `vendor/plato.config` using Clang r639965. The resulting config has SCS, CFI, VMAP_STACK, PAN, BTI, KASLR, strict kernel/module RWX, strong stack protector, freelist randomization/hardening, hardened usercopy, stack zeroing and restricted dmesg. Presence in config is not proof of runtime hardware activation.
- The generated configuration also has `DEBUG_LIST=y` and `BUG_ON_DATA_CORRUPTION=y`, so the existing linked-list validity checks and BUG-on-corruption behavior are enabled. ZRAM is a module and MGLRU is enabled; neither has been runtime tested.
- The updated configuration was regenerated and confirms `INIT_ON_FREE_DEFAULT_ON=y`. `mm/slub.o` compiled with `CONFIG_SLUB_DEBUG=y` in a separate output directory. `git diff --check` passed.
- An experimental, default-off GrapheneOS-inspired SLUB canary backport has been added. Its object compiled with canaries on (SLUB debug on and off) and off. It handles partial bulk allocation failures explicitly and excludes KASAN pending further validation. It has not been runtime tested.
- Added default-off `PAGE_SANITIZE_VERIFY` to detect nonzero data in pages allocated with init-on-free active; `mm/page_alloc.o` compiled with it enabled. It excludes KASAN pending validation and can panic on detection.
- Marked SLAB bootstrap state and sysctl bounds read-only after initialization; their objects compiled. Added GrapheneOS-style in-page randomization of exec argument strings, honoring `ADDR_NO_RANDOMIZE` and `randomize_va_space`; `fs/exec.o` compiled.
- Added `kernel.deny_new_usb2`, initially zero, to gate new USB host enumeration and gadget connection requests. The sysctl and both USB objects compiled; Android userspace integration and hardware behavior are not tested.
- An `Image.gz modules` build with the baseline configuration was resumed and reached LTO for `vmlinux.o` after compiling the kernel and vendor objects. It was stopped when memory pressure rose to about 14 GiB of 15 GiB RAM in use and 22 GiB of swap; it did not validate linking, modules or a bootable image. Sources changed during this build, so a subsequent incremental rebuild is required. Output and log are in `/tmp/plato-hardening-baseline` while that temporary directory persists. One host `modpost.c` compiler warning was observed; no complete warning comparison was performed.

## Remaining work and blockers

- The implementation is incomplete: allocator canaries and page verification require runtime validation; FORTIFY, newer list integrity, stack erasure, page-table checks and early-boot sanitization still need dependency review, implementation and validation. The GrapheneOS snapshot differs substantially in allocator and memory-management internals; do not replace files wholesale.
- `FORTIFY_SOURCE` depends on `!CC_IS_CLANG` in this tree. A tested Clang-compatible implementation is required, not just a defconfig change.
- Full vendor build, module ABI and runtime testing are not established. Hardware peripherals, Android startup, KernelSU, hardened_malloc, power and thermal behavior require actual device testing.
- Next: resume the incremental baseline build on a machine with enough memory for full LTO, identify and fix any failures; then build the changed config and all device DT targets and modules. Test canaries including allocation failure, debug and hardened usercopy paths before considering default enablement.
