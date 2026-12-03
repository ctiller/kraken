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

/-! `loop`/`loope`/`loopne` label resolution and `addr32` counter decrement. -/
#guard match (letI : AddressSize := ⟨.W32⟩
    Operation.interp (w := .W64) (.loop "loop_tgt") ⟨0, 3⟩
      { s with regs := { rcx := 0x1234567800000002 } }
      (fun st => .done ⟨st, 3⟩) (fun a st => .done ⟨st, a⟩)) with
  | .resolve_label l k => l == "loop_tgt" &&
      match k 0x42 with | .done st => st.data.regs.rcx == 1 && st.pc == 0x42 | _ => false
  | _ => false

/-! `addr32 xlat` wraps the 32-bit address before zero-extending to 64 bits. -/
#guard match (letI : AddressSize := ⟨.W32⟩
    let mem : Mem 64 := ([0x77] : List UInt8).At 0x000000000000000f
    let st : MachineData := { dmem := mem, regs := { rax := 0x123456789abcde10, rbx := 0xdeadbeefffffffff } }
    Operation.interp (w := .W8) .xlat ⟨0, 2⟩ st (fun st => .done ⟨st, 2⟩) (fun _ _ => .unimplemented "jump")) with
  | .require_read_access p ok =>
      p.lower.val == 0x0f && p.upper.val == 0x10 &&
      match ok () with
      | .done st => st.data.regs.rax == 0x123456789abcde77 && st.data.regs.rbx == 0xdeadbeefffffffff
      | _ => false
  | _ => false

/-! `addr32 rep` string instructions with zero count leave upper halves independently undefined. -/
#guard match (letI : AddressSize := ⟨.W32⟩
    let st : MachineData := { s with regs := { rax := 0x5555555566666666, rcx := 0x1111111100000000, rsi := 0x2222222200000000 } }
    Operation.interp (w := .W32) (.lods true) ⟨0, 3⟩ st (fun st => .done ⟨st, 3⟩) (fun _ _ => .unimplemented "jump")) with
  | @Effects.undefined _ t1 k1 =>
    match k1 (t1.from_hash (-1)) with
    | @Effects.undefined _ t2 k2 =>
      match k2 (t2.from_hash 0) with
      | .done st => st.data.regs.rcx == 0 && st.data.regs.rsi == 0x2222222200000000 && st.data.regs.rax == 0x5555555566666666
      | _ => false
    | _ => false
  | _ => false
