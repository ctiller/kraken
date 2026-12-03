module

/-
KrakenRunnerX64 - Run assembly instructions through Kraken Semantics and obtain results as json.

At this point this expects a file only containing a list of assembly instructions, no data block or similar.

Usage: krakenrunner_x64 <assembly.S>
       krakenrunner_x64 --generate < request.json     (random sequences grouped by mnemonic)
       krakenrunner_x64 --observe < runs.json         (for each hardware run, the oracle under which
        Kraken reproduces it, as a Lean statement; or why it cannot)

Arguments:
- assembly.S: Assembly source file

Output:
- Json formatted Machine state of Kraken after running the assembly.
  See StateSummary for format.
-/

import Kraken.Fuzzer
meta import Kraken.Fuzzer
import Kraken.X64.Observe
import Kraken.X64.Parser
import Kraken.X64.PrintATT
import Kraken.X64.Semantics

open Lean
open Kraken.Fuzzer hiding stackSize initStack

-- TODO Add memory, for now we only track and compare registers and flags.
structure StateSummary where
  regs : List (String × UInt64)
  zmms : List (String × ZmmValue)
  flags : List (String × Bool)

-- Custom json serialization for the state summary. Registers with zero values
-- are not included.
instance : ToJson StateSummary where
  toJson s :=
    let regs := s.regs.filterMap (fun (k, v) => if v == 0 then none else some (k, Json.num v.toNat))
    let zmms := s.zmms.filterMap (fun (k, v) => if v == 0#512 then none else some (k, Json.str (String.ofList (Nat.toDigits 16 v.toNat))))
    let flags := s.flags.map (fun (k, v) => (k, toJson v))
    Json.mkObj [
      ("regs", Json.mkObj regs),
      ("zmms", Json.mkObj zmms),
      ("flags", Json.mkObj flags)
    ]

def summarize (s : MachineData) : StateSummary :=
  let r := s.regs
  let z := s.zmms
  let f := s.status
  { regs := [("rax", r.rax), ("rbx", r.rbx), ("rcx", r.rcx), ("rdx", r.rdx),
             ("rsi", r.rsi), ("rdi", r.rdi), ("rsp", r.rsp), ("rbp", r.rbp), ("r8", r.r8),
             ("r9", r.r9), ("r10", r.r10), ("r11", r.r11), ("r12", r.r12),
             ("r13", r.r13), ("r14", r.r14), ("r15", r.r15)],
    zmms := [("zmm0", z.zmm0), ("zmm1", z.zmm1), ("zmm2", z.zmm2), ("zmm3", z.zmm3),
             ("zmm4", z.zmm4), ("zmm5", z.zmm5), ("zmm6", z.zmm6), ("zmm7", z.zmm7),
             ("zmm8", z.zmm8), ("zmm9", z.zmm9), ("zmm10", z.zmm10), ("zmm11", z.zmm11),
             ("zmm12", z.zmm12), ("zmm13", z.zmm13), ("zmm14", z.zmm14), ("zmm15", z.zmm15),
             ("zmm16", z.zmm16), ("zmm17", z.zmm17), ("zmm18", z.zmm18), ("zmm19", z.zmm19),
             ("zmm20", z.zmm20), ("zmm21", z.zmm21), ("zmm22", z.zmm22), ("zmm23", z.zmm23),
             ("zmm24", z.zmm24), ("zmm25", z.zmm25), ("zmm26", z.zmm26), ("zmm27", z.zmm27),
             ("zmm28", z.zmm28), ("zmm29", z.zmm29), ("zmm30", z.zmm30), ("zmm31", z.zmm31)],
    flags := [("cf", f.cf), ("pf", f.pf), ("af", f.af),
              ("zf", f.zf), ("sf", f.sf), ("of", f.of), ("df", s.df)] }

def runKraken (asmCode : String)
    : IO (Except String MachineState) := do
  try
    let prog ← Kraken.X64.Parser.parse (_start ++ ":" ++ asmCode ++ "\n" ++ _end ++ ":")
    let exe := prog.fakeLayout
    let some start := exe.labels.label? _start
      | return .error s!"Missing start label {_start}"
    let endPc := exe.labels.label? _end
    let initState : MachineState := ⟨initData, start⟩
    return exe.eval initState (fun s => some s.pc == endPc)
  catch e =>
    return .error e.toString

/-! ## Oracle extraction from hardware runs

The hardware harness (Kraken/X64/Test/fuzz_x64.py) records the observable state after every
instruction of a sequence, and the signal if one faults. `findOracle` recovers, instruction by
instruction, the values of the `undefined` choices under which Semantics.lean reproduces those states;
`observeHardware` chains them into the witness of `∃ o : Oracle, observe o prog = result`
(Kraken/X64/Observe.lean), or explains the first instruction Kraken gets differently. -/

def NondetSupportingType.width {α} : NondetSupportingType α → Nat
  | .bool => 1 | .statusFlags => 6 | .bitvec w => w.bits | .avx_bitvec w => w.bits

/-- The bit widths of the `undefined` choices `e` makes along the path that `o` resolves. -/
def Effects.choiceWidths [Labels] (o : Oracle) : Effects → List Nat
  | @Effects.undefined _ t cont => match o with
    | v :: o => t.width :: (cont (t.decode v)).choiceWidths o
    | [] => []
  | .resolve_label lbl k => match label? lbl with
    | some a => (k a).choiceWidths o
    | none => []
  | .require_read_access _ ok | .require_write_access _ ok | .require_exec_access _ ok =>
    (ok ()).choiceWidths o
  | _ => []

/-- `x` as a bit string in a fixed order (GPRs, flags, ymms, stack), to locate where a choice lands. -/
def Observation.bits (x : Observation) : Array Bool := Id.run do
  let r := x.regs
  let mut bits : Array Bool := #[]
  for v in [r.rax, r.rbx, r.rcx, r.rdx, r.rsi, r.rdi, r.rsp, r.rbp,
            r.r8, r.r9, r.r10, r.r11, r.r12, r.r13, r.r14, r.r15] do
    for i in [0:64] do bits := bits.push (v.toBitVec.getLsbD i)
  let f := x.status
  bits := bits ++ #[f.cf, f.pf, f.af, f.zf, f.sf, f.of, x.df]
  for i in [0:observedYmms.length] do
    let v := (x.ymms.lookup i).getD 0
    for j in [0:256] do bits := bits.push (v.getLsbD j)
  for i in [0:stackSize] do
    let b := (x.mem.lookup i).getD 0xff
    for j in [0:8] do bits := bits.push (b.toBitVec.getLsbD j)
  return bits

/-- Where Kraken's `k` and the hardware's `h` differ, for reports. -/
def Observation.diff (k h : Observation) : List String := Id.run do
  let mut out := []
  let field (name : String) (a b : Nat) := if a != b then [s!"{name}: Kraken {hex a}, hardware {hex b}"] else []
  for (name, a, b) in List.zip ["rax", "rbx", "rcx", "rdx", "rsi", "rdi", "rsp", "rbp", "r8", "r9", "r10", "r11",
      "r12", "r13", "r14", "r15"] (List.zip (regsOf k.regs) (regsOf h.regs)) do
    out := out ++ field name a.toNat b.toNat
  for (name, a, b) in List.zip ["cf", "pf", "af", "zf", "sf", "of", "df"] (List.zip (flagsOf k) (flagsOf h)) do
    out := out ++ field name a.toNat b.toNat
  for i in [0:observedYmms.length] do
    out := out ++ field s!"ymm{i}" ((k.ymms.lookup i).getD 0).toNat ((h.ymms.lookup i).getD 0).toNat
  for i in [0:stackSize] do
    out := out ++ field s!"stack[{i}]" ((k.mem.lookup i).getD 0xff).toNat ((h.mem.lookup i).getD 0xff).toNat
  return out
where
  regsOf (r : Reg64s) := [r.rax, r.rbx, r.rcx, r.rdx, r.rsi, r.rdi, r.rsp, r.rbp,
    r.r8, r.r9, r.r10, r.r11, r.r12, r.r13, r.r14, r.r15]
  flagsOf (x : Observation) := [x.status.cf, x.status.pf, x.status.af, x.status.zf, x.status.sf, x.status.of, x.df]

/-- Long enough for any one instruction's choices; all zeros. -/
def zeroOracle : Oracle := List.replicate 64 0

/-- An oracle under which `dir` takes `s` to the hardware's `hw`, with the resulting state. Each
`undefined` choice is located by setting all its bits and seeing which bits of the state move, and
is then read off `hw` there; that is exact because Semantics.lean stores a choice directly into
flags, a register or memory. Should it ever not reproduce `hw`, up to 2^12 assignments are tried
outright. -/
def findOracle [Labels] (dir : Directive) (p : Std.Rco Int64) (s : MachineData) (hw : Observation) :
    Option (Oracle × MachineData) := do
  let e := effectsOf dir p s
  let run (o : Oracle) : Option MachineData := match e.run 0 o with
    | (.ok s, _) => some s | _ => none
  let reproduces (o : Oracle) (s : MachineData) : Option (Oracle × MachineData) := do
    guard (Observation.of s == hw); return (o, s)
  let s0 ← run zeroOracle
  let widths := e.choiceWidths zeroOracle
  if widths.isEmpty then return ← reproduces [] s0
  let base := (Observation.of s0).bits
  let hwBits := hw.bits
  let mut o : Oracle := []
  for (w, k) in widths.zipIdx do
    let flipped := (Observation.of (← run (zeroOracle.set k (2 ^ w - 1)))).bits
    let mut v := 0
    let mut j := 0
    for i in [0:flipped.size] do
      if flipped[i]! != base[i]! then
        if hwBits[i]! then v := v ||| 1 <<< j
        j := j + 1
    o := o.concat v
  (do reproduces o (← run o)) <|> do
    guard (widths.sum ≤ 12)
    (assignments widths).findSome? fun o => do reproduces o (← run o)
where
  /-- Every oracle with values of the given widths. -/
  assignments : List Nat → List Oracle
    | [] => [[]]
    | w :: ws => (assignments ws).flatMap fun o => (List.range (2 ^ w)).map (· :: o)

/-- Why Kraken does not reproduce a hardware run: what happens at instruction `instr`. -/
structure Mismatch where
  instr : Nat
  message : String
  diff : List String := []
  /-- How Kraken ends the run there, when it does. -/
  ending : Option Ending := none

/-- The oracle under which Kraken reproduces `states` for `prog`, and what it then observes: the
hardware's states one by one, and for an instruction the hardware did not complete, Kraken's ending
under the rest of the oracle, `[]`, just as `observe` computes it (the harness checks it against the
signal). -/
def observeHardware (prog : Program) (states : Array Observation) : Except Mismatch (Oracle × Result) := do
  let exe := prog.fakeLayout
  let := exe.labels
  let mut (s, o) := (initData, ([] : Oracle))
  for ({addr := pc, directive := dir, size := sz}, i) in exe.withAddresses.zipIdx do
    let p : Std.Rco Int64 := .mk pc (pc + .ofNat sz)
    let e := effectsOf dir p s
    match states[i]? with
    | some hw =>
      match findOracle dir p s hw, (e.run i zeroOracle).1 with
      | some (oi, s'), _ => (s, o) := (s', o ++ oi)
      | none, .ok k =>
        throw { instr := i, message := "Kraken's state differs from the hardware's", diff := (Observation.of k).diff hw }
      | none, .error e =>
        throw { instr := i, message := "Kraken ends the run here, but the hardware completed the instruction", ending := e }
    | none =>
      match (e.run i []).1 with
      | .ok _ => throw { instr := i, message := "the hardware stopped here, but Kraken completes the instruction" }
      | .error e => return (o, { state := .of s, ending := e })
  return (o, { state := .of s, ending := .ok })

/-- A hardware state as the harness sends it: the GPRs in `Reg64s` order, rflags, each ymm as four
little-endian 64-bit words, and the stack bytes that are not `0xff`. -/
structure HardwareState where
  regs : Array Nat
  rflags : Nat
  ymms : Array (Array Nat)
  mem : Array (Nat × Nat)
  deriving FromJson

structure HardwareRunJson where
  seq : String
  states : Array HardwareState
  deriving FromJson

def HardwareState.toObservation (h : HardwareState) : Observation where
  regs := let g (i : Nat) := h.regs[i]!.toUInt64
    { rax := g 0, rbx := g 1, rcx := g 2, rdx := g 3, rsi := g 4, rdi := g 5, rsp := g 6, rbp := g 7,
      r8 := g 8, r9 := g 9, r10 := g 10, r11 := g 11, r12 := g 12, r13 := g 13, r14 := g 14, r15 := g 15 }
  status := let b := h.rflags.testBit
    { cf := b 0, pf := b 2, af := b 4, zf := b 6, sf := b 7, of := b 11 }
  df := h.rflags.testBit 10
  ymms := h.ymms.toList.zipIdx.filterMap fun (ws, i) =>
    let v := ws.zipIdx.foldl (fun acc (w, j) => acc ||| BitVec.ofNat 256 w <<< (64 * j)) (0 : BitVec 256)
    if v == 0 then none else some (i, v)
  mem := h.mem.toList.map fun (i, b) => (i, b.toUInt8)

/-- Whether an access to `w` bytes at `addr` surely faults on the hardware too: the address is not
canonical or in the kernel half, or it is in the unused middle of user space, above the 4 GiB that
hold the harness binary and below the 0x7000_0000_0000 above which the mmap area, the stacks and the
vDSO lie. Kraken's `nonmem` accesses nearer its stack may hit pages the harness has mapped around
it, so they are not observable. -/
def surelyUnmapped (addr : BitVec 64) (w : Nat) : Bool :=
  2 ^ 32 ≤ addr.toNat && addr.toNat + w ≤ 0x7000_0000_0000 || 2 ^ 47 ≤ addr.toNat

def Ending.toJson : Ending → Json
  | .ok => Json.mkObj [("kind", "ok")]
  | .unaligned i a w => Json.mkObj [("kind", "unaligned"), ("instr", i), ("addr", a.toNat), ("w", w)]
  | .unmapped i a w => Json.mkObj [("kind", "unmapped"), ("instr", i), ("addr", a.toNat), ("w", w),
      ("surelyUnmapped", surelyUnmapped a w)]
  | .unsupported i m => Json.mkObj [("kind", "unsupported"), ("instr", i), ("message", m)]

def observeJson (run : HardwareRunJson) : IO Json := do
  let res : Except Mismatch (Oracle × Result) ← match ← (Kraken.X64.Parser.parse run.seq).toBaseIO with
    | .ok prog => pure (observeHardware prog (run.states.map (·.toObservation)))
    | .error e => pure (.error { instr := 0, message := s!"parse error: {e}" })
  return match res with
    | .ok (o, r) => Json.mkObj [("ok", true), ("ending", r.ending.toJson), ("lean", observationDecl run.seq o r)]
    | .error m => Json.mkObj [("ok", false), ("instr", m.instr), ("error", m.message), ("diff", toJson m.diff),
        ("ending", match m.ending with | some e => e.toJson | none => Json.null)]

/-! ## Random instruction sequence generation -/

instance : Gen Width := ⟨gen_ctors% Width⟩
instance : Gen AvxWidth := ⟨gen_ctors% AvxWidth⟩
instance : Gen RegMm := ⟨gen_ctors% RegMm⟩
instance : Gen Reg64 := ⟨gen_ctors% Reg64⟩
instance : Gen CondCode := ⟨gen_ctors% CondCode⟩
instance : Gen AddrIndex := ⟨gen_ctors% AddrIndex⟩

-- No nop lengths or alignments; other control flow is rejected by `genSequence`.
instance : Gen Nat := ⟨failure⟩
-- A string instruction whose pointers leave the stack mapping faults, and the candidate is dropped.
instance : Gen Bool := ⟨pick #[true, false]⟩
instance : Gen Int64 := ⟨genInt64 #[3, 8, 16, 32, 64]⟩
-- Code addresses differ between Kraken's layout and the hardware binary, so no labels, nor
-- `before/after_current_instruction`, nor rip-relative addressing.
instance : Gen ConstExpr := ⟨.int64 <$> gen⟩
instance : Gen RegOrRip := ⟨.reg <$> gen⟩
-- Indexed families, which `gen_ctors%` can't handle.
instance {w} : Gen (Reg w) where gen := match w with
  | .W8 => oneOf #[(.low · .W8) <$> gen, pick #[.ah, .bh, .ch, .dh]] | w => (.low · w) <$> gen
instance {w} : Gen (AvxReg w) where gen := match w with
  | .W128 => .xmm <$> gen | .W256 => .ymm <$> gen | .W512 => .zmm <$> gen
-- Half of all addresses are slots in Kraken's stack mapping [rsp - 800, rsp) (usable when the
-- instruction's address size is 64 bits).
instance : Gen AddrExpr := ⟨oneOf #[gen_ctors% AddrExpr,
  return { base := some (.reg .rsp), idx := none, disp := .int64 (.ofInt (-1 - (← nextNat stackSize))) }]⟩

instance : Gen ShiftCountExpr := ⟨gen_ctors% ShiftCountExpr⟩
-- Control flow (`jmp`/`call`) cannot run straight-line; numeric targets are also rejected by the parser.
instance : Gen RelRegOrMem := ⟨failure⟩
instance {w} : Gen (RegOrMem w) := ⟨gen_ctors% RegOrMem⟩
instance {w} : Gen (Operand w) := ⟨gen_ctors% Operand⟩
instance {w} : Gen (AvxRegOrMem w) := ⟨gen_ctors% AvxRegOrMem⟩
instance {w} : Gen (Operation w) := ⟨gen_ctors% Operation⟩
instance {w} : Gen (AvxOperation w) := ⟨gen_ctors% AvxOperation⟩
-- Address size in 64-bit mode is 32 or 64 bits.
instance : Gen Instr := ⟨oneOf #[
  do let aw ← pick #[.W32, .W64]; let w ← gen; return .regular aw w (← gen),
  do let aw ← pick #[.W32, .W64]; let w ← gen; return .avx aw w (← gen)]⟩

-- APX is excluded because the hardware lacks it (e.g. `imul %edx, %r12d, %edi`), AVX-512 because
-- the harness only observes ymm0-15.
def runAssembler (path : System.FilePath) : IO IO.Process.Output :=
  IO.Process.output { cmd := "as", args := #["-march=+noapx_f+noavx512f", "-o", "/dev/null", path.toString] }

def Instr.withAddrSize (aw : Width) : Instr → Instr
  | .regular _ w op => .regular aw w op
  | .avx _ w op => .avx aw w op

/-- One random instruction in AT&T syntax paired with its AST. A separate definition so that the
`Instr` generator, which grows with every opcode family, is compiled once rather than specialized
into `genPool`. -/
def genInstr : StateM StdGen (Option (String × Instr)) :=
  (do
    let i : Instr ← gen
    match i with
    | .regular _ w (.movsx (w' := w') _ _) | .regular _ w (.movzx (w' := w') _ _) =>
      guard (w'.bits < w.bits)
    | .regular _ w (.setcc _ _) => guard (w == Width.W8)
    | .avx _ _ (.vmovIn n _ _) | .avx _ _ (.vmovOut n _ _) => guard (n == Width.W32 || n == Width.W64)
    | _ => pure ()
    let s := Kraken.X64.ATT.instr i
    let i := if s == Kraken.X64.ATT.instr (i.withAddrSize .W64) then i.withAddrSize .W64 else i
    return (s, i)).run

def genPool (n : Nat) : StateM StdGen (Array (String × Instr)) :=
  (Array.range n).filterMapM fun _ => genInstr

/-- Builds a pool of instructions grouped by mnemonic, keeping up to `poolTarget` forms for each
mnemonic. `only` restricts the set of mnemonics in the pool. -/
def buildPool (g : StdGen) (only : Array String := #[]) :
    IO (Array (String × Array (String × Program)) × StdGen) := do
  let mut forms : Std.HashMap String (Array (String × Program)) := {}
  let mut g := g
  for _ in [0 : if only.isEmpty then 8 else 64] do
    let (cands, g') := (genPool 5000).run g
    g := g'
    let mut freshMap : Std.HashMap String Instr := {}
    let mut fresh : Array String := #[]
    for (c, i) in cands do
      let m := mnemonic c
      let seen := forms.getD m #[]
      if (only.isEmpty || only.any (m.startsWith ·)) && seen.size < poolTarget
          && !seen.any (·.1 == c) && !freshMap.contains c then
        freshMap := freshMap.insert c i
        fresh := fresh.push c
    if fresh.isEmpty then continue
    for c in ← filterAssemblable runAssembler fresh do
      let m := mnemonic c
      let seen := forms.getD m #[]
      if seen.size < poolTarget && !seen.any (·.1 == c) then
        if let some i := freshMap[c]? then
          forms := forms.insert m (seen.push (c, [.instr i]))
  return (forms.toArray.qsort (·.1 < ·.1), g)

def xmmOfNat (n : Nat) : AvxReg .W128 :=
  .xmm (observedYmms[n]?.getD .mm0)

/-- Loads a random 64-bit value into a register other than rsp, or sets up a stack pointer or small
count (for string ops, memory operands, and shifts by `%cl`). -/
def genSeed : GenM (String × Program) := do
  let leaq (r : Reg64) (off : Nat) : String × Program :=
    (s!"leaq -{off}(%rsp), {Kraken.X64.ATT.reg (.low r .W64)}",
     [.instr (.regular .W64 .W64 (.lea (.low r .W64)
       { base := some (.reg .rsp), idx := none, disp := .int64 (.ofInt (-off)) }))])
  let movSmall (r : Reg64) (n : Nat) : String × Program :=
    (s!"movq ${n}, {Kraken.X64.ATT.reg (.low r .W64)}",
     [.instr (.regular .W64 .W64 (.mov (.reg (.low r .W64)) (.imm (.int64 (.ofNat n)))))])
  match ← nextNat 4 with
  | 0 => return leaq (← pick #[.rsi, .rdi]) (100 + (← nextNat 600))
  | 1 => return movSmall .rcx (← nextNat 12)
  | _ => pure ()
  let r ← gen; guard (r != Reg64.rsp)
  let rStr := Kraken.X64.ATT.reg (.low r .W64)
  let v ← nextNat (2 ^ 64)
  let movabsStr := s!"movabsq ${v}, {rStr}"
  let movabsDir : Directive :=
    .instr (.regular .W64 .W64 (.mov (.reg (.low r .W64)) (.imm (.int64 (.ofNat v)))))
  oneOf #[
    pure (movabsStr, [movabsDir]),
    do return leaq r (100 + (← nextNat 600)),
    do return movSmall r (← nextNat 16),
    do
      let k ← nextNat 16
      let slot (d : Int) : AddrExpr := { base := some (.reg .rsp), idx := none, disp := .int64 (.ofInt d) }
      return (s!"{movabsStr}\nmovq {rStr}, -16(%rsp)\nmovq {rStr}, -8(%rsp)\nmovups -16(%rsp), %xmm{k}",
        [movabsDir,
         .instr (.regular .W64 .W64 (.mov (.mem (slot (-16))) (.reg (.low r .W64)))),
         .instr (.regular .W64 .W64 (.mov (.mem (slot (-8))) (.reg (.low r .W64)))),
         .instr (.avx .W64 .W128 (.movups (.avx (xmmOfNat k)) (.mem (slot (-16)))))])]

/-- Whether a sequence may end with `e`: a fault the hardware shows as a signal. -/
def observableEnding : Ending → Bool
  | .unaligned .. => true
  | .unmapped _ a w => surelyUnmapped a w
  | .ok | .unsupported .. => false

/-- Four random register initializations (`genSeed`) followed by up to `length` instructions drawn
uniformly by mnemonic from `pool`, each accepted once Semantics.lean runs it in the current state
(with every `undefined` choice zero); the last slot may instead fault (`observableEnding`). -/
def genSequence (pool : Array (String × Array (String × Program))) (length : Nat) :
    StateM StdGen (String × Array String) := do
  let mut (d, lines, drawn) := (initData, #[], (#[] : Array String))
  for _ in [0 : 4] do
    for _ in [0 : 200] do
      let some (cand, prog) ← genSeed.run | continue
      if let (d', .ok) := runFrom zeroOracle d prog then
        (d, lines) := (d', lines.push cand); break
  for slot in [0 : length] do
    let isLast := slot + 1 == length
    let mut accepted := false
    for _ in [0 : 10] do
      if accepted then break
      let some (m, forms) ← (pick pool).run | continue
      for _ in [0 : 20] do
        let some (cand, prog) ← (pick forms).run | continue
        match runFrom zeroOracle d prog with
        | (d', .ok) =>
          (d, lines, drawn, accepted) := (d', lines.push cand, drawn.push m, true); break
        | (_, e) =>
          if isLast && observableEnding e then
            (lines, drawn, accepted) := (lines.push cand, drawn.push m, true); break
  return ("\n".intercalate lines.toList, drawn)

public def main (args : List String) : IO UInt32 := do
  match args with
  | ["--generate"] =>
    let req ← IO.ofExcept (Json.parse (← (← IO.getStdin).readToEnd))
    let seed ← IO.ofExcept (req.getObjValAs? Nat "seed")
    let count ← IO.ofExcept (req.getObjValAs? Nat "count")
    let length ← IO.ofExcept (req.getObjValAs? Nat "length")
    let only ← IO.ofExcept (req.getObjValAs? (Array String) "only")
    let (pool, g) ← buildPool (mkStdGen seed) only
    let (results, _) := ((List.range count).mapM fun _ => genSequence pool length).run g
    let runs := (results.toArray.flatMap (·.2)).foldl (init := ({} : Std.HashMap String Nat))
      fun acc m => acc.insert m (acc.getD m 0 + 1)
    IO.println (Json.mkObj [
      ("pool", toJson (pool.map (·.1))),
      ("seqs", toJson (results.map (·.1))),
      ("runs", Json.mkObj (runs.toList.map fun (m, n) => (m, toJson n)))]).compress
    return 0
  | ["--observe"] =>
    let raw ← (← IO.getStdin).readToEnd
    let runs ← IO.ofExcept (Json.parse raw >>= fromJson? (α := Array HardwareRunJson))
    IO.println (toJson (← runs.mapM observeJson)).compress
    return 0
  | _ => pure ()

  if args.isEmpty then return 1

  let asmCode ← IO.FS.readFile args[0]!

  match ← runKraken asmCode with
  | .ok {data, ..} =>
      IO.println (toJson (summarize data)).compress
      return 0
  | .error e =>
      IO.eprintln s!"Kraken Semantic Error: {e}"
      return 1
