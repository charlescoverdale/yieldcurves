# Carry and Roll-Down Analysis

Decompose the return from holding a zero-coupon bond over a horizon, if
the curve does not move, into carry (yield income minus funding cost)
and roll-down (the gain as the bond slides down the curve).

## Usage

``` r
yc_carry(curve, maturities = NULL, horizon = 1/12, funding_rate = NULL)
```

## Arguments

- curve:

  A `yc_curve` object.

- maturities:

  Numeric vector of bond maturities to analyse, each greater than
  `horizon`. If NULL, uses the curve's own maturities that exceed
  `horizon`.

- horizon:

  Numeric. Holding period in years. Default is `1/12` (one month).

- funding_rate:

  Optional numeric. Annualised funding rate for the holding period, as a
  decimal, with the same compounding as the curve. If NULL, uses the
  curve's rate at `horizon` (the term rate for the holding period). If
  the curve starts later than that, an observed or spline curve gives
  its shortest rate and a fitted model is extrapolated, with a warning
  when the curve starts more than three months after `horizon`.

## Value

A data frame with columns `maturity`, `carry`, `rolldown`, and `total`
(carry plus roll-down).

## Details

The curve's rates are zero rates. They are read as continuously
compounded unless the curve states another compounding (see
[`yc_curve()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_curve.md)),
in which case they are converted first. For a bond with maturity \\m\\
held for horizon \\h\\, the log return in excess of funding splits
exactly into \$\$\text{carry} = (r(m) - f) h, \quad \text{rolldown} =
(r(m) - r(m - h)) (m - h)\$\$ where \\f\\ is the funding rate. Both are
returns over the horizon (not annualised), as decimals.

## Examples

``` r
maturities <- c(0.25, 1, 2, 5, 10, 30)
rates <- c(0.050, 0.048, 0.045, 0.042, 0.040, 0.043)
fit <- yc_nelson_siegel(maturities, rates)
yc_carry(fit)
#> ℹ The curve does not say how its rates are compounded. Reading them as
#>   continuously compounded.
#> ℹ Set `compounding` in `yc_curve()`: the functions have different defaults.
#> This message is displayed once per session.
#>   maturity         carry      rolldown         total
#> 1     0.25 -4.576523e-05 -4.524957e-05 -0.0000910148
#> 2     1.00 -2.277924e-04 -2.025891e-04 -0.0004303816
#> 3     2.00 -4.181192e-04 -3.188903e-04 -0.0007370095
#> 4     5.00 -7.404038e-04 -3.141425e-04 -0.0010545463
#> 5    10.00 -8.632853e-04 -2.465197e-06 -0.0008657505
#> 6    30.00 -6.275940e-04  2.738100e-04 -0.0003537840
```
