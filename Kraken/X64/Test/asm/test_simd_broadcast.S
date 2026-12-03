# Test: VEX broadcasts (vpbroadcastb/w/d/q, vbroadcastss/sd, vbroadcasti128/f128)
# from %xmm registers and unaligned narrow memory operands.

subq $0x40, %rsp

movq $0x8877665544332211, %rax
movq %rax, 1(%rsp)
movq $0xffeeddccbbaa9900, %rax
movq %rax, 9(%rsp)
movq $0x123456789abcdef0, %rax
movq %rax, 23(%rsp)
movq $0x0fedcba987654321, %rax
movq %rax, 31(%rsp)

vmovdqu 1(%rsp), %xmm0
vmovdqu 23(%rsp), %ymm1

# Pre-dirty %ymm2..%ymm6 to confirm 128-bit VEX broadcasts zero upper 128 bits
vmovdqu %ymm1, %ymm2
vpbroadcastb %xmm0, %xmm2
vpbroadcastb 1(%rsp), %ymm3

vmovdqu %ymm1, %ymm4
vpbroadcastw %xmm0, %xmm4
vpbroadcastw 3(%rsp), %ymm5

vmovdqu %ymm1, %ymm6
vpbroadcastd %xmm0, %xmm6
vpbroadcastd 5(%rsp), %ymm7

vpbroadcastq %xmm0, %xmm8
vpbroadcastq 7(%rsp), %ymm9

vbroadcastss %xmm0, %xmm10
vbroadcastss 5(%rsp), %ymm11

vbroadcastsd %xmm0, %ymm12
vbroadcastsd 7(%rsp), %ymm13

vbroadcasti128 1(%rsp), %ymm14
vbroadcastf128 23(%rsp), %ymm15

addq $0x40, %rsp
