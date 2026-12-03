# Test: vextracti128, vextractf128, vinserti128, vinsertf128 (reg & unaligned mem, imm8[0] only).

subq $0x60, %rsp

movq $0x0123456789abcdef, %rax
movq %rax, 0(%rsp)
movq $0xfedcba9876543210, %rax
movq %rax, 8(%rsp)
movq $0xaabbccddeeff0011, %rax
movq %rax, 16(%rsp)
movq $0x2233445566778899, %rax
movq %rax, 24(%rsp)
movq $0xdeadbeefcafebabe, %rax
movq %rax, 37(%rsp)
movq $0x13579bdf2468ace0, %rax
movq %rax, 45(%rsp)

vmovdqu 0(%rsp), %ymm0
vmovdqu 37(%rsp), %xmm1

# vextracti128 / vextractf128 to register (zeroes upper bits; imm[7:1] ignored)
vmovdqu %ymm0, %ymm2
vextracti128 $0, %ymm0, %xmm2
vmovdqu %ymm0, %ymm3
vextracti128 $1, %ymm0, %xmm3
vextractf128 $0xfe, %ymm0, %xmm4
vextractf128 $0xff, %ymm0, %xmm5

# Aliasing dst == src
vmovdqu %ymm0, %ymm6
vextracti128 $1, %ymm6, %xmm6

# vextracti128 / vextractf128 to unaligned memory (16 bytes)
vextracti128 $1, %ymm0, 53(%rsp)
movq 53(%rsp), %rbx
movq 61(%rsp), %rcx
vextractf128 $0, %ymm0, 71(%rsp)
movq 71(%rsp), %rdx
movq 79(%rsp), %rsi

# vinserti128 / vinsertf128 from register and unaligned memory
vinserti128 $0, %xmm1, %ymm0, %ymm7
vinserti128 $1, %xmm1, %ymm0, %ymm8
vinsertf128 $0xfe, 37(%rsp), %ymm0, %ymm9
vinsertf128 $0xff, 37(%rsp), %ymm0, %ymm10

# Aliasing dst == src1
vmovdqu %ymm0, %ymm11
vinserti128 $1, 37(%rsp), %ymm11, %ymm11

addq $0x60, %rsp
