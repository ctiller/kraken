# Test: scalar FP <-> GPR conversions (cvt{,t}s{s,d}2si, cvtsi2s{s,d}, and VEX forms)

subq $0x100, %rsp

# 0..15: f32 [2.5, -2.5, 2^31 (0x4f000000), -2^31 (0xcf000000)]
movq $0xc020000040200000, %rax
movq %rax, 0(%rsp)
movq $0xcf0000004f000000, %rax
movq %rax, 8(%rsp)

# 16..47: f64 [2147483647.5 (2^31-0.5), -2147483648.5, 2^63 (0x43e0000000000000), -2^63 (0xc3e0000000000000)]
movq $0x41dfffffffe00000, %rax
movq %rax, 16(%rsp)
movq $0xc1e0000000100000, %rax
movq %rax, 24(%rsp)
movq $0x43e0000000000000, %rax
movq %rax, 32(%rsp)
movq $0xc3e0000000000000, %rax
movq %rax, 40(%rsp)

# 48..63: f64 [2^63 - 1024 (max exact int64 in f64), SNaN]
movq $0x43dfffffffffffff, %rax
movq %rax, 48(%rsp)
movq $0x7ff0000000000001, %rax
movq %rax, 56(%rsp)

# 64..79: int64 values for cvtsi2ss/sd (including low dword != full qword for unsuffixed mem test)
movq $0x0000000100000003, %rax   # low32 = 3, full64 = 2^32 + 3
movq %rax, 64(%rsp)
movq $0x7ffffffffffffe00, %rax   # 2^63 - 512: tie-to-even -> 2^63 in f64
movq %rax, 72(%rsp)
movq $0x7ffffffffffffa00, %rax   # 2^63 - 1536: tie-to-even -> 2^63 - 2048 in f64
movq %rax, 80(%rsp)

# Sentinel pattern for legacy preservation vs VEX zeroing
movq $0x1122334455667788, %rax
movq %rax, 96(%rsp)
movq $0x99aabbccddeeff00, %rax
movq %rax, 104(%rsp)
movq $0xdeadbeefcafebabe, %rax
movq %rax, 112(%rsp)
movq $0x0123456789abcdef, %rax
movq %rax, 120(%rsp)

vmovups 0(%rsp), %xmm0
vmovups 16(%rsp), %xmm1

# Preload GPRs with non-zero high halves to verify 32-bit zero-extension
movq $0xffffffffffffffff, %rax
movq $0xffffffffffffffff, %rbx
movq $0xffffffffffffffff, %rcx
movq $0xffffffffffffffff, %rdx
movq $0xffffffffffffffff, %rsi
movq $0xffffffffffffffff, %rdi

# 1. FP -> GPR (32-bit and 64-bit, reg and unaligned/offset mem, optional l/q suffixes)
cvtss2sil %xmm0, %eax            # 2.5 -> 2, zeroes upper 32 bits of rax
cvttss2si 4(%rsp), %ebx          # -2.5 -> -2 (0xfffffffe), zeroes upper 32 bits of rbx
cvtss2siq 8(%rsp), %r8           # 2^31 -> exact 0x80000000 in 64-bit!
vcvtss2si 8(%rsp), %ecx          # 2^31 -> indef 0x80000000 in 32-bit, zero-extended!
vcvttss2si 12(%rsp), %r9         # -2^31 -> -2147483648 (0xffffffff80000000)

cvtsd2si 16(%rsp), %edx          # 2^31 - 0.5 RNE -> 2^31 overflow -> indef 0x80000000
cvttsd2sil 16(%rsp), %esi        # 2^31 - 0.5 trunc -> 0x7fffffff
vcvtsd2siq 48(%rsp), %r10        # 2^63 - 1024 exact -> 0x7ffffffffffffc00
vcvttsd2si 32(%rsp), %r11        # 2^63 overflow -> 0x8000000000000000
cvtsd2si 40(%rsp), %r12          # -2^63 exact -> 0x8000000000000000
vcvtsd2si 56(%rsp), %r13         # SNaN -> 0x8000000000000000
vcvttsd2si %xmm1, %r14           # 2^31 - 0.5 trunc -> 2147483647 (64-bit)
cvtsd2si 24(%rsp), %edi          # -2^31 - 0.5 RNE -> -2^31 (0x80000000)

# 2. GPR/mem -> FP: legacy preserves [255:32]/[255:64]; VEX copies src1 and zeroes [255:128]
movq 72(%rsp), %r15
vmovups 96(%rsp), %ymm2
cvtsi2ss %eax, %xmm2             # r32 -> f32, preserves [255:32]

vmovups 96(%rsp), %ymm3
cvtsi2ss %r15, %xmm3             # large int64 -> f32 (rounds to 2^63)

vmovups 96(%rsp), %ymm4
cvtsi2ss 64(%rsp), %xmm4         # unsuffixed mem defaults to 32-bit (= 3.0f, NOT 2^32+3)

vmovups 96(%rsp), %ymm5
cvtsi2ssl 64(%rsp), %xmm5        # explicit l-suffix mem (= 3.0f)

vmovups 96(%rsp), %ymm6
cvtsi2ssq 64(%rsp), %xmm6        # explicit q-suffix mem (= (2^32+3)f)

vmovups 96(%rsp), %ymm7
cvtsi2sdq 72(%rsp), %xmm7        # 2^63 - 512 -> 2^63 (tie-to-even)

vmovups 96(%rsp), %ymm8
cvtsi2sd 80(%rsp), %xmm8         # unsuffixed mem (32-bit low dword of 80(%rsp))

vmovups 96(%rsp), %ymm9
cvtsi2sdq 80(%rsp), %xmm9        # 2^63 - 1536 -> 2^63 - 2048 (tie-to-even)

vmovups 96(%rsp), %ymm10
vcvtsi2ss 64(%rsp), %xmm2, %xmm10    # unsuffixed mem (32-bit), zeroes [255:128]

vmovups 96(%rsp), %ymm11
vcvtsi2ssq 64(%rsp), %xmm2, %xmm11   # 64-bit mem, zeroes [255:128]

vmovups 96(%rsp), %ymm12
vcvtsi2sdl 64(%rsp), %xmm7, %xmm12   # 32-bit mem -> f64

vmovups 96(%rsp), %ymm13
vcvtsi2sdq 72(%rsp), %xmm7, %xmm13   # 64-bit mem -> f64

vcvtsi2ss %r15, %xmm0, %xmm14
vcvtsi2sd %r15, %xmm1, %xmm15

addq $0x100, %rsp
