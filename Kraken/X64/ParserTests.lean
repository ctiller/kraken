module

/-
  Parser Tests - Extracted from Parser.lean
  Uses #guard_msgs to verify parser output against expected results.
-/

public import Lean
public meta import Lean
public import Kraken.X64.Parser
public meta import Kraken.X64.Parser
import Kraken.X64.PrintATT
meta import Kraken.X64.PrintATT

section Tests
open Lean Meta Kraken.X64.Parser

open Instr Operand Reg Kraken

-- Test: Simple instruction
/--
info: ⸨prog|
  addq %rax, %rbx⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| addq %rax, %rbx ⸩

-- Test: Immediate operand
/--
info: ⸨prog|
  movq $42, %rax⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movq $42, %rax ⸩
-- Expected: [.Instr { address_size := .W64, operation_size := .W64, operation := .mov (.Reg (.low .rax .W64)) (.imm 42) }]

/--
info: ⸨prog|
  movq $0, %rax⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movq $0, %rax ⸩

/--
info: ⸨prog|
  pushq $0⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| pushq $0x0 ⸩

/--
info: ⸨prog|
  pushq $0⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| pushq $0 ⸩

-- Test: unsuffixed push and pop take their width from a register, else 64 bits
/--
info: ⸨prog|
  pushw %ax⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| push %ax ⸩

/--
info: ⸨prog|
  pushq $1⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| push $1 ⸩

/--
info: ⸨prog|
  pushq (%rax)⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| push (%rax) ⸩

/--
info: ⸨prog|
  popw %ax⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| pop %ax ⸩

/--
info: ⸨prog|
  popq (%rax)⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| pop (%rax) ⸩

-- Test: Memory operand with displacement
/--
info: ⸨prog|
  movq 8(%rsp), %rax⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movq 8(%rsp), %rax ⸩
-- Expected: [.Instr { address_size := .W64, operation_size := .W64, operation := .mov (.Reg (.low .rax .W64)) (.mem .rsp .none 1 8) }]

-- Test: Memory operand with index and scale
/--
info: ⸨prog|
  movq (%rsi, %r15, 8), %rax⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movq (%rsi, %r15, 8), %rax ⸩
-- Expected: [.Instr { address_size := .W64, operation_size := .W64, operation := .mov (.Reg (.low .rax .W64)) (.mem .rsi (some .r15) 8 0) }]

-- Test: movsx/movzx with a memory source, movslq and movsxd
/--
info: ⸨prog|
  movsbw (%rax), %bx⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movsbw (%rax), %bx ⸩

/--
info: ⸨prog|
  movsbl (%rax), %ebx⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movsbl (%rax), %ebx ⸩

/--
info: ⸨prog|
  movslq (%rax), %rbx⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movslq (%rax), %rbx ⸩

/--
info: ⸨prog|
  movsx %eax, %rbx⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movslq %eax, %rbx ⸩

/--
info: ⸨prog|
  movslq (%rax), %rbx⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movsxd (%rax), %rbx ⸩

/--
info: ⸨prog|
  movsx %eax, %rbx⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movsxd %eax, %rbx ⸩

/--
info: ⸨prog|
  movzbl (%rax), %ebx⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movzbl (%rax), %ebx ⸩

-- Test: Labeled instruction
/--
info: ⸨prog|
  loop:
  addq $1, %rcx⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| loop: addq $1, %rcx ⸩
-- Expected: [.Label "loop", .Instr { address_size := .W64, operation_size := .W64, operation := .add (.Reg (.low .rcx .W64)) (.imm 1) }]

-- Test: Conditional jump
/--
info: ⸨prog|
  jnz loop⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| jnz loop ⸩
-- Expected: [.Instr { address_size := .W64, operation_size := .W64, operation := .jcc .nz "loop" }]

-- Symbol operands, as in GNU as: a bare symbol is a memory operand at that
-- absolute address (a load, not the address), `$sym` is the symbol's address
-- as an immediate, and `sym(%rip)` / `sym(%reg)` are memory operands with a
-- symbolic displacement.
/--
info: ⸨prog|
  movq sym, %rax⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movq sym, %rax ⸩

/--
info: ⸨prog|
  movq $sym, %rax⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movq $sym, %rax ⸩

/--
info: ⸨prog|
  movq $sym+8, %rax⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movq $sym+8, %rax ⸩

/--
info: ⸨prog|
  movq sym(%rip), %rax⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movq sym(%rip), %rax ⸩

/--
info: ⸨prog|
  movq sym+8(%rip), %rax⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movq sym+8(%rip), %rax ⸩

/--
info: ⸨prog|
  movq sym(%rax), %rbx⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movq sym(%rax), %rbx ⸩

/--
info: ⸨prog|
  movq sym-8(%rax, %rcx, 4), %rbx⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movq sym-8(%rax,%rcx,4), %rbx ⸩

/--
info: ⸨prog|
  addq %rax, sym⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| addq %rax, sym ⸩

/--
info: ⸨prog|
  movups sym(%rip), %xmm0⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movups sym(%rip), %xmm0 ⸩

-- Neighbouring forms: lea, branch targets, numeric
-- RIP-relative offsets.
/--
info: ⸨prog|
  lea sym(%rip), %rax⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| leaq sym(%rip), %rax ⸩

/--
info: ⸨prog|
  lea sym(%rax), %rax⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| leaq sym(%rax), %rax ⸩

/--
info: ⸨prog|
  jmp sym⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| jmp sym ⸩

/--
info: ⸨prog|
  call sym⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| call sym ⸩

/--
info: ⸨prog|
  movq 8(%rip), %rax⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movq 8(%rip), %rax ⸩

-- Like a bare symbol, a bare number is a memory operand at that absolute
-- address (`as`: `mov 0x1,%rax`, `xor %rax,0x1`).
/--
info: ⸨prog|
  movq 1, %rax⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movq 1, %rax ⸩

/--
info: ⸨prog|
  xorq %rax, 1⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| xorq %rax, 1 ⸩

-- Test: Multi-line program
/--
info: ⸨prog|
  movq $0, %rax
  loop:
  addq $1, %rax
  cmpq $10, %rax
  jnz loop⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog|
  movq $0, %rax
loop:
  addq $1, %rax
  cmpq $10, %rax
  jne loop
⸩

-- Test: Negative immediate
/--
info: ⸨prog|
  addq $-1, %rax⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| addq $-1, %rax ⸩

-- Test: Hex immediate
/--
info: ⸨prog|
  movq $255, %rax⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movq $0xff, %rax ⸩

-- Test: mulx instruction
/--
info: ⸨prog|
  mulx %r8, %r9, %r10⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| mulxq %r8, %r9, %r10 ⸩

-- Test: xor for zeroing
/--
info: ⸨prog|
  xorq %rax, %rax⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| xorq %rax, %rax ⸩

-- Test: lea with complex addressing
/--
info: ⸨prog|
  lea 16(%rbp, %rcx, 4), %rax⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| leaq 16(%rbp, %rcx, 4), %rax ⸩

-- Test: an index register with no base register
/--
info: ⸨prog|
  lea (, %rax, 8), %rdx⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| leaq (, %rax, 8), %rdx ⸩

/--
info: ⸨prog|
  movq 16(, %rcx, 4), %rax⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movq 16(,%rcx,4), %rax ⸩

-- Test: with no base, an index that is not a literal `none` must not be dropped
/--
info: regular Width.W64 Width.W64 (Operation.lea (⸨reg| %rdx ⸩) { base := none, idx := i, disp := ⸨const| 5 ⸩ }) : Instr
-/
#guard_msgs in
variable (i : Option AddrIndex) in
#check (Instr.regular .W64 .W64 (.lea (.low .rdx .W64) ⟨none, i, .int64 5⟩) : Instr)

/--
info: ⸨prog|
  lea 16(%ebp, %ecx, 4), %rax⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| leaq 16(%ebp, %ecx, 4), %rax ⸩

section data_words

/--
info: ⸨prog|
  .long end-start⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| .long end - start ⸩

/--
info: ⸨prog|
  .quad sym⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| .quad sym ⸩

/--
info: ⸨prog|
  .short 7⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| .short 7 ⸩

/--
info: ⸨prog|
  .long sym+8⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| .long sym+8 ⸩

/--
info: ⸨prog|
  .quad -1⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| .quad -1 ⸩

/--
info: ⸨prog|
  movq $b-a, %rax⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| movq $b-a, %rax ⸩

-- A label that begins with a directive word is still a label.
/--
info: ⸨prog|
  .longest:
  nop⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog|
.longest:
  nop
⸩

-- The jump table of clang's `sel` (as in `PrintATTTests.jumpTable`) elaborates to the same words as
-- the combinator parser produces.
#guard (⸨prog|
sel:
  cmpl $2, %edi
  ja .Ldefault
  movl %edi, %eax
  leaq .LJTI0_0(%rip), %rcx
  movslq (%rcx,%rax,4), %rax
  addq %rcx, %rax
  jmp %rax
.Lcase0:
  movl $10, %eax
  ret
.Lcase1:
  movl $20, %eax
  ret
.Lcase2:
  movl $30, %eax
  ret
.Ldefault:
  xorl %eax, %eax
  ret
  .align 4
.LJTI0_0:
  .long .Lcase0 - .LJTI0_0
  .long .Lcase1 - .LJTI0_0
  .long .Lcase2 - .LJTI0_0
⸩ : Program).drop 22 ==
  [0, 1, 2].map (fun k => .word 4 (.sub (.label s!".Lcase{k}") (.label ".LJTI0_0")))

/-- Printing `p` in AT&T syntax and reading it back with the combinator parser gives `p`. -/
def agreesWithCombinatorParser (p : Program) : MetaM Bool := do
  return (← Kraken.X64.Parser.Meta.parse (Kraken.X64.toATT p)) == p

run_meta do
  assert! ← [⸨prog| .long end - start ⸩, ⸨prog| .quad sym ⸩, ⸨prog| .short 7 ⸩, ⸨prog| .long sym+8 ⸩,
    ⸨prog| .quad -1 ⸩, ⸨prog| movq $b-a, %rax ⸩, ⸨prog|
.longest:
  nop
⸩].allM agreesWithCombinatorParser

end data_words

section error_reporting

local elab "elabX64% " s:str : term => elabX64 s.getString

/-- error: <input>:1:5: unexpected end of input -/
#guard_msgs in
#check elabX64% ".long"

/-- error: <input>:1:12: expected x64_reg_name -/
#guard_msgs in
#check elabX64% "xorq %rax, %unlikely"

/-- error: type error: w64 != w32 -/
#guard_msgs in
#check ⸨prog| mov (%rax, %ebx), %rax ⸩

/-- error: can't have two memory operands -/
#guard_msgs in
#check ⸨prog| mov (%rax), (%rax) ⸩

/-- error: high byte register cannot be used for an addrexpr -/
#guard_msgs in
#check ⸨prog| mov $2, (%ah) ⸩

/-- error: <input>:1:9: unexpected end of input; expected ',' -/
#guard_msgs in
#check elabX64% "addq %rax"

/-- error: expected register or memory operand, got $ -/
#guard_msgs in
#check ⸨prog| xorq %rax, $1 ⸩

/-- error: can't have two memory operands -/
#guard_msgs in
#check ⸨prog| movq sym, sym2 ⸩

/-- error: absolute branch targets are not supported -/
#guard_msgs in
#check ⸨prog| jmp 0x10 ⸩

/-- error: <input>:1:4: unexpected end of input -/
#guard_msgs in
#check elabX64% "addq"

/-- error: <input>:3:2: expected ',' -/
#guard_msgs in
#check elabX64% "
  addq %rax
  cmpq $10, %rax
"

/-- error: type error: w64 != w32 -/
#guard_msgs in
#check ⸨prog| movq %eax, %rbx ⸩

/-- error: invalid scale 3, must be 1, 2, 4, or 8 -/
#guard_msgs in
#check ⸨prog| movq (%rax, %rcx, 3), %rbx ⸩

/-- error: <input>:1:16: unexpected element; expected ';' -/
#guard_msgs in
#check elabX64% "movq %rax, %rbx garbage"

/-- error: <input>:1:9: unexpected element; expected ';' -/
#guard_msgs in
#check elabX64% "shlq %rcx, %rax"

/-- error: <input>:1:0: expected end of input -/
#guard_msgs in
#check elabX64% "foo\n:"

end error_reporting

section syntax_cat_and_include

/--
info: ⸨prog|
  loop:
  addq $1, %rax
  jnz loop⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog|
  loop:
    addq $1, %rax
    jnz loop
⸩

/--
info: ⸨prog|
  nop⸩ : List _root_.Directive
-/
#guard_msgs in
#check include_x64 "Kraken/X64/Test/asm/test_nop.S"

/--
info: ⸨prog|
  aa.1.aa.1:
  jmp .L.str.1.llvm.12345⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog|
  aa.1.aa.1:
    jmp .L.str.1.llvm.12345
⸩

/-- info: ⸨dir| addq $1, %rax ⸩ : Kraken.Directive Instr ConstExpr -/
#guard_msgs in
#check ⸨dir| addq $1, %rax ⸩

/-- info: ⸨dir 1| addq $1, %rax ⸩ : Sized _root_.Directive -/
#guard_msgs (whitespace := lax) in
variable {p : Program} [l : Kraken.Layout p] in
#check ({directive := ⸨dir| addq $1, %rax ⸩, size := l.size 1} : Sized _root_.Directive)

end syntax_cat_and_include

section antiquotations

variable {w : Width} (r : Reg w) (q : Reg .W64) (r64 : Reg64) (v : AvxReg .W256)

-- Test: an antiquoted register decides the width of its instruction, which may be a variable
/--
info: ⸨prog|
  add $2, %❰r❱⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| add $2, %❰r❱ ⸩

-- Test: antiquoted and concrete registers unify
/--
info: ⸨prog|
  movq %rax, %❰q❱⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| mov %rax, %❰q❱ ⸩

-- Test: a width suffix must agree with the antiquoted register's width
/--
error: Type mismatch
  r
has type
  Reg w
but is expected to have type
  Reg Width.W64
-/
#guard_msgs in
#check ⸨prog| addq $1, %❰r❱ ⸩

/-- error: type error: w != w32 -/
#guard_msgs in
#check ⸨prog| add %❰r❱, %eax ⸩

-- Test: in address positions, antiquotations denote `Reg64`
/--
info: ⸨prog|
  movq 8(%❰r64❱, %rax, 4), %rcx⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| mov 8(%❰r64❱, %rax, 4), %rcx ⸩

-- Test: AVX registers
/--
info: ⸨prog|
  vmovups (%rax), %❰v❱⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| vmovups (%rax), %❰v❱ ⸩

-- Test: a width that no operand or suffix determines is an error
/-- error: could not infer operand width -/
#guard_msgs in
#check ⸨prog| add $1, (%rax) ⸩

-- Test: the source of a widening move must be narrower than its destination
/-- error: source width w64 must be narrower than destination width w16 -/
#guard_msgs in
#check ⸨prog| movsx %rax, %bx ⸩

-- Test: antiquotations for operands, instructions and directives
variable (o : Operand .W32) (rm : RegOrMem w) (av : AvxRegOrMem .W128) (rt : RelRegOrMem) (i : Instr) (d : Directive)

/--
info: ⸨prog|
  addl ❰o❱, %eax⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| add ❰o❱, %eax ⸩

/--
info: ⸨prog|
  inc ❰rm❱⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| inc ❰rm❱ ⸩

/--
info: ⸨prog|
  movaps ❰av❱, %xmm1⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| movaps ❰av❱, %xmm1 ⸩

/--
info: ⸨prog|
  jmp ❰rt❱⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| jmp ❰rt❱ ⸩

/--
info: ⸨prog|
  ❰Directive.instr i❱
  ❰d❱
  ret⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| ❰.instr i❱; ❰d❱; ret ⸩

/--
info: ⸨prog|
  foo:
  ret⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| ❰.label "foo"❱; ❰.instr <| .regular .W64 .W64 .ret❱ ⸩

-- Test: label antiquotations (`x64_ident`)
variable (lbl : Kraken.Label)

/--
info: ⸨prog|
  ❰lbl❱:
  ret⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| ❰lbl❱: ret ⸩

/--
info: ⸨prog|
  jz ❰lbl❱⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| jz ❰lbl❱ ⸩

/--
info: ⸨prog|
  movq $❰lbl❱, %rax⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| movq $❰lbl❱, %rax ⸩

/--
info: ⸨prog|
  movq $❰lbl❱+8, %rax⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| movq $❰lbl❱+8, %rax ⸩

/--
info: ⸨prog|
  movq $❰lbl❱-8, %rax⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| movq $❰lbl❱-8, %rax ⸩

/--
info: ⸨prog|
  lea ❰lbl❱(%rip), %rax⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| leaq ❰lbl❱(%rip), %rax ⸩

/--
info: ⸨prog|
  movq ❰lbl❱+8(%rip), %rax⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| movq ❰lbl❱+8(%rip), %rax ⸩

/--
info: ⸨prog|
  movq ❰lbl❱-8(%rax, %rcx, 4), %rdx⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| movq ❰lbl❱-8(%rax, %rcx, 4), %rdx ⸩

/--
info: ⸨prog|
  movq ❰lbl❱+8, %rax⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| movq ❰lbl❱+8, %rax ⸩

/--
info: ⸨prog|
  .long ❰lbl❱-start⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| .long ❰lbl❱ - start ⸩

/--
error: Type mismatch
  r
has type
  Reg w
but is expected to have type
  Kraken.Label
-/
#guard_msgs in
#check ⸨prog| jz ❰r❱ ⸩

-- Test: `Int64` / `ConstExpr` antiquotations (`x64_const` and `x64_operand`)
variable (imm : Int64) (ce : ConstExpr)

/--
info: ⸨prog|
  movq $❰imm❱, %rax⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| mov $❰imm❱, %rax ⸩

/--
info: ⸨prog|
  movq $❰imm❱, %rax⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| mov ❰imm❱, %rax ⸩

/--
info: ⸨prog|
  movl $❰imm❱, %eax⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| mov ❰imm❱, %eax ⸩

/--
info: ⸨prog|
  pushq $❰imm❱⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| push ❰imm❱ ⸩

/--
info: ⸨prog|
  movq ❰imm❱(%rsp), %rax⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| movq ❰imm❱(%rsp), %rax ⸩

/--
info: ⸨prog|
  movq ❰imm❱(%rip), %rax⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| movq ❰imm❱(%rip), %rax ⸩

/--
info: ⸨prog|
  movq $❰ce❱, %rax⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog| mov $❰ce❱, %rax ⸩

end antiquotations

-- Test: flag control instructions (`cld`/`std`), string parser and `⸨prog| ⸩` syntax
/--
info: ⸨prog|
  cld
  std⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog|
cld
std
⸩

/--
info: ⸨prog|
  cld
  std⸩ : List _root_.Directive
-/
#guard_msgs (whitespace := lax) in
#check ⸨prog| cld; std ⸩

section string_instructions

run_meta do
  assert! ← [
    ⸨prog|
movsb
movsq
rep movsb
rep movsl
stosw
rep stosb
rep stosq
⸩,
    ⸨prog|
addr32 movsb
addr32 rep movsq
addr32 stosl
addr32 rep stosw
⸩
  ].allM agreesWithCombinatorParser

#guard ⸨instr| addr32 rep movsb ⸩ = Instr.regular .W32 .W8 (.movs true)
#guard ⸨instr| stosq ⸩ = Instr.regular .W64 .W64 (.stos false)

/--
info: ⸨prog|
  rep movsb
  movsq
  addr32 rep stosl
  addr32 stosw⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog|
  rep movsb
  movsq
  addr32 rep stosl
  addr32 stosw
⸩

end string_instructions

section sse_and_vex

run_meta do
  assert! ← [
    ⸨prog|
movdqu (%rsp), %xmm0
movdqa %xmm1, 16(%rsp)
paddd (%rax), %xmm2
pshufb %xmm3, %xmm4
⸩,
    ⸨prog|
pshufd $0x1b, %xmm5, %xmm6
palignr $8, (%rsp), %xmm7
pblendw $0xf0, %xmm8, %xmm9
⸩,
    ⸨prog|
vmovdqu (%rsp), %ymm0
vmovd %eax, %xmm0
vmovd %xmm1, 16(%rsp)
vmovq %rax, %xmm0
vmovq %xmm3, %xmm2
vmovq %xmm1, 24(%rsp)
vzeroupper
⸩,
    ⸨prog|
seto %al
setno %bl
sets %cl
setns %dl
setp %sil
setnp %dil
setge %r8b
setg %r9b
⸩,
    ⸨prog|
sha256rnds2 %xmm0, %xmm2, %xmm1
sha256rnds2 (%rax), %xmm3
sha256rnds2 %xmm0, %xmm4
sha256msg1 %xmm4, %xmm5
sha256msg2 16(%rsp), %xmm6
⸩,
    ⸨prog|
vmovdqu32 (%rsp), %zmm0
vmovdqa32 %zmm1, 64(%rsp)
vpaddd %zmm2, %zmm3, %zmm4
vpaddd (%rax), %ymm5, %ymm6
vprord $7, %zmm7, %zmm8
vpsrld $3, %xmm9, %xmm10
vpternlogd $0xca, %zmm11, %zmm12, %zmm13
vpternlogd $0x96, 64(%rsp), %zmm14, %zmm31
⸩,
    ⸨prog|
movd %eax, %xmm0
movd 4(%rsp), %xmm1
movd %xmm0, %ebx
movd %xmm1, 8(%rsp)
movq %rax, %xmm2
movq 16(%rsp), %xmm3
movq %xmm2, %rcx
movq %xmm3, 24(%rsp)
movq %xmm2, %xmm4
movlps (%rsp), %xmm0
movhps 8(%rsp), %xmm1
movlpd 16(%rsp), %xmm2
movhpd 24(%rsp), %xmm3
movlps %xmm0, (%rsp)
movhps %xmm1, 8(%rsp)
movlpd %xmm2, 16(%rsp)
movhpd %xmm3, 24(%rsp)
vmovlps (%rsp), %xmm1, %xmm0
vmovhps 8(%rsp), %xmm2, %xmm1
vmovlpd 16(%rsp), %xmm3, %xmm2
vmovhpd 24(%rsp), %xmm4, %xmm3
vmovlps %xmm0, (%rsp)
vmovhps %xmm1, 8(%rsp)
vmovlpd %xmm2, 16(%rsp)
vmovhpd %xmm3, 24(%rsp)
⸩,
    ⸨prog|
pmovmskb %xmm0, %eax
pmovmskb %xmm1, %rax
pmovmskbl %xmm2, %ebx
pmovmskbq %xmm3, %rbx
vpmovmskb %xmm0, %eax
vpmovmskb %ymm1, %rax
vpmovmskbl %ymm2, %ecx
vpmovmskbq %xmm3, %rcx
movmskps %xmm0, %eax
movmskps %xmm1, %rax
movmskpsl %xmm2, %edx
movmskpsq %xmm3, %rdx
vmovmskps %xmm0, %eax
vmovmskps %ymm1, %rax
vmovmskpsl %ymm2, %esi
vmovmskpsq %xmm3, %rsi
movmskpd %xmm0, %eax
movmskpd %xmm1, %rax
movmskpdl %xmm2, %edi
movmskpdq %xmm3, %rdi
vmovmskpd %xmm0, %eax
vmovmskpd %ymm1, %rax
vmovmskpdl %ymm2, %r8d
vmovmskpdq %xmm3, %r8
⸩,
    ⸨prog|
pextrb $1, %xmm0, %eax
pextrb $2, %xmm0, %rax
pextrb $3, %xmm0, (%rsp)
pextrw $1, %xmm1, %eax
pextrw $2, %xmm1, %rax
pextrwl $3, %xmm1, %ebx
pextrwq $4, %xmm1, %rbx
pextrw $5, %xmm1, 2(%rsp)
pextrd $1, %xmm2, %eax
pextrd $2, %xmm2, 4(%rsp)
pextrq $0, %xmm3, %rax
pextrq $1, %xmm3, 8(%rsp)
extractps $1, %xmm4, %eax
extractps $2, %xmm4, %rax
extractps $3, %xmm4, 12(%rsp)
vpextrb $1, %xmm0, %eax
vpextrb $2, %xmm0, %rax
vpextrb $3, %xmm0, (%rsp)
vpextrw $1, %xmm1, %eax
vpextrw $2, %xmm1, %rax
vpextrwl $3, %xmm1, %ebx
vpextrwq $4, %xmm1, %rbx
vpextrw $5, %xmm1, 2(%rsp)
vpextrd $1, %xmm2, %eax
vpextrd $2, %xmm2, 4(%rsp)
vpextrq $0, %xmm3, %rax
vpextrq $1, %xmm3, 8(%rsp)
vextractps $1, %xmm4, %eax
vextractps $2, %xmm4, %rax
vextractps $3, %xmm4, 12(%rsp)
⸩,
    ⸨prog|
pinsrb $1, %eax, %xmm0
pinsrb $2, %rax, %xmm0
pinsrb $3, (%rsp), %xmm0
pinsrw $1, %eax, %xmm1
pinsrw $2, %rax, %xmm1
pinsrwl $3, %ebx, %xmm1
pinsrwq $4, %rbx, %xmm1
pinsrw $5, 2(%rsp), %xmm1
pinsrd $1, %eax, %xmm2
pinsrd $2, 4(%rsp), %xmm2
pinsrq $0, %rax, %xmm3
pinsrq $1, 8(%rsp), %xmm3
vpinsrb $1, %eax, %xmm5, %xmm0
vpinsrb $2, %rax, %xmm5, %xmm0
vpinsrb $3, (%rsp), %xmm5, %xmm0
vpinsrw $1, %eax, %xmm6, %xmm1
vpinsrw $2, %rax, %xmm6, %xmm1
vpinsrwl $3, %ebx, %xmm6, %xmm1
vpinsrwq $4, %rbx, %xmm6, %xmm1
vpinsrw $5, 2(%rsp), %xmm6, %xmm1
vpinsrd $1, %eax, %xmm7, %xmm2
vpinsrd $2, 4(%rsp), %xmm7, %xmm2
vpinsrq $0, %rax, %xmm8, %xmm3
vpinsrq $1, 8(%rsp), %xmm8, %xmm3
⸩
  ].allM agreesWithCombinatorParser

/-- error: vmovd takes no two xmm operands -/
#guard_msgs in
#check ⸨prog| vmovd %xmm0, %xmm1 ⸩

/-- error: movd takes no two xmm operands -/
#guard_msgs in
#check ⸨prog| movd %xmm0, %xmm1 ⸩

/-- error: type error: w128 != w256 -/
#guard_msgs in
#check ⸨prog| pmovmskb %ymm0, %eax ⸩

/-- error: sign-bit mask extraction does not support zmm registers -/
#guard_msgs in
#check ⸨prog| vpmovmskb %zmm0, %eax ⸩

/-- error: expected 32- or 64-bit register, got w16 -/
#guard_msgs in
#check ⸨prog| pmovmskb %xmm0, %ax ⸩

/-- error: width suffix not allowed with memory operand -/
#guard_msgs in
#check ⸨prog| pextrwl $1, %xmm0, (%rsp) ⸩

/-- error: type error: w32 != w64 -/
#guard_msgs in
#check ⸨prog| pextrd $1, %xmm0, %rax ⸩

/-- error: type error: w64 != w32 -/
#guard_msgs in
#check ⸨prog| pextrq $1, %xmm0, %eax ⸩

/-- error: expected 32- or 64-bit register, got w8 -/
#guard_msgs in
#check ⸨prog| pinsrb $1, %al, %xmm0 ⸩

/-- error: type error: w32 != w64 -/
#guard_msgs in
#check ⸨prog| pinsrd $1, %rax, %xmm0 ⸩

/-- error: type error: w64 != w32 -/
#guard_msgs in
#check ⸨prog| pinsrq $1, %eax, %xmm0 ⸩

/--
info: ⸨prog|
  movd %eax, %xmm0
  movd %xmm0, 4(%rsp)
  movq %rax, %xmm1
  movq %xmm1, %xmm2
  movq %xmm2, (%rsp)
  movlps (%rsp), %xmm0
  movhps 8(%rsp), %xmm1
  movlpd 16(%rsp), %xmm2
  movhpd 24(%rsp), %xmm3
  movlps %xmm0, (%rsp)
  movhps %xmm1, 8(%rsp)
  movlpd %xmm2, 16(%rsp)
  movhpd %xmm3, 24(%rsp)
  vmovlps (%rsp), %xmm1, %xmm0
  vmovhps 8(%rsp), %xmm2, %xmm1
  vmovlpd 16(%rsp), %xmm3, %xmm2
  vmovhpd 24(%rsp), %xmm4, %xmm3
  vmovlps %xmm0, (%rsp)
  vmovhps %xmm1, 8(%rsp)
  vmovlpd %xmm2, 16(%rsp)
  vmovhpd %xmm3, 24(%rsp)
  pmovmskb %xmm0, %eax
  vpmovmskb %ymm1, %rax
  movmskps %xmm0, %ebx
  vmovmskps %ymm1, %rbx
  movmskpd %xmm0, %ecx
  vmovmskpd %ymm1, %rcx
  pextrb $1, %xmm0, %eax
  pextrb $2, %xmm0, (%rsp)
  pextrw $3, %xmm1, %rax
  pextrw $4, %xmm1, 2(%rsp)
  pextrd $1, %xmm2, %eax
  pextrq $1, %xmm3, %rax
  extractps $2, %xmm4, 4(%rsp)
  vpextrb $1, %xmm0, %rax
  vpextrw $3, %xmm1, %eax
  vpextrd $1, %xmm2, 4(%rsp)
  vpextrq $1, %xmm3, 8(%rsp)
  vextractps $2, %xmm4, %rax
  pinsrb $1, %eax, %xmm0
  pinsrb $2, (%rsp), %xmm0
  pinsrw $3, %rax, %xmm1
  pinsrd $1, 4(%rsp), %xmm2
  pinsrq $1, %rax, %xmm3
  vpinsrb $1, (%rsp), %xmm5, %xmm0
  vpinsrw $3, %ebx, %xmm6, %xmm1
  vpinsrd $1, %eax, %xmm7, %xmm2
  vpinsrq $1, 8(%rsp), %xmm8, %xmm3⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog|
  movd %eax, %xmm0
  movd %xmm0, 4(%rsp)
  movq %rax, %xmm1
  movq %xmm1, %xmm2
  movq %xmm2, (%rsp)
  movlps (%rsp), %xmm0
  movhps 8(%rsp), %xmm1
  movlpd 16(%rsp), %xmm2
  movhpd 24(%rsp), %xmm3
  movlps %xmm0, (%rsp)
  movhps %xmm1, 8(%rsp)
  movlpd %xmm2, 16(%rsp)
  movhpd %xmm3, 24(%rsp)
  vmovlps (%rsp), %xmm1, %xmm0
  vmovhps 8(%rsp), %xmm2, %xmm1
  vmovlpd 16(%rsp), %xmm3, %xmm2
  vmovhpd 24(%rsp), %xmm4, %xmm3
  vmovlps %xmm0, (%rsp)
  vmovhps %xmm1, 8(%rsp)
  vmovlpd %xmm2, 16(%rsp)
  vmovhpd %xmm3, 24(%rsp)
  pmovmskbl %xmm0, %eax
  vpmovmskbq %ymm1, %rax
  movmskpsl %xmm0, %ebx
  vmovmskpsq %ymm1, %rbx
  movmskpdl %xmm0, %ecx
  vmovmskpdq %ymm1, %rcx
  pextrb $1, %xmm0, %eax
  pextrb $2, %xmm0, (%rsp)
  pextrwq $3, %xmm1, %rax
  pextrw $4, %xmm1, 2(%rsp)
  pextrd $1, %xmm2, %eax
  pextrq $1, %xmm3, %rax
  extractps $2, %xmm4, 4(%rsp)
  vpextrb $1, %xmm0, %rax
  vpextrwl $3, %xmm1, %eax
  vpextrd $1, %xmm2, 4(%rsp)
  vpextrq $1, %xmm3, 8(%rsp)
  vextractps $2, %xmm4, %rax
  pinsrb $1, %eax, %xmm0
  pinsrb $2, (%rsp), %xmm0
  pinsrwq $3, %rax, %xmm1
  pinsrd $1, 4(%rsp), %xmm2
  pinsrq $1, %rax, %xmm3
  vpinsrb $1, (%rsp), %xmm5, %xmm0
  vpinsrwl $3, %ebx, %xmm6, %xmm1
  vpinsrd $1, %eax, %xmm7, %xmm2
  vpinsrq $1, 8(%rsp), %xmm8, %xmm3
⸩

/-- error: the implicit operand of sha256rnds2 is %xmm0 -/
#guard_msgs in
#check ⸨prog| sha256rnds2 %xmm1, %xmm2, %xmm3 ⸩

/--
info: ⸨prog|
  vmovd %eax, %xmm0
  vmovq %xmm0, 24(%rsp)
  pshufd $27, %xmm5, %xmm6
  vzeroupper
  sha256rnds2 %xmm0, %xmm2, %xmm1
  sha256msg1 %xmm4, %xmm5
  sha256msg2 16(%rsp), %xmm6
  vmovdqu32 (%rsp), %zmm0
  vmovdqa32 %zmm1, 64(%rsp)
  vpaddd %zmm2, %zmm3, %zmm4
  vprord $7, %zmm7, %zmm8
  vpsrld $3, %xmm9, %xmm10
  vpternlogd $202, %zmm11, %zmm12, %zmm13⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog|
  vmovd %eax, %xmm0
  vmovq %xmm0, 24(%rsp)
  pshufd $0x1b, %xmm5, %xmm6
  vzeroupper
  sha256rnds2 %xmm0, %xmm2, %xmm1
  sha256msg1 %xmm4, %xmm5
  sha256msg2 16(%rsp), %xmm6
  vmovdqu32 (%rsp), %zmm0
  vmovdqa32 %zmm1, 64(%rsp)
  vpaddd %zmm2, %zmm3, %zmm4
  vprord $7, %zmm7, %zmm8
  vpsrld $3, %xmm9, %xmm10
  vpternlogd $0xca, %zmm11, %zmm12, %zmm13
⸩

variable (rest : List _root_.Directive) in
/--
info: ⸨prog|
    addq $1, %rax⸩ ++
  rest : List (Kraken.Directive Instr ConstExpr)
-/
#guard_msgs in
#check (⸨dir| addq $1, %rax ⸩ :: rest)

section simd_gpr_antiquot

variable (rm8 : RegOrMem .W8) (rm16 : RegOrMem .W16) (rm64 : RegOrMem .W64)
  (r64 : Reg .W64) (v : AvxReg .W128)

/--
info: ⸨prog|
  pextrb $1, %xmm0, ❰rm8❱
  pextrb $2, %xmm0, ❰rm64❱
  pinsrb $3, ❰rm8❱, %xmm0
  vpinsrw $4, ❰rm16❱, %xmm1, %xmm0
  extractps $1, %xmm0, ❰rm64❱
  movq %❰r64❱, %xmm0
  movq %xmm0, %❰r64❱
  movd %eax, %❰v❱
  movd %❰v❱, %eax⸩ : List _root_.Directive
-/
#guard_msgs in
#check ⸨prog|
  pextrb $1, %xmm0, ❰rm8❱
  pextrb $2, %xmm0, ❰rm64❱
  pinsrb $3, ❰rm8❱, %xmm0
  vpinsrw $4, ❰rm16❱, %xmm1, %xmm0
  extractps $1, %xmm0, ❰rm64❱
  movq %❰r64❱, %xmm0
  movq %xmm0, %❰r64❱
  movd %eax, %❰v❱
  movd %❰v❱, %eax
⸩

/-- error: expected w8, 32-, or 64-bit operand, got w16 -/
#guard_msgs in
#check ⸨prog| pextrb $1, %xmm0, ❰rm16❱ ⸩

/-- error: expected w16, 32-, or 64-bit operand, got w8 -/
#guard_msgs in
#check ⸨prog| pinsrw $1, ❰rm8❱, %xmm0 ⸩

-- Invalid open operand width falls back rather than producing ill-typed syntax.
/-- info: avx Width.W64 AvxWidth.W128 (AvxOperation.pextrb Width.W16 rm16 (⸨reg| %xmm0 ⸩) (⸨const| 1 ⸩)) : Instr -/
#guard_msgs in
#check (Instr.avx .W64 .W128 (.pextrb .W16 rm16 (.xmm .mm0) (.int64 1)) : Instr)

-- Legacy `movq` with an open `AvxReg` falls back rather than colliding with GPR `movq`.
/-- info: avx Width.W64 AvxWidth.W128 (AvxOperation.movqReg v (⸨reg| %xmm0 ⸩)) : Instr -/
#guard_msgs in
#check (Instr.avx .W64 .W128 (.movqReg v (.xmm .mm0)) : Instr)

/-- info: avx Width.W64 AvxWidth.W128 (AvxOperation.movqReg (⸨reg| %xmm0 ⸩) v) : Instr -/
#guard_msgs in
#check (Instr.avx .W64 .W128 (.movqReg (.xmm .mm0) v) : Instr)

/-- info: avx Width.W64 AvxWidth.W128 (AvxOperation.movOut Width.W64 (↑rax) v) : Instr -/
#guard_msgs in
#check (Instr.avx .W64 .W128 (.movOut .W64 (.reg .rax) v) : Instr)

/-- info: avx Width.W64 AvxWidth.W128 (AvxOperation.movIn Width.W64 v ↑rax) : Instr -/
#guard_msgs in
#check (Instr.avx .W64 .W128 (.movIn .W64 v (.reg .rax)) : Instr)

end simd_gpr_antiquot

end sse_and_vex

end Tests
