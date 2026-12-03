module

/-
  Round-trip tests for the AT&T printer: `parse (toATT p) = .ok p` for programs
  `p` produced by `parse`.
-/

import Kraken.X64.Parser
meta import Kraken.X64.Parser
import Kraken.X64.PrintATT
meta import Kraken.X64.PrintATT
import Kraken.X64.Semantics
meta import Kraken.X64.Semantics

open Lean Meta Kraken.X64 Kraken.X64.Parser Kraken.Parser

/-- `s` parses, and printing the result then re-parsing gives the same program. -/
def roundtrips (s : String) : MetaM Bool := do
  let p ← Meta.parse s
  let p' ← Meta.parse (toATT p)
  return p' == p

/-- clang `-O2` output for `switch (x) { case 0: return 10; case 1: return 20; case 2: return 30;
default: return 0; }`, with its jump table behind the code. -/
def jumpTable : String :=
  "sel:\n  cmpl $2, %edi\n  ja .Ldefault\n  movl %edi, %eax\n  leaq .LJTI0_0(%rip), %rcx\n  movslq (%rcx,%rax,4), %rax\n  addq %rcx, %rax\n  jmp %rax\n.Lcase0:\n  movl $10, %eax\n  ret\n.Lcase1:\n  movl $20, %eax\n  ret\n.Lcase2:\n  movl $30, %eax\n  ret\n.Ldefault:\n  xorl %eax, %eax\n  ret\n  .align 4\n.LJTI0_0:\n  .long .Lcase0 - .LJTI0_0\n  .long .Lcase1 - .LJTI0_0\n  .long .Lcase2 - .LJTI0_0\n"

/-- One line per `Operation`/`AvxOperation` constructor and operand form. -/
def corpus : List String := [
  -- data movement, all widths and operand kinds
  "movq $42, %rax", "movl $-1, %r9d", "movw %ax, %r15w", "movb %ah, %sil",
  "movabsq $0xFFFFFFFFFFFFFFFF, %rdx", "movq $-9223372036854775808, %rdx",
  "movq sym, %rax", "movq $sym+8, %rax", "movq sym-4(%rax), %rcx", "addq 16, %rax", "pushq sym",
  "movq 8(%rsp), %rax", "movq %rax, -16(%rbp,%rcx,8)",
  "movb $1, (%eax)", "movl %eax, 4(%r8d,%r9d,2)", "movq (%rax,%rbx), %rcx",
  "movq 8(%rip), %rax", "movsx %al, %ecx", "movzx %bx, %rdx", "movsbq %al, %rax",
  "movzwl %cx, %edx", "movsbl (%rsp), %ecx", "movzwq 8(%rax), %rdx", "movslq (%rax), %rbx",
  "movsxd %eax, %rbx", "pushq %rbx", "pushq $7", "pushw (%rsp)", "popq %rax", "popq 8(%rsp)",
  "sete %al", "setnz 3(%rsp)", "setb %dh", "setae %bl", "seta %cl", "setbe %al",
  "setl %al", "setle %al", "seto %al", "setno %al", "sets %al", "setns %al",
  "setp %al", "setnp %al", "setge %al", "setg %al",
  "cmovz %rax, %rbx", "cmovl (%rsp), %ecx", "cmovge %rax, %rbx", "cmovg (%rsp), %ecx",
  "movsb", "movsq", "rep movsb", "rep movsl", "stosw", "rep stosb", "rep stosq",
  "addr32 movsb", "addr32 rep movsq", "addr32 stosl", "addr32 rep stosw",
  -- arithmetic
  "leaq 8(%rax,%rbx,4), %rcx", "leal (%eax), %ecx", "lea sym(%rip), %rax",
  "leaq (,%rax,8), %rdx", "movq 16(,%rcx,4), %rax", "leal sym(,%ebx,2), %ecx",
  "addq $1, %rax", "addb %al, (%rsp)", "adcl (%rsp), %eax", "adcx %rax, %rbx",
  "adox (%rsp), %ecx", "incq %rax", "incb (%rsp)", "decw %ax", "negl %eax",
  "subq %rax, %rbx", "sbbb $1, %al", "cmpq $0, (%rsp)", "cmpl %eax, %ebx",
  "mulq %rbx", "mulb (%rsp)", "mulx %rax, %rbx, %rcx", "mulxl (%rsp), %eax, %ebx",
  "imulq %rbx", "imulw %ax, %bx", "imulq (%rsp), %rbx", "imulq $3, %rax, %rbx",
  "imull $-3, (%rsp), %eax",
  -- bitwise
  "testq $1, %rax", "testb %al, (%rsp)", "andq %rax, %rbx", "notq %rax",
  "orw $5, %ax", "xorl %eax, %eax",
  "shlq %rax", "shlq $3, %rax", "shlb %cl, (%rsp)", "salq $1, %rax",
  "shrw $2, %ax", "sarl %cl, %eax", "shldq $4, %rax, %rbx", "shrd %cl, %ax, (%rsp)",
  "rolq $1, %rax", "rorb %cl, %al", "rclq $1, %rax", "rcrl %cl, (%rsp)",
  "bswap %eax", "bswapq %rax",
  -- flag control
  "cld", "std",
  -- control flow
  "foo:\n  jmp foo", "je foo", "jne .L1", "jb foo", "jae foo", "ja foo", "jbe foo",
  "jl foo", "jle foo", "call foo", "call %rax", "jmp %rax",
  "jmp 8(%rax)", "call (%rsp)", "ret", "nop", "nop 5", ".align 16", ".align 16, 0x90",
  "a:\nb: ret\n\nc:",
  -- AVX
  "movups %xmm0, %xmm1", "vmovups (%rsp), %ymm2", "vmovups %zmm31, 64(%rsp)",
  "movaps %xmm3, %xmm4", "addps (%rax), %xmm5", "subps %xmm6, %xmm7",
  "movdqu (%rsp), %xmm0", "movdqa %xmm1, 16(%rsp)", "paddd (%rax), %xmm2", "pshufb %xmm3, %xmm4",
  "pshufd $0x1b, %xmm5, %xmm6", "palignr $8, (%rsp), %xmm7", "pblendw $0xf0, %xmm8, %xmm9",
  "vmovdqu (%rsp), %xmm0", "vmovdqu %ymm1, 32(%rsp)", "vmovdqu %ymm2, %ymm3",
  "vmovd %eax, %xmm4", "vmovd 4(%rsp), %xmm5", "vmovd %xmm6, %r9d", "vmovd %xmm7, (%rsp)",
  "vmovq %rax, %xmm8", "vmovq 8(%rsp), %xmm9", "vmovq %xmm10, %rbx", "vmovq %xmm11, (%rsp)",
  "vmovq %xmm12, %xmm13", "vzeroupper",
  "sha256rnds2 %xmm0, %xmm2, %xmm1", "sha256rnds2 (%rax), %xmm3", "sha256rnds2 %xmm0, %xmm4", "sha256msg1 %xmm4, %xmm5",
  "sha256msg2 16(%rsp), %xmm6",
  "vmovdqu32 (%rsp), %zmm0", "vmovdqa32 %zmm1, 64(%rsp)", "vpaddd %zmm2, %zmm3, %zmm4",
  "vpaddd (%rax), %ymm5, %ymm6", "vprord $7, %zmm7, %zmm8", "vpsrld $3, %xmm9, %xmm10",
  "vpternlogd $0xca, %zmm11, %zmm12, %zmm13", "vpternlogd $0x96, 64(%rsp), %zmm14, %zmm31",
  -- saturating packs
  "packsswb %xmm1, %xmm0", "packsswb (%rsp), %xmm0",
  "packssdw %xmm2, %xmm1", "packuswb (%rax), %xmm3", "packusdw %xmm4, %xmm5",
  "vpacksswb %ymm2, %ymm1, %ymm0", "vpackssdw (%rsp), %xmm1, %xmm0",
  "vpackuswb %xmm3, %xmm2, %xmm1", "vpackusdw 32(%rsp), %ymm4, %ymm5",
  -- unpacks
  "punpcklbw %xmm1, %xmm0", "punpcklwd (%rsp), %xmm1",
  "punpckldq %xmm2, %xmm3", "punpcklqdq (%rax), %xmm4",
  "punpckhbw %xmm5, %xmm6", "punpckhwd (%rsp), %xmm7",
  "punpckhdq %xmm8, %xmm9", "punpckhqdq (%rax), %xmm10",
  "unpcklps %xmm1, %xmm2", "unpckhps (%rsp), %xmm3",
  "unpcklpd %xmm4, %xmm5", "unpckhpd (%rax), %xmm6",
  "vpunpcklbw %ymm2, %ymm1, %ymm0", "vpunpcklwd (%rsp), %xmm1, %xmm0",
  "vpunpckhbw %ymm3, %ymm2, %ymm1", "vpunpckhwd 16(%rsp), %ymm4, %ymm5",
  "vunpcklps %ymm2, %ymm1, %ymm0", "vunpckhps (%rsp), %xmm1, %xmm0",
  "vunpcklpd %ymm3, %ymm2, %ymm1", "vunpckhpd (%rax), %ymm4, %ymm5",
  -- shuffles, dups, 64-bit moves, insertps
  "pshufhw $0x1b, %xmm1, %xmm0", "pshuflw $0xb1, (%rsp), %xmm2",
  "vpshufhw $0xe4, %ymm1, %ymm0", "vpshuflw $0x4e, (%rsp), %ymm2",
  "shufps $0x93, %xmm1, %xmm0", "shufpd $0x01, (%rsp), %xmm2",
  "vshufpd $0x09, %ymm2, %ymm1, %ymm0", "vshufpd $0x06, (%rsp), %ymm1, %ymm2",
  "movlhps %xmm1, %xmm0", "movhlps %xmm2, %xmm3",
  "vmovlhps %xmm2, %xmm1, %xmm0", "vmovhlps %xmm3, %xmm2, %xmm1",
  "movshdup (%rsp), %xmm0", "movsldup %xmm1, %xmm2", "movddup 8(%rsp), %xmm3",
  "vmovshdup %ymm1, %ymm0", "vmovsldup (%rsp), %ymm2",
  "vmovddup 8(%rsp), %xmm3", "vmovddup (%rsp), %ymm4",
  "insertps $0xd4, %xmm1, %xmm0", "insertps $0xe1, 4(%rsp), %xmm2",
  "vinsertps $0x92, %xmm2, %xmm1, %xmm0", "vinsertps $0xb0, 4(%rsp), %xmm1, %xmm3",
  -- immediate blends
  "blendps $0x05, %xmm1, %xmm0", "blendpd $0x02, (%rsp), %xmm2",
  "vblendps $0xa5, %ymm2, %ymm1, %ymm0", "vblendpd $0x09, (%rsp), %ymm1, %ymm2",
  "vpblendd $0xc3, %ymm2, %ymm1, %ymm0", "vpblendd $-128, (%rsp), %xmm1, %xmm2",
  -- variable blends (2-op implicit and 3-op explicit %xmm0, plus VEX 4-op)
  "pblendvb %xmm0, %xmm2, %xmm1", "pblendvb (%rsp), %xmm3", "pblendvb %xmm0, %xmm4",
  "blendvps %xmm0, %xmm2, %xmm1", "blendvps (%rsp), %xmm3",
  "blendvpd %xmm0, %xmm2, %xmm1", "blendvpd (%rsp), %xmm3",
  "vpblendvb %ymm4, %ymm3, %ymm2, %ymm1", "vpblendvb %xmm4, (%rsp), %xmm2, %xmm1",
  "vblendvps %ymm4, (%rsp), %ymm2, %ymm1", "vblendvps %xmm4, %xmm3, %xmm2, %xmm1",
  "vblendvpd %ymm4, %ymm3, %ymm2, %ymm1", "vblendvpd %xmm4, (%rsp), %xmm2, %xmm1",
  -- data words: a label, a difference of labels, a literal
  ".short sym", "a:\nb:\n  .short b - a", ".short 7",
  ".long sym", "a:\nb:\n  .long b-a", ".long -1",
  ".quad sym", "a:\nb:\n  .quad b-a", ".quad 0xFFFFFFFFFFFFFFFF", ".quad sym+8",
  "movq $b-a, %rax",
  -- a jump table: clang -O2 output for a three-case switch
  jumpTable
]

/-- info: [] -/
#guard_msgs in
#eval corpus.filterM (fun s => (!·) <$> roundtrips s)

-- Data words keep their symbolic value.
run_meta do
  let p ← Meta.parse ".LJT:\n  .long .Lcase0 - .LJT\n  .quad 5"
  assert! p == [.label ".LJT", .word 4 (.sub (.label ".Lcase0") (.label ".LJT")),
      .word 8 (.int64 5)]


-- The jump-table entries are label differences, kept symbolic, so a jump table round-trips
-- without fixing the layout.
run_meta do
  let p ← Meta.parse jumpTable
  let table := p.drop (p.length - 3)
  assert! table == [0, 1, 2].map (fun k => .word 4 (.sub (.label s!".Lcase{k}") (.label ".LJTI0_0"))) &&
    (table.map (Directive.fakeSize 0 ·)).sum == 12

-- Data words print with the directive of their size.
#guard toATT [.word 1 (.label "a"), .word 2 (.label "a"), .word 4 (.int64 3),
    .word 8 (.sub (.label "b") (.label "a"))] == ".byte a\n.short a\n.long 3\n.quad b-a"

run_meta do
  assert! ← ["cmove %ax, %bx", "cmovzl %eax, %ebx", "cmovnew %ax, %bx", "cmovnel %eax, %ebx", "cmovneq %rax, %rbx"].allM roundtrips

-- Printed form is canonical AT&T.
run_meta do
  let p ← Meta.parse "movq %rax, -16(%rbp,%rcx,8)\nfoo: imul $3, 8(%eax), %ebx\njne foo\nnop"
  assert! toATT p == "movq %rax, -16(%rbp,%rcx,8)\nfoo:\nimull $3, 8(%eax), %ebx\njne foo\nnop"

-- Every program in the hardware test corpus round-trips.
run_meta do
  for f in ← System.FilePath.readDir "Kraken/X64/Test/asm" do
    if f.path.extension == some "S" then
      unless ← roundtrips (stripDirectives (← IO.FS.readFile f.path)) do
        throwError s!"{f.path} does not round-trip"
