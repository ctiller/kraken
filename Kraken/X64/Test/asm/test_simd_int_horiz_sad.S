# Test: horizontal integer add/sub, psadbw, mpsadbw/vmpsadbw (128/256 distinct lane imm8), phminposuw/vphminposuw

subq $0x100, %rsp

# Vector A at 0(%rsp) (32 bytes): distinct low and high 128-bit lanes
movq $0x7fff00058000fffe, %rax
movq %rax, 0(%rsp)
movq $0x001000037ff00020, %rax
movq %rax, 8(%rsp)
movq $0x0102030405060708, %rax
movq %rax, 16(%rsp)
movq $0x80007fff10203040, %rax
movq %rax, 24(%rsp)

# Vector B at 32(%rsp) (32 bytes): distinct low and high 128-bit lanes
movq $0x8000ffff00017fff, %rax
movq %rax, 32(%rsp)
movq $0xff0000ff00040009, %rax
movq %rax, 40(%rsp)
movq $0xf0e0d0c0b0a09080, %rax
movq %rax, 48(%rsp)
movq $0x00ff000180017ffe, %rax
movq %rax, 56(%rsp)

# Vector for phminposuw at 64(%rsp): duplicate minimum 0x0007 at word indices 2, 4, 6; unsigned 0x7fff < 0x8000
movq $0xffff00077fff8000, %rax
movq %rax, 64(%rsp)
movq $0x0009000700080007, %rax
movq %rax, 72(%rsp)

# Second phminposuw vector at 80(%rsp): unique minimum at word index 7 (and unaligned test at 81(%rsp))
movq $0x005000400030ffff, %rax
movq %rax, 80(%rsp)
movq $0x0002006000700080, %rax
movq %rax, 88(%rsp)

# Upper-lane sentinel at 96(%rsp)
movq $0x5a5a5a5a5a5a5a5a, %rax
movq %rax, 96(%rsp)
movq %rax, 104(%rsp)
movq %rax, 112(%rsp)
movq %rax, 120(%rsp)

vmovdqu 0(%rsp), %ymm0
vmovdqu 32(%rsp), %ymm1

# Legacy horizontal add/sub (preserving upper 128 bits of ymm2 and ymm3)
vmovdqu 96(%rsp), %ymm2
phaddw %xmm0, %xmm2
phaddd 32(%rsp), %xmm2
phaddsw %xmm1, %xmm2

vmovdqu 96(%rsp), %ymm3
phsubw %xmm0, %xmm3
phsubd 32(%rsp), %xmm3
phsubsw %xmm1, %xmm3

# VEX 256-bit horizontal add/sub (per 128-bit lane, plus VEX 128-bit zeroing upper bits)
vphaddw %ymm1, %ymm0, %ymm4
vphaddd 33(%rsp), %ymm4, %ymm4
vphaddsw %ymm1, %ymm4, %ymm4

vphsubw %ymm1, %ymm0, %ymm5
vphsubd 1(%rsp), %ymm5, %ymm5
vphsubsw %ymm0, %ymm5, %ymm5

vmovdqu 96(%rsp), %ymm6
vphsubsw %xmm1, %xmm0, %xmm6

# psadbw (legacy preserves upper 128 bits) and vpsadbw (256-bit with unaligned mem)
vmovdqu 96(%rsp), %ymm7
psadbw 32(%rsp), %xmm7
vpsadbw %ymm1, %ymm0, %ymm8
vpsadbw 33(%rsp), %ymm0, %ymm9

# mpsadbw (legacy SSE: imm8=0x05 -> blk1_off=4, blk2_off=4; imm8=0xfa -> high bits ignored, blk1_off=0, blk2_off=8)
vmovdqu 96(%rsp), %ymm10
mpsadbw $0x05, %xmm1, %xmm10
mpsadbw $0xfa, 32(%rsp), %xmm10

# vmpsadbw 128-bit (zeros upper 128 bits)
vmovdqu 96(%rsp), %ymm11
vmpsadbw $0x06, 33(%rsp), %xmm0, %xmm11

# vmpsadbw 256-bit with distinct low/high 128-bit lane imm8 bits:
# 0x31 = 0b00_1_10_0_01: low lane blk1=0, blk2=4; high lane blk1=4, blk2=8
vmpsadbw $0x31, %ymm1, %ymm0, %ymm12
# 0xde = 0b11_0_11_1_10: low lane blk1=4, blk2=8; high lane blk1=0, blk2=12; ignored bits 7:6 set
vmpsadbw $0xde, 33(%rsp), %ymm0, %ymm13

# phminposuw (legacy preserves upper 128 bits, duplicate min 0x0007 -> first index 2)
vmovdqu 96(%rsp), %ymm14
phminposuw 64(%rsp), %xmm14

# vphminposuw (VEX 128-bit zeros upper 128 bits: min at index 7, duplicate min -> index 2, unaligned mem)
vmovdqu 96(%rsp), %ymm15
vphminposuw 80(%rsp), %xmm15
vmovdqu 96(%rsp), %ymm0
vphminposuw 64(%rsp), %xmm0
vmovdqu 96(%rsp), %ymm1
vphminposuw 81(%rsp), %xmm1

leaq 0x100(%rsp), %rsp
