# Key Rate Durations

Compute key rate durations by bumping the yield curve at specific
tenors. Each bump is triangular: the full shift is applied at the key
rate tenor and linearly interpolated to zero at adjacent key rate
tenors. The bump for the shortest key rate is flat below that tenor, and
the bump for the longest is flat beyond it, so the key rate durations
sum to the duration for a parallel shift of the whole curve.

## Usage

``` r
yc_key_rate_duration(
  coupon_rate,
  maturity,
  curve,
  key_rates = c(1, 2, 5, 10, 30),
  shift = 1e-04,
  face = 100,
  frequency = 2,
  compounding = c("annual", "semi_annual", "continuous")
)
```

## Arguments

- coupon_rate:

  Numeric. Annual coupon rate as a decimal.

- maturity:

  Numeric. Time to maturity in years. Need not be a whole number of
  coupon periods: coupons fall every `1 / frequency` years counting back
  from `maturity`, so the first remaining coupon may be less than one
  period away.

- curve:

  Either a `yc_curve` of zero rates, evaluated with
  [`yc_predict()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_predict.md)
  at each cash-flow time, or a list/data frame with components
  `maturities` and `rates`, interpolated linearly and held flat beyond
  its ends.

- key_rates:

  Numeric vector of key rate tenors in years. Default is
  `c(1, 2, 5, 10, 30)`.

- shift:

  Numeric. Size of the rate bump in decimal (default 0.0001, i.e. 1
  basis point). The bond is priced with the curve bumped up and bumped
  down by this much.

- face:

  Numeric. Face value. Default is 100.

- frequency:

  Integer. Coupon frequency: 1 (annual) or 2 (semi-annual, default).

- compounding:

  Character. Compounding convention of the curve's zero rates, and of
  the bump: `"annual"` (default), `"semi_annual"`, or `"continuous"`.
  Leave it out when the curve states its own (see
  [`yc_curve()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_curve.md)):
  that one is used, and asking for another is an error.

## Value

A data frame with columns `tenor` and `key_rate_duration`.

## Examples

``` r
curve <- yc_curve(c(1, 2, 5, 10, 30), c(0.03, 0.035, 0.04, 0.042, 0.045))
yc_key_rate_duration(coupon_rate = 0.04, maturity = 10,
                     curve = curve, key_rates = c(1, 2, 5, 10, 30))
#> ℹ The curve does not say how its rates are compounded. Reading them as
#>   compounded once a year.
#> ℹ Set `compounding` in `yc_curve()`: the functions have different defaults.
#> This message is displayed once per session.
#>   tenor key_rate_duration
#> 1     1        0.04267416
#> 2     2        0.18708059
#> 3     5        0.69159923
#> 4    10        7.05910066
#> 5    30        0.00000000
```
