# Coupon Bond Duration and Convexity

Compute Macaulay duration, modified duration, and convexity for a
coupon-bearing bond, or for a zero-coupon bond with `coupon_rate = 0`.

## Usage

``` r
yc_bond_duration(
  face = 100,
  coupon_rate,
  maturity,
  yield,
  frequency = 2,
  compounding = c("semi_annual", "annual", "continuous")
)
```

## Arguments

- face:

  Numeric. Face (par) value of the bond. Default is 100.

- coupon_rate:

  Numeric. Annual coupon rate as a decimal (e.g., 0.05 for 5 percent).

- maturity:

  Numeric. Time to maturity in years. Need not be a whole number of
  coupon periods.

- yield:

  Numeric. Yield to maturity as a decimal.

- frequency:

  Integer. Coupon frequency per year: 1 for annual or 2 for semi-annual
  (default). Sets the cash-flow schedule.

- compounding:

  Character. Compounding convention of `yield`: `"semi_annual"`
  (default), `"annual"`, or `"continuous"`. Sets how cash flows are
  discounted, independently of `frequency`: for a bond with annual
  coupons and an annual yield, set both.

## Value

A list with components `macaulay_duration`, `modified_duration`,
`convexity`, and `price` (dirty price).

## Details

Coupons are paid every `1 / frequency` years, counting back from
`maturity`. When `maturity` is not a whole number of coupon periods the
first remaining coupon falls less than one period away (for example, a
0.75-year bond with semi-annual coupons pays at 0.25 and 0.75 years).
Each cash flow is discounted at its exact time, so `price` is the dirty
(full) price: no accrued interest is deducted.

## Examples

``` r
# 2-year 5% bond at 4% yield, semi-annual coupons
yc_bond_duration(face = 100, coupon_rate = 0.05, maturity = 2,
                 yield = 0.04, frequency = 2)
#> $macaulay_duration
#> [1] 1.928783
#> 
#> $modified_duration
#> [1] 1.890964
#> 
#> $convexity
#> [1] 4.578047
#> 
#> $price
#> [1] 101.9039
#> 

# Partway through a coupon period: 0.75 years left
yc_bond_duration(face = 100, coupon_rate = 0.06, maturity = 0.75,
                 yield = 0.04)
#> $macaulay_duration
#> [1] 0.7355742
#> 
#> $modified_duration
#> [1] 0.7211512
#> 
#> $convexity
#> [1] 0.8802973
#> 
#> $price
#> [1] 102.9559
#> 
```
