# Fit Svensson Yield Curve

Estimate a Svensson (1994) yield curve model from observed maturity-rate
pairs. Extends Nelson-Siegel by adding a second curvature term with its
own decay parameter, providing greater flexibility for curves with two
humps.

## Usage

``` r
yc_svensson(
  maturities,
  rates,
  tau1_init = 1,
  tau2_init = 5,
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

- tau1_init:

  Numeric. Starting value for the first decay parameter, added to the
  search grid. Default is 1.

- tau2_init:

  Numeric. Starting value for the second decay parameter, added to the
  search grid. Default is 5. The fit searches the whole admissible range
  of both decay parameters (0.01 to 30 years), so the starting values
  rarely matter.

- weights:

  Optional numeric vector of weights for each observation. Must be the
  same length as `maturities`. If NULL (default), all observations are
  equally weighted.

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

A `yc_curve` object with `method = "svensson"` and `params` containing
`beta0`, `beta1`, `beta2`, `beta3`, `tau1`, and `tau2`.

## Details

Parameters minimise the (weighted) sum of squared rate errors, within
the limits below. For given decay parameters the betas are linear and
solved exactly by weighted least squares; the decay parameters are found
by a dense grid search over 0.01 to 30 years followed by Nelder-Mead
refinement. Decay parameters at which the factor loadings are nearly
collinear (condition number above 1,000: \\\tau_1\\ close to \\\tau_2\\,
or a decay parameter far below the shortest maturity) are excluded,
since there the betas explode in offsetting pairs. That limit often
binds on US Treasury curves. On the days tested it cost up to 1.5 basis
points of root mean squared error.
[`print()`](https://rdrr.io/r/base/print.html) says when it binds.

Large offsetting betas can still occur below the limit, so do not read
them as the level, slope and curvature of the curve. Fitted to the 415
month-end US Treasury curves from September 1981 to December 2026 for
which all ten yields were published, \\\beta_0\\, the rate the formula
tends to at infinite maturity, is negative in 52 percent of months. The
fitted rates are not affected. To follow a curve over time use
[`yc_slope()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_slope.md)
and a long rate from
[`yc_predict()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_predict.md).

The fit does not require \\\tau_1 \< \tau_2\\. The model is not
symmetric in the two humps, because \\\tau_1\\ also sets the decay of
the slope term, so both orders are searched and the closer fit is
returned. Look at `tau1` and `tau2` before comparing `beta2` or `beta3`
between curves.

## References

Svensson, L.E.O. (1994). Estimating and Interpreting Forward Interest
Rates: Sweden 1992–1994. *NBER Working Paper*, 4871.
[doi:10.3386/w4871](https://doi.org/10.3386/w4871)

## Examples

``` r
maturities <- c(0.25, 0.5, 1, 2, 3, 5, 7, 10, 20, 30)
rates <- c(0.052, 0.050, 0.048, 0.045, 0.043, 0.042, 0.041,
           0.040, 0.042, 0.043)
fit <- yc_svensson(maturities, rates)
fit
#> 
#> ── Yield Curve (Svensson) ──────────────────────────────────────────────────────
#> • Type: "zero"
#> • Maturities: 10 (0.25Y to 30Y)
#> • Rate range: 4% to 5.2%
#> • Compounding: not stated (see ?yc_curve)
#> • RMSE: 2.6 bps
#> • Parameters: beta0=0.04679, beta1=0.00723, beta2=-0.02804, beta3=-0.01133,
#>   tau1=4.848, tau2=0.98
```
