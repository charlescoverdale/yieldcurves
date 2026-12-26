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

``` r

library(yieldcurves)

# US Treasury yields: maturities in years, rates as decimals (5% = 0.05)
maturities <- c(0.25, 0.5, 1, 2, 5, 10, 30)
rates <- c(0.052, 0.050, 0.048, 0.045, 0.042, 0.040, 0.043)

fit <- yc_nelson_siegel(maturities, rates)
fit
#> -- Yield Curve (Nelson-Siegel) -------------------------------------------------
#> * Type: "zero"
#> * Maturities: 7 (0.25Y to 30Y)
#> * Rate range: 4% to 5.2%
#> * RMSE: 4.6 bps
#> * Parameters: beta0=0.04481, beta1=0.00785, beta2=-0.02562, tau=3.228

plot(fit)
```

## Why yieldcurves?

Government bond yields are published daily at a handful of maturities:
1-month, 3-month, 1-year, 2-year, 5-year, 10-year, 30-year. But most
questions in fixed income require yields at maturities that are not
published, or require derived quantities (forward rates, discount
factors, risk measures) that cannot be read off a table. If you need a
discount factor at 7.5 years, or the implied rate for a 5-year loan
starting in 5 years, you need a fitted model.

The Nelson-Siegel (1987) and Svensson (1994) models are the standard
solution. They fit the entire curve with 4 to 6 parameters that have
economic meaning: level (long-run rate), slope (short rate minus long
rate), and curvature (medium-term humps). Most of the central banks that
report zero-coupon curves to the BIS estimate them with one of these two
models (BIS Papers No 25, 2005). Once you have a fitted curve, you can
extract forward rates, discount factors, carry and roll-down, duration
and convexity, and Z-spreads.

There are two existing R packages in this space. `YieldCurve` (last
updated 2022) fits Nelson-Siegel and Svensson models but requires
xts/zoo objects as input, does not compute duration, convexity,
Z-spreads, or PCA, and has no carry/roll-down analysis. `termstrc` was
more comprehensive (cubic splines, forward rates) but its last release
was in 2013 and it was archived from CRAN in 2018 after check problems
went uncorrected. Neither package covers the full workflow from curve
fitting through to risk measures and portfolio analytics. `yieldcurves`
fills this gap: it works with plain numeric vectors, has no heavy
dependencies, and covers fitting, extraction, risk measures, and
decomposition in one package.

## How does this compare to existing packages?

| Feature                    | yieldcurves | YieldCurve         | termstrc |
|----------------------------|-------------|--------------------|----------|
| Nelson-Siegel fitting      | Yes         | Yes                | Yes      |
| Svensson fitting           | Yes         | Yes                | Yes      |
| Cubic spline               | Yes         | No                 | Yes      |
| Weighted fitting           | Yes         | No                 | No       |
| Forward rates (analytical) | Yes         | No                 | Yes      |
| Discount factors           | Yes         | No                 | Yes      |
| Duration and convexity     | Yes         | No                 | No       |
| Z-spread                   | Yes         | No                 | No       |
| Key rate durations         | Yes         | No                 | No       |
| Par/zero conversions       | Yes         | No                 | Yes      |
| PCA decomposition          | Yes         | No                 | No       |
| Carry and roll-down        | Yes         | No                 | No       |
| Slope measures             | Yes         | No                 | No       |
| Works with plain vectors   | Yes         | No (needs xts/zoo) | No       |
| Last updated               | 2026        | 2022               | 2013     |

## Examples

### Fit a yield curve

The Nelson-Siegel model takes two inputs: maturities (in years) and
rates (as decimals, so 5% = 0.05). It returns a fitted curve you can
query at any maturity.

``` r

library(yieldcurves)

maturities <- c(0.25, 0.5, 1, 2, 3, 5, 7, 10, 20, 30)
rates <- c(0.052, 0.050, 0.048, 0.045, 0.043, 0.042, 0.041,
           0.040, 0.042, 0.043)

fit <- yc_nelson_siegel(maturities, rates)
fit
#> -- Yield Curve (Nelson-Siegel) -------------------------------------------------
#> * Type: "zero"
#> * Maturities: 10 (0.25Y to 30Y)
#> * Rate range: 4% to 5.2%
#> * RMSE: 4.2 bps
#> * Parameters: beta0=0.04428, beta1=0.00852, beta2=-0.02382, tau=2.916

plot(fit)
```

### Extract forward rates and discount factors

Forward rates tell you what the market implies about future interest
rates. Discount factors tell you what a future cash flow is worth today.

``` r

# Forward rates at 1, 5, and 10 years
yc_forward(fit, maturities = c(1, 5, 10))
#>  maturity forward_rate
#>         1   0.04453587
#>         5   0.03846448
#>        10   0.04191206

# Discount factors
yc_discount(fit, maturities = c(1, 5, 10, 30))
#>  maturity discount_factor
#>         1       0.9529055
#>         5       0.8136025
#>        10       0.6653830
#>        30       0.2769468
```

### Compute carry and roll-down

How much do you earn from holding a zero-coupon bond, assuming the curve
does not move? Carry is the yield income minus the funding cost (by
default the curve’s rate for the holding period). Roll-down is the
capital gain as the bond’s remaining maturity shortens and it slides
along the curve. Both are returns over the horizon (one month by
default), not annualised.

``` r

yc_carry(fit, maturities = c(2, 5, 10, 30))
#>  maturity         carry      rolldown         total
#>         2 -0.0005951662 -3.954360e-04 -0.0009906021
#>         5 -0.0009247218 -2.344717e-04 -0.0011591935
#>        10 -0.0009678402  9.582065e-05 -0.0008720196
#>        30 -0.0007963053  1.231871e-04 -0.0006731182
```

The example curve is inverted (the short rate is above the long rate),
so carry is negative at every maturity: the bond yields less than the
cost of funding it. Roll-down is negative at 2 and 5 years, where the
bond rolls towards the higher short end, and slightly positive further
out.

### Compute duration and convexity for a coupon bond

Duration measures how sensitive a bond’s price is to rate changes. A
modified duration of 7.86 means a 1% rate rise causes roughly a 7.86%
price drop.

``` r

# 10-year bond with 5% coupon at 4.5% yield, semi-annual coupons
yc_bond_duration(face = 100, coupon_rate = 0.05, maturity = 10,
                 yield = 0.045, frequency = 2)
#> $macaulay_duration
#> [1] 8.035564
#> 
#> $modified_duration
#> [1] 7.858742
#> 
#> $convexity
#> [1] 74.55061
#> 
#> $price
#> [1] 103.9909
```

### Compute the Z-spread on a bond

The Z-spread is the constant spread over the benchmark zero curve that
reprices a bond to its market price. A positive Z-spread means the bond
yields more than the benchmark.

``` r

# Benchmark zero curve
curve <- yc_curve(c(0.5, 1, 2, 5, 10), c(0.03, 0.035, 0.04, 0.042, 0.045))

# Bond trading below par
result <- yc_zspread(price = 95, coupon_rate = 0.04, maturity = 5,
                     curve = curve, frequency = 2)
result$zspread
#> [1] 0.01029722
```

### Decompose yield curve movements with PCA

Principal component analysis decomposes a time series of yield curves
into orthogonal factors. Litterman and Scheinkman (1991) found that
three factors (level, steepness and curvature) account for most of the
variation in bond returns.

``` r

# Simulate a time series of yield curves (200 days, 5 tenors)
set.seed(42)
n_days <- 200
tenors <- c(1, 2, 5, 10, 30)
base <- c(0.045, 0.043, 0.042, 0.040, 0.043)
# Random-walk level, slope and curvature factors, with Nelson-Siegel
# loadings (tau = 2) for slope and curvature
slope_load <- (1 - exp(-tenors / 2)) / (tenors / 2)
curve_load <- slope_load - exp(-tenors / 2)
level <- cumsum(rnorm(n_days, 0, 0.0010))
slope <- cumsum(rnorm(n_days, 0, 0.0015))
curv  <- cumsum(rnorm(n_days, 0, 0.0015))
curves <- matrix(NA, n_days, length(tenors))
for (i in seq_len(n_days)) {
  curves[i, ] <- base + level[i] + slope[i] * slope_load + curv[i] * curve_load
}
colnames(curves) <- paste0(tenors, "Y")

pca <- yc_pca(curves)
pca
#> -- Yield Curve PCA -------------------------------------------------------------
#> * Components: 3
#> * Tenors: 5 (1Y, 2Y, 5Y, 10Y, 30Y)
#> * PC1 (Level): 97.7% variance
#> * PC2 (Slope): 1.8% variance
#> * PC3 (Curvature): 0.4% variance
#> * Cumulative: 100%

plot(pca)
```

## Key terms

- **Zero rates** (spot rates): yields on zero-coupon bonds. These are
  the building blocks of the yield curve.
- **Par rates**: the coupon rate at which a bond prices at par (100).
  This is what the news means by “the 10-year yield.”
- **Forward rates**: rates implied by the curve for a future period. The
  “5y5y forward” is the rate the market implies for a 5-year loan
  starting in 5 years.
- **Basis points (bps)**: 1 bp = 0.01%. All rates in this package are
  decimals: 5% = `0.05`, 50 bps = `0.005`.

## What data do I need?

You supply two numeric vectors: **maturities** (in years) and **rates**
(as decimals, so 5% = 0.05). You can type them in directly or pull them
from a data source.

### Option 1: Type rates in directly

``` r

library(yieldcurves)

maturities <- c(0.25, 0.5, 1, 2, 3, 5, 7, 10, 20, 30)
rates <- c(0.052, 0.050, 0.048, 0.045, 0.043, 0.042, 0.041,
           0.040, 0.042, 0.043)

fit <- yc_nelson_siegel(maturities, rates)
plot(fit)
```

### Option 2: Pull US Treasury yields from FRED

``` r

# 1. Install the fred package (one time)
install.packages("fred")

# 2. Get a free API key from https://fred.stlouisfed.org/docs/api/api_key.html
fred::fred_set_key("your_api_key_here")

# 3. Download Treasury constant maturity rates, one column per series
library(fred)
ids <- c("DGS1", "DGS2", "DGS5", "DGS10", "DGS30")
treasury <- fred_series(ids, format = "wide")

# 4. Extract the most recent day with every maturity
latest <- tail(na.omit(treasury), 1)
maturities <- c(1, 2, 5, 10, 30)
par_rates <- unlist(latest[, ids]) / 100  # FRED reports percent, convert to decimal

# 5. These are par yields with semi-annual coupons: convert them to zero rates
library(yieldcurves)
zeros <- yc_par_to_zero(maturities, par_rates, frequency = 2)

# 6. Fit a yield curve
fit <- yc_nelson_siegel(zeros$maturity, zeros$zero_rate)
plot(fit)
```

### Where to find yield data

| Country | Source | R package | Series / function |
|----|----|----|----|
| US | US Treasury / FRED | [fred](https://cran.r-project.org/package=fred) | DGS1MO, DGS3MO, DGS1, DGS2, DGS5, DGS10, DGS30 |
| UK | Bank of England | [boe](https://cran.r-project.org/package=boe) | `boe_yield_curve()` |
| Euro area | European Central Bank | [readecb](https://cran.r-project.org/package=readecb) | `ecb_yield_curve()` |
| Japan | Ministry of Finance | Download CSV | mof.go.jp |
| Australia | RBA | Download CSV | rba.gov.au |
| Canada | Bank of Canada | Download CSV | bankofcanada.ca |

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
| [`yc_par_to_zero()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_par_to_zero.md) | Convert par rates to zero rates via bootstrap stripping |
| [`yc_zero_to_par()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_zero_to_par.md) | Convert zero rates to par rates (the exact inverse) |

### Risk measures

| Function | Description |
|----|----|
| [`yc_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_duration.md) | Macaulay/modified duration and convexity for zero-coupon bonds |
| [`yc_bond_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_bond_duration.md) | Duration and convexity for coupon-bearing bonds |
| [`yc_zspread()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_zspread.md) | Z-spread (zero-volatility spread) computation |
| [`yc_key_rate_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_key_rate_duration.md) | Key rate durations with triangular bump profiles |

### Analysis and decomposition

| Function | Description |
|----|----|
| [`yc_carry()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_carry.md) | Carry and roll-down decomposition |
| [`yc_pca()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_pca.md) | Principal component analysis of yield curve time series |
| [`yc_slope()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_slope.md) | Spread measures (2s10s, 2s30s, butterfly, etc.) |
| [`yc_level_slope_curvature()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_level_slope_curvature.md) | Level, slope, and curvature factor extraction |

All `yc_curve` and `yc_pca` objects have
[`print()`](https://rdrr.io/r/base/print.html),
[`summary()`](https://rdrr.io/r/base/summary.html), and
[`plot()`](https://rdrr.io/r/graphics/plot.default.html) methods.

## Academic references

- Nelson, C.R. and Siegel, A.F. (1987). Parsimonious Modeling of Yield
  Curves. *The Journal of Business*, 60(4), 473-489.
  [doi:10.1086/296409](https://doi.org/10.1086/296409)
- Svensson, L.E.O. (1994). Estimating and Interpreting Forward Interest
  Rates: Sweden 1992-1994. *NBER Working Paper*, 4871.
  [doi:10.3386/w4871](https://doi.org/10.3386/w4871)
- Litterman, R. and Scheinkman, J. (1991). Common Factors Affecting Bond
  Returns. *The Journal of Fixed Income*, 1(1), 54-61.
  [doi:10.3905/jfi.1991.692347](https://doi.org/10.3905/jfi.1991.692347)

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
