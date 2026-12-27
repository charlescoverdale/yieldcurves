# Interpolate Yield Curve

Interpolate rates at arbitrary maturities from an observed or fitted
yield curve.

## Usage

``` r
yc_interpolate(curve, maturities, method = c("linear", "log_linear", "cubic"))
```

## Arguments

- curve:

  A `yc_curve` object.

- maturities:

  Numeric vector of maturities at which to interpolate.

- method:

  Character. Interpolation method for observed curves: `"linear"`
  (default), `"log_linear"`, or `"cubic"`.

## Value

A data frame with columns `maturity` and `rate`. Rates have the type and
the compounding of the curve.

## Details

For an observed curve the methods are:

- `"linear"`:

  Linear in the rate, held flat beyond the shortest and longest
  maturity.

- `"log_linear"`:

  Linear in the log discount factor \\-r m\\, which gives piecewise-flat
  forward rates. The rates are read as continuously compounded zero
  rates unless the curve states another compounding (see
  [`yc_curve()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_curve.md)).
  The first segment runs from \\m = 0\\ (so rates below the shortest
  maturity equal the first rate) and the last forward rate is held flat
  beyond the longest maturity.

- `"cubic"`:

  Natural cubic spline in the rate, held flat beyond the shortest and
  longest maturity.

For a fitted curve (Nelson-Siegel, Svensson or cubic spline) the fitted
model is evaluated directly and `method` is ignored.

## Examples

``` r
maturities <- c(1, 2, 5, 10, 30)
rates <- c(0.045, 0.043, 0.042, 0.040, 0.043)
curve <- yc_curve(maturities, rates)
yc_interpolate(curve, c(3, 7, 15, 20))
#>   maturity       rate
#> 1        3 0.04266667
#> 2        7 0.04120000
#> 3       15 0.04075000
#> 4       20 0.04150000
```
