module

public import Kraken.X64.PrintIntel

public section
/-!
# AT&T printer
Prints Kraken x64 syntax in the AT&T dialect accepted by `Kraken.X64.Parser.parse`.
The intended property is `parse (toATT p) = .ok p` for every program `p` that `parse`
can produce (see `PrintATTTests.lean`). Values outside the parser's image (e.g. `ConstExpr`
arithmetic) are still printed, but won't round-trip.

Mnemonics carry a width suffix whenever the operands may not determine the width
(immediates, memory), and are unsuffixed when a register operand always does.
-/
namespace Kraken.X64.ATT

def suffix : Width → String | .W8 => "b" | .W16 => "w" | .W32 => "l" | .W64 => "q"

def reg {w} (r : Reg w) : String := "%" ++ r.toStr

def avxReg {w} (r : AvxReg w) : String := "%" ++ toString r

def const : ConstExpr → String
  | .label l => l
  | .int64 i => toString i
  | .add a b => s!"{const a}+{const b}"
  | .sub a b => s!"{const a}-{const b}"
  | e => toString e

def addr (aw : Width) (a : AddrExpr) : String :=
  let disp := match a.base, a.disp with
    | some .rip, .sub e .after_current_instruction => const e
    | _, .int64 0 => ""
    | _, d => const d
  let base := match a.base with
    | some (.reg r) => reg (.low r aw)
    | some .rip => "%rip"
    | none => ""
  let idx := match a.idx with
    | some ⟨r, s⟩ => s!",{reg (.low r aw)},{s.bytes}"
    | none => ""
  -- Without registers, the displacement alone is an absolute address.
  if a.base.isNone && a.idx.isNone then const a.disp else s!"{disp}({base}{idx})"

def rm {w} (aw : Width) : RegOrMem w → String
  | .reg r => reg r
  | .mem a => addr aw a

def avxRm {w} (aw : Width) : AvxRegOrMem w → String
  | .avx r => avxReg r
  | .mem a => addr aw a

def operand {w} (aw : Width) : Operand w → String
  | .regOrMem x => rm aw x
  | .imm e => "$" ++ const e

def count : ShiftCountExpr → String
  | .cl => "%cl"
  | .imm8 e => "$" ++ const e

def target (aw : Width) : RelRegOrMem → String
  | .rel (.sub e .after_current_instruction) => const e
  | .rel e => const e
  | .reg r => reg r
  | .mem a => addr aw a

def operation {w} (aw : Width) (op : Operation w) : String :=
  let s := suffix w
  let one (mn a : String) := s!"{mn}{s} {a}"
  let two (mn a b : String) := s!"{mn}{s} {a}, {b}"
  match op with
  | .mov d x => two "mov" (operand aw x) (rm aw d)
  -- A memory source needs the suffixed form (`movsbl`, `movzwq`, `movslq`, ...) for its width.
  | .movsx (w' := w') d x@(.mem _) => s!"movs{suffix w'}{s} {rm aw x}, {rm aw d}"
  | .movzx (w' := w') d x@(.mem _) => s!"movz{suffix w'}{s} {rm aw x}, {rm aw d}"
  | .movsx d x => s!"movsx {rm aw x}, {rm aw d}"
  | .movzx d x => s!"movzx {rm aw x}, {rm aw d}"
  | .push x => one "push" (operand aw x)
  | .pop d => one "pop" (rm aw d)
  | .movs rep => s!"{stringPrefix aw rep}movs{s}"
  | .stos rep => s!"{stringPrefix aw rep}stos{s}"
  | .setcc cc d => s!"set{cc} {rm aw d}"
  | .cmovcc cc d x => s!"cmov{cc} {rm aw x}, {reg d}"
  | .lea d a => s!"lea {addr aw a}, {reg d}"
  | .add d x => two "add" (operand aw x) (rm aw d)
  | .adc d x => two "adc" (operand aw x) (rm aw d)
  | .adcx d x => s!"adcx {rm aw x}, {reg d}"
  | .adox d x => s!"adox {rm aw x}, {reg d}"
  | .inc d => one "inc" (rm aw d)
  | .dec d => one "dec" (rm aw d)
  | .neg d => one "neg" (rm aw d)
  | .sub d x => two "sub" (operand aw x) (rm aw d)
  | .sbb d x => two "sbb" (operand aw x) (rm aw d)
  | .cmp a b => two "cmp" (operand aw b) (rm aw a)
  | .mul x => one "mul" (rm aw x)
  | .mulx hi lo x => s!"mulx {rm aw x}, {reg lo}, {reg hi}"
  | .imul1 x => one "imul" (rm aw x)
  | .imul none a b => two "imul" (operand aw b) (rm aw a)
  | .imul (some d) a b => s!"imul{s} {operand aw b}, {rm aw a}, {rm aw d}"
  | .test a b => two "test" (operand aw b) (rm aw a)
  | .and d x => two "and" (operand aw x) (rm aw d)
  | .not d => one "not" (rm aw d)
  | .or d x => two "or" (operand aw x) (rm aw d)
  | .xor d x => two "xor" (operand aw x) (rm aw d)
  | .shl d c => two "shl" (count c) (rm aw d)
  | .shr d c => two "shr" (count c) (rm aw d)
  | .sar d c => two "sar" (count c) (rm aw d)
  | .shld d x c => s!"shld {count c}, {reg x}, {rm aw d}"
  | .shrd d x c => s!"shrd {count c}, {reg x}, {rm aw d}"
  | .rol d c => two "rol" (count c) (rm aw d)
  | .ror d c => two "ror" (count c) (rm aw d)
  | .rcl d c => two "rcl" (count c) (rm aw d)
  | .rcr d c => two "rcr" (count c) (rm aw d)
  | .bswap d => s!"bswap {reg d}"
  | .cld => "cld"
  | .std => "std"
  | .jcc cc l => s!"j{cc} {l}"
  | .jmp t => s!"jmp {target aw t}"
  | .call t => s!"call {target aw t}"
  | .ret => "ret"
  | .nop 1 => "nop"
  | .nop n => s!"nop {n}"
  | .nopalign a none => s!".align {a}"
  | .nopalign a (some p) => s!".align {a}, {p}"

def avxOperation {w} (aw : Width) (op : AvxOperation w) : String :=
  let two (mn : String) {w} (d x : AvxRegOrMem w) := s!"{mn} {avxRm aw x}, {avxRm aw d}"
  let twoReg (mn : String) (d : AvxReg w) (x : AvxRegOrMem w) := s!"{mn} {avxRm aw x}, {avxReg d}"
  let threeReg (mn : String) (d a : AvxReg w) (b : AvxRegOrMem w) := s!"{mn} {avxRm aw b}, {avxReg a}, {avxReg d}"
  match op with
  | .movups d x => two "movups" d x
  | .vmovups d x => two "vmovups" d x
  | .movaps d x => two "movaps" d x
  | .subps d x => two "subps" d x
  | .addps d x => two "addps" d x
  | .movdqu d x => two "movdqu" d x
  | .movdqa d x => two "movdqa" d x
  | .paddb d x => twoReg "paddb" d x
  | .paddw d x => twoReg "paddw" d x
  | .paddd d x => two "paddd" d x
  | .paddq d x => twoReg "paddq" d x
  | .psubb d x => twoReg "psubb" d x
  | .psubw d x => twoReg "psubw" d x
  | .psubd d x => twoReg "psubd" d x
  | .psubq d x => twoReg "psubq" d x
  | .paddsb d x => twoReg "paddsb" d x
  | .paddsw d x => twoReg "paddsw" d x
  | .paddusb d x => twoReg "paddusb" d x
  | .paddusw d x => twoReg "paddusw" d x
  | .psubsb d x => twoReg "psubsb" d x
  | .psubsw d x => twoReg "psubsw" d x
  | .psubusb d x => twoReg "psubusb" d x
  | .psubusw d x => twoReg "psubusw" d x
  | .pavgb d x => twoReg "pavgb" d x
  | .pavgw d x => twoReg "pavgw" d x
  | .pabsb d x => twoReg "pabsb" d x
  | .pabsw d x => twoReg "pabsw" d x
  | .pabsd d x => twoReg "pabsd" d x
  | .psignb d x => twoReg "psignb" d x
  | .psignw d x => twoReg "psignw" d x
  | .psignd d x => twoReg "psignd" d x
  | .psadbw d x => twoReg "psadbw" d x
  | .mpsadbw d x i => s!"mpsadbw ${const i}, {avxRm aw x}, {avxReg d}"
  | .phaddw d x => twoReg "phaddw" d x
  | .phaddd d x => twoReg "phaddd" d x
  | .phaddsw d x => twoReg "phaddsw" d x
  | .phsubw d x => twoReg "phsubw" d x
  | .phsubd d x => twoReg "phsubd" d x
  | .phsubsw d x => twoReg "phsubsw" d x
  | .phminposuw d x => twoReg "phminposuw" d x
  | .pshufb d x => two "pshufb" d x
  | .pshufd d x i => s!"pshufd ${const i}, {avxRm aw x}, {avxRm aw d}"
  | .palignr d x i => s!"palignr ${const i}, {avxRm aw x}, {avxRm aw d}"
  | .pblendw d x i => s!"pblendw ${const i}, {avxRm aw x}, {avxRm aw d}"
  | .vmovdqu d x => two "vmovdqu" d x
  | .vmovIn n d x => s!"{vmovName n} {rm aw x}, {avxReg d}"
  | .vmovOut n d x => s!"{vmovName n} {avxReg x}, {rm aw d}"
  | .vmovq d x => s!"vmovq {avxReg x}, {avxReg d}"
  | .vzeroupper => "vzeroupper"
  | .vpaddb d a b => threeReg "vpaddb" d a b
  | .vpaddw d a b => threeReg "vpaddw" d a b
  | .vpaddq d a b => threeReg "vpaddq" d a b
  | .vpsubb d a b => threeReg "vpsubb" d a b
  | .vpsubw d a b => threeReg "vpsubw" d a b
  | .vpsubd d a b => threeReg "vpsubd" d a b
  | .vpsubq d a b => threeReg "vpsubq" d a b
  | .vpaddsb d a b => threeReg "vpaddsb" d a b
  | .vpaddsw d a b => threeReg "vpaddsw" d a b
  | .vpaddusb d a b => threeReg "vpaddusb" d a b
  | .vpaddusw d a b => threeReg "vpaddusw" d a b
  | .vpsubsb d a b => threeReg "vpsubsb" d a b
  | .vpsubsw d a b => threeReg "vpsubsw" d a b
  | .vpsubusb d a b => threeReg "vpsubusb" d a b
  | .vpsubusw d a b => threeReg "vpsubusw" d a b
  | .vpavgb d a b => threeReg "vpavgb" d a b
  | .vpavgw d a b => threeReg "vpavgw" d a b
  | .vpabsb d x => twoReg "vpabsb" d x
  | .vpabsw d x => twoReg "vpabsw" d x
  | .vpabsd d x => twoReg "vpabsd" d x
  | .vpsignb d a b => threeReg "vpsignb" d a b
  | .vpsignw d a b => threeReg "vpsignw" d a b
  | .vpsignd d a b => threeReg "vpsignd" d a b
  | .vpsadbw d a b => threeReg "vpsadbw" d a b
  | .vmpsadbw d a b i => s!"vmpsadbw ${const i}, {avxRm aw b}, {avxReg a}, {avxReg d}"
  | .vphaddw d a b => threeReg "vphaddw" d a b
  | .vphaddd d a b => threeReg "vphaddd" d a b
  | .vphaddsw d a b => threeReg "vphaddsw" d a b
  | .vphsubw d a b => threeReg "vphsubw" d a b
  | .vphsubd d a b => threeReg "vphsubd" d a b
  | .vphsubsw d a b => threeReg "vphsubsw" d a b
  | .vphminposuw d x => twoReg "vphminposuw" d x
  | .sha256rnds2 d x => s!"sha256rnds2 %xmm0, {avxRm aw x}, {avxRm aw d}"
  | .sha256msg1 d x => two "sha256msg1" d x
  | .sha256msg2 d x => two "sha256msg2" d x
  | .vmovdqu32 d x => two "vmovdqu32" d x
  | .vmovdqa32 d x => two "vmovdqa32" d x
  | .vpaddd d a b => s!"vpaddd {avxRm aw b}, {avxRm aw a}, {avxRm aw d}"
  | .vprord d x i => s!"vprord ${const i}, {avxRm aw x}, {avxRm aw d}"
  | .vpsrld d x i => s!"vpsrld ${const i}, {avxRm aw x}, {avxRm aw d}"
  | .vpternlogd d b c i => s!"vpternlogd ${const i}, {avxRm aw c}, {avxRm aw b}, {avxRm aw d}"

def instr : Instr → String
  | .regular aw _ op => operation aw op
  | .avx aw _ op => avxOperation aw op

def directive : _root_.Directive → String
  | .instr i => instr i
  | .label l => s!"{l}:"
  | d@(.byteArray _) => toString d
  | .word n e => s!"{dataWordDirective n} {const e}"

end Kraken.X64.ATT

/-- Print a program in AT&T syntax, one directive per line. -/
def Kraken.X64.toATT (p : _root_.Program) : String :=
  "\n".intercalate (p.map ATT.directive)
