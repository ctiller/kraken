# Test: lods, cmps, scas across widths, rep/repe/repne prefixes, DF=0/DF=1, and zero count

subq $0x80, %rsp

# Initialize buffer A at 0(%rsp) and buffer B at 0x20(%rsp)
movabsq $0x0807060580201005, %rax
movq %rax, 0(%rsp)
movabsq $0x100f0e0d0c0b0a09, %rax
movq %rax, 8(%rsp)

movabsq $0x080706057f251005, %rax
movq %rax, 0x20(%rsp)
movabsq $0x100f0e0d0c0b0a09, %rax
movq %rax, 0x28(%rsp)

# --- lodsb/w/l/q (DF=0) ---
# Start with nonzero upper bits in rax to verify lodsb/lodsw preserve them and lodsl clears them.
leaq 0(%rsp), %rsi
movabsq $0x1122334455667788, %rax
lodsb
movq %rax, %r8
lodsw
movq %rax, %r9
lodsl
movq %rax, %r10
lodsq
movq %rax, %r11

# --- rep lodsb (count=3 and count=0) ---
leaq 0(%rsp), %rsi
movabsq $0xaabbccddeeff0000, %rax
movq $3, %rcx
rep lodsb
movq %rax, %r12

# Zero count leaves rax, rsi, and flags untouched.
movq $0, %rcx
rep lodsb

# --- lodsb/lodsw with DF=1 ---
std
leaq 7(%rsp), %rsi
movabsq $0x0102030405060700, %rax
lodsb
lodsw
cld
movq %rax, %r13

# --- cmpsb operand order & flags: 0x20 - 0x25 (CF=1, SF=1, AF=1, ZF=0, OF=0) ---
leaq 2(%rsp), %rsi
leaq 0x22(%rsp), %rdi
cmpsb
setc %r14b
sets %al
shlq $8, %rax
orq %rax, %r14

# --- cmpsb signed overflow: 0x80 - 0x7f (CF=0, OF=1, ZF=0) ---
leaq 3(%rsp), %rsi
leaq 0x23(%rsp), %rdi
cmpsb
seto %al
movzbq %al, %rax
shlq $16, %rax
orq %rax, %r14

# --- cmpsw, cmpsl, cmpsd, cmpsq ---
leaq 8(%rsp), %rsi
leaq 0x28(%rsp), %rdi
cmpsw
cmpsl
leaq 8(%rsp), %rsi
leaq 0x28(%rsp), %rdi
cmpsd
leaq 8(%rsp), %rsi
leaq 0x28(%rsp), %rdi
cmpsq

# --- repe cmpsb: buffers match on bytes 0,1 and mismatch on byte 2 -> exits early with rcx=3 ---
leaq 0(%rsp), %rsi
leaq 0x20(%rsp), %rdi
movq $6, %rcx
repe cmpsb
movq %rcx, %r15

# --- repne cmpsb: bytes 2,3 mismatch, byte 4 matches -> exits early with rcx=2 ---
leaq 2(%rsp), %rsi
leaq 0x22(%rsp), %rdi
movq $5, %rcx
repne cmpsb
shlq $8, %r15
orq %rcx, %r15

# --- repe cmpsb with DF=1: match bytes 7,6,5,4, mismatch byte 3 -> exits early with rcx=3 ---
std
leaq 7(%rsp), %rsi
leaq 0x27(%rsp), %rdi
movq $8, %rcx
repe cmpsb
cld
shlq $8, %r15
orq %rcx, %r15

# --- scasb/w/l/q ---
leaq 0(%rsp), %rdi
movb $0x05, %al
scasb
movw $0x2010, %ax
scasw
movl $0x07060580, %eax
scasl
leaq 8(%rsp), %rdi
movabsq $0x100f0e0d0c0b0a09, %rax
scasq

# --- repne scasb: find 0x80 at index 3 in 8 bytes -> exits early with rcx=4 ---
leaq 0(%rsp), %rdi
movb $0x80, %al
movq $8, %rcx
repne scasb
shlq $8, %r15
orq %rcx, %r15

# --- repe scasb with DF=1: scan backward over equal bytes 0x42,0x42, stop at 0x99 ---
movq $0x42424299, %rax
movq %rax, 0x40(%rsp)
std
leaq 0x43(%rsp), %rdi
movb $0x42, %al
movq $4, %rcx
repe scasb
cld
shlq $8, %r15
orq %rcx, %r15

# --- zero-count repe/repne leaves flags (here ZF=0, CF=1 from 0x42 - 0x99) untouched ---
movq $0, %rcx
repe cmpsb
repne scasb

# --- addr32 zero-count with zeroed upper halves is deterministic and preserves flags ---
movl $0, %ecx
movl $0, %esi
movl $0, %edi
addr32 rep lodsb
addr32 repe cmpsb
addr32 repne scasb

# Keep final flags from last scasb (0x42 - 0x99) and clean up stack without touching flags.
movq %rdi, %rbx
movq %rsi, %rdx
leaq 0x80(%rsp), %rsp
