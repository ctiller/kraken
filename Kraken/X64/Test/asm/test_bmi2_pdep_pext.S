# Tests BMI2 bzhi, pdep, and pext across 32/64-bit register and memory operands,
# verifying boundary indices, asymmetric operand order, 32-bit zero-extension,
# bzhi flags (CF, ZF, SF, OF), and flag preservation for pdep/pext.

movq $-1, %rax
movabsq $0x8000000000000005, %rbx
movabsq $0x0f0f0f0f0f0f0f0f, %rcx
movabsq $0x123456789abcdef0, %rdx
movq %rax, -64(%rsp)
movq %rbx, -56(%rsp)
movq %rcx, -48(%rsp)

# --- bzhi (AT&T: bzhi index(reg), data(r/m), dst(reg)) ---
# CF = (idx > width - 1), ZF = (res == 0), SF = msb(res), OF = 0
movq $0, %r8
bzhiq %r8, %rax, %r9            # idx=0 -> 0, CF=0, ZF=1, SF=0, OF=0
setc -80(%rsp)
setz -79(%rsp)
sets -78(%rsp)
seto -77(%rsp)

movq $63, %r8
bzhiq %r8, %rax, %r10           # idx=63 -> 0x7fffffffffffffff, CF=0, ZF=0, SF=0, OF=0
setc -76(%rsp)
setz -75(%rsp)
sets -74(%rsp)
seto -73(%rsp)

movq $64, %r8
bzhiq %r8, %rax, %r11           # idx=64 -> -1 (no bits zeroed), CF=1, ZF=0, SF=1, OF=0
setc -72(%rsp)
setz -71(%rsp)
sets -70(%rsp)
seto -69(%rsp)

movq $0x100, %r8
bzhiq %r8, %rax, %r12           # bits [63:8] ignored -> idx=0, res=0, CF=0, ZF=1, SF=0, OF=0
setc -68(%rsp)
setz -67(%rsp)
sets -66(%rsp)
seto -65(%rsp)

movl $31, %r8d
movq $-1, %r13
bzhil %r8d, -56(%rsp), %r13d    # 32-bit idx=31 -> 0x5, CF=0, ZF=0, SF=0, OF=0
setc -88(%rsp)
setz -87(%rsp)
sets -86(%rsp)
seto -85(%rsp)

movl $32, %r8d
movq $-1, %r14
bzhil %r8d, -64(%rsp), %r14d    # 32-bit idx=32 -> 0xffffffff zero-ext, CF=1, ZF=0, SF=1, OF=0
setc -84(%rsp)
setz -83(%rsp)
sets -82(%rsp)
seto -81(%rsp)

# --- pdep / pext (AT&T: op mask(r/m), src(reg), dst(reg)) ---
# Verify flags are completely unchanged across pdep and pext.
movq $-1, %rsi
addq $1, %rsi                   # sets CF=1, PF=1, AF=1, ZF=1, SF=0, OF=0

pdepq %rcx, %rdx, %rsi          # scatter low 32 bits of rdx into 0x0f0f... mask
pdepq -48(%rsp), %rdx, %rdi     # same via memory mask
pextq %rcx, %rsi, %rbp          # gather back -> low 32 bits of rdx
pextq -48(%rsp), %rdi, %r8      # same via memory mask

# Zero mask and all-ones mask
movq $0, -40(%rsp)
pdepq -40(%rsp), %rdx, %r9      # 0
pextq -40(%rsp), %rdx, %r10     # 0
pdepq -64(%rsp), %rdx, %r11     # rdx unchanged
pextq -64(%rsp), %rdx, %r12     # rdx unchanged

# 32-bit pdep/pext with upper 32 bits of dst pre-filled (verify zero-extension)
movq $-1, %r13
movq $-1, %r14
pdepl %ecx, %edx, %r13d
pextl -48(%rsp), %r13d, %r14d

# Fold bzhi captured flags into %r15 without losing final flags:
# Wait - check pdep/pext preserved flags first!
setc -96(%rsp)
setz -95(%rsp)
sets -94(%rsp)
seto -93(%rsp)
setp -92(%rsp)

movq -80(%rsp), %r15
addq -72(%rsp), %r15
xorq -88(%rsp), %r15
addq -96(%rsp), %r15

# Run one final pdep/pext after a known flag state so ALL final flags (CF,PF,AF,ZF,SF,OF)
# are directly checked by the harness for flag preservation.
movq $-1, %rax
addq $2, %rax                   # CF=1, AF=1, ZF=0, SF=0, PF=0, OF=0
pdepq %rcx, %rdx, %rax
pextq %rcx, %rax, %rbx
