# Test: vzeroall zeroes zmm0..zmm15 completely and leaves zmm16..zmm31 untouched
# Requires: avx512f

subq $0x80, %rsp
movq $0x1122334455667788, %rax
movq %rax, 0(%rsp)
movq $0x99aabbccddeeff00, %rbx
movq %rbx, 56(%rsp)

vmovdqu32 0(%rsp), %zmm0
vmovdqu32 0(%rsp), %zmm15
vmovdqu32 0(%rsp), %zmm16
vmovdqu32 0(%rsp), %zmm31

vzeroall

addq $0x80, %rsp
