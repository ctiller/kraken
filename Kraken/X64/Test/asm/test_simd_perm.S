# Test: VEX variable & immediate SIMD permutes (vpermd, vpermps, vpermilps, vpermilpd,
# vpermq, vpermpd, vperm2f128) with register and unaligned memory operands.

subq $0x80, %rsp

# Populate 32-byte data block at 0(%rsp) and unaligned copy at 67(%rsp).
movq $0x1111111100000000, %rax
movq %rax, 0(%rsp)
movq $0x3333333322222222, %rax
movq %rax, 8(%rsp)
movq $0x5555555544444444, %rax
movq %rax, 16(%rsp)
movq $0x7777777766666666, %rax
movq %rax, 24(%rsp)

# Indices for vpermd/vpermps (including high bits >= 8 that must be masked to low 3 bits)
movq $0x0000000f00000007, %rax
movq %rax, 32(%rsp)
movq $0x8000000500000002, %rax
movq %rax, 40(%rsp)
movq $0x0000000000000004, %rax
movq %rax, 48(%rsp)
movq $0xfffffff900000003, %rax
movq %rax, 56(%rsp)

vmovdqu 0(%rsp), %ymm0
vmovdqu 32(%rsp), %ymm1
vmovdqu %ymm0, 67(%rsp)

# vpermd / vpermps: indices in src1 (%ymm1), data in src2 (%ymm0 or unaligned mem)
vpermd %ymm0, %ymm1, %ymm2
vpermd 67(%rsp), %ymm1, %ymm3
vpermps %ymm0, %ymm1, %ymm4
vpermps 67(%rsp), %ymm1, %ymm5

# vpermilps variable: data in src1 (%ymm0), control in src2 (low 2 bits per dword)
vpermilps %ymm1, %ymm0, %ymm6
vpermilps 32(%rsp), %ymm0, %ymm7
# 128-bit form zeroes upper 128 bits of destination
vmovdqu %ymm0, %ymm8
vpermilps %xmm1, %xmm0, %xmm8

# vpermilpd variable: control uses BIT 1 of each qword (0 -> low, 1 -> low, 2 -> high, 3 -> high)
movq $0x0000000000000001, %rax
movq %rax, 96(%rsp)
movq $0x0000000000000002, %rax
movq %rax, 104(%rsp)
movq $0x0000000000000003, %rax
movq %rax, 112(%rsp)
movq $0x0000000000000000, %rax
movq %rax, 120(%rsp)
vmovdqu 96(%rsp), %ymm9
vpermilpd %ymm9, %ymm0, %ymm10
vpermilpd 96(%rsp), %ymm0, %ymm11
vmovdqu %ymm0, %ymm12
vpermilpd %xmm9, %xmm0, %xmm12

# Immediate permutes: vpermq, vpermpd, vpermilps imm, vpermilpd imm
vpermq $0x1b, %ymm0, %ymm13
vpermpd $0xe1, 67(%rsp), %ymm14
vpermilps $0x1b, %ymm0, %ymm15
vpermilps $-1, 67(%rsp), %xmm1
vpermilpd $0x09, %ymm0, %ymm9

# Save %ymm12 before testing 128-bit vpermilpd imm into %ymm12, fold into %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm12, %ymm15, %ymm15
vmovdqu %ymm0, %ymm12
vpermilpd $0xf5, 67(%rsp), %xmm12

# vperm2f128: cross-lane selection, zeroing (imm[3]/imm[7]), and ignored bits (imm[2]/imm[6])
# Fold into %ymm14/%ymm15 and leave last result in %ymm0 so all prior outputs remain observable.
vperm2f128 $0x31, %ymm2, %ymm0, %ymm0
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm0, %ymm14, %ymm14
vperm2f128 $0x82, 67(%rsp), %ymm0, %ymm0
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm0, %ymm14, %ymm14
vperm2f128 $0x48, %ymm2, %ymm0, %ymm0

addq $0x80, %rsp
