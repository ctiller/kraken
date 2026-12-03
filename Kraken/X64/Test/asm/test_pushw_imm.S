# Test: 16-bit immediate push decrements rsp by 2 and round-trips through Intel syntax.

pushw $42
pushw $-1
pushw $0x1234
movq %rsp, %r8
popw %ax
popw %bx
popw %cx
