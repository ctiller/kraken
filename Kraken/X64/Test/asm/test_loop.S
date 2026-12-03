# Test: loop, loope/loopz, loopne/loopnz (64-bit and addr32) preserve flags

# 1. Plain loop counting down from 5 to 0, preserving flags (CF=1, SF=1, AF=1 from sub)
movq $0, %rax
subq $1, %rax
movq $5, %rcx
movq $0, %r8
.Lloop_plain:
  leaq 1(%r8), %r8
  loop .Lloop_plain
# Save flags via setcc after loop (must still reflect 0 - 1: CF=1, SF=1, ZF=0, OF=0)
setc %r9b
sets %al
shlq $8, %rax
orq %rax, %r9

# 2. loope / loopz: ZF=1 every iteration -> full 4 iterations, rcx=0
movq $4, %rcx
movq $0, %r10
.Lloope_full:
  addq $1, %r10
  cmpq %r10, %r10
  loope .Lloope_full

# 3. loopz: ZF becomes 0 on 2nd iteration -> exits early with rcx=3
movq $5, %rcx
movq $0, %r11
.Lloope_early:
  addq $1, %r11
  cmpq $1, %r11
  loopz .Lloope_early
movq %rcx, %rbx

# 4. loopne: ZF=0 every iteration -> full 3 iterations, rcx=0
movq $3, %rcx
movq $0, %r12
.Lloopne_full:
  addq $10, %r12
  cmpq $99, %r12
  loopne .Lloopne_full

# 5. loopnz: ZF becomes 1 on 2nd iteration -> exits early with rcx=3
movq $5, %rcx
movq $0, %r13
.Lloopne_early:
  addq $1, %r13
  cmpq $2, %r13
  loopnz .Lloopne_early
movq %rcx, %rdx

# 6. addr32 loop with nonzero upper 32 bits in rcx: counts ecx=3..0 and zero-extends rcx
movabsq $0x1234567800000003, %rcx
movq $0, %r14
.Laddr32_loop:
  leaq 1(%r14), %r14
  addr32 loop .Laddr32_loop

# 7. addr32 loope and addr32 loopne with nonzero upper 32 bits
movabsq $0xabcdef0100000004, %rcx
movq $0, %r15
.Laddr32_loope:
  addq $1, %r15
  cmpq $1, %r15
  addr32 loope .Laddr32_loope
movq %rcx, %rsi

# 8. addr32 loop with ecx=0 wraps ecx to 0xffffffff, zero-extends rcx, and branches
movabsq $0x9988776600000000, %rcx
addr32 loop .Laddr32_wrap
movq $0xbad, %rdi
jmp .Ldone
.Laddr32_wrap:
movq $0x600d, %rdi
.Ldone:
