# Test: gf2p8affineqb, gf2p8affineinvqb, and 128/256-bit VEX forms
# Requires: avx, gfni

subq $0x80, %rsp
# Input bytes including 0x00 (inv 0 = 0), 0x01, 0x53 (AES inv 0xca), and 0xff.
movq $0xff8053020100aa55, %rax
movq %rax, 0(%rsp)
movq $0x000102537f80feff, %rax
movq %rax, 8(%rsp)
movq $0xdeadbeef0001cafe, %rax
movq %rax, 16(%rsp)
movq $0x123456789abcdef0, %rax
movq %rax, 24(%rsp)
# Qword matrices: identity (0x0102040810204080), bit-reverse (0x8040201008040201),
# AES SubBytes affine matrix (0xf1e3c78f1f3e7cf8), and arbitrary matrix.
movq $0x0102040810204080, %rax
movq %rax, 32(%rsp)
movq $0x8040201008040201, %rax
movq %rax, 40(%rsp)
movq $0xf1e3c78f1f3e7cf8, %rax
movq %rax, 48(%rsp)
movq $0x1d2e3f4c5b6a7988, %rax
movq %rax, 56(%rsp)

# Legacy SSE gf2p8affineqb: preserves upper YMM bits, reg and aligned mem.
vmovdqu 0(%rsp), %ymm0
movdqa 32(%rsp), %xmm1
gf2p8affineqb $0x00, %xmm1, %xmm0
movdqa 0(%rsp), %xmm2
gf2p8affineqb $0xa5, 32(%rsp), %xmm2

# Legacy SSE gf2p8affineinvqb: AES S-box matrix with imm8 = 0x63, reg and aligned mem.
vmovdqu 0(%rsp), %ymm3
movdqa 48(%rsp), %xmm4
gf2p8affineinvqb $0x63, %xmm4, %xmm3
movdqa 0(%rsp), %xmm5
gf2p8affineinvqb $0xff, 48(%rsp), %xmm5

# 128-bit VEX: zeroes upper YMM bits and accepts unaligned memory.
vmovdqu 0(%rsp), %ymm6
vgf2p8affineqb $0x63, %xmm1, %xmm6, %xmm6
vgf2p8affineqb $0x5a, 35(%rsp), %xmm0, %xmm7
vmovdqu 0(%rsp), %ymm8
vgf2p8affineinvqb $0x63, %xmm4, %xmm8, %xmm8
vgf2p8affineinvqb $0x00, 35(%rsp), %xmm0, %xmm9

# 256-bit VEX: reg and unaligned mem.
vmovdqu 0(%rsp), %ymm10
vmovdqu 32(%rsp), %ymm11
vgf2p8affineqb $0x63, %ymm11, %ymm10, %ymm12
vgf2p8affineqb $0xff, 33(%rsp), %ymm10, %ymm13
vgf2p8affineinvqb $0x63, %ymm11, %ymm10, %ymm14
vgf2p8affineinvqb $0x00, 33(%rsp), %ymm10, %ymm15

addq $0x80, %rsp
