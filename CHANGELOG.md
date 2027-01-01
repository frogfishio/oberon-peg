# Changelog

## 1.0.0

The first version.

- Grammars as text (PEG), checked before use: each mistake with its line, its column and what to do.
- `Parse` reads a whole text into a tree. The tree is a plain value, and nothing has to be closed.
- `Read` runs one procedure for each rule, after the whole text has matched. Kept parts come as text, whole number or REAL, and a procedure
  can refuse the text at the place of a part.
- A limit on the work and on the depth, so that no text and no grammar makes a parse run without end.
