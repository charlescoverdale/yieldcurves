#' Z-Spread
#'
#' Compute the Z-spread (zero-volatility spread) for a bond. The Z-spread
#' is the constant spread added to each zero rate on the benchmark curve
#' that makes the discounted cash flows equal the market price.
#'
#' @param price Numeric. Market price of the bond.
#' @param coupon_rate Numeric. Annual coupon rate as a decimal.
#' @param maturity Numeric. Time to maturity in years. Need not be a whole
#'   number of coupon periods: coupons fall every `1 / frequency` years
#'   counting back from `maturity`, so the first remaining coupon may be
#'   less than one period away.
#' @param curve Either a `yc_curve` of zero rates, evaluated with
#'   [yc_predict()] at each cash-flow time, or a list/data frame with
#'   components `maturities` and `rates`, interpolated linearly and held
#'   flat beyond its ends.
#' @param face Numeric. Face value of the bond. Default is 100.
#' @param frequency Integer. Coupon frequency per year: 1 for annual or
#'   2 for semi-annual (default).
#' @param compounding Character. Compounding convention of the curve's zero
#'   rates, and of the spread added to them: `"annual"` (default),
#'   `"semi_annual"`, or `"continuous"`.
#'
#' @return A list with components `zspread` (the Z-spread as a decimal),
#'   `price` (the input price), and `model_price` (the price implied by the
#'   curve with the Z-spread applied).
#'
#' @export
#' @examples
#' # Create a benchmark curve
#' curve <- yc_curve(c(0.5, 1, 2, 5, 10), c(0.03, 0.035, 0.04, 0.042, 0.045))
#'
#' # A bond priced below par (positive Z-spread)
#' yc_zspread(price = 95, coupon_rate = 0.04, maturity = 5,
#'            curve = curve, frequency = 2)
yc_zspread <- function(price, coupon_rate, maturity, curve,
                        face = 100, frequency = 2,
                        compounding = c("annual", "semi_annual",
                                        "continuous")) {
  compounding <- match.arg(compounding)
  if (!is.numeric(price) || length(price) != 1 || !is.finite(price) || price <= 0) {
    cli_abort("{.arg price} must be a single positive number.")
  }
  if (!is.numeric(coupon_rate) || length(coupon_rate) != 1 || !is.finite(coupon_rate)) {
    cli_abort("{.arg coupon_rate} must be a single numeric value.")
  }
  if (!is.numeric(maturity) || length(maturity) != 1 || !is.finite(maturity) || maturity <= 0) {
    cli_abort("{.arg maturity} must be a single positive number.")
  }
  if (!is.numeric(face) || length(face) != 1 || !is.finite(face) || face <= 0) {
    cli_abort("{.arg face} must be a single positive number.")
  }
  if (!frequency %in% c(1, 2)) {
    cli_abort("{.arg frequency} must be 1 (annual) or 2 (semi-annual).")
  }

  # Cash flows on the true remaining payment dates
  sched <- bond_cash_flows(face, coupon_rate, maturity, frequency)
  cf_times <- sched$times
  cfs <- sched$cf

  # Benchmark zero rates at the cash-flow times
  z_rates <- curve_zero_rates(curve, cf_times, "yc_zspread")

  # Find spread s such that sum(CF_i * DF(z_i + s, t_i)) = price
  obj <- function(s) {
    sum(cfs * discount_factors(z_rates + s, cf_times, compounding)) - price
  }

  result <- uniroot(obj, interval = c(-0.05, 0.50), tol = 1e-12,
                     extendInt = "yes")
  zs <- result$root

  # Verify model price
  model_price <- sum(cfs * discount_factors(z_rates + zs, cf_times,
                                            compounding))

  list(
    zspread = zs,
    price = price,
    model_price = model_price
  )
}

#' Key Rate Durations
#'
#' Compute key rate durations by bumping the yield curve at specific tenors.
#' Each bump is triangular: the full shift is applied at the key rate tenor
#' and linearly interpolated to zero at adjacent key rate tenors. The bump
#' for the shortest key rate is flat below that tenor, and the bump for the
#' longest is flat beyond it, so the key rate durations sum to the duration
#' for a parallel shift of the whole curve.
#'
#' @param coupon_rate Numeric. Annual coupon rate as a decimal.
#' @param maturity Numeric. Time to maturity in years. Need not be a whole
#'   number of coupon periods: coupons fall every `1 / frequency` years
#'   counting back from `maturity`, so the first remaining coupon may be
#'   less than one period away.
#' @param curve Either a `yc_curve` of zero rates, evaluated with
#'   [yc_predict()] at each cash-flow time, or a list/data frame with
#'   components `maturities` and `rates`, interpolated linearly and held
#'   flat beyond its ends.
#' @param key_rates Numeric vector of key rate tenors in years.
#'   Default is `c(1, 2, 5, 10, 30)`.
#' @param shift Numeric. Size of the rate bump in decimal (default 0.0001,
#'   i.e. 1 basis point).
#' @param face Numeric. Face value. Default is 100.
#' @param frequency Integer. Coupon frequency: 1 (annual) or 2
#'   (semi-annual, default).
#' @param compounding Character. Compounding convention of the curve's zero
#'   rates, and of the bump: `"annual"` (default), `"semi_annual"`, or
#'   `"continuous"`.
#'
#' @return A data frame with columns `tenor` and `key_rate_duration`.
#'
#' @export
#' @examples
#' curve <- yc_curve(c(1, 2, 5, 10, 30), c(0.03, 0.035, 0.04, 0.042, 0.045))
#' yc_key_rate_duration(coupon_rate = 0.04, maturity = 10,
#'                      curve = curve, key_rates = c(1, 2, 5, 10, 30))
yc_key_rate_duration <- function(coupon_rate, maturity, curve,
                                  key_rates = c(1, 2, 5, 10, 30),
                                  shift = 0.0001, face = 100,
                                  frequency = 2,
                                  compounding = c("annual", "semi_annual",
                                                  "continuous")) {
  compounding <- match.arg(compounding)
  if (!is.numeric(coupon_rate) || length(coupon_rate) != 1 || !is.finite(coupon_rate)) {
    cli_abort("{.arg coupon_rate} must be a single numeric value.")
  }
  if (!is.numeric(maturity) || length(maturity) != 1 || !is.finite(maturity) || maturity <= 0) {
    cli_abort("{.arg maturity} must be a single positive number.")
  }
  if (!is.numeric(key_rates) || length(key_rates) < 1 ||
      anyNA(key_rates) || any(key_rates <= 0) || anyDuplicated(key_rates)) {
    cli_abort("{.arg key_rates} must be a vector of distinct positive tenors.")
  }
  if (!is.numeric(shift) || length(shift) != 1 || !is.finite(shift) || shift <= 0) {
    cli_abort("{.arg shift} must be a single positive number.")
  }
  if (!is.numeric(face) || length(face) != 1 || !is.finite(face) || face <= 0) {
    cli_abort("{.arg face} must be a single positive number.")
  }
  if (!frequency %in% c(1, 2)) {
    cli_abort("{.arg frequency} must be 1 (annual) or 2 (semi-annual).")
  }

  key_rates <- sort(key_rates)

  # Cash flows on the true remaining payment dates
  sched <- bond_cash_flows(face, coupon_rate, maturity, frequency)
  cf_times <- sched$times
  cfs <- sched$cf
  n <- length(cf_times)

  # Base zero rates at the cash-flow times
  z_base <- curve_zero_rates(curve, cf_times, "yc_key_rate_duration")

  # Helper: price bond given zero rates at cf_times
  price_bond <- function(z) {
    sum(cfs * discount_factors(z, cf_times, compounding))
  }

  # Compute base price from the curve
  base_price <- price_bond(z_base)

  krd <- numeric(length(key_rates))

  n_kr <- length(key_rates)
  for (k in seq_along(key_rates)) {
    kr <- key_rates[k]

    # Triangular bump: 1 at this key rate, falling linearly to 0 at the
    # adjacent key rates. Below the first key rate and above the last the
    # bump is flat at 1, so the bumps sum to 1 at every cash-flow time and
    # the key rate durations add up to the parallel-shift duration.
    bump <- numeric(n)
    if (k == 1) {
      bump[cf_times <= kr] <- 1
    } else {
      kr_left <- key_rates[k - 1]
      left <- cf_times > kr_left & cf_times <= kr
      bump[left] <- (cf_times[left] - kr_left) / (kr - kr_left)
    }
    if (k == n_kr) {
      bump[cf_times > kr] <- 1
    } else {
      kr_right <- key_rates[k + 1]
      right <- cf_times > kr & cf_times < kr_right
      bump[right] <- (kr_right - cf_times[right]) / (kr_right - kr)
    }

    # Compute bumped price
    z_bumped <- z_base + bump * shift
    price_up <- price_bond(z_bumped)

    # Key rate duration = -(1/P) * dP/dr
    krd[k] <- -(price_up - base_price) / (shift * base_price)
  }

  data.frame(
    tenor = key_rates,
    key_rate_duration = krd,
    stringsAsFactors = FALSE
  )
}
