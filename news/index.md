# Changelog

## yieldcurves (development version)

- [`yc_bond_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_bond_duration.md)
  now builds its cash flows on the bond’s true remaining payment dates,
  counting back from `maturity`
  ([\#1](https://github.com/charlescoverdale/yieldcurves/issues/1)). It
  used to round `maturity` to a whole number of coupon periods, so a
  0.25-year semi-annual bond returned `price = 0` and `NaN` durations
  with no warning, and maturities such as 0.3 or 0.75 years were priced
  as if they ran to the nearest coupon date. Results for whole-period
  maturities are unchanged.

- [`yc_bond_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_bond_duration.md)
  with `compounding = "annual"` or `"semi_annual"` ignored `frequency`
  and took the coupon frequency from `compounding`. `frequency` now sets
  the coupon schedule and `compounding` sets the discounting, as
  documented. This changes results when the two differ, for example
  `frequency = 1` with the default semi-annual compounding.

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
- Duration and convexity for zero-coupon bonds via
  [`yc_duration()`](https://charlescoverdale.github.io/yieldcurves/reference/yc_duration.md).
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
