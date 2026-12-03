# Test: AVX2 variable per-lane shifts (vpsllvd, vpsllvq, vpsrlvd, vpsrlvq, vpsravd)

subq $0x100, %rsp

# Data vector (mix of negative and positive 32-bit and 64-bit lanes)
movq $0x800000017fffffff, %rax
movq %rax, 0(%rsp)
movq $0xf123456712345678, %rbx
movq %rbx, 8(%rsp)
movq $0xffffffff00000001, %rcx
movq %rcx, 16(%rsp)
movq $0x8000000089abcdef, %rdx
movq %rdx, 24(%rsp)
vmovdqu 0(%rsp), %ymm0

# 32-bit per-lane counts (reg): 0, 1, 15, 31, 32, 33, 0x100, 0xffffffff
movq $0x0000000100000000, %rax
movq %rax, 32(%rsp)
movq $0x0000001f0000000f, %rbx
movq %rbx, 40(%rsp)
movq $0x0000002100000020, %rcx
movq %rcx, 48(%rsp)
movq $0xffffffff00000100, %rdx
movq %rdx, 56(%rsp)
vmovdqu 32(%rsp), %ymm1

# Unaligned copy of 32-bit counts at 65(%rsp) (offset 1 mod 32)
vmovdqu %ymm1, 65(%rsp)

# 64-bit per-lane counts (reg): 0, 1, 63, 64
movq $0, %rax
movq %rax, 96(%rsp)
movq $1, %rbx
movq %rbx, 104(%rsp)
movq $63, %rcx
movq %rcx, 112(%rsp)
movq $64, %rdx
movq %rdx, 120(%rsp)
vmovdqu 96(%rsp), %ymm2

# 64-bit per-lane counts (unaligned at 129(%rsp)): 31, 0x100, 0x100000000, 0xffffffffffffffff
movq $31, %rax
movq %rax, 129(%rsp)
movq $0x100, %rbx
movq %rbx, 137(%rsp)
movq $0x100000000, %rcx
movq %rcx, 145(%rsp)
movq $-1, %rdx
movq %rdx, 153(%rsp)

# 256-bit register forms
vpsllvd %ymm1, %ymm0, %ymm3
vpsllvq %ymm2, %ymm0, %ymm4
vpsrlvd %ymm1, %ymm0, %ymm5
vpsrlvq %ymm2, %ymm0, %ymm6
vpsravd %ymm1, %ymm0, %ymm7

# 256-bit unaligned memory forms
vpsllvd 65(%rsp), %ymm0, %ymm8
vpsllvq 129(%rsp), %ymm0, %ymm9
vpsrlvd 65(%rsp), %ymm0, %ymm10
vpsrlvq 129(%rsp), %ymm0, %ymm11
vpsravd 65(%rsp), %ymm0, %ymm12

# 128-bit reg & unaligned mem forms (verify bits [255:128] are zeroed)
vmovdqu %ymm0, %ymm13
vpsllvd %xmm1, %xmm0, %xmm13
vmovdqu %ymm0, %ymm14
vpsrlvq 129(%rsp), %xmm0, %xmm14
vmovdqu %ymm0, %ymm15
vpsravd 65(%rsp), %xmm0, %xmm15

addq $0x100, %rsp
