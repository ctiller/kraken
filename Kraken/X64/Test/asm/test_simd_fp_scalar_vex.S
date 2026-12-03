# Test: VEX 3-operand scalar FP arithmetic (all 14 ops, reg & unaligned 4/8-byte mem, upper bits zeroed)

subq $0x80, %rsp

# Single-precision values at unaligned offsets (+1, +5, +9)
movl $0x40400000, 1(%rsp)   # 3.0f
movl $0x40000000, 5(%rsp)   # 2.0f
movl $0x41100000, 9(%rsp)   # 9.0f

# Double-precision values at unaligned offsets (+17, +25, +33)
movq $0x4008000000000000, %rax  # 3.0
movq %rax, 17(%rsp)
movq $0x4000000000000000, %rax  # 2.0
movq %rax, 25(%rsp)
movq $0x4022000000000000, %rax  # 9.0
movq %rax, 33(%rsp)

# Pre-fill ymm0..ymm13 with 0xff so we verify VEX zeroes [255:128]
vmovdqu 64(%rsp), %ymm0
vmovdqu 64(%rsp), %ymm1
vmovdqu 64(%rsp), %ymm2
vmovdqu 64(%rsp), %ymm3
vmovdqu 64(%rsp), %ymm4
vmovdqu 64(%rsp), %ymm5
vmovdqu 64(%rsp), %ymm6
vmovdqu 64(%rsp), %ymm7
vmovdqu 64(%rsp), %ymm8
vmovdqu 64(%rsp), %ymm9
vmovdqu 64(%rsp), %ymm10
vmovdqu 64(%rsp), %ymm11
vmovdqu 64(%rsp), %ymm12
vmovdqu 64(%rsp), %ymm13

# src1 registers with distinct [127:32]/[127:64] and non-zero [255:128]
# xmm14: low 32 bits = 4.0f, upper bits = recognizable pattern
movq $0x1122334440800000, %rax
movq %rax, 64(%rsp)
movq $0x5566778899aabbcc, %rax
movq %rax, 72(%rsp)
vmovdqu 64(%rsp), %ymm14

# xmm15: low 64 bits = 4.0, [127:64] = recognizable pattern
movq $0x4010000000000000, %rax
movq %rax, 96(%rsp)
movq $0xdeadbeefcafebabe, %rax
movq %rax, 104(%rsp)
vmovdqu 96(%rsp), %ymm15

# Execute all 14 VEX 3-op scalar FP instructions (mix reg and unaligned mem src2)
vaddss 5(%rsp), %xmm14, %xmm0       # 4.0f + 2.0f = 6.0f (m32)
vaddsd 17(%rsp), %xmm15, %xmm1      # 4.0 + 3.0 = 7.0 (m64)
vsubss 1(%rsp), %xmm14, %xmm2       # 4.0f - 3.0f = 1.0f (m32)
vsubsd 25(%rsp), %xmm15, %xmm3      # 4.0 - 2.0 = 2.0 (m64)
vmulss %xmm0, %xmm14, %xmm4         # 4.0f * 6.0f = 24.0f (reg)
vmulsd %xmm1, %xmm15, %xmm5         # 4.0 * 7.0 = 28.0 (reg)
vdivss 5(%rsp), %xmm14, %xmm6       # 4.0f / 2.0f = 2.0f (m32)
vdivsd %xmm3, %xmm15, %xmm7         # 4.0 / 2.0 = 2.0 (reg)
vminss %xmm2, %xmm14, %xmm8         # min(4.0f, 1.0f) = 1.0f (reg)
vminsd 17(%rsp), %xmm15, %xmm9      # min(4.0, 3.0) = 3.0 (m64)
vmaxss 9(%rsp), %xmm14, %xmm10      # max(4.0f, 9.0f) = 9.0f (m32)
vmaxsd %xmm1, %xmm15, %xmm11        # max(4.0, 7.0) = 7.0 (reg)
vsqrtss %xmm6, %xmm14, %xmm12       # sqrt(2.0f), [127:32] from xmm14 (reg)

# Set flags before final vsqrtsd to verify flags are unaffected
movq $1, %rax
cmpq $2, %rax
vsqrtsd 33(%rsp), %xmm15, %xmm13    # sqrt(9.0) = 3.0, [127:64] from xmm15 (m64)
