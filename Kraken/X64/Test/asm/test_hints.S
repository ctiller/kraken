# Test: fences and execution hints leave registers and flags unchanged.

std
movq $1, %rax
subq $2, %rax
movabsq $0x0123456789abcdef, %rbx

pause
lfence
mfence
sfence
endbr64
