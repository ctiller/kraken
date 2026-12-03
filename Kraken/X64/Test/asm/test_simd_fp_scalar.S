# Test: legacy SSE/SSE2 scalar FP arithmetic (all 14 ops, reg & unaligned 4/8-byte mem, pre-filled ymm)

subq $0x80, %rsp

# Single-precision values at unaligned offsets (+1, +5) and aligned slots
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

# Pre-fill ymm0..ymm13 with distinct upper bits (stack[64..95] is 0xff) and low float/double = 4.0
movq $0x1122334455667788, %rax
movq %rax, 64(%rsp)
movq $0x99aabbccddeeff00, %rax
movq %rax, 72(%rsp)
movq $0x0102030405060708, %rax
movq %rax, 80(%rsp)
movq $0xf1f2f3f4f5f6f7f8, %rax
movq %rax, 88(%rsp)

# Even ymm (0,2,4,6,8,10,12): low 32 bits = 4.0f (0x40800000)
movl $0x40800000, 64(%rsp)
vmovdqu 64(%rsp), %ymm0
vmovdqu 64(%rsp), %ymm2
vmovdqu 64(%rsp), %ymm4
vmovdqu 64(%rsp), %ymm6
vmovdqu 64(%rsp), %ymm8
vmovdqu 64(%rsp), %ymm10
vmovdqu 64(%rsp), %ymm12

# Odd ymm (1,3,5,7,9,11,13): low 64 bits = 4.0 (0x4010000000000000)
movq $0x4010000000000000, %rax
movq %rax, 64(%rsp)
vmovdqu 64(%rsp), %ymm1
vmovdqu 64(%rsp), %ymm3
vmovdqu 64(%rsp), %ymm5
vmovdqu 64(%rsp), %ymm7
vmovdqu 64(%rsp), %ymm9
vmovdqu 64(%rsp), %ymm11
vmovdqu 64(%rsp), %ymm13

# Register sources: xmm14 = 2.0f, xmm15 = 2.0
vmovss 5(%rsp), %xmm14
vmovsd 25(%rsp), %xmm15

# Mix register and unaligned memory sources across all 14 legacy ops
addss %xmm14, %xmm0         # 4.0f + 2.0f = 6.0f (reg)
addsd 17(%rsp), %xmm1       # 4.0 + 3.0 = 7.0 (unaligned m64)
subss 1(%rsp), %xmm2        # 4.0f - 3.0f = 1.0f (unaligned m32)
subsd %xmm15, %xmm3         # 4.0 - 2.0 = 2.0 (reg)
mulss %xmm14, %xmm4         # 4.0f * 2.0f = 8.0f (reg)
mulsd 17(%rsp), %xmm5       # 4.0 * 3.0 = 12.0 (unaligned m64)
divss 5(%rsp), %xmm6        # 4.0f / 2.0f = 2.0f (unaligned m32)
divsd %xmm15, %xmm7         # 4.0 / 2.0 = 2.0 (reg)
minss %xmm14, %xmm8         # min(4.0f, 2.0f) = 2.0f (reg)
minsd 17(%rsp), %xmm9       # min(4.0, 3.0) = 3.0 (unaligned m64)
maxss 9(%rsp), %xmm10       # max(4.0f, 9.0f) = 9.0f (unaligned m32)
maxsd %xmm15, %xmm11        # max(4.0, 2.0) = 4.0 (reg)
sqrtss %xmm14, %xmm12       # sqrt(2.0f) (reg)

# Set flags before final sqrtsd to verify flags are unaffected
movq $1, %rax
cmpq $2, %rax
sqrtsd 33(%rsp), %xmm13     # sqrt(9.0) = 3.0 (unaligned m64)
