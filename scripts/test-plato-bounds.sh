#!/bin/sh
# SPDX-License-Identifier: GPL-2.0
# Run from the kernel root with a prepared arm64 Clang LTO output directory.
set -eu
out=$(realpath "${1:?pass the kernel output directory}")
for opt in FORTIFY_SOURCE HARDENED_USERCOPY LTO_CLANG; do
	grep -qx "CONFIG_$opt=y" "$out/.config" || {
		echo "Need CONFIG_$opt=y" >&2
		exit 1
	}
done

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
echo 'obj-m += bounds.o' > "$tmp/Makefile"
cat > "$tmp/bounds.c" <<'EOF'
#include <linux/uaccess.h>
#include <linux/string.h>

char small[8], large[16];
void *(*copy_fn)(void *, const void *, size_t) = memcpy;

#ifdef BAD
void bad_write(void) { memcpy(small, large, 9); }
void bad_read(void) { memcpy(large, small, 9); }
bool bad_dest(void) { return check_copy_size(small, 9, false); }
bool bad_src(void) { return check_copy_size(small, 9, true); }
#else
bool bounds(size_t len)
{
	memcpy(small, large, len);
	return check_copy_size(small, 8, false) &&
	       check_copy_size(small, 8, true);
}
#endif
EOF

compile_bounds()
{
	make -s O="$out" ARCH=arm64 LLVM=1 LLVM_IAS=1 M="$tmp" \
		EXTRA_CFLAGS="$1" bounds.o &&
	ld.lld -r "$tmp/bounds.o" -o "$tmp/linked.o"
}

compile_bounds ""
llvm-nm -u "$tmp/linked.o" | grep -w fortify_panic
if compile_bounds -DBAD > "$tmp/log" 2>&1; then
	echo "Unexpected success for oversized copies" >&2
	exit 1
fi
cat "$tmp/log"
for diagnostic in __write_overflow __read_overflow2 __bad_copy_to __bad_copy_from; do
	grep -qw "$diagnostic" "$tmp/log"
done
echo "PASS: all four expected bounds diagnostics found"
