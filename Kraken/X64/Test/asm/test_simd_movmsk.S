# Test: pmovmskb, movmskps, movmskpd and VEX 128/256-bit forms (zero-extension, bit 31)

subq $0x40, %rsp
# Craft 32 bytes with varied MSBs, including byte 31 = 0x80 (bit 31 set in 256-bit vpmovmskb).
movabsq $0x807f00ff7f80ff00, %rax
movabsq $0xff00807f807f0081, %rbx
movabsq $0x7f807f8000ff00ff, %rcx
movabsq $0x800000007fffffff, %rdx
movq %rax, 0(%rsp)
movq %rbx, 8(%rsp)
movq %rcx, 16(%rsp)
movq %rdx, 24(%rsp)

vmovdqu 0(%rsp), %xmm0
vmovdqu 0(%rsp), %ymm1

# Pre-fill GPRs with all-1s to verify full 64-bit zero-extension for both r32 and r64.
movq $-1, %rax
movq $-1, %rbx
movq $-1, %rcx
movq $-1, %rdx
movq $-1, %rsi
movq $-1, %rdi
movq $-1, %rbp
movq $-1, %r8
movq $-1, %r9
movq $-1, %r10
movq $-1, %r11
movq $-1, %r12
movq $-1, %r13
movq $-1, %r14
movq $-1, %r15

pmovmskb %xmm0, %eax
pmovmskbq %xmm0, %rbx
vpmovmskb %xmm0, %ecx
vpmovmskb %ymm1, %rdx
vpmovmskbl %ymm1, %esi
movmskps %xmm0, %edi
movmskpsq %xmm0, %rbp
vmovmskps %xmm0, %r8d
vmovmskps %ymm1, %r9
vmovmskpsl %ymm1, %r10d
movmskpd %xmm0, %r11d
movmskpdq %xmm0, %r12
vmovmskpd %xmm0, %r13d
vmovmskpd %ymm1, %r14
vmovmskpdq %ymm1, %r15

addq $0x40, %rsp
