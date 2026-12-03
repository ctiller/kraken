# Test: 256-bit vpclmulqdq computes independent 128-bit lane carry-less products
# Requires: vpclmulqdq

subq $0x60, %rsp
movq $0x0123456789abcdef, %rax
movq %rax, 0(%rsp)
movq $0xfedcba9876543210, %rax
movq %rax, 8(%rsp)
movq $0x8000000000000001, %rax
movq %rax, 16(%rsp)
movq $0xffffffffffffffff, %rax
movq %rax, 24(%rsp)
movq $0xdeadbeefcafebabe, %rax
movq %rax, 32(%rsp)
movq $0x13579bdf2468ace0, %rax
movq %rax, 40(%rsp)
movq $0x5555555555555555, %rax
movq %rax, 48(%rsp)
movq $0xaaaaaaaaaaaaaaaa, %rax
movq %rax, 56(%rsp)

vmovdqu 0(%rsp), %ymm0
vmovdqu 32(%rsp), %ymm1

# All four selector pairs across both 128-bit lanes
vpclmulqdq $0x00, %ymm1, %ymm0, %ymm2
vpclmulqdq $0x01, %ymm1, %ymm0, %ymm3
vpclmulqdq $0x10, %ymm1, %ymm0, %ymm4
vpclmulqdq $0x11, %ymm1, %ymm0, %ymm5

# Ignored immediate bits and unaligned 256-bit memory operand
vpclmulqdq $0xee, 4(%rsp), %ymm0, %ymm6
vpclmulqdq $0xff, 4(%rsp), %ymm1, %ymm7

# Same-register aliasing and flag preservation
vmovdqu %ymm0, %ymm8
movq $-1, %rax
addq $1, %rax
vpclmulqdq $0x10, %ymm8, %ymm8, %ymm8

leaq 0x60(%rsp), %rsp
