# Test: ptest, vptest, vtestps, vtestpd (128-bit and 256-bit, reg and mem, DF & vector preservation)

subq $0x60, %rsp

# Build test vectors on the stack:
# [0..31]  (ymm0): 0x00000000_00000000 | 0x00000000_00000000 | 0x00000000_00000000 | 0x00000000_000000ff
movq $0x00000000000000ff, 0(%rsp)
movq $0, 8(%rsp)
movq $0, 16(%rsp)
movq $0, 24(%rsp)
vmovdqu 0(%rsp), %ymm0

# [32..63] (ymm1): 0x00000000_00000000 | 0x00000000_00000000 | 0x00000000_00000000 | 0x00000000_0000000f
movq $0x000000000000000f, 32(%rsp)
movq $0, 40(%rsp)
movq $0, 48(%rsp)
movq $0, 56(%rsp)
vmovdqu 32(%rsp), %ymm1

# ymm2: low 128 = 0x00000000000000f0, high 128 = 0x8000000000000000_0000000000000000 (bit 255 set)
movq $0x00000000000000f0, 64(%rsp)
movq $0, 72(%rsp)
movq $0, 80(%rsp)
movabsq $0x8000000000000000, %rax
movq %rax, 88(%rsp)
vmovdqu 64(%rsp), %ymm2

# ymm3: zero
vmovdqu 32(%rsp), %ymm3
movq $0, 32(%rsp)
vmovdqu 32(%rsp), %ymm3

# Restore 32(%rsp) = 0x0f for aligned mem ptest
movq $0x000000000000000f, 32(%rsp)

# Helper regs: %rax..%rsi stay zero in upper 56 bits for setcc packing into %r8..%r10
movq $0, %rax
movq $0, %rbx
movq $0, %rcx
movq $0, %rdx
movq $0, %rsi
movq $0, %r8
movq $0, %r9
movq $0, %r10

# --- 1. ptest: all 4 (ZF, CF) combinations + aligned mem ---

# 1a: a=0xff, b=0x0f -> a&b=0x0f (ZF=0), ~a&b=0 (CF=1)
movb $0x7f, %dil
addb $0x02, %dil
ptest %xmm1, %xmm0
setc %al
setz %bl
setp %cl
sets %dl
seto %sil
shlq $1, %r8
orq %rax, %r8
shlq $1, %r8
orq %rbx, %r8
shlq $1, %r8
orq %rcx, %r8
shlq $1, %r8
orq %rdx, %r8
shlq $1, %r8
orq %rsi, %r8

# 1b: a=0x0f, b=0xff -> a&b=0x0f (ZF=0), ~a&b=0xf0 (CF=0) [asymmetry]
movb $0x7f, %dil
addb $0x02, %dil
ptest %xmm0, %xmm1
setc %al
setz %bl
setp %cl
sets %dl
seto %sil
shlq $1, %r8
orq %rax, %r8
shlq $1, %r8
orq %rbx, %r8
shlq $1, %r8
orq %rcx, %r8
shlq $1, %r8
orq %rdx, %r8
shlq $1, %r8
orq %rsi, %r8

# 1c: a=xmm2(low=0xf0, hi=bit255), b=xmm1(0x0f) -> 128-bit only: ZF=1, CF=0
movb $0x7f, %dil
addb $0x02, %dil
ptest %xmm1, %xmm2
setc %al
setz %bl
setp %cl
sets %dl
seto %sil
shlq $1, %r8
orq %rax, %r8
shlq $1, %r8
orq %rbx, %r8
shlq $1, %r8
orq %rcx, %r8
shlq $1, %r8
orq %rdx, %r8
shlq $1, %r8
orq %rsi, %r8

# 1d: a=0xff, b=0 -> ZF=1, CF=1
movb $0x7f, %dil
addb $0x02, %dil
ptest %xmm3, %xmm0
setc %al
setz %bl
setp %cl
sets %dl
seto %sil
shlq $1, %r8
orq %rax, %r8
shlq $1, %r8
orq %rbx, %r8
shlq $1, %r8
orq %rcx, %r8
shlq $1, %r8
orq %rdx, %r8
shlq $1, %r8
orq %rsi, %r8

# 1e: ptest aligned mem (32(%rsp) = 0x0f) against xmm0 (0xff) -> ZF=0, CF=1
movb $0x7f, %dil
addb $0x02, %dil
ptest 32(%rsp), %xmm0
setc %al
setz %bl
setp %cl
sets %dl
seto %sil
shlq $1, %r8
orq %rax, %r8
shlq $1, %r8
orq %rbx, %r8
shlq $1, %r8
orq %rcx, %r8
shlq $1, %r8
orq %rdx, %r8
shlq $1, %r8
orq %rsi, %r8

# --- 2. vptest: 128-bit & 256-bit, reg & unaligned mem ---

# 2a: vptest 128-bit reg (xmm2 vs xmm0): 0xf0 & 0xff != 0 (ZF=0), ~0xff & 0xf0 = 0 (CF=1)
vptest %xmm2, %xmm0
setc %al
setz %bl
setp %cl
sets %dl
seto %sil
shlq $1, %r9
orq %rax, %r9
shlq $1, %r9
orq %rbx, %r9
shlq $1, %r9
orq %rcx, %r9
shlq $1, %r9
orq %rdx, %r9
shlq $1, %r9
orq %rsi, %r9

# 2b: vptest 256-bit reg (ymm2 vs ymm0): bit 255 in ymm2 not in ymm0 -> ZF=0, CF=0!
vptest %ymm2, %ymm0
setc %al
setz %bl
setp %cl
sets %dl
seto %sil
shlq $1, %r9
orq %rax, %r9
shlq $1, %r9
orq %rbx, %r9
shlq $1, %r9
orq %rcx, %r9
shlq $1, %r9
orq %rdx, %r9
shlq $1, %r9
orq %rsi, %r9

# 2c: vptest 128-bit unaligned mem 1(%rsp) (all zeros in [1..16] since byte 0 was 0xff) -> ZF=1, CF=1
vptest 1(%rsp), %xmm0
setc %al
setz %bl
setp %cl
sets %dl
seto %sil
shlq $1, %r9
orq %rax, %r9
shlq $1, %r9
orq %rbx, %r9
shlq $1, %r9
orq %rcx, %r9
shlq $1, %r9
orq %rdx, %r9
shlq $1, %r9
orq %rsi, %r9

# 2d: vptest 256-bit unaligned mem 3(%rsp) against ymm2 (high bit at 88(%rsp) -> 3+29=32 has 0x0f) -> ZF=1, CF=0
vptest 3(%rsp), %ymm2
setc %al
setz %bl
setp %cl
sets %dl
seto %sil
shlq $1, %r9
orq %rax, %r9
shlq $1, %r9
orq %rbx, %r9
shlq $1, %r9
orq %rcx, %r9
shlq $1, %r9
orq %rdx, %r9
shlq $1, %r9
orq %rsi, %r9

# --- 3. vtestps & vtestpd: sign-bit-only behavior (128-bit & 256-bit, reg & unaligned mem) ---

# ymm4: all non-sign bits set in 32-bit lanes (0x7fffffff everywhere)
movabsq $0x7fffffff7fffffff, %r11
movq %r11, 0(%rsp)
movq %r11, 8(%rsp)
movq %r11, 16(%rsp)
movq %r11, 24(%rsp)
vmovdqu 0(%rsp), %ymm4

# ymm5: bit 31 set in lane 0 (0x80000000), bit 255 set in lane 7 (0x80000000_00000000)
movabsq $0x0000000080000000, %r11
movq %r11, 32(%rsp)
movq $0, 40(%rsp)
movq $0, 48(%rsp)
movabsq $0x8000000000000000, %r11
movq %r11, 56(%rsp)
vmovdqu 32(%rsp), %ymm5

# ymm6: bit 31 set in lane 0 only (not bit 255)
movabsq $0x0000000080000000, %r11
movq %r11, 64(%rsp)
movq $0, 72(%rsp)
movq $0, 80(%rsp)
movq $0, 88(%rsp)
vmovdqu 64(%rsp), %ymm6

# 3a: vtestps 256-bit on ymm4 vs ymm4 (all non-sign bits 1, sign bits 0) -> ZF=1, CF=1
vtestps %ymm4, %ymm4
setc %al
setz %bl
setp %cl
sets %dl
seto %sil
shlq $1, %r10
orq %rax, %r10
shlq $1, %r10
orq %rbx, %r10
shlq $1, %r10
orq %rcx, %r10
shlq $1, %r10
orq %rdx, %r10
shlq $1, %r10
orq %rsi, %r10

# 3b: vtestps 128-bit on xmm5 vs xmm6 (both have bit 31 set) -> ZF=0, CF=1
vtestps %xmm5, %xmm6
setc %al
setz %bl
setp %cl
sets %dl
seto %sil
shlq $1, %r10
orq %rax, %r10
shlq $1, %r10
orq %rbx, %r10
shlq $1, %r10
orq %rcx, %r10
shlq $1, %r10
orq %rdx, %r10
shlq $1, %r10
orq %rsi, %r10

# 3c: vtestps 256-bit on ymm5 vs ymm6 (bit 31 shared -> ZF=0; bit 255 in ymm5 only -> CF=0)
vtestps %ymm5, %ymm6
setc %al
setz %bl
setp %cl
sets %dl
seto %sil
shlq $1, %r10
orq %rax, %r10
shlq $1, %r10
orq %rbx, %r10
shlq $1, %r10
orq %rcx, %r10
shlq $1, %r10
orq %rdx, %r10
shlq $1, %r10
orq %rsi, %r10

# 3d: vtestpd 128-bit on xmm5 vs xmm4 (bit 31 is NOT a f64 sign bit!) -> ZF=1, CF=1
vtestpd %xmm5, %xmm4
setc %al
setz %bl
setp %cl
sets %dl
seto %sil
shlq $1, %r10
orq %rax, %r10
shlq $1, %r10
orq %rbx, %r10
shlq $1, %r10
orq %rcx, %r10
shlq $1, %r10
orq %rdx, %r10
shlq $1, %r10
orq %rsi, %r10

# 3e: vtestps 128-bit unaligned mem 33(%rsp) against xmm4 -> ZF=1, CF=1
vtestps 33(%rsp), %xmm4
setc %al
setz %bl
setp %cl
sets %dl
seto %sil
shlq $1, %r10
orq %rax, %r10
shlq $1, %r10
orq %rbx, %r10
shlq $1, %r10
orq %rcx, %r10
shlq $1, %r10
orq %rdx, %r10
shlq $1, %r10
orq %rsi, %r10

# Restore %rsp before final test so rsp stays clean
addq $0x60, %rsp

# Final test: pre-set OF=SF=AF=PF=1 and DF=1, run 256-bit vtestpd (bit 255 in ymm5 not in ymm6 -> ZF=1, CF=0)
# Verifies AF=OF=SF=PF=0, DF=1 preserved, and all vector registers (including upper 128 bits) untouched.
movb $0x7f, %dil
addb $0x02, %dil
std
vtestpd %ymm5, %ymm6
