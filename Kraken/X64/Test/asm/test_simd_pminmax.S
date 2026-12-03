# Test: packed integer min/max (legacy SSE 128-bit and VEX 128/256-bit)

subq $0x60, %rsp

# Vector A at 0(%rsp): 0, -1 (0xff..), INT_MIN (0x80..), INT_MAX (0x7f..) across 8/16/32-bit lanes
movq $0x7f80ff00807f00ff, %rax
movq %rax, 0(%rsp)
movq $0x7fff8000ffff0000, %rax
movq %rax, 8(%rsp)
movq $0x800000007fffffff, %rax
movq %rax, 16(%rsp)
movq $0x00000000ffffffff, %rax
movq %rax, 24(%rsp)

# Vector B at 32(%rsp): paired boundary values to distinguish signed vs unsigned min/max
movq $0x807f00ff7f80ff00, %rax
movq %rax, 32(%rsp)
movq $0x80007fff0000ffff, %rax
movq %rax, 40(%rsp)
movq $0x7fffffff80000000, %rax
movq %rax, 48(%rsp)
movq $0xffffffff00000000, %rax
movq %rax, 56(%rsp)

# Sentinel P at 64(%rsp) for checking legacy upper-bit preservation vs VEX upper-bit zeroing
movq $0x123456789abcdef0, %rax
movq %rax, 64(%rsp)
movq $0x0fedcba987654321, %rax
movq %rax, 72(%rsp)
movq $0xaaaa5555cccc3333, %rax
movq %rax, 80(%rsp)
movq $0x3333cccc5555aaaa, %rax
movq %rax, 88(%rsp)

vmovdqu 0(%rsp), %ymm0
vmovdqu 32(%rsp), %ymm1

# 1. pminub / vpminub -> ymm4
vmovdqu 64(%rsp), %ymm2
movdqa 0(%rsp), %xmm2
pminub %xmm1, %xmm2
vpaddd %ymm2, %ymm4, %ymm4
movdqa 16(%rsp), %xmm2
pminub 32(%rsp), %xmm2
vpaddd %ymm2, %ymm4, %ymm4
vmovdqu 64(%rsp), %ymm3
vpminub %xmm1, %xmm0, %xmm3
vpaddd %ymm3, %ymm4, %ymm4
vpminub %ymm1, %ymm0, %ymm3
vpaddd %ymm3, %ymm4, %ymm4
vpminub 33(%rsp), %ymm0, %ymm3
vpaddd %ymm3, %ymm4, %ymm4

# 2. pminuw / vpminuw -> ymm5
vmovdqu 64(%rsp), %ymm2
movdqa 0(%rsp), %xmm2
pminuw %xmm1, %xmm2
vpaddd %ymm2, %ymm5, %ymm5
movdqa 16(%rsp), %xmm2
pminuw 32(%rsp), %xmm2
vpaddd %ymm2, %ymm5, %ymm5
vmovdqu 64(%rsp), %ymm3
vpminuw %xmm1, %xmm0, %xmm3
vpaddd %ymm3, %ymm5, %ymm5
vpminuw %ymm1, %ymm0, %ymm3
vpaddd %ymm3, %ymm5, %ymm5
vpminuw 33(%rsp), %ymm0, %ymm3
vpaddd %ymm3, %ymm5, %ymm5

# 3. pminud / vpminud -> ymm6
vmovdqu 64(%rsp), %ymm2
movdqa 0(%rsp), %xmm2
pminud %xmm1, %xmm2
vpaddd %ymm2, %ymm6, %ymm6
movdqa 16(%rsp), %xmm2
pminud 48(%rsp), %xmm2
vpaddd %ymm2, %ymm6, %ymm6
vmovdqu 64(%rsp), %ymm3
vpminud %xmm1, %xmm0, %xmm3
vpaddd %ymm3, %ymm6, %ymm6
vpminud %ymm1, %ymm0, %ymm3
vpaddd %ymm3, %ymm6, %ymm6
vpminud 35(%rsp), %ymm0, %ymm3
vpaddd %ymm3, %ymm6, %ymm6

# 4. pminsb / vpminsb -> ymm7
vmovdqu 64(%rsp), %ymm2
movdqa 0(%rsp), %xmm2
pminsb %xmm1, %xmm2
vpaddd %ymm2, %ymm7, %ymm7
movdqa 16(%rsp), %xmm2
pminsb 32(%rsp), %xmm2
vpaddd %ymm2, %ymm7, %ymm7
vmovdqu 64(%rsp), %ymm3
vpminsb %xmm1, %xmm0, %xmm3
vpaddd %ymm3, %ymm7, %ymm7
vpminsb %ymm1, %ymm0, %ymm3
vpaddd %ymm3, %ymm7, %ymm7
vpminsb 33(%rsp), %ymm0, %ymm3
vpaddd %ymm3, %ymm7, %ymm7

# 5. pminsw / vpminsw -> ymm8
vmovdqu 64(%rsp), %ymm2
movdqa 0(%rsp), %xmm2
pminsw %xmm1, %xmm2
vpaddd %ymm2, %ymm8, %ymm8
movdqa 16(%rsp), %xmm2
pminsw 32(%rsp), %xmm2
vpaddd %ymm2, %ymm8, %ymm8
vmovdqu 64(%rsp), %ymm3
vpminsw %xmm1, %xmm0, %xmm3
vpaddd %ymm3, %ymm8, %ymm8
vpminsw %ymm1, %ymm0, %ymm3
vpaddd %ymm3, %ymm8, %ymm8
vpminsw 33(%rsp), %ymm0, %ymm3
vpaddd %ymm3, %ymm8, %ymm8

# 6. pminsd / vpminsd -> ymm9
vmovdqu 64(%rsp), %ymm2
movdqa 0(%rsp), %xmm2
pminsd %xmm1, %xmm2
vpaddd %ymm2, %ymm9, %ymm9
movdqa 16(%rsp), %xmm2
pminsd 48(%rsp), %xmm2
vpaddd %ymm2, %ymm9, %ymm9
vmovdqu 64(%rsp), %ymm3
vpminsd %xmm1, %xmm0, %xmm3
vpaddd %ymm3, %ymm9, %ymm9
vpminsd %ymm1, %ymm0, %ymm3
vpaddd %ymm3, %ymm9, %ymm9
vpminsd 35(%rsp), %ymm0, %ymm3
vpaddd %ymm3, %ymm9, %ymm9

# 7. pmaxub / vpmaxub -> ymm10
vmovdqu 64(%rsp), %ymm2
movdqa 0(%rsp), %xmm2
pmaxub %xmm1, %xmm2
vpaddd %ymm2, %ymm10, %ymm10
movdqa 16(%rsp), %xmm2
pmaxub 32(%rsp), %xmm2
vpaddd %ymm2, %ymm10, %ymm10
vmovdqu 64(%rsp), %ymm3
vpmaxub %xmm1, %xmm0, %xmm3
vpaddd %ymm3, %ymm10, %ymm10
vpmaxub %ymm1, %ymm0, %ymm3
vpaddd %ymm3, %ymm10, %ymm10
vpmaxub 33(%rsp), %ymm0, %ymm3
vpaddd %ymm3, %ymm10, %ymm10

# 8. pmaxuw / vpmaxuw -> ymm11
vmovdqu 64(%rsp), %ymm2
movdqa 0(%rsp), %xmm2
pmaxuw %xmm1, %xmm2
vpaddd %ymm2, %ymm11, %ymm11
movdqa 16(%rsp), %xmm2
pmaxuw 32(%rsp), %xmm2
vpaddd %ymm2, %ymm11, %ymm11
vmovdqu 64(%rsp), %ymm3
vpmaxuw %xmm1, %xmm0, %xmm3
vpaddd %ymm3, %ymm11, %ymm11
vpmaxuw %ymm1, %ymm0, %ymm3
vpaddd %ymm3, %ymm11, %ymm11
vpmaxuw 33(%rsp), %ymm0, %ymm3
vpaddd %ymm3, %ymm11, %ymm11

# 9. pmaxud / vpmaxud -> ymm12
vmovdqu 64(%rsp), %ymm2
movdqa 0(%rsp), %xmm2
pmaxud %xmm1, %xmm2
vpaddd %ymm2, %ymm12, %ymm12
movdqa 16(%rsp), %xmm2
pmaxud 48(%rsp), %xmm2
vpaddd %ymm2, %ymm12, %ymm12
vmovdqu 64(%rsp), %ymm3
vpmaxud %xmm1, %xmm0, %xmm3
vpaddd %ymm3, %ymm12, %ymm12
vpmaxud %ymm1, %ymm0, %ymm3
vpaddd %ymm3, %ymm12, %ymm12
vpmaxud 35(%rsp), %ymm0, %ymm3
vpaddd %ymm3, %ymm12, %ymm12

# 10. pmaxsb / vpmaxsb -> ymm13
vmovdqu 64(%rsp), %ymm2
movdqa 0(%rsp), %xmm2
pmaxsb %xmm1, %xmm2
vpaddd %ymm2, %ymm13, %ymm13
movdqa 16(%rsp), %xmm2
pmaxsb 32(%rsp), %xmm2
vpaddd %ymm2, %ymm13, %ymm13
vmovdqu 64(%rsp), %ymm3
vpmaxsb %xmm1, %xmm0, %xmm3
vpaddd %ymm3, %ymm13, %ymm13
vpmaxsb %ymm1, %ymm0, %ymm3
vpaddd %ymm3, %ymm13, %ymm13
vpmaxsb 33(%rsp), %ymm0, %ymm3
vpaddd %ymm3, %ymm13, %ymm13

# 11. pmaxsw / vpmaxsw -> ymm14
vmovdqu 64(%rsp), %ymm2
movdqa 0(%rsp), %xmm2
pmaxsw %xmm1, %xmm2
vpaddd %ymm2, %ymm14, %ymm14
movdqa 16(%rsp), %xmm2
pmaxsw 32(%rsp), %xmm2
vpaddd %ymm2, %ymm14, %ymm14
vmovdqu 64(%rsp), %ymm3
vpmaxsw %xmm1, %xmm0, %xmm3
vpaddd %ymm3, %ymm14, %ymm14
vpmaxsw %ymm1, %ymm0, %ymm3
vpaddd %ymm3, %ymm14, %ymm14
vpmaxsw 33(%rsp), %ymm0, %ymm3
vpaddd %ymm3, %ymm14, %ymm14

# 12. pmaxsd / vpmaxsd -> ymm15
vmovdqu 64(%rsp), %ymm2
movdqa 0(%rsp), %xmm2
pmaxsd %xmm1, %xmm2
vpaddd %ymm2, %ymm15, %ymm15
movdqa 16(%rsp), %xmm2
pmaxsd 48(%rsp), %xmm2
vpaddd %ymm2, %ymm15, %ymm15
vmovdqu 64(%rsp), %ymm3
vpmaxsd %xmm1, %xmm0, %xmm3
vpaddd %ymm3, %ymm15, %ymm15
vpmaxsd %ymm1, %ymm0, %ymm3
vpaddd %ymm3, %ymm15, %ymm15
vpmaxsd 35(%rsp), %ymm0, %ymm3
vpaddd %ymm3, %ymm15, %ymm15

addq $0x60, %rsp

# Verify status flags and DF are preserved by legacy SSE and VEX min/max ops
std
movq $1, %rax
subq $2, %rax
pminsd %xmm1, %xmm2
vpmaxub %ymm1, %ymm0, %ymm3
