#' Coupon Bond Duration and Convexity
#'
#' Compute Macaulay duration, modified duration, and convexity for a
#' coupon-bearing bond, or for a zero-coupon bond with `coupon_rate = 0`.
#'
#' Coupons are paid every `1 / frequency` years, counting back from
#' `maturity`. When `maturity` is not a whole number of coupon periods the
#' first remaining coupon falls less than one period away (for example, a
#' 0.75-year bond with semi-annual coupons pays at 0.25 and 0.75 years).
#' Each cash flow is discounted at its exact time, so `price` is the dirty
#' (full) price: no accrued interest is deducted.
#'
#' @param face Numeric. Face (par) value of the bond. Default is 100.
#' @param coupon_rate Numeric. Annual coupon rate as a decimal (e.g., 0.05
#'   for 5 percent).
#' @param maturity Numeric. Time to maturity in years. Need not be a whole
#'   number of coupon periods.
#' @param yield Numeric. Yield to maturity as a decimal.
#' @param frequency Integer. Coupon frequency per year: 1 for annual or
#'   2 for semi-annual (default). Sets the cash-flow schedule.
#' @param compounding Character. Compounding convention of `yield`:
#'   `"semi_annual"` (default), `"annual"`, or `"continuous"`. Sets how
#'   cash flows are discounted, independently of `frequency`: for a bond with
#'   annual coupons and an annual yield, set both.
#'
#' @return A list with components `macaulay_duration`, `modified_duration`,
#'   `convexity`, and `price` (dirty price).
#'
#' @export
#' @examples
#' # 2-year 5% bond at 4% yield, semi-annual coupons
#' yc_bond_duration(face = 100, coupon_rate = 0.05, maturity = 2,
#'                  yield = 0.04, frequency = 2)
#'
#' # Partway through a coupon period: 0.75 years left
#' yc_bond_duration(face = 100, coupon_rate = 0.06, maturity = 0.75,
#'                  yield = 0.04)
yc_bond_duration <- function(face = 100, coupon_rate, maturity, yield,
                              frequency = 2,
                              compounding = c("semi_annual", "annual",
                                              "continuous")) {
  compounding <- match.arg(compounding)

  validate_positive_scalar(face, "face")
  validate_rate(coupon_rate, "coupon_rate")
  validate_positive_scalar(maturity, "maturity")
  validate_rate(yield, "yield")
  validate_frequency(frequency)

  # Cash flows on the true remaining payment dates (see bond_cash_flows())
  sched <- bond_cash_flows(face, coupon_rate, maturity, frequency)
  times <- sched$times
  cf <- sched$cf

  if (compounding == "continuous") {
    # Price = sum CF_i * exp(-y * t_i)
    disc <- exp(-yield * times)
    price <- sum(cf * disc)

    # Macaulay = (1/P) * sum(t_i * CF_i * exp(-y * t_i))
    mac_dur <- sum(times * cf * disc) / price

    # Modified = Macaulay for continuous compounding
    mod_dur <- mac_dur

    # Convexity = (1/P) * sum(t_i^2 * CF_i * exp(-y * t_i))
    convexity <- sum(times^2 * cf * disc) / price
  } else {
    # Discrete compounding at m times a year, discounting each cash flow
    # at its exact time: DF_i = (1 + y/m)^(-m * t_i)
    m <- if (compounding == "annual") 1 else 2
    y_per <- yield / m
    if (y_per <= -1) {
      cli_abort("{.arg yield} must be above {-100 * m}% with {m} compounding period{?s} a year.")
    }
    disc <- (1 + y_per)^(-m * times)
    price <- sum(cf * disc)

    # Macaulay = (1/P) * sum(t_i * CF_i * DF_i)
    mac_dur <- sum(times * cf * disc) / price

    # Modified = Macaulay / (1 + y/m)
    mod_dur <- mac_dur / (1 + y_per)

    # Convexity = (1/P) * d2P/dy2
    #           = sum(t_i * (t_i + 1/m) * CF_i * DF_i) / (P * (1 + y/m)^2)
    convexity <- sum(times * (times + 1 / m) * cf * disc) /
      (price * (1 + y_per)^2)
  }

  list(
    macaulay_duration = mac_dur,
    modified_duration = mod_dur,
    convexity = convexity,
    price = price
  )
}
