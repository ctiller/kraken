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

/-! `SoftFloat.fma` and FMA3 memory/lane semantics. -/

-- Single rounding: `(1 + 2^-23)^2 - (1 + 2^-22) = 2^-46` (double rounding yields `0.0`).
#guard FpFmt.f32.fma false true 0x3f800001#32 0x3f800001#32 0x3f800002#32 == 0x28800000#32
-- Single rounding avoids intermediate overflow: `max_f64 * 2.0 - max_f64 = max_f64`.
#guard FpFmt.f64.fma false true 0x7fefffffffffffff#64 0x4000000000000000#64 0x7fefffffffffffff#64 ==
  0x7fefffffffffffff#64
-- Tiny negative product underflowing to `-0.0` even when adding `+0.0`.
#guard FpFmt.f32.fma false false 0x80800000#32 0x00800000#32 0x00000000#32 == 0x80000000#32
-- Halfway tie-to-even from largest subnormal to smallest normal: `2^-126 * (1 - 2^-24) + 0 = 2^-126`.
#guard FpFmt.f32.fma false false 0x00800000#32 0x3f7fffff#32 0x00000000#32 == 0x00800000#32
-- Signed zeros and exact cancellation.
#guard FpFmt.f32.fma false false 0x00000000#32 0x80000000#32 0x80000000#32 == 0x80000000#32
#guard FpFmt.f32.fma true true 0x00000000#32 0x00000000#32 0x00000000#32 == 0x80000000#32
#guard FpFmt.f32.fma false true 0x3f800000#32 0x3f800000#32 0x3f800000#32 == 0x00000000#32
-- Infinities and invalid operations.
#guard FpFmt.f32.fma false false 0x7f800000#32 0x3f800000#32 0x7f800000#32 == 0x7f800000#32
#guard FpFmt.f32.fma false true 0x7f800000#32 0x3f800000#32 0x7f800000#32 == 0xffc00000#32
#guard FpFmt.f32.fma false false 0x00000000#32 0x7f800000#32 0x3f800000#32 == 0xffc00000#32
-- NaN priority: first NaN in `(a, b, c)` propagates quieted with its original sign, even over `0 * inf`.
#guard FpFmt.f32.fma false false 0x00000000#32 0x7f800000#32 0x7fc00003#32 == 0x7fc00003#32
#guard FpFmt.f32.fma false false 0x00000000#32 0x7f800000#32 0x7f800003#32 == 0x7fc00003#32
#guard FpFmt.f32.fma true true 0x7fc00001#32 0x7f800002#32 0x7f800003#32 == 0x7fc00001#32
#guard FpFmt.f32.fma true true 0x3f800000#32 0x7f800002#32 0x7fc00003#32 == 0x7fc00002#32
#guard FpFmt.f32.fma true true 0xffc00001#32 0x3f800000#32 0x3f800000#32 == 0xffc00001#32
-- Operand-order NaN priority (`132` -> `[dst, src3, src2]`, `213` -> `[src2, dst, src3]`, `231` -> `[src2, src3, dst]`).
#guard fmaLane .fmadd .o132 .f32 0 0x7fc00001#32 0x7fc00002#32 0x7fc00003#32 == 0x7fc00001#32
#guard fmaLane .fmadd .o213 .f32 0 0x7fc00001#32 0x7fc00002#32 0x7fc00003#32 == 0x7fc00002#32
#guard fmaLane .fmadd .o231 .f32 0 0x7fc00001#32 0x3f800000#32 0x7fc00003#32 == 0x7fc00003#32
#guard fmaLane .fmadd .o132 .f32 0 0x3f800000#32 0x7fc00002#32 0x7fc00003#32 == 0x7fc00003#32

-- Scalar FMA reads only 4 (`ss`) or 8 (`sd`) bytes unaligned; packed reads full vector width unaligned.
private def sRax : MachineData :=
  { dmem := (List.replicate 128 0).At 0x1000, regs := { rax := 0x1001 } }
private def fmaMem (addr : AddrExpr := ⟨some (.reg .rax), none, .int64 0⟩) {w} : AvxRegOrMem w := .mem addr

#guard (letI : AddressSize := ⟨.W64⟩
  accessChecks (AvxOperation.interp (w := .W128)
    (.fma .fmadd .o231 .ss (.xmm .mm0) (.xmm .mm1) fmaMem) ⟨0, 5⟩ sRax fun s => .done ⟨s, 5⟩)) ==
  some ([(0x1001, 0x1005)], [])
#guard (letI : AddressSize := ⟨.W64⟩
  accessChecks (AvxOperation.interp (w := .W128)
    (.fma .fmadd .o231 .sd (.xmm .mm0) (.xmm .mm1) fmaMem) ⟨0, 5⟩ sRax fun s => .done ⟨s, 5⟩)) ==
  some ([(0x1001, 0x1009)], [])
#guard (letI : AddressSize := ⟨.W64⟩
  accessChecks (AvxOperation.interp (w := .W128)
    (.fma .fmadd .o231 .ps (.xmm .mm0) (.xmm .mm1) fmaMem) ⟨0, 5⟩ sRax fun s => .done ⟨s, 5⟩)) ==
  some ([(0x1001, 0x1011)], [])
#guard (letI : AddressSize := ⟨.W64⟩
  accessChecks (AvxOperation.interp (w := .W256)
    (.fma .fmadd .o231 .pd (.ymm .mm0) (.ymm .mm1) fmaMem) ⟨0, 5⟩ sRax fun s => .done ⟨s, 5⟩)) ==
  some ([(0x1001, 0x1021)], [])
#guard (letI : AddressSize := ⟨.W64⟩
  accessChecks (AvxOperation.interp (w := .W512)
    (.fma .fmadd .o231 .ps (.zmm .mm0) (.zmm .mm1) fmaMem) ⟨0, 5⟩ sRax fun s => .done ⟨s, 5⟩)) ==
  some ([(0x1001, 0x1041)], [])
