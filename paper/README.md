# Paper and slides

- `rj_submit/yieldcurves.Rmd` is the current paper, and `slides/slides.qmd` the
  current slides.
- `get_data.R` downloads the data. `fed_check.R` fits every tenth day of the Federal
  Reserve Board's file and writes `data/fed_check.csv`. `make_figures.R` draws the
  figures and saves every number that the paper and the slides quote; it also checks
  the statements they make in words.
- Both describe version 0.1.1.9000, the development version. Version 0.1.1 on
  CRAN gives other results in places.
- `rj/` is a draft from April 2026, kept for the record. Its numbers and its
  descriptions of other papers predate the corrections of December 2026, so
  do not quote it.
