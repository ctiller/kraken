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

/-! Fences, prefetches, and multi-byte NOPs perform no memory accesses and leave state unchanged. -/

private def unmappedAddr : AddrExpr := ⟨none, none, .int64 0⟩

#guard (letI : AddressSize := ⟨.W64⟩
  let noAccess (op : Operation .W64) : Bool :=
    accessChecks (op.interp ⟨0, 1⟩ busy (fun s => .done ⟨s, 1⟩) (fun _ _ => .unimplemented "jump")) ==
      some ([], []) &&
    runOp op busy == some busy
  [.pause, .lfence, .mfence, .sfence, .endbr64,
   .prefetcht0 unmappedAddr, .prefetcht1 unmappedAddr, .prefetcht2 unmappedAddr,
   .prefetchnta unmappedAddr, .prefetchw unmappedAddr,
   .nopm (.mem unmappedAddr), .nopm (.reg .rax)].all noAccess)

/-! `movnti` checks write access at its operand width and leaves registers and flags unchanged. -/

private partial def execEffects : Effects → Option MachineData
  | .done st => some st.data
  | .require_read_access _ ok | .require_write_access _ ok => execEffects (ok ())
  | _ => none

#guard (letI : AddressSize := ⟨.W64⟩
  let addr : AddrExpr := ⟨none, none, .int64 0x1000⟩
  let busyDf : MachineData := { busy with df := true }
  let eff32 := Operation.interp (w := .W32) (.movnti addr .eax) ⟨0, 1⟩ busyDf
    (fun st => .done ⟨st, 1⟩) (fun _ _ => .unimplemented "jump")
  let eff64 := Operation.interp (w := .W64) (.movnti addr .rax) ⟨0, 1⟩ busyDf
    (fun st => .done ⟨st, 1⟩) (fun _ _ => .unimplemented "jump")
  accessChecks eff32 == some ([], [(0x1000, 0x1004)]) &&
  accessChecks eff64 == some ([], [(0x1000, 0x1008)]) &&
  execEffects eff32 == some { busyDf with dmem := Mem.storeInt busyDf.dmem 0x1000 4 7 } &&
  execEffects eff64 == some { busyDf with dmem := Mem.storeInt busyDf.dmem 0x1000 8 7 })

#guard (letI : AddressSize := ⟨.W32⟩
  let s32 : MachineData := { s with regs := { rax := 0x0000000100001000, rbx := 0x1122334455667788 } }
  let addr : AddrExpr := ⟨some (.reg .rax), none, .int64 0⟩
  let eff := Operation.interp (w := .W32) (.movnti addr .ebx) ⟨0, 1⟩ s32
    (fun st => .done ⟨st, 1⟩) (fun _ _ => .unimplemented "jump")
  accessChecks eff == some ([], [(0x1000, 0x1004)]) &&
  execEffects eff == some { s32 with dmem := Mem.storeInt s32.dmem 0x1000 4 0x55667788 })
