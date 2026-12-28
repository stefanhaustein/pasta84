<p align="center"><a href="../README.md">Compiler Manual</a> | <a href="../docs/rtl-reference.md">Library Reference</a></p>

![Logo](../docs/images/logo.jpg)

# PASTA/80 Tests

This folder holds the compiler's test suites. Normally you run them all at once with `pasta80 --selftest`, which is described in the [Compiler Manual](../README.md#examples-and-tests). This page explains what is behind that, for anyone who wants to run a single suite, add tests, or find out why something failed.

## Suites

| Suite | What it tests | CP/M | 128K | Next | Agon |
|---|---|:-:|:-:|:-:|:-:|
| [ops](ops.pas) | Constants, arithmetic/shift/relational/logical/bitwise operators, variables, `absolute`, `Real` math, `Inc`/`Dec`, built-ins, `Random`, and subrange unary/`Inc`/`Dec` regressions. | ✓ | ✓ | ✓ | ✓ |
| [types](types.pas) | Arrays, `High`/`Low`, records, variant records, sets, enums, subranges, `SizeOf`, type checks, and subrange width/bounds regressions. | ✓ | ✓ | ✓ | ✓ |
| [ctrl](ctrl.pas) | Comments, directives (`$I` with `more.inc`), procedures/functions, value/`var`/`const` parameters, recursion, `forward`, `if`/`goto`/`case`/`while`/`repeat`/`for`/`with`. | ✓ | ✓ | ✓ | ✓ |
| [text](text.pas) | Strings, control characters, `Write`/`WriteLn`, formatting, `Str`, and `Val`. | ✓ | ✓ | ✓ | ✓ |
| [heap](heap.pas) | The heap manager: `New`/`Dispose`, `GetMem`/`FreeMem`, small blocks, stress, defragmentation. | ✓ | ✓ | ✓ | ✓ |
| [files](files.pas) | File I/O: `Text`, typed and untyped files, `Seek`, `Erase`, `Rename`, `IOResult`, large files. | ✓ | | ✓ ᴼ | ✓ |
| [params](params.pas) | `ParamCount` and `ParamStr`. | ✓ | | | ✓ |
| [sound](sound.pas) | `Sound`/`NoSound` (Agon) and `SoundMs` (Spectrum). | | ✓ | ✓ | ✓ |
| [overlays](overlays.pas) | Far calls between overlays and resident code in all directions, including functions, `var` parameters, recursion and nested procedures. | ✓ | ✓ ᴼ | ✓ ᴼ | ✓ ᴼ |
| [errors](errors.pas) | Runtime errors that must stop the program: division by zero, `Real` overflow, invalid input to `Val`/`Read`, bad string indices, stack overflow, full heap, `Halt`. | ✓ | ✓ ᴼ | ✓ ᴼ | ✓ |

ᴼ built with overlays.

The former monolithic `core.pas` and overflow `more.pas` suites were split into `ops`, `types`, `ctrl`, and `text` (upstream tracking: pleumann/pasta80#221) so 48K/64K targets (Spectrum 48K, ZX81, C64, X16) get full language and RTL coverage without overlays. On CP/M, `overlays.pas` runs as an ordinary program, since CP/M has no overlays. The 128K has no file system, so `files.pas` doesn't run there.

The authoritative version of this table is `SelfTest` in `pasta80.pas` (`TestSuites`, `MandatoryFor`, `NeedsOverlays`). If the two disagree, the code is right.

## How a run works

`--selftest` builds each suite with `--printer`, so all output goes to the emulated printer and from there into a log file (`tests/*.log`). At the end, each suite closes its emulator itself. When the compiler has collected all the logs, it counts the results and prints the report.

The normal suites use `Assert`. A failed `Assert` doesn't stop the program: it counts and continues. Each suite ends by printing the two totals:

```
Passed assertions: 1574
Failed assertions: 0
```

`SelfTest` reads these two lines. If a log doesn't contain them, for instance because the program crashed, the report shows `???` for that suite. `TotalTests` in `SelfTest` holds the expected total per target, so a run that ended early does not count as a pass.

`errors.pas` works differently, because every case there ends the program. Only one case runs per start, and the number of the case is passed in:

- **CP/M**: as a command line parameter. The compiler starts tnylpo once per case.
- **Agon**: as a command line parameter, too. The commands come from `misc/agonerrs.txt`, which goes into the `autoexec.txt`.
- **128K and Next**: There is no command line, so the program counts for itself. A BASIC loader (`misc/errors128.bas`, `misc/errorsnext.bas`) calls it again until it reports that no cases are left.

Each case first prints the output it expects, e.g. `Expected output: Division by zero`. The last line of the case must match it. The comment at the top of `errors.pas` has the details.

## Running a single suite

Build the suite without `--printer` and start it like any other program. The output then appears on the screen, and the emulator stays open at the end:

```bash
$ pasta80 tests/heap.pas && tnylpo tests/heap.com   # CP/M
$ pasta80 --128 --tape tests/ops.pas                # Spectrum 128K, then load ops.tap in Fuse
```

`--selftest` uses the formats `--tape` (Spectrum) and the default binary (CP/M, Agon). Overlays are on by default, so there is no need to pass `--ovr`.

`params.pas` expects the parameters `TIC TAC     TOE`, with several spaces before `TOE`.

## Making changes

If you are adding/removing tests or otherwise changing the test suite, keep these things in mind:

- **Size matters.** Keep each of `ops`, `types`, `ctrl`, and `text` under ~30 KB on 48K Spectrum and compact 6502 (for example, keep `TestReal` in `ops` separate from `TestStrings`/`TestWriteFormat`/`TestStr`/`TestVal` in `text`) so every 48K/64K target keeps full coverage.
- **Assertions embed full filenames.** That means the actual size of a compiled test suite depends on where the source code is located.
- **Never remove the `overlay` markers or the `{$m ...}` directives.** They are what makes the suites build on overlay targets. Code inside an `overlay` procedure costs overlay space, not resident space.
- **A new suite** needs one entry in each of the tables in `SelfTest`. At its end, it must print the two totals and close the emulator in a `--printer` build. See the end of any existing suite for how.
- **Adjust `TotalTests`** in `SelfTest` whenever the number of assertions changes, or the report will say FAIL.
