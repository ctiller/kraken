# Test: SSE2/AVX2 immediate-count packed shifts (psllw/q, psrlw/q, psraw/d, pslldq/psrldq and VEX forms)

subq $0x100, %rsp

movq $0x80017fff0123fedc, %rax
movq %rax, 0(%rsp)
movq $0xf0e1d2c3b4a59687, %rbx
movq %rbx, 8(%rsp)
movq $0x7fffffff80000001, %rcx
movq %rcx, 16(%rsp)
movq $0x0001ffff12345678, %rdx
movq %rdx, 24(%rsp)

vmovdqu 0(%rsp), %ymm0

# Legacy SSE2 imm8 shifts preserve bits [255:128]
vmovdqu %ymm0, %ymm1
psllw $3, %xmm1
vmovdqu %ymm0, %ymm2
psllq $17, %xmm2
vmovdqu %ymm0, %ymm3
psrlw $15, %xmm3
vmovdqu %ymm0, %ymm4
psrlq $64, %xmm4
vmovdqu %ymm0, %ymm5
psraw $16, %xmm5
vmovdqu %ymm0, %ymm6
psrad $32, %xmm6
vmovdqu %ymm0, %ymm7
pslldq $5, %xmm7
vmovdqu %ymm0, %ymm8
psrldq $15, %xmm8

# Boundary/zero counts for legacy SSE2 imm8
vmovdqu %ymm0, %ymm9
psllw $0, %xmm9
psraw $4, %xmm9
psrad $5, %xmm9
psrlq $0, %xmm9
vmovdqu %ymm0, %ymm15
pslldq $16, %xmm15
paddd %xmm15, %xmm9
vmovdqu %ymm0, %ymm15
psrldq $255, %xmm15
paddd %xmm15, %xmm9

# VEX 256-bit imm8 shifts (normal, zero, boundary, and >= width)
vpsllw $3, %ymm0, %ymm10
vpsllw $0, %ymm0, %ymm15
vpaddd %ymm15, %ymm10, %ymm10
vpsllw $16, %ymm0, %ymm15
vpaddd %ymm15, %ymm10, %ymm10
vpsllq $13, %ymm0, %ymm15
vpaddd %ymm15, %ymm10, %ymm10
vpsllq $64, %ymm0, %ymm15
vpaddd %ymm15, %ymm10, %ymm10

vpsrlw $5, %ymm0, %ymm11
vpsrlw $200, %ymm0, %ymm15
vpaddd %ymm15, %ymm11, %ymm11
vpsrlq $1, %ymm0, %ymm15
vpaddd %ymm15, %ymm11, %ymm11
vpsrlq $255, %ymm0, %ymm15
vpaddd %ymm15, %ymm11, %ymm11

vpsraw $4, %ymm0, %ymm12
vpsraw $16, %ymm0, %ymm15
vpaddd %ymm15, %ymm12, %ymm12
vpsrad $7, %ymm0, %ymm15
vpaddd %ymm15, %ymm12, %ymm12
vpsrad $32, %ymm0, %ymm15
vpaddd %ymm15, %ymm12, %ymm12

# VEX 256-bit byte shifts operate independently on each 128-bit lane
vpslldq $3, %ymm0, %ymm13
vpslldq $16, %ymm0, %ymm15
vpaddd %ymm15, %ymm13, %ymm13

vpsrldq $1, %ymm0, %ymm14
vpsrldq $255, %ymm0, %ymm15
vpaddd %ymm15, %ymm14, %ymm14

# VEX 128-bit imm8 shift zeroes bits [255:128]
vmovdqu %ymm0, %ymm15
vpsllw $2, %xmm0, %xmm15

addq $0x100, %rsp
