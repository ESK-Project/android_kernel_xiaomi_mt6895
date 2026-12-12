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

The experimental `CONFIG_SLAB_CANARY` is disabled by default and depends on `!SLAB_MERGE_DEFAULT` and `!KASAN`. Before any device use, test normal and bulk allocation/free, partial bulk allocation failure, usercopy, cache constructors, RCU caches, KFENCE and SLUB debug configurations. Test corruption detection only in a disposable test environment: a detected mismatch causes a kernel BUG. Recheck vendor module ABI because the option changes `struct kmem_cache`.

On physical hardware, with a recovery path and a known-good image available, verify boot and Android startup; `/proc/config.gz` if exposed, boot arguments and kernel messages for initialization settings; SELinux enforcing; kernel warnings/panics; memory pressure and app startup. Exercise camera, display/touch, fingerprint, audio, Wi-Fi, Bluetooth, modem, charging, suspend/resume, and compare battery use, performance and thermal behavior. Validate vendor/vendor_boot/vendor_dlkm modules, Binder, ZRAM, MGLRU, hardened_malloc and each supported KernelSU variant. Record actual results; none have been tested here. Avoid destructive tests and automatic flashing.
