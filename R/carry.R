#' Carry and Roll-Down Analysis
#'
#' Decompose the return from holding a zero-coupon bond over a horizon,
#' if the curve does not move, into carry (yield income minus funding cost)
#' and roll-down (the gain as the bond slides down the curve).
#'
#' The curve's rates are zero rates. They are read as continuously
#' compounded unless the curve states another compounding (see
#' [yc_curve()]), in which case they are converted first. For a bond with
#' maturity \eqn{m} held for horizon \eqn{h}, the log return in excess of
#' funding splits exactly into
#' \deqn{\text{carry} = (r(m) - f) h, \quad
#' \text{rolldown} = (r(m) - r(m - h)) (m - h)}
#' where \eqn{f} is the funding rate. Both are returns over the horizon
#' (not annualised), as decimals.
#'
#' @param curve A `yc_curve` object.
#' @param maturities Numeric vector of bond maturities to analyse, each
#'   greater than `horizon`. If NULL, uses the curve's own maturities that
#'   exceed `horizon`.
#' @param horizon Numeric. Holding period in years. Default is `1/12`
#'   (one month).
#' @param funding_rate Optional numeric. Annualised funding rate for the
#'   holding period, as a decimal, with the same compounding as the curve. If
#'   NULL, uses the curve's rate at `horizon` (the term rate for the holding
#'   period). If the curve starts later than that, an observed or spline curve
#'   gives its shortest rate and a fitted model is extrapolated, with a
#'   warning when the curve starts more than three months after `horizon`.
#'
#' @return A data frame with columns `maturity`, `carry`, `rolldown`, and
#'   `total` (carry plus roll-down).
#'
#' @export
#' @examples
#' maturities <- c(0.25, 1, 2, 5, 10, 30)
#' rates <- c(0.050, 0.048, 0.045, 0.042, 0.040, 0.043)
#' fit <- yc_nelson_siegel(maturities, rates)
#' yc_carry(fit)
yc_carry <- function(curve, maturities = NULL, horizon = 1 / 12,
                      funding_rate = NULL) {
  validate_yc_curve(curve)
  warn_if_not_zero(curve, "yc_carry")
  validate_positive_scalar(horizon, "horizon")

  if (is.null(maturities)) {
    maturities <- curve$maturities[curve$maturities > horizon]
  } else {
    validate_maturities(maturities)
    if (any(maturities <= horizon)) {
      cli_abort("All {.arg maturities} must be greater than {.arg horizon}.")
    }
  }

  if (length(maturities) == 0) {
    cli_abort("No maturities are greater than the horizon ({horizon} years).")
  }

  basis <- curve_compounding(curve, "continuous", given = FALSE)

  if (is.null(funding_rate)) {
    funding_rate <- yc_predict(curve, horizon)$rate
    shortest <- min(curve$maturities)
    if (shortest - horizon > 0.25) {
      how <- if (curve$method %in% c("nelson_siegel", "svensson")) {
        "is extrapolated from the fitted model"
      } else {
        "is the curve's shortest rate"
      }
      cli_warn(c(
        "The shortest maturity on the curve is {signif(shortest, 3)}Y, so the {signif(horizon, 2)}Y funding rate {how}: {round(100 * funding_rate, 2)}%.",
        "i" = "Pass {.arg funding_rate} to use the rate you fund at."
      ))
    }
  } else {
    validate_rate(funding_rate, "funding_rate")
  }
  funding_rate <- to_continuous(funding_rate, basis)

  # Current yields at each maturity
  r_current <- to_continuous(yc_predict(curve, maturities)$rate, basis)

  # Yield at maturity - horizon (where the bond rolls to)
  r_rolled <- to_continuous(yc_predict(curve, maturities - horizon)$rate,
                            basis)

  # Carry = (yield - funding rate) * horizon
  carry <- (r_current - funding_rate) * horizon

  # Roll-down = log price gain from sliding down an unchanged curve:
  # log P(m - h) - log P(m) - r(m) h = (r(m) - r(m - h)) (m - h), exact
  # under continuous compounding
  rolldown <- (r_current - r_rolled) * (maturities - horizon)

  data.frame(
    maturity = maturities,
    carry = carry,
    rolldown = rolldown,
    total = carry + rolldown,
    stringsAsFactors = FALSE
  )
}
