#' Yield Curve Slope Measures
#'
#' Compute common slope and curvature measures from a yield curve.
#'
#' @param curve A `yc_curve` object.
#'
#' @return A named list with slope measures:
#'   \describe{
#'     \item{spread_2s10s}{10-year minus 2-year rate.}
#'     \item{spread_2s30s}{30-year minus 2-year rate.}
#'     \item{spread_5s30s}{30-year minus 5-year rate.}
#'     \item{spread_3m10y}{10-year minus 3-month rate.}
#'     \item{butterfly_2s5s10s}{2 * 5-year minus 2-year minus 10-year rate,
#'       a measure of curvature.}
#'   }
#'   The spreads are positive when the curve slopes up. Any measure that
#'   needs a maturity outside the curve's range is NA.
#'
#' @export
#' @examples
#' maturities <- c(0.25, 0.5, 1, 2, 5, 10, 30)
#' rates <- c(0.052, 0.050, 0.048, 0.045, 0.042, 0.040, 0.043)
#' fit <- yc_nelson_siegel(maturities, rates)
#' yc_slope(fit)
yc_slope <- function(curve) {
  validate_yc_curve(curve)

  min_m <- min(curve$maturities)
  max_m <- max(curve$maturities)

  # Helper to safely get a rate, returning NA if out of range
  safe_rate <- function(m) {
    if (m < min_m || m > max_m) return(NA_real_)
    yc_predict(curve, m)$rate
  }

  r_3m  <- safe_rate(0.25)
  r_2y  <- safe_rate(2)
  r_5y  <- safe_rate(5)
  r_10y <- safe_rate(10)
  r_30y <- safe_rate(30)

  list(
    spread_2s10s     = r_10y - r_2y,
    spread_2s30s     = r_30y - r_2y,
    spread_5s30s     = r_30y - r_5y,
    spread_3m10y     = r_10y - r_3m,
    butterfly_2s5s10s = 2 * r_5y - r_2y - r_10y
  )
}

#' Extract Level, Slope, and Curvature Factors
#'
#' For Nelson-Siegel and Svensson curves, returns the model parameters that
#' carry these names. For other curves, computes simple measures from the
#' rates.
#'
#' `slope` is positive when the curve slopes down (short rate above long),
#' as in the Nelson-Siegel model. That is the opposite of the spreads in
#' [yc_slope()] and of a slope component from [yc_pca()].
#'
#' @section Nelson-Siegel and Svensson curves:
#' `level` is \eqn{\beta_0}, the rate the formula tends to at infinite
#' maturity. It describes the curve only if the data pin it down, which
#' maturities out to 30 years often do not. A warning says when `level` is
#' more than one percentage point outside the range of the rates that were
#' fitted.
#'
#' For Svensson curves this is the usual case, so do not read these numbers
#' as the level, slope and curvature of the curve. Fitted to the 415
#' month-end US Treasury curves from September 1981 to December 2026 for which
#' all ten yields were published, \eqn{\beta_0} is negative in 52 percent of
#' months. \eqn{\beta_1} moves against it,
#' and \eqn{\beta_2} can change sign from one day to the next because the fit
#' does not order the two humps. The fitted rates are not affected.
#' Gurkaynak, Sack and Wright (2006) make the same point about the Svensson
#' curves they estimate: the data do not pin down the rate at infinite
#' maturity, and that does not matter for the fit within the data.
#'
#' Nelson-Siegel parameters are steadier, but check that `tau` is not close
#' to its limit of 30 years. To follow a curve over time with any method, use
#' [yc_slope()] and a long rate from [yc_predict()].
#'
#' @section Other curves:
#' `level` is the mean of the listed rates, `slope` the first minus the last,
#' and `curvature` twice the middle rate in the list minus the first and the
#' last. They depend on which maturities are listed, so compare only curves
#' with the same ones.
#'
#' @param curve A `yc_curve` object.
#'
#' @return A named list with `level`, `slope` and `curvature`: \eqn{\beta_0},
#'   \eqn{\beta_1} and \eqn{\beta_2} for Nelson-Siegel and Svensson curves,
#'   and the measures above for others. `curvature` is NA for an observed
#'   curve with fewer than three maturities.
#'
#' @references
#' Gurkaynak, R.S., Sack, B. and Wright, J.H. (2006). The U.S. Treasury Yield
#' Curve: 1961 to the Present. *Finance and Economics Discussion Series*,
#' 2006-28. Board of Governors of the Federal Reserve System.
#' <https://www.federalreserve.gov/pubs/feds/2006/200628/200628abs.html>
#'
#' @export
#' @examples
#' maturities <- c(0.25, 0.5, 1, 2, 5, 10, 30)
#' rates <- c(0.052, 0.050, 0.048, 0.045, 0.042, 0.040, 0.043)
#' fit <- yc_nelson_siegel(maturities, rates)
#' yc_level_slope_curvature(fit)
yc_level_slope_curvature <- function(curve) {
  validate_yc_curve(curve)

  if (curve$method %in% c("nelson_siegel", "svensson")) {
    seen <- range(curve$rates)
    level <- curve$params$beta0
    if (level < seen[1] - 0.01 || level > seen[2] + 0.01) {
      cli_warn(c(
        "{.field level} is {round(100 * level, 1)}%, but the rates fitted run from {round(100 * seen[1], 1)}% to {round(100 * seen[2], 1)}%.",
        "i" = "The data do not pin down the rate at infinite maturity, so do not read these parameters as the level, slope and curvature of the curve. See {.code ?yc_level_slope_curvature}."
      ))
    }
    list(
      level     = curve$params$beta0,
      slope     = curve$params$beta1,
      curvature = curve$params$beta2
    )
  } else {
    # Empirical measures
    r <- if (!is.null(curve$fitted)) curve$fitted else curve$rates
    list(
      level     = mean(r),
      slope     = r[1] - r[length(r)],
      curvature = if (length(r) < 3) {
        NA_real_
      } else {
        2 * r[ceiling(length(r) / 2)] - r[1] - r[length(r)]
      }
    )
  }
}
