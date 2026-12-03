# Test: scalar & packed FP <-> FP and FP <-> int32 conversions (legacy SSE2 + VEX 128/256)

subq $0x140, %rsp

# 0..15: f32 [1.5, -2.5, 0x7f800001 (SNaN), 0x4f000000 (2^31 overflow)]
movq $0xc02000003fc00000, %rax
movq %rax, 0(%rsp)
movq $0x4f0000007f800001, %rax
movq %rax, 8(%rsp)

# 16..31: f32 [2.5, -1.5, +inf, -2^31]
movq $0xbfc0000040200000, %rax
movq %rax, 16(%rsp)
movq $0xcf0000007f800000, %rax
movq %rax, 24(%rsp)

# 32..63: f64 [2147483647.5 (2^31-0.5), -3.5, 0x7ff0000000000001 (SNaN), -0.0]
movq $0x41dfffffffe00000, %rax
movq %rax, 32(%rsp)
movq $0xc00c000000000000, %rax
movq %rax, 40(%rsp)
movq $0x7ff0000000000001, %rax
movq %rax, 48(%rsp)
movq $0x8000000000000000, %rax
movq %rax, 56(%rsp)

# 64..95: int32 [0, -1, 0x7fffffff, 0x80000000, 42, -100, 16777217, -16777217]
movq $0xffffffff00000000, %rax
movq %rax, 64(%rsp)
movq $0x800000007fffffff, %rax
movq %rax, 72(%rsp)
movq $0xffffff9c0000002a, %rax
movq %rax, 80(%rsp)
movq $0xfeffffff01000001, %rax
movq %rax, 88(%rsp)

# Unaligned copy of 64..71 at 97(%rsp) and 0..7 at 105(%rsp) for legacy m64 widening tests
movq 64(%rsp), %rax
movq %rax, 97(%rsp)
movq 0(%rsp), %rax
movq %rax, 105(%rsp)

# Sentinel upper lanes pattern at 112..143
movq $0x1122334455667788, %rax
movq %rax, 112(%rsp)
movq $0x99aabbccddeeff00, %rax
movq %rax, 120(%rsp)
movq $0xdeadbeefcafebabe, %rax
movq %rax, 128(%rsp)
movq $0x0123456789abcdef, %rax
movq %rax, 136(%rsp)

vmovups 0(%rsp), %ymm0
vmovups 32(%rsp), %ymm1
vmovups 64(%rsp), %ymm2

# 1. Scalar FP <-> FP: legacy preserves [255:64]/[255:32], VEX copies src1[127:64]/[127:32] and zeroes [255:128]
vmovups 112(%rsp), %ymm3
cvtss2sd 8(%rsp), %xmm3          # unaligned/offset 4B SNaN -> f64 QNaN, preserves [255:64]

vmovups 112(%rsp), %ymm4
cvtsd2ss 48(%rsp), %xmm4         # 8B SNaN (low payload 1) -> f32 QNaN, preserves [255:32]

vmovups 112(%rsp), %ymm5
vcvtss2sd %xmm0, %xmm3, %xmm5    # zeroes [255:128], copies xmm3[127:64]

vmovups 112(%rsp), %ymm6
vcvtsd2ss 40(%rsp), %xmm0, %xmm6 # zeroes [255:128], copies xmm0[127:32]

# 2. Packed same-width FP <-> int32: legacy aligned + upper preserve vs VEX 128/256 unaligned + zeroing
vmovups 112(%rsp), %ymm7
cvtdq2ps 64(%rsp), %xmm7
vcvtdq2ps 68(%rsp), %ymm8        # unaligned 256-bit

vmovups 112(%rsp), %ymm9
cvtps2dq %xmm0, %xmm9            # RNE: 1.5->2, -2.5->-2, SNaN->indef, 2^31->indef
vcvtps2dq 4(%rsp), %ymm10        # unaligned 256-bit

vmovups 112(%rsp), %ymm11
cvttps2dq 0(%rsp), %xmm11        # trunc: 1.5->1, -2.5->-2
vcvttps2dq %ymm0, %ymm12

# Fold first group into stack slots 160..287 to reuse regs cleanly
vmovdqu %ymm3, 160(%rsp)
vmovdqu %ymm4, 192(%rsp)
vmovdqu %ymm5, 224(%rsp)
vmovdqu %ymm6, 256(%rsp)

# 3. Packed widening: legacy unaligned m64 + upper preserve; VEX 128 m64 & VEX 256 xmm/m128
vmovups 112(%rsp), %ymm3
cvtdq2pd 97(%rsp), %xmm3         # UNALIGNED m64 legacy load!

vmovups 112(%rsp), %ymm4
cvtps2pd 105(%rsp), %xmm4        # UNALIGNED m64 legacy load!

vcvtdq2pd %xmm2, %ymm5           # xmm -> ymm
vcvtps2pd 4(%rsp), %ymm6         # unaligned m128 -> ymm

# 4. Packed narrowing: legacy zeroes [127:64] & preserves [255:128]; VEX 128/256 x/y mem & reg
vmovups 112(%rsp), %ymm13
cvtpd2ps 32(%rsp), %xmm13        # aligned m128, zeroes [127:64], preserves [255:128]

vmovups 112(%rsp), %ymm14
cvtpd2dq 32(%rsp), %xmm14        # 2147483647.5 RNE -> 2^31 overflow (indef), -3.5 -> -4

vmovups 112(%rsp), %ymm15
cvttpd2dq %xmm1, %xmm15          # 2147483647.5 trunc -> 2147483647 (0x7fffffff), -3.5 -> -3

# Accumulate legacy narrowing results into ymm7/ymm9/ymm11 before testing VEX narrowing
vpaddd %ymm13, %ymm7, %ymm7
vpaddd %ymm14, %ymm9, %ymm9
vpaddd %ymm15, %ymm11, %ymm11

vmovups 112(%rsp), %ymm13
vcvtpd2psx 36(%rsp), %xmm13      # unaligned 128-bit mem, zeroes [255:64]

vmovups 112(%rsp), %ymm14
vcvtpd2psy 36(%rsp), %xmm14      # unaligned 256-bit mem -> 4 floats in xmm14, zeroes [255:128]

vmovups 112(%rsp), %ymm15
vcvtpd2dqy 32(%rsp), %xmm15      # 256-bit mem -> 4 int32s

vpaddd %ymm13, %ymm8, %ymm8
vpaddd %ymm14, %ymm10, %ymm10
vpaddd %ymm15, %ymm12, %ymm12

vcvtpd2ps %ymm1, %xmm13
vcvtpd2dqx 32(%rsp), %xmm14
vcvttpd2dqy 32(%rsp), %xmm15

# Fold earlier saved ymm3..6 back into ymm0..2 so all results are observable
vpaddd 160(%rsp), %ymm0, %ymm0
vpaddd 192(%rsp), %ymm1, %ymm1
vpaddd 224(%rsp), %ymm2, %ymm2
vpaddd 256(%rsp), %ymm0, %ymm0

addq $0x140, %rsp
