# Test: EVEX 512-bit VAES instructions across four 128-bit lanes and upper ZMM zeroing
# Requires: avx512f, avx512vl, vaes

subq $0x100, %rsp
# Four distinct 128-bit state lanes at 0(%rsp)..63(%rsp)
movq $0x7060504030201000, %rax
movq %rax, 0(%rsp)
movq $0xf0e0d0c0b0a09080, %rax
movq %rax, 8(%rsp)
movq $0x0123456789abcdef, %rax
movq %rax, 16(%rsp)
movq $0xfedcba9876543210, %rax
movq %rax, 24(%rsp)
movq $0x1111222233334444, %rax
movq %rax, 32(%rsp)
movq $0x5555666677778888, %rax
movq %rax, 40(%rsp)
movq $0x9999aaaabbbbcccc, %rax
movq %rax, 48(%rsp)
movq $0xddddeeeeffff0000, %rax
movq %rax, 56(%rsp)
# Four distinct 128-bit key lanes at 64(%rsp)..127(%rsp)
movq $0xfa72afd2fd74aad6, %rax
movq %rax, 64(%rsp)
movq $0xfe76abd6f178a6da, %rax
movq %rax, 72(%rsp)
movq $0xdeadbeefcafebabe, %rax
movq %rax, 80(%rsp)
movq $0x55aa55aa33cc33cc, %rax
movq %rax, 88(%rsp)
movq $0x0f1e2d3c4b5a6978, %rax
movq %rax, 96(%rsp)
movq $0x8796a5b4c3d2e1f0, %rax
movq %rax, 104(%rsp)
movq $0x13579bdf2468ace0, %rax
movq %rax, 112(%rsp)
movq $0xa5a5a5a55a5a5a5a, %rax
movq %rax, 120(%rsp)
movq $0x0011223344556677, %rax
movq %rax, 128(%rsp)
movq $0x8899aabbccddeeff, %rax
movq %rax, 136(%rsp)

vmovdqu32 0(%rsp), %zmm0
vmovdqu32 64(%rsp), %zmm1

# 512-bit reg-reg-reg and unaligned mem-reg-reg across low and extended ZMM registers
vaesenc %zmm1, %zmm0, %zmm2
vaesenc 3(%rsp), %zmm0, %zmm16
vaesenclast %zmm1, %zmm2, %zmm3
vaesenclast 5(%rsp), %zmm0, %zmm17
vaesdec %zmm1, %zmm2, %zmm4
vaesdec 7(%rsp), %zmm0, %zmm18
vaesdeclast %zmm1, %zmm4, %zmm5
vaesdeclast 1(%rsp), %zmm0, %zmm19

# EVEX 256-bit and 128-bit into extended registers must zero upper ZMM bits
vmovdqu32 0(%rsp), %zmm20
vmovdqu32 0(%rsp), %zmm21
vaesenc %ymm1, %ymm0, %ymm20
vaesenc %xmm1, %xmm0, %xmm21

addq $0x100, %rsp
