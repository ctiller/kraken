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

/-! `haddps`/`haddpd` and VEX forms allow either addition operand order when a horizontal pair
contains two distinct NaNs (Intel SDM pseudocode vs figure discrepancy). -/

private def runAvxSwap {w} (op : AvxOperation w) (st : MachineData) (swap : Bool) : Option MachineData :=
  letI : AddressSize := ⟨.W64⟩
  let rec go : Effects → Option MachineData
    | .done m => some m.data
    | .require_read_access _ ok => go (ok ())
    | @Effects.undefined _ t cont =>
      match t with
      | .bool => go (cont swap)
      | _ => none
    | _ => none
  go (op.interp ⟨0, 1⟩ st fun st => .done ⟨st, 1⟩)

private def mkXmm32 (l0 l1 l2 l3 : BitVec 32) : ZmmValue :=
  (BitVec.ofLanes 128 32 fun | 0 => l0 | 1 => l1 | 2 => l2 | _ => l3).zeroExtend 512

private def mkXmm64 (l0 l1 : BitVec 64) : ZmmValue :=
  (BitVec.ofLanes 128 64 fun | 0 => l0 | _ => l1).zeroExtend 512

-- Single-precision pair with two distinct NaNs (SNaN 0x7f800001 and QNaN 0x7fc00042):
-- `swap = false` yields quieted low lane (0x7fc00001); `swap = true` yields high lane (0x7fc00042).
private def twoNaN32State : MachineData :=
  { s with zmms := {
      zmm0 := mkXmm32 0x7f800001#32 0x7fc00042#32 0x3f800000#32 0x7f800005#32
      zmm1 := mkXmm32 0x7fc00011#32 0xff800022#32 0x40000000#32 0x40400000#32 } }

#guard (runAvxSwap (.haddps (.avx (.xmm .mm0)) (.avx (.xmm .mm1))) twoNaN32State false).map (·.zmms.zmm0) ==
  some (mkXmm32 0x7fc00001#32 0x7fc00005#32 0x7fc00011#32 0x40a00000#32)
#guard (runAvxSwap (.haddps (.avx (.xmm .mm0)) (.avx (.xmm .mm1))) twoNaN32State true).map (·.zmms.zmm0) ==
  some (mkXmm32 0x7fc00042#32 0x7fc00005#32 0xffc00022#32 0x40a00000#32)
#guard (runAvxSwap (.vhaddps (.avx (.xmm .mm2)) (.avx (.xmm .mm0)) (.avx (.xmm .mm1))) twoNaN32State false).map (·.zmms.zmm2) ==
  some (mkXmm32 0x7fc00001#32 0x7fc00005#32 0x7fc00011#32 0x40a00000#32)
#guard (runAvxSwap (.vhaddps (.avx (.xmm .mm2)) (.avx (.xmm .mm0)) (.avx (.xmm .mm1))) twoNaN32State true).map (·.zmms.zmm2) ==
  some (mkXmm32 0x7fc00042#32 0x7fc00005#32 0xffc00022#32 0x40a00000#32)

-- Double-precision pair with two distinct NaNs vs single-NaN pair (which agrees across `swap`).
private def twoNaN64State : MachineData :=
  { s with zmms := {
      zmm0 := mkXmm64 0x7ff0000000000001#64 0x7ff8000000000042#64
      zmm1 := mkXmm64 0x3ff0000000000000#64 0xfff0000000000009#64 } }

#guard (runAvxSwap (.haddpd (.avx (.xmm .mm0)) (.avx (.xmm .mm1))) twoNaN64State false).map (·.zmms.zmm0) ==
  some (mkXmm64 0x7ff8000000000001#64 0xfff8000000000009#64)
#guard (runAvxSwap (.haddpd (.avx (.xmm .mm0)) (.avx (.xmm .mm1))) twoNaN64State true).map (·.zmms.zmm0) ==
  some (mkXmm64 0x7ff8000000000042#64 0xfff8000000000009#64)
#guard (runAvxSwap (.vhaddpd (.avx (.xmm .mm2)) (.avx (.xmm .mm0)) (.avx (.xmm .mm1))) twoNaN64State false).map (·.zmms.zmm2) ==
  some (mkXmm64 0x7ff8000000000001#64 0xfff8000000000009#64)
#guard (runAvxSwap (.vhaddpd (.avx (.xmm .mm2)) (.avx (.xmm .mm0)) (.avx (.xmm .mm1))) twoNaN64State true).map (·.zmms.zmm2) ==
  some (mkXmm64 0x7ff8000000000042#64 0xfff8000000000009#64)

-- Legacy SSE horizontal/asymmetric ops enforce 16-byte alignment, while VEX forms allow unaligned memory.
private def unalignedMem : AddrExpr := ⟨none, none, .int64 0x1004⟩
#guard match (letI : AddressSize := ⟨.W64⟩
    AvxOperation.interp (w := .W128) (.addsubps (.avx (.xmm .mm0)) (.mem unalignedMem)) ⟨0, 1⟩ s (fun st => .done ⟨st, 1⟩)) with
  | .gp_unaligned addr bytes => addr == 0x1004 && bytes == 16
  | _ => false
#guard match (letI : AddressSize := ⟨.W64⟩
    AvxOperation.interp (w := .W128) (.haddpd (.avx (.xmm .mm0)) (.mem unalignedMem)) ⟨0, 1⟩ s (fun st => .done ⟨st, 1⟩)) with
  | .gp_unaligned addr bytes => addr == 0x1004 && bytes == 16
  | _ => false
#guard (runAvxSwap (.vaddsubps (.avx (.xmm .mm0)) (.avx (.xmm .mm1)) (.mem unalignedMem)) s false).isSome
#guard (runAvxSwap (.vhaddpd (.avx (.xmm .mm0)) (.avx (.xmm .mm1)) (.mem unalignedMem)) s false).isSome
