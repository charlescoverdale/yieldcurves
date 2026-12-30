#' Predict Rates from a Fitted Yield Curve
#'
#' Evaluate a yield curve at new maturities.
#'
#' Between the shortest and longest maturity an observed curve is linear, a
#' cubic spline is the spline, and a Nelson-Siegel or Svensson curve is the
#' fitted formula. Beyond them the first two are held flat at the end rate.
#' Nelson-Siegel and Svensson curves are extrapolated with the formula, which
#' can move well away from the data within a few years, Svensson above all:
#' do not rely on a fitted rate beyond the longest maturity used in the fit. This
#' function warns when it reads a curve past its longest maturity, and so do those
#' that price or discount with it.
#'
#' @param curve A `yc_curve` object, observed or fitted.
#' @param maturities Numeric vector of maturities at which to predict rates.
#'
#' @return A data frame with columns `maturity` and `rate`. Rates have the
#'   type and the compounding of the curve.
#'
#' @export
#' @examples
#' maturities <- c(0.25, 0.5, 1, 2, 5, 10, 30)
#' rates <- c(0.052, 0.050, 0.048, 0.045, 0.042, 0.040, 0.043)
#' fit <- yc_nelson_siegel(maturities, rates)
#' yc_predict(fit, c(3, 7, 15, 20))
yc_predict <- function(curve, maturities) {
  validate_yc_curve(curve)
  validate_maturities(maturities)
  warn_past_end(curve, maturities)

  data.frame(
    maturity = maturities,
    rate = rates_at(curve, maturities),
    stringsAsFactors = FALSE
  )
}

#' The rates of a curve at any maturities, without checks
#' @noRd
rates_at <- function(curve, maturities) {
  switch(curve$method,
    nelson_siegel = ns_rate(maturities, curve$params$beta0, curve$params$beta1,
                            curve$params$beta2, curve$params$tau,
                            curve$type),
    svensson = sv_rate(maturities, curve$params$beta0, curve$params$beta1,
                        curve$params$beta2, curve$params$beta3,
                        curve$params$tau1, curve$params$tau2, curve$type),
    cubic_spline = curve$params$splinefun(maturities),
    observed = {
      # Linear interpolation for observed curves
      interp_flat(curve$maturities, curve$rates, maturities)
    }
  )
}

#' Warn when a curve is read past its longest maturity
#'
#' @param curve A `yc_curve`, or a plain list of maturities and rates.
#' @noRd
warn_past_end <- function(curve, maturities, held = "rate") {
  longest <- max(curve$maturities)
  reach <- max(maturities)
  if (reach <= longest * (1 + 1e-9)) return(invisible())
  fitted <- isTRUE(curve$method %in% c("nelson_siegel", "svensson"))
  cli_warn(c(
    "Maturities out to {signif(reach, 3)}Y go past the curve's longest maturity, {signif(longest, 3)}Y.",
    "i" = if (fitted) {
      "No data hold the fitted formula in place there, and it can go far off."
    } else {
      "The last {held} is used for all of them."
    }
  ))
}
