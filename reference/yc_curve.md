# Create a Yield Curve Object

Construct a `yc_curve` object from observed maturity-rate pairs. This is
the core data structure used throughout the package.

## Usage

``` r
yc_curve(
  maturities,
  rates,
  type = c("zero", "par", "forward"),
  date = NULL,
  compounding = NULL
)
```

## Arguments

- maturities:

  Numeric vector of distinct maturities in years (e.g., 0.25 for 3
  months, 2 for 2 years).

- rates:

  Numeric vector of yields as decimals (e.g., 0.05 for 5 percent). Must
  be the same length as `maturities`.

- type:

  Character. The type of rate: `"zero"` (default), `"par"`, or
  `"forward"`.

- date:

  Optional Date for the curve observation.

- compounding:

  How the rates are compounded: `"continuous"`, `"annual"`, or
  `"semi_annual"`. Default is `NULL`, not stated: see the section on
  compounding.

## Value

A `yc_curve` object (S3 class) with components:

- maturities:

  Numeric vector of maturities in years.

- rates:

  Numeric vector of rates as decimals.

- type:

  Character string indicating rate type.

- method:

  Character string indicating fitting method.

- params:

  List of model parameters (empty for observed curves).

- fitted:

  Numeric vector of fitted rates (NULL for observed curves).

- residuals:

  Numeric vector of residuals (NULL for observed curves).

- date:

  Date of the curve observation.

- n_obs:

  Integer count of maturity points.

- compounding:

  How the rates are compounded, or NULL if not stated.

## Details

Rates on an observed curve are read between maturities by linear
interpolation and held flat beyond the shortest and longest maturity
(see
[`yc_predict()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_predict.md)).
Functions that discount (for example
[`yc_discount()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_discount.md),
[`yc_forward()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_forward.md)
and
[`yc_carry()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_carry.md))
treat the rates as zero rates, so `type` should be `"zero"` for those.

## Compounding

The same bond has a different yield under each compounding convention: 5
percent compounded once a year is 4.94 percent twice a year and 4.88
percent continuously. Say which one the rates use with `compounding` and
every function reads them that way.
[`yc_par_to_zero()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_par_to_zero.md)
returns rates compounded `frequency` times a year; the euro area curve
of the ECB and the US zero-coupon curve of the Federal Reserve Board are
continuously compounded.

If `compounding` is not stated, each function uses its own default and
says so once per session. The defaults differ:

- [`yc_discount()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_discount.md),
  [`yc_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_duration.md),
  [`yc_forward()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_forward.md),
  [`yc_carry()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_carry.md)
  and `yc_interpolate(method = "log_linear")`: continuous.

- [`yc_zspread()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_zspread.md)
  and
  [`yc_key_rate_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_key_rate_duration.md):
  annual.

## Examples

``` r
# US Treasury yields (2Y, 5Y, 10Y, 30Y)
maturities <- c(2, 5, 10, 30)
rates <- c(0.045, 0.042, 0.040, 0.043)
curve <- yc_curve(maturities, rates)
curve
#> 
#> ── Yield Curve (Observed) ──────────────────────────────────────────────────────
#> • Type: "zero"
#> • Maturities: 4 (2Y to 30Y)
#> • Rate range: 4% to 4.5%
#> • Compounding: not stated (see ?yc_curve)

# Say how the rates are compounded, and every function follows
curve <- yc_curve(maturities, rates, compounding = "semi_annual")
yc_discount(curve)
#>   maturity discount_factor
#> 1        2       0.9148433
#> 2        5       0.8123489
#> 3       10       0.6729713
#> 4       30       0.2790601
```
