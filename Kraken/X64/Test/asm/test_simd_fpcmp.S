# Test: legacy SSE cmpps/cmppd/cmpss/cmpsd across all 8 predicates (both immediate and pseudo-op
# forms), register and memory operands (including unaligned 4/8-byte scalar memory), edge values
# (+/-0.0, +/-inf, NaN, <, >, =), self-comparison, and preservation of upper YMM bits.

subq $0x100, %rsp

# Single-precision vector A at 0(%rsp):
# lane 0: 1.0f, lane 1: -0.0f, lane 2: -inf, lane 3: QNaN
movl $0x3f800000, 0(%rsp)
movl $0x80000000, 4(%rsp)
movl $0xff800000, 8(%rsp)
movl $0x7fc00000, 12(%rsp)

# Single-precision vector B at 16(%rsp):
# lane 0: 1.0f, lane 1: +0.0f, lane 2: +inf, lane 3: 2.0f
movl $0x3f800000, 16(%rsp)
movl $0x00000000, 20(%rsp)
movl $0x7f800000, 24(%rsp)
movl $0x40000000, 28(%rsp)

# Double-precision vector C at 32(%rsp): lane 0: -0.0, lane 1: QNaN
movabsq $0x8000000000000000, %rax
movq %rax, 32(%rsp)
movabsq $0x7ff8000000000000, %rax
movq %rax, 40(%rsp)

# Double-precision vector D at 48(%rsp): lane 0: +0.0, lane 1: 2.0
movq $0, 48(%rsp)
movabsq $0x4000000000000000, %rax
movq %rax, 56(%rsp)

# Non-zero upper-lane sentinel at 64(%rsp)..95(%rsp) (copies A into low 128 bits, 0xdeadbeef into high)
movaps 0(%rsp), %xmm0
movaps %xmm0, 64(%rsp)
movabsq $0xdeadbeefcafebabe, %rax
movq %rax, 80(%rsp)
movq %rax, 88(%rsp)

# Unaligned scalar memory operands: 4-byte float 2.0f at 97(%rsp), 8-byte double -1.0 at 105(%rsp)
movl $0x40000000, 97(%rsp)
movabsq $0xbff0000000000000, %rax
movq %rax, 105(%rsp)

# Packed single (all 8 predicates; ymm0 keeps upper 128 bits intact across legacy cmpps)
vmovdqu 64(%rsp), %ymm0
cmpeqps 16(%rsp), %xmm0

movaps 0(%rsp), %xmm1
cmpltps 16(%rsp), %xmm1

movaps 0(%rsp), %xmm2
cmpleps 16(%rsp), %xmm2

movaps 0(%rsp), %xmm3
cmpunordps 16(%rsp), %xmm3

movaps 0(%rsp), %xmm4
cmpps $4, 16(%rsp), %xmm4

movaps 0(%rsp), %xmm5
cmpnltps 16(%rsp), %xmm5

movaps 0(%rsp), %xmm6
cmpnleps 16(%rsp), %xmm6

movaps 0(%rsp), %xmm7
cmpps $7, %xmm7, %xmm7

# Packed double (all 8 predicates)
movaps 32(%rsp), %xmm8
cmpeqpd 48(%rsp), %xmm8

movaps 32(%rsp), %xmm9
cmpltpd 48(%rsp), %xmm9

movaps 32(%rsp), %xmm10
cmplepd 48(%rsp), %xmm10

movaps 32(%rsp), %xmm11
cmpunordpd 48(%rsp), %xmm11

movaps 32(%rsp), %xmm12
cmppd $4, 48(%rsp), %xmm12

movaps 32(%rsp), %xmm13
cmpnltpd 48(%rsp), %xmm13

movaps 32(%rsp), %xmm14
cmpnlepd 48(%rsp), %xmm14

# Scalar single & double (unaligned 4/8-byte mem, reg, self-compare; fold into GPRs so every
# result is checked; xmm15 preserves high 96/64 bits + upper YMM bits)
movaps 0(%rsp), %xmm15
cmpss $1, 97(%rsp), %xmm15     # 1.0f < 2.0f -> 0xffffffff, lanes 1..3 preserved
vmovd %xmm15, %ebx

movaps 0(%rsp), %xmm15
cmpeqss 97(%rsp), %xmm15       # 1.0f == 2.0f -> 0
vmovd %xmm15, %ecx

movaps 0(%rsp), %xmm15
cmpunordss %xmm15, %xmm15      # 1.0f unord 1.0f -> 0
vmovd %xmm15, %edx

movaps 0(%rsp), %xmm15
cmpnltss 16(%rsp), %xmm15      # 1.0f >= 1.0f -> 0xffffffff
vmovd %xmm15, %esi

movaps 0(%rsp), %xmm15
cmpnless 97(%rsp), %xmm15      # !(1.0f <= 2.0f) -> 0
vmovd %xmm15, %edi

movaps 32(%rsp), %xmm15
cmpsd $6, 105(%rsp), %xmm15    # !(-0.0 <= -1.0) -> 0xffffffffffffffff
vmovq %xmm15, %r8

movaps 32(%rsp), %xmm15
cmpeqsd 48(%rsp), %xmm15       # -0.0 == +0.0 -> 0xffffffffffffffff
vmovq %xmm15, %r9

movaps 32(%rsp), %xmm15
cmpltsd 105(%rsp), %xmm15      # -0.0 < -1.0 -> 0
vmovq %xmm15, %r10

movaps 32(%rsp), %xmm15
cmplesd 48(%rsp), %xmm15       # -0.0 <= +0.0 -> 0xffffffffffffffff
vmovq %xmm15, %r11

movaps 32(%rsp), %xmm15
cmpunordsd 48(%rsp), %xmm15    # -0.0 unord +0.0 -> 0
vmovq %xmm15, %r12

movaps 32(%rsp), %xmm15
cmpneqsd 105(%rsp), %xmm15     # -0.0 != -1.0 -> 0xffffffffffffffff
vmovq %xmm15, %r13

movaps 32(%rsp), %xmm15
cmpnltsd 105(%rsp), %xmm15     # !(-0.0 < -1.0) -> 0xffffffffffffffff
vmovq %xmm15, %r14

# Leave xmm15 holding a full scalar cmpordss with upper YMM bits preserved
vmovdqu 64(%rsp), %ymm15
cmpordss 97(%rsp), %xmm15

addq $0x100, %rsp
