# Test: lahf and sahf transfer SF:ZF:0:AF:0:PF:1:CF via %ah without clobbering
# %al, upper 48 bits of %rax, OF, or DF.

# 1. lahf preserves %al and upper 48 bits of %rax.
movabsq $0x11223344556677aa, %rax
stc
lahf
movq %rax, %r8

# 2. sahf with 0xff loads SF/ZF/AF/PF/CF=1; lahf reads back 0xd7 (bit 1=1, bits 3,5=0).
movb $0xff, %ah
sahf
movb $0x00, %ah
lahf
movzbl %ah, %ebx

# 3. sahf with 0x00 clears SF/ZF/AF/PF/CF; lahf reads back 0x02 (bit 1=1, bits 3,5=0).
movb $0x00, %ah
sahf
movb $0xff, %ah
lahf
movzbl %ah, %edx

# 4. Asymmetric bit patterns verify each individual flag bit position.
movb $0x55, %ah
sahf
movb $0x00, %ah
lahf
movzbl %ah, %esi

movb $0xaa, %ah
sahf
movb $0x00, %ah
lahf
movzbl %ah, %edi

# 5. sahf preserves OF=1 and DF=1 when clearing low status flags.
std
movabsq $0x7fffffffffffffff, %rcx
addq $1, %rcx           # OF = 1, SF = 1, AF = 1, PF = 1, ZF = 0, CF = 0
lahf
movzbl %ah, %ebp
movb $0x00, %ah
sahf
seto %r14b

# 6. sahf preserves OF=0 and DF=1 when setting low status flags.
addq $0, %rcx           # OF = 0
movb $0xff, %ah
sahf
seto %r15b
