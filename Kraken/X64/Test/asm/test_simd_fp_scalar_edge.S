# Test: scalar FP edge cases (±0, ±inf, SNaN/QNaN propagation, min/max non-quieting, sqrt(-0/-1), denormals)

subq $0xc0, %rsp

# Single-precision edge values on stack
movl $0x00000000, 0(%rsp)    # +0.0f
movl $0x80000000, 4(%rsp)    # -0.0f
movl $0x7f800000, 8(%rsp)    # +inf
movl $0xff800000, 12(%rsp)   # -inf
movl $0x7f800001, 16(%rsp)   # SNaN1_32
movl $0xff800123, 20(%rsp)   # SNaN2_32
movl $0x3f800000, 24(%rsp)   # 1.0f
movl $0xbf800000, 28(%rsp)   # -1.0f
movl $0x00000001, 32(%rsp)   # subnormal32 (min positive)

# Double-precision edge values on stack
movq $0x0000000000000000, %rax  # +0.0
movq %rax, 40(%rsp)
movq $0x8000000000000000, %rax  # -0.0
movq %rax, 48(%rsp)
movq $0x7ff0000000000000, %rax  # +inf
movq %rax, 56(%rsp)
movq $0xfff0000000000000, %rax  # -inf
movq %rax, 64(%rsp)
movq $0x7ff0000000000001, %rax  # SNaN1_64
movq %rax, 72(%rsp)
movq $0xfff0000000000123, %rax  # SNaN2_64
movq %rax, 80(%rsp)
movq $0x3ff0000000000000, %rax  # 1.0
movq %rax, 88(%rsp)
movq $0xbff0000000000000, %rax  # -1.0
movq %rax, 96(%rsp)
movq $0x0000000000000001, %rax  # subnormal64 (min positive)
movq %rax, 104(%rsp)

# 1. Single-precision NaN propagation (addss: src1 wins & quieted; invalid inf + -inf -> 0xffc00000)
vmovss 16(%rsp), %xmm0
addss 20(%rsp), %xmm0       # xmm0: quieted SNaN1_32 = 0x7fc00001
vmovss 8(%rsp), %xmm1
addss 12(%rsp), %xmm1       # xmm1: +inf + -inf = 0xffc00000 (default QNaN)

# 2. Single-precision min/max on ±0 and SNaN (returns 2nd operand bit-for-bit, NOT quieted!)
vmovss 0(%rsp), %xmm2
minss 4(%rsp), %xmm2        # xmm2: min(+0.0f, -0.0f) = -0.0f (2nd op)
vmovss 4(%rsp), %xmm3
maxss 0(%rsp), %xmm3        # xmm3: max(-0.0f, +0.0f) = +0.0f (2nd op)
vmovss 24(%rsp), %xmm4
minss 16(%rsp), %xmm4       # xmm4: min(1.0f, SNaN1_32) = SNaN1_32 (UNQUIETED 0x7f800001!)
vmovss 16(%rsp), %xmm5
maxss 24(%rsp), %xmm5       # xmm5: max(SNaN1_32, 1.0f) = 1.0f (2nd op!)

# 3. Single-precision sqrt(-0.0f) = -0.0f, sqrt(-1.0f) = 0xffc00000, sqrt(SNaN1_32) = 0x7fc00001
sqrtss 4(%rsp), %xmm6       # xmm6: -0.0f
sqrtss 28(%rsp), %xmm7      # xmm7: 0xffc00000
sqrtss 16(%rsp), %xmm8      # xmm8: 0x7fc00001

# 4. Single-precision denormal + div by -0.0f
vmovss 32(%rsp), %xmm9
addss 32(%rsp), %xmm9       # xmm9: subnormal + subnormal = 0x00000002

# 5. Double-precision NaN propagation & invalid op (0 * inf -> 0xfff8000000000000)
vmovsd 72(%rsp), %xmm10
vaddsd 80(%rsp), %xmm10, %xmm10   # xmm10: quieted SNaN1_64 = 0x7ff8000000000001
vmovsd 40(%rsp), %xmm11
vmulsd 56(%rsp), %xmm11, %xmm11   # xmm11: +0.0 * +inf = 0xfff8000000000000 (default QNaN64)

# 6. Double-precision min/max on ±0 & unquieted SNaN
vmovsd 88(%rsp), %xmm12
vminsd 72(%rsp), %xmm12, %xmm12   # xmm12: min(1.0, SNaN1_64) = SNaN1_64 (UNQUIETED 0x7ff0000000000001!)
vmovsd 40(%rsp), %xmm13
vmaxsd 48(%rsp), %xmm13, %xmm13   # xmm13: max(+0.0, -0.0) = -0.0 (2nd op)

# 7. Double-precision sqrt(-0.0) = -0.0, div(1.0, -0.0) = -inf, subnormal sqrt
vsqrtsd 48(%rsp), %xmm14, %xmm14  # xmm14: -0.0
vmovsd 104(%rsp), %xmm15
vaddsd 104(%rsp), %xmm15, %xmm15  # xmm15: subnormal64 + subnormal64 = 0x0000000000000002
vdivsd 48(%rsp), %xmm15, %xmm15   # xmm15: subnormal / -0.0 = -inf (0xfff0000000000000)

addq $0xc0, %rsp
