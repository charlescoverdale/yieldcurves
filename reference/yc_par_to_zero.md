# Convert Par Rates to Zero Rates

Bootstrap zero (spot) rates from par (coupon) rates. Each par instrument
is a bond issued today at par, paying coupons every `1 / frequency`
years counting back from its maturity: when the maturity is not a whole
number of coupon periods the first coupon accrues only over the short
first period, and an instrument of one period or less pays a single
coupon of `par_rate * maturity` with its principal (money-market
convention). Zero rates are compounded `frequency` times a year and
interpolated linearly between maturities (flat before the first), with
each zero rate solved so that its par instrument prices exactly at par.

## Usage

``` r
yc_par_to_zero(maturities, par_rates, frequency = 1)
```

## Arguments

- maturities:

  Numeric vector of distinct maturities in years.

- par_rates:

  Numeric vector of par rates as decimals.

- frequency:

  Integer. Coupon frequency per year: 1 for annual (default) or 2 for
  semi-annual. Also the compounding frequency of the zero rates: say so
  when you make a curve from them, as the example does, or functions
  that expect continuous compounding will misread them.

## Value

A data frame with columns `maturity` and `zero_rate`.

## Details

`yc_par_to_zero()` and
[`yc_zero_to_par()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_zero_to_par.md)
use the same instruments and interpolation, so each inverts the other.

## Examples

``` r
maturities <- c(1, 2, 3, 5, 10)
par_rates <- c(0.040, 0.042, 0.043, 0.044, 0.045)
zeros <- yc_par_to_zero(maturities, par_rates)
zeros
#>   maturity  zero_rate
#> 1        1 0.04000000
#> 2        2 0.04204208
#> 3        3 0.04307249
#> 4        5 0.04411779
#> 5       10 0.04520334

# The zero rates are compounded once a year: tell the curve
curve <- yc_curve(zeros$maturity, zeros$zero_rate, compounding = "annual")
yc_discount(curve)
#>   maturity discount_factor
#> 1        1       0.9615385
#> 2        2       0.9209361
#> 3        3       0.8811636
#> 4        5       0.8058469
#> 5       10       0.6426760

# Semi-annual coupons, starting with a 3-month bill
yc_par_to_zero(c(0.25, 0.5, 1, 2), c(0.04, 0.041, 0.042, 0.043),
               frequency = 2)
#>   maturity  zero_rate
#> 1     0.25 0.04020000
#> 2     0.50 0.04100000
#> 3     1.00 0.04201051
#> 4     2.00 0.04302984
```
