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

/-! `idiv`: `#DE` on divide-by-zero and signed quotient overflow, boundary values, and `df` preservation. -/

private def stepIdiv {w : Width} (src : RegOrMem w) (st : MachineData) : Effects :=
  letI : AddressSize := ⟨.W64⟩
  Operation.interp (w := w) (.idiv src) ⟨0, 2⟩ st
    (fun st' => .done ⟨st', 2⟩) (fun _ _ => .unimplemented "jump")

private partial def isDivideError : Effects → Bool
  | .divide_error => true
  | .require_read_access _ ok => isDivideError (ok ())
  | _ => false

private partial def idivResult (e : Effects) (f : StatusFlags := .mk false false false false false false) :
    Option MachineData :=
  match e with
  | .require_read_access _ ok => idivResult (ok ()) f
  | @Effects.undefined _ .statusFlags k =>
    match k f with
    | .done st => some st.data
    | _ => none
  | _ => none

-- Divide by zero faults with `#DE` across all widths (register and memory).
#guard isDivideError (stepIdiv (w := .W8) (.reg .bl) { s with regs := { rax := 10, rbx := 0 } })
#guard isDivideError (stepIdiv (w := .W16) (.reg .cx) { s with regs := { rax := 10, rdx := 0, rcx := 0 } })
#guard isDivideError (stepIdiv (w := .W32) (.reg .ecx) { s with regs := { rax := 10, rdx := 0, rcx := 0 } })
#guard isDivideError (stepIdiv (w := .W64) (.reg .rcx) { s with regs := { rax := 10, rdx := 0, rcx := 0 } })
#guard isDivideError (stepIdiv (w := .W64) (.mem ⟨some (.reg .rsp), none, .int64 0⟩)
  { s with regs := { rax := 10, rdx := 0, rsp := 0x1000 } })

-- Signed quotient overflow faults with `#DE` (`INT_MIN / -1` and out-of-range quotients).
#guard isDivideError (stepIdiv (w := .W8) (.reg .bl) { s with regs := { rax := 0xff80, rbx := 0xff } })
#guard isDivideError (stepIdiv (w := .W8) (.reg .bl) { s with regs := { rax := 0x0080, rbx := 1 } })
#guard isDivideError (stepIdiv (w := .W8) (.reg .bl) { s with regs := { rax := 0xff7f, rbx := 1 } })
#guard isDivideError (stepIdiv (w := .W8) (.reg .bl) { s with regs := { rax := 0xfefe, rbx := 2 } })
#guard isDivideError (stepIdiv (w := .W16) (.reg .cx) { s with regs := { rax := 0x8000, rdx := 0xffff, rcx := 0xffff } })
#guard isDivideError (stepIdiv (w := .W32) (.reg .ecx) { s with regs := { rax := 0x80000000, rdx := 0xffffffff, rcx := 0xffffffff } })
#guard isDivideError (stepIdiv (w := .W64) (.reg .rcx)
  { s with regs := { rax := 0x8000000000000000, rdx := 0xffffffffffffffff, rcx := 0xffffffffffffffff } })
#guard isDivideError (stepIdiv (w := .W64) (.reg .rcx)
  { s with regs := { rax := 0x8000000000000000, rdx := 0, rcx := 1 } })
#guard isDivideError (stepIdiv (w := .W64) (.reg .rcx)
  { s with regs := { rax := 0x7fffffffffffffff, rdx := 0xffffffffffffffff, rcx := 1 } })

-- Boundary successes: `W8` `-128 / 1`, `-257 / 2`, `W64` `INT64_MIN / 1`, preserving upper bits and `df`.
#guard match idivResult (stepIdiv (w := .W8) (.reg .bl)
    { s with regs := { rax := 0x123456789abcff80, rdx := 0xdeadbeef, rbx := 1 }, df := true }) with
  | some d => d.regs.rax == 0x123456789abc0080 && d.regs.rdx == 0xdeadbeef && d.df == true
  | none => false

#guard match idivResult (stepIdiv (w := .W8) (.reg .bl)
    { s with regs := { rax := 0xfeff, rbx := 2 }, df := false }) with
  | some d => d.regs.rax == 0xff80 && d.df == false
  | none => false

#guard match idivResult (stepIdiv (w := .W64) (.reg .rcx)
    { s with regs := { rax := 0x8000000000000000, rdx := 0xffffffffffffffff, rcx := 1 }, df := true }) with
  | some d => d.regs.rax == 0x8000000000000000 && d.regs.rdx == 0 && d.df == true
  | none => false

-- Status flags are genuinely nondeterministic (`undefined` takes arbitrary `StatusFlags`).
#guard
  let flags1 : StatusFlags := .mk true false true false true false
  let flags2 : StatusFlags := .mk false true false true false true
  let e := stepIdiv (w := .W64) (.reg .rcx) { s with regs := { rax := 7, rdx := 0, rcx := 2 }, df := true }
  match idivResult e flags1, idivResult e flags2 with
  | some d1, some d2 =>
    d1.regs.rax == 3 && d1.regs.rdx == 1 && d1.status == flags1 && d1.df == true &&
    d2.regs.rax == 3 && d2.regs.rdx == 1 && d2.status == flags2 && d2.df == true
  | _, _ => false
