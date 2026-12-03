# Test: leave/leaveq set rsp := rbp, pop rbp from [rsp], and leave flags unchanged.

subq $64, %rsp

# Outer frame at 48(%rsp): saved rbp = 0x1122334455667788
movabsq $0x1122334455667788, %rax
movq %rax, 48(%rsp)

# Inner frame at 24(%rsp): saved rbp points to outer frame; rsp is 24 bytes below rbp
leaq 48(%rsp), %rbx
movq %rbx, 24(%rsp)
leaq 24(%rsp), %rbp

# Set flags before leave to verify none are modified
subq $1, %rcx
std

leave
movq %rbp, %r8
movq %rsp, %r9

# Edge case: rsp == rbp, using leaveq alias
movq %rbp, %rsp
leaveq
