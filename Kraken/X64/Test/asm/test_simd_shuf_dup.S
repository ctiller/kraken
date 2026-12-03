# Test: SIMD shuffles, dups, 64-bit moves, and insertps (legacy SSE and VEX 128/256-bit)

subq $0x60, %rsp

# Distinct 16-bit/32-bit/64-bit lanes across 256 bits at 0(%rsp) and 32(%rsp)
movabsq $0x0003000200010000, %rax
movq %rax, 0(%rsp)
movabsq $0x0007000600050004, %rax
movq %rax, 8(%rsp)
movabsq $0x0013001200110010, %rax
movq %rax, 16(%rsp)
movabsq $0x0017001600150014, %rax
movq %rax, 24(%rsp)

movabsq $0xa003a002a001a000, %rax
movq %rax, 32(%rsp)
movabsq $0xa007a006a005a004, %rax
movq %rax, 40(%rsp)
movabsq $0xb013b012b011b010, %rax
movq %rax, 48(%rsp)
movabsq $0xb017b016b015b014, %rax
movq %rax, 56(%rsp)

# Unaligned scratch bytes at 64(%rsp) for movddup m64 and insertps m32
movabsq $0x8877665544332211, %rax
movq %rax, 64(%rsp)
movabsq $0xffeeddccbbaa9900, %rax
movq %rax, 72(%rsp)

vmovdqu 0(%rsp), %ymm0
vmovdqu 32(%rsp), %ymm1
vmovdqu 64(%rsp), %ymm15

# --- Unary word shuffles (pshufhw / pshuflw / vpshufhw / vpshuflw) ---
vmovdqu 32(%rsp), %ymm2
pshufhw $0x1b, %xmm0, %xmm2
vmovdqu 32(%rsp), %ymm3
pshuflw $0xb1, 0(%rsp), %xmm3
vpshufhw $0xe4, %ymm0, %ymm4
vpshuflw $0x4e, 1(%rsp), %ymm5
vmovdqu 32(%rsp), %ymm6
vpshufhw $0x1b, %xmm0, %xmm6
vmovdqu 32(%rsp), %ymm7
vpshuflw $0x93, %xmm0, %xmm7

# --- Binary FP shuffles (shufps / shufpd / vshufpd) ---
vmovdqu 0(%rsp), %ymm8
shufps $0x93, %xmm1, %xmm8
vmovdqu 0(%rsp), %ymm9
shufpd $0x01, 32(%rsp), %xmm9
# 256-bit vshufpd: imm[1:0] = 0b01 (low 128), imm[3:2] = 0b10 (high 128) -> 0x09
vshufpd $0x09, %ymm1, %ymm0, %ymm10
# 256-bit vshufpd with unaligned memory and imm = 0x06 (low 10, high 01)
vshufpd $0x06, 3(%rsp), %ymm0, %ymm11
# 128-bit vshufpd (clears upper 128)
vmovdqu 32(%rsp), %ymm12
vshufpd $0x02, %xmm1, %xmm0, %xmm12

# --- Register-only 64-bit moves (movlhps / movhlps / vmovlhps / vmovhlps) ---
vmovdqu 0(%rsp), %ymm13
movlhps %xmm1, %xmm13
vmovdqu 0(%rsp), %ymm14
movhlps %xmm1, %xmm14

# Fold batch 1 into %ymm15 before reusing %ymm2..%ymm14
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
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm13, %ymm15, %ymm15
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm14, %ymm15, %ymm15

vmovdqu 32(%rsp), %ymm2
vmovlhps %xmm1, %xmm0, %xmm2
vmovdqu 32(%rsp), %ymm3
vmovhlps %xmm1, %xmm0, %xmm3

# --- Unary dup moves (movshdup / movsldup / movddup + VEX) ---
vmovdqu 32(%rsp), %ymm4
movshdup 0(%rsp), %xmm4
vmovdqu 32(%rsp), %ymm5
movsldup %xmm0, %xmm5
# movddup reg and unaligned m64 at 65(%rsp)
vmovdqu 32(%rsp), %ymm6
movddup %xmm0, %xmm6
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm6, %ymm15, %ymm15
vmovdqu 32(%rsp), %ymm6
movddup 65(%rsp), %xmm6
vmovshdup %ymm0, %ymm7
vmovsldup 1(%rsp), %ymm8
# 128-bit vmovddup reg and unaligned m64 at 67(%rsp) (clears upper 128)
vmovdqu 32(%rsp), %ymm9
vmovddup %xmm0, %xmm9
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm9, %ymm15, %ymm15
vmovdqu 32(%rsp), %ymm9
vmovddup 67(%rsp), %xmm9
# 256-bit vmovddup reg and m256
vmovddup %ymm0, %ymm10
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm10, %ymm15, %ymm15
vmovddup 32(%rsp), %ymm10

# --- insertps / vinsertps ---
# Register source: COUNT_S = 3, COUNT_D = 1, ZMASK = 0b0100 -> 0xd4
vmovdqu 0(%rsp), %ymm11
insertps $0xd4, %xmm1, %xmm11
# Memory source (unaligned m32 at 65(%rsp)): COUNT_S = 3 ignored, COUNT_D = 2, ZMASK = 0b0001 -> 0xe1
vmovdqu 0(%rsp), %ymm12
insertps $0xe1, 65(%rsp), %xmm12
# ZMASK overriding COUNT_D: COUNT_S = 2, COUNT_D = 1, ZMASK = 0b0010 -> 0x92
vmovdqu 0(%rsp), %ymm13
vinsertps $0x92, %xmm1, %xmm0, %xmm13
# VEX memory source (unaligned m32 at 69(%rsp)): COUNT_S = 2 ignored, COUNT_D = 3
vmovdqu 32(%rsp), %ymm14
vinsertps $0xb0, 69(%rsp), %xmm0, %xmm14
vpaddd %ymm15, %ymm15, %ymm15
vpaddd %ymm14, %ymm15, %ymm15
vinsertps $0xb8, 69(%rsp), %xmm0, %xmm14
# Register aliasing src == dst
insertps $0x4a, %xmm0, %xmm0

addq $0x60, %rsp
