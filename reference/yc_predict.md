# Predict Rates from a Fitted Yield Curve

Evaluate a yield curve at new maturities.

## Usage

``` r
yc_predict(curve, maturities)
```

## Arguments

- curve:

  A `yc_curve` object, observed or fitted.

- maturities:

  Numeric vector of maturities at which to predict rates.

## Value

A data frame with columns `maturity` and `rate`. Rates have the type and
the compounding of the curve.

## Details

Between the shortest and longest maturity an observed curve is linear, a
cubic spline is the spline, and a Nelson-Siegel or Svensson curve is the
fitted formula. Beyond them the first two are held flat at the end rate.
Nelson-Siegel and Svensson curves are extrapolated with the formula,
which can move well away from the data within a few years, Svensson
above all: do not rely on a fitted rate beyond the longest maturity used
in the fit. This function warns when it reads a curve past its longest
maturity, and so do those that price or discount with it.

## Examples

``` r
maturities <- c(0.25, 0.5, 1, 2, 5, 10, 30)
rates <- c(0.052, 0.050, 0.048, 0.045, 0.042, 0.040, 0.043)
fit <- yc_nelson_siegel(maturities, rates)
yc_predict(fit, c(3, 7, 15, 20))
#>   maturity       rate
#> 1        3 0.04335346
#> 2        7 0.04048185
#> 3       15 0.04126786
#> 4       20 0.04199949
```
