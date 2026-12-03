# Test: movnti (32-bit and 64-bit non-temporal store), including suffixed aliases,
# unaligned addresses, complex addressing, and flag preservation.

subq $0x40, %rsp

# Initialize stack slots with sentinel bytes to verify exact store widths
movabsq $0xaaaaaaaaaaaaaaaa, %r12
movq %r12, 0(%rsp)
movq %r12, 8(%rsp)
movq %r12, 16(%rsp)
movq %r12, 24(%rsp)
movq %r12, 32(%rsp)
movq %r12, 40(%rsp)

# Source values
movl $0x12345678, %eax
movl $0xdeadbeef, %ebx
movabsq $0x0123456789abcdef, %rcx
movabsq $0xfedcba9876543210, %rdx
movq $1, %rsi

# Aligned 32-bit and 64-bit stores (unsuffixed and suffixed)
movnti %eax, (%rsp)
movntil %ebx, 8(%rsp)
movnti %rcx, 16(%rsp)
movntiq %rdx, 24(%rsp)

# Unaligned store and scaled-index addressing
movnti %eax, 33(%rsp)
movnti %rcx, 32(%rsp,%rsi,8)

# Read back full 64-bit slots to verify stored values and untouched adjacent bytes
movq 0(%rsp), %r8
movq 8(%rsp), %r9
movq 16(%rsp), %r10
movq 24(%rsp), %r11
movq 32(%rsp), %r13
movq 40(%rsp), %r14

addq $0x40, %rsp

# Verify movnti preserves status flags and DF
std
movq $1, %r15
subq $2, %r15
movnti %eax, -8(%rsp)
movnti %rcx, -16(%rsp)
