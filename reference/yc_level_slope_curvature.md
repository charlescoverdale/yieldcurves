# Extract Level, Slope, and Curvature Factors

For Nelson-Siegel and Svensson curves, returns the model parameters that
carry these names. For other curves, computes simple measures from the
rates.

## Usage

``` r
yc_level_slope_curvature(curve)
```

## Arguments

- curve:

  A `yc_curve` object.

## Value

A named list with `level`, `slope` and `curvature`: \\\beta_0\\,
\\\beta_1\\ and \\\beta_2\\ for Nelson-Siegel and Svensson curves, and
the measures above for others. `curvature` is NA for an observed curve
with fewer than three maturities.

## Details

`slope` is positive when the curve slopes down (short rate above long),
as in the Nelson-Siegel model. That is the opposite of the spreads in
[`yc_slope()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_slope.md)
and of a slope component from
[`yc_pca()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_pca.md).

## Nelson-Siegel and Svensson curves

`level` is \\\beta_0\\, the rate the formula tends to at infinite
maturity. It describes the curve only if the data pin it down, which
maturities out to 30 years often do not. A warning says when `level` is
more than one percentage point outside the range of the rates that were
fitted.

For Svensson curves this is the usual case, so do not read these numbers
as the level, slope and curvature of the curve. Fitted to the 415
month-end US Treasury curves from September 1981 to December 2026 for
which all ten yields were published, \\\beta_0\\ is negative in 52
percent of months. \\\beta_1\\ moves against it, and \\\beta_2\\ can
change sign from one day to the next because the fit does not order the
two humps. The fitted rates are not affected. Gurkaynak, Sack and Wright
(2006) make the same point about the Svensson curves they estimate: the
data do not pin down the rate at infinite maturity, and that does not
matter for the fit within the data.

Nelson-Siegel parameters are steadier, but check that `tau` is not close
to its limit of 30 years. To follow a curve over time with any method,
use
[`yc_slope()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_slope.md)
and a long rate from
[`yc_predict()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_predict.md).

## Other curves

`level` is the mean of the listed rates, `slope` the first minus the
last, and `curvature` twice the middle rate in the list minus the first
and the last. They depend on which maturities are listed, so compare
only curves with the same ones.

## References

Gurkaynak, R.S., Sack, B. and Wright, J.H. (2006). The U.S. Treasury
Yield Curve: 1961 to the Present. *Finance and Economics Discussion
Series*, 2006-28. Board of Governors of the Federal Reserve System.
<https://www.federalreserve.gov/pubs/feds/2006/200628/200628abs.html>

## Examples

``` r
maturities <- c(0.25, 0.5, 1, 2, 5, 10, 30)
rates <- c(0.052, 0.050, 0.048, 0.045, 0.042, 0.040, 0.043)
fit <- yc_nelson_siegel(maturities, rates)
yc_level_slope_curvature(fit)
#> $level
#> [1] 0.04480942
#> 
#> $slope
#> [1] 0.007851685
#> 
#> $curvature
#> [1] -0.02562109
#> 
```
