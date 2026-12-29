# Changelog

## [0.1.2]

This release corrects missing credit. The draw.io and Mermaid extractors and
the self-check are a Rust port of Python scripts from
[diagram-design](https://github.com/cathrynlavery/diagram-design) by Cathryn
Lavery (MIT), and the motion template is a copy of that project's file. Earlier
releases did not say so. The HTML entity code derives from CPython (PSF-2.0),
and some test examples come from Mermaid (MIT). The licence texts and a
`NOTICE` are now included, and the licence expression is updated. Locked serde
and serde_json versions are refreshed. The API and behaviour are unchanged.
Release archives now also carry the licences of the linked crates, the Rust
standard library and musl.
