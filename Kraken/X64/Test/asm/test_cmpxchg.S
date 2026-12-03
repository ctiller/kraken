# Test cmpxchg across widths, register/memory match & mismatch, address aliasing, and flags.

subq $64, %rsp

# 64-bit register match: dst := src, ZF := 1
movq $0x1234, %rax
movq $0x1234, %rbx
movq $0x5678, %rcx
cmpxchgq %rcx, %rbx
sete %r8b

# 64-bit register mismatch: rax := dst, ZF := 0
movq $0x1111, %rax
movq $0x2222, %rbx
movq $0x3333, %rcx
cmpxchgq %rcx, %rbx
sete %r9b

# 32-bit register match with nonzero upper 32 bits: dst zero-extended, rax untouched
movabsq $0xAAAAAAAA22222222, %rax
movabsq $0xBBBBBBBB22222222, %rdx
movabsq $0xCCCCCCCC33333333, %rcx
cmpxchgl %ecx, %edx
movq %rax, %r10
movq %rdx, %r11

# 32-bit register mismatch: eax := dst (zero-extended into rax); upper 32 bits of dst are 0
movabsq $0xAAAAAAAA11111111, %rax
movl $0x44445555, %edx
movl $0x66667777, %ecx
cmpxchgl %ecx, %edx
movq %rax, %r12

# 16-bit register match (preserves upper 48 bits)
movabsq $0x1000000000000010, %rax
movabsq $0x2000000000000010, %rsi
movabsq $0x3000000000000020, %rcx
cmpxchgw %cx, %si

# 8-bit register match & high-byte mismatch (%ah vs %al)
movq $0x4242, %rax
movb $0x99, %cl
cmpxchgb %cl, %ah
movq %rax, %rdi
movq $0x5511, %rax
cmpxchgb %cl, %ah
movq %rax, %rbp

# Memory destinations: byte, word, dword, qword match and mismatch
movb $0x55, 8(%rsp)
movb $0x11, %al
movb $0x99, %cl
cmpxchgb %cl, 8(%rsp)
movb %al, %r13b
cmpxchgb %cl, 8(%rsp)

movw $0x2233, 10(%rsp)
movw $0x4455, %ax
movw $0x6677, %cx
cmpxchgw %cx, 10(%rsp)
cmpxchgw %cx, 10(%rsp)

movl $0x12345678, 12(%rsp)
movabsq $0xAAAAAAAA87654321, %rax
movl $0xDEADBEEF, %ecx
cmpxchgl %ecx, 12(%rsp)
movq %rax, %r14

# Failing memory cmpxchg where accumulator is the address base: writeback must use original %rax
movq $5, 16(%rsp)
leaq 16(%rsp), %rax
movq $9, %rcx
cmpxchgq %rcx, (%rax)
movq 16(%rsp), %r15

addq $64, %rsp

# Final cmpxchg tests flag direction (acc - dst = 0x80 - 1 = 0x7f: OF=1, SF=0, CF=0, AF=1, PF=0, ZF=0)
movb $0x80, %al
movb $0x01, %bl
movb $0x99, %cl
cmpxchgb %cl, %bl
