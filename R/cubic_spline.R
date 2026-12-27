#' Fit Cubic Spline Yield Curve
#'
#' Fit a yield curve using cubic spline interpolation. Provides an exact
#' fit through all observed data points with smooth interpolation between
#' them. Beyond the shortest and longest maturity the curve is held flat
#' at the end rates rather than extrapolating the end cubic.
#'
#' @param maturities Numeric vector of distinct maturities in years.
#' @param rates Numeric vector of observed yields as decimals.
#' @param method Character. Spline method: `"natural"` (default) or
#'   `"fmm"` (Forsythe, Malcolm, and Moler).
#' @param type Character. Rate type: `"zero"` (default), `"par"`, or
#'   `"forward"`.
#' @param date Optional Date for the curve.
#' @param compounding How the rates are compounded: `"continuous"`,
#'   `"annual"`, or `"semi_annual"`. Default is `NULL`, not stated. The fit is
#'   the same either way; the functions that use the curve need it (see
#'   [yc_curve()]).
#'
#' @return A `yc_curve` object with `method = "cubic_spline"`.
#'
#' @export
#' @examples
#' maturities <- c(0.25, 0.5, 1, 2, 5, 10, 30)
#' rates <- c(0.052, 0.050, 0.048, 0.045, 0.042, 0.040, 0.043)
#' fit <- yc_cubic_spline(maturities, rates)
#' fit
yc_cubic_spline <- function(maturities, rates,
                             method = c("natural", "fmm"),
                             type = c("zero", "par", "forward"),
                             date = NULL, compounding = NULL) {
  method_spline <- match.arg(method)
  type <- match.arg(type)
  compounding <- validate_compounding(compounding)
  validate_maturities(maturities)
  validate_unique_maturities(maturities)
  validate_rates(rates, length(maturities))

  if (length(maturities) < 3) {
    cli_abort("Cubic spline fitting requires at least 3 data points.")
  }

  validate_date(date)

  # Sort by maturity
  ord <- order(maturities)
  maturities <- maturities[ord]
  rates <- rates[ord]

  # Fit spline
  sfun <- flat_spline(maturities, rates, method_spline)
  fitted_rates <- sfun(maturities)

  new_yc_curve(
    maturities = maturities,
    rates = rates,
    type = type,
    method = "cubic_spline",
    params = list(spline_method = method_spline, splinefun = sfun),
    fitted = fitted_rates,
    residuals = rates - fitted_rates,
    date = date,
    compounding = compounding
  )
}
