# Test: prefetch hints do not fault on unmapped or non-canonical addresses and leave state unchanged.

subq $0x40, %rsp
movabsq $0x0123456789abcdef, %rax
movq %rax, 0(%rsp)
movq %rax, 8(%rsp)

# Valid mapped addresses (with displacement, index, scale)
movq $2, %rdx
prefetcht0 (%rsp)
prefetcht1 8(%rsp)
prefetcht2 (%rsp,%rdx,4)
prefetchnta -16(%rsp)
prefetchw 16(%rsp)

addq $0x40, %rsp

# Set flags deterministically; prefetches below must leave them unchanged
movq $1, %r8
subq $2, %r8

# Unmapped canonical address (0) with 64-bit and 32-bit addressing
movq $0, %rbx
prefetcht0 (%rbx)
prefetcht1 8(%rbx)
prefetcht2 (%ebx)
prefetchnta (%rbx,%rdx,8)
prefetchw (%rbx)

# Non-canonical address
movabsq $0x123456789abcdef0, %rcx
prefetcht0 (%rcx)
prefetcht1 (%rcx)
prefetcht2 (%rcx)
prefetchnta (%rcx)
prefetchw (%rcx)
