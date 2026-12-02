"""Public report panels for the upstream migration and direct x86 campaigns."""
from native_report import figure, link, table
from target_charts import timed_cases, ratio


def evidence(data, phase, title):
    return link(f"https://github.com/rom1504/bend/blob/{data['commit']}/implementation/phase{phase}/README.md", title)


def panel(title, body):
    return f'<section class="target-panel"><h4>{title}</h4>{body}</section>'


def runtime(data):
    latest = data['history'][-1]
    slow = sum(ratio(c) > 2 for c in timed_cases(data).values())
    history = figure('target-runtime', 'x86 execution time fell from over five times mature C time to about equal geometric time.',
                     '44 timed inputs. Each point uses its own timing campaign. Phase 185–186 generated assembly text. Later points use direct objects.', 500)
    programs = figure('target-programs', 'Original programs sorted by their x86 to mature C execution-time ratio.',
                      'Each row averages the timed inputs of one source. The geometric headline gives each timed input equal weight.', 1000)
    qbe = figure('qbe-runtime', 'QBE-generated program time fell from 7.088 to 1.663 times upstream C time on the earlier upstream pin.',
                 '44 timed inputs before the Bend 2.0.40 migration. In the separate Phase 186 comparison QBE took 1.347× our mature C time.', 400)
    scores = panel('Direct x86 machine code', f'''<div class="target-scores"><div><strong>{latest["geometric"]:.3f}×</strong>mature Bend C time · geometric mean</div><div><strong>{latest["fixed"]:.3f}×</strong>mature Bend C time · fixed batch</div><div><strong>{slow} / 44</strong>timed cases above twice C time</div></div>
<p>The geometric mean gives each timed input equal weight. The fixed batch keeps the original repetition counts. One additional case checks correctness with zero timed work. Phase 205 completed the original workload in 15.67 s against 10.12 s for mature Bend C. A separate same-session AGY runtime port measured 15.46 s against 10.48 s for C (1.475×).</p>''')
    case_rows = [[c['id'], f"{c['medianMs']['candidate']:.6g}", f"{c['medianMs']['c']:.6g}", f"{ratio(c):.4g}×"]
                 for c in sorted(timed_cases(data).values(), key=ratio, reverse=True)]
    case_table = table(['Input', 'x86 (ms)', 'Mature C (ms)', 'Time ratio'], case_rows, 'Median runtime per invocation · 44 positive-work inputs')
    charts = panel('How x86 and QBE runtimes evolved' , f'''
<div class="target-duo"><section><h5>Runtime history · mature Bend C = 1×</h5>{history}<h5>QBE history · upstream C = 1×</h5>{qbe}</section><section><h5>x86 by program · mature Bend C = 1×</h5>{programs}</section></div><details><summary>All timed inputs and paired medians</summary>{case_table}</details>
<p>{evidence(data,205,'x86 program measurements')} · {evidence(data,131,'QBE vs upstream')} · {evidence(data,186,'QBE and assembly vs mature Bend C')}</p>''')


    return scores, agy_runtime(data) + charts


def compilation(data, stage):
    role = 'n2' if stage == 'second-stage' else 'n1'
    rows = [[f'Phase {r["phase"]}', f'{r[role]:.3f}×', evidence(data, r['phase'], 'Request timings')] for r in data['requestHistory']]
    requests = table(['QBE producer', 'Time / upstream', 'Evidence'], rows, 'Lexer, closures and Map · three ordinary compiler requests before Bend 2.0.40')
    requests = figure('qbe-requests', 'Both native QBE compiler stages compared with upstream on three requests.', 'Each phase has a fresh upstream measurement for lexer, closures and Map. Compare within the same recorded block.', 410) + requests
    if stage == 'second-stage':
        build = data['coldBuilds'][-1]
        chart = figure('x86-self-build','Three matched pairs of complete x86 builds, ending at 286.56 seconds.',
                       'One run per producer per trial source. Each pair uses prepared Base and includes linking. Trial sources differ across pairs.',410)
        content = f'''<div class="target-scores"><div><strong>{build["selfSeconds"]:.2f} s</strong>source to linked x86 compiler</div></div>
<p>The Phase 204 research compiler reproduced its own {build["objectBytes"]:,}-byte object and the linked executable exactly. This times a full self-build.</p>{chart}
<p>{evidence(data,202,'First build pair')} · {evidence(data,203,'Register ranking')} · {evidence(data,204,'Latest build pair')}</p><h5>AGY · second-stage self-compilation</h5><p>Bend5k emits its optimized native object in 9.34 s (215.4 MiB peak RSS). Its second and third objects match. The Wasm compiler under Bun emitted stage 2 in 6.57 s and stage 3 in 7.45 s. All three Wasm modules had the same SHA-256. These clocks end at object or module emission.</p><p>{link(data['agy']['sources']['native'],'Native stages')} · {link(data['agy']['sources']['wasm'],'Wasm stages')}</p><h5>Ordinary requests · native QBE N2</h5>{requests}'''
        return panel('Cold x86 self-compilation', content)
    b = data['bootstrap'][-1]
    chart = figure('bootstrap-builds', 'Acquisition times by producer and output image.', 'P199–200 use native QBE to build N1 compilers capable of emitting x86. P201 uses a QBE-built producer to emit a direct x86 compiler. Each build uses its own source.', 410)
    return panel('Building a first x86 compiler', f'''<div class="target-scores"><div><strong>{b['seconds']:.2f} s</strong>{b['producer']} → {b['product']}</div></div>
<p>The Phase 201 timing covers acquisition of the complete executable. In the Phase 182 JavaScript bootstrap, acquiring checked API06 took 14.455 s. These are setup costs for different products.</p>
{chart}<p>{evidence(data,199,'QBE-built N1')} · {evidence(data,200,'Spill-rule N1')} · {evidence(data,201,'First x86 image')} · {evidence(data,182,'JavaScript bootstrap')}</p><h5>AGY · first stages</h5><p>The native Wasm seed produced stage 1 in 3.81 s. For branch history, the earlier AGY Wave 18 modular compiler passed 158/158 native qualification checks and measured an eight-core cold -O2 build at 291.78 s. Its source, core count and build scope differ from Bend5k.</p>{link(data['agy']['sources']['wave'],'Wave 18 scorecard')}<h5>Ordinary requests · native QBE N1</h5>{requests}''')


def conformance(data):
    rows = [
        ['JavaScript · P182','23-case frontend gate (snapshot07)','Seven public JS controls','B3 reproduces B2 at the recorded Bun stack limit'],
        ['Native C · P182','16/16 public C and 10/10 controls','Fresh checkout emits, builds and runs C','C output checked in its own qualification'],
        ['QBE · P182','64/64 backend and 10/10 runtime','Six native session controls','QBE, assembly and object bytes match across generations'],
        ['Direct x86 · P189 release','64/64 backend and 10/10 runtime','14/14 installed command controls','Object-built N2 → N3 reproduces the complete compiler object'],
        ['Direct x86 · P202 research','24 distinct portfolio programs checked','Each replay executes its own oracle','Complete compiler object and linked ELF match'],
        ['Direct x86 · P203 research','12 additional cases checked in this campaign','Verifier and portfolio outputs checked','Complete compiler object and linked ELF match']]
    rows.extend([
        ['Direct x86 · P205', '45/45 original programs', '405 rechecked timing observations', 'P204 reproduced its full object and linked ELF'],
        ['AGY · Bend5k', '1,213 eligible positives and 548 negatives', '520/520 differential fuzz cases', 'Second and third native objects match'],
        ['AGY · Bend Wasm', '64/64 at both -O0 and -O2', 'Five full-size output checks', 'Three Wasm modules match in Bun']])
    return panel('Which targets have been checked?', table(['Target and revision','Program checks','Command or execution checks','Reproduction'],rows)
                 + '<p>'+' · '.join(evidence(data,p,f'Phase {p}') for p in [182,189,202,203])+'</p>')


def architecture(data):
    return panel('From Bend source to a Linux AMD64 executable',
        '<ol class="target-route"><li>Bend source</li><li>Typed x86 instructions</li><li>ELF object</li><li>Linked executable</li></ol>'
        '<p>The compiler writes the object directly. Explicit assembly output uses the same typed instructions. Ordinary executable builds skip formatting and reparsing assembly text and still use the runtime and linker.</p>'
        +evidence(data,189,'Public object route')) + panel('How much source does each AGY compiler maintain?',
        '<p><strong>Bend5k native</strong> · 21,276 physical lines across 10 manifest modules, 2,305 definitions, zero @unsafe definitions. Its optional runtime emits machine code from Bend and uses a 195-line C OS shim.</p>'
        '<p><strong>Bend Wasm</strong> · 15,771 physical lines across eight manifest modules. These counts exclude host runners, the browser UI and test harnesses. Bend5k’s fast one-pass checker took 2.93 seconds on its own manifest. Upstream checked the assembled source separately.</p>'
        + link(data['agy']['sources']['native'],'Native inventory and checker scope') + ' · ' + link(data['agy']['sources']['wasm'],'Wasm modules'))


def agy_runtime(data):
    a = data['agy']
    sources = a['sources']
    orig = a['original']
    original_chart = figure('agy-original-batch', 'Recorded fixed-work times of Phase 205 and two Bend5k releases.', 'Same original workload, different timing sessions. The Proven-16 timer correction is described above.', 330)
    history = figure('agy-sealed-history', 'Bend5k results on the sealed suite from Proven-23 through Proven-30.', 'Geometric mean. Every release ran the same 20 external C workloads.', 460)
    programs = figure('agy-sealed-programs', 'Bend5k to GCC ratios for each sealed program at both optimization levels.', '20/20 checksums matched. Five timed runs per program on one pinned core.', 950)
    wasm = figure('agy-wasm-programs', 'Five Wasm program runtimes compared with GCC.', 'Milestone 3, Bun on CPU 2. Choose a preset in the playground to measure your own browser.', 490)
    return f'''<section class="target-panel" id="bend5k"><h4>Bend5k native · two very different tests</h4>
<div class="target-duo"><section><h5>Original 45 · familiar workloads</h5><p><strong>{orig['p19GccO2']:.2f}× handwritten C time</strong> at GCC -O2 in the Proven-19 sweep. All 45 outputs passed. The geometric mean covers 44 timed inputs, and one zero-work input checks correctness.</p>
<h5>Was Bend5k faster than the original compiler?</h5><p>On the original fixed batch, Proven-16 recorded <strong>{orig['p16Seconds']:.2f} s</strong> against the Phase 205 x86 compiler’s previously measured <strong>{orig['p16RefSeconds']:.2f} s</strong>. Three timer outputs required correction, checked against wall time. The later Proven-19 sweep fixed the timer and its 44 case medians sum to <strong>{orig['p19Seconds']:.2f} s</strong> on a different CPU pin. A same-session run of Proven-30 and Phase 205 would settle their current ranking.</p>{original_chart}
<p>{link(orig['p16Source'],'Proven-16 comparison')} · {link(orig['p19Source'],'Proven-19 sweep')}</p></section>
<section><h5>Sealed 20 · a much harder external test</h5><p><strong>2.17× GCC -O2 time</strong> on Proven-30. These are safe Bend ports of unmodified third-party C programs across five groups, including hashing, linear algebra, trees, parsers and codecs. The independent C implementations set a tougher performance bar than the original Bend catalog. Each port must match its C checksum.</p>
<p>Against GCC -O3 with native CPU optimizations, the same sealed programs take <strong>2.57×</strong> as long. The separate 20-program training set takes <strong>1.55× / 1.90×</strong> at the two GCC levels. The original-suite and sealed-suite readings use different programs and compiler revisions.</p><p>{link(sources['sealed'],'Suite design')} · {link(a['sealedHistory'][-1]['source'],'Sealed results')} · {link(sources['train'],'Training results')}</p></section></div>
<div class="target-duo"><section><h5>Sealed-suite history</h5>{history}</section><section><h5>Sealed suite by program</h5>{programs}</section></div></section>
<section class="target-panel" id="bend-wasm"><h4>Bend Wasm · compile a program in your browser</h4><p>The recorded five-program suite takes about <strong>1.4× GCC -O2 time</strong> and <strong>1.09× native Bend5k time</strong> by geometric mean. N-body takes 0.29× GCC time and edit distance takes 4.02×.</p>{wasm}
<p><a class="button" href="./playground/?v=5c1208d9">Open the Wasm playground →</a></p><p>Compile and run a preset, compare cold and warm compilation, or rebuild the compiler and compare the emitted hashes. The playground runs locally in your browser. {link(sources['wasm'],'Bun benchmark and bootstrap')}</p></section>'''
