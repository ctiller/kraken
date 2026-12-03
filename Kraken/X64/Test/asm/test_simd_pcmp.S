# Test: pcmpeq{b,w,d,q}, pcmpgt{b,w,d,q} (legacy SSE) and VEX 128/256-bit v-forms
# Covers equal/distinct lanes and signed boundaries: -1 vs 0, INT_MIN vs INT_MAX, equal extremes.

subq $0x80, %rsp

# Vector A at 0(%rsp)..31(%rsp): signed extremes, 0, -1, and matching lanes
movq $0x7f80ff007fff8000, %rax
movq %rax, 0(%rsp)
movq $0x800000007fffffff, %rax
movq %rax, 8(%rsp)
movq $0xffffffffffffffff, %rax
movq %rax, 16(%rsp)
movq $0x7fffffffffffffff, %rax
movq %rax, 24(%rsp)

# Vector B at 32(%rsp)..63(%rsp): mix of equal lanes and signed boundary pairs against A
movq $0x7f7f00ff80008000, %rax
movq %rax, 32(%rsp)
movq $0x800000007fffffff, %rax
movq %rax, 40(%rsp)
movq $0x0000000000000000, %rax
movq %rax, 48(%rsp)
movq $0x8000000000000000, %rax
movq %rax, 56(%rsp)

# Load A into ymm0, B into ymm1 (with non-zero upper 128 bits)
vmovdqu 0(%rsp), %ymm0
vmovdqu 32(%rsp), %ymm1

std

# Legacy SSE equality comparisons (preserve upper 128 bits of destination ymm)
vmovdqu %ymm0, %ymm2
pcmpeqb %xmm1, %xmm2
vmovdqu %ymm0, %ymm3
pcmpeqw 32(%rsp), %xmm3
vmovdqu %ymm0, %ymm4
pcmpeqd %xmm1, %xmm4
vmovdqu %ymm0, %ymm5
pcmpeqq 32(%rsp), %xmm5

# Legacy SSE signed greater-than comparisons (preserve upper 128 bits of destination ymm)
vmovdqu %ymm0, %ymm6
pcmpgtb %xmm1, %xmm6
vmovdqu %ymm0, %ymm7
pcmpgtw 32(%rsp), %xmm7
vmovdqu %ymm0, %ymm8
pcmpgtd %xmm1, %xmm8
vmovdqu %ymm0, %ymm9
pcmpgtq 32(%rsp), %xmm9

# VEX 128-bit equality (zero upper 128 bits) and 256-bit (both reg and unaligned mem)
vmovdqu %ymm0, %ymm10
vpcmpeqb 3(%rsp), %xmm0, %xmm10
vpcmpeqw %ymm1, %ymm0, %ymm11
vpcmpeqd 1(%rsp), %ymm0, %ymm12
vpcmpeqq %ymm1, %ymm0, %ymm13

# VEX 256-bit signed greater-than
vpcmpgtb %ymm1, %ymm0, %ymm14
vpcmpgtw 5(%rsp), %ymm0, %ymm15

# Test vpcmpgtd (B > A) and save all 4 qwords into GPRs before reusing ymm0
vpcmpgtd %ymm0, %ymm1, %ymm0
vmovdqu %ymm0, 64(%rsp)
movq 64(%rsp), %rax
movq 72(%rsp), %rbx
movq 80(%rsp), %rcx
movq 88(%rsp), %rdx

# Test vpcmpgtq in both directions (A > B in ymm0, B > A in ymm1) without clobbering ymm2..ymm15
vmovdqu 0(%rsp), %ymm0
vpcmpgtq 32(%rsp), %ymm0, %ymm0
vpcmpgtq 0(%rsp), %ymm1, %ymm1

addq $0x80, %rsp
