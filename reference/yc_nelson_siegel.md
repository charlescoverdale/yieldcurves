# Fit Nelson-Siegel Yield Curve

Estimate a Nelson-Siegel (1987) yield curve model from observed
maturity-rate pairs. The model decomposes the yield curve into three
factors: level, slope, and curvature.

## Usage

``` r
yc_nelson_siegel(
  maturities,
  rates,
  tau_init = 1,
  weights = NULL,
  type = c("zero", "par", "forward"),
  date = NULL,
  compounding = NULL
)
```

## Arguments

- maturities:

  Numeric vector of maturities in years.

- rates:

  Numeric vector of observed yields as decimals.

- tau_init:

  Numeric. Starting value for the decay parameter tau, added to the
  search grid. Default is 1. The fit searches the whole admissible range
  of tau (0.01 to 30 years), so this rarely matters.

- weights:

  Optional numeric vector of weights for each observation. Must be the
  same length as `maturities`. Useful for emphasising liquid tenors. If
  NULL (default), all observations are equally weighted.

- type:

  Character. Rate type: `"zero"` (default), `"par"`, or `"forward"`
  (instantaneous forward rates). The model has one formula for zero
  rates and another, with the same parameters, for forward rates;
  `type = "forward"` fits the second. It has none for par rates: for
  them the zero-rate formula is only a smoothing device, and the
  parameters are not the model's.

- date:

  Optional Date for the curve.

- compounding:

  How the rates are compounded: `"continuous"`, `"annual"`, or
  `"semi_annual"`. Default is `NULL`, not stated. The fit is the same
  either way; the functions that use the curve need it (see
  [`yc_curve()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_curve.md)).

## Value

A `yc_curve` object with `method = "nelson_siegel"` and `params`
containing `beta0`, `beta1`, `beta2`, and `tau`.

## Details

The Nelson-Siegel model is: \$\$r(m) = \beta_0 + \beta_1 \frac{1 -
e^{-m/\tau}}{m/\tau} + \beta_2 \left(\frac{1 - e^{-m/\tau}}{m/\tau} -
e^{-m/\tau}\right)\$\$

Parameters minimise the (weighted) sum of squared rate errors, within
the limits below. For a given \\\tau\\ the betas are linear and solved
exactly by weighted least squares; \\\tau\\ is found by a dense grid
search over 0.01 to 30 years followed by a one-dimensional refinement.
Values of \\\tau\\ at which the factor loadings are nearly collinear
(condition number above 1,000, typically \\\tau\\ far below the shortest
maturity) are excluded, since there the betas explode in offsetting
pairs. On US Treasury curves \\\tau\\ reaches the 30-year limit in about
one month in eight; a longer search would fit better there, usually by
less than one basis point of root mean squared error.
[`print()`](https://rdrr.io/r/base/print.html) says when a limit binds.
Large offsetting betas can still occur below the limits, so do not read
the parameters one by one.

## References

Nelson, C.R. and Siegel, A.F. (1987). Parsimonious Modeling of Yield
Curves. *The Journal of Business*, 60(4), 473–489.
[doi:10.1086/296409](https://doi.org/10.1086/296409)

## Examples

``` r
maturities <- c(0.25, 0.5, 1, 2, 3, 5, 7, 10, 20, 30)
rates <- c(0.052, 0.050, 0.048, 0.045, 0.043, 0.042, 0.041,
           0.040, 0.042, 0.043)
fit <- yc_nelson_siegel(maturities, rates)
fit
#> 
#> ── Yield Curve (Nelson-Siegel) ─────────────────────────────────────────────────
#> • Type: "zero"
#> • Maturities: 10 (0.25Y to 30Y)
#> • Rate range: 4% to 5.2%
#> • Compounding: not stated (see ?yc_curve)
#> • RMSE: 4.2 bps
#> • Parameters: beta0=0.04428, beta1=0.00852, beta2=-0.02382, tau=2.916
```
