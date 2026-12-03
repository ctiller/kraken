# Test: packed FP arithmetic (legacy SSE 128-bit and VEX 128/256-bit)
# Covers add/sub/mul/div/min/max/sqrt (ps/pd), subnormals, aligned vs unaligned
# memory operands, upper-bit preservation (SSE) vs zeroing (VEX), and flag preservation.

subq $0x140, %rsp

# Single-precision vector A at 0(%rsp) (32 bytes = 8 floats):
# [1.5, -2.0, 9.0, 2^-149 (min subnormal), 4.0, -0.0, +0.0, 3.0]
movl $0x3fc00000, 0(%rsp)
movl $0xc0000000, 4(%rsp)
movl $0x41100000, 8(%rsp)
movl $0x00000001, 12(%rsp)
movl $0x40800000, 16(%rsp)
movl $0x80000000, 20(%rsp)
movl $0x00000000, 24(%rsp)
movl $0x40400000, 28(%rsp)

# Single-precision vector B at 32(%rsp) (32 bytes = 8 floats):
# [0.5, 4.0, 3.0, 2.0, -1.0, +0.0, -0.0, 2.0]
movl $0x3f000000, 32(%rsp)
movl $0x40800000, 36(%rsp)
movl $0x40400000, 40(%rsp)
movl $0x40000000, 44(%rsp)
movl $0xbf800000, 48(%rsp)
movl $0x00000000, 52(%rsp)
movl $0x80000000, 56(%rsp)
movl $0x40000000, 60(%rsp)

# Double-precision vector C at 64(%rsp) (32 bytes = 4 doubles):
# [1.5, 9.0, -0.0, 2^-1074 (min subnormal)]
movq $0x3ff8000000000000, %rax
movq %rax, 64(%rsp)
movq $0x4022000000000000, %rax
movq %rax, 72(%rsp)
movq $0x8000000000000000, %rax
movq %rax, 80(%rsp)
movq $0x0000000000000001, %rax
movq %rax, 88(%rsp)

# Double-precision vector D at 96(%rsp) (32 bytes = 4 doubles):
# [0.5, 3.0, +0.0, 2.0]
movq $0x3fe0000000000000, %rax
movq %rax, 96(%rsp)
movq $0x4008000000000000, %rax
movq %rax, 104(%rsp)
movq $0x0000000000000000, %rax
movq %rax, 112(%rsp)
movq $0x4000000000000000, %rax
movq %rax, 120(%rsp)

# Unaligned copy of vector A at 132(%rsp) (4-byte aligned, not 16/32-byte aligned)
vmovups 0(%rsp), %ymm0
vmovups %ymm0, 132(%rsp)
# Unaligned copy of vector C at 164(%rsp) (4-byte aligned, not 16/32-byte aligned)
vmovups 64(%rsp), %ymm1
vmovups %ymm1, 164(%rsp)

# Load inputs
vmovups 0(%rsp), %ymm0        # A (f32x8)
vmovups 32(%rsp), %ymm1       # B (f32x8)
vmovups 64(%rsp), %ymm2       # C (f64x4)
vmovups 96(%rsp), %ymm3       # D (f64x4)

# Set non-zero status flags and verify all packed FP instructions leave them unchanged
movq $1, %rax
subq $2, %rax                 # sets CF, SF, AF, PF

# VEX 256-bit binary ops (including unaligned memory src2)
vaddps 132(%rsp), %ymm1, %ymm4
vsubps %ymm1, %ymm0, %ymm5
vmulps %ymm1, %ymm0, %ymm6
vdivps %ymm1, %ymm0, %ymm7
vminps %ymm1, %ymm0, %ymm8
vmaxps %ymm1, %ymm0, %ymm9

vaddpd 164(%rsp), %ymm3, %ymm10
vsubpd %ymm3, %ymm2, %ymm11
vmulpd %ymm3, %ymm2, %ymm12
vdivpd %ymm3, %ymm2, %ymm13
vminpd %ymm3, %ymm2, %ymm14
vmaxpd %ymm3, %ymm2, %ymm15

# Legacy SSE ops on ymm4..ymm15 low 128 bits: upper 128 bits of ymm4..ymm15 MUST be preserved!
addpd 96(%rsp), %xmm4
subpd %xmm3, %xmm5
mulps 32(%rsp), %xmm6
mulpd %xmm3, %xmm7
divps %xmm1, %xmm8
divpd 96(%rsp), %xmm9
minps %xmm1, %xmm10
minpd %xmm3, %xmm11
maxps 32(%rsp), %xmm12
maxpd %xmm3, %xmm13
sqrtps 0(%rsp), %xmm14
sqrtpd 64(%rsp), %xmm15

# VEX 128-bit vsqrtps / vsqrtpd with unaligned memory MUST zero upper 128 bits!
vsqrtps 132(%rsp), %xmm0
vsqrtpd 164(%rsp), %xmm1

# VEX 256-bit vsqrtps / vsqrtpd
vsqrtps 132(%rsp), %ymm2
vsqrtpd 164(%rsp), %ymm3

leaq 0x140(%rsp), %rsp
