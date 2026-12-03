# Test: F16C half-precision conversions (vcvtph2ps, vcvtps2ph)
# Requires: f16c

subq $0x100, %rsp

# 0..15: f16 [+0.0, -0.0, 1.0, -1.0, +inf, -inf, 0x7c01 (SNaN), 0xfc01 (-SNaN)]
movq $0xbc003c0080000000, %rax
movq %rax, 0(%rsp)
movq $0xfc017c01fc007c00, %rax
movq %rax, 8(%rsp)

# 16..31: f16 [0x0001 (min sub), 0x03ff (max sub), 0x0400 (min norm), 0x7bff (max norm),
#              0x8001 (-min sub), 0xfbff (-max norm), 0x7e00 (QNaN), 0x7fff (QNaN max)]
movq $0x7bff040003ff0001, %rax
movq %rax, 16(%rsp)
movq $0x7fff7e00fbff8001, %rax
movq %rax, 24(%rsp)

# Unaligned copies at 33(%rsp) (16B) for unaligned m64/m128 reads
movq 0(%rsp), %rax
movq %rax, 33(%rsp)
movq 16(%rsp), %rax
movq %rax, 41(%rsp)

vmovups 0(%rsp), %xmm0
vmovups 16(%rsp), %xmm1

# 1. vcvtph2ps: 128-bit (xmm & unaligned m64 -> xmm) and 256-bit (xmm & unaligned m128 -> ymm)
vcvtph2ps %xmm0, %xmm2
vcvtph2ps 33(%rsp), %xmm3        # unaligned m64
vcvtph2ps %xmm0, %ymm4           # xmm -> ymm (8 halfs -> 8 floats)
vcvtph2ps %xmm1, %ymm5
vcvtph2ps 33(%rsp), %ymm6        # unaligned m128 -> ymm

# 2. f32 test vectors at 64..95 for vcvtps2ph:
# [100000.0f (ovf), -100000.0f (-ovf), +1e-10f (unf), -1e-10f (-unf),
#  +0.0f, -0.0f, 0x7f800001 (SNaN low payload), 0xff802001 (-SNaN)]
movq $0xc7c3500047c35000, %rax
movq %rax, 64(%rsp)
movq $0xaedbe6ff2edbe6ff, %rax
movq %rax, 72(%rsp)
movq $0x8000000000000000, %rax
movq %rax, 80(%rsp)
movq $0xff8020017f800001, %rax
movq %rax, 88(%rsp)

vmovups 64(%rsp), %ymm7

# vcvtps2ph: 128-bit reg -> xmm (zeroing [255:64]) across modes 0, 1, 2, 3, 4, 0xf1, 0xff
vmovups 64(%rsp), %ymm8          # preload upper bits to verify [255:64] zeroing
vcvtps2ph $0, %xmm7, %xmm8       # RNE
vcvtps2ph $1, %xmm7, %xmm9       # floor (-inf): +ovf->+max, -unf->-min_sub
vcvtps2ph $2, %xmm7, %xmm10      # ceil (+inf): -ovf->-max, +unf->+min_sub
vcvtps2ph $3, %xmm7, %xmm11      # trunc: +/-ovf->+/-max, +/-unf->+/-0.0
vcvtps2ph $0xf1, %ymm7, %xmm12   # 256-bit, imm8[7:3] ignored -> floor
vcvtps2ph $0xff, %ymm7, %xmm13   # 256-bit, imm8[2]=1 -> MXCSR=RNE, imm8[7:3] ignored

# vcvtps2ph to UNALIGNED memory: 128-bit writes m64, 256-bit writes m128
movq $0xaaaaaaaaaaaaaaaa, %rax
movq %rax, 128(%rsp)
movq %rax, 136(%rsp)
vcvtps2ph $2, %xmm7, 129(%rsp)   # unaligned 8-byte store (bytes 129..136 only!)
vmovups 128(%rsp), %xmm14        # verify exact 8-byte write & untouched neighbor bytes

vcvtps2ph $3, %ymm7, 145(%rsp)   # unaligned 16-byte store
vmovups 145(%rsp), %xmm15

addq $0x100, %rsp
