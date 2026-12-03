# Tests btr (16/32/64-bit) with immediate and register offsets on register and
# memory destinations, including signed out-of-word register offsets into memory,
# 32-bit zero-extension, 16-bit upper-bit preservation, CF update, and ZF preservation.

movabsq $0x8000000000000005, %rax
movq %rax, -64(%rsp)
movq %rax, -56(%rsp)
movq $-1, -48(%rsp)
movq $-1, -40(%rsp)

# --- Register destination + immediate offset ---
# Set ZF=1 before btr and verify ZF stays 1 while CF reflects the old bit.
xorq %r15, %r15                 # ZF=1
btrq $63, %rax                  # bit 63 was 1 -> cleared, CF=1, ZF stays 1
setc -96(%rsp)
setz -95(%rsp)

# Set ZF=0 before btr and verify ZF stays 0.
movq $1, %r15
addq $1, %r15                   # ZF=0
btrq $63, %rax                  # bit 63 now 0 -> unchanged, CF=0, ZF stays 0
setc -94(%rsp)
setz -93(%rsp)

# Immediate >= width wraps mod width (64 -> bit 0).
btrq $64, %rax                  # bit 0 was 1 -> cleared, CF=1
setc -92(%rsp)

# 32-bit btrl zero-extends upper 32 bits even when the tested bit was already 0.
movabsq $0xdeadbeef00000004, %rbx
btrl $0, %ebx                   # bit 0 is 0 -> rbx = 0x0000000000000004, CF=0
setc -91(%rsp)
btrl $34, %ebx                  # 34 mod 32 = 2 -> bit 2 cleared -> rbx = 0, CF=1
setc -90(%rsp)

# 16-bit btrw preserves upper 48 bits.
movabsq $0x1122334455668001, %rcx
btrw $15, %cx                   # bit 15 cleared -> 0x1122334455660001, CF=1
setc -89(%rsp)

# --- Register destination + register offset (including negative) ---
movabsq $0x8000000000000010, %rdx
movq $-1, %rsi                  # -1 mod 64 = bit 63
btrq %rsi, %rdx                 # bit 63 cleared -> 0x10, CF=1
setc -88(%rsp)
movq $68, %rsi                  # 68 mod 64 = bit 4
btrq %rsi, %rdx                 # bit 4 cleared -> 0, CF=1
setc -87(%rsp)

# --- Memory destination + immediate offset (no out-of-word access!) ---
# Immediate 17 wraps mod 16 to bit 1 of -48(%rsp); -46(%rsp) is untouched.
btrw $17, -48(%rsp)
setc -86(%rsp)
# Immediate 255 wraps mod 64 to bit 63 of -40(%rsp).
btrq $255, -40(%rsp)
setc -85(%rsp)

# --- Memory destination + positive out-of-word register offset ---
# Offset +66 on -64(%rsp) -> bit 2 of -56(%rsp) (which was 1 in 0x...05).
movq $66, %rsi
btrq %rsi, -64(%rsp)
setc -84(%rsp)

# 32-bit offset +130 on -64(%rsp) -> 130/32=4 dwords (+16 bytes -> -48(%rsp)), bit 2.
movl $130, %esi
btrl %esi, -64(%rsp)
setc -83(%rsp)

# --- Memory destination + NEGATIVE out-of-word register offset ---
# Offset -1 on -56(%rsp) -> bit 63 of -64(%rsp) (which was 1).
movq $-1, %rsi
btrq %rsi, -56(%rsp)
setc -82(%rsp)

# Offset -64 on -56(%rsp) -> bit 0 of -64(%rsp) (which was 1).
movq $-64, %rsi
btrq %rsi, -56(%rsp)
setc -81(%rsp)

# Offset -65 on -48(%rsp) -> bit 63 of -64(%rsp) (already cleared above -> CF=0).
movq $-65, %rsi
btrq %rsi, -48(%rsp)
setc -80(%rsp)

# 32-bit negative register offset (upper 32 bits of %rsi are 0, %esi = -1):
# accesses bit 31 of -52(%rsp) (upper dword of -56(%rsp), bit 63 of -56(%rsp) was 1).
movl $0xffffffff, %esi
btrl %esi, -48(%rsp)
setc -79(%rsp)

# 16-bit negative register offset (%si = -1):
# accesses bit 15 of -42(%rsp) (bits 63..48 of -48(%rsp), bit 63 was 1).
movq $0, %rsi
movw $0xffff, %si
btrw %si, -40(%rsp)
setc -78(%rsp)

# Load modified memory words and captured flags into registers.
movq -64(%rsp), %r8
movq -56(%rsp), %r9
movq -48(%rsp), %r10
movq -40(%rsp), %r11
movq -96(%rsp), %r12
movq -88(%rsp), %r13
movq -80(%rsp), %r14

# End with a flag-defining instruction.
addq %r12, %r12
