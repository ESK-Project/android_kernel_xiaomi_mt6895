# Plato hardening progress

Branch: `hardening/plato`. Baseline: `dc538c086bc0263b515f60ada0ccd8daaa53135a`, Linux 5.10.275. All three supplied kernel Git repositories are shallow snapshots; original patch authors and individual change commits are unavailable locally. No remote changes or flashing were performed.

The plato fragment enables SLUB canaries, sanitized page verification, early free-memory clearing and sub-page brk randomization together for device testing. The merged configuration retained all four options and init-on-free. The ARM64 boot memory, page allocator, SLUB and MM utility objects compiled together with this configuration.

## Stage 7 BPF and allocation diagnostics, 2026-12-13

- Both reference kernels initialize bpf_jit_harden to 2. The plato option also starts the separate JIT symbol switch at 0. Existing unprivileged BPF policy and JIT_ALWAYS_ON remain enabled. The arm64 JIT calls bpf_jit_blind_constants and the verifier accounts for blinding. The compiled core object had initial values 1, 2 and 0 for enable, harden and kallsyms.
- The previous vmallocinfo range fields already used %pK. Added filtering for caller offsets, the unresolved symbol fallback and physical addresses at the strictest setting. Other proc interfaces and Android vendor hooks are unchanged.
- Combined relocatable LTO links passed for BPF core, verifier, syscall, ARM64 JIT, networking, net sysctls and seccomp, and separately for vmalloc, kallsyms, modules, vsprintf and sysctl. A temporary host harness checked 24 policy combinations and 18 display cases using the source branches with simulated credentials, symbol lookup and formatting. Runtime behavior and performance are pending.

## Stage 7 interface restrictions, 2026-12-13

- The previous owner boot report predates this change. Stage 6 early clearing was already enabled in the earlier profile. Reserved-memory coverage and timing still need dedicated validation.
- The local GrapheneOS and linux-hardened snapshots lack the upstream io_uring setup sysctls. Backported the mode and group checks, using register_sysctl_init in the existing 5.10 initialization routine. The plato build keeps IO_URING, SECCOMP_FILTER and USERFAULTFD. USER_NS is already off. The linux-hardened unprivileged user namespace switch is therefore inapplicable.
- In both local Android trees no-mount returned before the debugfs API was ready. The local change makes that mode usable by kernel drivers while keeping debugfs out of the filesystem registry. The separate tracefs interface is unchanged.
- Clang r639965 compiled and relocatably linked io_uring, sysctl, proc_sysctl and seccomp together, and debugfs, libfs and tracing together. Mali core, MediaTek display debug and Xiaomi display debugfs passed individual LTO links. A temporary host harness used the source functions with simulated credentials and mount operations. It passed 36 mode and group combinations and six debugfs initialization cases including failures. Actual Android permissions and driver startup remain untested.

## Device report, 2026-12-13

After stages 4 and 5, the owner reported building and flashing the kernel on Xiaomi 12T (plato). It booted and was working in initial use. The branch tip at the time of the report was 6843aae35. The exact flashed revision, runtime configuration and boot log were not supplied. Earlier build notes record results at each step.

## Stage 5 update, 2026-12-13

- Neither local 5.10 reference includes PAGE_TABLE_CHECK. Adapted Linux v6.1 core df4e817b7108 and arm64 support 42b2547137f5. The configured scope is 4 KiB pages, 39-bit VA, no hugetlb, no ZONE_DEVICE and no /dev/mem. Transparent huge pages remain enabled. The boot parameter page_table_check=off can override the default.
- Established reverse mappings before PTE publication on swap and migration paths. Accounted direct khugepaged clears, skipped temporarily invalid PMDs during splits and adapted 8db4bab826ccc9ec10fa41736a48031cd338d392 for shared zero mappings. Sparse page extension setup searches past no-map holes at section starts. No changes to MADV_DONTNEED_LOCKED, reclamation, address randomization or mapping limits.
- Clang r639965 compiled the affected MM paths and selected Mali, display GEM, camera ISP, DMA, DMA-BUF and IOMMU objects. Individual relocatable links passed. A combined LTO link of page_table_check, page_ext, page_alloc, memory, huge_memory, khugepaged, migrate and swapfile resolved all checker functions. Confirmed the arm64 MMU references ptdump_check_wx.
- A temporary host harness exercised the actual counter routines with model page metadata and single-threaded substitutes for atomic operations. Shared read-only anonymous and writable file mappings and a 512-page split balanced. Negative cases detected underflow, writable anonymous aliases, type mismatch and reuse while mapped. This does not test concurrency, live page tables, hardware or a complete kernel link.

## Stage 4 update, 2026-12-13

The owner reported a successful build, flash, boot and working protections after the DRM and Wi-Fi fixes. The pre-stage-4 branch tip was 398fc1115. The exact flashed revision and individual test results were not supplied. Earlier build notes below describe the state at each step.

- 407328091 enables the existing scheduler checks on plato. Both panic messages were present in the linked scheduler object. The initial task and allocated shadow stacks have end markers in this tree.
- bf03e632f adds an arm64 stack sweep at the common EL0 return site. Both supplied reference kernels use GCC STACKLEAK here. This local implementation uses the saved register frame boundary instead of compiler depth tracking. It leaves the separate shadow stack and context switch code unchanged.
- Clang r639965 built entry.S and the entry-common, process, signal, syscall, fork, scheduler and SCS objects. The C objects passed individual relocatable LTO links with CFI enabled. A local model of the disassembly checked every written offset for the generated stack layout and skipped 2048 other 16-byte aligned SP offsets from 0 through 32768. The new profile still needs a complete build, boot and latency measurements.

## Interface and SELinux hardening

- Read-only observations on the original Android 17 kernel 5.10.275/9a9ca844 showed SELinux active and enforcing, DEVELOP enabled, kptr_restrict 2, perf_event_paranoid -1, unprivileged_bpf_disabled 0 and all four protected path sysctls 0. The running kernel differs from this branch. CMA totaled 824 MiB. CMA and memblock debug directories were unavailable even to root, so the dynamic addresses remain unresolved.
- BakaSU ee6f4c6 contains Magica manager and userspace code. Its documented automatic privilege escalation depends on permissive SELinux. The merged plato config now excludes SELinux development and disable switches. llvm-nm found selinux_init and sel_read_enforce and no enforcing_setup, sel_write_enforce or sel_write_disable in the compiled hooks and selinuxfs objects. BakaSU kernel/selinux/selinux_defs.h provides an enforcing-only branch. Root module compatibility still needs a full build.
- Compiled the SELinux directory, security core, TTY, namei, sysctl, perf and BPF objects in the updated configuration. New restrictions are enabled. Full link, Android boot and device validation are pending.

## Combined plato checks

- The Android 17 device snapshot from 5.10.275/9a9ca844 has 45 fixed reserved-memory ranges, including 40 with no-map. All 45 were fully covered by reserved entries in /proc/iomem. The two reusable CMA pools (696 and 112 MiB) and VCP share (0x201000 bytes) specify sizes dynamically. The saved log lacked early boot records and ADB was disconnected on recheck. Placement and initialization success remain unconfirmed. The OF code can release reservations when initialization fails. Recheck on the target boot.
- Fixed first growth and final shrink of the sub-page brk heap. A host harness exercised the bounds calculation for 147456 transitions across all 4096 offsets. Device syscall testing remains pending.
- Added a SLUB tail padding check before usercopy canary reads and moved cached task and shadow stack clearing to release on plato.
- The merged plato config selected SECURITY_PERF_EVENTS_RESTRICT, SECURITY_KPTR_RESTRICT and PROC_MEM_FORCE_PTRACE alongside the previous protections. Compiled the perf, sysctl, kallsyms, vsprintf, proc base, mmap, SLUB, usercopy, fork and SCS objects together with Clang, full LTO and CFI. Final link and hardware tests remain pending.

## Implemented

- SLUB boot-time debug settings are read-only after initialization, following the GrapheneOS 5.10 snapshot. This affects builds with `CONFIG_SLUB_DEBUG`; the generated plato configuration has it disabled.
- SLUB allocation-order limits, minimum object count and memcg sysfs toggle are read-only after initialization; the changed `mm/slub.o` compiled successfully. These settings are written only during boot.
- Plato enables the existing `INIT_ON_FREE_DEFAULT_ON`; generated configuration retains both allocation and free initialization. Page and slab allocator paths have existing mechanisms to avoid redundant initialization. Actual overhead and device compatibility remain unmeasured.
- Baseline configuration generated from `gki_defconfig`, `vendor/xiaomi_mt6895.config`, and `vendor/plato.config` using Clang r639965. The resulting config has SCS, CFI, VMAP_STACK, PAN, BTI, KASLR, strict kernel/module RWX, strong stack protector, freelist randomization/hardening, hardened usercopy, stack zeroing and restricted dmesg. Presence in config is not proof of runtime hardware activation.
- The generated configuration also has `DEBUG_LIST=y` and `BUG_ON_DATA_CORRUPTION=y`, so the existing linked-list validity checks and BUG-on-corruption behavior are enabled. ZRAM is a module and MGLRU is enabled; neither has been runtime tested.
- The updated configuration was regenerated and confirms `INIT_ON_FREE_DEFAULT_ON=y`. `mm/slub.o` compiled with `CONFIG_SLUB_DEBUG=y` in a separate output directory. `git diff --check` passed.
- An experimental GrapheneOS-inspired SLUB canary backport has been added. Its object compiled with canaries on (SLUB debug on and off) and off. It handles partial bulk allocation failures explicitly and excludes KASAN pending further validation. It has not been runtime tested.
- Added `PAGE_SANITIZE_VERIFY` to detect nonzero data in pages allocated with init-on-free active; `mm/page_alloc.o` compiled with it enabled. It excludes KASAN pending validation and can panic on detection.
- Marked SLAB bootstrap state and sysctl bounds read-only after initialization; their objects compiled. Added GrapheneOS-style in-page randomization of exec argument strings, honoring `ADDR_NO_RANDOMIZE` and `randomize_va_space`; `fs/exec.o` compiled.
- Added `kernel.deny_new_usb2`, initially zero, to gate new USB host enumeration and gadget connection requests. The sysctl and both USB objects compiled; Android userspace integration and hardware behavior are not tested.
- Enabled `BPF_UNPRIV_DEFAULT_OFF` for plato. The merged configuration retains `BPF_SYSCALL=y` and sets the new default; `kernel/bpf/syscall.o` compiled. Android userspace and rooted configurations have not been tested.
- Compiled the three DT targets from `build.config.xiaomi.common` (`mt6895.dtb`, `xaga.dtbo`, `plato.dtbo`) with the updated configuration. This is a source-level build check, not hardware validation.
- Added `ARM64_EARLY_MEMZERO`, adapted from the GrapheneOS early free-memory wipe. It executes after this tree's ARM64 CMA, KVM and crashkernel reservation steps and skips reserved and `NOMAP` ranges. `arch/arm64/mm/init.o` compiled with the option on and off. Firmware/coprocessor memory and later reservations still need device-specific validation; it excludes KASAN and crash-dump kernels.
- Added `RANDOMIZE_BRK_SUBPAGE`, adapted from GrapheneOS, with an overflow fallback to the existing implementation. `mm/util.o` compiled with it on and off; Android, compat processes and allocator behavior require runtime validation.
- An `Image.gz modules` build with the baseline configuration was resumed and reached LTO for `vmlinux.o` after compiling the kernel and vendor objects. It was stopped when memory pressure rose to about 14 GiB of 15 GiB RAM in use and 22 GiB of swap; it did not validate linking, modules or a bootable image. Sources changed during this build, so a subsequent incremental rebuild is required. Output and log are in `/tmp/plato-hardening-baseline` while that temporary directory persists. One host `modpost.c` compiler warning was observed; no complete warning comparison was performed.

## Remaining work and blockers

- The implementation is incomplete: allocator canaries, page verification and early-boot sanitization require runtime validation; newer list integrity needs review and the stage 5 page-table checks need runtime validation. The GrapheneOS snapshot differs substantially in allocator and memory-management internals; do not replace files wholesale.
- Stage 3 now enables Clang object bounds for usercopy and FORTIFY on plato. Both supplied reference snapshots exclude Clang from FORTIFY. Adapted the upstream Clang support to the older wrappers in include/linux/string.h. See HARDENING_FEATURES.md for provenance.
- With Clang r639965, full LTO and CFI, compiled and individually linked selected objects with ld.lld -r, including Binder, SLUB, usercopy, BPF, skbuff, MT6895 clock, pinctrl, CMDQ, CCCI image loading and MediaTek SD. Built kvm_nvhe.o and found no fortify_panic reference there. The standalone bounds probe passed. Full image link, all vendor modules, ABI and runtime validation remain pending.
- The GCC STACKLEAK plugin remains separate from ARM64_ERASE_TASK_STACK. In a separate test config, per-task stack protection enabled alongside CFI and SCS and `arch/arm64/kernel/process.o` and `kernel/fork.o` compiled. The supplied GKI configuration explicitly disables it; enabling it also removes the global `__stack_chk_guard` export used by modules built for the existing mode. Keep it disabled until vendor module dependencies and runtime behavior are validated. `/dev/mem` is already disabled, so `STRICT_DEVMEM` does not apply.
- Compare the stage 4–5 profile with the earlier build under load. Module ABI, hardware peripherals, KernelSU, hardened_malloc, power and thermal behavior require targeted testing. See HARDENING_TESTING.md.
