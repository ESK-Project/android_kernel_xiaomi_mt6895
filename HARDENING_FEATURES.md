# Hardening features

| Feature | Status / reference | Configuration and verification | Cost and compatibility |
| --- | --- | --- | --- |
| SLUB debug settings read-only after init | Implemented from GrapheneOS `kernel_common-5.10` snapshot `5910e1e2c`; original commit and author unavailable in shallow history | `CONFIG_SLUB_DEBUG`; plato generated config disables it | No active effect in default plato build; no expected runtime cost. Boot parameter parser writes only during initialization. |
| Clear freed heap memory | Existing Linux 5.10 implementation enabled for plato | `CONFIG_INIT_ON_FREE_DEFAULT_ON=y`; generated config verified. Boot parameter `init_on_free=0` overrides it. | Reduces lifetime of freed data; Kconfig reports typical 3–5% overhead, potentially higher. Measure battery, thermal and latency on device; SLAB poisoning and allocator exceptions affect coverage. |
| Allocation and stack initialization | Already implemented | `INIT_ON_ALLOC_DEFAULT_ON=y`, `INIT_STACK_ALL_ZERO=y` in generated config | Boot parameters can override heap initialization; runtime unverified. |
| Freelist hardening and randomization, hardened usercopy | Already implemented | Both `SLAB_FREELIST_*` and `HARDENED_USERCOPY` enabled; fallback disabled | Vendor workload compatibility unverified. |
| CFI, SCS, VMAP stack, strong stack protector | Already implemented | Enabled in generated config; per-task stack protector disabled | Clang/LTO and vendor module compatibility require full build and device testing. |
| PAN, BTI, KASLR and strict RWX | Already implemented | Generated config enabled; pointer authentication disabled | Hardware and bootloader-dependent behavior remains unverified. |
| FORTIFY | Requires dependencies | Existing Kconfig explicitly excludes Clang; not enabled | Requires compatible backport and vendor build validation. |
| SLUB canary, page sanitization verification, list hardening, page table check, stack erasure | Requires investigation/dependencies | GrapheneOS 5.10 / upstream reference; not implemented | Memory, performance, ABI and architecture interactions require review. |
| Early boot zeroing | Requires hardware validation and dependencies | GrapheneOS 5.10 snapshot | Reserved memory and firmware/modem interactions are high risk; not enabled. |
