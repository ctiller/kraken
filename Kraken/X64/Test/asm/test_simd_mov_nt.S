# Test: movupd/vmovupd, movapd/vmovapd, lddqu/vlddqu, movnt*/vmovnt* (128/256-bit, upper-bit preservation vs zeroing)

subq $0x180, %rsp

# Seed 64 bytes of distinct test data at 0(%rsp)..63(%rsp)
movq $0x0123456789abcdef, %rax
movq %rax, 0(%rsp)
movq $0xfedcba9876543210, %rax
movq %rax, 8(%rsp)
movq $0x1122334455667788, %rax
movq %rax, 16(%rsp)
movq $0x99aabbccddeeff00, %rax
movq %rax, 24(%rsp)
movq $0xdeadbeefcafebabe, %rax
movq %rax, 32(%rsp)
movq $0x0f1e2d3c4b5a6978, %rax
movq %rax, 40(%rsp)
movq $0x8796a5b4c3d2e1f0, %rax
movq %rax, 48(%rsp)
movq $0x55aa55aa33cc33cc, %rax
movq %rax, 56(%rsp)

# Pre-fill ymm0..ymm7 with non-zero upper 128 bits so legacy preservation vs VEX zeroing is observable
vmovupd 0(%rsp), %ymm0
vmovupd 32(%rsp), %ymm1
vmovupd 0(%rsp), %ymm2
vmovupd 32(%rsp), %ymm3
vmovupd 0(%rsp), %ymm4
vmovupd 32(%rsp), %ymm5
vmovupd 0(%rsp), %ymm6
vmovupd 32(%rsp), %ymm7

# Set DF=1 to confirm SIMD moves preserve DF and status flags
std

# Legacy unaligned movupd (preserves upper 128 bits of ymm0)
movupd 3(%rsp), %xmm0
movupd %xmm0, 67(%rsp)
movupd %xmm0, %xmm1

# Legacy unaligned lddqu (preserves upper 128 bits of ymm2)
lddqu 5(%rsp), %xmm2

# Legacy aligned movapd (preserves upper 128 bits of ymm3)
movapd 32(%rsp), %xmm3
movapd %xmm3, 96(%rsp)

# Legacy aligned non-temporal load movntdqa (preserves upper 128 bits of ymm4)
movntdqa 48(%rsp), %xmm4

# VEX 128-bit forms clear upper 128 bits of ymm5, ymm6, ymm7
vmovupd 1(%rsp), %xmm5
vlddqu 7(%rsp), %xmm6
vmovapd 16(%rsp), %xmm7

# VEX 128-bit non-temporal load clears upper 128 bits of ymm8
vmovupd 0(%rsp), %ymm8
vmovntdqa 32(%rsp), %xmm8

# VEX 256-bit unaligned/aligned loads & register moves
vmovupd 3(%rsp), %ymm9
vmovupd %ymm9, 131(%rsp)
vlddqu 5(%rsp), %ymm10
vmovapd 32(%rsp), %ymm11
vmovapd %ymm11, 192(%rsp)
vmovntdqa 0(%rsp), %ymm12

# Legacy non-temporal aligned stores (16 bytes each)
movntps %xmm0, 224(%rsp)
movntpd %xmm2, 240(%rsp)
movntdq %xmm3, 256(%rsp)

# VEX 128-bit and 256-bit non-temporal aligned stores
vmovntps %xmm5, 272(%rsp)
vmovntpd %ymm9, 288(%rsp)
vmovntdq %ymm10, 320(%rsp)
vmovntps %ymm11, 352(%rsp)

# Read back stored bytes into GPRs and vector registers so every store is verified
movq 67(%rsp), %rax
movq 75(%rsp), %rbx
movq 96(%rsp), %rcx
movq 131(%rsp), %rdx
movq 192(%rsp), %rsi
movq 224(%rsp), %rdi
movq 240(%rsp), %r8
movq 256(%rsp), %r9
movq 272(%rsp), %r10
movq 288(%rsp), %r11
movq 304(%rsp), %r12
movq 320(%rsp), %r13
movq 336(%rsp), %r14
movq 368(%rsp), %r15

vmovupd 224(%rsp), %ymm13
vmovupd 288(%rsp), %ymm14
vmovupd 320(%rsp), %ymm15

addq $0x180, %rsp
