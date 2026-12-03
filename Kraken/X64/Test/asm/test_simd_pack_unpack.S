# Test: SIMD saturating packs and unpacks (legacy SSE 128-bit and VEX 128/256-bit)

subq $0x80, %rsp

# 32-byte vector A at 0(%rsp): signed saturation boundary values (16-bit & 32-bit)
movabsq $0xffffff80ff7f8000, %rax
movq %rax, 0(%rsp)
movabsq $0x7fff0080007f0000, %rax
movq %rax, 8(%rsp)
movabsq $0x002afffe010000ff, %rax
movq %rax, 16(%rsp)
movabsq $0xff810001012cfed4, %rax
movq %rax, 24(%rsp)

# 32-byte vector B at 32(%rsp): 32-bit saturation boundaries
movabsq $0xffff7fff80000000, %rax
movq %rax, 32(%rsp)
movabsq $0x0001000000008000, %rax
movq %rax, 40(%rsp)
movabsq $0x00007fff0000ffff, %rax
movq %rax, 48(%rsp)
movabsq $0x7fffffffffff8000, %rax
movq %rax, 56(%rsp)

# 32-byte patterns C at 64(%rsp) and D at 96(%rsp) for unpacks
movabsq $0x0706050403020100, %rax
movq %rax, 64(%rsp)
movabsq $0x0f0e0d0c0b0a0908, %rax
movq %rax, 72(%rsp)
movabsq $0x1716151413121110, %rax
movq %rax, 80(%rsp)
movabsq $0x1f1e1d1c1b1a1918, %rax
movq %rax, 88(%rsp)

movabsq $0xa7a6a5a4a3a2a1a0, %rax
movq %rax, 96(%rsp)
movabsq $0xafaeadacabaaa9a8, %rax
movq %rax, 104(%rsp)
movabsq $0xb7b6b5b4b3b2b1b0, %rax
movq %rax, 112(%rsp)
movabsq $0xbfbebdbcbbbab9b8, %rax
movq %rax, 120(%rsp)

# Accumulator %ymm15 folds all intermediate 256-bit results so nothing is lost on reuse.
vmovdqu 0(%rsp), %ymm15

# --- Saturating packs (legacy SSE preserves [255:128], VEX clears upper bits) ---
vmovdqu 0(%rsp), %ymm0
vmovdqu 32(%rsp), %ymm1
vmovdqu 0(%rsp), %ymm2
vmovdqu 32(%rsp), %ymm3
vmovdqu 32(%rsp), %ymm4

packsswb %xmm1, %xmm0
packssdw 32(%rsp), %xmm2
packuswb %xmm1, %xmm3
packusdw 0(%rsp), %xmm4

vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm0, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm2, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm3, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm4, %ymm15, %ymm15

# VEX 256-bit packs (independent per 128-bit lane, unaligned memory supported)
vmovdqu 0(%rsp), %ymm5
vmovdqu 32(%rsp), %ymm6
vpacksswb %ymm6, %ymm5, %ymm7
vpackssdw 32(%rsp), %ymm5, %ymm8
vpackuswb %ymm6, %ymm5, %ymm9
vpackusdw 3(%rsp), %ymm6, %ymm10

# VEX 128-bit packs (must zero [255:128])
vmovdqu 64(%rsp), %ymm11
vpacksswb %xmm6, %xmm5, %xmm11
vmovdqu 64(%rsp), %ymm12
vpackssdw %xmm6, %xmm5, %xmm12
vmovdqu 64(%rsp), %ymm13
vpackuswb %xmm6, %xmm5, %xmm13
vmovdqu 64(%rsp), %ymm14
vpackusdw %xmm6, %xmm5, %xmm14

vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm7, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm8, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm9, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm10, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm11, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm12, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm13, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm14, %ymm15, %ymm15

# --- Legacy SSE unpacks (preserve [255:128]) ---
vmovdqu 64(%rsp), %ymm0
vmovdqu 96(%rsp), %ymm1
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

punpcklbw 96(%rsp), %xmm0
punpcklwd %xmm1, %xmm2
punpckldq %xmm1, %xmm3
punpcklqdq %xmm1, %xmm4
punpckhbw 96(%rsp), %xmm5
punpckhwd %xmm1, %xmm6
punpckhdq 96(%rsp), %xmm7
punpckhqdq %xmm1, %xmm8
unpcklps %xmm1, %xmm9
unpckhps 96(%rsp), %xmm10
unpcklpd %xmm1, %xmm11
unpckhpd 96(%rsp), %xmm12

vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm0, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm2, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm3, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm4, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm5, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm6, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm7, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm8, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm9, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm10, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm11, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm12, %ymm15, %ymm15

# --- VEX 256-bit and 128-bit unpacks (kept live in %ymm2..%ymm14 + %ymm15) ---
vmovdqu 64(%rsp), %ymm0
vmovdqu 96(%rsp), %ymm1
vpunpcklbw %ymm1, %ymm0, %ymm2
vpunpcklwd 96(%rsp), %ymm0, %ymm3
vpunpckhbw %ymm1, %ymm0, %ymm4
vpunpckhwd 1(%rsp), %ymm0, %ymm5
vunpcklps %ymm1, %ymm0, %ymm6
vunpckhps 96(%rsp), %ymm0, %ymm7
vunpcklpd %ymm1, %ymm0, %ymm8
vunpckhpd 96(%rsp), %ymm0, %ymm9

vmovdqu 96(%rsp), %ymm10
vpunpcklbw %xmm1, %xmm0, %xmm10
vmovdqu 96(%rsp), %ymm11
vpunpcklwd %xmm1, %xmm0, %xmm11
vmovdqu 96(%rsp), %ymm12
vpunpckhbw %xmm1, %xmm0, %xmm12
vmovdqu 96(%rsp), %ymm13
vpunpckhwd %xmm1, %xmm0, %xmm13
vmovdqu 96(%rsp), %ymm14
vunpcklps %xmm1, %xmm0, %xmm14

vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm10, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm11, %ymm15, %ymm15

vmovdqu 96(%rsp), %ymm10
vunpckhps %xmm1, %xmm0, %xmm10
vmovdqu 96(%rsp), %ymm11
vunpcklpd %xmm1, %xmm0, %xmm11
vmovdqu 96(%rsp), %ymm1
vunpckhpd %xmm1, %xmm0, %xmm0

addq $0x80, %rsp
