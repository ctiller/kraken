# Test: AVX-512F 512-bit and EVEX scalar FMA3 instructions
# Requires: avx512f

subq $0x100, %rsp

# 0..63: 16 single-precision floats covering normal, subnormal, -0, +inf, NaNs, single-rounding cases
movq $0xc00000003fc00000, %rax
movq %rax, 0(%rsp)
movq $0x000000013f800001, %rax
movq %rax, 8(%rsp)
movq $0x3f7fffff3f800001, %rax
movq %rax, 16(%rsp)
movq $0x7f80000080000000, %rax
movq %rax, 24(%rsp)
movq $0x7f8000027fc00001, %rax
movq %rax, 32(%rsp)
movq $0x3f80000000000000, %rax
movq %rax, 40(%rsp)
movq $0x7fefffffffffffff, %rax
movq %rax, 48(%rsp)
movq $0x4000000000000000, %rax
movq %rax, 56(%rsp)

# 64..127: second 64-byte vector
movq $0x3f80000040400000, %rax
movq %rax, 64(%rsp)
movq $0x3f8000023f800001, %rax
movq %rax, 72(%rsp)
movq $0x00800000bf800000, %rax
movq %rax, 80(%rsp)
movq $0xff80000000000000, %rax
movq %rax, 88(%rsp)
movq $0x7fc000037fc00002, %rax
movq %rax, 96(%rsp)
movq $0xffc000017f800000, %rax
movq %rax, 104(%rsp)
movq $0x4000000000000000, %rax
movq %rax, 112(%rsp)
movq $0x3fd5555555555555, %rax
movq %rax, 120(%rsp)

vmovups 0(%rsp), %zmm16
vmovups 64(%rsp), %zmm17
vmovups 4(%rsp), %zmm18

# 512-bit packed single-precision across kinds & orders (reg and unaligned mem)
vmovups %zmm16, %zmm19
vfmadd132ps %zmm18, %zmm17, %zmm19

vmovups %zmm16, %zmm20
vfmsub213ps 64(%rsp), %zmm17, %zmm20

vmovups %zmm16, %zmm21
vfnmadd231ps %zmm18, %zmm17, %zmm21

vmovups %zmm16, %zmm22
vfnmsub132ps 8(%rsp), %zmm17, %zmm22

# Alternating 512-bit ps & pd
vmovups %zmm16, %zmm23
vfmaddsub231ps %zmm18, %zmm17, %zmm23

vmovups %zmm16, %zmm24
vfmsubadd213pd 64(%rsp), %zmm17, %zmm24

# 512-bit packed double-precision
vmovups %zmm16, %zmm25
vfmadd231pd %zmm18, %zmm17, %zmm25

# EVEX scalar ss & sd on zmm26/zmm27: preserve [127:32]/[127:64] and zero [511:128]!
vmovups %zmm16, %zmm26
vfmadd213ss 68(%rsp), %xmm17, %xmm26

vmovups %zmm17, %zmm27
vfnmadd132sd 48(%rsp), %xmm16, %xmm27

addq $0x100, %rsp
