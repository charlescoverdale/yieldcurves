# Principal Component Analysis of Yield Curves

Perform PCA on a time series of yield curves to find the few movements
that account for most of the variation, following Litterman and
Scheinkman (1991).

## Usage

``` r
yc_pca(curves_matrix, n_components = 3, scale = FALSE)
```

## Arguments

- curves_matrix:

  Numeric matrix where each row is a yield curve observation (e.g.,
  daily curves) and each column is a tenor, ordered from shortest to
  longest. Column names should be maturity labels. `NA` is not allowed:
  drop incomplete days first. Litterman and Scheinkman work with changes
  in yields; pass `diff(curves)` to follow them, or levels to describe
  the curve's shape over the sample.

- n_components:

  Integer. Number of principal components to retain. Default is 3.

- scale:

  Logical. `FALSE` (default) works on the covariance matrix, so tenors
  that move more count for more. `TRUE` works on the correlation matrix.

## Value

A `yc_pca` object (S3 class) with components:

- loadings:

  Matrix of factor loadings (tenors x components). The sign of a
  component is arbitrary, so it is set by its shape: a level is
  positive, a slope rises from the shortest to the longest tenor, a
  curvature is higher in the middle than at the ends, and a component
  without a name has its largest loading positive.

- shape:

  Character vector: `"level"`, `"slope"`, `"curvature"`, or `NA` for a
  component without a name (see above).

- scores:

  Matrix of factor scores (observations x components).

- variance_explained:

  Numeric vector of proportion of variance explained by each component,
  out of the variance of all tenors.

- cumulative_variance:

  Numeric vector of cumulative variance explained.

- sdev:

  Standard deviations of each component.

- n_components:

  Number of components retained.

- center:

  Column means removed before the decomposition.

- tenors:

  Column names from the input matrix.

## Details

In most samples the first three components are a movement of all rates
together (level), of long against short rates (slope), and of the middle
against both ends (curvature). That is a finding about the data and not
something the method ensures. A component is given one of these names
only if its loadings have the shape: the first is a level if they all
have one sign, the second a slope if the sign changes once from the
shortest tenor to the longest, and the third a curvature if it changes
twice (loadings below 0.01 in absolute value are ignored). Otherwise it
has no name: look at its loadings.

## References

Litterman, R. and Scheinkman, J. (1991). Common Factors Affecting Bond
Returns. *The Journal of Fixed Income*, 1(1), 54–61.
[doi:10.3905/jfi.1991.692347](https://doi.org/10.3905/jfi.1991.692347)

## Examples

``` r
# Simulate 100 days of yield curves at 5 tenors
set.seed(42)
n_days <- 100
tenors <- c(1, 2, 5, 10, 30)
base_rates <- c(0.045, 0.043, 0.042, 0.040, 0.043)
curves <- matrix(NA, n_days, length(tenors))
colnames(curves) <- paste0(tenors, "Y")
level <- cumsum(rnorm(n_days, 0, 0.001))
slope <- cumsum(rnorm(n_days, 0, 0.0005))
for (i in seq_len(n_days)) {
  curves[i, ] <- base_rates + level[i] + slope[i] * (tenors - mean(tenors)) / 30
}
# Components of the daily changes
pca_result <- yc_pca(diff(curves))
pca_result
#> 
#> ── Yield Curve PCA ─────────────────────────────────────────────────────────────
#> • Components: 3
#> • Tenors: 5 (1Y, 2Y, 5Y, 10Y, 30Y)
#> • PC1 (level): 97.7% of variance
#> • PC2 (slope): 2.3% of variance
#> • PC3 (curvature): 0% of variance
#> • Cumulative: 100%
```
