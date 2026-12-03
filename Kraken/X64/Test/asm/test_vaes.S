# Test: VEX/VAES 128-bit and 256-bit instructions, unaligned memory, and upper-bit zeroing
# Requires: avx, aes, vaes

subq $0x80, %rsp
# Lane 0 state: FIPS-197 AES-128 initial state
movq $0x7060504030201000, %rax
movq %rax, 0(%rsp)
movq $0xf0e0d0c0b0a09080, %rax
movq %rax, 8(%rsp)
# Lane 1 state: distinct non-zero 128-bit block
movq $0x0123456789abcdef, %rax
movq %rax, 16(%rsp)
movq $0xfedcba9876543210, %rax
movq %rax, 24(%rsp)
# Lane 0 key: FIPS-197 K1
movq $0xfa72afd2fd74aad6, %rax
movq %rax, 32(%rsp)
movq $0xfe76abd6f178a6da, %rax
movq %rax, 40(%rsp)
# Lane 1 key: distinct key
movq $0xdeadbeefcafebabe, %rax
movq %rax, 48(%rsp)
movq $0x55aa55aa33cc33cc, %rax
movq %rax, 56(%rsp)
# Extra bytes for unaligned 256-bit reads
movq $0x13579bdf2468ace0, %rax
movq %rax, 64(%rsp)
movq $0xa5a5a5a55a5a5a5a, %rax
movq %rax, 72(%rsp)

# Pre-load all destinations with non-zero upper bits to verify VEX zeroes upper bits
vmovdqu 0(%rsp), %ymm0
vmovdqu 32(%rsp), %ymm1
vmovdqu 0(%rsp), %ymm2
vmovdqu 0(%rsp), %ymm3
vmovdqu 0(%rsp), %ymm4
vmovdqu 0(%rsp), %ymm5
vmovdqu 0(%rsp), %ymm6
vmovdqu 0(%rsp), %ymm7
vmovdqu 0(%rsp), %ymm8
vmovdqu 0(%rsp), %ymm9
vmovdqu 0(%rsp), %ymm10
vmovdqu 0(%rsp), %ymm11
vmovdqu 0(%rsp), %ymm12
vmovdqu 0(%rsp), %ymm13

# 128-bit VEX forms (reg and unaligned memory; upper bits must be zeroed)
vaesenc %xmm1, %xmm0, %xmm2
vaesenc 3(%rsp), %xmm0, %xmm3
vaesenclast %xmm1, %xmm0, %xmm4
vaesenclast 5(%rsp), %xmm0, %xmm5
vaesdec %xmm1, %xmm0, %xmm6
vaesdec 7(%rsp), %xmm0, %xmm7
vaesdeclast %xmm1, %xmm0, %xmm8
vaesdeclast 1(%rsp), %xmm0, %xmm9
vaesimc %xmm1, %xmm10
vaesimc 3(%rsp), %xmm11
vaeskeygenassist $0x01, %xmm0, %xmm12
vaeskeygenassist $0x36, 5(%rsp), %xmm13

# 256-bit VAES forms (two independent 128-bit lanes, reg and unaligned memory)
vaesenc %ymm1, %ymm0, %ymm14
vaesenc 3(%rsp), %ymm0, %ymm15
vaesenclast %ymm1, %ymm14, %ymm2
vaesdec %ymm1, %ymm14, %ymm3
vaesdeclast 5(%rsp), %ymm15, %ymm4

# 128-bit VEX overwriting a YMM register must zero bits [255:128]
vaesenc %xmm1, %xmm14, %xmm14

addq $0x80, %rsp
