# Undefined flags: cf, pf, af, zf, sf, of

# Test: Signed integer division (`idivb`, `idivw`, `idivl`, `idivq`, unsuffixed `idiv`)
# Covers positive/negative dividends and divisors, truncation toward zero,
# 8-bit AL/AH results with upper-48-bit preservation, 16-bit upper-48-bit preservation,
# 32-bit zero-extension of RAX/RDX, 128-bit RDX:RAX dividends, memory divisors,
# and DF preservation.

# 1. 8-bit idivb: positive / positive, preserving upper 48 bits of RAX and all of RDX
movabsq $0x123456789abc0119, %rax   # AX = 281 (0x0119)
movabsq $0xdeadbeefcafebabe, %rdx
movb $10, %bl
idivb %bl                           # 281 / 10 = 28 (0x1c) rem 1 (0x01) -> AX = 0x011c
movq %rax, %r8
movq %rdx, %r9

# 2. 8-bit idivb: negative / positive, positive / negative, negative / negative, and -128 / 1
movw $-281, %ax                     # AX = -281
movb $10, %cl
idivb %cl                           # -281 / 10 = -28 (0xe4) rem -1 (0xff) -> AX = 0xffe4
movw %ax, %r10w

movw $7, %ax
movb $-2, %bl
idivb %bl                           # 7 / -2 = -3 (0xfd) rem 1 (0x01) -> AX = 0x01fd
shlq $16, %r10
movw %ax, %r10w

movw $-7, %ax
movb $-2, %bl
idivb %bl                           # -7 / -2 = 3 (0x03) rem -1 (0xff) -> AX = 0xff03
shlq $16, %r10
movw %ax, %r10w

movw $-128, %ax                     # boundary: INT8_MIN / 1 = -128 (0x80) rem 0 (0x00)
movb $1, %bl
idivb %bl
shlq $16, %r10
movw %ax, %r10w

# 3. 8-bit idivb with %ah divisor and memory divisor
movw $-127, %ax                     # AX = 0xff81 (-127), AH = -1
idivb %ah                           # -127 / -1 = 127 (0x7f) rem 0 (0x00) -> AX = 0x007f
movw %ax, %r11w

movw $-100, %ax
movb $-9, -1(%rsp)
idivb -1(%rsp)                      # -100 / -9 = 11 (0x0b) rem -1 (0xff) -> AX = 0xff0b
shlq $16, %r11
movw %ax, %r11w

# 4. 16-bit idivw: preserving upper 48 bits of RAX and RDX
movabsq $0x11223344556603e8, %rax   # AX = 1000
movabsq $0x778899aabbcc0000, %rdx   # DX = 0
movw $-30, %cx
idivw %cx                           # 1000 / -30 = -33 (0xffdf) rem 10 (0x000a)
movq %rax, %r12
movq %rdx, %r13

# 16-bit idivw with 32-bit negative DX:AX dividend and memory divisor
movw $0xfffe, %dx
movw $0x7960, %ax                   # DX:AX = -100000
movw $300, -4(%rsp)
idivw -4(%rsp)                      # -100000 / 300 = -333 (0xfeb3) rem -100 (0xff9c)
shlq $16, %r11
movw %ax, %r11w
shlq $16, %r11
movw %dx, %r11w

# 5. 32-bit idivl: zero-extends both RAX and RDX to 64 bits
movabsq $0xffffffff000f4240, %rax   # EAX = 1000000, upper 32 bits set
movabsq $0xffffffff00000000, %rdx   # EDX = 0, upper 32 bits set
movl $7, %ecx
idivl %ecx                          # 1000000 / 7 = 142857 rem 1
movq %rax, %r14
movq %rdx, %r15

# 32-bit idivl with negative EDX:EAX dividend and negative memory divisor
movl $-1000000, %eax
movl $-1, %edx                      # EDX:EAX = -1000000
movl $-7, -8(%rsp)
idivl -8(%rsp)                      # -1000000 / -7 = 142857 rem -1 (0xffffffff)
movq %rax, %rsi
movq %rdx, %rdi

# 6. 64-bit idivq (unsuffixed and suffixed with memory) + DF preservation
movq $-1, %rdx
movabsq $-1000000000000, %rax       # RDX:RAX = -1000000000000
movq $3, %rbx
idiv %rbx                           # -1000000000000 / 3 = -333333333333 rem -1
movq %rax, %rbp
movq %rdx, %rcx

std
movq $1, %rdx
movq $0, %rax                       # RDX:RAX = 2^64
movq $-3, -16(%rsp)
idivq -16(%rsp)                     # 2^64 / -3 = -6148914691236517205 rem 1; DF stays 1
