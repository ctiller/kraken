# Test: clc, stc, and cmc modify only CF and leave other flags untouched.

stc
setc %r8b
cmc
setc %r9b
cmc
setc %r10b
clc
setc %r11b
clc
setc %r12b

# Verify other flags (SF, OF, AF, PF, DF) are preserved across stc/cmc/clc.
std
movabsq $0x7fffffffffffffff, %rax
addq $1, %rax           # OF = 1, SF = 1, AF = 1, PF = 1, ZF = 0, CF = 0
stc
setc %r13b
cmc
setc %r14b
clc
setc %r15b
