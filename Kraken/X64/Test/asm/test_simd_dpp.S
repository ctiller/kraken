# Test: dpps, dppd, vdpps (128- and 256-bit), and vdppd (128-bit):
# pairwise summation order, all-(-0.0) sign vs masked-off (+0.0), broadcast masks,
# ignored imm8 bits in dppd/vdppd, masked-off NaN lanes, zero output mask on NaN sum,
# aligned/unaligned memory, and legacy upper-YMM preservation vs VEX upper-YMM zeroing.

subq $0x100, %rsp

# Pairwise rounding test vector at 0(%rsp): <1.0f, 0.0f, 2^-24f, 2^-24f>
movl $0x3f800000, 0(%rsp)
movl $0x00000000, 4(%rsp)
movl $0x33800000, 8(%rsp)
movl $0x33800000, 12(%rsp)

# <1.0f, 1.0f, 1.0f, 1.0f> at 16(%rsp)
movabsq $0x3f8000003f800000, %rax
movq %rax, 16(%rsp)
movq %rax, 24(%rsp)

# <-1.0f, -1.0f, -1.0f, -1.0f> at 32(%rsp), and <+0.0f x 4> at 48(%rsp)
movabsq $0xbf800000bf800000, %rax
movq %rax, 32(%rsp)
movq %rax, 40(%rsp)
movq $0, 48(%rsp)
movq $0, 56(%rsp)

# Double vectors: <-1.0, -1.0> at 64(%rsp), <1.5, 2.5> at 80(%rsp), <3.0, -4.0> at 96(%rsp)
movabsq $0xbff0000000000000, %rax
movq %rax, 64(%rsp)
movq %rax, 72(%rsp)
movabsq $0x3ff8000000000000, %rax
movq %rax, 80(%rsp)
movabsq $0x4004000000000000, %rax
movq %rax, 88(%rsp)
movabsq $0x4008000000000000, %rax
movq %rax, 96(%rsp)
movabsq $0xc010000000000000, %rax
movq %rax, 104(%rsp)

# 256-bit vector with distinct low/high 128-bit lanes at 128(%rsp) (and unaligned copy at 161(%rsp))
# low 128:  <1.0f, 2.0f, 3.0f, 4.0f>
# high 128: <5.0f, 6.0f, 7.0f, 8.0f>
movl $0x3f800000, 128(%rsp)
movl $0x40000000, 132(%rsp)
movl $0x40400000, 136(%rsp)
movl $0x40800000, 140(%rsp)
movl $0x40a00000, 144(%rsp)
movl $0x40c00000, 148(%rsp)
movl $0x40e00000, 152(%rsp)
movl $0x41000000, 156(%rsp)
vmovdqu 128(%rsp), %ymm10
vmovdqu %ymm10, 161(%rsp)

# NaN vector at 192(%rsp): <2.0f, 3.0f, QNaN, 5.0f>
movl $0x40000000, 192(%rsp)
movl $0x40400000, 196(%rsp)
movl $0x7fc00000, 200(%rsp)
movl $0x40a00000, 204(%rsp)

# 1. Pairwise summation rounding: (1.0 + 0.0) + (2^-24 + 2^-24) = 0x3f800001
# Also verifies legacy dpps preserves upper 128 bits of ymm0!
vmovdqu 128(%rsp), %ymm0
movaps 0(%rsp), %xmm0
dpps $0xf1, 16(%rsp), %xmm0

# 2. All-(-0.0) sign in dpps: (-0 + -0) + (-0 + -0) = -0.0f
movaps 32(%rsp), %xmm1
movaps 48(%rsp), %xmm2
dpps $0xf1, %xmm2, %xmm1

# 3. Masked-off lane produces +0.0f so (-0 + -0) + (-0 + +0) = +0.0f
movaps 32(%rsp), %xmm3
dpps $0x71, %xmm2, %xmm3

# 4. All-(-0.0) sign in dppd (-0 + -0 = -0.0) and masked-off lane (-0 + +0 = +0.0)
# Also verifies legacy dppd preserves upper 128 bits of ymm4!
vmovdqu 128(%rsp), %ymm4
movaps 64(%rsp), %xmm4
dppd $0x31, %xmm2, %xmm4

movaps 64(%rsp), %xmm5
dppd $0x11, %xmm2, %xmm5

# 5. dppd with ignored imm8[7:6] and imm8[3:2] bits set (0xff == 0x33 for dppd)
movaps 80(%rsp), %xmm6
dppd $0xff, 96(%rsp), %xmm6

# 6. Masked-off NaN in lane 2 (imm=0x35 multiplies lanes 0..1, writes lanes 0 and 2)
movaps 192(%rsp), %xmm7
dpps $0x35, 16(%rsp), %xmm7

# 7. NaN sum with zero output mask (imm=0xf0) produces deterministic +0.0f in all lanes
movaps 192(%rsp), %xmm8
dpps $0xf0, 16(%rsp), %xmm8

# 8. 256-bit vdpps with unaligned memory operand (independent 128-bit lanes)
vdpps $0xf5, 161(%rsp), %ymm10, %ymm9

# 9. 128-bit vdpps zeroes upper 128 bits of destination ymm11
vmovdqu 128(%rsp), %ymm11
vdpps $0xfa, 161(%rsp), %xmm10, %xmm11

# 10. 128-bit vdppd with unaligned memory and ignored imm8 bits, zeroing upper 128 bits of ymm12
vmovdqu 128(%rsp), %ymm12
movaps 80(%rsp), %xmm13
vmovdqu 96(%rsp), %xmm14
vmovdqu %xmm14, 211(%rsp)      # unaligned 16-byte double vector
vdppd $0xd6, 211(%rsp), %xmm13, %xmm12

# 11. vdppd register form broadcasting to both lanes
vdppd $0x33, %xmm14, %xmm13, %xmm15

addq $0x100, %rsp
