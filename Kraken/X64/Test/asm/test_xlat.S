# Test: xlat / xlatb table lookup at indices 0, 5, 128, 255 preserving upper rax and flags

subq $256, %rsp
movq %rsp, %rbx

movb $0x42, 0(%rbx)
movb $0x99, 5(%rbx)
movb $0xab, 128(%rbx)
movb $0x17, 255(%rbx)

# Set nonzero flags beforehand to verify xlatb leaves flags unchanged.
movq $0, %rcx
subq $1, %rcx

# Index 5 -> 0x99, upper 56 bits of rax preserved
movabsq $0x123456789abcde05, %rax
xlatb
movq %rax, %r8

# Index 0 -> 0x42 via `xlat (%rbx)`
movb $0, %al
xlat (%rbx)
movq %rax, %r9

# Index 128 (0x80) -> 0xab via `xlat` (must zero-extend al, not sign-extend)
movb $128, %al
xlat
movq %rax, %r10

# Index 255 (0xff) -> 0x17 via `xlatb (%rbx)` (flags from subq $1, %rcx must survive)
movb $255, %al
xlatb (%rbx)
movq %rax, %r11

# Clean up stack without modifying flags so final flags verify xlatb preserved them.
leaq 256(%rsp), %rsp
movq $0, %rbx
