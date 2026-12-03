module

import Kraken.X64.Semantics
meta import Kraken.X64.Semantics

/-! Concrete-evaluation tests of semantics that the native asm tests can't observe. -/

private partial def accessChecks :
    Effects → Option (List (Nat × Nat) × List (Nat × Nat))
  | .done _ => some ([], [])
  | .require_read_access p ok => (accessChecks (ok ())).map fun (rs, ws) => ((p.lower.val, p.upper.val) :: rs, ws)
  | .require_write_access p ok => (accessChecks (ok ())).map fun (rs, ws) => (rs, (p.lower.val, p.upper.val) :: ws)
  | _ => none

/-- 64 bytes of data memory at `0x1000`. -/
private def s : MachineData := { dmem := (List.replicate 64 0).At 0x1000 }

#guard accessChecks (s.loadAvx 0x1000 .W128 fun _ s => .done ⟨s, 0⟩) ==
  some ([(0x1000, 0x1010)], [])
#guard accessChecks (s.loadAvx 0x1000 .W256 fun _ s => .done ⟨s, 0⟩) ==
  some ([(0x1000, 0x1020)], [])
#guard accessChecks (s.loadAvx 0x1000 .W512 fun _ s => .done ⟨s, 0⟩) ==
  some ([(0x1000, 0x1040)], [])
#guard accessChecks (s.storeAvx (w := .W128) 0x1000 0 fun s => .done ⟨s, 0⟩) ==
  some ([], [(0x1000, 0x1010)])
#guard accessChecks (s.storeAvx (w := .W256) 0x1000 0 fun s => .done ⟨s, 0⟩) ==
  some ([], [(0x1000, 0x1020)])
#guard accessChecks (s.storeAvx (w := .W512) 0x1000 0 fun s => .done ⟨s, 0⟩) ==
  some ([], [(0x1000, 0x1040)])

#guard ([Width.W8, .W16, .W32, .W64].all fun w =>
  accessChecks (s.load 0x1000 w fun _ s => .done ⟨s, 0⟩) ==
    some ([(0x1000, 0x1000 + w.bytes)], []) &&
  accessChecks (s.store (w := w) 0x1000 0 fun s => .done ⟨s, 0⟩) ==
    some ([], [(0x1000, 0x1000 + w.bytes)]))

#guard accessChecks (s.loadAvx 0x1001 .W128 fun _ s => .done ⟨s, 0⟩) ==
  some ([(0x1001, 0x1011)], [])
#guard match s.loadAvx 0x1001 .W128 (fun _ s => .done ⟨s, 0⟩) (checkAlign := true) with
  | .gp_unaligned addr bytes => addr == 0x1001 && bytes == 16
  | _ => false
#guard match s.storeAvx (w := .W128) 0x1001 0 (fun s => .done ⟨s, 0⟩) (checkAlign := true) with
  | .gp_unaligned addr bytes => addr == 0x1001 && bytes == 16
  | _ => false

private def wrapping : MachineData :=
  { dmem := (List.replicate 64 0).At 0xfffffffffffffff8 }

#guard accessChecks (wrapping.load 0xffffffffffffffff .W8 fun _ s => .done ⟨s, 0⟩) ==
  some ([(0xffffffffffffffff, UInt64.size)], [])
#guard accessChecks (wrapping.loadAvx 0xfffffffffffffff8 .W128 fun _ s => .done ⟨s, 0⟩) ==
  some ([(0xfffffffffffffff8, UInt64.size), (0, 8)], [])
#guard accessChecks (wrapping.storeAvx (w := .W128) 0xfffffffffffffff8 0 fun s => .done ⟨s, 0⟩) ==
  some ([], [(0xfffffffffffffff8, UInt64.size), (0, 8)])

/-! `cld`/`std` write only the direction flag. -/

private def runOp (op : Operation .W64) (s : MachineData) : Option MachineData :=
  let : AddressSize := ⟨.W64⟩
  match op.interp ⟨0, 1⟩ s (fun s => .done ⟨s, 1⟩) (fun _ _ => .unimplemented "jump") with
  | .done st => some st.data
  | _ => none

/-- A state with every status flag set and some register and memory contents. -/
private def busy : MachineData :=
  { s with regs := { rax := 7 }, status := .mk true true true true true true }

#guard runOp .std busy == some { busy with df := true }
#guard runOp .cld { busy with df := true } == some busy
#guard runOp .cld busy == some busy
#guard (runOp .std busy >>= runOp .std) == some { busy with df := true }
#guard (runOp .std busy >>= runOp .cld) == some busy

#guard match ConstExpr.interp (.add (.label "missing") (.int64 4)) ⟨0, 5⟩ (fun _ => .done ⟨s, 0⟩) with
  | .resolve_label l _ => l == "missing"
  | _ => false

#guard match (letI : AddressSize := ⟨.W64⟩
    Operation.interp (w := .W64) (.jcc .z "missing_target") ⟨0, 2⟩ { s with status := { s.status with zf := true } } (fun st => .done ⟨st, 2⟩) (fun a st => .done ⟨st, a⟩)) with
  | .resolve_label l _ => l == "missing_target"
  | _ => false

/-! Packed bit tests and scalar FP comparisons: memory span, alignment, `df` and vector preservation. -/

private def runAvxEffects {w : AvxWidth} (op : AvxOperation w) (st : MachineData) : Effects :=
  let : AddressSize := ⟨.W64⟩
  op.interp ⟨0, 1⟩ st (fun st => .done ⟨st, 1⟩)

private def runAvx {w : AvxWidth} (op : AvxOperation w) (st : MachineData) : Option MachineData :=
  let rec go : Effects → Option MachineData
    | .done st => some st.data
    | .require_read_access _ ok => go (ok ())
    | _ => none
  go (runAvxEffects op st)

private def memAt (addr : Int64) : AddrExpr := ⟨none, none, .int64 addr⟩

-- `ptest` requires 16-byte alignment and reads 16 bytes; VEX tests allow unaligned access.
#guard accessChecks (runAvxEffects (.ptest (.xmm .mm0) (.mem (memAt 0x1000))) s) ==
  some ([(0x1000, 0x1010)], [])
#guard match runAvxEffects (.ptest (.xmm .mm0) (.mem (memAt 0x1001))) s with
  | .gp_unaligned addr bytes => addr == 0x1001 && bytes == 16
  | _ => false
#guard accessChecks (runAvxEffects (.vptest (.xmm .mm0) (.mem (memAt 0x1001))) s) ==
  some ([(0x1001, 0x1011)], [])
#guard accessChecks (runAvxEffects (.vptest (.ymm .mm0) (.mem (memAt 0x1001))) s) ==
  some ([(0x1001, 0x1021)], [])
#guard accessChecks (runAvxEffects (.vtestps (.ymm .mm0) (.mem (memAt 0x1001))) s) ==
  some ([(0x1001, 0x1021)], [])
#guard accessChecks (runAvxEffects (.vtestpd (.ymm .mm0) (.mem (memAt 0x1001))) s) ==
  some ([(0x1001, 0x1021)], [])

-- Scalar FP comparisons read only 4 bytes (`*ss`) or 8 bytes (`*sd`) without alignment checks.
#guard [AvxOperation.ucomiss, .comiss, .vucomiss, .vcomiss].all fun mk =>
  accessChecks (runAvxEffects (mk (.xmm .mm0) (.mem (memAt 0x1001))) s) ==
    some ([(0x1001, 0x1005)], [])
#guard [AvxOperation.ucomisd, .comisd, .vucomisd, .vcomisd].all fun mk =>
  accessChecks (runAvxEffects (mk (.xmm .mm0) (.mem (memAt 0x1001))) s) ==
    some ([(0x1001, 0x1009)], [])

-- `df` and vector registers (including upper bits) are preserved; `OF`, `SF`, `AF` are cleared.
private def busyVec : MachineData :=
  { busy with
    df := true
    zmms := { zmm0 := (0xdeadbeef#512 <<< 128) ||| 0x8000000000000000#512 -- -0.0 (f64) and +0.0 (f32)
              zmm1 := (0xcafebabe#512 <<< 128) ||| 0x0000000000000000#512 } } -- +0.0

#guard runAvx (.ucomisd (.xmm .mm0) (.avx (.xmm .mm1))) busyVec ==
  some { busyVec with status := { cf := false, pf := false, af := false, zf := true, sf := false, of := false } }
#guard runAvx (.vucomiss (.xmm .mm0) (.avx (.xmm .mm1))) busyVec ==
  some { busyVec with status := { cf := false, pf := false, af := false, zf := true, sf := false, of := false } }
#guard runAvx (.ptest (.xmm .mm0) (.avx (.xmm .mm1))) busyVec ==
  some { busyVec with status := { cf := true, pf := false, af := false, zf := true, sf := false, of := false } }
#guard runAvx (.vtestpd (.ymm .mm0) (.avx (.ymm .mm1))) busyVec ==
  some { busyVec with status := { cf := true, pf := false, af := false, zf := true, sf := false, of := false } }
