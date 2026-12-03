module

/-! Exact IEEE-754 binary arithmetic on bit patterns for operations Lean's `Float` cannot express
accurately (fused multiply-add, conversions, integer rounding, and binary16). -/

@[expose] public section

/-- IEEE-754 rounding modes for x86 rounding and conversion instructions. -/
inductive RoundMode | nearestEven | floor | ceil | trunc
  deriving Repr, BEq, DecidableEq

/-- Decodes `imm8[2:0]` for `ROUND*` and `VCVTPS2PH`: `imm8[2] = 1` selects `MXCSR.RC` (modeled
as round-to-nearest-even); otherwise `imm8[1:0]` selects RNE/floor/ceil/trunc. -/
def RoundMode.ofImm (imm : BitVec 8) : RoundMode :=
  if imm.getLsbD 2 then .nearestEven
  else match (imm &&& 3#8).toNat with
    | 0 => .nearestEven
    | 1 => .floor
    | 2 => .ceil
    | _ => .trunc

/-- An IEEE-754 binary format with `e` exponent bits and `m` explicit fraction bits. -/
structure FpFmt where
  e : Nat
  m : Nat

namespace FpFmt

def f16 : FpFmt := ⟨5, 10⟩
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

/-- `v / 2^s` rounded under `rm` for a value with sign `sign`. -/
def roundShift (sign : Bool) (v s : Nat) (rm : RoundMode := .nearestEven) : Nat :=
  let pow := 2 ^ s
  let (r, rem) := (v / pow, v % pow)
  let inc := match rm with
    | .nearestEven => 2 * rem > pow || (2 * rem = pow && r % 2 = 1)
    | .floor => rem > 0 && sign
    | .ceil => rem > 0 && !sign
    | .trunc => false
  if inc then r + 1 else r

/-- Rounds nonzero `(-1)^sign * v * 2^e` under `rm` in format `f`. -/
def round (f : FpFmt) (sign : Bool) (v : Nat) (e : Int) (rm : RoundMode := .nearestEven) : BitVec f.bits :=
  let emin := 1 - f.bias - f.m
  let q := max (e + Nat.log2 v - f.m) emin
  let s := (q - e).toNat
  let r := roundShift sign (v * 2 ^ (e - q + s).toNat) s rm
  let (r, q) := if r = 2 ^ (f.m + 1) then (r / 2, q + 1) else (r, q)
  let biased := if r ≥ 2 ^ f.m then q - emin + 1 else 0
  if biased ≥ 2 ^ f.e - 1 then
    match rm with
    | .trunc => f.pack sign (2 ^ f.e - 2) (2 ^ f.m - 1)
    | .floor => if !sign then f.pack sign (2 ^ f.e - 2) (2 ^ f.m - 1) else f.inf sign
    | .ceil => if sign then f.pack sign (2 ^ f.e - 2) (2 ^ f.m - 1) else f.inf sign
    | .nearestEven => f.inf sign
  else f.pack sign biased.toNat (r % 2 ^ f.m)

/-- Converts `x` from `src` to `dst` under `rm`, quieting NaNs with sign and shifted payload preserved. -/
def convert (src dst : FpFmt) (rm : RoundMode := .nearestEven) (x : BitVec src.bits) : BitVec dst.bits :=
  let sign := x.msb
  if src.isNaN x then
    let payload := x.extractLsb' 0 src.m
    let dstPayload :=
      if dst.m ≥ src.m then (payload.zeroExtend dst.m) <<< (dst.m - src.m)
      else (payload >>> (src.m - dst.m)).truncate dst.m
    dst.quiet (dst.inf sign ||| dstPayload.zeroExtend dst.bits)
  else if src.isInf x then dst.inf sign
  else
    let (s, v, e) := src.decode x
    if v == 0 then dst.zero sign
    else dst.round s v e rm

/-- Converts `x` to a signed `w`-bit integer under `rm`; returns integer indefinite (`1 <<< (w - 1)`)
on NaN, infinity, or out-of-range result after rounding. -/
def toInt (f : FpFmt) (w : Nat) (rm : RoundMode) (x : BitVec f.bits) : BitVec w :=
  let indefinite : BitVec w := .twoPow w (w - 1)
  if f.isNaN x || f.isInf x then indefinite
  else
    let (sign, v, e) := f.decode x
    if v == 0 then 0
    else if e ≥ (w : Int) then indefinite
    else
      let q := if e ≥ 0 then v * 2 ^ e.toNat else roundShift sign v (-e).toNat rm
      let res : Int := if sign then -(q : Int) else q
      if res < -(2 ^ (w - 1) : Int) || res ≥ 2 ^ (w - 1) then indefinite
      else .ofInt w res

/-- Converts a signed `w`-bit integer to format `f` with round-to-nearest-even. -/
def ofInt (f : FpFmt) (w : Nat) (x : BitVec w) : BitVec f.bits :=
  let i := x.toInt
  if i = 0 then 0 else f.round (i < 0) i.natAbs 0

/-- Rounds `x` to an integral floating-point value in format `f` under `rm`, preserving sign of zero
and quieting NaNs with payload preserved. -/
def roundInt (f : FpFmt) (rm : RoundMode) (x : BitVec f.bits) : BitVec f.bits :=
  if f.isNaN x then f.quiet x
  else if f.isInf x then x
  else
    let (sign, v, e) := f.decode x
    if e ≥ 0 || v == 0 then x
    else
      let r := roundShift sign v (-e).toNat rm
      if r == 0 then f.zero sign
      else f.round sign r 0 rm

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
