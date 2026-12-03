# Test: vzeroall clears all bits of ymm0..ymm15

subq $0x40, %rsp
movq $0x1122334455667788, %rax
movq %rax, 0(%rsp)
vmovdqu 32(%rsp), %ymm0
vmovdqu 0(%rsp), %ymm1
vmovdqu 32(%rsp), %ymm7
vmovdqu 0(%rsp), %ymm8
vmovdqu 32(%rsp), %ymm15

# Set flags before vzeroall to verify flags are unaffected
movq $1, %rax
cmpq $2, %rax

vzeroall
