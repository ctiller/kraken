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

/-! `xadd`, `cmpxchg`, `cmpxchg8b`, `cmpxchg16b`: alignment, access spans, DF, and 32-bit mismatch. -/

private def addr1000 (off : Int64 := 0) : AddrExpr := ⟨none, none, .int64 (0x1000 + off)⟩

private def interpOp {w : Width} (op : Operation w) (st : MachineData) : Effects :=
  let : AddressSize := ⟨.W64⟩
  op.interp ⟨0, 1⟩ st (fun st => .done ⟨st, 1⟩) (fun _ _ => .unimplemented "jump")

-- `cmpxchg16b` faults with `#GP` when misaligned.
#guard match interpOp (w := .W64) (.cmpxchg16b (addr1000 8)) s with
  | .gp_unaligned addr bytes => addr == 0x1008 && bytes == 16
  | _ => false
#guard match interpOp (w := .W64) (.cmpxchg16b (addr1000 1)) s with
  | .gp_unaligned addr bytes => addr == 0x1001 && bytes == 16
  | _ => false

-- `cmpxchg16b` checks a single 16-byte read and 16-byte write span on both match and mismatch.
#guard accessChecks (interpOp (w := .W64) (.cmpxchg16b (addr1000)) s) ==
  some ([(0x1000, 0x1010)], [(0x1000, 0x1010)])
#guard accessChecks (interpOp (w := .W64) (.cmpxchg16b (addr1000)) busy) ==
  some ([(0x1000, 0x1010)], [(0x1000, 0x1010)])

-- `cmpxchg8b` allows unaligned addresses and checks 8-byte read and write spans on match and mismatch.
#guard accessChecks (interpOp (w := .W64) (.cmpxchg8b (addr1000 1)) s) ==
  some ([(0x1001, 0x1009)], [(0x1001, 0x1009)])
#guard accessChecks (interpOp (w := .W64) (.cmpxchg8b (addr1000 1)) busy) ==
  some ([(0x1001, 0x1009)], [(0x1001, 0x1009)])

-- `cmpxchg` writes memory back even on mismatch (both read and write access checks).
#guard accessChecks (interpOp (w := .W64) (.cmpxchg (.mem (addr1000)) .rbx) busy) ==
  some ([(0x1000, 0x1008)], [(0x1000, 0x1008)])

-- 32-bit register `cmpxchg` mismatch is nondeterministic in the upper 32 bits of `dst`.
#guard match interpOp (w := .W32) (.cmpxchg (.reg .ebx) .ecx)
    { s with regs := { rax := 0xAAAAAAAA11111111, rbx := 0xBBBBBBBB22222222, rcx := 0xCCCCCCCC33333333 } } with
  | @Effects.undefined _ .bool cont =>
    match cont false, cont true with
    | .done sNoWrite, .done sWrite =>
      sNoWrite.data.regs.rax == 0x22222222 && sNoWrite.data.regs.rbx == 0xBBBBBBBB22222222 &&
      sWrite.data.regs.rax == 0x22222222 && sWrite.data.regs.rbx == 0x22222222
    | _, _ => false
  | _ => false

-- DF is preserved across `xadd`, `cmpxchg`, `cmpxchg8b`, and `cmpxchg16b`.
private partial def evalDet : Effects → Option MachineData
  | .done st => some st.data
  | .require_read_access _ ok | .require_write_access _ ok => evalDet (ok ())
  | _ => none

#guard (evalDet (interpOp (w := .W64) (.xadd (.reg .rbx) .rax) { busy with df := true })).map (·.df) == some true
#guard (evalDet (interpOp (w := .W64) (.cmpxchg (.reg .rbx) .rcx) { busy with df := true })).map (·.df) == some true
#guard (evalDet (interpOp (w := .W64) (.cmpxchg8b (addr1000)) { busy with df := true })).map (·.df) == some true
#guard (evalDet (interpOp (w := .W64) (.cmpxchg16b (addr1000)) { busy with df := true })).map (·.df) == some true
