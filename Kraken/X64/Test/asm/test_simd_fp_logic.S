# Test: por, and/andn/or/xor ps/pd (legacy SSE) and VEX 128/256-bit v-forms

subq $0x80, %rsp

# Seed two 32-byte vectors with asymmetric patterns (including NaN-like and sign-bit patterns)
movq $0xff00f0f0aaaa5555, %rax
movq %rax, 0(%rsp)
movq $0x7fc0000080000000, %rax
movq %rax, 8(%rsp)
movq $0x0123456789abcdef, %rax
movq %rax, 16(%rsp)
movq $0xfff8000000000001, %rax
movq %rax, 24(%rsp)

movq $0x0ff0cc33f0f00f0f, %rax
movq %rax, 32(%rsp)
movq $0x7f800001ffffffff, %rax
movq %rax, 40(%rsp)
movq $0xfedcba9876543210, %rax
movq %rax, 48(%rsp)
movq $0x0000000080000000, %rax
movq %rax, 56(%rsp)

# Load base vectors (with non-zero upper 128 bits to verify legacy preservation vs VEX zeroing)
vmovdqu 0(%rsp), %ymm0
vmovdqu 32(%rsp), %ymm1

# Set DF=1 to check flags/DF remain untouched
std

# Legacy SSE bitwise ops (must preserve upper 128 bits of destination ymm)
vmovdqu %ymm0, %ymm2
por %xmm1, %xmm2
vmovdqu %ymm0, %ymm3
andps 32(%rsp), %xmm3
vmovdqu %ymm0, %ymm4
andnps %xmm1, %xmm4
vmovdqu %ymm0, %ymm5
orps 32(%rsp), %xmm5
vmovdqu %ymm0, %ymm6
xorps %xmm1, %xmm6
vmovdqu %ymm0, %ymm7
andpd %xmm1, %xmm7
vmovdqu %ymm0, %ymm8
andnpd 32(%rsp), %xmm8
vmovdqu %ymm0, %ymm9
orpd %xmm1, %xmm9
vmovdqu %ymm0, %ymm10
xorpd 32(%rsp), %xmm10

# VEX 128-bit forms (zero upper 128 bits) and 256-bit forms (with reg and unaligned mem)
vmovdqu %ymm0, %ymm11
vandps 3(%rsp), %xmm0, %xmm11
vmovdqu %ymm11, 64(%rsp)
movq 64(%rsp), %r8
movq 72(%rsp), %r9
movq 80(%rsp), %r10
movq 88(%rsp), %r11

vandnps %ymm1, %ymm0, %ymm12
vorps 5(%rsp), %ymm0, %ymm13
vxorps %ymm1, %ymm0, %ymm14
vandpd %ymm1, %ymm0, %ymm15

# Remaining VEX pd forms (all outputs kept in ymm0, ymm1, ymm11 and mirrored to GPRs)
vandnpd 1(%rsp), %ymm1, %ymm0
vorpd %ymm1, %ymm12, %ymm1
vmovdqu %ymm0, %ymm11
vxorpd 7(%rsp), %xmm0, %xmm11

vmovdqu %ymm0, 64(%rsp)
vmovdqu %ymm1, 96(%rsp)
movq 64(%rsp), %rax
movq 80(%rsp), %rbx
movq 96(%rsp), %rcx
movq 112(%rsp), %rdx

addq $0x80, %rsp
