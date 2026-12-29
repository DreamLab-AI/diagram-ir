//! draw.io import: decode whatever draw.io wrote, flatten the `mxGraphModel`
//! into absolute-positioned nodes and edges, and report structural signals.
//!
//! Ported from `drawio_extract.py` in
//! [diagram-design](https://github.com/cathrynlavery/diagram-design),
//! Copyright (c) 2025 Cathryn Lavery, MIT licence: see `LICENSE-diagram-design`
//! and `NOTICE`.

pub mod analyse;
pub mod decode;
pub mod digest;
pub mod model;
pub mod style;
