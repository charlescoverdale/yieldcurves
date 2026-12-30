# Changelog

## yieldcurves (development version)

These changes come from an audit of every function against independent
calculations, against the zero, forward and par rates published by the
staff of the Federal Reserve Board on 42 dates, and against the ECB’s
spot and forward rates. Prices, durations and fits to zero rates do not
change. The changes marked in bold do change results.

### Three functions removed

They repeated others, or only passed on numbers that the fit already
gives.

| Removed | Use instead |
|----|----|
| `yc_duration()` | `yc_bond_duration(coupon_rate = 0)` for one maturity at a time, with the zero rate as `yield`. State the curve’s `compounding`: `yc_duration()` took it as continuous unless told otherwise, for which the duration is the maturity, and [`yc_bond_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_bond_duration.md) takes it as semi-annual |
| `yc_fit()` | [`yc_nelson_siegel()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_nelson_siegel.md), [`yc_svensson()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_svensson.md) or [`yc_cubic_spline()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_cubic_spline.md), where `spline_method` is called `method` |
| `yc_level_slope_curvature()` | For a fitted curve, `fit$params`: `beta0`, `beta1` and `beta2` are its level, slope and curvature. To follow a curve over time, [`yc_slope()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_slope.md), whose spreads are positive when the curve slopes up, where `beta1` is negative |

If you used `yc_level_slope_curvature()` on a Svensson curve, its
`level` was usually not a level: fitted to 415 month-end US Treasury
curves, it was negative in 52% of them. On an observed curve with two
maturities its `curvature` meant nothing.

### Corrections from the last check

- Every function that reads a curve past its longest maturity now warns.
  Only
  [`yc_forward()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_forward.md)
  did. A Svensson curve fitted to US Treasury yields out to 30 years put
  USD 1 in 100 years at more than USD 1 in 25 years, and
  [`yc_discount()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_discount.md),
  [`yc_zspread()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_zspread.md)
  and the others used such figures without a word.

- When a curve does not state its compounding, the function that has to
  guess says which one it takes, once per session.
  [`yc_discount()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_discount.md)
  takes continuous and
  [`yc_zspread()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_zspread.md)
  annual, so a bond priced with the first had a spread of 8 basis points
  in the second.

### Compounding

- A curve can now say how its rates are compounded:
  [`yc_curve()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_curve.md),
  [`yc_nelson_siegel()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_nelson_siegel.md),
  [`yc_svensson()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_svensson.md)
  and
  [`yc_cubic_spline()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_cubic_spline.md)
  have a `compounding` argument.
  [`yc_discount()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_discount.md),
  [`yc_forward()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_forward.md),
  [`yc_carry()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_carry.md),
  [`yc_interpolate()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_interpolate.md),
  [`yc_zspread()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_zspread.md)
  and
  [`yc_key_rate_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_key_rate_duration.md)
  then all read the curve that way.

  Before,
  [`yc_par_to_zero()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_par_to_zero.md)
  returned rates compounded once or twice a year, the first four of
  those functions and `yc_duration()` read them as continuously
  compounded and the last two as annual, and nothing said so. On US
  Treasury yields of 18 December 2026 the 30-year discount factor came
  out at 0.194 where the right one is 0.199. A curve that does not state
  its compounding is read as before, and
  [`print()`](https://rdrr.io/r/base/print.html) says that it does not.

### Fitting

- **[`yc_nelson_siegel()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_nelson_siegel.md)
  and
  [`yc_svensson()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_svensson.md)
  with `type = "forward"` fit the models’ formula for forward rates.**
  They fitted the formula for zero rates, so exact forward rates from a
  model with `tau = 2` gave `tau = 1.23`.
  [`yc_forward()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_forward.md)
  now stops on a curve that already holds forward rates.

- [`print()`](https://rdrr.io/r/base/print.html) says when the search
  for a decay parameter stopped at a limit. The help said that the
  limits do not affect the fitted curve. They can. On US Treasury curves
  the cost is usually below one basis point of root mean squared error,
  and 3.4 in the worst month.

### Measures

- **[`yc_key_rate_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_key_rate_duration.md)
  bumps the curve both ways**, which removes the effect of convexity. At
  the default bump of one basis point the results move in the third
  decimal place.

- [`yc_pca()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_pca.md)
  calls a component level, slope or curvature only if its loadings have
  that shape. It named the first three by position, so in a sample where
  a steepening dominated, the steepening was printed as “PC1 (Level)”.

- [`yc_carry()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_carry.md)
  warns when it has no funding rate to use because the curve starts more
  than three months after the horizon. It used the shortest rate without
  saying so.

- [`yc_zspread()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_zspread.md)
  help says that `price` is the dirty price, for the same nominal amount
  as `face`, and the function warns about a spread of 50% or more.

### Input and charts

- `rlang` is now installed with the package. On a computer without it,
  every error message was replaced by “there is no package called
  ‘rlang’”.

- Rates of 30% or more give a warning, since they are usually per cent
  typed for decimals. When rates are below 1%, as in 2020, a mistake
  like that is easy to miss: 0.52 for 0.52% is read as 52%.

- **[`yc_forward()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_forward.md)
  with a `horizon` and no `maturities` leaves out those from which it
  would go past the end of the curve.** With `horizon = 1` on a curve to
  30 years, the last row was the forward rate from 30 to 31 years, with
  no data behind it.

- [`yc_forward()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_forward.md)
  warns when it goes past the longest maturity on the curve, and
  [`yc_par_to_zero()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_par_to_zero.md)
  when a zero rate comes out more than five percentage points from the
  par rate.

- [`plot()`](https://rdrr.io/r/graphics/plot.default.html) for curves
  and for principal components accepts `main`, `xlab`, `ylab`, `ylim`,
  `type` and `pch`, which stopped with an error. Two charts can share a
  page. The key no longer covers the end of an upward-sloping curve.

- [`yc_bond_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_bond_duration.md),
  [`yc_zspread()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_zspread.md)
  and
  [`yc_key_rate_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_key_rate_duration.md)
  stop with a clear message on missing or infinite inputs, and on a
  `frequency` that is not a single 1 or 2. A missing coupon or yield
  used to give `NA`.

- [`yc_bond_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_bond_duration.md)
  stops on a yield at or below -100% per compounding period (-200% for
  semi-annual). It returned a price of 107 million at -250%.

- [`yc_par_to_zero()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_par_to_zero.md)
  says which maturity has no solution, and
  [`yc_pca()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_pca.md)
  stops on data that do not vary instead of returning `NaN`.
  `yc_interpolate(method = "log_linear")` warns on par and forward
  curves, as other functions do.

### Documentation

- The README is built from code, on real Treasury yields. Its FRED
  example did not run, and passed par yields to the fit as zero rates.

- The README’s comparison with other packages is corrected: `YieldCurve`
  takes plain vectors, `termstrc` weights its bond fits and computes
  durations, and `fBonds`, `fixedincome`, `jrvFinance` and `ycevo` were
  missing.

## yieldcurves 0.1.1

CRAN release: 2026-12-14

This release fixes a series of correctness faults found in a full audit,
several of which change results. Each fix is covered by tests against
independent calculations (`tests/testthat/test-reference-values.R`).

### Curve fitting

- [`yc_nelson_siegel()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_nelson_siegel.md)
  and
  [`yc_svensson()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_svensson.md)
  stopped far short of the least-squares optimum on realistic data. The
  optimiser judged convergence against an absolute threshold, but
  yield-curve sums of squares are around 1e-7, so it stopped after a
  step or two from the best grid start. Across 500 simulated curves with
  2bp noise, 442 Nelson-Siegel and 498 Svensson fits ended more than 1%
  above the attainable minimum, the worst by a factor of 40 to 58; the
  README example’s `tau = 3` was simply the grid start. Both now solve
  the betas exactly by weighted least squares for given decay parameters
  and search only the decay parameters (a dense grid over 0.01 to 30
  years, then refinement), and reach the optimum on all 500 curves.
  Fitted parameters change for almost every input.

- Decay parameters at which the factor loadings are nearly collinear
  (condition number above 1,000: Svensson with `tau1` close to `tau2`,
  or a decay parameter far below the shortest maturity) are now
  excluded. There the betas explode in offsetting pairs (for example
  +0.82 and -0.84 on a 4% curve) for a negligible fall in the sum of
  squares.

- The “optimisation did not fully converge (code 52)” warnings no longer
  appear on exact fits, where they were false alarms.

- `tau_init`, `tau1_init` and `tau2_init` were ignored unless the grid
  search failed. They are now added to the search grid and break ties
  when the data fit exactly at many decay parameters.

- `weights` containing `NA` or infinite values, or no positive value,
  now give a clear error.

- [`yc_cubic_spline()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_cubic_spline.md)
  curves, and `yc_interpolate(method = "cubic")`, are now held flat
  beyond the shortest and longest maturity. Extrapolating the end cubic
  could run away quickly: an `"fmm"` spline through a 4.3% 30-year rate
  gave 18% at 60 years.

- `yc_fit(method = "cubic_spline")` can now choose the spline type with
  `spline_method`; `method` there selects the model, so the spline type
  could not be passed before.

### Interpolation and forward rates

- `yc_interpolate(method = "log_linear")` held the log discount factor
  flat outside the data, so rates exploded below the shortest maturity
  (18% at 3 months on a curve starting at 4.5% for one year) and decayed
  towards zero beyond the longest. It now anchors the log discount
  factor at zero for maturity zero and holds the last forward rate flat
  beyond the data.

- [`yc_forward()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_forward.md)
  on a cubic spline now uses the spline’s own derivative, and on an
  observed curve the slope of the data’s segments (the left segment at
  the longest maturity, where it used the flat extension and returned
  the zero rate).

- An observed curve with a single maturity is now a flat curve instead
  of an error in
  [`yc_predict()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_predict.md),
  [`yc_forward()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_forward.md),
  [`yc_carry()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_carry.md)
  and
  [`yc_interpolate()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_interpolate.md).

- [`yc_forward()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_forward.md),
  [`yc_discount()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_discount.md),
  `yc_duration()`,
  [`yc_carry()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_carry.md),
  [`yc_zspread()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_zspread.md)
  and
  [`yc_key_rate_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_key_rate_duration.md)
  treat a curve’s rates as zero rates, and now warn when given a curve
  of `type = "par"` or `"forward"`.

### Par and zero rates

- [`yc_par_to_zero()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_par_to_zero.md)
  interpolated against the not-yet-computed zero rate (still 0) when
  solving the second maturity, so maturities 1 and 5 years at par rates
  4% and 4.5% gave a 5-year zero rate of 4.75% instead of 4.52%. Later
  maturities held the previous zero rate flat over their coupon dates
  instead of interpolating towards their own, so
  [`yc_par_to_zero()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_par_to_zero.md)
  and
  [`yc_zero_to_par()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_zero_to_par.md)
  did not invert each other (errors up to 0.9bp). The bootstrap now
  solves each zero rate with the interpolation running through it, and
  the two functions invert each other to machine precision.

- Both conversions failed with “wrong sign in ‘by’ argument” for a
  maturity shorter than one coupon period after the first, and placed
  the final payment of a fractional maturity at the last whole coupon
  date (a 1.25-year semi-annual par rate equalled the 1-year one).
  Payment dates now count back from maturity with a short first coupon
  period; instruments of one period or less pay a single coupon of
  `rate * maturity` (money-market convention). The non-integer maturity
  warning is gone. Duplicate maturities are now an error.

### Bond analytics

- [`yc_bond_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_bond_duration.md)
  now builds its cash flows on the bond’s true remaining payment dates,
  counting back from `maturity`
  ([\#1](https://github.com/charlescoverdale/yieldcurves/issues/1)). It
  used to round `maturity` to a whole number of coupon periods, so a
  0.25-year semi-annual bond returned `price = 0` and `NaN` durations
  with no warning, and maturities such as 0.3 or 0.75 years were priced
  as if they ran to the nearest coupon date. Results for whole-period
  maturities are unchanged.

- [`yc_zspread()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_zspread.md)
  and
  [`yc_key_rate_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_key_rate_duration.md)
  had the same fault with maturities that are not a whole number of
  coupon periods. Their payment dates counted forward from the first
  coupon, so a maturity shorter than one period (e.g. 0.25 years,
  semi-annual) failed with “wrong sign in ‘by’ argument”, and a maturity
  such as 0.75 or 2.3 years repaid the principal at the last whole
  coupon date (0.5 or 2.0 years). All three bond functions now share one
  cash-flow schedule. Results for whole-period maturities are unchanged.

- [`yc_key_rate_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_key_rate_duration.md)
  gave cash flows before the first key rate only part of that key rate’s
  bump (a 0.5-year coupon got half), so the key rate durations summed to
  less than the bond’s duration: about 0.06 instead of 0.24 for a
  0.25-year bond. The first key rate’s bump is now flat below its tenor
  and the last key rate’s bump flat beyond its tenor, the standard
  convention, so the key rate durations sum to the parallel-shift
  duration. This changes results for every bond with cash flows before
  the first key rate or after the last.

- [`yc_zspread()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_zspread.md)
  and
  [`yc_key_rate_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_key_rate_duration.md)
  read a fitted curve by linear interpolation between its fitted points
  (held flat beyond them) instead of evaluating the fitted model; they
  now use
  [`yc_predict()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_predict.md).
  Results change slightly for Nelson-Siegel, Svensson and spline curves.

- [`yc_zspread()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_zspread.md)
  and
  [`yc_key_rate_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_key_rate_duration.md)
  gain a `compounding` argument for the convention of the curve’s zero
  rates. The default, `"annual"`, keeps the previous behaviour.

- [`yc_key_rate_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_key_rate_duration.md)
  now checks that `face` is a single positive number and that
  `key_rates` are distinct positive tenors; a list `curve` is now
  validated.

- [`yc_bond_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_bond_duration.md)
  with `compounding = "annual"` or `"semi_annual"` ignored `frequency`
  and took the coupon frequency from `compounding`. `frequency` now sets
  the coupon schedule and `compounding` sets the discounting, as
  documented. This changes results when the two differ, for example
  `frequency = 1` with the default semi-annual compounding.

### Other

- [`yc_pca()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_pca.md)
  loadings and scores now have fixed signs (level loads positively,
  slope rises with tenor, curvature peaks in the middle). Eigenvector
  signs are otherwise arbitrary and flipped with the order of the rows.
  `n_components` and `scale` are validated, and non-numeric or
  non-finite input is an error.

- [`yc_carry()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_carry.md)
  documentation described the default funding rate as the shortest rate
  on the curve and the default maturities as excluding the shortest; the
  code uses the rate at the horizon and the maturities beyond the
  horizon. The documentation now matches, and states that the
  decomposition is the exact excess log return of a zero-coupon bond.

- [`yc_curve()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_curve.md)
  and
  [`yc_cubic_spline()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_cubic_spline.md)
  now reject duplicate maturities, which made interpolation collapse
  them silently; all functions reject infinite rates and maturities.

- README: the Canada row pointed to US Treasury (DGS) series on FRED;
  the claim that over 20 central banks use these models, and the dates
  for termstrc, are corrected; example output is regenerated.

- README: removed the link to the technical working paper, which was
  withdrawn from charlescoverdale.github.io on 5 December 2026 and now
  returns HTTP 404.

- The fitted-curve print method showed the RMSE as a quoted string
  (`RMSE: "4.7" bps`); it prints as a number again.

## yieldcurves 0.1.0

CRAN release: 2026-03-26

- Initial release.
- Nelson-Siegel (1987) and Svensson (1994) yield curve fitting with
  multi-start optimization and optional observation weights.
- Cubic spline interpolation via
  [`stats::splinefun`](https://rdrr.io/r/stats/splinefun.html).
- Forward rate extraction (analytical for NS/Svensson, numerical for
  splines).
- Discount factor computation with continuous, annual, and semi-annual
  compounding.
- Duration and convexity for zero-coupon bonds via `yc_duration()`.
- Coupon bond duration, modified duration, and convexity via
  [`yc_bond_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_bond_duration.md)
  (annual, semi-annual, or continuous compounding).
- Z-spread computation via
  [`yc_zspread()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_zspread.md).
- Key rate durations via
  [`yc_key_rate_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_key_rate_duration.md).
- Par-to-zero and zero-to-par rate conversions via bootstrap stripping,
  supporting annual and semi-annual coupon frequencies.
- Principal component decomposition of yield curve time series.
- Carry and roll-down analysis.
- Slope measures (2s10s, 2s30s, butterfly) and level-slope-curvature
  decomposition.
