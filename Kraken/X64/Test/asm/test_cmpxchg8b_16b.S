# Test cmpxchg8b and cmpxchg16b: match, mismatch, unaligned 8b, address aliasing, and flag preservation.

subq $64, %rsp

# --- cmpxchg8b match (upper 32 bits of rax/rdx stay unchanged) ---
movabsq $0xAAAAAAAA55667788, %rax
movabsq $0xBBBBBBBB11223344, %rdx
movl $0xEEFF0011, %ebx
movl $0xAABBCCDD, %ecx
movl %eax, 16(%rsp)
movl %edx, 20(%rsp)
cmpxchg8b 16(%rsp)
sete %r8b
movq %rax, %r9
movq %rdx, %r10
movq 16(%rsp), %r11

# --- cmpxchg8b mismatch (eax/edx loaded from memory and zero-extended to rax/rdx) ---
movabsq $0xCCCCCCCC88888888, %rax
movabsq $0xDDDDDDDD99999999, %rdx
cmpxchg8b 16(%rsp)
sete %r12b
movq %rax, %r13
movq %rdx, %r14

# --- cmpxchg8b unaligned address (17(%rsp)), mismatch with %rax as address base ---
movq $0x0102030405060708, %rsi
movq %rsi, 17(%rsp)
leaq 17(%rsp), %rax
movl $0x11111111, %edx
movl $0x22222222, %ebx
movl $0x33333333, %ecx
cmpxchg8b (%rax)
movq %rax, %r15
movq %rdx, %rbp

# --- cmpxchg16b match (16(%rsp) is 16-byte aligned) ---
movabsq $0x0123456789ABCDEF, %rax
movabsq $0x0FEDCBA987654321, %rdx
movabsq $0xAAAAAAAAAAAAAAAA, %rbx
movabsq $0xBBBBBBBBBBBBBBBB, %rcx
movq %rax, 16(%rsp)
movq %rdx, 24(%rsp)
cmpxchg16b 16(%rsp)
movq 16(%rsp), %rsi
movq 24(%rsp), %rdi

# --- cmpxchg16b mismatch where %rax is the address base ---
leaq 16(%rsp), %rax
movq $0x2222222222222222, %rdx
cmpxchg16b (%rax)

# --- cmpxchg16b mismatch where %rdx is the address base ---
movq $0x1111111111111111, %rax
leaq 16(%rsp), %rdx
cmpxchg16b (%rdx)

# --- cmpxchg16b flag preservation: set CF, SF, AF, OF, DF and clear ZF, then match sets only ZF ---
std
movb $0x70, %al
subb $0x81, %al
movabsq $0xAAAAAAAAAAAAAAAA, %rax
movabsq $0xBBBBBBBBBBBBBBBB, %rdx
movabsq $0x123456789ABCDEF0, %rbx
movabsq $0x0FEDCBA987654321, %rcx
cmpxchg16b 16(%rsp)

# Leave DF and status flags intact for hardware comparison (adjust rsp via lea so flags stay untouched)
leaq 64(%rsp), %rsp
