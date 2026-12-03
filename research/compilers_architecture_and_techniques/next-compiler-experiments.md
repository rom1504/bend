# Which compiler experiment to run next

Decision note, 2026-12-03. Bend→x86 and Bend→Wasm already let us change the target while holding the source language fixed. To test whether the *method* for building small compilers transfers, hold the CPU fixed and change the source language. To learn about hardware portability or parallelism, hold Bend fixed and change the target. Each experiment below answers a different question.

| Opportunity | Smallest useful result | Estimated effort |
|---|---|---|
| ExecBench and a Zig subset → x86-64 | Swap stock Zig, handwritten assembly, and code from a new compiler into one real tokenizer. Confirm outputs and measure the complete caller. | 1–3 focused days for the initial experiment |
| Bend → AArch64 | Compile a scalar loop and a leaf call to assembly, assemble and link on Linux, and compare outputs with Bend→x86 and Bend→Wasm. | 1–2 days for the slice, several days to weeks for runtime coverage and self-hosting |
| Bend kernels → NVIDIA PTX | Offload an independent elementwise computation and then a reduction. Compare with upstream Bend CUDA and handwritten CUDA on the same GPU. | 1–3 days for the narrow probe after obtaining GPU access |

These are planning estimates for one agent with a working toolchain. Full language compatibility, production qualification, and competitive performance are separate milestones.

**First choice for learning about the method.** Freeze a tokenizer caller, two candidate slots, and an independent correctness oracle. Build just enough of ExecBench to compare a stock Zig implementation against handwritten x86. Then add a third producer in its own folder. Pin a Zig version and build mode, and start with byte slices, integer arithmetic including explicit wrapping, conditionals, loops, and direct calls. Define bounds behavior and diagnose unsupported constructs. Use one previously unseen parser workload to see what transfers. Record time to reach correct execution, compiler and runtime size, compile latency, and generated-program runtime. Full Zig would add substantial semantic work, including compile-time execution and type construction. [ExecBench proposal](execbench.md) · [Zig language reference](https://ziglang.org/documentation/master/)

**First choice for shipping native Bend on Arm.** Use a system assembler and linker so the first iteration tests calls, registers, tail recursion, and ownership. Freeze the ABI and compare independently checked results across targets. Cross-building and emulation can check behavior. Use a physical Arm machine to evaluate speed before investing in an object encoder or SIMD tuning. [Arm 64-bit procedure call standard](https://github.com/ARM-software/abi-aa/blob/main/aapcs64/aapcs64.rst)

**First choice for studying Bend parallelism.** Keep host control flow on the CPU and define the contract for one device kernel at a time. Check sizes that leave a partial thread block, reduction order, and numerical behavior against the reference. Record transfer, launch, and kernel time alongside host-to-result latency. Expand coverage when a real caller benefits after paying all three costs. [PTX specification](https://docs.nvidia.com/cuda/parallel-thread-execution/)
