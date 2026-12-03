module

/-
  Concrete-evaluation tests of Kraken/X64/Observe.lean: resolving `undefined` choices from an
  oracle, classifying how a run ends, what is observed, and the Lean statement printed for a run.
-/

import Kraken.X64.Observe
meta import Kraken.X64.Observe
import Kraken.X64.Parser
meta import Kraken.X64.Parser

private def flags (cf pf af zf sf of : Bool) : StatusFlags := { cf, pf, af, zf, sf, of }

-- An oracle entry is read at the choice's own width: status flags from bits 0-5, wide bit-vectors
-- without 64-bit truncation.
#guard NondetSupportingType.statusFlags.decode 0x2a == flags false true false true false true
#guard (NondetSupportingType.avx_bitvec .W128).decode (2 ^ 100 + 1) == 2 ^ 100 + 1

-- A deterministic sequence completes; only nonzero registers, non-initial stack bytes, and `df`
-- when set are reported, with stack offsets from the bottom of the 800-byte stack.
#guard observe [] ⸨prog|
  movq $1, %rax
  addq $2, %rax
⸩ ==
  { state := { regs := { rax := 3, rsp := stackLocation }, status := flags false true false false false false },
    ending := .ok }
#guard (observe [] ⸨prog| std ⸩).state.df == true
#guard (observe [] ⸨prog|
  std
  cld
⸩).state.df == false
#guard (observe [] ⸨prog| movq $0x1234, -8(%rsp) ⸩).state.mem ==
  [(792, 0x34), (793, 0x12), (794, 0), (795, 0), (796, 0), (797, 0), (798, 0), (799, 0)]
#guard (observe [] ⸨prog|
  movq $1, %rax
  movq %rax, -16(%rsp)
  movq %rax, -8(%rsp)
  movups -16(%rsp), %xmm3
⸩).state.ymms ==
  [(3, 1#256 ||| 1#256 <<< 64)]

-- `andq` leaves AF undefined: the oracle decides it, and only its low bit matters.
#guard (observe [0] ⸨prog| andq $1, %rax ⸩).state.status == flags false true false true false false
#guard (observe [1] ⸨prog| andq $1, %rax ⸩).state.status == flags false true true true false false
#guard (observe [2] ⸨prog| andq $1, %rax ⸩).state.status == flags false true false true false false
-- Choices consume the oracle in order; a short oracle ends the run, with the state before the
-- instruction that needed it.
#guard (observe [1, 0] ⸨prog|
  andq $1, %rax
  andq $1, %rbx
⸩).state.status == flags false true false true false false
#guard observe [1] ⸨prog|
  andq $1, %rax
  andq $1, %rbx
⸩ ==
  { state := { regs := { rsp := stackLocation }, status := flags false true true true false false },
    ending := .unsupported 1 "the oracle has no value for an undefined choice" }

-- Endings: the instruction index counts from 0, and the state is the one before it.
#guard (observe [] ⸨prog|
  movq $1, %rax
  movq (%rbx), %rcx
⸩).ending == .unmapped 1 0#64 8
#guard (observe [] ⸨prog|
  movq $1, %rax
  movq (%rbx), %rcx
⸩).state.regs.rax == 1
#guard (observe [] ⸨prog| movq %rax, (%rbx) ⸩).ending == .unmapped 0 0#64 8
#guard (observe [] ⸨prog| movaps -8(%rsp), %xmm0 ⸩).ending == .unaligned 0 (stackLocation.toBitVec - 8) 16
#guard (observe [] ⸨prog|
  pushq %rax
  ret
⸩).ending == .unsupported 1 "jump"
#guard (observe [] ⸨prog|
  movq $missing, %rax
⸩).ending == .unsupported 0 "unresolved label: missing"
#guard (observe [] ⸨prog|
  lbl:
  movq $lbl, %rax
⸩).ending == .ok

-- The printed statement uses `⸨prog| ... ⸩`, one instruction per line.
#guard observationDecl "movq $1, %rax\nandq $3, %rax" [1] (observe [1] ⸨prog|
  movq $1, %rax
  andq $3, %rax
⸩) ==
  "example : ∃ o : Oracle, observe o ⸨prog|\n  movq $1, %rax\n  andq $3, %rax\n⸩ = { state := { regs := { rax := 0x1, rsp := 0x7ffecafee200 }, status := { cf := false, pf := false, af := true, zf := false, sf := false, of := false } }, ending := .ok } :=\n  ⟨[0x1], by native_decide⟩"
#guard observationDecl "std" [] (observe [] ⸨prog| std ⸩) ==
  "example : ∃ o : Oracle, observe o ⸨prog|\n  std\n⸩ = { state := { regs := { rsp := 0x7ffecafee200 }, status := { cf := false, pf := false, af := false, zf := false, sf := false, of := false }, df := true }, ending := .ok } :=\n  ⟨[], by native_decide⟩"

-- And such statements check.
example : ∃ o : Oracle, observe o ⸨prog|
  movq $1, %rax
  andq $3, %rax
⸩ = { state := { regs := { rax := 0x1, rsp := 0x7ffecafee200 }, status := { cf := false, pf := false, af := true, zf := false, sf := false, of := false } }, ending := .ok } :=
  ⟨[0x1], by native_decide⟩

example : ∃ o : Oracle, observe o ⸨prog|
  std
⸩ = { state := { regs := { rsp := 0x7ffecafee200 }, status := { cf := false, pf := false, af := false, zf := false, sf := false, of := false }, df := true }, ending := .ok } :=
  ⟨[], by native_decide⟩

example : ∃ o : Oracle, observe o ⸨prog|
  movq $1, %rax
  movq %rax, -16(%rsp)
  movq %rax, -8(%rsp)
  movups -16(%rsp), %xmm3
  movaps -8(%rsp), %xmm0
⸩ = { state := { regs := { rax := 0x1, rsp := 0x7ffecafee200 }, status := { cf := false, pf := false, af := false, zf := false, sf := false, of := false }, ymms := [(3, 0x10000000000000001#256)], mem := [(784, 0x1), (785, 0x0), (786, 0x0), (787, 0x0), (788, 0x0), (789, 0x0), (790, 0x0), (791, 0x0), (792, 0x1), (793, 0x0), (794, 0x0), (795, 0x0), (796, 0x0), (797, 0x0), (798, 0x0), (799, 0x0)] }, ending := .unaligned 4 0x7ffecafee1f8#64 16 } :=
  ⟨[], by native_decide⟩
