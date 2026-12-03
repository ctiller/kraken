# Tests bsf, blsi, blsmsk, blsr, andn, and bextr across 16/32/64-bit register
# and memory operands, verifying both results and architecturally defined flags.
# (bsf is only tested on non-zero inputs because dst is undefined when src = 0.)

movabsq $0x8000000000000005, %rax
movabsq $0x8000000000000000, %rbx
movabsq $0x5555555555555555, %rcx
movabsq $0x0f0f0f0f0f0f0f0f, %rdx
movq %rax, -64(%rsp)
movq $0, -56(%rsp)
movq $-1, -48(%rsp)
movq %rcx, -40(%rsp)

# --- bsf (16/32/64-bit, reg and mem) ---
bsfq %rax, %rsi                 # 0, ZF=0
setz -80(%rsp)
bsfq %rbx, %rdi                 # 63, ZF=0
setz -79(%rsp)
movq $-1, %r8
movl $0x00010000, %r9d
bsfl %r9d, %r8d                 # 16, upper 32 bits of r8 zeroed
setz -78(%rsp)
movabsq $0x1122334455667788, %r9
movw $0x8000, %r10w
bsfw %r10w, %r9w                # 15, upper 48 bits of r9 preserved
setz -77(%rsp)
bsfq -64(%rsp), %r10            # 0 (from memory)

# --- blsi (zero, high bit, 32-bit zero-extend, memory) ---
# CF = (src != 0), ZF = (res == 0), SF = msb(res), OF = 0
blsiq -56(%rsp), %r11           # src=0 -> 0, CF=0, ZF=1, SF=0, OF=0
setc -76(%rsp)
setz -75(%rsp)
sets -74(%rsp)
seto -73(%rsp)

blsiq %rbx, %r12                # src=0x8000... -> 0x8000..., CF=1, ZF=0, SF=1, OF=0
setc -72(%rsp)
setz -71(%rsp)
sets -70(%rsp)
seto -69(%rsp)

movq $-1, %r13
movl $0x12345600, %r14d
blsil %r14d, %r13d              # 0x200, upper 32 bits zeroed, CF=1, ZF=0, SF=0, OF=0
setc -68(%rsp)
setz -67(%rsp)
sets -66(%rsp)
seto -65(%rsp)

# --- blsmsk (zero, 1, 32-bit MSB, memory) ---
# CF = (src == 0), ZF = 0, SF = msb(res), OF = 0
blsmskq -56(%rsp), %r14         # src=0 -> -1, CF=1, ZF=0, SF=1, OF=0
setc -88(%rsp)
setz -87(%rsp)
sets -86(%rsp)
seto -85(%rsp)

movq $1, %rbp
blsmskq %rbp, %rbp              # src=1 -> 1, CF=0, ZF=0, SF=0, OF=0
setc -84(%rsp)
setz -83(%rsp)
sets -82(%rsp)
seto -81(%rsp)

movq $-1, %r15
movl $0x80000000, %eax
blsmskl %eax, %r15d             # 0xffffffff zero-extended, CF=0, ZF=0, SF=1, OF=0
setc -96(%rsp)
setz -95(%rsp)
sets -94(%rsp)
seto -93(%rsp)

# --- blsr (zero, single bit, multi-bit, memory) ---
# CF = (src == 0), ZF = (res == 0), SF = msb(res), OF = 0
blsrq -56(%rsp), %rax           # src=0 -> 0, CF=1, ZF=1, SF=0, OF=0
setc -92(%rsp)
setz -91(%rsp)
sets -90(%rsp)
seto -89(%rsp)

movq $0x40, %rax
blsrq %rax, %rax                # single bit -> 0, CF=0, ZF=1, SF=0, OF=0
setc -104(%rsp)
setz -103(%rsp)
sets -102(%rsp)
seto -101(%rsp)

blsrq -64(%rsp), %rax           # 0x8000...0004, CF=0, ZF=0, SF=1, OF=0
setc -100(%rsp)
setz -99(%rsp)
sets -98(%rsp)
seto -97(%rsp)

# --- andn (~src1 & src2, asymmetric operands, zero, 32-bit MSB from mem) ---
# AT&T: andn src2(r/m), src1(reg), dst(reg)
movabsq $0x3333333333333333, %rbx
andnq %rbx, %rdx, %rcx          # ~0x0f0f... & 0x3333... = 0x3030...
setc -112(%rsp)
setz -111(%rsp)
sets -110(%rsp)
seto -109(%rsp)

andnq %rdx, %rdx, %r11          # ~x & x = 0, ZF=1, SF=0, CF=0, OF=0
setc -108(%rsp)
setz -107(%rsp)
sets -106(%rsp)
seto -105(%rsp)

movl $0x00000001, %ebx
andnl -48(%rsp), %ebx, %r12d    # ~1 & 0xffffffff = 0xfffffffe, SF=1, ZF=0, CF=0, OF=0
setc -120(%rsp)
setz -119(%rsp)
sets -118(%rsp)
seto -117(%rsp)

# --- bextr (AT&T: bextr ctrl(reg), data(r/m), dst(reg)) ---
# ZF = (res == 0), CF = 0, OF = 0 (SF, PF, AF undefined)
movq $0x0804, %rbx              # start=4, len=8
bextrq %rbx, -40(%rsp), %r13    # extract from 0x5555... -> 0x55, ZF=0
setc -116(%rsp)
setz -115(%rsp)
seto -114(%rsp)

movq $0x0004, %rbx              # start=4, len=0 -> 0, ZF=1
bextrq %rbx, -48(%rsp), %r14
setz -113(%rsp)

movq $0x0840, %rbx              # start=64, len=8 -> 0, ZF=1
bextrq %rbx, -48(%rsp), %rdx
setz -128(%rsp)

movq $0x083c, %rbx              # start=60, len=8 on -1 -> 0xf (zero-padded above bit 63)
bextrq %rbx, -48(%rsp), %r14
setz -127(%rsp)

movq $0xff00, %rbx              # start=0, len=255 -> full 64-bit value
bextrq %rbx, -64(%rsp), %rdx

movl $0xdead0804, %ebx          # upper bits [31:16] of control ignored; 32-bit zero-extend
movq $-1, %rbp
bextrl %ebx, -40(%rsp), %ebp    # 0x55, upper 32 bits zeroed

# Fold all captured flag bytes into registers so every single flag check is compared.
movq -80(%rsp), %rbx
xorq -72(%rsp), %rbx
addq -88(%rsp), %rbx
xorq -96(%rsp), %rbx
addq -104(%rsp), %rbx
xorq -112(%rsp), %rbx
addq -120(%rsp), %rbx
xorq -128(%rsp), %rbx

# End with a flag-defining instruction.
addq %rbx, %rbx
