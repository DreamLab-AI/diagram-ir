<div align="center">

# diagram-ir

### Deterministic draw.io and Mermaid extraction to a normalised IR

[![Licence](https://img.shields.io/badge/Licence-(MIT%20OR%20Apache--2.0)%20AND%20MIT%20AND%20PSF--2.0-blue?style=flat-square)](#licence)
[![crates.io](https://img.shields.io/crates/v/diagram-ir?style=flat-square)](https://crates.io/crates/diagram-ir)
[![CI](https://img.shields.io/github/actions/workflow/status/DreamLab-AI/diagram-ir/ci.yml?style=flat-square)](https://github.com/DreamLab-AI/diagram-ir/actions)

[What it is](#what-is-diagram-ir) · [Architecture](#architecture) · [Quickstart](#quickstart) · [Measured](#measured) · [VisionFlow](#where-diagram-ir-sits-in-the-ecosystem) · [Status](#status) · [Third-party material](#third-party-material)

</div>

---

## What is diagram-ir?

diagram-ir parses draw.io XML (including the double-compressed format draw.io
actually writes) and Mermaid text into a normalised intermediate representation:
typed nodes, typed edges, labels, positions and structural signals, as a single
Rust struct that both input formats share. A Markdown digest and a JSON IR are
the two output surfaces.

diagram-ir exists because an LLM agent that can read a diagram file cannot
reliably read the format the file is stored in. draw.io XML is deflate-inside-
URL-encode-inside-base64, nested inside an `mxGraphModel` whose style strings
encode layout, and Mermaid syntax carries enough variation across diagram kinds
that a bare regex pass loses structure. diagram-ir handles the decoding,
flattening, and structural analysis, then hands the agent a table it can reason
over without touching XML or guessing at compression.

The extractors and the self-check are a Rust port of Python scripts from
[diagram-design](https://github.com/cathrynlavery/diagram-design) by Cathryn
Lavery; see [Third-party material](#third-party-material).

A trust boundary is the defining constraint. Every entry point parses bounded
text or bytes. Nothing in this crate evaluates, renders, fetches or executes its
input. No network, no subprocesses, no DTD or entity expansion, and hard caps on
input size, decompressed size, node count and edge count.

Pure Rust with seven dependencies (clap, serde, serde_json, regex,
quick-xml, flate2, base64), no C code and no build script. The test suite
covers the draw.io decoder, all four Mermaid diagram kinds, golden parity with
the original Python scripts, and the self-check rules.

## Where diagram-ir sits in the ecosystem

`diagram-ir` (`v0.1.2`) is the format-independent diagram inspection layer of the **[VisionFlow](https://github.com/DreamLab-AI/VisionFlow)** estate, extracted from the retired Agentbox runtime for standalone crates.io publication.

| Sibling | Relationship |
|:--------|:-------------|
| [VisionFlow](https://github.com/DreamLab-AI/VisionFlow) | Ecosystem canon and master diagrams-as-code corpus (`docs/diagrams/diagram-ir/`) |
| [Stratum](https://github.com/DreamLab-AI/stratum) (`0.1.0-alpha.31`) | Packages diagram-design and diagram-review workflows in its optional skill modules and workspace commands |
| [Sealmap](https://github.com/DreamLab-AI/sealmap) (`0.4.0`) & [VisionCraft](https://github.com/DreamLab-AI/visioncraft) (`0.3.0`) | Pairs structural diagram extraction with Rust call-graph verification and diagram-diagnosis expectations |
| [Vellum](https://github.com/DreamLab-AI/vellum-markdown-editor) (`0.6.0`) | Renders Mermaid blocks locally in VS Code via Pele alongside `diagram-ir` structural audits |

## Architecture

### Modules

| Module | Role |
|:-------|:-----|
| `drawio` | Decode (deflate, URL-decode, base64), flatten `mxGraphModel` to absolute-positioned nodes and edges, extract style properties |
| `mermaid` | Parse bounded Mermaid text: flowchart, sequenceDiagram, stateDiagram-v2, erDiagram. Lexer, per-kind parser, label extraction, shape mapping |
| `selfcheck` | The accessible-diagram contract: SVG structure rules, single-file safety, motion-controller parity. Packaged as a library and as the `diagram-self-check` binary |
| `markdown` | Locate fenced Mermaid blocks inside a Markdown file |
| `pyfmt` | Python format-string interpolation for template variables |
| `xmldom` | Minimal DOM over quick-xml events, with attribute and depth limits |
| `semantic_review` | Optional Jev option: builds System One question sets from IR claims plus caller-supplied evidence, behind a `SupportJudge` trait with a deterministic "not judged" default. No I/O |
| `entities` | HTML entity resolution without pulling in a full HTML parser |

### Trust boundary

| Limit | Default |
|:------|:--------|
| Source input | 4 MiB |
| Max nodes | 2,000 |
| Max edges | 5,000 |
| XML attributes per element | Bounded by xmldom |
| XML nesting depth | Bounded by xmldom |
| draw.io input file | 32 MiB |
| draw.io inflated bytes, one page / whole file | 64 MiB / 128 MiB (`Limits::max_total_xml_bytes`) |
| draw.io cells, one page / whole file | 100,000 / 250,000 (`Limits`) |
| draw.io pages per file | 256 |

All limits are hard: exceeding one is a `Fail`, not a silent truncation.

### Binaries

**`drawio-extract`** extracts from `.drawio`, `.xml`, `.drawio.png` or
`.drawio.svg` files.

```
drawio-extract [OPTIONS] <FILE>
  --page <PAGE>       page index, page name, or 'all' (default: first page)
  --json              emit the full IR as JSON
  --max-rows <N>      rows per table in the Markdown digest (default: 40)
  --out <PATH>        write to this path instead of stdout
```

**`mermaid-extract`** extracts from `.mmd`, `.mermaid` or Markdown with mermaid
fences.

```
mermaid-extract [OPTIONS] <FILE>
  --diagram <INDEX>   diagram index or 'all' (default: first diagram)
  --json              emit the full IR as JSON
  --max-rows <N>      rows per table in the Markdown digest (default: 40)
  --out <PATH>        write to this path instead of stdout
```

**`diagram-self-check`** validates generated diagram HTML files against the
accessible-diagram contract.

```
diagram-self-check [OPTIONS] <FILES>...
  --motion-template <PATH>  path to the canonical template-motion.html
```

The canonical motion controller is resolved in this order: `--motion-template`,
an absolute `$DIAGRAM_DESIGN_SKILL_DIR/assets/template-motion.html` (a relative
value is ignored), the installed skill at
`/opt/agentbox/skills/diagram-design/assets/`, and finally the copy compiled into
the binary from `assets/template-motion.html`. Nothing is resolved against the
working directory, so a file planted in the directory the tool runs from cannot
stand in for the canonical controller. A standalone install needs no skill
checkout; an installed skill wins when present so a deployment can pin its own
controller.

Exit codes: **0** every file passes, **1** at least one file fails the contract (each failure is listed), **2** tool error.

## Quickstart

```sh
# From source (needs Rust 1.85+):
cargo install diagram-ir

# Extract a draw.io file to Markdown:
drawio-extract architecture.drawio

# Extract to JSON IR:
drawio-extract --json architecture.drawio > ir.json

# Extract all Mermaid diagrams from a Markdown file:
mermaid-extract --diagram all design.md

# Self-check a generated diagram:
diagram-self-check output.html
```

## Measured

The test suite in `tests/`, run with `cargo test`, covers:

- draw.io decoding: compressed, double-compressed, multi-page, style extraction
- Mermaid parsing: flowchart, sequenceDiagram, stateDiagram-v2, erDiagram
- Golden parity: the output matches, byte for byte, what the original Python
  scripts produce for the same fixtures
- Self-check: the accessible-diagram contract rules
- Lexer and grammar coverage for each Mermaid kind
- The optional semantic review: its fallbacks and request format, with no network

<details>
<summary><strong>Jev option (opt-in semantic support review, off by default)</strong></summary>

`diagram_ir::semantic_review` lets a host check whether caller-supplied source evidence supports an extracted edge direction, label or grouping (`Noul` + `Score`, question set `diagram-ir.di-01-s1-01.v1`). This crate links no HTTP client; `NotJudged` is the off-by-default fallback, and `ReviewPolicy::default()` records verdicts without modifying extraction output.

```rust
use diagram_ir::semantic_review::{review_claims, Claim, Evidence, NotJudged, Scope};

let scope = Scope::new("d1", "flowchart", vec!["Gateway".into(), "Queue".into()]);
let claim = Claim::edge("e1", "Gateway", "Queue", "enqueue", true);
let evidence = Evidence::new("README.md#flow", "The gateway enqueues each request.");
let review = review_claims(&NotJudged, &scope, vec![(claim, evidence)]);
assert!(review.items()[0].judgement().verdict().is_none());
```

</details>

## What it does not do

- **Render.** The IR is data, not pixels. Rendering is the caller's job.
- **Evaluate.** No JavaScript, no Mermaid directives, no click handlers, no URLs
  are followed.
- **Write draw.io or Mermaid.** The tool reads; it does not round-trip.

## Status

Stable for the draw.io and Mermaid subset used in the original Agentbox integration. Mermaid coverage is
four diagram kinds (flowchart, sequence, state, ER); the remaining kinds
(class, Gantt, pie, mindmap, etc.) are not yet parsed. draw.io coverage is the
full `mxGraphModel` format including compressed pages.

## Releasing

See [RELEASE.md](RELEASE.md).

## Licence

The project's own work is **MIT OR Apache-2.0**, at your option:
[LICENSE-MIT](LICENSE-MIT), [LICENSE-APACHE](LICENSE-APACHE).
Copyright (c) 2026 DreamLab AI Consulting Ltd and contributors.

The parts ported or copied from other projects stay under those projects'
licences, so the package as a whole is
`(MIT OR Apache-2.0) AND MIT AND PSF-2.0`: the choice in brackets covers the
project's own work, and the other two terms apply whichever you choose. If you
redistribute the crate or its binaries, keep the third-party licence files.

## Third-party material

| Project | Licence | What derives from it |
|:--------|:--------|:---------------------|
| [diagram-design](https://github.com/cathrynlavery/diagram-design) by Cathryn Lavery | MIT, [LICENSE-diagram-design](LICENSE-diagram-design) | `src/drawio`, `src/mermaid`, `src/selfcheck`, `src/markdown.rs` and the three binaries are ported from its Python scripts; `assets/template-motion.html` is an unmodified copy; the motion fixtures and two sample fixtures are adapted; the golden files are its scripts' output |
| [CPython](https://github.com/python/cpython) by the Python Software Foundation and contributors | PSF-2.0, [LICENSE-CPython](LICENSE-CPython) | `src/entities.rs` and `src/entities_table.rs` |
| [Mermaid](https://github.com/mermaid-js/mermaid) by Knut Sveidqvist and contributors | MIT, [LICENSE-mermaid](LICENSE-mermaid) | Examples in two test fixtures |

[NOTICE](NOTICE) gives the commits compared, the files concerned and what this
project added.
