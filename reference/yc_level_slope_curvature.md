# Extract Level, Slope, and Curvature Factors

For Nelson-Siegel or Svensson curves, extracts the estimated factors
directly from the model parameters. For other curves, computes empirical
measures.

## Usage

``` r
yc_level_slope_curvature(curve)
```

## Arguments

- curve:

  A `yc_curve` object.

## Value

A named list with:

- level:

  Long-run level (beta0 for NS/Svensson, or mean rate).

- slope:

  Slope factor (beta1 for NS/Svensson, or short - long rate).

- curvature:

  Curvature factor (beta2 for NS/Svensson, or 2\*mid - short - long
  rate).

## Details

For Svensson curves, `curvature` is `beta2`, the loading on the hump at
`tau1`, and the fit does not order `tau1` and `tau2`. On nearly
identical curves the best fit can put `tau1` on the short hump one day
and on the long hump the next, and `curvature` then changes sign
although the curve has hardly moved. The labels cannot be swapped
afterwards, because `tau1` also sets the decay of the slope term. To
follow curvature over time, use `butterfly_2s5s10s` from
[`yc_slope()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_slope.md),
or Nelson-Siegel curves, which have one hump.

## Examples

``` r
maturities <- c(0.25, 0.5, 1, 2, 5, 10, 30)
rates <- c(0.052, 0.050, 0.048, 0.045, 0.042, 0.040, 0.043)
fit <- yc_nelson_siegel(maturities, rates)
yc_level_slope_curvature(fit)
#> $level
#> [1] 0.04480943
#> 
#> $slope
#> [1] 0.007851684
#> 
#> $curvature
#> [1] -0.02562109
#> 
```
