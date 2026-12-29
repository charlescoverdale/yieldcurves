#' Convert Par Rates to Zero Rates
#'
#' Bootstrap zero (spot) rates from par (coupon) rates. Each par instrument
#' is a bond issued today at par, paying coupons every `1 / frequency`
#' years counting back from its maturity: when the maturity is not a whole
#' number of coupon periods the first coupon accrues only over the short
#' first period, and an instrument of one period or less pays a single
#' coupon of `par_rate * maturity` with its principal (money-market
#' convention). Zero rates are compounded `frequency` times a year and
#' interpolated linearly between maturities (flat before the first), with
#' each zero rate solved so that its par instrument prices exactly at par.
#'
#' `yc_par_to_zero()` and [yc_zero_to_par()] use the same instruments and
#' interpolation, so each inverts the other.
#'
#' @param maturities Numeric vector of distinct maturities in years.
#' @param par_rates Numeric vector of par rates as decimals.
#' @param frequency Integer. Coupon frequency per year: 1 for annual
#'   (default) or 2 for semi-annual. Also the compounding frequency of the
#'   zero rates: say so when you make a curve from them, as the example does,
#'   or functions that expect continuous compounding will misread them.
#'
#' @return A data frame with columns `maturity` and `zero_rate`.
#'
#' @export
#' @examples
#' maturities <- c(1, 2, 3, 5, 10)
#' par_rates <- c(0.040, 0.042, 0.043, 0.044, 0.045)
#' zeros <- yc_par_to_zero(maturities, par_rates)
#' zeros
#'
#' # The zero rates are compounded once a year: tell the curve
#' curve <- yc_curve(zeros$maturity, zeros$zero_rate, compounding = "annual")
#' yc_discount(curve)
#'
#' # Semi-annual coupons, starting with a 3-month bill
#' yc_par_to_zero(c(0.25, 0.5, 1, 2), c(0.04, 0.041, 0.042, 0.043),
#'                frequency = 2)
yc_par_to_zero <- function(maturities, par_rates, frequency = 1) {
  validate_maturities(maturities)
  validate_unique_maturities(maturities)
  validate_rates(par_rates, length(maturities), "par_rates")
  validate_frequency(frequency)

  ord <- order(maturities)
  maturities <- maturities[ord]
  par_rates <- par_rates[ord]

  n <- length(maturities)
  zero_rates <- numeric(n)

  for (i in seq_len(n)) {
    nodes <- maturities[seq_len(i)]
    known <- zero_rates[seq_len(i - 1)]
    # Price of the i-th par instrument, per unit face, minus par, as a
    # function of its own zero rate (which also enters the interpolation
    # of any coupon dates since the previous maturity)
    excess_price <- function(z) {
      par_bond_value(maturities[i], par_rates[i], nodes, c(known, z),
                     frequency) - 1
    }
    root <- tryCatch(
      stats::uniroot(excess_price, interval = c(-0.5, 1),
                     extendInt = "downX", tol = 1e-14),
      error = function(e) {
        cli_abort(c(
          "No zero rate at {maturities[i]}Y reproduces the par rate of {round(100 * par_rates[i], 2)}%.",
          "i" = "The par rate is too high for the shorter rates in {.arg par_rates}."
        ))
      }
    )
    zero_rates[i] <- root$root
  }
  far <- which(abs(zero_rates - par_rates) > 0.05)
  if (length(far) > 0) {
    i <- far[which.max(abs(zero_rates - par_rates)[far])]
    cli_warn(c(
      "The zero rate at {maturities[i]}Y is {round(100 * zero_rates[i], 1)}%, against a par rate of {round(100 * par_rates[i], 1)}%.",
      "i" = "Gaps this wide do not occur on real curves. Check {.arg par_rates}."
    ))
  }

  data.frame(
    maturity = maturities,
    zero_rate = zero_rates,
    stringsAsFactors = FALSE
  )
}

#' Convert Zero Rates to Par Rates
#'
#' Compute par (coupon) rates from zero (spot) rates. The par rate for
#' maturity \eqn{T} is the coupon rate at which a bond issued today
#' prices at par. Coupons are paid every `1 / frequency` years counting
#' back from \eqn{T}, so a maturity that is not a whole number of coupon
#' periods has a short first coupon period, and a maturity of one period
#' or less pays a single coupon of `par_rate * maturity` with its
#' principal. Zero rates are read as compounded `frequency` times a year
#' and interpolated linearly between maturities (flat before the first).
#' This is the exact inverse of [yc_par_to_zero()].
#'
#' @param maturities Numeric vector of distinct maturities in years.
#' @param zero_rates Numeric vector of zero rates as decimals, compounded
#'   `frequency` times a year. Convert continuously compounded rates `r`
#'   first: `frequency * (exp(r / frequency) - 1)`.
#' @param frequency Integer. Coupon frequency per year: 1 for annual
#'   (default) or 2 for semi-annual.
#'
#' @return A data frame with columns `maturity` and `par_rate`.
#'
#' @export
#' @examples
#' maturities <- c(1, 2, 3, 5, 10)
#' zero_rates <- c(0.040, 0.042, 0.043, 0.044, 0.045)
#' yc_zero_to_par(maturities, zero_rates)
#'
#' # Semi-annual coupons
#' yc_zero_to_par(c(0.5, 1, 2), c(0.04, 0.042, 0.043), frequency = 2)
yc_zero_to_par <- function(maturities, zero_rates, frequency = 1) {
  validate_maturities(maturities)
  validate_unique_maturities(maturities)
  validate_rates(zero_rates, length(maturities), "zero_rates")
  validate_frequency(frequency)

  ord <- order(maturities)
  maturities <- maturities[ord]
  zero_rates <- zero_rates[ord]

  par_rates <- vapply(maturities, function(m) {
    sched <- par_schedule(m, frequency)
    df <- periodic_df(maturities, zero_rates, sched$times, frequency)
    (1 - df[length(df)]) / sum(sched$accrual * df)
  }, numeric(1))

  data.frame(
    maturity = maturities,
    par_rate = par_rates,
    stringsAsFactors = FALSE
  )
}

#' Payment dates and coupon accrual fractions of a par instrument issued
#' today: dates count back from maturity in steps of 1 / frequency; the
#' first coupon accrues from today, so it covers a short period when the
#' maturity is not a whole number of periods
#' @noRd
par_schedule <- function(maturity, frequency) {
  times <- bond_cash_flows(1, 0, maturity, frequency)$times
  accrual <- c(times[1], diff(times))
  list(times = times, accrual = accrual)
}

#' Discount factors at `times` from zero rates compounded `frequency` times
#' a year, interpolated linearly between `nodes` and flat outside them
#' @noRd
periodic_df <- function(nodes, zeros, times, frequency) {
  z <- if (length(nodes) == 1) {
    rep(zeros, length(times))
  } else {
    approx(nodes, zeros, xout = times, rule = 2)$y
  }
  (1 + z / frequency)^(-frequency * times)
}

#' Value per unit face of a par instrument with coupon `rate`
#' @noRd
par_bond_value <- function(maturity, rate, nodes, zeros, frequency) {
  sched <- par_schedule(maturity, frequency)
  df <- periodic_df(nodes, zeros, sched$times, frequency)
  rate * sum(sched$accrual * df) + df[length(df)]
}
