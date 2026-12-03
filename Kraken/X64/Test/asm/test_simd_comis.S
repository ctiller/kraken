# Test: ucomiss, comiss, ucomisd, comisd, vucomiss, vcomiss, vucomisd, vcomisd
# Covers <, >, ==, +0/-0, +-inf, subnormal, QNaN, SNaN, upper-lane isolation,
# 4-byte/8-byte unaligned & boundary memory operands, DF preservation, and untouched upper ymm bits.

# Store boundary scalar operands at the very top of the stack mapping ([STACK - 800, STACK)):
# -4(%rsp) = 2.0f (0x40000000): reading >4 bytes here would exceed mapped stack!
# -16(%rsp) = -0.0 (f64, 0x8000000000000000)
movl $0x40000000, -4(%rsp)
movabsq $0x8000000000000000, %rax
movq %rax, -16(%rsp)
# Unaligned f32 at -19(%rsp) = 1.0f (0x3f800000), unaligned f64 at -27(%rsp) = 2.0 (0x4000000000000000)
movl $0x3f800000, -19(%rsp)
movabsq $0x4000000000000000, %rax
movq %rax, -27(%rsp)

subq $0x80, %rsp

# Load ymm0..ymm11 with non-zero upper 128 bits and QNaN in lane 1
# to verify lane 0 isolation AND that upper vector bits are untouched.
movabsq $0x1111111111111111, %rax
movq %rax, 16(%rsp)
movabsq $0x2222222222222222, %rax
movq %rax, 24(%rsp)

# ymm0: f32 lane 0 = 1.0f (0x3f800000), lane 1 = QNaN (0x7fc00001)
movl $0x3f800000, 0(%rsp)
movl $0x7fc00001, 4(%rsp)
movabsq $0x7ff8000000000001, %rax
movq %rax, 8(%rsp)
vmovdqu 0(%rsp), %ymm0

# ymm1: f32 lane 0 = 2.0f (0x40000000)
movl $0x40000000, 0(%rsp)
vmovdqu 0(%rsp), %ymm1

# ymm2: f32 lane 0 = +0.0f (0x00000000)
movl $0x00000000, 0(%rsp)
vmovdqu 0(%rsp), %ymm2

# ymm3: f32 lane 0 = -0.0f (0x80000000)
movl $0x80000000, 0(%rsp)
vmovdqu 0(%rsp), %ymm3

# ymm4: f32 lane 0 = SNaN (0x7f800001)
movl $0x7f800001, 0(%rsp)
vmovdqu 0(%rsp), %ymm4

# ymm5: f32 lane 0 = subnormal (0x00000001)
movl $0x00000001, 0(%rsp)
vmovdqu 0(%rsp), %ymm5

# ymm6: f64 lane 0 = 1.0 (0x3ff0000000000000)
movabsq $0x3ff0000000000000, %rax
movq %rax, 0(%rsp)
vmovdqu 0(%rsp), %ymm6

# ymm7: f64 lane 0 = +0.0 (0x0000000000000000)
movq $0, 0(%rsp)
vmovdqu 0(%rsp), %ymm7

# ymm8: f64 lane 0 = -0.0 (0x8000000000000000)
movabsq $0x8000000000000000, %rax
movq %rax, 0(%rsp)
vmovdqu 0(%rsp), %ymm8

# ymm9: f64 lane 0 = QNaN (0x7ff8000000000042)
movabsq $0x7ff8000000000042, %rax
movq %rax, 0(%rsp)
vmovdqu 0(%rsp), %ymm9

# ymm10: f64 lane 0 = -inf (0xfff0000000000000)
movabsq $0xfff0000000000000, %rax
movq %rax, 0(%rsp)
vmovdqu 0(%rsp), %ymm10

# ymm11: f64 lane 0 = SNaN (0x7ff0000000000001)
movabsq $0x7ff0000000000001, %rax
movq %rax, 0(%rsp)
vmovdqu 0(%rsp), %ymm11

movq $0, %rax
movq $0, %rbx
movq $0, %rcx
movq $0, %rdx
movq $0, %rsi
movq $0, %r8
movq $0, %r9
movq $0, %r10
movq $0, %r11

# --- 1. Single precision: ucomiss, comiss, vucomiss, vcomiss ---

# 1a: ucomiss: 1.0f < 2.0f -> ZF=0, PF=0, CF=1
movb $0x7f, %dil
addb $0x02, %dil
ucomiss %xmm1, %xmm0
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

# 1b: comiss: 2.0f > 1.0f -> ZF=0, PF=0, CF=0
movb $0x7f, %dil
addb $0x02, %dil
comiss %xmm0, %xmm1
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

# 1c: ucomiss: +0.0f == -0.0f -> ZF=1, PF=0, CF=0
ucomiss %xmm3, %xmm2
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

# 1d: vucomiss: SNaN vs 1.0f -> unordered: ZF=1, PF=1, CF=1
vucomiss %xmm0, %xmm4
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

# 1e: vcomiss: 1.0f vs SNaN -> unordered: ZF=1, PF=1, CF=1
vcomiss %xmm4, %xmm0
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

# 1f: ucomiss: subnormal (0x00000001) > +0.0f -> ZF=0, PF=0, CF=0
ucomiss %xmm2, %xmm5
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

# 1g: comiss boundary 4-byte mem 124(%rsp) (= old -4(%rsp) = 2.0f) vs xmm1 (2.0f) -> equal
comiss 124(%rsp), %xmm1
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

# 1h: vucomiss unaligned 4-byte mem 109(%rsp) (= old -19(%rsp) = 1.0f) vs xmm0 (1.0f) -> equal
vucomiss 109(%rsp), %xmm0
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

# 1i: vcomiss boundary 4-byte mem 124(%rsp) (2.0f) vs xmm0 (1.0f) -> 1.0f < 2.0f -> CF=1
vcomiss 124(%rsp), %xmm0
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

# --- 2. Double precision: ucomisd, comisd, vucomisd, vcomisd ---

# 2a: ucomisd: -0.0 == +0.0 -> ZF=1, PF=0, CF=0
ucomisd %xmm7, %xmm8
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

# 2b: comisd: -inf < +0.0 -> ZF=0, PF=0, CF=1
comisd %xmm7, %xmm10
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

# 2c: comisd: -inf == -inf -> ZF=1, PF=0, CF=0
comisd %xmm10, %xmm10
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

# 2d: vucomisd: QNaN vs 1.0 -> unordered: ZF=1, PF=1, CF=1
vucomisd %xmm6, %xmm9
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

# 2e: vcomisd: 1.0 vs SNaN -> unordered: ZF=1, PF=1, CF=1
vcomisd %xmm11, %xmm6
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

# 2f: ucomisd unaligned 8-byte mem 101(%rsp) (= old -27(%rsp) = 2.0) vs xmm6 (1.0) -> 1.0 < 2.0 -> CF=1
ucomisd 101(%rsp), %xmm6
setc %al
setz %bl
setp %cl
sets %dl
seto %sil
shlq $1, %r11
orq %rax, %r11
shlq $1, %r11
orq %rbx, %r11
shlq $1, %r11
orq %rcx, %r11
shlq $1, %r11
orq %rdx, %r11
shlq $1, %r11
orq %rsi, %r11

# 2g: comisd mem 112(%rsp) (= old -16(%rsp) = -0.0) vs xmm6 (1.0) -> 1.0 > -0.0 -> CF=0, ZF=0, PF=0
comisd 112(%rsp), %xmm6
setc %al
setz %bl
setp %cl
sets %dl
seto %sil
shlq $1, %r11
orq %rax, %r11
shlq $1, %r11
orq %rbx, %r11
shlq $1, %r11
orq %rcx, %r11
shlq $1, %r11
orq %rdx, %r11
shlq $1, %r11
orq %rsi, %r11

# 2h: vucomisd unaligned 8-byte mem 101(%rsp) (2.0) vs xmm7 (+0.0) -> 0.0 < 2.0 -> CF=1
vucomisd 101(%rsp), %xmm7
setc %al
setz %bl
setp %cl
sets %dl
seto %sil
shlq $1, %r11
orq %rax, %r11
shlq $1, %r11
orq %rbx, %r11
shlq $1, %r11
orq %rcx, %r11
shlq $1, %r11
orq %rdx, %r11
shlq $1, %r11
orq %rsi, %r11

# Restore %rsp and place f64 = -0.0 at -8(%rsp) right at the upper stack boundary!
addq $0x80, %rsp
movabsq $0x8000000000000000, %r12
movq %r12, -8(%rsp)

# Final test: pre-set OF=SF=AF=PF=1 and DF=1, run vcomisd on boundary 8-byte mem -8(%rsp) (-0.0) vs xmm7 (+0.0)
# Verifies +0.0 == -0.0 (ZF=1, PF=0, CF=0), AF=OF=SF=0, DF=1 preserved, 8-byte span, and all ymm bits untouched!
movb $0x7f, %dil
addb $0x02, %dil
std
vcomisd -8(%rsp), %xmm7
