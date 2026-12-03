# Test: 512-bit vpclmulqdq computes four independent 128-bit lane carry-less products
# Requires: avx512f, vpclmulqdq

subq $0x100, %rsp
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
movq $0x1122334455667788, %rax
movq %rax, 64(%rsp)
movq $0x99aabbccddeeff00, %rax
movq %rax, 72(%rsp)
movq $0x0000000000000001, %rax
movq %rax, 80(%rsp)
movq $0x8000000000000000, %rax
movq %rax, 88(%rsp)
movq $0x7fffffffffffffff, %rax
movq %rax, 96(%rsp)
movq $0x0f0f0f0f0f0f0f0f, %rax
movq %rax, 104(%rsp)
movq $0xf0f0f0f0f0f0f0f0, %rax
movq %rax, 112(%rsp)
movq $0x0102030405060708, %rax
movq %rax, 120(%rsp)

vmovdqu32 0(%rsp), %zmm0
vmovdqu32 64(%rsp), %zmm1

# All four selector pairs across all four 128-bit lanes, including high EVEX registers
vpclmulqdq $0x00, %zmm1, %zmm0, %zmm2
vpclmulqdq $0x01, %zmm1, %zmm0, %zmm3
vpclmulqdq $0x10, %zmm1, %zmm0, %zmm16
vpclmulqdq $0x11, %zmm1, %zmm0, %zmm31

# Ignored immediate bits and unaligned 512-bit memory operand
vpclmulqdq $0xef, 4(%rsp), %zmm0, %zmm4
vpclmulqdq $0xfe, 4(%rsp), %zmm1, %zmm5

# Narrower writes zero the upper lanes of zmm
vmovdqu32 %zmm0, %zmm6
vpclmulqdq $0x01, %ymm1, %ymm0, %ymm6
vmovdqu32 %zmm0, %zmm7
vpclmulqdq $0x10, %xmm1, %xmm0, %xmm7

# Flag preservation
movq $-1, %rax
addq $1, %rax
vpclmulqdq $0x11, %zmm1, %zmm0, %zmm8

leaq 0x100(%rsp), %rsp
