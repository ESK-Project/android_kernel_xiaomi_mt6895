# Build and device verification

From the kernel tree, generate the plato configuration outside the source tree (adjust paths as needed):

```sh
mkdir -p /tmp/plato-out
KCONFIG_CONFIG=/tmp/plato-out/.config scripts/kconfig/merge_config.sh -m \
  arch/arm64/configs/gki_defconfig arch/arm64/configs/vendor/xiaomi_mt6895.config \
  arch/arm64/configs/vendor/plato.config
export PATH=/mnt/Data/kernelhardening/clang-r639965/bin:$PATH
make O=/tmp/plato-out ARCH=arm64 LLVM=1 LLVM_IAS=1 CLANG_TRIPLE=aarch64-linux-gnu- olddefconfig
make -j8 O=/tmp/plato-out ARCH=arm64 LLVM=1 LLVM_IAS=1 CLANG_TRIPLE=aarch64-linux-gnu- Image.gz modules
```

The Xiaomi build configuration also requests `vendor/mediatek/mt6895.dtb`, `vendor/mediatek/xaga.dtbo` and `vendor/mediatek/plato.dtbo`. A complete Android vendor build environment, module packaging, signing and ABI checks may require additional inputs. Successful configuration alone is not a bootable image.

Those three DT targets compiled successfully with the updated configuration and bundled Clang toolchain. Their compilation does not validate the hardware or the kernel image.

The experimental `CONFIG_SLAB_CANARY` is enabled in the plato test build and depends on `!SLAB_MERGE_DEFAULT` and `!KASAN`. Before any device use, test normal and bulk allocation/free, partial bulk allocation failure, usercopy, cache constructors, RCU caches, KFENCE and SLUB debug configurations. Test corruption detection only in a disposable test environment: a detected mismatch causes a kernel BUG. Recheck vendor module ABI because the option changes `struct kmem_cache`.

`CONFIG_PAGE_SANITIZE_VERIFY` is enabled in the plato test build. With `init_on_free=1`, it scans freshly allocated pages and BUGs on nonzero contents. Validate boot, memory onlining, DMA, vendor allocation paths, memory pressure and performance in a disposable test environment before considering it for ordinary use. It is not compatible with KASAN in this backport.

`CONFIG_ARM64_EARLY_MEMZERO` is enabled in the plato test build and incompatible with KASAN and crash-dump configurations. Before booting this build, check the complete bootloader/device-tree/firmware memory map, including modem, secure world, coprocessors, framebuffer, ramoops and any reservations made after the wipe. The implementation clears only memblock free non-`NOMAP` ranges after the ARM64 CMA, KVM and crashkernel reservation calls, but that cannot protect firmware memory that was never described to memblock. Measure boot-time impact and exercise cold and warm boot, modem, camera and suspend/resume with a recovery path available.

`CONFIG_RANDOMIZE_BRK_SUBPAGE` is enabled in the plato test build. In a test build, compare initial `brk` values across repeated launches and verify the `ADDR_NO_RANDOMIZE` and ASLR-disabled cases. Exercise 32-bit and 64-bit programs, `brk`/`sbrk`, Android runtime, hardened_malloc and other allocators before considering use. The option changes the alignment of the initial program break.

`kernel.deny_new_usb2` starts at 0 and requires `CAP_SYS_ADMIN` to change. When set to 1 it gates new host device enumeration and gadget connection requests; it does not disconnect already connected devices or automatically follow screen-lock state. In a controlled device test, verify host and gadget denial, restore the value to 0, reconnect and test data, ADB, OTG and charging. Concurrent or alternate controller paths require separate validation.

Check `kernel.unprivileged_bpf_disabled` after boot: the kernel default is 2, but Android init or vendor policy may change it. Verify that unprivileged BPF is denied while the Android networking, tracing and security services that require privileged BPF continue to work. Test supported KernelSU variants separately.

On physical hardware, with a recovery path and a known-good image available, verify boot and Android startup; `/proc/config.gz` if exposed, boot arguments and kernel messages for initialization settings; SELinux enforcing; kernel warnings/panics; memory pressure and app startup. Exercise camera, display/touch, fingerprint, audio, Wi-Fi, Bluetooth, modem, charging, suspend/resume, and compare battery use, performance and thermal behavior. Validate vendor/vendor_boot/vendor_dlkm modules, Binder, ZRAM, MGLRU, hardened_malloc and each supported KernelSU variant. Record actual results; none have been tested here. Avoid destructive tests and automatic flashing.

## Combined profile regression checks

Read /proc/sys/kernel/perf_event_paranoid and /proc/sys/kernel/kptr_restrict after Android init. The kernel starts at 3 and 2 respectively. Record any userspace overrides. Verify unprivileged perf denial and privileged simpleperf operation, kallsyms masking, KernelSU startup, debugger attachment and Android tombstones. Check the boot parameter proc_mem.force_override if tracing behavior differs.

In a fresh test process with a nonaligned initial brk, grow by one byte and access it, cross a page boundary, then shrink to the initial break and check the mapping disappears. Repeat on native and compat builds. Exercise thread creation and exit under load, compare teardown latency and check for SCS or usercopy reports. Capture early reserved-memory and CMA messages for the two dynamic pools and VCP share.

## SELinux and interface checks

After booting the matching build, compare the running config with the plato fragment. Check getenforce, /sys/kernel/security/lsm and /sys/fs/selinux/enforce. Expect Enforcing, selinux in the active list and 1. Inspect policy load and AVC logs, including app startup, networking, terminal sessions and root manager initialization. Rebuild modules using SELinux internals because DEVELOP affects struct selinux_state. Global enforcing mode alone cannot establish the permissions of every domain.

Read /proc/sys/fs/protected_{symlinks,hardlinks,fifos,regular} after Android init. Kernel defaults are 1, 1, 2 and 2 respectively. Compare with userspace policy, and check shared temporary file workflows and terminal applications for regressions. The device snapshot predates these changes.

## Stage 3 compiler bounds checks

After preparing the merged configuration with the bundled LLVM tools on PATH, run from the kernel root

```sh
make O=/tmp/plato-out ARCH=arm64 LLVM=1 LLVM_IAS=1 prepare
scripts/test-plato-bounds.sh /tmp/plato-out
```

The script only compiles and relocatably links temporary objects on the build host. It checks an exact-size usercopy, taking the address of memcpy and a fortify_panic reference for variable-length memcpy. The second link should emit four expected errors for reading and writing nine bytes with an eight-byte buffer. Look for the final PASS and exit status zero. Full LTO may defer diagnostics until linking. Check full image and module build logs for additional diagnostics before boot testing. Review the affected buffer lengths and object layouts at each failing call site.

## Stage 4 stack checks

Compare against the booted pre-stage-4 build using the same device workload. Confirm ARM64_ERASE_TASK_STACK, SCHED_STACK_END_CHECK, SHADOW_CALL_STACK, VMAP_STACK and INIT_STACK_ALL_ZERO in the merged configuration.

For the 16 KiB stack and 336-byte pt_regs layout, inspect finish_ret_to_user in arch/arm64/kernel/entry.o with llvm-objdump -dr. The expected write interval is [8, 16048) relative to the task stack base. A mismatched SP must skip all stores. The code should leave SP and x18 unchanged. Recompute the interval from THREAD_SIZE and S_FRAME_SIZE if the layout changes.

On a test build check boot, native and compat app launch where available, fork/exec, signal delivery, sleep/wake and repeated task switching. Watch for stack end failures and watchdog reports. Compare syscall throughput, tail latency, UI frame times and power under identical workloads. The sweep also runs on interrupts returning to userspace. Commit bf03e632f isolates the sweep for regression testing independently of the scheduler checks.

## Stage 5 page tables and kernel permissions

Use a full kernel and module rebuild. The owner reported successful boot and initial operation after stages 4 and 5. Per-feature checks remain open. Keep the known bootable image available. The checker uses BUG_ON for inconsistent mappings, so an accounting error can interrupt boot or normal operation.

- Check the merged configuration for PAGE_TABLE_CHECK, PAGE_TABLE_CHECK_ENFORCED, DEBUG_WX, STRICT_KERNEL_RWX and STRICT_MODULE_RWX. Check the boot log for `page_table_check: enabled`, `allocated ... bytes of page_ext` and `Checked W+X mappings: passed`. Investigate any W+X or non-UXN report. The audit runs once at boot.
- Compare the page_ext allocation to the previous image. Each tracked 4 KiB page uses eight counter bytes plus the base eight-byte flags word shared with other page_ext consumers. For 8 GiB of covered sections that is 16 MiB of counters and 16 MiB of base data, before other consumers and allocator overhead. Actual section coverage varies.
- Exercise normal app launch and fork, copy-on-write, shared memory, mprotect, mmap/mremap/unmap, ZRAM pressure, swap-in, THP split and collapse, and process teardown. Include camera recording, GPU rendering, display sleep/wake and DMA-BUF sharing. Check memory pressure, frame times and battery use against the prior build.
- If a failure occurs, preserve the first panic or warning, stack trace, boot parameters and exact build revision. The plato default for the checker is isolated in e5a90c175. The W+X audit is separate in cebe72b64.

## Stage 7 interface restrictions

After a full build and boot, compare Android startup and vendor services against the stage 5 build. The following observations require no writes to sysctls or mounts.

- Read /proc/sys/kernel/io_uring_disabled and /proc/sys/kernel/io_uring_group. Expect 1 and -1 unless userspace changed the defaults. Inspect logs for services failing to handle EPERM from io_uring_setup. The access check only covers new rings. Seccomp and SELinux can also deny an operation.
- Check /proc/cmdline for a debugfs override and inspect /proc/filesystems and /proc/self/mountinfo for debugfs. With the default no-mount mode debugfs should be absent from both lists. A private kernel mount is not visible there. Verify display, GPU, tracing and vendor diagnostics separately. Tools that require /sys/kernel/debug may fail.

## Stage 7 BPF and vmallocinfo

- After boot, check the read-only observations of /proc/sys/net/core/bpf_jit_enable, bpf_jit_harden and bpf_jit_kallsyms. Expect 1, 2 and 0 respectively unless Android changed them. Check bpfloader and netd startup, app launches with seccomp filters, network accounting, VPN and tethering. Compare CPU cost and throughput with the prior profile.
- With kernel.kptr_restrict at 2, check /proc/vmallocinfo for zeroed address ranges and physical address fields. Caller names should have no offsets. Unknown callers should display [unknown]. Verify that diagnostic consumers still parse allocation sizes, page counts and flags. Avoid including full address listings in shared logs.
