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

/-! Floating-point comparisons and dot products: reserved immediates, NaN undefinedness,
    alignment, and scalar 4/8-byte access spans. -/

private def runAvx {w : AvxWidth} (op : AvxOperation w) (st : MachineData) : Effects :=
  letI : AddressSize := ⟨.W64⟩
  op.interp ⟨0, 4⟩ st (fun st => .done ⟨st, 4⟩)

private partial def isUndefined : Effects → Bool
  | @Effects.undefined _ _ _ => true
  | .require_read_access _ ok => isUndefined (ok ())
  | .require_write_access _ ok => isUndefined (ok ())
  | _ => false

private def memAt (addr : Int64) : AddrExpr := ⟨none, none, .int64 addr⟩

-- Reserved immediate bits: legacy cmp* >= 8 -> .undefined, VEX vcmp* >= 32 -> .undefined.
#guard [
  AvxOperation.cmpps (.xmm .mm0) (.avx (.xmm .mm1)) (.int64 8),
  AvxOperation.cmppd (.xmm .mm0) (.avx (.xmm .mm1)) (.int64 255),
  AvxOperation.cmpss (.xmm .mm0) (.avx (.xmm .mm1)) (.int64 8),
  AvxOperation.cmpsd (.xmm .mm0) (.avx (.xmm .mm1)) (.int64 16),
  AvxOperation.vcmpps (.xmm .mm0) (.xmm .mm1) (.avx (.xmm .mm2)) (.int64 32),
  AvxOperation.vcmppd (.xmm .mm0) (.xmm .mm1) (.avx (.xmm .mm2)) (.int64 255),
  AvxOperation.vcmpss (.xmm .mm0) (.xmm .mm1) (.avx (.xmm .mm2)) (.int64 32),
  AvxOperation.vcmpsd (.xmm .mm0) (.xmm .mm1) (.avx (.xmm .mm2)) (.int64 64)
].all fun op => isUndefined (runAvx op s)

#guard [
  AvxOperation.cmpps (.xmm .mm0) (.avx (.xmm .mm1)) (.int64 7),
  AvxOperation.cmppd (.xmm .mm0) (.avx (.xmm .mm1)) (.int64 7),
  AvxOperation.cmpss (.xmm .mm0) (.avx (.xmm .mm1)) (.int64 7),
  AvxOperation.cmpsd (.xmm .mm0) (.avx (.xmm .mm1)) (.int64 7),
  AvxOperation.vcmpps (.xmm .mm0) (.xmm .mm1) (.avx (.xmm .mm2)) (.int64 31),
  AvxOperation.vcmppd (.xmm .mm0) (.xmm .mm1) (.avx (.xmm .mm2)) (.int64 31),
  AvxOperation.vcmpss (.xmm .mm0) (.xmm .mm1) (.avx (.xmm .mm2)) (.int64 31),
  AvxOperation.vcmpsd (.xmm .mm0) (.xmm .mm1) (.avx (.xmm .mm2)) (.int64 31)
].all fun op => !isUndefined (runAvx op s)

-- Dot products: NaN sum written to any lane -> .undefined; masked-off output or input -> deterministic.
private def sNaN32 : MachineData :=
  { s with zmms := s.zmms.set (.xmm .mm0) 0x7fc00000#128 |>.set (.xmm .mm1) 0x3f800000#128 }

private def sNaN64 : MachineData :=
  { s with zmms := s.zmms.set (.xmm .mm0) 0x7ff8000000000000#128 |>.set (.xmm .mm1) 0x3ff0000000000000#128 }

#guard isUndefined (runAvx (.dpps (.xmm .mm0) (.avx (.xmm .mm1)) (.int64 0xf1)) sNaN32)
#guard isUndefined (runAvx (.vdpps (.xmm .mm2) (.xmm .mm0) (.avx (.xmm .mm1)) (.int64 0x11)) sNaN32)
#guard isUndefined (runAvx (.dppd (.xmm .mm0) (.avx (.xmm .mm1)) (.int64 0x31)) sNaN64)
#guard isUndefined (runAvx (.vdppd (.xmm .mm2) (.xmm .mm0) (.avx (.xmm .mm1)) (.int64 0x11)) sNaN64)
-- Output mask 0 (0xf0 / 0x30) or input lane 0 masked off (0xe1 / 0x21) produces deterministic 0.
#guard !isUndefined (runAvx (.dpps (.xmm .mm0) (.avx (.xmm .mm1)) (.int64 0xf0)) sNaN32)
#guard !isUndefined (runAvx (.dpps (.xmm .mm0) (.avx (.xmm .mm1)) (.int64 0xe1)) sNaN32)
#guard !isUndefined (runAvx (.dppd (.xmm .mm0) (.avx (.xmm .mm1)) (.int64 0x30)) sNaN64)
#guard !isUndefined (runAvx (.dppd (.xmm .mm0) (.avx (.xmm .mm1)) (.int64 0x21)) sNaN64)

-- Scalar 4-byte / 8-byte unaligned memory access spans.
#guard accessChecks (runAvx (.cmpss (.xmm .mm0) (.mem (memAt 0x1001)) (.int64 0)) s) ==
  some ([(0x1001, 0x1005)], [])
#guard accessChecks (runAvx (.vcmpss (.xmm .mm0) (.xmm .mm1) (.mem (memAt 0x1001)) (.int64 17)) s) ==
  some ([(0x1001, 0x1005)], [])
#guard accessChecks (runAvx (.cmpsd (.xmm .mm0) (.mem (memAt 0x1001)) (.int64 0)) s) ==
  some ([(0x1001, 0x1009)], [])
#guard accessChecks (runAvx (.vcmpsd (.xmm .mm0) (.xmm .mm1) (.mem (memAt 0x1001)) (.int64 17)) s) ==
  some ([(0x1001, 0x1009)], [])

-- Legacy packed cmpps/cmppd/dpps/dppd require 16-byte alignment; VEX forms allow unaligned memory.
#guard [
  AvxOperation.cmpps (.xmm .mm0) (.mem (memAt 0x1001)) (.int64 0),
  AvxOperation.cmppd (.xmm .mm0) (.mem (memAt 0x1001)) (.int64 0),
  AvxOperation.dpps  (.xmm .mm0) (.mem (memAt 0x1001)) (.int64 0xf1),
  AvxOperation.dppd  (.xmm .mm0) (.mem (memAt 0x1001)) (.int64 0x31)
].all fun op => match runAvx op s with | .gp_unaligned 0x1001 16 => true | _ => false

#guard accessChecks (runAvx (.cmpps (.xmm .mm0) (.mem (memAt 0x1000)) (.int64 0)) s) ==
  some ([(0x1000, 0x1010)], [])
#guard accessChecks (runAvx (.vcmpps (.ymm .mm0) (.ymm .mm1) (.mem (memAt 0x1001)) (.int64 17)) s) ==
  some ([(0x1001, 0x1021)], [])
#guard accessChecks (runAvx (.vdpps (.ymm .mm0) (.ymm .mm1) (.mem (memAt 0x1001)) (.int64 0xf1)) s) ==
  some ([(0x1001, 0x1021)], [])
#guard accessChecks (runAvx (.vdppd (.xmm .mm0) (.xmm .mm1) (.mem (memAt 0x1001)) (.int64 0x31)) s) ==
  some ([(0x1001, 0x1011)], [])

-- Status flags and direction flag are unchanged.
#guard match runAvx (.cmpps (.xmm .mm0) (.avx (.xmm .mm1)) (.int64 0)) { busy with df := true } with
  | .done st => st.data.status == busy.status && st.data.df == true
  | _ => false
#guard match runAvx (.dpps (.xmm .mm0) (.avx (.xmm .mm1)) (.int64 0xf1)) { busy with df := true } with
  | .done st => st.data.status == busy.status && st.data.df == true
  | _ => false
