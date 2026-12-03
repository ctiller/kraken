module

/-! Exact IEEE-754 binary arithmetic on bit patterns for operations Lean's `Float` cannot express
with a single rounding (currently fused multiply-add, round-to-nearest-even). -/

@[expose] public section

/-- An IEEE-754 binary format with `e` exponent bits and `m` explicit fraction bits. -/
structure FpFmt where
  e : Nat
  m : Nat

namespace FpFmt

def f32 : FpFmt := ⟨8, 23⟩
def f64 : FpFmt := ⟨11, 52⟩

abbrev bits (f : FpFmt) : Nat := 1 + f.e + f.m
def bias (f : FpFmt) : Int := 2 ^ (f.e - 1) - 1

def expField (f : FpFmt) (x : BitVec f.bits) : Nat :=
  (x.extractLsb' f.m f.e).toNat

def isNaN (f : FpFmt) (x : BitVec f.bits) : Bool :=
  f.expField x == 2 ^ f.e - 1 && x.extractLsb' 0 f.m != 0

def isInf (f : FpFmt) (x : BitVec f.bits) : Bool :=
  f.expField x == 2 ^ f.e - 1 && x.extractLsb' 0 f.m == 0

/-- Quiet version of NaN `x`: sets the most significant fraction bit. -/
def quiet (f : FpFmt) (x : BitVec f.bits) : BitVec f.bits :=
  x ||| .twoPow _ (f.m - 1)

/-- Default QNaN floating-point indefinite (sign set, exponent all ones, fraction `100…0`). -/
def defaultNaN (f : FpFmt) : BitVec f.bits :=
  .ofInt _ (-(2 ^ (f.m - 1) : Int))

def pack (f : FpFmt) (sign : Bool) (exp mant : Nat) : BitVec f.bits :=
  .ofNat _ ((if sign then 2 ^ (f.bits - 1) else 0) + exp * 2 ^ f.m + mant)

def inf (f : FpFmt) (sign : Bool) : BitVec f.bits := f.pack sign (2 ^ f.e - 1) 0
def zero (f : FpFmt) (sign : Bool) : BitVec f.bits := f.pack sign 0 0

/-- Decodes finite `x` as `(sign, v, e)` with value `(-1)^sign * v * 2^e`. -/
def decode (f : FpFmt) (x : BitVec f.bits) : Bool × Nat × Int :=
  let m := (x.extractLsb' 0 f.m).toNat
  if f.expField x = 0 then (x.msb, m, 1 - f.bias - f.m)
  else (x.msb, m + 2 ^ f.m, f.expField x - f.bias - f.m)

/-- `v / 2^s` rounded to nearest, ties to even. -/
def roundShift (v s : Nat) : Nat :=
  let pow := 2 ^ s
  let (r, rem) := (v / pow, v % pow)
  if 2 * rem > pow || (2 * rem = pow && r % 2 = 1) then r + 1 else r

/-- Rounds nonzero `(-1)^sign * v * 2^e` to nearest-even in format `f`. -/
def round (f : FpFmt) (sign : Bool) (v : Nat) (e : Int) : BitVec f.bits :=
  let emin := 1 - f.bias - f.m
  let q := max (e + Nat.log2 v - f.m) emin
  let s := (q - e).toNat
  let r := roundShift (v * 2 ^ (e - q + s).toNat) s
  let (r, q) := if r = 2 ^ (f.m + 1) then (r / 2, q + 1) else (r, q)
  let biased := if r ≥ 2 ^ f.m then q - emin + 1 else 0
  if biased ≥ 2 ^ f.e - 1 then f.inf sign
  else f.pack sign biased.toNat (r % 2 ^ f.m)

/-- Computes `±(a * b) ± c` with a single round-to-nearest-even (`negP`/`negC` negate product/addend).
Intel SDM FMA3 NaN priority: the first NaN among `(a, b, c)` propagates quieted with its original
sign (including over `0 * ∞`); invalid operations (`0 * ∞`, `∞ - ∞`) yield `defaultNaN`. -/
def fma (f : FpFmt) (negP negC : Bool) (a b c : BitVec f.bits) : BitVec f.bits :=
  if f.isNaN a then f.quiet a
  else if f.isNaN b then f.quiet b
  else if f.isNaN c then f.quiet c
  else
    let (sa, va, ea) := f.decode a
    let (sb, vb, eb) := f.decode b
    let (sc, vc, ec) := f.decode c
    let (sp, sc) := ((sa != sb) != negP, sc != negC)
    if f.isInf a || f.isInf b then
      if va = 0 || vb = 0 || (f.isInf c && sc != sp) then f.defaultNaN else f.inf sp
    else if f.isInf c then f.inf sc
    else
      let e := min (ea + eb) ec
      let p : Int := (va * vb * 2 ^ (ea + eb - e).toNat : Nat)
      let r := (if sp then -p else p) + (if sc then -1 else 1) * (vc * 2 ^ (ec - e).toNat : Nat)
      if r = 0 then f.zero (if p = 0 && vc = 0 then sp && sc else false)
      else f.round (r < 0) r.natAbs e

end FpFmt
