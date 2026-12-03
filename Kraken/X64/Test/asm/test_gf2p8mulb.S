# Test: gf2p8mulb and 128/256-bit vgf2p8mulb multiply bytes in GF(2^8) mod 0x11b
# Requires: avx, gfni

subq $0x60, %rsp
movq $0xff805713020100aa, %rax
movq %rax, 0(%rsp)
movq $0x0102040810204080, %rax
movq %rax, 8(%rsp)
movq $0xdeadbeefcafebabe, %rax
movq %rax, 16(%rsp)
movq $0x123456789abcdef0, %rax
movq %rax, 24(%rsp)
movq $0xff02835302010055, %rax
movq %rax, 32(%rsp)
movq $0x8040201008040201, %rax
movq %rax, 40(%rsp)
movq $0x7f7e7d7c7b7a7978, %rax
movq %rax, 48(%rsp)
movq $0xa1b2c3d4e5f60718, %rax
movq %rax, 56(%rsp)

# Legacy SSE: preserves upper YMM bits, requires 16-byte aligned memory.
vmovdqu 0(%rsp), %ymm0
movdqa 32(%rsp), %xmm1
gf2p8mulb %xmm1, %xmm0
movdqa 0(%rsp), %xmm2
gf2p8mulb 32(%rsp), %xmm2

# 128-bit VEX: zeroes upper YMM bits and accepts unaligned memory.
vmovdqu 0(%rsp), %ymm3
vgf2p8mulb %xmm1, %xmm3, %xmm3
vgf2p8mulb 35(%rsp), %xmm1, %xmm4

# 256-bit VEX: reg and unaligned mem.
vmovdqu 0(%rsp), %ymm5
vmovdqu 32(%rsp), %ymm6
vgf2p8mulb %ymm6, %ymm5, %ymm7
vgf2p8mulb 35(%rsp), %ymm5, %ymm8

addq $0x60, %rsp
