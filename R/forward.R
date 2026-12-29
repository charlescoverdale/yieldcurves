#' Extract Forward Rates
#'
#' Compute forward rates from a yield curve. Can compute either
#' instantaneous forward rates or forward-forward rates between two tenors.
#'
#' The instantaneous forward rate is derived as:
#' \deqn{f(m) = r(m) + m \cdot r'(m)}
#' and the forward-forward rate from \eqn{t} to \eqn{t + h} as
#' \eqn{[r(t + h)(t + h) - r(t) t] / h}. Both formulas are for continuously
#' compounded zero rates, and a curve that does not state its compounding is
#' read that way. If the curve states another (see [yc_curve()]), its rates
#' are converted first and the forward rates are returned with the curve's
#' own compounding, so a flat curve has forward rates equal to its zero rate.
#'
#' For Nelson-Siegel and Svensson curves \eqn{r'(m)} is analytical, and for
#' cubic splines it is the spline's derivative. An observed curve is linear
#' between maturities, so its instantaneous forward rate jumps at each
#' observed maturity: there the slope of the segment to the right is used
#' (the left segment at the longest maturity). Beyond the observed range
#' the curve is flat, so the forward rate equals the zero rate. The function
#' warns when it reads a curve past its longest maturity.
#'
#' @param curve A `yc_curve` object of zero rates. For a curve that already
#'   holds forward rates, use [yc_predict()].
#' @param maturities Optional numeric vector of maturities at which to
#'   compute forward rates. If NULL, uses the curve's own maturities, and with
#'   `horizon` only those that plus the horizon are still on the curve.
#' @param horizon Optional numeric. If provided, computes the forward rate
#'   from each maturity to maturity + horizon (forward-forward rate).
#'
#' @return A data frame with columns `maturity` and `forward_rate`.
#'
#' @export
#' @examples
#' maturities <- c(0.25, 0.5, 1, 2, 5, 10, 30)
#' rates <- c(0.052, 0.050, 0.048, 0.045, 0.042, 0.040, 0.043)
#' fit <- yc_nelson_siegel(maturities, rates)
#' yc_forward(fit)
#' yc_forward(fit, maturities = c(1, 5, 10), horizon = 1)
yc_forward <- function(curve, maturities = NULL, horizon = NULL) {
  validate_yc_curve(curve)
  if (identical(curve$type, "forward")) {
    cli_abort(c(
      "This curve already holds forward rates.",
      "i" = "Read them at any maturity with {.fn yc_predict}."
    ))
  }
  warn_if_not_zero(curve, "yc_forward")
  basis <- curve_compounding(curve, "continuous", given = FALSE)

  if (!is.null(horizon)) validate_positive_scalar(horizon, "horizon")
  ahead <- if (is.null(horizon)) 0 else horizon
  longest <- max(curve$maturities)
  if (is.null(maturities)) {
    maturities <- curve$maturities
    # If the horizon goes past the curve from every maturity, the warning says so
    inside <- maturities + ahead <= longest * (1 + 1e-9)
    if (any(inside)) maturities <- maturities[inside]
  } else {
    validate_maturities(maturities)
  }

  reach <- max(maturities) + ahead
  if (reach > longest * (1 + 1e-9)) {
    cli_warn(c(
      "Forward rates out to {signif(reach, 3)}Y go past the curve's longest maturity, {signif(longest, 3)}Y.",
      "i" = "Beyond it there are no data behind them. Pass shorter {.arg maturities}."
    ))
  }

  if (!is.null(horizon)) {
    # Forward-forward rate: f(t, t+h) = [r(t+h)*(t+h) - r(t)*t] / h
    r_t <- to_continuous(yc_predict(curve, maturities)$rate, basis)
    r_th <- to_continuous(yc_predict(curve, maturities + horizon)$rate, basis)
    fwd <- (r_th * (maturities + horizon) - r_t * maturities) / horizon
  } else {
    # Instantaneous forward: f(t) = r(t) + t * r'(t), with r continuously
    # compounded. `t_slope` is t * r'(t) in the curve's own compounding.
    r <- yc_predict(curve, maturities)$rate
    t_slope <- switch(curve$method,
      nelson_siegel = ns_instantaneous_forward(maturities, curve$params) - r,
      svensson = sv_instantaneous_forward(maturities, curve$params) - r,
      cubic_spline = maturities *
        curve$params$splinefun(maturities, deriv = 1),
      observed = maturities *
        observed_slope(curve$maturities, curve$rates, maturities)
    )
    # d/dr of the conversion to continuous compounding
    conv_slope <- switch(basis,
      continuous  = 1,
      annual      = 1 / (1 + r),
      semi_annual = 1 / (1 + r / 2)
    )
    fwd <- to_continuous(r, basis) + t_slope * conv_slope
  }
  fwd <- from_continuous(fwd, basis)

  data.frame(
    maturity = maturities,
    forward_rate = fwd,
    stringsAsFactors = FALSE
  )
}

#' Nelson-Siegel instantaneous forward rate (analytical)
#' @noRd
ns_instantaneous_forward <- function(m, params) {
  ns_rate(m, params$beta0, params$beta1, params$beta2, params$tau, "forward")
}

#' Svensson instantaneous forward rate (analytical)
#' @noRd
sv_instantaneous_forward <- function(m, params) {
  sv_rate(m, params$beta0, params$beta1, params$beta2, params$beta3,
          params$tau1, params$tau2, "forward")
}

#' Slope of a linearly interpolated, flat-extrapolated curve
#'
#' Inside the observed range the slope of the segment to the right of each
#' point (the left segment at the longest maturity, so the forward rate
#' there reflects the data rather than the flat extension); zero outside
#' the range.
#' @noRd
observed_slope <- function(m_obs, r_obs, m) {
  n <- length(m_obs)
  if (n < 2) return(rep(0, length(m)))
  seg_slope <- diff(r_obs) / diff(m_obs)
  seg <- findInterval(m, m_obs, rightmost.closed = TRUE)
  out <- numeric(length(m))
  inside <- seg >= 1 & seg <= n - 1 & m <= m_obs[n]
  out[inside] <- seg_slope[seg[inside]]
  out
}
