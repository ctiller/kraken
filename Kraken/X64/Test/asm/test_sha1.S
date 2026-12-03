# Test: SHA-1 instructions (sha1msg1, sha1msg2, sha1nexte, sha1rnds4)
# Requires: avx, sha_ni

subq $0x60, %rsp
# Initial SHA-1 state (A, B, C, D from top dword down) and upper-lane sentinel.
movq $0x98badcfe10325476, %rax
movq %rax, 0(%rsp)
movq $0x67452301efcdab89, %rax
movq %rax, 8(%rsp)
movq $0xdeadbeefcafebabe, %rax
movq %rax, 16(%rsp)
movq $0x0123456789abcdef, %rax
movq %rax, 24(%rsp)
# Message words.
movq $0x6162638000000000, %rax
movq %rax, 32(%rsp)
movq $0x1122334455667788, %rax
movq %rax, 40(%rsp)
movq $0x87654321fedcba98, %rax
movq %rax, 48(%rsp)
movq $0x0f1e2d3c4b5a6978, %rax
movq %rax, 56(%rsp)

# Preserve upper YMM bits on legacy SSE sha1msg1.
vmovdqu 0(%rsp), %ymm0
movdqa 32(%rsp), %xmm1
sha1msg1 %xmm1, %xmm0

# sha1msg1 memory source.
movdqa 0(%rsp), %xmm2
sha1msg1 32(%rsp), %xmm2

# sha1msg2 reg and mem.
movdqa 32(%rsp), %xmm3
movdqa 48(%rsp), %xmm4
sha1msg2 %xmm4, %xmm3
movdqa 32(%rsp), %xmm5
sha1msg2 48(%rsp), %xmm5

# sha1nexte reg and mem.
movdqa 0(%rsp), %xmm6
sha1nexte %xmm4, %xmm6
movdqa 0(%rsp), %xmm7
sha1nexte 48(%rsp), %xmm7

# sha1rnds4 across all four round functions (imm[1:0] = 0..3) and ignored upper imm bits.
movdqa 0(%rsp), %xmm8
sha1rnds4 $0, %xmm1, %xmm8
movdqa 0(%rsp), %xmm9
sha1rnds4 $1, %xmm1, %xmm9
movdqa 0(%rsp), %xmm10
sha1rnds4 $2, %xmm1, %xmm10
movdqa 0(%rsp), %xmm11
sha1rnds4 $3, %xmm1, %xmm11
movdqa 0(%rsp), %xmm12
sha1rnds4 $0xfc, 32(%rsp), %xmm12
movdqa 0(%rsp), %xmm13
sha1rnds4 $0x85, 32(%rsp), %xmm13
movdqa 0(%rsp), %xmm14
sha1rnds4 $0xfe, 32(%rsp), %xmm14
movdqa 0(%rsp), %xmm15
sha1rnds4 $0xff, 32(%rsp), %xmm15

addq $0x60, %rsp
