#' Fit Nelson-Siegel Yield Curve
#'
#' Estimate a Nelson-Siegel (1987) yield curve model from observed
#' maturity-rate pairs. The model decomposes the yield curve into three
#' factors: level, slope, and curvature.
#'
#' The Nelson-Siegel model is:
#' \deqn{r(m) = \beta_0 + \beta_1 \frac{1 - e^{-m/\tau}}{m/\tau} +
#' \beta_2 \left(\frac{1 - e^{-m/\tau}}{m/\tau} - e^{-m/\tau}\right)}
#'
#' Parameters minimise the (weighted) sum of squared rate errors, within the
#' limits below. For a
#' given \eqn{\tau} the betas are linear and solved exactly by weighted
#' least squares; \eqn{\tau} is found by a dense grid search over 0.01 to
#' 30 years followed by a one-dimensional refinement. Values of
#' \eqn{\tau} at which the factor loadings are nearly collinear (condition
#' number above 1,000, typically \eqn{\tau} far below the shortest
#' maturity) are excluded, since there the betas explode in offsetting
#' pairs. On US Treasury curves \eqn{\tau} reaches the 30-year limit in about one
#' month in eight; a longer search would fit better there, usually by less than
#' one basis point of root mean squared error. `print()` says when a limit binds.
#' Large offsetting betas can still occur below the limits, so do not read the
#' parameters one by one.
#'
#' @param maturities Numeric vector of maturities in years.
#' @param rates Numeric vector of observed yields as decimals.
#' @param tau_init Numeric. Starting value for the decay parameter tau,
#'   added to the search grid. Default is 1. The fit searches the whole
#'   admissible range of tau (0.01 to 30 years), so this rarely matters.
#' @param weights Optional numeric vector of weights for each observation.
#'   Must be the same length as `maturities`. Useful for emphasising
#'   liquid tenors. If NULL (default), all observations are equally weighted.
#' @param type Character. Rate type: `"zero"` (default), `"par"`, or
#'   `"forward"` (instantaneous forward rates). The model has one formula for
#'   zero rates and another, with the same parameters, for forward rates;
#'   `type = "forward"` fits the second. It has none for par rates: for them
#'   the zero-rate formula is only a smoothing device, and the parameters are
#'   not the model's.
#' @param date Optional Date for the curve.
#' @param compounding How the rates are compounded: `"continuous"`,
#'   `"annual"`, or `"semi_annual"`. Default is `NULL`, not stated. The fit is
#'   the same either way; the functions that use the curve need it (see
#'   [yc_curve()]).
#'
#' @return A `yc_curve` object with `method = "nelson_siegel"` and
#'   `params` containing `beta0`, `beta1`, `beta2`, and `tau`.
#'
#' @references
#' Nelson, C.R. and Siegel, A.F. (1987). Parsimonious Modeling of Yield
#' Curves. *The Journal of Business*, 60(4), 473--489.
#' \doi{10.1086/296409}
#'
#' @export
#' @examples
#' maturities <- c(0.25, 0.5, 1, 2, 3, 5, 7, 10, 20, 30)
#' rates <- c(0.052, 0.050, 0.048, 0.045, 0.043, 0.042, 0.041,
#'            0.040, 0.042, 0.043)
#' fit <- yc_nelson_siegel(maturities, rates)
#' fit
yc_nelson_siegel <- function(maturities, rates, tau_init = 1,
                              weights = NULL,
                              type = c("zero", "par", "forward"),
                              date = NULL, compounding = NULL) {
  type <- match.arg(type)
  compounding <- validate_compounding(compounding)
  validate_maturities(maturities)
  validate_rates(rates, length(maturities))
  validate_positive_scalar(tau_init, "tau_init")

  validate_weights(weights, length(maturities))

  if (length(maturities) < 4) {
    cli_warn("Nelson-Siegel model has 4 parameters; fitting with fewer than 4 data points may be unreliable.")
  }

  validate_date(date)

  # Sort by maturity
  ord <- order(maturities)
  maturities <- maturities[ord]
  rates <- rates[ord]
  if (!is.null(weights)) weights <- weights[ord]

  # Default weights
  w <- if (is.null(weights)) rep(1, length(maturities)) else weights

  # For a given tau the model is linear in (beta0, beta1, beta2), so the
  # betas are solved exactly by weighted least squares and only tau is
  # searched: a dense log-spaced grid over the admissible range (plus
  # tau_init), then a one-dimensional refinement around the best point.
  # Searching the betas numerically instead stalls far from the optimum,
  # because yield-curve sums of squares are tiny (~1e-7) relative to the
  # optimiser's absolute convergence threshold.
  # Values of tau at which the loadings are near-collinear are excluded
  # (see wls_betas()); if the maturities leave no admissible tau, fall back
  # to an unrestricted search and warn.
  max_cond <- max_loading_cond
  profile_sse <- function(tau) {
    wls_betas(ns_loadings(maturities, tau, type), rates, w, max_cond)$sse
  }

  log_grid <- sort(unique(c(
    seq(log(tau_bounds[1]), log(tau_bounds[2]), length.out = 121),
    log(min(max(tau_init, tau_bounds[1]), tau_bounds[2]))
  )))
  grid_sse <- vapply(exp(log_grid), profile_sse, numeric(1))
  if (all(!is.finite(grid_sse))) {
    max_cond <- Inf
    grid_sse <- vapply(exp(log_grid), profile_sse, numeric(1))
    if (all(!is.finite(grid_sse))) {
      cli_abort("Nelson-Siegel loadings are rank-deficient at every {.arg tau}; check {.arg maturities} and {.arg weights}.")
    }
    cli_warn("The maturities do not identify the Nelson-Siegel decay parameter well; the betas may be unstable.")
  }
  # Ties (an exact fit through 3 or fewer points fits at every tau) go to
  # the grid point nearest tau_init
  ties <- which(grid_sse <= min(grid_sse) * (1 + 1e-8) + 1e-30)
  i <- ties[which.min(abs(log_grid[ties] - log(tau_init)))]
  # Refine between the admissible neighbours of the best grid point
  lo <- if (i > 1 && is.finite(grid_sse[i - 1])) log_grid[i - 1] else log_grid[i]
  hi <- if (i < length(log_grid) && is.finite(grid_sse[i + 1])) {
    log_grid[i + 1]
  } else {
    log_grid[i]
  }
  tau <- exp(log_grid[i])
  if (hi > lo) {
    opt <- stats::optimize(
      function(lt) min(profile_sse(exp(lt)), .Machine$double.xmax),
      c(lo, hi), tol = 1e-10
    )
    if (opt$objective <= grid_sse[i]) tau <- exp(opt$minimum)
  }

  betas <- wls_betas(ns_loadings(maturities, tau, type), rates, w,
                     max_cond)$beta
  beta0 <- betas[1]
  beta1 <- betas[2]
  beta2 <- betas[3]

  fitted_rates <- ns_rate(maturities, beta0, beta1, beta2, tau, type)

  new_yc_curve(
    maturities = maturities,
    rates = rates,
    type = type,
    method = "nelson_siegel",
    params = list(beta0 = beta0, beta1 = beta1, beta2 = beta2, tau = tau),
    fitted = fitted_rates,
    residuals = rates - fitted_rates,
    date = date,
    compounding = compounding
  )
}
