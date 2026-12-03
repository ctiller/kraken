# Test: VEX vcmpps/vcmppd (128- and 256-bit) and vcmpss/vcmpsd (128-bit) across predicates 0..31,
# pseudo-op aliases, register and unaligned memory operands, upper-lane zeroing, and dst != src1
# high-lane preservation.

subq $0x100, %rsp

# 256-bit single-precision vector A at 1(%rsp) (unaligned!):
# low 128:  <1.0f, -0.0f, -inf, QNaN>
# high 128: <3.0f,  SNaN, +inf, -2.0f>
movl $0x3f800000, 1(%rsp)
movl $0x80000000, 5(%rsp)
movl $0xff800000, 9(%rsp)
movl $0x7fc00000, 13(%rsp)
movl $0x40400000, 17(%rsp)
movl $0x7f800001, 21(%rsp)
movl $0x7f800000, 25(%rsp)
movl $0xc0000000, 29(%rsp)

# 256-bit single-precision vector B at 35(%rsp) (unaligned!):
# low 128:  <1.0f, +0.0f, +inf, 2.0f>
# high 128: <2.0f,  1.0f, +inf, -1.0f>
movl $0x3f800000, 35(%rsp)
movl $0x00000000, 39(%rsp)
movl $0x7f800000, 43(%rsp)
movl $0x40000000, 47(%rsp)
movl $0x40000000, 51(%rsp)
movl $0x3f800000, 55(%rsp)
movl $0x7f800000, 59(%rsp)
movl $0xbf800000, 63(%rsp)

# 256-bit double-precision vector C at 73(%rsp) (unaligned!):
# < -0.0, QNaN, +inf, 1.5 >
movabsq $0x8000000000000000, %rax
movq %rax, 73(%rsp)
movabsq $0x7ff8000000000000, %rax
movq %rax, 81(%rsp)
movabsq $0x7ff0000000000000, %rax
movq %rax, 89(%rsp)
movabsq $0x3ff8000000000000, %rax
movq %rax, 97(%rsp)

# 256-bit double-precision vector D at 107(%rsp) (unaligned!):
# < +0.0, 2.0, -inf, 1.5 >
movq $0, 107(%rsp)
movabsq $0x4000000000000000, %rax
movq %rax, 115(%rsp)
movabsq $0xfff0000000000000, %rax
movq %rax, 123(%rsp)
movabsq $0x3ff8000000000000, %rax
movq %rax, 131(%rsp)

vmovdqu 1(%rsp), %ymm0
vmovdqu 73(%rsp), %ymm1

# 256-bit vcmpps with unaligned memory and predicates 8..31 (immediate + pseudo-op spellings)
vcmpeq_uqps 35(%rsp), %ymm0, %ymm2      # pred 8: eq || unord
vcmpnge_usps 35(%rsp), %ymm0, %ymm3     # pred 9: lt || unord
vcmpngt_usps 35(%rsp), %ymm0, %ymm4     # pred 10: lt || eq || unord
vcmpfalse_oqps 35(%rsp), %ymm0, %ymm5   # pred 11: false
vcmpneq_oqps 35(%rsp), %ymm0, %ymm6     # pred 12: !eq && !unord
vcmpge_osps 35(%rsp), %ymm0, %ymm7      # pred 13: !lt && !unord
vcmpgt_osps 35(%rsp), %ymm0, %ymm8      # pred 14: !lt && !eq && !unord
vcmptrue_uqps 35(%rsp), %ymm0, %ymm9    # pred 15: true

# 256-bit vcmppd predicates 16..31 (immediate + pseudo-op spellings)
vcmplt_oqpd 107(%rsp), %ymm1, %ymm10    # pred 17: lt
vcmppd $24, 107(%rsp), %ymm1, %ymm11    # pred 24 (eq_us): eq || unord
vcmpgt_oqpd 107(%rsp), %ymm1, %ymm12    # pred 30: gt

# 128-bit vcmpps zeroes upper 128 bits of destination ymm
vmovdqu 1(%rsp), %ymm13
vcmpps $28, 35(%rsp), %xmm0, %xmm13     # pred 28 (neq_os)

# 128-bit scalar vcmpss with dst != src1 and unaligned 4-byte mem, zeroing upper 128 bits
vmovdqu 1(%rsp), %ymm14
vcmplt_oqss 47(%rsp), %xmm0, %xmm14     # 1.0f < 2.0f -> -1; keeps xmm0[127:32], zeroes [255:128]

# 128-bit scalar vcmpsd with dst != src1 and unaligned 8-byte mem, zeroing upper 128 bits
vmovdqu 73(%rsp), %ymm15
vcmpsd $29, 107(%rsp), %xmm1, %xmm15    # pred 29 (ge_oq): -0.0 >= +0.0 -> -1; keeps xmm1[127:64]

# Exercise remaining predicates 16, 18..23, 25..27, 31 on scalars into GPRs
vcmpeq_osss %xmm0, %xmm0, %xmm2
vmovd %xmm2, %ebx
vcmple_oqss 47(%rsp), %xmm0, %xmm2
vmovd %xmm2, %ecx
vcmpunord_sss 13(%rsp), %xmm0, %xmm2
vmovd %xmm2, %edx
vcmpneq_usss 47(%rsp), %xmm0, %xmm2
vmovd %xmm2, %esi
vcmpnlt_uqss 47(%rsp), %xmm0, %xmm2
vmovd %xmm2, %edi
vcmpnle_uqss 47(%rsp), %xmm0, %xmm2
vmovd %xmm2, %r8d
vcmpord_sss 13(%rsp), %xmm0, %xmm2
vmovd %xmm2, %r9d
vcmpnge_uqsd 115(%rsp), %xmm1, %xmm2
vmovq %xmm2, %r10
vcmpngt_uqsd 115(%rsp), %xmm1, %xmm2
vmovq %xmm2, %r11
vcmpfalse_ossd 115(%rsp), %xmm1, %xmm2
vmovq %xmm2, %r12
vcmptrue_ussd 81(%rsp), %xmm1, %xmm2
vmovq %xmm2, %r13

# Restore ymm2 with 256-bit vcmpeq_uqps so ymm2's packed result is also checked
vcmpeq_uqps 35(%rsp), %ymm0, %ymm2

addq $0x100, %rsp
