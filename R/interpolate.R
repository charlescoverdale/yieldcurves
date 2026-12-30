#' Interpolate Yield Curve
#'
#' Interpolate rates at arbitrary maturities from an observed or fitted
#' yield curve.
#'
#' For an observed curve the methods are:
#' \describe{
#'   \item{`"linear"`}{Linear in the rate, held flat beyond the shortest and
#'     longest maturity.}
#'   \item{`"log_linear"`}{Linear in the log discount factor
#'     \eqn{-r m}, which gives piecewise-flat forward rates. The rates are
#'     read as continuously compounded zero rates unless the curve states
#'     another compounding (see [yc_curve()]). The first segment runs
#'     from \eqn{m = 0} (so rates below the shortest maturity equal the
#'     first rate) and the last forward rate is held flat beyond the
#'     longest maturity.}
#'   \item{`"cubic"`}{Natural cubic spline in the rate, held flat beyond
#'     the shortest and longest maturity.}
#' }
#' For a fitted curve (Nelson-Siegel, Svensson or cubic spline) the fitted
#' model is evaluated directly and `method` is ignored.
#'
#' @param curve A `yc_curve` object.
#' @param maturities Numeric vector of maturities at which to interpolate.
#' @param method Character. Interpolation method for observed curves:
#'   `"linear"` (default), `"log_linear"`, or `"cubic"`.
#'
#' @return A data frame with columns `maturity` and `rate`. Rates have the
#'   type and the compounding of the curve.
#'
#' @export
#' @examples
#' maturities <- c(1, 2, 5, 10, 30)
#' rates <- c(0.045, 0.043, 0.042, 0.040, 0.043)
#' curve <- yc_curve(maturities, rates)
#' yc_interpolate(curve, c(3, 7, 15, 20))
yc_interpolate <- function(curve, maturities,
                            method = c("linear", "log_linear", "cubic")) {
  validate_yc_curve(curve)
  validate_maturities(maturities)
  method <- match.arg(method)

  # For fitted curves, use the model directly
  if (curve$method %in% c("nelson_siegel", "svensson", "cubic_spline")) {
    return(yc_predict(curve, maturities))
  }

  warn_past_end(curve, maturities, if (method == "log_linear") "forward rate" else "rate")
  # Log discount factors only mean something for zero rates
  if (method == "log_linear") warn_if_not_zero(curve, "yc_interpolate")

  # For observed curves, interpolate
  obs_m <- curve$maturities
  obs_r <- curve$rates

  interp_rates <- switch(method,
    linear = {
      interp_flat(obs_m, obs_r, maturities)
    },
    log_linear = {
      # Linear in log discount factor (piecewise-flat forward rates),
      # anchored at log DF(0) = 0 so the first segment has a flat forward
      # equal to the first rate. Beyond the last maturity the last forward
      # rate is held flat.
      node_m <- c(0, obs_m)
      basis <- curve_compounding(curve, "continuous", given = FALSE)
      node_ldf <- c(0, -to_continuous(obs_r, basis) * obs_m)
      n <- length(node_m)
      ldf <- approx(node_m, node_ldf, xout = maturities, rule = 2)$y
      beyond <- maturities > node_m[n]
      if (any(beyond)) {
        f_last <- (node_ldf[n - 1] - node_ldf[n]) / (node_m[n] - node_m[n - 1])
        ldf[beyond] <- node_ldf[n] - f_last * (maturities[beyond] - node_m[n])
      }
      from_continuous(-ldf / maturities, basis)
    },
    cubic = {
      if (length(obs_m) < 2) {
        interp_flat(obs_m, obs_r, maturities)
      } else {
        flat_spline(obs_m, obs_r, "natural")(maturities)
      }
    }
  )

  data.frame(
    maturity = maturities,
    rate = interp_rates,
    stringsAsFactors = FALSE
  )
}
