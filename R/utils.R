# Internal validation helpers and Nelson-Siegel factor loadings

#' Validate maturities vector
#' @noRd
validate_maturities <- function(m, arg = "maturities") {
  if (!is.numeric(m)) {
    cli_abort("{.arg {arg}} must be a numeric vector.")
  }
  if (length(m) < 1) {
    cli_abort("{.arg {arg}} must have at least one element.")
  }
  if (any(is.na(m))) {
    cli_abort("{.arg {arg}} must not contain NA values.")
  }
  if (any(!is.finite(m))) {
    cli_abort("{.arg {arg}} must contain only finite values.")
  }
  if (any(m <= 0)) {
    cli_abort("{.arg {arg}} must contain only positive values.")
  }
  invisible(m)
}

#' Validate that maturities are distinct (needed wherever rates are
#' interpolated through the observed points)
#' @noRd
validate_unique_maturities <- function(m, arg = "maturities") {
  if (anyDuplicated(m)) {
    cli_abort(c(
      "{.arg {arg}} must not contain duplicates.",
      "i" = "Duplicated: {.val {unique(m[duplicated(m)])}}."
    ))
  }
  invisible(m)
}

#' Validate fitting weights
#' @noRd
validate_weights <- function(weights, n) {
  if (is.null(weights)) return(invisible(NULL))
  if (!is.numeric(weights) || length(weights) != n) {
    cli_abort("{.arg weights} must be a numeric vector of length {n}.")
  }
  if (anyNA(weights) || any(!is.finite(weights))) {
    cli_abort("{.arg weights} must not contain NA or infinite values.")
  }
  if (any(weights < 0)) {
    cli_abort("{.arg weights} must be non-negative.")
  }
  if (!any(weights > 0)) {
    cli_abort("{.arg weights} must have at least one positive value.")
  }
  invisible(weights)
}

#' Validate rates vector
#' @noRd
validate_rates <- function(r, n, arg = "rates") {
  if (!is.numeric(r)) {
    cli_abort("{.arg {arg}} must be a numeric vector.")
  }
  if (length(r) != n) {
    cli_abort(
      "{.arg {arg}} must have the same length as maturities ({n}), not {length(r)}."
    )
  }
  if (any(is.na(r))) {
    cli_abort("{.arg {arg}} must not contain NA values.")
  }
  if (any(!is.finite(r))) {
    cli_abort("{.arg {arg}} must contain only finite values.")
  }
  warn_if_percent(r, arg)
  invisible(r)
}

#' Warn when a rate of 30% or more suggests per cent typed for a decimal
#'
#' Rates below 1% were normal in 2009 to 2015 and in 2020 and 2021, so a limit
#' of 100% would miss them: 0.52 for 0.52% is read as 52%.
#' @noRd
warn_if_percent <- function(r, arg) {
  if (any(abs(r) >= 0.3)) {
    top <- format(signif(max(abs(r)), 3))
    cli_warn(c(
      "{.arg {arg}} has values as large as {top}, which is read as {signif(100 * max(abs(r)), 3)}%.",
      "i" = "Rates are decimals: 4.5% is {.code 0.045}."
    ))
  }
  invisible(r)
}

#' Validate a single finite rate, such as a coupon or a yield
#' @noRd
validate_rate <- function(x, arg) {
  if (!is.numeric(x) || length(x) != 1 || !is.finite(x)) {
    cli_abort("{.arg {arg}} must be a single finite number.")
  }
  warn_if_percent(x, arg)
  invisible(x)
}

#' Validate an optional curve date
#' @noRd
validate_date <- function(date) {
  if (is.null(date)) return(invisible(NULL))
  if (!inherits(date, "Date") || length(date) != 1 || is.na(date)) {
    cli_abort("{.arg date} must be a single {.cls Date} or NULL.")
  }
  invisible(date)
}

#' Validate a coupon frequency
#' @noRd
validate_frequency <- function(frequency) {
  if (!is.numeric(frequency) || length(frequency) != 1 ||
      !frequency %in% c(1, 2)) {
    cli_abort("{.arg frequency} must be 1 (annual) or 2 (semi-annual).")
  }
  invisible(frequency)
}

#' Validate a yc_curve object
#' @noRd
validate_yc_curve <- function(x, arg = "curve") {
  if (!inherits(x, "yc_curve")) {
    cli_abort("{.arg {arg}} must be a {.cls yc_curve} object.")
  }
  invisible(x)
}

#' Validate positive scalar
#' @noRd
validate_positive_scalar <- function(x, arg = "x") {
  if (!is.numeric(x) || length(x) != 1 || !is.finite(x) || x <= 0) {
    cli_abort("{.arg {arg}} must be a single positive number.")
  }
  invisible(x)
}

#' Nelson-Siegel factor loadings
#'
#' Compute the three NS factor loadings for given maturities and tau. The
#' model starts from the instantaneous forward rate,
#' b0 + b1 exp(-x) + b2 x exp(-x) with x = m / tau, and the zero rate is its
#' average from 0 to m, so the two have the same parameters and different
#' loadings.
#' @param m Numeric vector of maturities.
#' @param tau Decay parameter.
#' @param type Rate type. `"forward"` gives the forward-rate loadings; any
#'   other type the zero-rate loadings.
#' @return Matrix with columns: level, slope, curvature.
#' @noRd
ns_loadings <- function(m, tau, type = "zero") {
  x <- m / tau
  level <- rep(1, length(m))
  if (identical(type, "forward")) {
    slope <- exp(-x)
    curvature <- x * exp(-x)
  } else {
    slope <- (1 - exp(-x)) / x
    curvature <- slope - exp(-x)
  }
  cbind(level = level, slope = slope, curvature = curvature)
}

#' Nelson-Siegel rate computation
#' @noRd
ns_rate <- function(m, beta0, beta1, beta2, tau, type = "zero") {
  L <- ns_loadings(m, tau, type)
  as.numeric(beta0 * L[, 1] + beta1 * L[, 2] + beta2 * L[, 3])
}

#' Svensson factor loadings (adds second hump)
#' @noRd
sv_loadings <- function(m, tau1, tau2, type = "zero") {
  cbind(ns_loadings(m, tau1, type),
        curvature2 = ns_loadings(m, tau2, type)[, "curvature"])
}

#' Svensson rate computation
#' @noRd
sv_rate <- function(m, beta0, beta1, beta2, beta3, tau1, tau2,
                    type = "zero") {
  L <- sv_loadings(m, tau1, tau2, type)
  as.numeric(beta0 * L[, 1] + beta1 * L[, 2] + beta2 * L[, 3] + beta3 * L[, 4])
}

#' Coupon bond cash-flow schedule
#'
#' Coupons fall every `1 / frequency` years counting back from `maturity`,
#' so a bond partway through a coupon period keeps its true (short) first
#' period instead of being rounded to a whole number of periods. The
#' tolerance stops floating-point noise in `maturity * frequency` adding a
#' spurious extra coupon at (almost) time zero.
#' @param face Face value.
#' @param coupon_rate Annual coupon rate as a decimal.
#' @param maturity Time to maturity in years (positive).
#' @param frequency Coupons per year.
#' @return A list with `times` (years, ascending, last equal to `maturity`)
#'   and `cf` (coupon, plus face on the final date).
#' @noRd
bond_cash_flows <- function(face, coupon_rate, maturity, frequency) {
  n <- as.integer(ceiling(maturity * frequency - 1e-9))
  times <- maturity - (rev(seq_len(n)) - 1) / frequency
  cf <- rep(face * coupon_rate / frequency, n)
  cf[n] <- cf[n] + face
  list(times = times, cf = cf)
}

#' Weighted least squares for the linear betas, given the decay parameters
#'
#' Nelson-Siegel and Svensson rates are linear in the betas once the decay
#' parameters are fixed, so the betas have a closed form. Returns the betas
#' and the weighted sum of squared errors, or `sse = Inf` when the loadings
#' (on the positively weighted maturities) are rank-deficient or have a
#' condition number above `max_cond`. Near-collinear loadings (Svensson with
#' tau1 close to tau2, or a decay parameter far below the shortest maturity)
#' let the betas explode in offsetting pairs, so those decay parameters are
#' treated as inadmissible. That can cost a basis point or so of fit.
#' @noRd
wls_betas <- function(X, rates, w, max_cond = Inf) {
  if (is.finite(max_cond)) {
    d <- svd(X[w > 0, , drop = FALSE], nu = 0, nv = 0)$d
    if (length(d) < ncol(X) || d[ncol(X)] <= d[1] / max_cond) {
      return(list(beta = rep(NA_real_, ncol(X)), sse = Inf))
    }
  }
  sw <- sqrt(w)
  qx <- qr(X * sw)
  if (qx$rank < ncol(X)) {
    return(list(beta = rep(NA_real_, ncol(X)), sse = Inf))
  }
  beta <- as.numeric(qr.coef(qx, rates * sw))
  list(beta = beta, sse = sum(w * (rates - as.numeric(X %*% beta))^2))
}

#' Bounds on the decay parameters, in years
#' @noRd
tau_bounds <- c(0.01, 30)

#' Largest admissible condition number of the factor loadings
#' @noRd
max_loading_cond <- 1e3

#' Did the search for the decay parameters stop at one of its limits?
#' @noRd
fit_limit <- function(curve) {
  p <- curve$params
  taus <- switch(curve$method, nelson_siegel = p$tau,
                 svensson = c(p$tau1, p$tau2), NULL)
  if (is.null(taus)) return(NULL)
  if (any(taus > 0.999 * tau_bounds[2])) {
    return(paste0("a decay parameter is at the ", tau_bounds[2], "-year limit of the search"))
  }
  X <- if (curve$method == "svensson") {
    sv_loadings(curve$maturities, p$tau1, p$tau2, curve$type)
  } else {
    ns_loadings(curve$maturities, p$tau, curve$type)
  }
  d <- svd(X, nu = 0, nv = 0)$d
  if (length(d) == ncol(X) && d[1] / d[ncol(X)] > 0.99 * max_loading_cond) {
    return("the terms of the formula are as alike as the search allows")
  }
  NULL
}

#' Map an unconstrained value to a decay parameter inside `tau_bounds`
#' (log-scale logistic), and back
#' @noRd
u_to_tau <- function(u) {
  exp(log(tau_bounds[1]) + diff(log(tau_bounds)) * stats::plogis(u))
}
tau_to_u <- function(tau) {
  # Keep starting points off the bounds, where the logistic is saturated
  # and a simplex cannot move
  p <- (log(tau) - log(tau_bounds[1])) / diff(log(tau_bounds))
  stats::qlogis(min(max(p, 0.01), 0.99))
}

#' Cubic spline through the observed points, held flat beyond them
#'
#' Returns a function of `(x, deriv = 0)` like [stats::splinefun()], but
#' outside the observed maturity range it returns the end rate (and a zero
#' derivative) instead of extrapolating the end cubic, which can run to
#' implausible values within a few years of the last point.
#' @noRd
flat_spline <- function(m, r, method) {
  sfun <- splinefun(m, r, method = method)
  lo <- min(m)
  hi <- max(m)
  r_lo <- r[which.min(m)]
  r_hi <- r[which.max(m)]
  function(x, deriv = 0) {
    out <- sfun(pmin(pmax(x, lo), hi), deriv = deriv)
    if (deriv == 0) {
      out[x < lo] <- r_lo
      out[x > hi] <- r_hi
    } else {
      out[x < lo | x > hi] <- 0
    }
    out
  }
}

#' Warn when a function that needs zero rates is given another rate type
#' @noRd
warn_if_not_zero <- function(curve, fn) {
  if (!identical(curve$type, "zero")) {
    cli_warn(c(
      "{.fn {fn}} treats the curve's rates as zero rates, but this curve holds {curve$type} rates.",
      "i" = "Convert par rates with {.fn yc_par_to_zero} first, and tell the curve how they are compounded (see {.code ?yc_curve})."
    ))
  }
  invisible(curve)
}

#' Zero rates at cash-flow times from a curve argument
#'
#' A `yc_curve` is evaluated with `yc_predict()` (the fitted model, or
#' linear interpolation held flat beyond the ends for an observed curve);
#' a list or data frame of `maturities` and `rates` is interpolated
#' linearly and held flat beyond its ends.
#' @noRd
curve_zero_rates <- function(curve, times, fn) {
  if (inherits(curve, "yc_curve")) {
    warn_if_not_zero(curve, fn)
    return(yc_predict(curve, times)$rate)
  }
  if (!is.list(curve) || is.null(curve$maturities) || is.null(curve$rates)) {
    cli_abort("{.arg curve} must be a {.cls yc_curve} object or a list with {.field maturities} and {.field rates}.")
  }
  validate_maturities(curve$maturities, "curve$maturities")
  validate_unique_maturities(curve$maturities, "curve$maturities")
  validate_rates(curve$rates, length(curve$maturities), "curve$rates")
  warn_past_end(curve, times)
  interp_flat(curve$maturities, curve$rates, times)
}

#' Names of the compounding conventions
#' @noRd
compounding_names <- c("continuous", "annual", "semi_annual")
compounding_words <- c(continuous = "continuously compounded", annual = "compounded once a year",
                       semi_annual = "compounded twice a year")

#' Validate the compounding a user states for a curve
#' @noRd
validate_compounding <- function(compounding) {
  if (is.null(compounding)) return(NULL)
  if (!is.character(compounding) || length(compounding) != 1 ||
      !compounding %in% compounding_names) {
    cli_abort("{.arg compounding} must be NULL or one of {.val {compounding_names}}.")
  }
  compounding
}

#' Compounding to read a curve's rates with
#'
#' A curve that states its compounding is always read that way, and asking
#' for another is an error. Otherwise the argument decides, and failing that
#' the function's own default.
#' @param curve A `yc_curve`, or a plain list of maturities and rates.
#' @param compounding The matched argument.
#' @param given Did the caller pass `compounding`?
#' @noRd
curve_compounding <- function(curve, compounding, given) {
  stated <- if (inherits(curve, "yc_curve")) curve$compounding else NULL
  if (is.null(stated)) {
    if (!given) {
      cli_inform(
        c("i" = "The curve does not say how its rates are compounded. Reading them as {compounding_words[[compounding]]}.",
          "i" = "Set {.arg compounding} in {.fn yc_curve}: the functions have different defaults."),
        .frequency = "once", .frequency_id = paste0("yieldcurves_", compounding)
      )
    }
    return(compounding)
  }
  if (given && !identical(stated, compounding)) {
    cli_abort(c(
      "{.arg compounding} is {.val {compounding}}, but the curve says its rates are {.val {stated}}.",
      "i" = "Leave {.arg compounding} out to use the curve's own."
    ))
  }
  stated
}

#' Convert a rate to continuous compounding, and back
#' @noRd
to_continuous <- function(r, compounding) {
  switch(compounding,
    continuous  = r,
    annual      = log1p(r),
    semi_annual = 2 * log1p(r / 2)
  )
}
from_continuous <- function(r, compounding) {
  switch(compounding,
    continuous  = r,
    annual      = expm1(r),
    semi_annual = 2 * expm1(r / 2)
  )
}

#' Discount factors for zero rates under a compounding convention
#' @noRd
discount_factors <- function(z, t, compounding) {
  switch(compounding,
    annual      = (1 + z)^(-t),
    semi_annual = (1 + z / 2)^(-2 * t),
    continuous  = exp(-z * t)
  )
}

#' Linear interpolation held flat beyond the ends (a single point is a flat
#' curve)
#' @noRd
interp_flat <- function(m_obs, r_obs, x) {
  if (length(m_obs) == 1) return(rep(r_obs, length(x)))
  approx(m_obs, r_obs, xout = x, rule = 2)$y
}
