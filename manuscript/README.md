# Manuscript Build Notes

This directory holds the Leanpub Markua 0.31 manuscript, split into one file per chapter:

- `Book.txt`: full book manifest (front matter, 16 chapters, appendix, back matter).
- `Subset.txt`: free sample manifest (front matter, Apple FM, Gemini, Bayesian inference, license).

## Markua 0.31 Math Guardrail

All equations use Markua 0.31 LaTeX syntax:

- Inline math: `` `<latex>`$ `` (single line, no space before `$`, escape `%` as `\%`).
- Block math: fenced with ```` ```$ ```` and ```` ``` ```` on their own lines.

**Watch out for bare newlines inside block math:** Markua streams block math to LaTeX as a single expression, not line by line. Multi-line blocks (such as those in `16-autograd.md`) must use a LaTeX environment like `\begin{aligned}...\end{aligned}` with explicit `\\` breaks. In `11-hopfield.md`, the outer-product equation uses `\quad`/`\qquad` on a single line — do **not** wrap it across lines with bare newlines, or Leanpub PDF generation will fail with `! Undefined control sequence.`.
