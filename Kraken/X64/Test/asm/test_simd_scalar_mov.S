# Test: scalar FP moves (movss, movsd, vmovss, vmovsd 2-op & 3-op)
# Verifies reg-reg merge, unaligned 4/8-byte mem load/store, upper-bit preservation vs zeroing, and unchanged flags.

subq $0x80, %rsp

# Initialize stack pattern (stack starts filled with 0xff)
movq $0x0123456789abcdef, %rax
movq %rax, 0(%rsp)
movq $0xfedcba9876543210, %rbx
movq %rbx, 8(%rsp)
movq $0x1122334455667788, %rcx
movq %rcx, 16(%rsp)
movq $0xaabbccddeeff0011, %rdx
movq %rdx, 24(%rsp)

# Pre-fill ymm0..ymm9 with all 256 bits non-zero
vmovdqu 0(%rsp), %ymm0
vmovdqu 0(%rsp), %ymm1
vmovdqu 0(%rsp), %ymm2
vmovdqu 0(%rsp), %ymm3
vmovdqu 0(%rsp), %ymm4
vmovdqu 0(%rsp), %ymm5
vmovdqu 0(%rsp), %ymm6
vmovdqu 0(%rsp), %ymm7
vmovdqu 0(%rsp), %ymm8
vmovdqu 0(%rsp), %ymm9

# Distinct source values in xmm10, xmm11
movq $0xdeadbeefcafebabe, %r8
movq %r8, 32(%rsp)
movq $0x0badf00d1337c0de, %r9
movq %r9, 40(%rsp)
vmovdqu 32(%rsp), %ymm10
vmovdqu 16(%rsp), %ymm11

# Store buffers filled with 0x55 sentinel bytes to verify exact 4-byte / 8-byte store width
movq $0x5555555555555555, %r10
movq %r10, 64(%rsp)
movq %r10, 72(%rsp)
movq %r10, 80(%rsp)
movq %r10, 88(%rsp)
movq %r10, 96(%rsp)
movq %r10, 104(%rsp)

# Legacy movss reg->reg: merges [31:0], keeps [255:32]
movss %xmm10, %xmm0
# Legacy movss mem->reg (unaligned +1): loads 4 bytes, zeroes [127:32], keeps [255:128]
movss 33(%rsp), %xmm1
# Legacy movsd reg->reg: merges [63:0], keeps [255:64]
movsd %xmm10, %xmm2
# Legacy movsd mem->reg (unaligned +3): loads 8 bytes, zeroes [127:64], keeps [255:128]
movsd 35(%rsp), %xmm3

# VEX 2-op vmovss mem->reg (unaligned +1): loads 4 bytes, zeroes [255:32]
vmovss 33(%rsp), %xmm4
# VEX 2-op vmovsd mem->reg (unaligned +3): loads 8 bytes, zeroes [255:64]
vmovsd 35(%rsp), %xmm5

# VEX 3-op vmovss reg, reg, reg: dst[31:0]=src2[31:0], dst[127:32]=src1[127:32], dst[255:128]=0
vmovss %xmm10, %xmm11, %xmm6
# VEX 3-op vmovsd reg, reg, reg: dst[63:0]=src2[63:0], dst[127:64]=src1[127:64], dst[255:128]=0
vmovsd %xmm10, %xmm11, %xmm7
# VEX 3-op aliasing dst == src1 and dst == src2
vmovss %xmm10, %xmm8, %xmm8
vmovsd %xmm9, %xmm11, %xmm9

# Stores at unaligned offsets (+1 and +3), then read surrounding quadwords into GPRs
movss %xmm10, 65(%rsp)
movsd %xmm10, 75(%rsp)
vmovss %xmm10, 89(%rsp)
vmovsd %xmm10, 97(%rsp)

movq 64(%rsp), %r12
movq 72(%rsp), %r13
movq 80(%rsp), %r14
movq 88(%rsp), %r15
movq 96(%rsp), %rsi
movq 104(%rsp), %rdi

# Set flags and verify final scalar move leaves all flags unchanged
movq $1, %rax
cmpq $2, %rax
vmovss %xmm10, %xmm11, %xmm12
