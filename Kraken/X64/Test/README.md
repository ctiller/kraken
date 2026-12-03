# Kraken Assembly Test Suite

This directory contains the assembly-level test suite used to validate Kraken’s x86 semantics. It compares Kraken's internal state transitions against native execution using the GNU Assembler (`as`).

## Writing Tests

Tests are written as sequences of x86 instructions using **AT&T syntax**. The test runner executes these instructions through both Kraken and the host hardware, reporting a failure if the resulting register or flag states diverge.

### Best Practices

- **Keep tests atomic**: Write small, self-contained unit tests. Each file should target a single behavior or instruction variant.
- **Prioritize debuggability**: If a test fails, the culprit instruction should be immediately obvious. Avoid long, complex instruction chains that obfuscate the point of failure.
- **Isolate state**: Ensure the test clearly sets up the necessary register values before executing the target instruction.

### Handling Undefined Flags

Many x86 instructions leave specific status flags (e.g., `AF`, `OF`) in an undefined state. To prevent test flakes, use a preamble to exclude these flags from the comparison:
```
# Undefined flags: sf, zf, af, pf

movq $100, %rax
movq $7, %rbx
mulq %rbx 
```
Note: Always consult the [Intel SDM](https://intel.github.io/SDM/sdm.html) to identify which flags are architecturally undefined for a given instruction.

### Vector registers

Under Intel SDE, or natively on a host with AVX-512F, the runner compares all of `zmm0` to `zmm31`; native execution on other hosts compares `ymm0` to `ymm15`.

A test that needs AVX-512 says so on one of its comment lines:
```
# Requires: avx512f
```
On hosts without AVX-512F, native execution is skipped and the test still runs under Intel SDE (skipping altogether only with `--skip-sde`).

## Running Tests

Ensure you have `binutils` (specifically `as` and `ld`) installed. Currently, the test suite is verified on **Ubuntu (latest)**; other platforms may produce incompatible results.

### Execution Commands
```bash
# Run all tests
python3 Kraken/X64/Test/asm_tests.py Kraken/X64/Test/asm

# Run a specific test
python3 Kraken/X64/Test/asm_tests.py Kraken/X64/Test/asm/test_arithmetic.S

# Manual inspection of Kraken output
./.lake/build/bin/krakenrunner_x64 Kraken/X64/Test/asm/test_arithmetic.S
```

## Differential Fuzzing

`fuzz_x64.py` checks Kraken's semantics against the host using semi-random sequences of
instructions (`krakenrunner_x64 --generate`), recording the registers, flags, `ymm0`–`ymm15`, and
the stack after every instruction, as well as the signal if an instruction faults. Where
`Semantics.lean` leaves a result `undefined`, the hardware made some choice; `krakenrunner_x64
--observe` recovers those choices from the recorded states (an *oracle*, see
`Kraken/X64/Observe.lean`), so that each run becomes the checkable statement "there is an oracle
under which Kraken computes what the hardware did". A run fails when no oracle reproduces every
instruction, or when Kraken's ending (a misaligned SSE access, an access outside the stack) does
not match the hardware's signal.

Sequences start with random register initializations and draw instructions roughly equally across
mnemonics (`rep` + mnemonic counts as a distinct mnemonic, `addr32` does not, condition codes
distinguish mnemonics); the last instruction may end in an observable fault.

### Default run

```bash
python3 Kraken/X64/Test/fuzz_x64.py --batches 3 --batch-size 100 --length 12
```

If any sequence fails, the tool exits with nonzero status and prints the numbered sequence, the
first disagreeing instruction, and the differing registers, flags, `ymm`s, or stack bytes.

### Focused run: `--only` and `--lean-out`

`--only` takes comma-separated prefixes and restricts the pool to the mnemonics that start with one
of them. `rep` selects the eight `rep` forms; `movs` selects `movsb` to `movsq` (and `movsbl`,
`movslq`, `movsx`, …) but not `rep movsb`. A focused pool is built from more rounds of generation
(64 instead of 8), so even a rarely generated mnemonic gets a varied set of forms. Every prefix
must match a mnemonic in the pool of every batch; otherwise the run stops with exit status 2.

`--lean-out` writes every reproduced run to a Lean file whose declarations can be checked directly
by evaluation (`native_decide`), with the extracted oracle as the witness:

```bash
python3 Kraken/X64/Test/fuzz_x64.py --only sh,sa,ro,rc --lean-out /tmp/observations.lean
lake env lean /tmp/observations.lean
```

Each statement in the output has the form:
```lean
example : ∃ o : Oracle, observe o ⸨prog|
  movq $1, %rax
  andq $3, %rax
⸩ = { state := { regs := { rax := 0x1, rsp := 0x7ffecafee200 }, status := { cf := false, pf := false, af := true, zf := false, sf := false, of := false } }, ending := .ok } :=
  ⟨[0x1], by native_decide⟩
```

### Generator CLI

The Python driver uses two runner commands, which can also be called directly. Both read JSON from
stdin:

```bash
# Generate sequences of instructions.
echo '{"seed": 42, "count": 100, "length": 12, "only": []}' \
  | ./.lake/build/bin/krakenrunner_x64 --generate > generated.json

# Extract oracles from recorded hardware runs ({"seq": ..., "states": [...]}).
./.lake/build/bin/krakenrunner_x64 --observe < runs.json
```

A request with `"count": 0` lists the mnemonics that would be used without generating sequences:

```
$ echo '{"seed": 42, "count": 0, "length": 12, "only": ["pshuf", "palignr"]}' | ./.lake/build/bin/krakenrunner_x64 --generate
{"pool":["palignr","pshufb","pshufd"],"runs":{},"seqs":[]}
```

The generator is derived from the constructors of `Instr` (`gen_ctors%` in `KrakenRunnerX64.lean`),
so a new instruction normally enters the pool as soon as the assembler accepts its printed form. If
it is missing from `"pool"` (and the generator actually produced it), every generated form of it
was rejected by `as`, which usually means that there is something wrong with the printer, or
that it needs an operand kind that the generator doesn't produce.
