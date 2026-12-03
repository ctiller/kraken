# Test: packed integer add/sub (wrapping & saturating), pavg, pabs, psign (legacy SSE & VEX 128/256)

subq $0x100, %rsp

# Vector A at 0(%rsp) (32 bytes): mixes 0x00, 0x01, 0x7f, 0x80, 0xff, positive & negative words/dwords/qwords
movq $0x7f80ff00807f01ff, %rax
movq %rax, 0(%rsp)
movq $0x80007fff0000ffff, %rax
movq %rax, 8(%rsp)
movq $0xdeadbeef80000000, %rax
movq %rax, 16(%rsp)
movq $0x7fffffff01234567, %rax
movq %rax, 24(%rsp)

# Vector B at 32(%rsp) (32 bytes): forces wrap, signed/unsigned saturation, rounding, and -/0/+ signs
movq $0x018001ff8080ff01, %rax
movq %rax, 32(%rsp)
movq $0x80000001ffff0002, %rax
movq %rax, 40(%rsp)
movq $0x00000000ffffffff, %rax
movq %rax, 48(%rsp)
movq $0x0000000180000000, %rax
movq %rax, 56(%rsp)

# Vector C at 64(%rsp) (32 bytes): sign masks (-1, 0, +1, -128, +127, etc.)
movq $0xff0001807f00ff01, %rax
movq %rax, 64(%rsp)
movq $0x800000000001ffff, %rax
movq %rax, 72(%rsp)
movq $0xffffffff00000000, %rax
movq %rax, 80(%rsp)
movq $0x7fffffff80000000, %rax
movq %rax, 88(%rsp)

# Upper-lane sentinel at 96(%rsp) to verify legacy preserves bits 255:128 and VEX.128 zeros them
movq $0xa5a5a5a5a5a5a5a5, %rax
movq %rax, 96(%rsp)
movq %rax, 104(%rsp)
movq %rax, 112(%rsp)
movq %rax, 120(%rsp)

vmovdqu 0(%rsp), %ymm0
vmovdqu 32(%rsp), %ymm1

# Set known status flags and DF=1 to confirm SIMD ops leave all flags unchanged
std
movq $1, %rax
cmpq $2, %rax

# Legacy wrapping add/sub (preserving upper 128 bits of ymm2, testing reg and aligned mem)
vmovdqu 96(%rsp), %ymm2
paddb %xmm1, %xmm2
paddw 32(%rsp), %xmm2
paddq %xmm0, %xmm2
psubb %xmm1, %xmm2
psubw 0(%rsp), %xmm2
psubd %xmm1, %xmm2
psubq 32(%rsp), %xmm2

# VEX 256-bit wrapping add/sub (including unaligned memory 1(%rsp))
vpaddb %ymm1, %ymm0, %ymm3
vpaddw 1(%rsp), %ymm3, %ymm3
vpaddq %ymm1, %ymm3, %ymm3
vpsubb 33(%rsp), %ymm3, %ymm3
vpsubw %ymm0, %ymm3, %ymm3
vpsubd %ymm1, %ymm3, %ymm3
vpsubq 0(%rsp), %ymm3, %ymm3

# Legacy saturating add/sub (signed + unsigned, preserving upper 128 bits of ymm4/ymm5)
vmovdqu 96(%rsp), %ymm4
paddsb %xmm0, %xmm4
paddsw 32(%rsp), %xmm4
psubsb %xmm1, %xmm4
psubsw 0(%rsp), %xmm4

vmovdqu 96(%rsp), %ymm5
paddusb %xmm0, %xmm5
paddusw 32(%rsp), %xmm5
psubusb %xmm1, %xmm5
psubusw 0(%rsp), %xmm5

# VEX 256-bit saturating add/sub (signed + unsigned)
vpaddsb %ymm1, %ymm0, %ymm6
vpaddsw 32(%rsp), %ymm6, %ymm6
vpsubsb %ymm1, %ymm6, %ymm6
vpsubsw 1(%rsp), %ymm6, %ymm6

vpaddusb %ymm1, %ymm0, %ymm7
vpaddusw 32(%rsp), %ymm7, %ymm7
vpsubusb %ymm1, %ymm7, %ymm7
vpsubusw 1(%rsp), %ymm7, %ymm7

# Legacy & VEX 128/256 pavgb / pavgw (testing rounding up and 0xff+0xff)
vmovdqu 96(%rsp), %ymm8
pavgb %xmm0, %xmm8
pavgw 32(%rsp), %xmm8

vmovdqu 96(%rsp), %ymm9
vpavgb %xmm1, %xmm0, %xmm9
vpavgw 33(%rsp), %ymm0, %ymm10
vpavgb %ymm1, %ymm10, %ymm10

# Legacy & VEX 128/256 psignb / psignw / psignd (negative, zero, positive, MIN_INT negation)
vmovdqu 96(%rsp), %ymm14
paddb %xmm0, %xmm14
psignb 64(%rsp), %xmm14
psignw %xmm1, %xmm14
psignd 64(%rsp), %xmm14

vpsignb 64(%rsp), %ymm0, %ymm15
vpsignw %ymm1, %ymm15, %ymm15
vpsignd 65(%rsp), %ymm15, %ymm15

# Legacy & VEX 128/256 pabsb / pabsw / pabsd (including MIN_INT 0x80 / 0x8000 / 0x80000000)
vmovdqu 96(%rsp), %ymm11
pabsb %xmm0, %xmm11
vmovdqu 96(%rsp), %ymm1
pabsd 0(%rsp), %xmm1
paddq %xmm1, %xmm11

vmovdqu 96(%rsp), %ymm0
pabsw 0(%rsp), %xmm0

vmovdqu 96(%rsp), %ymm12
vpabsb 1(%rsp), %xmm12
vpabsw 33(%rsp), %ymm13
vpabsd 1(%rsp), %ymm1

# Restore rsp without modifying status flags or DF
leaq 0x100(%rsp), %rsp
