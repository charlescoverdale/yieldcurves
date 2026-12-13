#' Extract Forward Rates
#'
#' Compute forward rates from a yield curve. Can compute either
#' instantaneous forward rates or forward-forward rates between two tenors.
#'
#' The instantaneous forward rate is derived as:
#' \deqn{f(m) = r(m) + m \cdot r'(m)}
#' and the forward-forward rate from \eqn{t} to \eqn{t + h} as
#' \eqn{[r(t + h)(t + h) - r(t) t] / h}. Both treat the curve's rates as
#' continuously compounded zero rates.
#'
#' For Nelson-Siegel and Svensson curves \eqn{r'(m)} is analytical, and for
#' cubic splines it is the spline's derivative. An observed curve is linear
#' between maturities, so its instantaneous forward rate jumps at each
#' observed maturity: there the slope of the segment to the right is used
#' (the left segment at the longest maturity). Beyond the observed range
#' the curve is flat, so the forward rate equals the zero rate.
#'
#' @param curve A `yc_curve` object.
#' @param maturities Optional numeric vector of maturities at which to
#'   compute forward rates. If NULL, uses the curve's own maturities.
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
  warn_if_not_zero(curve, "yc_forward")

  if (is.null(maturities)) {
    maturities <- curve$maturities
  } else {
    validate_maturities(maturities)
  }

  if (!is.null(horizon)) {
    validate_positive_scalar(horizon, "horizon")
    # Forward-forward rate: f(t, t+h) = [r(t+h)*(t+h) - r(t)*t] / h
    r_t <- yc_predict(curve, maturities)$rate
    r_th <- yc_predict(curve, maturities + horizon)$rate
    fwd <- (r_th * (maturities + horizon) - r_t * maturities) / horizon
  } else {
    # Instantaneous forward: f(t) = r(t) + t * r'(t)
    fwd <- switch(curve$method,
      nelson_siegel = ns_instantaneous_forward(maturities, curve$params),
      svensson = sv_instantaneous_forward(maturities, curve$params),
      cubic_spline = {
        r <- curve$params$splinefun(maturities)
        r + maturities * curve$params$splinefun(maturities, deriv = 1)
      },
      observed = {
        r <- yc_predict(curve, maturities)$rate
        r + maturities * observed_slope(curve$maturities, curve$rates,
                                        maturities)
      }
    )
  }

  data.frame(
    maturity = maturities,
    forward_rate = fwd,
    stringsAsFactors = FALSE
  )
}

#' Nelson-Siegel instantaneous forward rate (analytical)
#' @noRd
ns_instantaneous_forward <- function(m, params) {
  x <- m / params$tau
  params$beta0 + params$beta1 * exp(-x) +
    params$beta2 * x * exp(-x)
}

#' Svensson instantaneous forward rate (analytical)
#' @noRd
sv_instantaneous_forward <- function(m, params) {
  x1 <- m / params$tau1
  x2 <- m / params$tau2
  params$beta0 + params$beta1 * exp(-x1) +
    params$beta2 * x1 * exp(-x1) +
    params$beta3 * x2 * exp(-x2)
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
