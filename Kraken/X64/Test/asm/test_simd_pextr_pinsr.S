# Test: pextrb/w/d/q, extractps, pinsrb/w/d/q and VEX forms (zero-ext, 1/2/4/8B mem, imm wrap, upper bits)

subq $0x80, %rsp
# Seed xmm0 with distinct bytes (including high bits set in every lane width).
movabsq $0x87654321f0e1d2c3, %rax
movabsq $0x9a8b7c6d5e4f3021, %rbx
movq %rax, 0(%rsp)
movq %rbx, 8(%rsp)
vmovdqu 0(%rsp), %xmm0

# Pre-fill ymm1..ymm8 with all-1s from stack to check [255:128] preservation vs zeroing.
vmovdqu 32(%rsp), %ymm1
vmovdqu 32(%rsp), %ymm2
vmovdqu 32(%rsp), %ymm3
vmovdqu 32(%rsp), %ymm4
vmovdqu 32(%rsp), %ymm5
vmovdqu 32(%rsp), %ymm6
vmovdqu 32(%rsp), %ymm7
vmovdqu 32(%rsp), %ymm8

# Extracts to r32 and r64 (pre-filled with -1 to verify zero-extension) with imm wrap-around.
movq $-1, %rcx
movq $-1, %rdx
movq $-1, %rsi
movq $-1, %rdi
movq $-1, %r8
movq $-1, %r9
movq $-1, %r10
movq $-1, %r11
movq $-1, %r12
movq $-1, %r13

pextrb $0xff, %xmm0, %ecx
vpextrb $17, %xmm0, %rdx
pextrwl $9, %xmm0, %esi
vpextrwq $0xfe, %xmm0, %rdi
pextrd $5, %xmm0, %r8d
vpextrd $3, %xmm0, %r9d
pextrq $3, %xmm0, %r10
vpextrq $0xfc, %xmm0, %r11
extractps $6, %xmm0, %r12d
vextractps $7, %xmm0, %r13

# Extracts to unaligned memory: sentinel 0xaa verifies exact 1/2/4/8-byte writes.
movabsq $0xaaaaaaaaaaaaaaaa, %rbp
movq %rbp, 64(%rsp)
movq %rbp, 72(%rsp)
movq %rbp, 80(%rsp)
movq %rbp, 88(%rsp)
movq %rbp, 96(%rsp)
movq %rbp, 104(%rsp)
movq %rbp, 112(%rsp)
pextrb $15, %xmm0, 65(%rsp)
vpextrb $14, %xmm0, 66(%rsp)
pextrw $2, %xmm0, 67(%rsp)
vpextrw $3, %xmm0, 69(%rsp)
pextrd $2, %xmm0, 73(%rsp)
vpextrd $0, %xmm0, 77(%rsp)
extractps $3, %xmm0, 81(%rsp)
vextractps $1, %xmm0, 85(%rsp)
pextrq $0, %xmm0, 89(%rsp)
vpextrq $1, %xmm0, 97(%rsp)
movq 64(%rsp), %r14
movq 72(%rsp), %r15

# Legacy inserts from GPR (low bits only) and unaligned memory: preserve [255:128].
pinsrb $0xff, %rax, %xmm1
pinsrb $17, 1(%rsp), %xmm1
pinsrwl $9, %ebx, %xmm2
pinsrw $5, 3(%rsp), %xmm2
pinsrd $5, %eax, %xmm3
pinsrd $2, 5(%rsp), %xmm3
pinsrq $3, %rbx, %xmm4
pinsrq $0, 7(%rsp), %xmm4

# VEX 4-operand inserts from GPR and unaligned memory: take other lanes from src1, zero [255:128].
vpinsrb $19, %eax, %xmm0, %xmm5
vpinsrb $2, 1(%rsp), %xmm5, %xmm5
vpinsrwq $11, %rbx, %xmm0, %xmm6
vpinsrw $7, 3(%rsp), %xmm6, %xmm6
vpinsrd $7, %ebx, %xmm0, %xmm7
vpinsrd $1, 5(%rsp), %xmm7, %xmm7
vpinsrq $5, %rax, %xmm0, %xmm8
vpinsrq $0, 7(%rsp), %xmm8, %xmm8

movq 80(%rsp), %rax
movq 88(%rsp), %rbx
movq 96(%rsp), %rbp
vmovdqu 96(%rsp), %xmm9
addq $0x80, %rsp
