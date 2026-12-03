# Test: pushf/pushfq and popf/popfq save and restore status flags and DF.

# Initial RFLAGS after reset: reserved bit 1 and IF (bit 9) -> 0x202
pushfq
popq %r8

# Set all modeled flags (CF, PF, AF, ZF, SF, DF, OF -> 0xed7)
pushq $0xed7
popfq
pushf
popq %r9

# Verify CF is live for arithmetic
movq $0, %r10
adcq $0, %r10

# Mixed flags (CF, ZF, DF, OF -> 0xc41, reads back with 0x202 as 0xe43)
pushq $0xc41
popfq
pushfq
popq %r11

# Clear all flags (IF stays 1 in user mode -> 0x202)
pushq $0
popf
pushfq
popq %r12

# Verify DF set by std is observed by pushfq (0x602)
std
pushfq
popq %r13

# All user-ignored bits set alongside modeled flags (every bit except TF/NT/AC/ID: 0xffffffffffdbbeff) -> 0xed7
movq $-0x244101, %rax
pushq %rax
popfq
pushfq
popq %r14

# Only ignored bits set (bits 3,5,12,13,15,16,17,19,20, IF=0) -> 0x202
pushq $0x1bb028
popfq
pushfq
popq %r15

# Leave a non-trivial final flag state (CF, PF, AF, ZF, DF set; SF, OF clear)
pushq $0x455
popfq
