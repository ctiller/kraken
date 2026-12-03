# Test: SSE4.1 / AVX floating-point rounding (round{ps,pd,ss,sd}, vround{ps,pd,ss,sd})

subq $0x100, %rsp

# 0..31: f32 [1.5, -0.3, -0.0, 0x7f800001 (SNaN), 2.5, -2.5, +0.3, -inf]
movq $0xbe99999a3fc00000, %rax
movq %rax, 0(%rsp)
movq $0x7f80000180000000, %rax
movq %rax, 8(%rsp)
movq $0xc020000040200000, %rax
movq %rax, 16(%rsp)
movq $0xff8000003e99999a, %rax
movq %rax, 24(%rsp)

# 32..63: f64 [1.5, -0.3, -0.0, 0xfff0000000000001 (-SNaN)]
movq $0x3ff8000000000000, %rax
movq %rax, 32(%rsp)
movq $0xbfd3333333333333, %rax
movq %rax, 40(%rsp)
movq $0x8000000000000000, %rax
movq %rax, 48(%rsp)
movq $0xfff0000000000001, %rax
movq %rax, 56(%rsp)

# Sentinel upper lanes pattern at 64..95
movq $0x1122334455667788, %rax
movq %rax, 64(%rsp)
movq $0x99aabbccddeeff00, %rax
movq %rax, 72(%rsp)
movq $0xdeadbeefcafebabe, %rax
movq %rax, 80(%rsp)
movq $0x0123456789abcdef, %rax
movq %rax, 88(%rsp)

vmovups 0(%rsp), %ymm0
vmovups 32(%rsp), %ymm1

# 1. Legacy packed roundps / roundpd (aligned mem + reg, preserves [255:128])
vmovups 64(%rsp), %ymm2
roundps $0, 0(%rsp), %xmm2       # RNE: 1.5->2.0, -0.3->-0.0, -0.0->-0.0, SNaN->QNaN

vmovups 64(%rsp), %ymm3
roundps $1, %xmm0, %xmm3         # floor: 1.5->1.0, -0.3->-1.0

vmovups 64(%rsp), %ymm4
roundpd $2, 32(%rsp), %xmm4      # ceil: 1.5->2.0, -0.3->-0.0

vmovups 64(%rsp), %ymm5
roundpd $3, %xmm1, %xmm5         # trunc: 1.5->1.0, -0.3->-0.0

# 2. VEX packed vroundps / vroundpd (128 & 256-bit, unaligned mem, precision-suppress bit 3 & MXCSR bit 2)
vroundps $8, %xmm0, %xmm6        # RNE + suppress-P, zeroes [255:128]
vroundps $9, 4(%rsp), %ymm7      # floor + suppress-P, unaligned 256-bit mem
vroundps $10, %ymm0, %ymm8       # ceil + suppress-P
vroundps $12, %ymm0, %ymm9       # MXCSR (RNE) + suppress-P

vroundpd $1, %ymm1, %ymm10       # floor 256-bit
vroundpd $11, 40(%rsp), %xmm11   # trunc + suppress-P, unaligned 128-bit mem

# 3. Legacy scalar roundss / roundsd (unaligned 4B/8B mem, preserves [255:32]/[255:64])
vmovups 64(%rsp), %ymm12
roundss $1, 4(%rsp), %xmm12      # -0.3f -> -1.0f, preserves [255:32]

vmovups 64(%rsp), %ymm13
roundsd $2, 40(%rsp), %xmm13     # -0.3d -> -0.0d, preserves [255:64]

# 4. VEX scalar vroundss / vroundsd (3-op, copies src1[127:32]/[127:64], zeroes [255:128])
vmovups 64(%rsp), %ymm14
vroundss $3, 16(%rsp), %xmm0, %xmm14  # 2.5f -> 2.0f, copies xmm0[127:32], zeroes [255:128]

vmovups 64(%rsp), %ymm15
vroundsd $4, 56(%rsp), %xmm1, %xmm15  # -SNaN -> -QNaN via MXCSR mode, copies xmm1[127:64], zeroes [255:128]

addq $0x100, %rsp
