# Test: SSE2/AVX2 register/memory-count packed shifts (low 64 bits of 128-bit count; bits 127:64 ignored)

subq $0x100, %rsp

# Data vector
movq $0x80017fff0123fedc, %rax
movq %rax, 0(%rsp)
movq $0xf0e1d2c3b4a59687, %rbx
movq %rbx, 8(%rsp)
movq $0x7fffffff80000001, %rcx
movq %rcx, 16(%rsp)
movq $0x0001ffff12345678, %rdx
movq %rdx, 24(%rsp)
vmovdqu 0(%rsp), %ymm0

# Count 1 (16-byte aligned): count = 3, bits [127:64] = all ones (must be ignored)
movq $3, %rax
movq $-1, %rbx
movq %rax, 32(%rsp)
movq %rbx, 40(%rsp)
vmovdqu 32(%rsp), %xmm1

# Count 2 (16-byte aligned): count = 0x100 (256; low 8 bits are 0, must NOT be masked to 8 bits)
movq $0x100, %rax
movq $0, %rbx
movq %rax, 48(%rsp)
movq %rbx, 56(%rsp)
vmovdqu 48(%rsp), %xmm2

# Count 3 (16-byte aligned): count = 0x100000000 (bit 32 set; low 32 bits are 0, must NOT be masked to 32 bits)
movq $0x100000000, %rax
movq $0, %rbx
movq %rax, 64(%rsp)
movq %rbx, 72(%rsp)
vmovdqu 64(%rsp), %xmm3

# Count 4 (16-byte aligned): count = 0, nonzero bits [127:64]
movq $0, %rax
movq $0xdeadbeefcafebabe, %rbx
movq %rax, 80(%rsp)
movq %rbx, 88(%rsp)

# Count 5 (UNALIGNED offset 97): count = 5, nonzero bits [127:64] (for VEX m128)
movq $5, %rax
movq $0x123456789abcdef0, %rbx
movq %rax, 97(%rsp)
movq %rbx, 105(%rsp)

# Legacy SSE2 reg & aligned m128 count shifts (preserve bits [255:128])
vmovdqu %ymm0, %ymm4
psllw %xmm1, %xmm4
vmovdqu %ymm0, %ymm5
pslld 32(%rsp), %xmm5
vmovdqu %ymm0, %ymm6
psllq %xmm2, %xmm6
vmovdqu %ymm0, %ymm7
psrlw 80(%rsp), %xmm7
vmovdqu %ymm0, %ymm8
psrld %xmm3, %xmm8
vmovdqu %ymm0, %ymm9
psrlq 32(%rsp), %xmm9
vmovdqu %ymm0, %ymm10
psraw %xmm2, %xmm10
vmovdqu %ymm0, %ymm11
psrad 64(%rsp), %xmm11

# VEX 256-bit reg & unaligned m128 count shifts
vpsllw %xmm1, %ymm0, %ymm12
vpslld 97(%rsp), %ymm0, %ymm15
vpaddd %ymm15, %ymm12, %ymm12
vpsllq %xmm2, %ymm0, %ymm15
vpaddd %ymm15, %ymm12, %ymm12
vpsrlw 80(%rsp), %ymm0, %ymm15
vpaddd %ymm15, %ymm12, %ymm12

vpsrld %xmm1, %ymm0, %ymm13
vpsrld 97(%rsp), %ymm0, %ymm15
vpaddd %ymm15, %ymm13, %ymm13
vpsrlq %xmm3, %ymm0, %ymm15
vpaddd %ymm15, %ymm13, %ymm13

vpsraw 97(%rsp), %ymm0, %ymm14
vpsraw %xmm2, %ymm0, %ymm15
vpaddd %ymm15, %ymm14, %ymm14
vpsrad %xmm1, %ymm0, %ymm15
vpaddd %ymm15, %ymm14, %ymm14
vpsrad 64(%rsp), %ymm0, %ymm15
vpaddd %ymm15, %ymm14, %ymm14

# VEX 128-bit reg/mem count zeroes bits [255:128] + self-aliasing
vmovdqu %ymm0, %ymm15
vpsrld 97(%rsp), %xmm0, %xmm15

addq $0x100, %rsp
