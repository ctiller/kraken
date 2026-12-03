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

/-! Memory access spans and alignment for `insertps`, `movddup`, and legacy vs VEX SIMD ops. -/

private def runAvxEffects {w : AvxWidth} (op : AvxOperation w) (st : MachineData) : Effects :=
  letI : AddressSize := ⟨.W64⟩
  op.interp ⟨0, 1⟩ st (fun st => .done ⟨st, 1⟩)

private def unalignedAddr : AddrExpr := ⟨some (.reg .rax), none, .int64 1⟩
private def sBase : MachineData := { s with regs := { rax := 0x1000 } }

-- insertps / vinsertps read 4 bytes (m32) with no alignment check.
#guard accessChecks (runAvxEffects (w := .W128) (.insertps (.xmm .mm0) (.mem unalignedAddr) (.int64 0xe1)) sBase) ==
  some ([(0x1001, 0x1005)], [])
#guard accessChecks (runAvxEffects (w := .W128) (.vinsertps (.xmm .mm0) (.xmm .mm1) (.mem unalignedAddr) (.int64 0xe1)) sBase) ==
  some ([(0x1001, 0x1005)], [])

-- movddup and 128-bit vmovddup read 8 bytes (m64) with no alignment check; 256-bit vmovddup reads 32 bytes.
#guard accessChecks (runAvxEffects (w := .W128) (.movddup (.xmm .mm0) (.mem unalignedAddr)) sBase) ==
  some ([(0x1001, 0x1009)], [])
#guard accessChecks (runAvxEffects (w := .W128) (.vmovddup (.xmm .mm0) (.mem unalignedAddr)) sBase) ==
  some ([(0x1001, 0x1009)], [])
#guard accessChecks (runAvxEffects (w := .W256) (.vmovddup (.ymm .mm0) (.mem unalignedAddr)) sBase) ==
  some ([(0x1001, 0x1021)], [])

-- Legacy SSE ops require 16-byte alignment, while VEX forms allow unaligned memory.
private def isGpUnaligned16 : Effects → Bool
  | .gp_unaligned addr bytes => addr == 0x1001 && bytes == 16
  | _ => false

#guard isGpUnaligned16 (runAvxEffects (w := .W128) (.packsswb (.xmm .mm0) (.mem unalignedAddr)) sBase)
#guard isGpUnaligned16 (runAvxEffects (w := .W128) (.punpcklbw (.xmm .mm0) (.mem unalignedAddr)) sBase)
#guard isGpUnaligned16 (runAvxEffects (w := .W128) (.pshufhw (.xmm .mm0) (.mem unalignedAddr) (.int64 0)) sBase)
#guard isGpUnaligned16 (runAvxEffects (w := .W128) (.shufps (.xmm .mm0) (.mem unalignedAddr) (.int64 0)) sBase)
#guard isGpUnaligned16 (runAvxEffects (w := .W128) (.movshdup (.xmm .mm0) (.mem unalignedAddr)) sBase)
#guard isGpUnaligned16 (runAvxEffects (w := .W128) (.movsldup (.xmm .mm0) (.mem unalignedAddr)) sBase)
#guard isGpUnaligned16 (runAvxEffects (w := .W128) (.blendps (.xmm .mm0) (.mem unalignedAddr) (.int64 5)) sBase)
#guard isGpUnaligned16 (runAvxEffects (w := .W128) (.pblendvb (.xmm .mm0) (.mem unalignedAddr)) sBase)
#guard accessChecks (runAvxEffects (w := .W256) (.vpacksswb (.ymm .mm0) (.ymm .mm1) (.mem unalignedAddr)) sBase) ==
  some ([(0x1001, 0x1021)], [])
#guard accessChecks (runAvxEffects (w := .W256) (.vpblendvb (.ymm .mm0) (.ymm .mm1) (.mem unalignedAddr) (.ymm .mm2)) sBase) ==
  some ([(0x1001, 0x1021)], [])
