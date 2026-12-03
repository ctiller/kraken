# Test: packed FP edge cases (NaN propagation, SNaN vs QNaN, ±0, ±inf, negative sqrt)
# Verifies Intel SDM rules for both operand orders:
# - add/sub/mul/div: SRC1 NaN wins (quieted), invalid op produces default NaN
# - min/max: returns SRC2 bit-for-bit (WITHOUT quieting SNaN) on any NaN or ±0
# - sqrt: sqrt(-0.0) = -0.0, sqrt(-x) = default NaN, sqrt(SNaN) = quiet(SNaN)

subq $0x100, %rsp

# Single-precision edge vector A at 0(%rsp) (f32x8):
# [SNaN1, 1.0f, +inf, -0.0f, +0.0f, -1.0f, -inf, QNaN1]
movl $0x7f800001, 0(%rsp)     # SNaN1
movl $0x3f800000, 4(%rsp)     # +1.0f
movl $0x7f800000, 8(%rsp)     # +inf
movl $0x80000000, 12(%rsp)    # -0.0f
movl $0x00000000, 16(%rsp)    # +0.0f
movl $0xbf800000, 20(%rsp)    # -1.0f
movl $0xff800000, 24(%rsp)    # -inf
movl $0x7fc00042, 28(%rsp)    # QNaN1

# Single-precision edge vector B at 32(%rsp) (f32x8):
# [QNaN2, SNaN2, +inf, +0.0f, -0.0f, +0.0f, -0.0f, SNaN2]
movl $0xffc12345, 32(%rsp)    # QNaN2
movl $0xff80002a, 36(%rsp)    # SNaN2
movl $0x7f800000, 40(%rsp)    # +inf
movl $0x00000000, 44(%rsp)    # +0.0f
movl $0x80000000, 48(%rsp)    # -0.0f
movl $0x00000000, 52(%rsp)    # +0.0f
movl $0x80000000, 56(%rsp)    # -0.0f
movl $0xff80002a, 60(%rsp)    # SNaN2

# Double-precision edge vector C at 64(%rsp) (f64x4):
# [SNaN1, 1.0, +inf, -0.0]
movq $0x7ff0000000000001, %rax
movq %rax, 64(%rsp)
movq $0x3ff0000000000000, %rax
movq %rax, 72(%rsp)
movq $0x7ff0000000000000, %rax
movq %rax, 80(%rsp)
movq $0x8000000000000000, %rax
movq %rax, 88(%rsp)

# Double-precision edge vector D at 96(%rsp) (f64x4):
# [QNaN2, SNaN2, +inf, +0.0]
movq $0xfff8123456789abc, %rax
movq %rax, 96(%rsp)
movq $0xfff000000000002a, %rax
movq %rax, 104(%rsp)
movq $0x7ff0000000000000, %rax
movq %rax, 112(%rsp)
movq $0x0000000000000000, %rax
movq %rax, 120(%rsp)

vmovups 0(%rsp), %ymm0        # A (f32x8)
vmovups 32(%rsp), %ymm1       # B (f32x8)
vmovups 64(%rsp), %ymm2       # C (f64x4)
vmovups 96(%rsp), %ymm3       # D (f64x4)

# Single-precision: both operand orders for min/max, plus sub/mul/div/sqrt edge cases
vminps %ymm1, %ymm0, %ymm4    # min(A, B): lane0=QNaN2, lane1=SNaN2(unquieted!), lane3=+0.0, lane4=-0.0, lane7=SNaN2(unquieted!)
vminps %ymm0, %ymm1, %ymm5    # min(B, A): lane0=SNaN1(unquieted!), lane1=1.0, lane3=-0.0, lane4=+0.0, lane7=QNaN1
vmaxps %ymm1, %ymm0, %ymm6    # max(A, B): lane0=QNaN2, lane1=SNaN2(unquieted!), lane3=+0.0, lane4=-0.0
vmaxps %ymm0, %ymm1, %ymm7    # max(B, A): lane0=SNaN1(unquieted!), lane1=1.0, lane3=-0.0, lane4=+0.0
vsubps %ymm1, %ymm0, %ymm8    # lane0=quiet(SNaN1), lane1=quiet(SNaN2), lane2=+inf-+inf=defaultNaN
vmulps %ymm1, %ymm0, %ymm9    # lane6=-inf*-0.0=defaultNaN
vdivps %ymm1, %ymm0, %ymm10   # lane2=+inf/+inf=defaultNaN, lane3=-0.0/+0.0=defaultNaN, lane5=-1.0/+0.0=-inf
vsqrtps %ymm0, %ymm11         # lane0=quiet(SNaN1), lane2=+inf, lane3=-0.0, lane4=+0.0, lane5=defaultNaN, lane6=defaultNaN

# Double-precision: both operand orders for min/max, plus sub/div/sqrt edge cases
vminpd %ymm3, %ymm2, %ymm12   # min(C, D): lane0=QNaN2, lane1=SNaN2(unquieted!), lane3=+0.0
vminpd %ymm2, %ymm3, %ymm13   # min(D, C): lane0=SNaN1(unquieted!), lane1=1.0, lane3=-0.0
vmaxpd %ymm3, %ymm2, %ymm14   # max(C, D): lane0=QNaN2, lane1=SNaN2(unquieted!), lane3=+0.0
vdivpd %ymm3, %ymm2, %ymm15   # lane0=quiet(SNaN1), lane1=quiet(SNaN2), lane2=+inf/+inf=defaultNaN, lane3=-0.0/+0.0=defaultNaN

# Also check VEX 128-bit zeroing and negative double sqrt via xmm0/xmm1/xmm2/xmm3
vsubpd %xmm3, %xmm2, %xmm0    # lane0=quiet(SNaN1), lane1=quiet(SNaN2), upper zeroed
vmaxpd %xmm2, %xmm3, %xmm1    # max(D, C) 128-bit: lane0=SNaN1(unquieted!), lane1=1.0
movq $0xbff0000000000000, %rax
movq %rax, 128(%rsp)          # -1.0
movq $0x8000000000000000, %rax
movq %rax, 136(%rsp)          # -0.0
movq $0x7ff0000000000001, %rax
movq %rax, 144(%rsp)          # SNaN1
movq $0xfff0000000000000, %rax
movq %rax, 152(%rsp)          # -inf
vsqrtpd 128(%rsp), %ymm2      # [defaultNaN, -0.0, quiet(SNaN1), defaultNaN]
# Legacy SSE minps/maxpd on xmm3 with upper bits preserved
minpd %xmm0, %xmm3

addq $0x100, %rsp
