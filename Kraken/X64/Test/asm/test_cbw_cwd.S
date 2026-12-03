# Test: cbtw/cwtl/cltq and cwtd/cltd/cqto sign-extension conversions.
# Checks positive and negative inputs, upper-bit preservation on 16-bit forms,
# upper-32-bit zero-extension on 32-bit forms, and unchanged flags.

# cbtw: AL -> AX (preserves upper 48 bits of RAX)
movabsq $0x1122334455660080, %rax
cbtw
movq %rax, %r8

movabsq $0xaabbccddeeffff7f, %rax
cbtw
movq %rax, %r9

# cwtl: AX -> EAX (zero-extends upper 32 bits of RAX)
movabsq $0xdeadbeef12348000, %rax
cwtl
movq %rax, %r10

movq $-32769, %rax              # 0xffffffffffff7fff
cwtl
movq %rax, %r11

# cltq: EAX -> RAX
movabsq $0x1234567880000000, %rax
cltq
movq %rax, %r12

movabsq $0xffffffff7fffffff, %rax
cltq
movq %rax, %r13

# cwtd: AX -> DX:AX (preserves upper 48 bits of RDX)
movabsq $0x1122334455660000, %rdx
movq $0x8001, %rax
cwtd
movq %rdx, %r14

movabsq $0xaabbccddeeffffff, %rdx
movq $-32770, %rax              # 0xffffffffffff7ffe
cwtd
movq %rdx, %r15

# cltd: EAX -> EDX:EAX (zero-extends RDX; leaves RAX unchanged)
movabsq $0xdeadbeef12345678, %rdx
movabsq $0x13579bdf80000001, %rax
cltd
movq %rdx, %rbx
movq %rax, %rcx

movq $-1, %rdx
movabsq $0xffffffff7ffffffe, %rax
cltd
movq %rdx, %rsi

# cqto: RAX -> RDX:RAX
movabsq $0x123456789abcdef0, %rdx
movabsq $0x8000000000000000, %rax
cqto
movq %rdx, %rdi

movq $-1, %rdx
movabsq $0x7fffffffffffffff, %rax
cqto
movq %rdx, %rbp

# Verify none of the six forms modify status flags or DF.
std
movb $0x88, %al
addb $0x88, %al                 # CF=1, AF=1, OF=1, PF=0, ZF=0, SF=0, DF=1
movb $0xff, %al
cbtw
cwtl
cltq
cwtd
cltd
cqto
