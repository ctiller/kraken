# Test crc32 (SSE4.2 CRC-32C / Castagnoli) instructions
# Tests: crc32b/w/l/q from register and memory into 32-bit and 64-bit
# destinations, upper 32-bit ignoring & zeroing on 64-bit dst, %ah source,
# unaligned memory, base-register aliasing, and flags preservation.

# Seed status flags (CF=1, AF=1, SF=1, PF=1) and verify crc32 leaves them unchanged
movq $0, %r15
subq $1, %r15

# Store test data on the stack
movq $0x0102030405060708, %rax
movq %rax, -8(%rsp)
movq $0xDEADBEEFCAFEBABE, %rax
movq %rax, -16(%rsp)

# ----- crc32b reg (including %ah) & mem into 32-bit dst -----
movq $0xFFFFFFFF12345678, %rax
crc32b %al, %eax                  # upper 32 bits zeroed
crc32b %ah, %eax                  # high-byte register source
movq $0xAAAAAAAA00000000, %rbx
crc32b -8(%rsp), %ebx
crc32b -7(%rsp), %ebx

# ----- crc32w reg & mem into 32-bit dst -----
movq $0xBBBBBBBB11223344, %rcx
crc32w %cx, %ecx
crc32w -8(%rsp), %ecx

# ----- crc32l reg & mem into 32-bit dst -----
movq $0xCCCCCCCC55667788, %rdx
crc32l %edx, %edx
crc32l -16(%rsp), %edx

# ----- crc32b reg & mem into 64-bit dst (ignores & zeroes upper 32 bits) -----
movq $0xCAFEBABE12345678, %rsi
movq $0x9988776655443322, %r8
crc32b %r8b, %rsi
movq $0x123456789ABCDEF0, %r9
crc32b -8(%rsp), %r9

# ----- crc32q reg & mem into 64-bit dst (ignores & zeroes upper 32 bits) -----
movq $0xFEEDFACE87654321, %rdi
crc32q %r8, %rdi
movq $0xABCDEF0123456789, %r10
crc32q -16(%rsp), %r10

# ----- Standard CRC-32C check value for ASCII "123456789" (0xe3069283) -----
# "12345678" in little-endian = 0x3837363534333231, '9' = 0x39
movq $0x3837363534333231, %r11
movq $0x12345678FFFFFFFF, %r12    # upper 32 bits must be ignored and zeroed
crc32q %r11, %r12
movq $0x39, %r13
crc32b %r13b, %r12                # r12 = ~0xe3069283 & 0xffffffff = 0x1cf96d7c

# ----- Base register aliasing & unaligned memory -----
leaq -13(%rsp), %r14
crc32q (%r14), %r14
