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

/-! Exact narrow memory access spans (no 16-byte alignment check) for broadcasts,
    widening integer moves, and 128-bit lane extract/insert. -/

private def runAvxAccess {w : AvxWidth} (op : AvxOperation w) (st : MachineData) :
    Option (List (Nat × Nat) × List (Nat × Nat)) :=
  let : AddressSize := ⟨.W64⟩
  accessChecks (op.interp ⟨0, 1⟩ st fun st => .done ⟨st, 1⟩)

private def runAvxState {w : AvxWidth} (op : AvxOperation w) (st : MachineData) : Option MachineData :=
  let : AddressSize := ⟨.W64⟩
  let rec go : Effects → Option MachineData
    | .done st => some st.data
    | .require_read_access _ ok | .require_write_access _ ok => go (ok ())
    | _ => none
  go (op.interp ⟨0, 1⟩ st fun st => .done ⟨st, 1⟩)

private def unalignedAddr : AddrExpr := ⟨some (.reg .rax), none, .int64 0⟩
private def unalignedMem {w : AvxWidth} : AvxRegOrMem w := .mem unalignedAddr
private def sUnaligned : MachineData :=
  { s with
    regs := { rax := 0x1001 }
    zmms := { zmm0 := BitVec.ofNat 512 ((1 <<< 200) + 1) }
    status := .mk true false true false true false
    df := true }

-- Broadcasts: exact 1/2/4/8/16-byte unaligned read spans
#guard runAvxAccess (w := .W256) (.vpbroadcastb (.ymm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1002)], [])
#guard runAvxAccess (w := .W256) (.vpbroadcastw (.ymm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1003)], [])
#guard runAvxAccess (w := .W256) (.vpbroadcastd (.ymm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1005)], [])
#guard runAvxAccess (w := .W256) (.vbroadcastss (.ymm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1005)], [])
#guard runAvxAccess (w := .W256) (.vpbroadcastq (.ymm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1009)], [])
#guard runAvxAccess (w := .W256) (.vbroadcastsd (.ymm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1009)], [])
#guard runAvxAccess (w := .W256) (.vbroadcasti128 (.ymm .mm0) unalignedAddr) sUnaligned == some ([(0x1001, 0x1011)], [])
#guard runAvxAccess (w := .W256) (.vbroadcastf128 (.ymm .mm0) unalignedAddr) sUnaligned == some ([(0x1001, 0x1011)], [])

-- Legacy SSE4.1 pmovzx*/pmovsx*: exact 2/4/8-byte unaligned read spans (no #GP)
#guard runAvxAccess (w := .W128) (.pmovzxbw (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1009)], [])
#guard runAvxAccess (w := .W128) (.pmovzxbd (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1005)], [])
#guard runAvxAccess (w := .W128) (.pmovzxbq (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1003)], [])
#guard runAvxAccess (w := .W128) (.pmovzxwd (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1009)], [])
#guard runAvxAccess (w := .W128) (.pmovzxwq (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1005)], [])
#guard runAvxAccess (w := .W128) (.pmovzxdq (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1009)], [])
#guard runAvxAccess (w := .W128) (.pmovsxbw (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1009)], [])
#guard runAvxAccess (w := .W128) (.pmovsxbd (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1005)], [])
#guard runAvxAccess (w := .W128) (.pmovsxbq (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1003)], [])
#guard runAvxAccess (w := .W128) (.pmovsxwd (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1009)], [])
#guard runAvxAccess (w := .W128) (.pmovsxwq (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1005)], [])
#guard runAvxAccess (w := .W128) (.pmovsxdq (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1009)], [])

-- VEX vpmovzx*/vpmovsx*: exact 2/4/8-byte (W128) and 4/8/16-byte (W256) unaligned read spans
#guard runAvxAccess (w := .W128) (.vpmovzxbw (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1009)], [])
#guard runAvxAccess (w := .W128) (.vpmovzxbd (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1005)], [])
#guard runAvxAccess (w := .W128) (.vpmovzxbq (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1003)], [])
#guard runAvxAccess (w := .W128) (.vpmovzxwd (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1009)], [])
#guard runAvxAccess (w := .W128) (.vpmovzxwq (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1005)], [])
#guard runAvxAccess (w := .W128) (.vpmovzxdq (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1009)], [])
#guard runAvxAccess (w := .W128) (.vpmovsxbw (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1009)], [])
#guard runAvxAccess (w := .W128) (.vpmovsxbd (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1005)], [])
#guard runAvxAccess (w := .W128) (.vpmovsxbq (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1003)], [])
#guard runAvxAccess (w := .W128) (.vpmovsxwd (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1009)], [])
#guard runAvxAccess (w := .W128) (.vpmovsxwq (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1005)], [])
#guard runAvxAccess (w := .W128) (.vpmovsxdq (.xmm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1009)], [])

#guard runAvxAccess (w := .W256) (.vpmovzxbw (.ymm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1011)], [])
#guard runAvxAccess (w := .W256) (.vpmovzxbd (.ymm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1009)], [])
#guard runAvxAccess (w := .W256) (.vpmovzxbq (.ymm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1005)], [])
#guard runAvxAccess (w := .W256) (.vpmovzxwd (.ymm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1011)], [])
#guard runAvxAccess (w := .W256) (.vpmovzxwq (.ymm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1009)], [])
#guard runAvxAccess (w := .W256) (.vpmovzxdq (.ymm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1011)], [])
#guard runAvxAccess (w := .W256) (.vpmovsxbw (.ymm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1011)], [])
#guard runAvxAccess (w := .W256) (.vpmovsxbd (.ymm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1009)], [])
#guard runAvxAccess (w := .W256) (.vpmovsxbq (.ymm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1005)], [])
#guard runAvxAccess (w := .W256) (.vpmovsxwd (.ymm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1011)], [])
#guard runAvxAccess (w := .W256) (.vpmovsxwq (.ymm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1009)], [])
#guard runAvxAccess (w := .W256) (.vpmovsxdq (.ymm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1011)], [])

-- Extract / insert 128-bit and permutes: unaligned 16B / 32B spans
#guard runAvxAccess (w := .W256) (.vextracti128 unalignedMem (.ymm .mm0) (.int64 1)) sUnaligned == some ([], [(0x1001, 0x1011)])
#guard runAvxAccess (w := .W256) (.vextractf128 unalignedMem (.ymm .mm0) (.int64 0)) sUnaligned == some ([], [(0x1001, 0x1011)])
#guard runAvxAccess (w := .W256) (.vinserti128 (.ymm .mm0) (.ymm .mm0) unalignedMem (.int64 1)) sUnaligned == some ([(0x1001, 0x1011)], [])
#guard runAvxAccess (w := .W256) (.vinsertf128 (.ymm .mm0) (.ymm .mm0) unalignedMem (.int64 0)) sUnaligned == some ([(0x1001, 0x1011)], [])
#guard runAvxAccess (w := .W256) (.vpermd (.ymm .mm0) (.ymm .mm0) unalignedMem) sUnaligned == some ([(0x1001, 0x1021)], [])
#guard runAvxAccess (w := .W256) (.vperm2f128 (.ymm .mm0) (.ymm .mm0) unalignedMem (.int64 0)) sUnaligned == some ([(0x1001, 0x1021)], [])

-- Flags, df, and upper-bit preservation (legacy) vs zeroing (VEX)
#guard match runAvxState (w := .W128) (.pmovzxbw (.xmm .mm0) unalignedMem) sUnaligned with
  | some s' => s'.status == sUnaligned.status && s'.df == true && s'.zmms.zmm0 == BitVec.ofNat 512 (1 <<< 200)
  | none => false
#guard match runAvxState (w := .W128) (.vpmovzxbw (.xmm .mm0) unalignedMem) sUnaligned with
  | some s' => s'.status == sUnaligned.status && s'.df == true && s'.zmms.zmm0 == 0#512
  | none => false
#guard match (letI : AddressSize := ⟨.W64⟩
    AvxOperation.interp (w := .W512) (.vpmovzxbw (.zmm .mm0) unalignedMem) ⟨0, 1⟩ sUnaligned fun st => .done ⟨st, 1⟩) with
  | .unimplemented _ => true
  | _ => false
