# Test: legacy SSE2 movd/movq preserve upper YMM bits, zero-extend to 128b, and allow unaligned memory

subq $0x60, %rsp
# Stack is initialized to 0xff, so these loads set all 256 bits of ymm0..ymm5 to 1s.
vmovdqu (%rsp), %ymm0
vmovdqu (%rsp), %ymm1
vmovdqu (%rsp), %ymm2
vmovdqu (%rsp), %ymm3
vmovdqu (%rsp), %ymm4
vmovdqu (%rsp), %ymm5

# Prepare test data on stack (at unaligned offsets) and in GPRs.
movabsq $0x1122334455667788, %rax
movabsq $0x89abcdef01234567, %rbx
movq %rax, 3(%rsp)
movq %rbx, 11(%rsp)

# Set flags including DF to verify movd/movq leave all flags unchanged.
std
movq $-1, %rcx
addq $2, %rcx

# Legacy movd/movq loads into XMM: zero [127:32]/[127:64], preserve [255:128].
movd %eax, %xmm0
movd 3(%rsp), %xmm1
movq %rbx, %xmm2
movq 11(%rsp), %xmm3
movq %xmm2, %xmm4
movq %xmm5, %xmm5

# Legacy movd/movq stores to GPR (32-bit zero-extends) and unaligned memory.
movq $-1, %r8
movq $-1, %r9
movd %xmm0, %r8d
movq %xmm3, %r9

# Fill target region with 0xaa sentinel to verify exact 4-byte / 8-byte writes.
movabsq $0xaaaaaaaaaaaaaaaa, %rdx
movq %rdx, 32(%rsp)
movq %rdx, 40(%rsp)
movq %rdx, 48(%rsp)
movd %xmm1, 33(%rsp)
movq %xmm2, 41(%rsp)
movq 32(%rsp), %r10
movq 40(%rsp), %r11
movq 48(%rsp), %r12

cld
addq $0x60, %rsp
