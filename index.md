# yieldcurves

Fit a yield curve to published interest rates, and read off what you
need: discount factors, forward rates, bond risk, and what moves the
curve.

## What is a million dollars in 25 years worth today?

A pension fund has to pay out USD 1 million in 25 years. How much must
it set aside now, if it invests in US government debt? It sounds like
one line of arithmetic: look up the interest rate, and discount.

The difficulty is the rate. The US Treasury’s yields come out every
working day for a short list of maturities, and a **yield curve** is the
line drawn through them. Between the list and the answer there are three
traps:

- **The maturity you need is missing.** There is a rate for 20 years and
  one for 30, and nothing for 25
- **The rates are for a different kind of bond.** They are *par yields*,
  for bonds that pay a coupon twice a year. A single payment in 25 years
  needs a *zero rate*, for a bond that pays nothing until the end. That
  has to be worked out from the whole curve
- **Rates are quoted in different ways.** 5% compounded once a year is
  the same rate as 4.94% twice a year or 4.88% continuously. Central
  banks and markets do not all use the same one, and nothing warns you
  when you mix them

On 18 December 2026, taking the point halfway between the 20-year and
30-year yields gives USD 264,567. Fitting the curve properly gives USD
250,746. The Federal Reserve Board’s staff publish a curve of their own,
estimated from individual bonds, and it gives USD 250,863. The quick
answer is out by more than 5 per cent.

The match with the staff’s curve is closer than usual on that day. Over
32 year ends since 1985 the typical gap is 1.3 per cent, against 5.0 for
the quick answer.

`yieldcurves` does the steps in between. The curve it fits also answers
the other questions people ask of bond markets: what they expect rates
to be, how much a bond would lose if rates rose, and what has been
driving yields.

## How is this different from what already exists?

``` r

# Without yieldcurves: a yield halfway between two others, used as if it were a zero rate
yield <- approx(maturities, par_yields, xout = 25)$y
1e6 / (1 + yield / 2)^50

# With yieldcurves
zeros <- yc_par_to_zero(maturities, par_yields, frequency = 2)
curve <- yc_svensson(zeros$maturity, zeros$zero_rate, compounding = "semi_annual")
1e6 * yc_discount(curve, 25)$discount_factor
```

Several packages on CRAN cover part of this:

- [YieldCurve](https://CRAN.R-project.org/package=YieldCurve) and
  [fBonds](https://CRAN.R-project.org/package=fBonds) fit the two
  standard curves, Nelson-Siegel and Svensson
- [fixedincome](https://CRAN.R-project.org/package=fixedincome) fits the
  same two curves, and has careful classes for rates, day counts and
  forward rates, and several ways to interpolate
- [jrvFinance](https://CRAN.R-project.org/package=jrvFinance) prices
  bonds between coupon dates and gives their durations
- [ycevo](https://CRAN.R-project.org/package=ycevo) estimates curves
  from the prices of individual bonds, without a formula
- [RQuantLib](https://CRAN.R-project.org/package=RQuantLib) brings in
  the QuantLib library: exact calendars, curves from bond prices or swap
  rates, options, callable and convertible bonds

To price a bond on an exact date, use jrvFinance or RQuantLib.
`yieldcurves` is for analysis from published rates. It covers the whole
route in one place, including four steps that none of these has a
function for: Z-spreads, key rate durations, carry and roll-down, and
principal components. It takes plain numbers, and it needs no package
beyond `cli` and `rlang`. Checked in December 2026.

## Installation

``` r

install.packages("yieldcurves")

# Or install the development version from GitHub
# install.packages("devtools")
devtools::install_github("charlescoverdale/yieldcurves")
```

This page describes the development version. In the version on CRAN a
curve cannot say how its rates are compounded, so the examples below
need the development version: see the [change
log](https://charlescoverdale.github.io/yieldcurves/news/).

## Examples

### 1. What does the curve look like today?

US Treasury yields on 18 December 2026, from the Federal Reserve’s [H.15
release](https://www.federalreserve.gov/releases/h15/):

``` r

library(yieldcurves)

# Maturities in years, rates as decimals (4.42% = 0.0442)
maturities <- c(0.25, 0.5, 1, 2, 3, 5, 7, 10, 20, 30)
par_yields <- c(4.42, 4.61, 4.74, 4.81, 4.82, 4.82, 4.88, 4.98, 5.41, 5.37) / 100

# From yields on bonds with coupons to zero rates. Treasury yields assume two coupons a year
zeros <- yc_par_to_zero(maturities, par_yields, frequency = 2)

curve <- yc_svensson(zeros$maturity, zeros$zero_rate,
                     date = as.Date("2026-12-18"), compounding = "semi_annual")
curve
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

plot(curve)
```

![Zero rates from US Treasury yields on 18 December 2026, with the
fitted Svensson curve. Rates rise from about 4.4 per cent at three
months to 4.8 at two years, stay flat to seven, then rise to a peak of
about 5.6 per cent between 20 and 25 years and fall slightly to
30.](reference/figures/README-first-1.png)

The Svensson formula draws the whole curve with six numbers. The line
misses the ten points by a typical 2.4 basis points (hundredths of a
percentage point). At ten years it gives 4.97 per cent, continuously
compounded, against 5.02 on the [Federal Reserve Board staff’s
curve](https://www.federalreserve.gov/data/nominal-yield-curve.htm).

### 2. What is a future payment worth?

``` r

yc_discount(curve, maturities = c(1, 5, 10, 25))
#>   maturity discount_factor
#> 1        1       0.9544497
#> 2        5       0.7882490
#> 3       10       0.6080879
#> 4       25       0.2507455
```

The last line is the answer to the question at the top: USD 1 paid in 25
years is worth 25.1 cents today.

### 3. What does the market expect rates to be?

The curve holds rates for the future. Borrowing for ten years must cost
about the same as borrowing for five and then for five more, so the two
published rates imply the one in the middle. Here is the rate for one
year starting in 1, 2, 5 and 9 years, and for five years starting in
five, a favourite of central banks known as the “5y5y”:

``` r

yc_forward(curve, maturities = c(1, 2, 5, 9), horizon = 1)
#>   maturity forward_rate
#> 1        1   0.04946043
#> 2        2   0.04865880
#> 3        5   0.04868655
#> 4        9   0.05678630

yc_forward(curve, maturities = 5, horizon = 5)
#>   maturity forward_rate
#> 1        5   0.05257815
```

Read these as what the market charges, not as a pure forecast. They
include a reward for the risk of lending for longer.

### 4. How much could a bond lose?

``` r

# A new ten-year bond, bought at its face value
bond <- yc_bond_duration(coupon_rate = 0.0498, maturity = 10, yield = 0.0498)
bond$modified_duration
#> [1] 7.801949

# Which part of the curve is it exposed to?
yc_key_rate_duration(coupon_rate = 0.0498, maturity = 10, curve = curve)
#>   tenor key_rate_duration
#> 1     1        0.05218742
#> 2     2        0.22610329
#> 3     5        0.82452620
#> 4    10        6.68616248
#> 5    30        0.00000000
```

If its yield rises by one percentage point, the bond loses about 7.8 per
cent of its value. (Pricing it again gives a loss of 7.4: the rule of
thumb slightly overstates large rises.) The second table splits that by
maturity: 86 per cent of the exposure is to the ten-year rate.

For a bond with credit risk,
[`yc_zspread()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_zspread.md)
gives the extra yield it pays over the curve, and
[`yc_carry()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_carry.md)
shows what you earn if the curve stays where it is.

### 5. What moves the curve?

Litterman and Scheinkman (1991) found that three kinds of movement
account for most of what happens to US government bonds: the whole curve
shifts, it gets steeper or flatter, or its middle bends. Fifty years of
data say the same. This takes a free [FRED API
key](https://fred.stlouisfed.org/docs/api/api_key.html) and the
[fred](https://CRAN.R-project.org/package=fred) package:

``` r

ids <- c("DGS1", "DGS2", "DGS3", "DGS5", "DGS7", "DGS10")
yields <- fred::fred_series(ids, from = "1976-06-01", to = "2026-11-30", format = "wide",
                            frequency = "m", aggregation = "eop")
changes <- diff(as.matrix(yields[ids]))
colnames(changes) <- c("1Y", "2Y", "3Y", "5Y", "7Y", "10Y")
```

``` r

pca <- yc_pca(changes)
pca
#> 
#> -- Yield Curve PCA -------------------------------------------------------------
#> * Components: 3
#> * Tenors: 6 (1Y, 2Y, 3Y, 5Y, 7Y, 10Y)
#> * PC1 (level): 93.1% of variance
#> * PC2 (slope): 5.7% of variance
#> * PC3 (curvature): 0.8% of variance
#> * Cumulative: 99.6%

plot(pca, ylim = c(-0.8, 1))
```

![Loadings of the first three principal components of monthly changes in
US Treasury yields since 1976, by maturity. The first is positive and
fairly flat, the second rises from negative to positive with maturity,
and the third is highest in the
middle.](reference/figures/README-pca-1.png)

93 per cent of the variation in monthly changes since 1976 is the whole
curve moving up or down together. That is why one number, duration, goes
a long way in describing the risk of a bond. The share is lower when
very short and very long rates are added: 77 per cent in the
[paper](https://github.com/charlescoverdale/yieldcurves/blob/main/paper/rj_submit/RJwrapper.pdf),
which goes from three months to thirty years.

## Functions

### Fit a curve

| Function | Description |
|----|----|
| [`yc_nelson_siegel()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_nelson_siegel.md) | Nelson-Siegel curve: four numbers, one hump |
| [`yc_svensson()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_svensson.md) | Svensson curve: six numbers, two humps |
| [`yc_cubic_spline()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_cubic_spline.md) | A smooth line through every point, with no formula |
| [`yc_fit()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_fit.md) | Any of the three, chosen by name |
| [`yc_curve()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_curve.md) | The published rates as they are, without fitting |

### Read rates from it

| Function | Description |
|----|----|
| [`yc_predict()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_predict.md) | The rate at any maturity |
| [`yc_forward()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_forward.md) | Rates for loans that start in the future |
| [`yc_discount()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_discount.md) | Today’s value of one unit paid later |
| [`yc_interpolate()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_interpolate.md) | Rates between the published ones, without fitting |
| [`yc_par_to_zero()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_par_to_zero.md) | From yields on bonds with coupons to zero rates |
| [`yc_zero_to_par()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_zero_to_par.md) | And back |

### Risk and return of a bond

| Function | Description |
|----|----|
| [`yc_bond_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_bond_duration.md) | Price, duration and convexity of a bond with coupons |
| [`yc_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_duration.md) | Duration and convexity of a zero-coupon bond |
| [`yc_key_rate_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_key_rate_duration.md) | Which maturities the bond is exposed to |
| [`yc_zspread()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_zspread.md) | The spread over the curve that explains a bond’s price |
| [`yc_carry()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_carry.md) | What a zero-coupon bond earns if the curve does not move |

### Describe how the curve moves

| Function | Description |
|----|----|
| [`yc_slope()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_slope.md) | Differences between maturities, such as 10-year less 2-year |
| [`yc_level_slope_curvature()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_level_slope_curvature.md) | Level, slope and curvature of one curve |
| [`yc_pca()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_pca.md) | Principal components of a history of curves |

Curves and principal components have
[`print()`](https://rdrr.io/r/base/print.html),
[`summary()`](https://rdrr.io/r/base/summary.html) and
[`plot()`](https://rdrr.io/r/graphics/plot.default.html) methods.

### Good to know

- **Rates are decimals.** 5% is `0.05`, and 50 basis points is `0.005`.
  Most sources publish per cent, so divide by 100. Rates of 30% or more
  give a warning, but a yield below 0.3 per cent that is typed as per
  cent passes without one
- **Say how your rates are compounded.**
  [`yc_par_to_zero()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_par_to_zero.md)
  returns `"annual"` or `"semi_annual"` rates, to match the `frequency`
  you give it. The zero-coupon curves of the Bank of England, the ECB
  and the Federal Reserve Board are `"continuous"`. A curve that does
  not say is read with each function’s own default: see
  [`?yc_curve`](https://charlescoverdale.github.io/yieldcurves/reference/yc_curve.md)
- **Par or zero?** Treasury yields in the news are par yields. Turn them
  into zero rates before you discount
- **Don’t read much into the parameters.** The rate a Svensson curve
  tends to at the far end is often nowhere near any real rate, though
  the fitted curve is fine. To follow a curve over time use
  [`yc_slope()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_slope.md)
- **Prices are dirty prices.**
  [`yc_zspread()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_zspread.md)
  needs the quoted price plus accrued interest
- **Where to get yields:**
  [fred](https://CRAN.R-project.org/package=fred) for the US (`DGS1` to
  `DGS30`, par yields), [boe](https://CRAN.R-project.org/package=boe)
  for the UK (zero rates) and
  [readecb](https://CRAN.R-project.org/package=readecb) for the euro
  area (zero rates)

## Academic references

- Nelson, C. R. and Siegel, A. F. (1987). Parsimonious modeling of yield
  curves. *The Journal of Business*, 60(4), 473-489.
  [doi:10.1086/296409](https://doi.org/10.1086/296409). The curve behind
  [`yc_nelson_siegel()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_nelson_siegel.md).
- Svensson, L. E. O. (1994). Estimating and interpreting forward
  interest rates: Sweden 1992-1994. *NBER Working Paper*, 4871.
  [doi:10.3386/w4871](https://doi.org/10.3386/w4871). Adds the second
  hump, and explains how to use forward rates in monetary policy.
- Gürkaynak, R. S., Sack, B. and Wright, J. H. (2007). The U.S. Treasury
  yield curve: 1961 to the present. *Journal of Monetary Economics*,
  54(8), 2291-2304.
  [doi:10.1016/j.jmoneco.2007.06.029](https://doi.org/10.1016/j.jmoneco.2007.06.029).
  The Federal Reserve Board staff’s daily curve, used as a check above.
- Litterman, R. and Scheinkman, J. (1991). Common factors affecting bond
  returns. *The Journal of Fixed Income*, 1(1), 54-61.
  [doi:10.3905/jfi.1991.692347](https://doi.org/10.3905/jfi.1991.692347).
  The three movements of the curve.

## Related packages

| Package | What it adds |
|----|----|
| [fred](https://github.com/charlescoverdale/fred) | US Treasury yields from the Federal Reserve Bank of St. Louis |
| [boe](https://github.com/charlescoverdale/boe) | The Bank of England’s yield curves |
| [readecb](https://github.com/charlescoverdale/readecb) | The ECB’s euro area yield curve |
| [debtkit](https://github.com/charlescoverdale/debtkit) | What interest rates mean for government debt |
| [mpshock](https://github.com/charlescoverdale/mpshock) | Monetary policy surprises for the US, UK and Australia |
| [RQuantLib](https://CRAN.R-project.org/package=RQuantLib) | Bond and option pricing with exact market conventions |

## Licence

MIT. The examples use US Treasury yields published by the Federal
Reserve Board and distributed by [FRED](https://fred.stlouisfed.org/).

Please report problems at [GitHub
Issues](https://github.com/charlescoverdale/yieldcurves/issues).

## Keywords

yield curve, term structure, interest rates, bonds, Nelson-Siegel,
Svensson, zero rates, forward rates, discount factors, duration,
convexity, key rate duration, Z-spread, principal components
