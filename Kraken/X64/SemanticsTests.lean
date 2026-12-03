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

/-! `bsf` on zero leaves the full 64-bit destination register undefined for 32-bit width,
sets `zf`, leaves `cf/pf/af/sf/of` undefined, and preserves `df`. -/

private partial def resolveAll (h : UInt64) : Effects → Option MachineData
  | .done st => some st.data
  | .require_read_access _ ok | .require_write_access _ ok | .require_exec_access _ ok => resolveAll h (ok ())
  | @Effects.undefined _ t cont => resolveAll h (cont (t.from_hash h))
  | _ => none

private def runOpWith (w : Width) (op : Operation w) (st : MachineData) (h : UInt64) : Option MachineData :=
  let : AddressSize := ⟨.W64⟩
  resolveAll h (op.interp ⟨0, 1⟩ st (fun s => .done ⟨s, 1⟩) (fun _ _ => .unimplemented "jump"))

-- `bsfl $0` (src = 0): both low and high 32 bits of `%rax` vary across `undefined` resolutions,
-- `zf = true`, `df = true` is preserved.
#guard
  let init : MachineData := { s with regs := { rax := 0x1122334455667788, rbx := 0 }, df := true }
  match runOpWith .W32 (.bsf .eax (.reg .ebx)) init 0,
        runOpWith .W32 (.bsf .eax (.reg .ebx)) init (-1) with
  | some s0, some s1 =>
    s0.regs.rax == 0 && s1.regs.rax == 0xffffffffffffffff &&
    s0.status.zf && s1.status.zf && s0.df && s1.df &&
    !s0.status.cf && s1.status.cf && !s0.status.of && s1.status.of
  | _, _ => false

-- `bsf`, BMI1/BMI2 ops, and `btr` preserve `df = true`.
#guard
  let init : MachineData := { s with regs := { rax := 0x10, rbx := 0x3, rcx := 0x0402 }, df := true }
  let ops : List (Operation .W64) := [
    .bsf .rdx (.reg .rax), .blsi .rdx (.reg .rax), .blsmsk .rdx (.reg .rax),
    .blsr .rdx (.reg .rax), .andn .rdx .rax (.reg .rbx),
    .bextr .rdx (.reg .rax) .rcx, .bzhi .rdx (.reg .rax) .rcx,
    .pdep .rdx .rax (.reg .rbx), .pext .rdx .rax (.reg .rbx),
    .btr (.reg .rax) (.imm (.int64 4))
  ]
  ops.all fun op => match runOpWith .W64 op init 0 with
    | some st => st.df
    | none => false
