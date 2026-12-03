# Test: SIMD immediate blends and variable blends (legacy SSE and VEX 128/256-bit)

subq $0x80, %rsp

# Vector A at 0(%rsp)
movabsq $0x1111111111111111, %rax
movq %rax, 0(%rsp)
movabsq $0x2222222222222222, %rax
movq %rax, 8(%rsp)
movabsq $0x3333333333333333, %rax
movq %rax, 16(%rsp)
movabsq $0x4444444444444444, %rax
movq %rax, 24(%rsp)

# Vector B at 32(%rsp)
movabsq $0xaaaaaaaabbbbbbbb, %rax
movq %rax, 32(%rsp)
movabsq $0xccccccccdddddddd, %rax
movq %rax, 40(%rsp)
movabsq $0xeeeeeeeeffffffff, %rax
movq %rax, 48(%rsp)
movabsq $0x9999999988888888, %rax
movq %rax, 56(%rsp)

# Mask M at 64(%rsp): mixed MSB=1 (0x80...) and MSB=0 (0x7f...) across bytes & dwords
movabsq $0x7f00807f807f807f, %rax
movq %rax, 64(%rsp)
movabsq $0x80ff7f007f8000ff, %rax
movq %rax, 72(%rsp)
movabsq $0x800000007fffffff, %rax
movq %rax, 80(%rsp)
movabsq $0x7fffffff80000000, %rax
movq %rax, 88(%rsp)

# Mask M2 at 96(%rsp): mixed MSB=0 and MSB=1 across 64-bit qwords
movabsq $0x7fffffffffffffff, %rax
movq %rax, 96(%rsp)
movabsq $0x8000000000000000, %rax
movq %rax, 104(%rsp)
movabsq $0x8000000000000000, %rax
movq %rax, 112(%rsp)
movabsq $0x7fffffffffffffff, %rax
movq %rax, 120(%rsp)

vmovdqu 0(%rsp), %ymm1
vmovdqu 32(%rsp), %ymm2
vmovdqu 64(%rsp), %ymm14

# --- Immediate blends ---
# Legacy SSE (preserve upper 128 bits)
vmovdqu 0(%rsp), %ymm3
blendps $0x05, %xmm2, %xmm3
vmovdqu 0(%rsp), %ymm4
blendps $0x0a, 32(%rsp), %xmm4
vmovdqu 0(%rsp), %ymm5
blendpd $0x02, %xmm2, %xmm5
vmovdqu 0(%rsp), %ymm6
blendpd $0x01, 32(%rsp), %xmm6

# VEX 256-bit: imm[7:0] for vblendps/vpblendd, imm[3:0] for vblendpd (distinct low/high bits)
vblendps $0xa5, %ymm2, %ymm1, %ymm7
vblendps $0x96, 3(%rsp), %ymm1, %ymm8
vblendpd $0x09, %ymm2, %ymm1, %ymm9
vblendpd $0x06, 32(%rsp), %ymm1, %ymm10
vpblendd $0xc3, %ymm2, %ymm1, %ymm11
vpblendd $-128, 32(%rsp), %ymm1, %ymm12

# VEX 128-bit (must clear [255:128])
vmovdqu 32(%rsp), %ymm13
vblendps $0x0c, %xmm2, %xmm1, %xmm13
vmovdqu 32(%rsp), %ymm15
vblendpd $0x02, %xmm2, %xmm1, %xmm15
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm15, %ymm14, %ymm14
vmovdqu 32(%rsp), %ymm15
vpblendd $0x05, %xmm2, %xmm1, %xmm15

# Fold immediate-blend batch into %ymm14
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm3, %ymm14, %ymm14
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm4, %ymm14, %ymm14
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm5, %ymm14, %ymm14
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm6, %ymm14, %ymm14
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm7, %ymm14, %ymm14
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm8, %ymm14, %ymm14
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm9, %ymm14, %ymm14
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm10, %ymm14, %ymm14
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm11, %ymm14, %ymm14
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm12, %ymm14, %ymm14
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm13, %ymm14, %ymm14
vpaddd %ymm14, %ymm14, %ymm14
vpaddd %ymm15, %ymm14, %ymm14

# --- Legacy variable blends (implicit %xmm0, 2-op & 3-op syntax, preserve upper 128) ---
vmovdqu 64(%rsp), %ymm0
vmovdqu 0(%rsp), %ymm3
pblendvb %xmm2, %xmm3
vmovdqu 0(%rsp), %ymm4
pblendvb %xmm0, 32(%rsp), %xmm4
vmovdqu 0(%rsp), %ymm5
blendvps %xmm2, %xmm5
vmovdqu 0(%rsp), %ymm6
blendvps %xmm0, 32(%rsp), %xmm6

vmovdqu 96(%rsp), %ymm0
vmovdqu 0(%rsp), %ymm7
blendvpd %xmm2, %xmm7
vmovdqu 0(%rsp), %ymm8
blendvpd %xmm0, 32(%rsp), %xmm8

# --- VEX 4-op variable blends (explicit non-xmm0 mask reg, 128 & 256-bit, unaligned mem) ---
vmovdqu 64(%rsp), %ymm15
vpblendvb %ymm15, %ymm2, %ymm1, %ymm9
vblendvps %ymm15, 3(%rsp), %ymm1, %ymm10

# VEX 128-bit variable blends (clear [255:128])
vmovdqu 32(%rsp), %ymm12
vpblendvb %xmm15, %xmm2, %xmm1, %xmm12
vmovdqu 32(%rsp), %ymm13
vblendvps %xmm15, 32(%rsp), %xmm1, %xmm13

vmovdqu 96(%rsp), %ymm15
vblendvpd %ymm15, %ymm2, %ymm1, %ymm11
vmovdqu 32(%rsp), %ymm0
vblendvpd %xmm15, %xmm2, %xmm1, %xmm0

addq $0x80, %rsp
