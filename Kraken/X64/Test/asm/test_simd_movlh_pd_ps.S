# Test: movlps/movhps/movlpd/movhpd and VEX forms (8-byte unaligned loads/stores, half & upper preservation)

subq $0x80, %rsp
# Initialize ymm0..ymm7 to distinct 256-bit patterns with non-zero upper lanes [255:128].
movabsq $0x0102030405060708, %rax
movabsq $0x1112131415161718, %rbx
movabsq $0x2122232425262728, %rcx
movabsq $0x3132333435363738, %rdx
movq %rax, 0(%rsp)
movq %rbx, 8(%rsp)
movq %rcx, 16(%rsp)
movq %rdx, 24(%rsp)
vmovdqu 0(%rsp), %ymm0
vmovdqu 0(%rsp), %ymm1
vmovdqu 0(%rsp), %ymm2
vmovdqu 0(%rsp), %ymm3
vmovdqu 0(%rsp), %ymm4
vmovdqu 0(%rsp), %ymm5
vmovdqu 0(%rsp), %ymm6
vmovdqu 0(%rsp), %ymm7
vmovdqu 0(%rsp), %ymm8

# Source 64-bit values placed at unaligned stack addresses.
movabsq $0xdeadbeefcafebabe, %rsi
movabsq $0xfeedface12345678, %rdi
movq %rsi, 33(%rsp)
movq %rdi, 43(%rsp)

# Legacy loads: update targeted 64-bit half, preserve other half and [255:128].
movlps 33(%rsp), %xmm0
movhps 43(%rsp), %xmm1
movlpd 33(%rsp), %xmm2
movhpd 43(%rsp), %xmm3

# VEX 3-operand loads: merge with src1's other half and zero [255:128].
vmovlps 33(%rsp), %xmm8, %xmm4
vmovhps 43(%rsp), %xmm8, %xmm5
vmovlpd 33(%rsp), %xmm8, %xmm6
vmovhpd 43(%rsp), %xmm7, %xmm7

# Legacy and VEX stores to unaligned stack addresses; check surrounding sentinel bytes.
movabsq $0x5555555555555555, %r8
movq %r8, 64(%rsp)
movq %r8, 72(%rsp)
movq %r8, 80(%rsp)
movq %r8, 88(%rsp)
movq %r8, 96(%rsp)
movq %r8, 104(%rsp)

movlps %xmm0, 65(%rsp)
movhps %xmm1, 75(%rsp)
movlpd %xmm2, 85(%rsp)
movhpd %xmm3, 95(%rsp)
movq 64(%rsp), %r9
movq 72(%rsp), %r10
movq 80(%rsp), %r11
movq 88(%rsp), %rbp
movq 96(%rsp), %r12

vmovlps %xmm4, 65(%rsp)
vmovhps %xmm5, 75(%rsp)
vmovlpd %xmm6, 85(%rsp)
vmovhpd %xmm7, 95(%rsp)
movq 64(%rsp), %r13
movq 72(%rsp), %r14
movq 80(%rsp), %rsi
movq 88(%rsp), %r15
movq 96(%rsp), %rdi

addq $0x80, %rsp
