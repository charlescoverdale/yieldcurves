#' Compute Discount Factors
#'
#' Calculate discount factors from a zero-rate curve, reading the rates
#' with the chosen compounding convention: \eqn{e^{-rm}} (continuous),
#' \eqn{(1 + r)^{-m}} (annual) or \eqn{(1 + r/2)^{-2m}} (semi-annual).
#'
#' @param curve A `yc_curve` object.
#' @param maturities Optional numeric vector of maturities. If NULL, uses
#'   the curve's own maturities.
#' @param compounding Character. How the curve's rates are compounded:
#'   `"continuous"` (default), `"annual"`, or `"semi_annual"`. Leave it out
#'   when the curve states its own (see [yc_curve()]): that one is used, and
#'   asking for another is an error.
#'
#' @return A data frame with columns `maturity` and `discount_factor`.
#'
#' @export
#' @examples
#' maturities <- c(1, 2, 5, 10)
#' rates <- c(0.045, 0.043, 0.042, 0.040)
#' curve <- yc_curve(maturities, rates)
#' yc_discount(curve)
#' yc_discount(curve, compounding = "annual")
yc_discount <- function(curve, maturities = NULL,
                         compounding = c("continuous", "annual",
                                          "semi_annual")) {
  validate_yc_curve(curve)
  warn_if_not_zero(curve, "yc_discount")
  given <- !missing(compounding)
  compounding <- curve_compounding(curve, match.arg(compounding), given)

  if (is.null(maturities)) {
    maturities <- curve$maturities
    r <- if (!is.null(curve$fitted)) curve$fitted else curve$rates
  } else {
    validate_maturities(maturities)
    r <- yc_predict(curve, maturities)$rate
  }

  data.frame(
    maturity = maturities,
    discount_factor = discount_factors(r, maturities, compounding),
    stringsAsFactors = FALSE
  )
}
