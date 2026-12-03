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
  let load (mn : String) (d : AvxReg w) (a : AddrExpr) := s!"{mn} {addr aw a}, {avxReg d}"
  let store (mn : String) (a : AddrExpr) (x : AvxReg w) := s!"{mn} {avxReg x}, {addr aw a}"
  let rmReg (mn : String) (d : AvxReg w) (x : AvxRegOrMem w) := s!"{mn} {avxRm aw x}, {avxReg d}"
  let vex3 (mn : String) (d a : AvxReg w) (b : AvxRegOrMem w) := s!"{mn} {avxRm aw b}, {avxReg a}, {avxReg d}"
  match op with
  | .movups d x => two "movups" d x
  | .vmovups d x => two "vmovups" d x
  | .movaps d x => two "movaps" d x
  | .subps d x => two "subps" d x
  | .addps d x => two "addps" d x
  | .movdqu d x => two "movdqu" d x
  | .movdqa d x => two "movdqa" d x
  | .paddd d x => two "paddd" d x
  | .pshufb d x => two "pshufb" d x
  | .pshufd d x i => s!"pshufd ${const i}, {avxRm aw x}, {avxRm aw d}"
  | .palignr d x i => s!"palignr ${const i}, {avxRm aw x}, {avxRm aw d}"
  | .pblendw d x i => s!"pblendw ${const i}, {avxRm aw x}, {avxRm aw d}"
  | .vmovdqu d x => two "vmovdqu" d x
  | .vmovIn n d x => s!"{vmovName n} {rm aw x}, {avxReg d}"
  | .vmovOut n d x => s!"{vmovName n} {avxReg x}, {rm aw d}"
  | .vmovq d x => s!"vmovq {avxReg x}, {avxReg d}"
  | .vzeroupper => "vzeroupper"
  | .sha256rnds2 d x => s!"sha256rnds2 %xmm0, {avxRm aw x}, {avxRm aw d}"
  | .sha256msg1 d x => two "sha256msg1" d x
  | .sha256msg2 d x => two "sha256msg2" d x
  | .vmovdqu32 d x => two "vmovdqu32" d x
  | .vmovdqa32 d x => two "vmovdqa32" d x
  | .vpaddd d a b => s!"vpaddd {avxRm aw b}, {avxRm aw a}, {avxRm aw d}"
  | .vprord d x i => s!"vprord ${const i}, {avxRm aw x}, {avxRm aw d}"
  | .vpsrld d x i => s!"vpsrld ${const i}, {avxRm aw x}, {avxRm aw d}"
  | .vpternlogd d b c i => s!"vpternlogd ${const i}, {avxRm aw c}, {avxRm aw b}, {avxRm aw d}"
  | .movupd d x => two "movupd" d x
  | .vmovupd d x => two "vmovupd" d x
  | .lddqu d a => load "lddqu" d a
  | .vlddqu d a => load "vlddqu" d a
  | .movapd d x => two "movapd" d x
  | .vmovapd d x => two "vmovapd" d x
  | .movntps a x => store "movntps" a x
  | .movntpd a x => store "movntpd" a x
  | .movntdq a x => store "movntdq" a x
  | .movntdqa d a => load "movntdqa" d a
  | .vmovntps a x => store "vmovntps" a x
  | .vmovntpd a x => store "vmovntpd" a x
  | .vmovntdq a x => store "vmovntdq" a x
  | .vmovntdqa d a => load "vmovntdqa" d a
  | .por d x => rmReg "por" d x
  | .andps d x => rmReg "andps" d x
  | .andnps d x => rmReg "andnps" d x
  | .orps d x => rmReg "orps" d x
  | .xorps d x => rmReg "xorps" d x
  | .andpd d x => rmReg "andpd" d x
  | .andnpd d x => rmReg "andnpd" d x
  | .orpd d x => rmReg "orpd" d x
  | .xorpd d x => rmReg "xorpd" d x
  | .vandps d a b => vex3 "vandps" d a b
  | .vandnps d a b => vex3 "vandnps" d a b
  | .vorps d a b => vex3 "vorps" d a b
  | .vxorps d a b => vex3 "vxorps" d a b
  | .vandpd d a b => vex3 "vandpd" d a b
  | .vandnpd d a b => vex3 "vandnpd" d a b
  | .vorpd d a b => vex3 "vorpd" d a b
  | .vxorpd d a b => vex3 "vxorpd" d a b
  | .pcmpeqb d x => rmReg "pcmpeqb" d x
  | .pcmpeqw d x => rmReg "pcmpeqw" d x
  | .pcmpeqd d x => rmReg "pcmpeqd" d x
  | .pcmpeqq d x => rmReg "pcmpeqq" d x
  | .pcmpgtb d x => rmReg "pcmpgtb" d x
  | .pcmpgtw d x => rmReg "pcmpgtw" d x
  | .pcmpgtd d x => rmReg "pcmpgtd" d x
  | .pcmpgtq d x => rmReg "pcmpgtq" d x
  | .vpcmpeqb d a b => vex3 "vpcmpeqb" d a b
  | .vpcmpeqw d a b => vex3 "vpcmpeqw" d a b
  | .vpcmpeqd d a b => vex3 "vpcmpeqd" d a b
  | .vpcmpeqq d a b => vex3 "vpcmpeqq" d a b
  | .vpcmpgtb d a b => vex3 "vpcmpgtb" d a b
  | .vpcmpgtw d a b => vex3 "vpcmpgtw" d a b
  | .vpcmpgtd d a b => vex3 "vpcmpgtd" d a b
  | .vpcmpgtq d a b => vex3 "vpcmpgtq" d a b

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
