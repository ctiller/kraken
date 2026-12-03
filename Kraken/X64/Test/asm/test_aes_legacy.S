# Test: legacy AES-NI instructions (FIPS-197 vector, aligned memory, upper YMM preservation)
# Requires: aes, avx

subq $0x60, %rsp
# FIPS-197 Appendix C.1 AES-128 initial state (plaintext XOR K0) at 0(%rsp)
movq $0x7060504030201000, %rax
movq %rax, 0(%rsp)
movq $0xf0e0d0c0b0a09080, %rax
movq %rax, 8(%rsp)
# Non-zero upper 128-bit pattern at 16(%rsp) to verify legacy SSE preserves YMM[255:128]
movq $0xdeadbeefcafebabe, %rax
movq %rax, 16(%rsp)
movq $0x1122334455667788, %rax
movq %rax, 24(%rsp)
# FIPS-197 AES-128 round key K0 at 32(%rsp)
movq $0x0706050403020100, %rax
movq %rax, 32(%rsp)
movq $0x0f0e0d0c0b0a0908, %rax
movq %rax, 40(%rsp)
# FIPS-197 AES-128 round key K1 at 48(%rsp)
movq $0xfa72afd2fd74aad6, %rax
movq %rax, 48(%rsp)
movq $0xfe76abd6f178a6da, %rax
movq %rax, 56(%rsp)
# Another state at 64(%rsp)
movq $0x0123456789abcdef, %rax
movq %rax, 64(%rsp)
movq $0xfedcba9876543210, %rax
movq %rax, 72(%rsp)

# Pre-load upper YMM bits with non-zero values
vmovdqu 0(%rsp), %ymm0
vmovdqu 0(%rsp), %ymm1
vmovdqu 0(%rsp), %ymm2
vmovdqu 0(%rsp), %ymm3
vmovdqu 0(%rsp), %ymm4
vmovdqu 0(%rsp), %ymm5
movdqa 32(%rsp), %xmm6
movdqa 48(%rsp), %xmm7

# Set some status flags so we verify AES instructions leave flags unchanged
subq $1, %rax

# Legacy AES-NI reg-reg (preserving upper YMM[255:128])
aesenc %xmm7, %xmm0
aesenclast %xmm7, %xmm1
aesimc %xmm7, %xmm2
aesdec %xmm2, %xmm3
aesdeclast %xmm6, %xmm4
aeskeygenassist $0x01, %xmm6, %xmm5

# Legacy AES-NI aligned memory-reg
movdqa 0(%rsp), %xmm8
aesenc 48(%rsp), %xmm8
movdqa 0(%rsp), %xmm9
aesenclast 48(%rsp), %xmm9
aesimc 48(%rsp), %xmm10
movdqa 64(%rsp), %xmm11
aesdec 48(%rsp), %xmm11
movdqa 64(%rsp), %xmm12
aesdeclast 32(%rsp), %xmm12
aeskeygenassist $0x1b, 32(%rsp), %xmm13
aeskeygenassist $0x80, %xmm7, %xmm14

# Self-aliasing dst == src
movdqa 64(%rsp), %xmm15
aesenc %xmm15, %xmm15

addq $0x60, %rsp
