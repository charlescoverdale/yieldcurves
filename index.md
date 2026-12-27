# yieldcurves

**An R package for working with yield curves: fit smooth curves to bond
yields, extract forward rates and discount factors, compute duration and
convexity, and decompose curve movements.**

## Installation

``` r

install.packages("yieldcurves")

# Or install the development version from GitHub
# install.packages("devtools")
devtools::install_github("charlescoverdale/yieldcurves")
```

## A first curve

US Treasury yields on 18 December 2026, from the Federal Reserve’s H.15
release. These are par yields: the coupon at which a bond of that
maturity is worth its face value. The first step is to turn them into
zero rates.

``` r

library(yieldcurves)

# Maturities in years, rates as decimals (4.42% = 0.0442)
maturities <- c(0.25, 0.5, 1, 2, 3, 5, 7, 10, 20, 30)
par_yields <- c(4.42, 4.61, 4.74, 4.81, 4.82, 4.82, 4.88, 4.98, 5.41, 5.37) / 100

# Treasury yields assume two coupons a year, and so do the zero rates
zeros <- yc_par_to_zero(maturities, par_yields, frequency = 2)

fit <- yc_svensson(zeros$maturity, zeros$zero_rate,
                   date = as.Date("2026-12-18"), compounding = "semi_annual")
fit
#> 
#> -- Yield Curve (Svensson) ------------------------------------------------------
#> * Type: "zero"
#> * Maturities: 10 (0.25Y to 30Y)
#> * Rate range: 4.44% to 5.61%
#> * Compounding: "semi_annual"
#> * Date: 2026-12-18
#> * RMSE: 2.4 bps
#> * Parameters: beta0=-0.02757, beta1=0.07107, beta2=0.06269, beta3=0.24582,
#>   tau1=2.008, tau2=15.749

plot(fit)
```

![](reference/figures/README-first-1.png)

The Federal Reserve Board’s staff estimate their own [zero-coupon
curve](https://www.federalreserve.gov/data/nominal-yield-curve.htm) from
the prices of individual Treasury notes and bonds (Gurkaynak, Sack and
Wright, 2006). For that day it gives a 10-year zero rate of 5.02%,
continuously compounded. This fit, from ten published yields, gives
4.97% on the same basis.

## Why yieldcurves?

Government bond yields are published daily at a handful of maturities.
Most questions in fixed income need a rate at a maturity in between, or
something that cannot be read off a table: a forward rate, a discount
factor, a duration. For those you need a curve.

The Nelson-Siegel (1987) and Svensson (1994) models describe the whole
curve with four and six parameters. Most of the central banks described
in a BIS survey of zero-coupon curves used one of the two (BIS, 2005).

Several other R packages cover part of this. `YieldCurve` (last updated
in 2022) and `fBonds` (2017) fit Nelson-Siegel and Svensson curves.
`fixedincome` adds interpolation, forward rates and day counts.
`jrvFinance` prices bonds and computes their durations. `ycevo`
estimates curves from bond prices without a formula. `termstrc`
estimated curves from bond prices too, and was archived from CRAN in
2018. None of them computes Z-spreads, key rate durations, carry and
roll-down, or principal components. `yieldcurves` puts these in one
package that takes plain numeric vectors and needs only `cli` beyond
base R.

## Say how your rates are compounded

The same bond has a different yield under each convention: 5% compounded
once a year is 4.94% twice a year and 4.88% continuously. Mixing them
gives wrong prices without any error. Say which one your rates use when
you create or fit a curve, as above, and every function reads them that
way:

``` r

yc_discount(fit, maturities = c(1, 5, 10, 30))
#>   maturity discount_factor
#> 1        1       0.9544497
#> 2        5       0.7882490
#> 3       10       0.6080879
#> 4       30       0.1985025
```

| Source | `compounding` |
|----|----|
| [`yc_par_to_zero()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_par_to_zero.md) | `"annual"` or `"semi_annual"`, the `frequency` you gave it |
| Bank of England zero-coupon curves | `"continuous"` |
| ECB euro area curve | `"continuous"` |
| Federal Reserve Board zero-coupon curve | `"continuous"` |

A curve that does not say is read with each function’s own default: see
[`?yc_curve`](https://charlescoverdale.github.io/yieldcurves/reference/yc_curve.md).

## Examples

### Forward rates

What the curve implies for a five-year loan starting in five years (the
“5y5y” forward rate), and for one year starting in 1, 5 and 9 years:

``` r

yc_forward(fit, maturities = 5, horizon = 5)
#>   maturity forward_rate
#> 1        5   0.05257815

yc_forward(fit, maturities = c(1, 5, 9), horizon = 1)
#>   maturity forward_rate
#> 1        1   0.04946043
#> 2        5   0.04868655
#> 3        9   0.05678630
```

### Carry and roll-down

What a zero-coupon bond earns over three months if the curve does not
move, in excess of the cost of funding it. Carry is the yield minus the
funding rate (by default the curve’s own rate for the holding period).
Roll-down is the gain as the bond gets shorter and slides along the
curve. Both are returns over the period, not annualised.

``` r

yc_carry(fit, maturities = c(2, 5, 10, 30), horizon = 0.25)
#>   maturity        carry      rolldown         total
#> 1        2 0.0008640728  2.522932e-04  0.0011163660
#> 2        5 0.0008262518 -4.887491e-05  0.0007773769
#> 3       10 0.0013650845  1.748102e-03  0.0031131865
#> 4       30 0.0024038000 -2.979633e-03 -0.0005758335
```

### Duration and convexity of a coupon bond

``` r

# 10-year bond with a 5% coupon at a yield of 4.5%, two coupons a year
bond <- yc_bond_duration(coupon_rate = 0.05, maturity = 10, yield = 0.045)
str(bond)
#> List of 4
#>  $ macaulay_duration: num 8.04
#>  $ modified_duration: num 7.86
#>  $ convexity        : num 74.6
#>  $ price            : num 104
```

If the yield rises by one percentage point, the price falls by about
7.86%. Convexity makes the fall a little smaller.

### Z-spread

The constant spread over the zero curve that reprices a bond to its
market price. The price is the dirty price: the quoted clean price plus
accrued interest.

``` r

yc_zspread(price = 95, coupon_rate = 0.04, maturity = 5, curve = fit)$zspread
#> [1] 0.003309386
```

### Key rate durations

Which part of the curve a bond is exposed to. They add up to the bond’s
duration for a parallel shift.

``` r

yc_key_rate_duration(coupon_rate = 0.05, maturity = 10, curve = fit)
#>   tenor key_rate_duration
#> 1     1        0.05231487
#> 2     2        0.22665548
#> 3     5        0.82653985
#> 4    10        6.67866936
#> 5    30        0.00000000
```

### Principal components

Litterman and Scheinkman (1991) found that three factors (level,
steepness and curvature) account for most of the variation in bond
returns.
[`yc_pca()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_pca.md)
finds the components of a series of curves. This one is simulated:

``` r

set.seed(42)
tenors <- c(1, 2, 5, 10, 30)
# Daily changes in level, slope and curvature, with Nelson-Siegel loadings
slope_load <- (1 - exp(-tenors / 2)) / (tenors / 2)
curve_load <- slope_load - exp(-tenors / 2)
changes <- rnorm(500, 0, 0.0010) %o% rep(1, 5) +
  rnorm(500, 0, 0.0008) %o% slope_load +
  rnorm(500, 0, 0.0008) %o% curve_load
colnames(changes) <- paste0(tenors, "Y")

pca <- yc_pca(changes)
pca
#> 
#> -- Yield Curve PCA -------------------------------------------------------------
#> * Components: 3
#> * Tenors: 5 (1Y, 2Y, 5Y, 10Y, 30Y)
#> * PC1 (level): 96% of variance
#> * PC2 (slope): 3.8% of variance
#> * PC3 (curvature): 0.2% of variance
#> * Cumulative: 100%

plot(pca)
```

![](reference/figures/README-pca-1.png)

With real data, pass the changes in yields, `diff(curves)`, to follow
Litterman and Scheinkman. A component is named only when its loadings
have the shape the name stands for.

## Getting yield data

All of these report per cent, so divide by 100.

| Country | Source | R package | Function |
|----|----|----|----|
| US | Federal Reserve H.15, via FRED | [fred](https://cran.r-project.org/package=fred) | `fred_series()` with `DGS3MO`, `DGS1`, `DGS2`, `DGS5`, `DGS10`, `DGS30` (par yields) |
| UK | Bank of England | [boe](https://cran.r-project.org/package=boe) | `boe_curve()` (zero rates every half year) |
| Euro area | European Central Bank | [readecb](https://cran.r-project.org/package=readecb) | `ecb_yield_curve(tenor = c("1Y", "2Y", "5Y", "10Y", "30Y"))` (zero rates) |

For example, with a free [FRED API
key](https://fred.stlouisfed.org/docs/api/api_key.html) set by
`fred::fred_set_key()`:

``` r

ids <- c("DGS1", "DGS2", "DGS5", "DGS10", "DGS30")
treasury <- fred::fred_series(ids, from = "2026-12-01", format = "wide")

# The last day with every maturity
latest <- tail(na.omit(treasury), 1)
par_yields <- unlist(latest[, ids]) / 100

zeros <- yc_par_to_zero(c(1, 2, 5, 10, 30), par_yields, frequency = 2)
```

``` r

yc_nelson_siegel(zeros$maturity, zeros$zero_rate, date = latest$date,
                 compounding = "semi_annual")
#> 
#> -- Yield Curve (Nelson-Siegel) -------------------------------------------------
#> * Type: "zero"
#> * Maturities: 5 (1Y to 30Y)
#> * Rate range: 4.74% to 5.65%
#> * Compounding: "semi_annual"
#> * Date: 2026-12-22
#> * RMSE: 3 bps
#> * Parameters: beta0=0.07801, beta1=-0.03056, beta2=-0.02024, tau=19.395
```

## Key terms

- **Zero rates** (spot rates): yields on bonds that pay nothing until
  they mature. Discount factors and forward rates come from these.
- **Par rates**: the coupon rate at which a bond is worth its face
  value. Close to what the news means by “the 10-year yield”.
- **Forward rates**: rates implied by the curve for a future period.
- **Basis points (bps)**: 1 bp = 0.01%. All rates in this package are
  decimals: 5% = `0.05`, 50 bps = `0.005`.

## Functions

### Curve construction and fitting

| Function | Description |
|----|----|
| [`yc_curve()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_curve.md) | Create a yield curve object from maturity-rate pairs |
| [`yc_nelson_siegel()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_nelson_siegel.md) | Fit a Nelson-Siegel (1987) model |
| [`yc_svensson()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_svensson.md) | Fit a Svensson (1994) model |
| [`yc_cubic_spline()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_cubic_spline.md) | Fit a cubic spline |
| [`yc_fit()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_fit.md) | Unified fitting interface (dispatches to the above) |

### Evaluation and extraction

| Function | Description |
|----|----|
| [`yc_predict()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_predict.md) | Evaluate a fitted curve at new maturities |
| [`yc_forward()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_forward.md) | Extract instantaneous or forward-forward rates |
| [`yc_discount()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_discount.md) | Compute discount factors (continuous, annual, or semi-annual) |
| [`yc_interpolate()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_interpolate.md) | Interpolate between observed rates (linear, log-linear, or cubic), flat beyond the data |

### Rate conversions

| Function | Description |
|----|----|
| [`yc_par_to_zero()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_par_to_zero.md) | Convert par rates to zero rates (bootstrapping) |
| [`yc_zero_to_par()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_zero_to_par.md) | Convert zero rates to par rates (the exact inverse) |

### Risk measures

| Function | Description |
|----|----|
| [`yc_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_duration.md) | Macaulay/modified duration and convexity for zero-coupon bonds |
| [`yc_bond_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_bond_duration.md) | Duration and convexity for coupon-bearing bonds |
| [`yc_zspread()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_zspread.md) | Z-spread (zero-volatility spread) of a bond from its dirty price |
| [`yc_key_rate_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_key_rate_duration.md) | Key rate durations with triangular bump profiles |

### Analysis and decomposition

| Function | Description |
|----|----|
| [`yc_carry()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_carry.md) | Carry and roll-down decomposition |
| [`yc_pca()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_pca.md) | Principal component analysis of yield curve time series |
| [`yc_slope()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_slope.md) | Spread measures (2s10s, 2s30s, butterfly, etc.) |
| [`yc_level_slope_curvature()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_level_slope_curvature.md) | Nelson-Siegel level, slope, and curvature parameters, or simple measures for an observed curve |

All `yc_curve` and `yc_pca` objects have
[`print()`](https://rdrr.io/r/base/print.html),
[`summary()`](https://rdrr.io/r/base/summary.html), and
[`plot()`](https://rdrr.io/r/graphics/plot.default.html) methods.

## References

- BIS (2005). Zero-coupon yield curves: technical documentation. *BIS
  Papers*, No 25. <https://www.bis.org/publ/bppdf/bispap25.htm>
- Gurkaynak, R.S., Sack, B. and Wright, J.H. (2006). The U.S. Treasury
  Yield Curve: 1961 to the Present. *Finance and Economics Discussion
  Series*, 2006-28.
  <https://www.federalreserve.gov/pubs/feds/2006/200628/200628abs.html>
- Litterman, R. and Scheinkman, J. (1991). Common Factors Affecting Bond
  Returns. *The Journal of Fixed Income*, 1(1), 54-61.
  [doi:10.3905/jfi.1991.692347](https://doi.org/10.3905/jfi.1991.692347)
- Nelson, C.R. and Siegel, A.F. (1987). Parsimonious Modeling of Yield
  Curves. *The Journal of Business*, 60(4), 473-489.
  [doi:10.1086/296409](https://doi.org/10.1086/296409)
- Svensson, L.E.O. (1994). Estimating and Interpreting Forward Interest
  Rates: Sweden 1992-1994. *NBER Working Paper*, 4871.
  [doi:10.3386/w4871](https://doi.org/10.3386/w4871)

## Related packages

| Package | Description |
|----|----|
| [boe](https://github.com/charlescoverdale/boe) | Bank of England data (includes official yield curves) |
| [fred](https://github.com/charlescoverdale/fred) | Federal Reserve Economic Data (includes Treasury rates) |
| [readecb](https://github.com/charlescoverdale/readecb) | European Central Bank data (includes euro area yield curves) |
| [debtkit](https://github.com/charlescoverdale/debtkit) | Debt sustainability analysis and fiscal projections |
| [mpshock](https://github.com/charlescoverdale/mpshock) | Monetary policy shock series (US/UK/AU) |

## Issues

Found a bug or have a feature request? Open an issue at
[github.com/charlescoverdale/yieldcurves/issues](https://github.com/charlescoverdale/yieldcurves/issues).

## Keywords

r, r-package, yield-curve, fixed-income, nelson-siegel, svensson,
term-structure, interest-rates, bond-math, finance, duration, convexity,
z-spread
