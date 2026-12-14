# CRAN submission comments: yieldcurves 0.1.1

## Purpose

This is a correctness release. A full audit, checking every exported
function against independent calculations, found faults that give wrong
results in 0.1.0. Several fixes therefore change results on purpose; all
are documented in NEWS.md and covered by new tests against reference
values (tests/testthat/test-reference-values.R).

Changes that alter results:

* `yc_nelson_siegel()` and `yc_svensson()` stopped well short of the
  least-squares optimum on realistic data (the optimiser's convergence
  test was absolute, and yield-curve sums of squares are around 1e-7).
  They now solve the betas exactly by weighted least squares and search
  only the decay parameters, so fitted parameters change for almost every
  input.
* Log-linear interpolation now uses flat forward rates outside the data,
  and cubic splines are held flat beyond the data, instead of
  extrapolating to implausible rates.
* `yc_par_to_zero()` used a zero rate it had not yet computed when
  bootstrapping, and did not invert `yc_zero_to_par()`. The two now invert
  each other to machine precision, and both handle maturities shorter
  than one coupon period and fractional maturities.
* `yc_bond_duration()`, `yc_zspread()` and `yc_key_rate_duration()`
  mispriced bonds whose maturity is not a whole number of coupon periods
  (reported in GitHub issue #1).
* `yc_key_rate_duration()` now uses flat bumps below the first and beyond
  the last key rate, so key rate durations sum to the parallel-shift
  duration.
* `yc_pca()` loadings and scores now have fixed signs.
* `yc_bond_duration()` now takes the coupon schedule from `frequency` and
  the discounting from `compounding`, as documented.

No functions or arguments are removed. `yc_zspread()` and
`yc_key_rate_duration()` gain a `compounding` argument whose default
keeps the previous behaviour.

## R CMD check results

0 errors | 0 warnings | 2 notes

Checked with `--as-cran` and `--run-donttest`, R 4.5.2 on macOS. Both
notes come from the local machine, not the package:

* checking for future file timestamps: "unable to verify current time"
  (the check could not reach the time server).
* checking HTML version of manual: HTML validation skipped because the
  system HTML Tidy is too old.

CRAN incoming feasibility passed.

## Downstream dependencies

None on CRAN.
