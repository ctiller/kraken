# Test: packed integer multiplies and multiply-adds (legacy SSE 128-bit and VEX 128/256-bit)

subq $0xa0, %rsp

# Vector A at 0(%rsp): INT16_MIN/MAX, pmulhrsw rounding boundaries, INT32_MIN/MAX with nonzero odd dwords
movq $0x800080007fff8000, %rax
movq %rax, 0(%rsp)
movq $0xffff000140014000, %rax
movq %rax, 8(%rsp)
movq $0xdeadbeef80000000, %rax
movq %rax, 16(%rsp)
movq $0xcafebabe7fffffff, %rax
movq %rax, 24(%rsp)

# Vector B at 32(%rsp): INT16_MIN (0x8000), -1/2/-2, UINT32_MAX/-1 with nonzero odd dwords
movq $0x8000800080008000, %rax
movq %rax, 32(%rsp)
movq $0xfffe0002ffffffff, %rax
movq %rax, 40(%rsp)
movq $0x11223344ffffffff, %rax
movq %rax, 48(%rsp)
movq $0x5566778800000003, %rax
movq %rax, 56(%rsp)

# Vector U at 64(%rsp): unsigned bytes for pmaddubsw (asymmetric pairs & saturation)
movq $0x00010080ffff00ff, %rax
movq %rax, 64(%rsp)
movq $0x02ff7f808080ffff, %rax
movq %rax, 72(%rsp)
movq $0x00010080ffff0180, %rax
movq %rax, 80(%rsp)
movq $0x80807f7fff0000ff, %rax
movq %rax, 88(%rsp)

# Vector S at 96(%rsp): signed bytes for pmaddubsw
movq $0x008000017f7f0080, %rax
movq %rax, 96(%rsp)
movq $0x807f807f7f808080, %rax
movq %rax, 104(%rsp)
movq $0x0080000180800180, %rax
movq %rax, 112(%rsp)
movq $0x7f7f80808001017f, %rax
movq %rax, 120(%rsp)

# Sentinel P at 128(%rsp) for checking legacy upper-bit preservation vs VEX upper-bit zeroing
movq $0x1111111122222222, %rax
movq %rax, 128(%rsp)
movq $0x3333333344444444, %rax
movq %rax, 136(%rsp)
movq $0x5555555566666666, %rax
movq %rax, 144(%rsp)
movq $0x7777777788888888, %rax
movq %rax, 152(%rsp)

vmovdqu 0(%rsp), %ymm0
vmovdqu 32(%rsp), %ymm1

# 1. pmullw / vpmullw -> ymm7
vmovdqu 128(%rsp), %ymm2
movdqa 0(%rsp), %xmm2
pmullw %xmm1, %xmm2
vpaddd %ymm2, %ymm7, %ymm7
movdqa 16(%rsp), %xmm2
pmullw 32(%rsp), %xmm2
vpaddd %ymm2, %ymm7, %ymm7
vmovdqu 128(%rsp), %ymm2
vpmullw %xmm1, %xmm0, %xmm2
vpaddd %ymm2, %ymm7, %ymm7
vpmullw %ymm1, %ymm0, %ymm2
vpaddd %ymm2, %ymm7, %ymm7
vpmullw 33(%rsp), %ymm0, %ymm2
vpaddd %ymm2, %ymm7, %ymm7

# 2. pmulhw / vpmulhw -> ymm8
vmovdqu 128(%rsp), %ymm2
movdqa 0(%rsp), %xmm2
pmulhw %xmm1, %xmm2
vpaddd %ymm2, %ymm8, %ymm8
movdqa 16(%rsp), %xmm2
pmulhw 32(%rsp), %xmm2
vpaddd %ymm2, %ymm8, %ymm8
vmovdqu 128(%rsp), %ymm2
vpmulhw %xmm1, %xmm0, %xmm2
vpaddd %ymm2, %ymm8, %ymm8
vpmulhw %ymm1, %ymm0, %ymm2
vpaddd %ymm2, %ymm8, %ymm8
vpmulhw 33(%rsp), %ymm0, %ymm2
vpaddd %ymm2, %ymm8, %ymm8

# 3. pmulhuw / vpmulhuw -> ymm9
vmovdqu 128(%rsp), %ymm2
movdqa 0(%rsp), %xmm2
pmulhuw %xmm1, %xmm2
vpaddd %ymm2, %ymm9, %ymm9
movdqa 16(%rsp), %xmm2
pmulhuw 32(%rsp), %xmm2
vpaddd %ymm2, %ymm9, %ymm9
vmovdqu 128(%rsp), %ymm2
vpmulhuw %xmm1, %xmm0, %xmm2
vpaddd %ymm2, %ymm9, %ymm9
vpmulhuw %ymm1, %ymm0, %ymm2
vpaddd %ymm2, %ymm9, %ymm9
vpmulhuw 33(%rsp), %ymm0, %ymm2
vpaddd %ymm2, %ymm9, %ymm9

# 4. pmulld / vpmulld -> ymm10
vmovdqu 128(%rsp), %ymm2
movdqa 0(%rsp), %xmm2
pmulld %xmm1, %xmm2
vpaddd %ymm2, %ymm10, %ymm10
movdqa 16(%rsp), %xmm2
pmulld 48(%rsp), %xmm2
vpaddd %ymm2, %ymm10, %ymm10
vmovdqu 128(%rsp), %ymm2
vpmulld %xmm1, %xmm0, %xmm2
vpaddd %ymm2, %ymm10, %ymm10
vpmulld %ymm1, %ymm0, %ymm2
vpaddd %ymm2, %ymm10, %ymm10
vpmulld 35(%rsp), %ymm0, %ymm2
vpaddd %ymm2, %ymm10, %ymm10

# 5. pmuludq / vpmuludq -> ymm11 (even dwords only; odd dwords ignored)
vmovdqu 128(%rsp), %ymm2
movdqa 16(%rsp), %xmm2
pmuludq %xmm1, %xmm2
vpaddd %ymm2, %ymm11, %ymm11
movdqa 0(%rsp), %xmm2
pmuludq 48(%rsp), %xmm2
vpaddd %ymm2, %ymm11, %ymm11
vmovdqu 128(%rsp), %ymm2
vpmuludq %xmm1, %xmm0, %xmm2
vpaddd %ymm2, %ymm11, %ymm11
vpmuludq %ymm1, %ymm0, %ymm2
vpaddd %ymm2, %ymm11, %ymm11
vpmuludq 37(%rsp), %ymm0, %ymm2
vpaddd %ymm2, %ymm11, %ymm11

# 6. pmuldq / vpmuldq -> ymm12 (signed even dwords only; odd dwords ignored)
vmovdqu 128(%rsp), %ymm2
movdqa 16(%rsp), %xmm2
pmuldq %xmm1, %xmm2
vpaddd %ymm2, %ymm12, %ymm12
movdqa 0(%rsp), %xmm2
pmuldq 48(%rsp), %xmm2
vpaddd %ymm2, %ymm12, %ymm12
vmovdqu 128(%rsp), %ymm2
vpmuldq %xmm1, %xmm0, %xmm2
vpaddd %ymm2, %ymm12, %ymm12
vpmuldq %ymm1, %ymm0, %ymm2
vpaddd %ymm2, %ymm12, %ymm12
vpmuldq 37(%rsp), %ymm0, %ymm2
vpaddd %ymm2, %ymm12, %ymm12

# 7. pmaddwd / vpmaddwd -> ymm13 (INT16_MIN * INT16_MIN + INT16_MIN * INT16_MIN wraps to 0x80000000)
vmovdqu 128(%rsp), %ymm2
movdqa 0(%rsp), %xmm2
pmaddwd %xmm1, %xmm2
vpaddd %ymm2, %ymm13, %ymm13
movdqa 16(%rsp), %xmm2
pmaddwd 32(%rsp), %xmm2
vpaddd %ymm2, %ymm13, %ymm13
vmovdqu 128(%rsp), %ymm2
vpmaddwd %xmm1, %xmm0, %xmm2
vpaddd %ymm2, %ymm13, %ymm13
vpmaddwd %ymm1, %ymm0, %ymm2
vpaddd %ymm2, %ymm13, %ymm13
vpmaddwd 33(%rsp), %ymm0, %ymm2
vpaddd %ymm2, %ymm13, %ymm13

# 8. pmaddubsw / vpmaddubsw -> ymm14 (unsigned src1 * signed src2, signed 16-bit saturation)
vmovdqu 64(%rsp), %ymm3
vmovdqu 96(%rsp), %ymm4
vmovdqu 128(%rsp), %ymm2
movdqa 64(%rsp), %xmm2
pmaddubsw %xmm4, %xmm2
vpaddd %ymm2, %ymm14, %ymm14
movdqa 80(%rsp), %xmm2
pmaddubsw 96(%rsp), %xmm2
vpaddd %ymm2, %ymm14, %ymm14
vmovdqu 128(%rsp), %ymm2
vpmaddubsw %xmm4, %xmm3, %xmm2
vpaddd %ymm2, %ymm14, %ymm14
vpmaddubsw %ymm4, %ymm3, %ymm2
vpaddd %ymm2, %ymm14, %ymm14
vpmaddubsw 97(%rsp), %ymm3, %ymm2
vpaddd %ymm2, %ymm14, %ymm14

# 9. pmulhrsw / vpmulhrsw -> ymm15 (INT16_MIN * INT16_MIN -> 0x8000, half-up rounding)
vmovdqu 128(%rsp), %ymm2
movdqa 0(%rsp), %xmm2
pmulhrsw %xmm1, %xmm2
vpaddd %ymm2, %ymm15, %ymm15
movdqa 16(%rsp), %xmm2
pmulhrsw 32(%rsp), %xmm2
vpaddd %ymm2, %ymm15, %ymm15
vmovdqu 128(%rsp), %ymm2
vpmulhrsw %xmm1, %xmm0, %xmm2
vpaddd %ymm2, %ymm15, %ymm15
vpmulhrsw %ymm1, %ymm0, %ymm2
vpaddd %ymm2, %ymm15, %ymm15
vpmulhrsw 33(%rsp), %ymm0, %ymm2
vpaddd %ymm2, %ymm15, %ymm15

# Direct un-folded outputs for key edge cases in ymm2..ymm6
vpmaddwd %ymm1, %ymm0, %ymm2
vpmulhrsw %ymm1, %ymm0, %ymm3
vmovdqu 64(%rsp), %ymm4
vpmaddubsw 96(%rsp), %ymm4, %ymm4
vpmuludq %ymm1, %ymm0, %ymm5
vpmuldq %ymm1, %ymm0, %ymm6

addq $0xa0, %rsp

# Verify status flags and DF are preserved by legacy SSE and VEX ops
std
movq $1, %rax
subq $2, %rax
pmullw %xmm1, %xmm0
vpmaddubsw %ymm1, %ymm0, %ymm1
