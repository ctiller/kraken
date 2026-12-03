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
  -- FMA3
  "vfmadd132ps %xmm2, %xmm1, %xmm0", "vfmadd213ps (%rsp), %ymm3, %ymm4",
  "vfmadd231ps 64(%rsp), %zmm17, %zmm31", "vfmadd132pd %xmm2, %xmm1, %xmm0",
  "vfmadd213pd 32(%rsp), %ymm5, %ymm6", "vfmadd231pd %zmm7, %zmm8, %zmm9",
  "vfmadd132ss 4(%rsp), %xmm1, %xmm0", "vfmadd213ss %xmm2, %xmm1, %xmm0",
  "vfmadd231sd 8(%rsp), %xmm1, %xmm0", "vfmadd132sd %xmm17, %xmm16, %xmm18",
  "vfmsub132ps %xmm2, %xmm1, %xmm0", "vfmsub213pd (%rax), %ymm1, %ymm2",
  "vfmsub231ss 4(%esp), %xmm1, %xmm0", "vfmsub132sd 8(%rsp), %xmm2, %xmm3",
  "vfnmadd132ps (%rsp), %xmm1, %xmm0", "vfnmadd213pd %zmm1, %zmm2, %zmm3",
  "vfnmadd231ss %xmm2, %xmm1, %xmm0", "vfnmadd213sd (%rax), %xmm1, %xmm0",
  "vfnmsub132ps %ymm2, %ymm1, %ymm0", "vfnmsub213pd (%rsp), %zmm1, %zmm2",
  "vfnmsub231ss (%rsp), %xmm1, %xmm0", "vfnmsub213sd %xmm2, %xmm1, %xmm0",
  "vfmaddsub132ps %xmm2, %xmm1, %xmm0", "vfmaddsub213pd (%rsp), %ymm1, %ymm2",
  "vfmaddsub231ps %zmm1, %zmm2, %zmm3",
  "vfmsubadd132pd %xmm2, %xmm1, %xmm0", "vfmsubadd213ps (%rsp), %ymm1, %ymm2",
  "vfmsubadd231pd (%rax), %zmm1, %zmm2",
  -- FP conversions, F16C, and rounding
  "cvtss2sd %xmm1, %xmm0", "cvtss2sd 4(%rsp), %xmm0",
  "cvtsd2ss %xmm1, %xmm0", "cvtsd2ss 8(%rsp), %xmm0",
  "vcvtss2sd %xmm2, %xmm1, %xmm0", "vcvtss2sd 4(%rsp), %xmm1, %xmm0",
  "vcvtsd2ss %xmm2, %xmm1, %xmm0", "vcvtsd2ss 8(%rsp), %xmm1, %xmm0",
  "cvtdq2ps %xmm1, %xmm0", "cvtdq2ps (%rsp), %xmm0",
  "cvtps2dq %xmm1, %xmm0", "cvtps2dq (%rsp), %xmm0",
  "cvttps2dq %xmm1, %xmm0", "cvttps2dq (%rsp), %xmm0",
  "vcvtdq2ps %xmm1, %xmm0", "vcvtdq2ps (%rsp), %ymm0",
  "vcvtps2dq %ymm1, %ymm0", "vcvtps2dq (%rsp), %xmm0",
  "vcvttps2dq %xmm1, %xmm0", "vcvttps2dq (%rsp), %ymm0",
  "cvtdq2pd %xmm1, %xmm0", "cvtdq2pd 8(%rsp), %xmm0",
  "cvtps2pd %xmm1, %xmm0", "cvtps2pd 8(%rsp), %xmm0",
  "vcvtdq2pd %xmm1, %xmm0", "vcvtdq2pd 8(%rsp), %xmm0", "vcvtdq2pd %xmm1, %ymm0", "vcvtdq2pd (%rsp), %ymm0",
  "vcvtps2pd %xmm1, %xmm0", "vcvtps2pd 8(%rsp), %xmm0", "vcvtps2pd %xmm1, %ymm0", "vcvtps2pd (%rsp), %ymm0",
  "cvtpd2ps %xmm1, %xmm0", "cvtpd2ps (%rsp), %xmm0",
  "cvtpd2dq %xmm1, %xmm0", "cvtpd2dq (%rsp), %xmm0",
  "cvttpd2dq %xmm1, %xmm0", "cvttpd2dq (%rsp), %xmm0",
  "vcvtpd2ps %xmm1, %xmm0", "vcvtpd2ps %ymm1, %xmm0", "vcvtpd2psx (%rsp), %xmm0", "vcvtpd2psy (%rsp), %xmm0",
  "vcvtpd2dq %xmm1, %xmm0", "vcvtpd2dq %ymm1, %xmm0", "vcvtpd2dqx (%rsp), %xmm0", "vcvtpd2dqy (%rsp), %xmm0",
  "vcvttpd2dq %xmm1, %xmm0", "vcvttpd2dq %ymm1, %xmm0", "vcvttpd2dqx (%rsp), %xmm0", "vcvttpd2dqy (%rsp), %xmm0",
  "cvtss2si %xmm0, %eax", "cvtss2si 4(%rsp), %rax",
  "cvttss2si %xmm0, %ebx", "cvttss2si 4(%rsp), %rbx",
  "cvtsd2si %xmm0, %ecx", "cvtsd2si 8(%rsp), %rcx",
  "cvttsd2si %xmm0, %edx", "cvttsd2si 8(%rsp), %rdx",
  "vcvtss2si %xmm0, %r8d", "vcvtss2si 4(%rsp), %r8",
  "vcvttss2si %xmm0, %r9d", "vcvttss2si 4(%rsp), %r9",
  "vcvtsd2si %xmm0, %r10d", "vcvtsd2si 8(%rsp), %r10",
  "vcvttsd2si %xmm0, %r11d", "vcvttsd2si 8(%rsp), %r11",
  "cvtsi2ss %eax, %xmm0", "cvtsi2ss %rax, %xmm0", "cvtsi2ssl (%rsp), %xmm0", "cvtsi2ssq (%rsp), %xmm0",
  "cvtsi2sd %ebx, %xmm0", "cvtsi2sd %rbx, %xmm0", "cvtsi2sdl (%rsp), %xmm0", "cvtsi2sdq (%rsp), %xmm0",
  "vcvtsi2ss %ecx, %xmm1, %xmm0", "vcvtsi2ss %rcx, %xmm1, %xmm0",
  "vcvtsi2ssl (%rsp), %xmm1, %xmm0", "vcvtsi2ssq (%rsp), %xmm1, %xmm0",
  "vcvtsi2sd %edx, %xmm1, %xmm0", "vcvtsi2sd %rdx, %xmm1, %xmm0",
  "vcvtsi2sdl (%rsp), %xmm1, %xmm0", "vcvtsi2sdq (%rsp), %xmm1, %xmm0",
  "vcvtph2ps %xmm1, %xmm0", "vcvtph2ps 8(%rsp), %xmm0", "vcvtph2ps %xmm1, %ymm0", "vcvtph2ps (%rsp), %ymm0",
  "vcvtps2ph $0, %xmm1, %xmm0", "vcvtps2ph $1, %ymm1, %xmm0",
  "vcvtps2ph $2, %xmm1, 8(%rsp)", "vcvtps2ph $3, %ymm1, (%rsp)",
  "roundps $0, %xmm1, %xmm0", "roundps $1, (%rsp), %xmm0",
  "roundpd $2, %xmm1, %xmm0", "roundpd $3, (%rsp), %xmm0",
  "roundss $0, %xmm1, %xmm0", "roundss $1, 4(%rsp), %xmm0",
  "roundsd $2, %xmm1, %xmm0", "roundsd $3, 8(%rsp), %xmm0",
  "vroundps $8, %xmm1, %xmm0", "vroundps $9, (%rsp), %ymm0",
  "vroundpd $10, %ymm1, %ymm0", "vroundpd $11, (%rsp), %xmm0",
  "vroundss $0, %xmm2, %xmm1, %xmm0", "vroundss $1, 4(%rsp), %xmm1, %xmm0",
  "vroundsd $2, %xmm2, %xmm1, %xmm0", "vroundsd $3, 8(%rsp), %xmm1, %xmm0",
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

-- All 60 valid FMA3 mnemonics round-trip cleanly.
run_meta do
  let mut all : List String := []
  for k in ["vfmadd", "vfmsub", "vfnmadd", "vfnmsub", "vfmaddsub", "vfmsubadd"] do
    for o in ["132", "213", "231"] do
      for s in ["ps", "pd"] do
        all := s!"{k}{o}{s} %xmm2, %xmm1, %xmm0" :: all
      if k != "vfmaddsub" && k != "vfmsubadd" then
        for s in ["ss", "sd"] do
          all := s!"{k}{o}{s} %xmm2, %xmm1, %xmm0" :: all
  assert! all.length == 60
  assert! ← all.allM roundtrips

-- Aliases for FP conversions parse identically to their canonical forms and round-trip.
run_meta do
  assert! ← ["cvtss2sil %xmm0, %eax", "cvtss2siq (%rsp), %rax",
    "vcvttsd2sil (%rsp), %edx", "vcvttsd2siq %xmm1, %r8",
    "vcvtpd2psx %xmm1, %xmm0", "vcvtpd2psy %ymm1, %xmm0",
    "cvtsi2ss (%rsp), %xmm0", "cvtsi2sd (%rsp), %xmm0",
    "vcvtsi2ss (%rsp), %xmm1, %xmm0", "vcvtsi2sd (%rsp), %xmm1, %xmm0"].allM roundtrips
  assert! (← Meta.parse "cvtsi2ss (%rsp), %xmm0") == (← Meta.parse "cvtsi2ssl (%rsp), %xmm0")
  assert! (← Meta.parse "vcvtsi2sd (%rsp), %xmm1, %xmm0") == (← Meta.parse "vcvtsi2sdl (%rsp), %xmm1, %xmm0")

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
