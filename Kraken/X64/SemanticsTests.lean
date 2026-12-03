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

/-! Alignment checks for aligned moves (`movapd`/`vmovapd`/`movnt*`/`vmovnt*`), legacy logic/pcmp,
    and unaligned allowances (`movupd`/`vmovupd`/`lddqu`/`vlddqu`/VEX logic/pcmp). -/

private def runAvx {w : AvxWidth} (op : AvxOperation w) (st : MachineData) : Effects :=
  letI : AddressSize := ⟨.W64⟩
  op.interp ⟨0, 4⟩ st (fun st => .done ⟨st, 4⟩)

private def isUnaligned (expectedAddr : BitVec 64) (expectedBytes : Nat) : Effects → Bool
  | .gp_unaligned addr bytes => addr == expectedAddr && bytes == expectedBytes
  | _ => false

private def unalignedAddr (disp : Int64) : AddrExpr :=
  { base := some (.reg .rax), idx := none, disp := .int64 disp }

private def sAligned : MachineData :=
  { dmem := (List.replicate 128 0).At 0x1000, regs := { rax := 0x1000 } }

-- Aligned VEX/EVEX and legacy moves fault with `.gp_unaligned` on unaligned addresses.
#guard isUnaligned 0x1004 16 (runAvx (.movapd (.avx (.xmm .mm0)) (.mem (unalignedAddr 4))) sAligned)
#guard isUnaligned 0x1004 16 (runAvx (.movapd (.mem (unalignedAddr 4)) (.avx (.xmm .mm0))) sAligned)
#guard isUnaligned 0x1010 32 (runAvx (.vmovapd (.avx (.ymm .mm0)) (.mem (unalignedAddr 16))) sAligned)
#guard isUnaligned 0x1010 32 (runAvx (.vmovapd (.mem (unalignedAddr 16)) (.avx (.ymm .mm0))) sAligned)
#guard isUnaligned 0x1020 64 (runAvx (.vmovapd (.avx (.zmm .mm0)) (.mem (unalignedAddr 32))) sAligned)
#guard isUnaligned 0x1004 16 (runAvx (.movntps (unalignedAddr 4) (.xmm .mm0)) sAligned)
#guard isUnaligned 0x1004 16 (runAvx (.movntpd (unalignedAddr 4) (.xmm .mm0)) sAligned)
#guard isUnaligned 0x1004 16 (runAvx (.movntdq (unalignedAddr 4) (.xmm .mm0)) sAligned)
#guard isUnaligned 0x1004 16 (runAvx (.movntdqa (.xmm .mm0) (unalignedAddr 4)) sAligned)
#guard isUnaligned 0x1010 32 (runAvx (.vmovntps (unalignedAddr 16) (.ymm .mm0)) sAligned)
#guard isUnaligned 0x1010 32 (runAvx (.vmovntpd (unalignedAddr 16) (.ymm .mm0)) sAligned)
#guard isUnaligned 0x1010 32 (runAvx (.vmovntdq (unalignedAddr 16) (.ymm .mm0)) sAligned)
#guard isUnaligned 0x1010 32 (runAvx (.vmovntdqa (.ymm .mm0) (unalignedAddr 16)) sAligned)
#guard isUnaligned 0x1020 64 (runAvx (.vmovntdq (unalignedAddr 32) (.zmm .mm0)) sAligned)
#guard isUnaligned 0x1020 64 (runAvx (.vmovntdqa (.zmm .mm0) (unalignedAddr 32)) sAligned)

-- Legacy SSE logic and packed comparisons require 16-byte alignment.
#guard isUnaligned 0x1004 16 (runAvx (.por (.xmm .mm0) (.mem (unalignedAddr 4))) sAligned)
#guard isUnaligned 0x1004 16 (runAvx (.andnps (.xmm .mm0) (.mem (unalignedAddr 4))) sAligned)
#guard isUnaligned 0x1004 16 (runAvx (.pcmpeqb (.xmm .mm0) (.mem (unalignedAddr 4))) sAligned)
#guard isUnaligned 0x1004 16 (runAvx (.pcmpgtq (.xmm .mm0) (.mem (unalignedAddr 4))) sAligned)

-- Unaligned moves (`movupd`/`vmovupd`/`lddqu`/`vlddqu`) and VEX logic/pcmp permit unaligned memory.
#guard (accessChecks (runAvx (.movupd (.avx (.xmm .mm0)) (.mem (unalignedAddr 3))) sAligned)).isSome
#guard (accessChecks (runAvx (.vmovupd (.avx (.ymm .mm0)) (.mem (unalignedAddr 3))) sAligned)).isSome
#guard (accessChecks (runAvx (.lddqu (.xmm .mm0) (unalignedAddr 3)) sAligned)).isSome
#guard (accessChecks (runAvx (.vlddqu (.ymm .mm0) (unalignedAddr 3)) sAligned)).isSome
#guard (accessChecks (runAvx (.vandnps (.ymm .mm0) (.ymm .mm1) (.mem (unalignedAddr 3))) sAligned)).isSome
#guard (accessChecks (runAvx (.vpcmpeqb (.ymm .mm0) (.ymm .mm1) (.mem (unalignedAddr 3))) sAligned)).isSome
#guard (accessChecks (runAvx (.vpcmpgtq (.ymm .mm0) (.ymm .mm1) (.mem (unalignedAddr 3))) sAligned)).isSome
