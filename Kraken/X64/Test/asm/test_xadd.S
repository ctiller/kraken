# Test xadd across widths, register aliasing, memory-address aliasing, and flags.

subq $64, %rsp

# 64-bit register xadd
movq $0x1000, %rax
movq $0x2000, %rbx
xaddq %rax, %rbx

# 32-bit register xadd (zero-extends both src and dst from nonzero upper 32 bits)
movabsq $0xAAAAAAAA80000000, %rcx
movabsq $0xBBBBBBBB80000000, %rdx
xaddl %ecx, %edx

# 32-bit memory xadd (zero-extends src from nonzero upper 32 bits)
movl $0x11223344, 16(%rsp)
movabsq $0xCCCCCCCC00000001, %rbp
xaddl %ebp, 16(%rsp)

# 16-bit register xadd (preserves upper 48 bits)
movabsq $0x1234567800000001, %rsi
movabsq $0x8765432100000002, %rdi
xaddw %si, %di

# 8-bit register xadd (low bytes, preserves upper 56 bits)
movq $0x100, %r8
movq $0x200, %r9
movb $0x7F, %r8b
movb $0x01, %r9b
xaddb %r8b, %r9b

# 8-bit high-byte xadd (%ah/%al aliasing and same-register %ah/%ah)
movq $0x1234, %r10
movq %r10, %rax
xaddb %ah, %al
movq %rax, %r10
movq $0x1234, %rax
xaddb %ah, %ah
movq %rax, %r11

# Same-register xadd (src == dst): sum wins (%r12 = 6)
movq $3, %r12
xaddq %r12, %r12

# Memory xadd where src is the address base: store must use the original address
movq $7, 24(%rsp)
leaq 24(%rsp), %r13
xaddq %r13, (%r13)
movq 24(%rsp), %r14
leaq 24(%rsp), %r15
subq %r15, %r14

# Read back 32-bit memory xadd result (also replaces stack pointer in %r15)
movl 16(%rsp), %r15d
addq $64, %rsp

# Final xadd tests all status flags (CF=0, OF=1, SF=1, ZF=0, AF=1, PF=0)
movb $0x7F, %al
movb $0x01, %bl
xaddb %al, %bl
