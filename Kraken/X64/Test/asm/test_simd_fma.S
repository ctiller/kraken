# Test: FMA3 fused multiply-add instructions (128-bit and 256-bit)
# Requires: fma

subq $0x100, %rsp

# Stack layout of IEEE-754 test vectors:
# 0..15:  f32 [1.5, -2.0, 1+2^-23, 2^-149 (min subnormal)]
movq $0xc00000003fc00000, %rax
movq %rax, 0(%rsp)
movq $0x000000013f800001, %rax
movq %rax, 8(%rsp)

# 16..31: f32 [1+2^-23, 1-2^-24, -0.0, +inf]
movq $0x3f7fffff3f800001, %rax
movq %rax, 16(%rsp)
movq $0x7f80000080000000, %rax
movq %rax, 24(%rsp)

# 32..47: f32 [1+2^-22, 2^-126, +0.0, -inf]
movq $0x008000003f800002, %rax
movq %rax, 32(%rsp)
movq $0xff80000000000000, %rax
movq %rax, 40(%rsp)

# 48..63: f64 [max_f64, 1/3]
movq $0x7fefffffffffffff, %rax
movq %rax, 48(%rsp)
movq $0x3fd5555555555555, %rax
movq %rax, 56(%rsp)

# 64..79: f64 [2.0, -3.5]
movq $0x4000000000000000, %rax
movq %rax, 64(%rsp)
movq $0xc00c000000000000, %rax
movq %rax, 72(%rsp)

# 80..95: f32 NaN/specials [q1, s2, 0.0, 1.0]
movq $0x7f8000027fc00001, %rax
movq %rax, 80(%rsp)
movq $0x3f80000000000000, %rax
movq %rax, 88(%rsp)

# 96..111: f32 NaN/specials [q2, 1.0, +inf, s3]
movq $0x3f8000007fc00002, %rax
movq %rax, 96(%rsp)
movq $0x7f8000037f800000, %rax
movq %rax, 104(%rsp)

# 112..127: f32 NaN/specials [q3, q3, q3, nq1]
movq $0x7fc000037fc00003, %rax
movq %rax, 112(%rsp)
movq $0xffc000017fc00003, %rax
movq %rax, 120(%rsp)

# Load base vectors
vmovups 0(%rsp), %xmm1
vmovups 16(%rsp), %xmm2
vmovups 32(%rsp), %xmm3
vmovups 48(%rsp), %xmm4
vmovups 64(%rsp), %xmm5
vmovups 0(%rsp), %ymm6
vmovups 16(%rsp), %ymm7

# Packed single-precision: all kinds & orders (reg and unaligned mem)
# vfmadd231ps: single rounding + subnormal + signed zero + inf
vmovups %xmm3, %xmm8
vfmadd231ps %xmm2, %xmm1, %xmm8

# vfmsub132ps: single rounding cancellation `(1+2^-23)^2 - (1+2^-22) = 2^-46`
vmovups %xmm2, %xmm9
vfmsub132ps 16(%rsp), %xmm3, %xmm9

# vfnmadd213ps with unaligned memory offset (4 bytes into buffer)
vmovups %xmm1, %xmm10
vfnmadd213ps 4(%rsp), %xmm2, %xmm10

# vfnmsub231ps with 256-bit YMM registers
vmovups %ymm6, %ymm11
vfnmsub231ps %ymm7, %ymm6, %ymm11

# Alternating vfmaddsub & vfmsubadd (256-bit YMM, reg and mem)
vmovups %ymm6, %ymm12
vfmaddsub213ps %ymm7, %ymm6, %ymm12

vmovups %ymm7, %ymm13
vfmsubadd132pd 48(%rsp), %ymm6, %ymm13

# Packed double-precision: overflow cancellation `max_f64 * 2.0 - max_f64 = max_f64`
vmovups %xmm4, %xmm14
vfmsub213pd 48(%rsp), %xmm5, %xmm14

# Scalar ss & sd: verify lane-0 update, [127:32]/[127:64] preservation, and [255:128] zeroing,
# plus unaligned 4-byte / 8-byte memory loads.
vmovups %ymm6, %ymm0
vfmadd132ss 20(%rsp), %xmm2, %xmm0

vmovups %ymm7, %ymm15
vfnmsub231sd 52(%rsp), %xmm4, %xmm15

# NaN propagation priority across 132, 213, 231 (including 0 * inf + QNaN/SNaN and fnmsub NaN sign)
vmovups 80(%rsp), %xmm1
vmovups 96(%rsp), %xmm2
vmovups 112(%rsp), %xmm3

vmovups %xmm1, %xmm4
vfmadd132ps %xmm3, %xmm2, %xmm4

vmovups %xmm1, %xmm5
vfmadd213ps %xmm3, %xmm2, %xmm5

vmovups %xmm1, %xmm6
vfnmsub231ps %xmm3, %xmm2, %xmm6

# Register aliasing: dst == src2
vmovups 0(%rsp), %xmm7
vfmadd231ps %xmm7, %xmm7, %xmm7

addq $0x100, %rsp
