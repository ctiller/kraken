# Test: pclmulqdq and 128-bit vpclmulqdq compute 64x64 carry-less products
# Requires: pclmulqdq

# Stack is 16-byte aligned.
subq $0x60, %rsp
movq $0x0123456789abcdef, %rax
movq %rax, 0(%rsp)
movq $0xfedcba9876543210, %rax
movq %rax, 8(%rsp)
movq $0x8000000000000001, %rax
movq %rax, 16(%rsp)
movq $0xffffffffffffffff, %rax
movq %rax, 24(%rsp)
movq $0xdeadbeefcafebabe, %rax
movq %rax, 32(%rsp)
movq $0x13579bdf2468ace0, %rax
movq %rax, 40(%rsp)
movq $0x0000000000000000, %rax
movq %rax, 48(%rsp)
movq $0x0000000000000001, %rax
movq %rax, 56(%rsp)

movdqa 0(%rsp), %xmm0
movdqa 16(%rsp), %xmm1

# Legacy pclmulqdq: all four qword selector pairs (reg-reg)
movdqa %xmm0, %xmm2
pclmulqdq $0x00, %xmm1, %xmm2
movdqa %xmm0, %xmm3
pclmulqdq $0x01, %xmm1, %xmm3
movdqa %xmm0, %xmm4
pclmulqdq $0x10, %xmm1, %xmm4
movdqa %xmm0, %xmm5
pclmulqdq $0x11, %xmm1, %xmm5

# Ignored immediate bits (bits 7:5 and 3:1) and negative immediate
movdqa %xmm0, %xmm6
pclmulqdq $0xee, %xmm1, %xmm6
movdqa %xmm0, %xmm7
pclmulqdq $0xff, 16(%rsp), %xmm7
movdqa %xmm0, %xmm8
pclmulqdq $-1, 48(%rsp), %xmm8

# Upper-bit preservation (legacy pclmulqdq) vs zeroing (128-bit vpclmulqdq)
vmovdqu 0(%rsp), %ymm9
pclmulqdq $0x01, %xmm1, %xmm9
vmovdqu 0(%rsp), %ymm10
vpclmulqdq $0x01, %xmm1, %xmm10, %xmm10

# 128-bit vpclmulqdq: all selector pairs, ignored bits, and unaligned memory
vpclmulqdq $0x00, %xmm1, %xmm0, %xmm11
vpclmulqdq $0x10, %xmm1, %xmm0, %xmm12
vpclmulqdq $0xee, 4(%rsp), %xmm0, %xmm13

# Flags are preserved by both pclmulqdq and vpclmulqdq
movdqa %xmm0, %xmm14
movq $-1, %rax
addq $1, %rax
pclmulqdq $0x11, %xmm1, %xmm14
vpclmulqdq $0xef, 4(%rsp), %xmm1, %xmm15

leaq 0x60(%rsp), %rsp
