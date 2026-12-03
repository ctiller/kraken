# Test: 512-bit EVEX GFNI (vgf2p8mulb, vgf2p8affineqb, vgf2p8affineinvqb)
# Requires: avx512f, gfni

subq $0x100, %rsp
movq $0xff8053020100aa55, %rax
movq %rax, 0(%rsp)
movq $0x000102537f80feff, %rax
movq %rax, 8(%rsp)
movq $0xdeadbeefcafebabe, %rax
movq %rax, 16(%rsp)
movq $0x0123456789abcdef, %rax
movq %rax, 24(%rsp)
movq $0xfedcba9876543210, %rax
movq %rax, 32(%rsp)
movq $0x1122334455667788, %rax
movq %rax, 40(%rsp)
movq $0x8877665544332211, %rax
movq %rax, 48(%rsp)
movq $0x57830001ff020408, %rax
movq %rax, 56(%rsp)
movq $0x0102040810204080, %rax
movq %rax, 64(%rsp)
movq $0x8040201008040201, %rax
movq %rax, 72(%rsp)
movq $0xf1e3c78f1f3e7cf8, %rax
movq %rax, 80(%rsp)
movq $0x1d2e3f4c5b6a7988, %rax
movq %rax, 88(%rsp)
movq $0x83570100ff02aa55, %rax
movq %rax, 96(%rsp)
movq $0x0f1e2d3c4b5a6978, %rax
movq %rax, 104(%rsp)
movq $0x78695a4b3c2d1e0f, %rax
movq %rax, 112(%rsp)
movq $0x9988776655443322, %rax
movq %rax, 120(%rsp)

vmovdqu32 0(%rsp), %zmm0
vmovdqu32 64(%rsp), %zmm1

vgf2p8mulb %zmm1, %zmm0, %zmm16
vgf2p8mulb 69(%rsp), %zmm0, %zmm17
vgf2p8affineqb $0x63, %zmm1, %zmm0, %zmm18
vgf2p8affineqb $0xa5, 69(%rsp), %zmm0, %zmm19
vgf2p8affineinvqb $0x63, %zmm1, %zmm0, %zmm20
vgf2p8affineinvqb $0x00, 69(%rsp), %zmm0, %zmm31

addq $0x100, %rsp
