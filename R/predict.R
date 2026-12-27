#' Predict Rates from a Fitted Yield Curve
#'
#' Evaluate a yield curve at new maturities.
#'
#' Between the shortest and longest maturity an observed curve is linear, a
#' cubic spline is the spline, and a Nelson-Siegel or Svensson curve is the
#' fitted formula. Beyond them the first two are held flat at the end rate.
#' Nelson-Siegel and Svensson curves are extrapolated with the formula, which
#' can move well away from the data within a few years, Svensson above all:
#' do not rely on a fitted rate beyond the longest maturity used in the fit.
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

  predicted <- switch(curve$method,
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

  data.frame(
    maturity = maturities,
    rate = predicted,
    stringsAsFactors = FALSE
  )
}
