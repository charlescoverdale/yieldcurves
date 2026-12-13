# Extract Forward Rates

Compute forward rates from a yield curve. Can compute either
instantaneous forward rates or forward-forward rates between two tenors.

## Usage

``` r
yc_forward(curve, maturities = NULL, horizon = NULL)
```

## Arguments

- curve:

  A `yc_curve` object.

- maturities:

  Optional numeric vector of maturities at which to compute forward
  rates. If NULL, uses the curve's own maturities.

- horizon:

  Optional numeric. If provided, computes the forward rate from each
  maturity to maturity + horizon (forward-forward rate).

## Value

A data frame with columns `maturity` and `forward_rate`.

## Details

The instantaneous forward rate is derived as: \$\$f(m) = r(m) + m \cdot
r'(m)\$\$ and the forward-forward rate from \\t\\ to \\t + h\\ as
\\\[r(t + h)(t + h) - r(t) t\] / h\\. Both treat the curve's rates as
continuously compounded zero rates.

For Nelson-Siegel and Svensson curves \\r'(m)\\ is analytical, and for
cubic splines it is the spline's derivative. An observed curve is linear
between maturities, so its instantaneous forward rate jumps at each
observed maturity: there the slope of the segment to the right is used
(the left segment at the longest maturity). Beyond the observed range
the curve is flat, so the forward rate equals the zero rate.

## Examples

``` r
maturities <- c(0.25, 0.5, 1, 2, 5, 10, 30)
rates <- c(0.052, 0.050, 0.048, 0.045, 0.042, 0.040, 0.043)
fit <- yc_nelson_siegel(maturities, rates)
yc_forward(fit)
#>   maturity forward_rate
#> 1     0.25   0.05023958
#> 2     0.50   0.04813536
#> 3     1.00   0.04474678
#> 4     2.00   0.04049194
#> 5     5.00   0.03804559
#> 6    10.00   0.04158068
#> 7    30.00   0.04478824
yc_forward(fit, maturities = c(1, 5, 10), horizon = 1)
#>   maturity forward_rate
#> 1        1   0.04238105
#> 2        5   0.03830523
#> 3       10   0.04188679
```
