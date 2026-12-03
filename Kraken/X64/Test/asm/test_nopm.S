# Test: multi-byte NOPs (nopw, nopl, nopq) preserve registers, upper 32 bits, and flags,
# and do not fault on unmapped or non-canonical memory operands.

movabsq $0xdeadbeef12345678, %rax
movq $0, %rbx
movabsq $0x123456789abcdef0, %rcx
movq $1, %r8
subq $2, %r8

# Register operands (nopl %eax must not zero-extend %rax)
nopw %ax
nopl %eax
nopq %rax

# Mapped stack memory operands
nopw -16(%rsp)
nopl -16(%rsp)
nopq -16(%rsp)
nopl 0(%rsp)
nopw 0(%rsp,%rbx,1)

# Unmapped (0) and 32-bit addressing memory operands
nopw (%rbx)
nopl (%ebx)
nopq 8(%rbx)

# Non-canonical memory operands
nopw (%rcx)
nopl (%rcx)
nopq (%rcx)
