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

/-! Scalar FP memory access spans (unaligned 4-byte `ss` and 8-byte `sd`) and `vzeroall`. -/

private def runAvx (op : AvxOperation .W128) (st : MachineData) : Effects :=
  let : AddressSize := ⟨.W64⟩
  op.interp ⟨0, 4⟩ st (fun st => .done ⟨st, 4⟩)

private def unalignedAddr : AddrExpr := ⟨some (.reg .rax), none, .int64 1⟩
private def sUnaligned : MachineData := { s with regs := { rax := 0x1000 } }

#guard accessChecks (runAvx (.movss (.avx (.xmm .mm0)) (.mem unalignedAddr)) sUnaligned) ==
  some ([(0x1001, 0x1005)], [])
#guard accessChecks (runAvx (.movss (.mem unalignedAddr) (.avx (.xmm .mm0))) sUnaligned) ==
  some ([], [(0x1001, 0x1005)])
#guard accessChecks (runAvx (.movsd (.avx (.xmm .mm0)) (.mem unalignedAddr)) sUnaligned) ==
  some ([(0x1001, 0x1009)], [])
#guard accessChecks (runAvx (.movsd (.mem unalignedAddr) (.avx (.xmm .mm0))) sUnaligned) ==
  some ([], [(0x1001, 0x1009)])
#guard accessChecks (runAvx (.vmovss (.avx (.xmm .mm0)) (.mem unalignedAddr)) sUnaligned) ==
  some ([(0x1001, 0x1005)], [])
#guard accessChecks (runAvx (.vmovss (.mem unalignedAddr) (.avx (.xmm .mm0))) sUnaligned) ==
  some ([], [(0x1001, 0x1005)])
#guard accessChecks (runAvx (.vmovsd (.avx (.xmm .mm0)) (.mem unalignedAddr)) sUnaligned) ==
  some ([(0x1001, 0x1009)], [])
#guard accessChecks (runAvx (.vmovsd (.mem unalignedAddr) (.avx (.xmm .mm0))) sUnaligned) ==
  some ([], [(0x1001, 0x1009)])
#guard accessChecks (runAvx (.addss (.xmm .mm0) (.mem unalignedAddr)) sUnaligned) ==
  some ([(0x1001, 0x1005)], [])
#guard accessChecks (runAvx (.addsd (.xmm .mm0) (.mem unalignedAddr)) sUnaligned) ==
  some ([(0x1001, 0x1009)], [])
#guard accessChecks (runAvx (.sqrtss (.xmm .mm0) (.mem unalignedAddr)) sUnaligned) ==
  some ([(0x1001, 0x1005)], [])
#guard accessChecks (runAvx (.sqrtsd (.xmm .mm0) (.mem unalignedAddr)) sUnaligned) ==
  some ([(0x1001, 0x1009)], [])
#guard accessChecks (runAvx (.vaddss (.xmm .mm0) (.xmm .mm1) (.mem unalignedAddr)) sUnaligned) ==
  some ([(0x1001, 0x1005)], [])
#guard accessChecks (runAvx (.vaddsd (.xmm .mm0) (.xmm .mm1) (.mem unalignedAddr)) sUnaligned) ==
  some ([(0x1001, 0x1009)], [])
#guard accessChecks (runAvx (.vsqrtss (.xmm .mm0) (.xmm .mm1) (.mem unalignedAddr)) sUnaligned) ==
  some ([(0x1001, 0x1005)], [])
#guard accessChecks (runAvx (.vsqrtsd (.xmm .mm0) (.xmm .mm1) (.mem unalignedAddr)) sUnaligned) ==
  some ([(0x1001, 0x1009)], [])

-- `vzeroall` zeroes `zmm0..zmm15` completely and leaves `zmm16..zmm31` untouched.
private def allOnesZmms : RegZmms :=
  let v := (-1 : BitVec 512)
  { zmm0 := v, zmm1 := v, zmm2 := v, zmm3 := v, zmm4 := v, zmm5 := v, zmm6 := v, zmm7 := v,
    zmm8 := v, zmm9 := v, zmm10 := v, zmm11 := v, zmm12 := v, zmm13 := v, zmm14 := v, zmm15 := v,
    zmm16 := v, zmm17 := v, zmm18 := v, zmm19 := v, zmm20 := v, zmm21 := v, zmm22 := v, zmm23 := v,
    zmm24 := v, zmm25 := v, zmm26 := v, zmm27 := v, zmm28 := v, zmm29 := v, zmm30 := v, zmm31 := v }

#guard match runAvx .vzeroall { s with zmms := allOnesZmms } with
  | .done st =>
    RegMm.low16.all (fun r => st.data.zmms.get512 r == 0#512) &&
    [RegMm.mm16, .mm17, .mm18, .mm19, .mm20, .mm21, .mm22, .mm23,
     .mm24, .mm25, .mm26, .mm27, .mm28, .mm29, .mm30, .mm31].all (fun r => st.data.zmms.get512 r == -1#512)
  | _ => false
