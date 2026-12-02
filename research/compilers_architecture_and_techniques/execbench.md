# ExecBench: an assembly workbench for ExecLib

Research proposal, 2026-12-02. Bend's handwritten assembly experiments suggest a useful starting point for ExecLib, a library of verified executable implementations. An agent should be able to replace one hot routine in a real caller, check what the change does, and record enough evidence for another researcher to reproduce it. The implementation might come from handwritten assembly, Bend, a synthesizer, or a compiler for another language.

## What belongs in English and what belongs in code

Use an English playbook for the research decisions: inspect a costly computation, predict what work can disappear, propose a candidate, and explain what the evidence changed. Put the repeatable decisions in executable tools. Two agents investigating the same routine should get the same answer about which bytes ran, which outputs were expected, and how the comparison was timed.

Start with a task directory containing a frozen contract, an independent reference, representative inputs, and a real caller. The contract specifies the result, admissible inputs, readable and writable memory, calling convention, and observable failures. Give candidates a common entry point. A contract may cover several functions so a candidate can fuse them into one loop.

| Proposed command | Evidence it produces |
|---|---|
| `execbench compose TASK MANIFEST` | Selects the implementation for each callable piece, checks declared interface requirements, and invokes the target linker. Records the selected objects, resolved entry points, and final artifact hash so another run can reproduce the composition. |
| `execbench check TASK CANDIDATE` | Compares outputs and observed memory effects with the reference on fixed and generated inputs. Saves a reproducible counterexample when it finds one. A pass records finite test coverage. |
| `execbench compare TASK BASELINE CANDIDATE` | Runs the check first. Substitutes each implementation into the same caller and measures both the routine and the full workload. Records linked artifact hashes, toolchain, hardware, inputs, run order, and timing samples. |
| `execbench analyze TASK COMPOSITION` | Uses the linked code, profile, and comparison results to report costs for each routine, work at the boundaries between routines, and measured effects on the caller. Labels modeled costs and hypotheses separately from observations. |
| `execbench verify TASK CANDIDATE` | Invokes an existing proof checker on a pinned specification and machine semantics. Records the theorem, assumptions, and how its instruction bytes are matched to the code loaded at the entry point, including relocations where applicable. A candidate earns verified status only for the recorded claim. |

Build the comparison command and its correctness check first. Use existing assemblers, disassemblers, profilers, and proof checkers. Hardware modeling can begin as a recipe for a profiled loop. Keep predictions separate from measured runtime. If the workbench grows into a project of its own, ExecLib can host it and Bend can remain a client.

## Composing and analyzing assembly routines

Start with ordinary callable functions and a small manifest. For each piece, record its calling convention, inputs and outputs, registers it may overwrite, memory it may read or write, and observable effects. Mark each claim as author-declared, tested on specified cases, or proved under stated assumptions. At each call, check that the caller can supply the callee's requirements. For example, a SIMD scanner that requires 15 readable padding bytes is ineligible for a caller that promises exactly `n` readable bytes. Matching symbols and signatures alone would miss this incompatibility. Delegate symbol resolution and relocations to the existing linker. [LLVM linker](https://lld.llvm.org/)

| Scope of analysis | Question to answer |
|---|---|
| Routine | Which registers and memory does the hot path use? How does the measured cost change with input length, alignment, or an early match? |
| Boundary | Which costs arise between the two routines? Look for saved registers, intermediate buffers, repeated checks, or a second traversal of the same input. Test the suspected cost by changing one boundary while keeping the caller and workload fixed. |
| Whole caller | Does replacing one routine or fusing several improve the tokenizer? Report paired timings by input class alongside isolated routine timings. A disagreement between their rankings is a result worth preserving. |

Use the scan-and-hash case below for the first boundary report. A fused implementation can satisfy the outer contract directly. Internal call boundaries are useful for measurement and reasoning even when the winning executable eliminates them.

## First experiment: scan and hash a token

Given a readable byte slice and a delimiter, return the offset of its first occurrence, or the slice length if absent. Also return a specified 32-bit hash of the preceding bytes, excluding the delimiter. Freeze the hash seed and update rule before comparing candidates. The input is read-only and the contract permits zero-length slices.

1. Establish a two-pass reference which finds the delimiter and then hashes the prefix. Compare a scalar scanner and a SIMD scanner in the same tokenizer. Include empty inputs, missing delimiters, first and last matches, repeated delimiters, and buffers ending at a page boundary.
2. Compare scalar scan + scalar hash, SIMD scan + the same scalar hash, SIMD scan + unrolled hash, and a fused scan-and-hash. Hold the tokenizer and inputs fixed. For each configuration, record whole-tokenizer time next to timings for its callable pieces, split by token length and delimiter position. Check whether a second traversal disappeared and whether the fastest isolated scanner also wins inside the tokenizer.
3. Prove one implementation and use a deliberately incorrect candidate to exercise the verification workflow. For example, hashing the delimiter must give a different result on a suitable witness. A code hash identifies the candidate; the proof supplies the semantic argument.
4. Freeze a different scan-and-reduce task. Give matched runs the same tools and budget, with and without the first task's reusable prefix invariant. Compare time and compute to the next verified, competitive implementation, including the cost of discovering the invariant. This tests whether the library helps subsequent research.

## What to reuse

AGY's Wave 22 experiments substituted handwritten hot functions in an otherwise fixed caller. In its Huffman workload, removing reconstruction and unboxing decoder state reduced runtime from 88.16 ms to 12.87 ms. Fusing the decoding loops brought it to 9.87 ms. That staged comparison is the pattern for `compare`. [AGY's experiment report](https://github.com/rom1504/bend/blob/selfhost/agy/research/agy/bend5k/hand_asm_opportunities_w22.md)

SLOTHY and s2n-bignum give a precedent for optimizing assembly and proving properties of object code. Triton demonstrates benchmarking competing implementations for a particular input shape and device. Mirage's megakernels illustrate the value of letting candidates change execution boundaries. ExecBench's first contribution would be connecting those ideas in a reproducible caller-level experiment. [SLOTHY](https://github.com/slothy-optimizer/slothy#real-world-uses) · [s2n-bignum](https://github.com/awslabs/s2n-bignum#formal-verification) · [Triton autotuning](https://triton-lang.org/main/python-api/generated/triton.autotune.html) · [Mirage](https://github.com/mirage-project/mirage) · [Our recursive-improvement research](recursive-self-improvement.md)
