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

/-! Exact memory access spans (1/2/4/8 bytes, unaligned) for SIMD↔GPR and half-XMM transfers. -/

private def avxAccessChecks (op : AvxOperation .W128) (addr : Int64) :
    Option (List (Nat × Nat) × List (Nat × Nat)) :=
  letI : AddressSize := ⟨.W64⟩
  let st : MachineData := { s with regs := { rax := addr.toUInt64 } }
  accessChecks (op.interp ⟨0, 4⟩ st fun st => .done ⟨st, 4⟩)

private def raxMem : AddrExpr := ⟨some (.reg .rax), none, .int64 0⟩
private def xmm0 : AvxReg .W128 := .xmm .mm0
private def xmm1 : AvxReg .W128 := .xmm .mm1

-- Legacy movd (4B) and movq (8B), unaligned
#guard avxAccessChecks (.movIn .W32 xmm0 (.mem raxMem)) 0x1001 == some ([(0x1001, 0x1005)], [])
#guard avxAccessChecks (.movOut .W32 (.mem raxMem) xmm0) 0x1001 == some ([], [(0x1001, 0x1005)])
#guard avxAccessChecks (.movIn .W64 xmm0 (.mem raxMem)) 0x1001 == some ([(0x1001, 0x1009)], [])
#guard avxAccessChecks (.movOut .W64 (.mem raxMem) xmm0) 0x1001 == some ([], [(0x1001, 0x1009)])

-- Half-XMM loads/stores (8B, unaligned)
#guard avxAccessChecks (.movlpsLoad xmm0 raxMem) 0x1001 == some ([(0x1001, 0x1009)], [])
#guard avxAccessChecks (.movhpsLoad xmm0 raxMem) 0x1001 == some ([(0x1001, 0x1009)], [])
#guard avxAccessChecks (.movlpdLoad xmm0 raxMem) 0x1001 == some ([(0x1001, 0x1009)], [])
#guard avxAccessChecks (.movhpdLoad xmm0 raxMem) 0x1001 == some ([(0x1001, 0x1009)], [])
#guard avxAccessChecks (.movlpsStore raxMem xmm0) 0x1001 == some ([], [(0x1001, 0x1009)])
#guard avxAccessChecks (.movhpsStore raxMem xmm0) 0x1001 == some ([], [(0x1001, 0x1009)])
#guard avxAccessChecks (.movlpdStore raxMem xmm0) 0x1001 == some ([], [(0x1001, 0x1009)])
#guard avxAccessChecks (.movhpdStore raxMem xmm0) 0x1001 == some ([], [(0x1001, 0x1009)])
#guard avxAccessChecks (.vmovlpsLoad xmm0 xmm1 raxMem) 0x1001 == some ([(0x1001, 0x1009)], [])
#guard avxAccessChecks (.vmovhpsLoad xmm0 xmm1 raxMem) 0x1001 == some ([(0x1001, 0x1009)], [])
#guard avxAccessChecks (.vmovlpdLoad xmm0 xmm1 raxMem) 0x1001 == some ([(0x1001, 0x1009)], [])
#guard avxAccessChecks (.vmovhpdLoad xmm0 xmm1 raxMem) 0x1001 == some ([(0x1001, 0x1009)], [])
#guard avxAccessChecks (.vmovlpsStore raxMem xmm0) 0x1001 == some ([], [(0x1001, 0x1009)])
#guard avxAccessChecks (.vmovhpsStore raxMem xmm0) 0x1001 == some ([], [(0x1001, 0x1009)])
#guard avxAccessChecks (.vmovlpdStore raxMem xmm0) 0x1001 == some ([], [(0x1001, 0x1009)])
#guard avxAccessChecks (.vmovhpdStore raxMem xmm0) 0x1001 == some ([], [(0x1001, 0x1009)])

-- Lane extracts to memory: 1B / 2B / 4B / 8B (even if gw != lane width)
#guard avxAccessChecks (.pextrb .W8 (.mem raxMem) xmm0 (.int64 3)) 0x1001 == some ([], [(0x1001, 0x1002)])
#guard avxAccessChecks (.pextrb .W64 (.mem raxMem) xmm0 (.int64 3)) 0x1001 == some ([], [(0x1001, 0x1002)])
#guard avxAccessChecks (.vpextrb .W8 (.mem raxMem) xmm0 (.int64 3)) 0x1001 == some ([], [(0x1001, 0x1002)])
#guard avxAccessChecks (.pextrw .W16 (.mem raxMem) xmm0 (.int64 3)) 0x1001 == some ([], [(0x1001, 0x1003)])
#guard avxAccessChecks (.pextrw .W64 (.mem raxMem) xmm0 (.int64 3)) 0x1001 == some ([], [(0x1001, 0x1003)])
#guard avxAccessChecks (.vpextrw .W16 (.mem raxMem) xmm0 (.int64 3)) 0x1001 == some ([], [(0x1001, 0x1003)])
#guard avxAccessChecks (.pextrd (.mem raxMem) xmm0 (.int64 1)) 0x1001 == some ([], [(0x1001, 0x1005)])
#guard avxAccessChecks (.vpextrd (.mem raxMem) xmm0 (.int64 1)) 0x1001 == some ([], [(0x1001, 0x1005)])
#guard avxAccessChecks (.extractps .W32 (.mem raxMem) xmm0 (.int64 1)) 0x1001 == some ([], [(0x1001, 0x1005)])
#guard avxAccessChecks (.vextractps .W32 (.mem raxMem) xmm0 (.int64 1)) 0x1001 == some ([], [(0x1001, 0x1005)])
#guard avxAccessChecks (.pextrq (.mem raxMem) xmm0 (.int64 1)) 0x1001 == some ([], [(0x1001, 0x1009)])
#guard avxAccessChecks (.vpextrq (.mem raxMem) xmm0 (.int64 1)) 0x1001 == some ([], [(0x1001, 0x1009)])

-- Lane inserts from memory: 1B / 2B / 4B / 8B (even if gw != lane width)
#guard avxAccessChecks (.pinsrb .W8 xmm0 (.mem raxMem) (.int64 3)) 0x1001 == some ([(0x1001, 0x1002)], [])
#guard avxAccessChecks (.pinsrb .W64 xmm0 (.mem raxMem) (.int64 3)) 0x1001 == some ([(0x1001, 0x1002)], [])
#guard avxAccessChecks (.vpinsrb .W8 xmm0 xmm1 (.mem raxMem) (.int64 3)) 0x1001 == some ([(0x1001, 0x1002)], [])
#guard avxAccessChecks (.pinsrw .W16 xmm0 (.mem raxMem) (.int64 3)) 0x1001 == some ([(0x1001, 0x1003)], [])
#guard avxAccessChecks (.pinsrw .W64 xmm0 (.mem raxMem) (.int64 3)) 0x1001 == some ([(0x1001, 0x1003)], [])
#guard avxAccessChecks (.vpinsrw .W16 xmm0 xmm1 (.mem raxMem) (.int64 3)) 0x1001 == some ([(0x1001, 0x1003)], [])
#guard avxAccessChecks (.pinsrd xmm0 (.mem raxMem) (.int64 1)) 0x1001 == some ([(0x1001, 0x1005)], [])
#guard avxAccessChecks (.vpinsrd xmm0 xmm1 (.mem raxMem) (.int64 1)) 0x1001 == some ([(0x1001, 0x1005)], [])
#guard avxAccessChecks (.pinsrq xmm0 (.mem raxMem) (.int64 1)) 0x1001 == some ([(0x1001, 0x1009)], [])
#guard avxAccessChecks (.vpinsrq xmm0 xmm1 (.mem raxMem) (.int64 1)) 0x1001 == some ([(0x1001, 0x1009)], [])
