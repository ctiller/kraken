# Test: SSE4.1 pmovzx*/pmovsx* (preserving upper YMM bits, unaligned narrow loads)
# and VEX vpmovzx*/vpmovsx* (128-bit zeroing upper bits and 256-bit).

subq $0x40, %rsp

# Mix of positive and negative (MSB=1) bytes, words, and dwords at unaligned address 3(%rsp)
movq $0x807f01fffe027f81, %rax
movq %rax, 3(%rsp)
movq $0x7fff8000ffff0001, %rax
movq %rax, 11(%rsp)

# Non-zero upper 128 bits sentinel in %ymm15 to distinguish legacy preservation vs VEX zeroing
movq $0xaaaaaaaaaaaaaaaa, %rax
movq %rax, 32(%rsp)
movq %rax, 40(%rsp)
movq %rax, 48(%rsp)
movq %rax, 56(%rsp)
vmovdqu 32(%rsp), %ymm15

vmovdqu 3(%rsp), %xmm0

# Legacy SSE4.1 pmovzx*/pmovsx* (reg and unaligned narrow mem; upper 128 bits preserved)
# Fold every result into %ymm13 via acc = 2*acc + res across all 256 bits.
vmovdqu %ymm15, %ymm1
pmovzxbw %xmm0, %xmm1
vpaddd %ymm1, %ymm13, %ymm13

vmovdqu %ymm15, %ymm2
pmovzxbd 3(%rsp), %xmm2
vpaddd %ymm13, %ymm13, %ymm13
vpaddd %ymm2, %ymm13, %ymm13

vmovdqu %ymm15, %ymm3
pmovzxbq 3(%rsp), %xmm3
vpaddd %ymm13, %ymm13, %ymm13
vpaddd %ymm3, %ymm13, %ymm13

vmovdqu %ymm15, %ymm4
pmovzxwd %xmm0, %xmm4
vpaddd %ymm13, %ymm13, %ymm13
vpaddd %ymm4, %ymm13, %ymm13

vmovdqu %ymm15, %ymm5
pmovzxwq 3(%rsp), %xmm5
vpaddd %ymm13, %ymm13, %ymm13
vpaddd %ymm5, %ymm13, %ymm13

vmovdqu %ymm15, %ymm6
pmovzxdq 3(%rsp), %xmm6
vpaddd %ymm13, %ymm13, %ymm13
vpaddd %ymm6, %ymm13, %ymm13

vmovdqu %ymm15, %ymm7
pmovsxbw 3(%rsp), %xmm7
vpaddd %ymm13, %ymm13, %ymm13
vpaddd %ymm7, %ymm13, %ymm13

vmovdqu %ymm15, %ymm8
pmovsxbd %xmm0, %xmm8
vpaddd %ymm13, %ymm13, %ymm13
vpaddd %ymm8, %ymm13, %ymm13

vmovdqu %ymm15, %ymm9
pmovsxbq 3(%rsp), %xmm9
vpaddd %ymm13, %ymm13, %ymm13
vpaddd %ymm9, %ymm13, %ymm13

vmovdqu %ymm15, %ymm10
pmovsxwd 3(%rsp), %xmm10
vpaddd %ymm13, %ymm13, %ymm13
vpaddd %ymm10, %ymm13, %ymm13

vmovdqu %ymm15, %ymm11
pmovsxwq %xmm0, %xmm11
vpaddd %ymm13, %ymm13, %ymm13
vpaddd %ymm11, %ymm13, %ymm13

vmovdqu %ymm15, %ymm12
pmovsxdq 3(%rsp), %xmm12
vpaddd %ymm13, %ymm13, %ymm13
vpaddd %ymm12, %ymm13, %ymm13

# VEX 128-bit vpmovzx*/vpmovsx* (zeroes upper 128 bits; folded into %ymm14)
vmovdqu %ymm15, %ymm3
vpmovzxbw 3(%rsp), %xmm3
vpaddd %ymm3, %ymm14, %ymm14

vmovdqu %ymm15, %ymm3
vpmovzxbd %xmm0, %xmm3
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm3, %ymm14, %ymm14

vmovdqu %ymm15, %ymm3
vpmovzxbq 3(%rsp), %xmm3
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm3, %ymm14, %ymm14

vmovdqu %ymm15, %ymm3
vpmovzxwd 3(%rsp), %xmm3
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm3, %ymm14, %ymm14

vmovdqu %ymm15, %ymm3
vpmovzxwq %xmm0, %xmm3
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm3, %ymm14, %ymm14

vmovdqu %ymm15, %ymm3
vpmovzxdq 3(%rsp), %xmm3
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm3, %ymm14, %ymm14

vmovdqu %ymm15, %ymm3
vpmovsxbw 3(%rsp), %xmm3
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm3, %ymm14, %ymm14

vmovdqu %ymm15, %ymm3
vpmovsxbd %xmm0, %xmm3
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm3, %ymm14, %ymm14

vmovdqu %ymm15, %ymm3
vpmovsxbq 3(%rsp), %xmm3
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm3, %ymm14, %ymm14

vmovdqu %ymm15, %ymm3
vpmovsxwd 3(%rsp), %xmm3
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm3, %ymm14, %ymm14

vmovdqu %ymm15, %ymm3
vpmovsxwq %xmm0, %xmm3
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm3, %ymm14, %ymm14

vmovdqu %ymm15, %ymm3
vpmovsxdq 3(%rsp), %xmm3
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm3, %ymm14, %ymm14

# VEX 256-bit vpmovzx*/vpmovsx* (reg %xmm source and unaligned narrow memory source)
# Keep 6 results directly in %ymm4..%ymm9 and fold all 12 into %ymm15.
vpmovzxbw %xmm0, %ymm4
vpaddd %ymm4, %ymm15, %ymm15
vpmovzxbd 3(%rsp), %ymm5
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm5, %ymm15, %ymm15
vpmovzxbq %xmm0, %ymm6
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm6, %ymm15, %ymm15
vpmovzxwd 3(%rsp), %ymm7
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm7, %ymm15, %ymm15
vpmovzxwq %xmm0, %ymm8
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm8, %ymm15, %ymm15
vpmovzxdq 3(%rsp), %ymm9
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm9, %ymm15, %ymm15

vpmovsxbw %xmm0, %ymm10
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm10, %ymm15, %ymm15
vpmovsxbd 3(%rsp), %ymm11
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm11, %ymm15, %ymm15
vpmovsxbq 3(%rsp), %ymm12
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm12, %ymm15, %ymm15
vpmovsxwd %xmm0, %ymm10
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm10, %ymm15, %ymm15
vpmovsxwq 3(%rsp), %ymm11
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm11, %ymm15, %ymm15
vpmovsxdq %xmm0, %ymm12
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm12, %ymm15, %ymm15

addq $0x40, %rsp
