# Test: EVEX 512-bit packed FP arithmetic (vadd/vsub/vmul/vdiv/vmin/vmax/vsqrt ps/pd)
# Requires: avx512f

subq $0x180, %rsp

# Populate 64-byte f32x16 vector A at 0(%rsp) (including special values)
movl $0x3fc00000, 0(%rsp)     # 1.5f
movl $0xc0000000, 4(%rsp)     # -2.0f
movl $0x41100000, 8(%rsp)     # 9.0f
movl $0x00000001, 12(%rsp)    # min subnormal
movl $0x7f800001, 16(%rsp)    # SNaN1
movl $0x3f800000, 20(%rsp)    # 1.0f
movl $0x7f800000, 24(%rsp)    # +inf
movl $0x80000000, 28(%rsp)    # -0.0f
movl $0x00000000, 32(%rsp)    # +0.0f
movl $0xbf800000, 36(%rsp)    # -1.0f
movl $0xff800000, 40(%rsp)    # -inf
movl $0x7fc00042, 44(%rsp)    # QNaN1
movl $0x40800000, 48(%rsp)    # 4.0f
movl $0x41800000, 52(%rsp)    # 16.0f
movl $0x40400000, 56(%rsp)    # 3.0f
movl $0x3f000000, 60(%rsp)    # 0.5f

# Populate 64-byte f32x16 vector B at 64(%rsp)
movl $0x3f000000, 64(%rsp)    # 0.5f
movl $0x40800000, 68(%rsp)    # 4.0f
movl $0x40400000, 72(%rsp)    # 3.0f
movl $0x40000000, 76(%rsp)    # 2.0f
movl $0xffc12345, 80(%rsp)    # QNaN2
movl $0xff80002a, 84(%rsp)    # SNaN2
movl $0x7f800000, 88(%rsp)    # +inf
movl $0x00000000, 92(%rsp)    # +0.0f
movl $0x80000000, 96(%rsp)    # -0.0f
movl $0x00000000, 100(%rsp)   # +0.0f
movl $0x80000000, 104(%rsp)   # -0.0f
movl $0xff80002a, 108(%rsp)   # SNaN2
movl $0x40000000, 112(%rsp)   # 2.0f
movl $0x40800000, 116(%rsp)   # 4.0f
movl $0xbf800000, 120(%rsp)   # -1.0f
movl $0x40000000, 124(%rsp)   # 2.0f

# Populate 64-byte f64x8 vector C at 128(%rsp)
movq $0x3ff8000000000000, %rax
movq %rax, 128(%rsp)          # 1.5
movq $0x4022000000000000, %rax
movq %rax, 136(%rsp)          # 9.0
movq $0x7ff0000000000001, %rax
movq %rax, 144(%rsp)          # SNaN1
movq $0x3ff0000000000000, %rax
movq %rax, 152(%rsp)          # 1.0
movq $0x7ff0000000000000, %rax
movq %rax, 160(%rsp)          # +inf
movq $0x8000000000000000, %rax
movq %rax, 168(%rsp)          # -0.0
movq $0xbff0000000000000, %rax
movq %rax, 176(%rsp)          # -1.0
movq $0x0000000000000001, %rax
movq %rax, 184(%rsp)          # min subnormal

# Populate 64-byte f64x8 vector D at 192(%rsp)
movq $0x3fe0000000000000, %rax
movq %rax, 192(%rsp)          # 0.5
movq $0x4008000000000000, %rax
movq %rax, 200(%rsp)          # 3.0
movq $0xfff8123456789abc, %rax
movq %rax, 208(%rsp)          # QNaN2
movq $0xfff000000000002a, %rax
movq %rax, 216(%rsp)          # SNaN2
movq $0x7ff0000000000000, %rax
movq %rax, 224(%rsp)          # +inf
movq $0x0000000000000000, %rax
movq %rax, 232(%rsp)          # +0.0
movq $0x0000000000000000, %rax
movq %rax, 240(%rsp)          # +0.0
movq $0x4000000000000000, %rax
movq %rax, 248(%rsp)          # 2.0

# Unaligned 64-byte copy of B at 260(%rsp) (4-byte aligned, not 64-byte aligned)
vmovups 64(%rsp), %zmm1
vmovups %zmm1, 260(%rsp)

vmovups 0(%rsp), %zmm0        # A (f32x16)
vmovups 128(%rsp), %zmm2      # C (f64x8)
vmovups 192(%rsp), %zmm3      # D (f64x8)

# All 14 EVEX 512-bit packed FP instructions (exercising zmm0..zmm31 and unaligned memory)
vaddps 260(%rsp), %zmm0, %zmm16
vsubps %zmm1, %zmm0, %zmm17
vmulps %zmm1, %zmm0, %zmm18
vdivps %zmm1, %zmm0, %zmm19
vminps %zmm1, %zmm0, %zmm20
vmaxps %zmm1, %zmm0, %zmm21
vsqrtps %zmm0, %zmm22

vaddpd %zmm3, %zmm2, %zmm23
vsubpd %zmm3, %zmm2, %zmm24
vmulpd %zmm3, %zmm2, %zmm25
vdivpd %zmm3, %zmm2, %zmm26
vminpd %zmm3, %zmm2, %zmm27
vmaxpd %zmm3, %zmm2, %zmm28
vsqrtpd %zmm2, %zmm29

# Unaligned memory source for vsqrtps and reversed operand order for vminpd
vsqrtps 260(%rsp), %zmm30
vminpd %zmm2, %zmm3, %zmm31

addq $0x180, %rsp
