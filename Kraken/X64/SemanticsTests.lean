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

/-! `SoftFloat` conversions, rounding, and narrow/aligned memory access semantics. -/

-- `RoundMode.ofImm`: bit 2 selects MXCSR (RNE); bits 7:3 do not change the mode.
#guard RoundMode.ofImm 0x00#8 == .nearestEven
#guard RoundMode.ofImm 0x01#8 == .floor
#guard RoundMode.ofImm 0x02#8 == .ceil
#guard RoundMode.ofImm 0x03#8 == .trunc
#guard RoundMode.ofImm 0x05#8 == .nearestEven
#guard RoundMode.ofImm 0xf1#8 == .floor
#guard RoundMode.ofImm 0xff#8 == .nearestEven

-- f16 <-> f32 conversions: subnormals, overflow under all rounding modes, underflow, and NaN payloads.
#guard FpFmt.f16.convert .f32 .nearestEven 0x0001#16 == 0x33800000#32  -- min f16 subnormal (2^-24)
#guard FpFmt.f16.convert .f32 .nearestEven 0x03ff#16 == 0x387fc000#32  -- max f16 subnormal
#guard FpFmt.f16.convert .f32 .nearestEven 0x7c01#16 == 0x7fc02000#32  -- f16 SNaN quieted, payload << 13
#guard FpFmt.f16.convert .f32 .nearestEven 0xfc01#16 == 0xffc02000#32  -- negative f16 SNaN preserves sign
#guard FpFmt.f32.convert .f16 .nearestEven 0x47c35000#32 == 0x7c00#16  -- 100000.0 -> +inf (RNE)
#guard FpFmt.f32.convert .f16 .floor       0x47c35000#32 == 0x7bff#16  -- 100000.0 -> +max (floor)
#guard FpFmt.f32.convert .f16 .ceil        0xc7c35000#32 == 0xfbff#16  -- -100000.0 -> -max (ceil)
#guard FpFmt.f32.convert .f16 .trunc       0x47c35000#32 == 0x7bff#16  -- 100000.0 -> +max (trunc)
#guard FpFmt.f32.convert .f16 .ceil        0x2edbe6ff#32 == 0x0001#16  -- +1e-10 -> +min subnormal (ceil)
#guard FpFmt.f32.convert .f16 .floor       0xaedbe6ff#32 == 0x8001#16  -- -1e-10 -> -min subnormal (floor)
#guard FpFmt.f32.convert .f16 .floor       0x00000000#32 == 0x0000#16  -- +0.0 stays +0.0 under floor
#guard FpFmt.f32.convert .f16 .ceil        0x80000000#32 == 0x8000#16  -- -0.0 stays -0.0 under ceil
#guard FpFmt.f32.convert .f16 .nearestEven 0x7f800001#32 == 0x7e00#16  -- f32 SNaN low payload -> f16 QNaN

-- f32 <-> f64 conversions: NaN payload shifting/truncation and quiet bit.
#guard FpFmt.f32.convert .f64 .nearestEven 0x7f800001#32 == 0x7ff8000020000000#64
#guard FpFmt.f64.convert .f32 .nearestEven 0x7ff0000000000001#64 == 0x7fc00000#32
#guard FpFmt.f64.convert .f32 .nearestEven 0xfff0000000000001#64 == 0xffc00000#32

-- `toInt`: exact boundaries, post-rounding overflow to integer indefinite, and huge exponents.
#guard FpFmt.f64.toInt 32 .nearestEven 0x41dfffffffc00000#64 == 0x7fffffff#32  -- 2^31 - 1
#guard FpFmt.f64.toInt 32 .nearestEven 0x41dfffffffe00000#64 == 0x80000000#32  -- 2^31 - 0.5 rounds to 2^31 -> indef
#guard FpFmt.f64.toInt 32 .trunc       0x41dfffffffe00000#64 == 0x7fffffff#32  -- 2^31 - 0.5 truncs to 2^31 - 1
#guard FpFmt.f64.toInt 32 .nearestEven 0xc1e0000000100000#64 == 0x80000000#32  -- -2^31 - 0.5 rounds to -2^31
#guard FpFmt.f64.toInt 32 .nearestEven 0x7fefffffffffffff#64 == 0x80000000#32  -- max f64 -> indef
#guard FpFmt.f64.toInt 64 .nearestEven 0x43dfffffffffffff#64 == 0x7ffffffffffffc00#64
#guard FpFmt.f64.toInt 64 .nearestEven 0x43e0000000000000#64 == 0x8000000000000000#64  -- 2^63 -> indef
#guard FpFmt.f64.toInt 64 .nearestEven 0xc3e0000000000000#64 == 0x8000000000000000#64  -- -2^63 exact
#guard FpFmt.f32.toInt 32 .nearestEven 0x7fc00000#32 == 0x80000000#32
#guard FpFmt.f32.toInt 64 .trunc       0xff800000#32 == 0x8000000000000000#64

-- `ofInt`: large int64 tie-to-even rounding into f64 and f32.
#guard FpFmt.f64.ofInt 64 0x7ffffffffffffe00#64 == 0x43e0000000000000#64  -- tie to even (2^63)
#guard FpFmt.f64.ofInt 64 0x7ffffffffffffa00#64 == 0x43dffffffffffffe#64  -- tie to even (2^63 - 2048)
#guard FpFmt.f64.ofInt 64 0x8000000000000000#64 == 0xc3e0000000000000#64  -- -2^63 exact
#guard FpFmt.f32.ofInt 64 0x7fffffffffffffff#64 == 0x5f000000#32          -- 2^63 - 1 rounds to 2^63

-- `roundInt`: signed zero preservation and SNaN quieting.
#guard FpFmt.f32.roundInt .nearestEven 0xbe99999a#32 == 0x80000000#32  -- -0.3 -> -0.0
#guard FpFmt.f32.roundInt .floor       0xbe99999a#32 == 0xbf800000#32  -- -0.3 -> -1.0
#guard FpFmt.f32.roundInt .ceil        0xbe99999a#32 == 0x80000000#32  -- -0.3 -> -0.0
#guard FpFmt.f32.roundInt .trunc       0xbe99999a#32 == 0x80000000#32  -- -0.3 -> -0.0
#guard FpFmt.f32.roundInt .ceil        0x80000000#32 == 0x80000000#32  -- -0.0 stays -0.0
#guard FpFmt.f32.roundInt .floor       0x7f800001#32 == 0x7fc00001#32  -- SNaN quieted, payload kept

-- Memory access spans, alignment checks, and reserved `imm8[7:4]` handling.
#guard (letI : AddressSize := ⟨.W64⟩
  accessChecks (AvxOperation.interp (w := .W128)
    (.cvtss2sd (.xmm .mm0) fmaMem) ⟨0, 5⟩ sRax fun s => .done ⟨s, 5⟩)) ==
  some ([(0x1001, 0x1005)], [])
#guard (letI : AddressSize := ⟨.W64⟩
  accessChecks (AvxOperation.interp (w := .W128)
    (.cvtsd2ss (.xmm .mm0) fmaMem) ⟨0, 5⟩ sRax fun s => .done ⟨s, 5⟩)) ==
  some ([(0x1001, 0x1009)], [])
-- Legacy `cvtdq2pd` / `cvtps2pd` load 8 bytes unaligned (no #GP).
#guard (letI : AddressSize := ⟨.W64⟩
  accessChecks (AvxOperation.interp (w := .W128)
    (.cvtdq2pd (.xmm .mm0) fmaMem) ⟨0, 5⟩ sRax fun s => .done ⟨s, 5⟩)) ==
  some ([(0x1001, 0x1009)], [])
#guard (letI : AddressSize := ⟨.W64⟩
  accessChecks (AvxOperation.interp (w := .W256)
    (.vcvtph2ps (.ymm .mm0) fmaMem) ⟨0, 5⟩ sRax fun s => .done ⟨s, 5⟩)) ==
  some ([(0x1001, 0x1011)], [])
-- `vcvtps2ph` writes 8 bytes (128-bit) or 16 bytes (256-bit) unaligned.
#guard (letI : AddressSize := ⟨.W64⟩
  accessChecks (AvxOperation.interp (w := .W128)
    (.vcvtps2ph fmaMem (.xmm .mm0) (.int64 0)) ⟨0, 5⟩ sRax fun s => .done ⟨s, 5⟩)) ==
  some ([], [(0x1001, 0x1009)])
#guard (letI : AddressSize := ⟨.W64⟩
  accessChecks (AvxOperation.interp (w := .W256)
    (.vcvtps2ph fmaMem (.ymm .mm0) (.int64 0)) ⟨0, 5⟩ sRax fun s => .done ⟨s, 5⟩)) ==
  some ([], [(0x1001, 0x1011)])
-- Legacy `cvtpd2ps` / `roundps` enforce 16-byte alignment (#GP on unaligned address).
#guard (letI : AddressSize := ⟨.W64⟩
  match AvxOperation.interp (w := .W128) (.cvtpd2ps (.xmm .mm0) fmaMem) ⟨0, 5⟩ sRax fun s => .done ⟨s, 5⟩ with
  | .gp_unaligned addr bytes => addr == 0x1001 && bytes == 16
  | _ => false)
#guard (letI : AddressSize := ⟨.W64⟩
  match AvxOperation.interp (w := .W128) (.roundps (.xmm .mm0) fmaMem (.int64 0)) ⟨0, 5⟩ sRax fun s => .done ⟨s, 5⟩ with
  | .gp_unaligned addr bytes => addr == 0x1001 && bytes == 16
  | _ => false)
-- VEX narrowing reads 16B (128-bit) or 32B (256-bit) unaligned.
#guard (letI : AddressSize := ⟨.W64⟩
  accessChecks (AvxOperation.interp (w := .W256)
    (.vcvtpd2ps (.xmm .mm0) fmaMem) ⟨0, 5⟩ sRax fun s => .done ⟨s, 5⟩)) ==
  some ([(0x1001, 0x1021)], [])
-- `round*` with reserved `imm8[7:4] != 0` emits `Effects.undefined`.
#guard (letI : AddressSize := ⟨.W64⟩
  match AvxOperation.interp (w := .W128) (.roundps (.xmm .mm0) (.avx (.xmm .mm1)) (.int64 0x10)) ⟨0, 5⟩ sRax fun s => .done ⟨s, 5⟩ with
  | @Effects.undefined _ _ _ => true
  | _ => false)
