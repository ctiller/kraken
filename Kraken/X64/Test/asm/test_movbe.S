# Test movbe (byte-swapping move) instructions
# Tests: 16/32/64-bit loads and stores, upper-bit preservation (16-bit),
# zero-extension (32-bit), unaligned memory, base-register aliasing,
# and flags preservation.

# Seed status flags (CF=1, AF=1, SF=1, PF=1) and verify movbe leaves them unchanged
movq $0, %r15
subq $1, %r15

# ----- 64-bit movbeq store & load -----
movq $0x0102030405060708, %rax
movbeq %rax, -8(%rsp)
movq -8(%rsp), %rbx               # rbx = 0x0807060504030201
movbeq -8(%rsp), %rcx             # rcx = 0x0102030405060708

# ----- 32-bit movbel load (zero-extends to 64 bits) & store -----
movq $0xDEADBEEF11223344, %rdx
movl $0x12345680, -16(%rsp)
movbel -16(%rsp), %edx            # rdx = 0x0000000080563412 (MSB=1, zero-extended not sign-extended)
movl $0xAABBCCDD, %esi
movbel %esi, -24(%rsp)
movl -24(%rsp), %edi              # rdi = 0x00000000DDCCBBAA

# ----- 16-bit movbew load (preserves upper 48 bits) & store -----
movq $0x1122334455667788, %r8
movw $0xABCD, -32(%rsp)
movbew -32(%rsp), %r8w            # r8 = 0x112233445566CDAB
movw $0x1357, %r9w
movbew %r9w, -40(%rsp)
movw -40(%rsp), %r10w             # r10 = 0x0000000000005713

# ----- Base register aliasing (dst reg is also address base) -----
leaq -8(%rsp), %r11
movbeq (%r11), %r11               # r11 = 0x0102030405060708

# ----- Unaligned memory access & unsuffixed movbe -----
movq $0x1020304050607080, %r12
movbe %r12, -53(%rsp)
movbe -53(%rsp), %r13             # r13 = 0x1020304050607080
movq -53(%rsp), %r14              # r14 = 0x8070605040302010
