#' Fit Svensson Yield Curve
#'
#' Estimate a Svensson (1994) yield curve model from observed maturity-rate
#' pairs. Extends Nelson-Siegel by adding a second curvature term with its
#' own decay parameter, providing greater flexibility for curves with two
#' humps.
#'
#' Parameters minimise the (weighted) sum of squared rate errors, within the
#' limits below. For given
#' decay parameters the betas are linear and solved exactly by weighted
#' least squares; the decay parameters are found by a dense grid search
#' over 0.01 to 30 years followed by Nelder-Mead refinement. Decay
#' parameters at which the factor loadings are nearly collinear (condition
#' number above 1,000: \eqn{\tau_1} close to \eqn{\tau_2}, or a decay
#' parameter far below the shortest maturity) are excluded, since there the
#' betas explode in offsetting pairs. That limit often binds on US Treasury
#' curves. On the days tested it cost up to 1.5 basis points of root mean
#' squared error. `print()` says when it binds.
#'
#' Large offsetting betas can still occur below the limit, so do not read them as the
#' level, slope and curvature of the curve. Fitted to the 415 month-end US Treasury
#' curves from September 1981 to December 2026 for which all ten yields were published,
#' \eqn{\beta_0}, the rate the formula tends to at infinite maturity, is negative in 52
#' percent of months. The fitted rates are not affected. To follow a curve over time use
#' [yc_slope()] and a long rate from [yc_predict()].
#'
#' The fit does not require \eqn{\tau_1 < \tau_2}. The model is not symmetric
#' in the two humps, because \eqn{\tau_1} also sets the decay of the slope term,
#' so both orders are searched and the closer fit is returned. Look at `tau1`
#' and `tau2` before comparing `beta2` or `beta3` between curves.
#'
#' @param maturities Numeric vector of maturities in years.
#' @param rates Numeric vector of observed yields as decimals.
#' @param tau1_init Numeric. Starting value for the first decay parameter,
#'   added to the search grid. Default is 1.
#' @param tau2_init Numeric. Starting value for the second decay parameter,
#'   added to the search grid. Default is 5. The fit searches the whole
#'   admissible range of both decay parameters (0.01 to 30 years), so the
#'   starting values rarely matter.
#' @param weights Optional numeric vector of weights for each observation.
#'   Must be the same length as `maturities`. If NULL (default), all
#'   observations are equally weighted.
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
#' @return A `yc_curve` object with `method = "svensson"` and `params`
#'   containing `beta0`, `beta1`, `beta2`, `beta3`, `tau1`, and `tau2`.
#'
#' @references
#' Svensson, L.E.O. (1994). Estimating and Interpreting Forward Interest
#' Rates: Sweden 1992--1994. *NBER Working Paper*, 4871.
#' \doi{10.3386/w4871}
#'
#' @export
#' @examples
#' maturities <- c(0.25, 0.5, 1, 2, 3, 5, 7, 10, 20, 30)
#' rates <- c(0.052, 0.050, 0.048, 0.045, 0.043, 0.042, 0.041,
#'            0.040, 0.042, 0.043)
#' fit <- yc_svensson(maturities, rates)
#' fit
yc_svensson <- function(maturities, rates, tau1_init = 1, tau2_init = 5,
                         weights = NULL,
                         type = c("zero", "par", "forward"),
                         date = NULL, compounding = NULL) {
  type <- match.arg(type)
  compounding <- validate_compounding(compounding)
  validate_maturities(maturities)
  validate_rates(rates, length(maturities))
  validate_positive_scalar(tau1_init, "tau1_init")
  validate_positive_scalar(tau2_init, "tau2_init")

  validate_weights(weights, length(maturities))

  if (length(maturities) < 6) {
    cli_warn("Svensson model has 6 parameters; fitting with fewer than 6 data points may be unreliable.")
  }

  validate_date(date)

  # Sort by maturity
  ord <- order(maturities)
  maturities <- maturities[ord]
  rates <- rates[ord]
  if (!is.null(weights)) weights <- weights[ord]

  # Default weights
  w <- if (is.null(weights)) rep(1, length(maturities)) else weights

  # For given (tau1, tau2) the model is linear in the four betas, so the
  # betas are solved exactly by weighted least squares and only the two
  # decay parameters are searched: a dense log-spaced grid over the
  # admissible range (plus the starting values), then Nelder-Mead from the
  # best grid points. Searching the betas numerically instead stalls far
  # from the optimum, because yield-curve sums of squares are tiny (~1e-7)
  # relative to the optimiser's absolute convergence threshold.
  # Decay parameters at which the loadings are near-collinear are excluded
  # (see wls_betas()); if the maturities leave none admissible, fall back
  # to an unrestricted search and warn.
  max_cond <- max_loading_cond
  profile_sse <- function(tau1, tau2) {
    wls_betas(sv_loadings(maturities, tau1, tau2, type), rates, w,
              max_cond)$sse
  }
  profile_u <- function(u) profile_sse(u_to_tau(u[1]), u_to_tau(u[2]))

  clamp <- function(x) min(max(x, tau_bounds[1]), tau_bounds[2])
  log_grid <- sort(unique(c(
    seq(log(tau_bounds[1]), log(tau_bounds[2]), length.out = 41),
    log(clamp(tau1_init)), log(clamp(tau2_init))
  )))
  grid <- expand.grid(lt1 = log_grid, lt2 = log_grid)
  grid <- grid[grid$lt1 != grid$lt2, ]
  eval_grid <- function() {
    mapply(function(a, b) profile_sse(exp(a), exp(b)), grid$lt1, grid$lt2)
  }
  grid$sse <- eval_grid()
  if (all(!is.finite(grid$sse))) {
    max_cond <- Inf
    grid$sse <- eval_grid()
    if (all(!is.finite(grid$sse))) {
      cli_abort("Svensson loadings are rank-deficient at every {.arg tau1}, {.arg tau2}; check {.arg maturities} and {.arg weights}.")
    }
    cli_warn("The maturities do not identify the Svensson decay parameters well; the betas may be unstable.")
  }

  # Start Nelder-Mead from every distinct basin on the grid (its local
  # minima), best first, plus the overall best points. Ties (an exact fit
  # through 4 or fewer points fits almost everywhere) go to the grid point
  # nearest the starting values.
  n_g <- length(log_grid)
  sse_mat <- matrix(Inf, n_g, n_g)
  sse_mat[cbind(match(grid$lt1, log_grid), match(grid$lt2, log_grid))] <- grid$sse
  is_local_min <- function(i, j) {
    v <- sse_mat[i, j]
    if (!is.finite(v)) return(FALSE)
    nb <- sse_mat[max(i - 1, 1):min(i + 1, n_g), max(j - 1, 1):min(j + 1, n_g)]
    v <= min(nb)
  }
  grid$local_min <- mapply(is_local_min, match(grid$lt1, log_grid),
                           match(grid$lt2, log_grid))
  dist_init <- (grid$lt1 - log(clamp(tau1_init)))^2 +
    (grid$lt2 - log(clamp(tau2_init)))^2
  min_sse <- min(grid$sse)
  tie <- grid$sse <= min_sse * (1 + 1e-8) + 1e-30
  grid <- grid[order(!tie, grid$sse, dist_init), ]
  starts <- grid[is.finite(grid$sse) & (grid$local_min | seq_len(nrow(grid)) <= 3), ]
  starts <- starts[seq_len(min(30, nrow(starts))), ]

  best <- list(tau1 = exp(grid$lt1[1]), tau2 = exp(grid$lt2[1]),
               sse = grid$sse[1], converged = TRUE)
  run_nm <- function(u) {
    res <- NULL
    for (restart in 1:4) {
      res <- stats::optim(u, profile_u, method = "Nelder-Mead",
                          control = list(reltol = 1e-12, abstol = 0,
                                         maxit = 4000))
      if (res$convergence == 0) break
      u <- res$par
    }
    res
  }
  for (k in seq_len(nrow(starts))) {
    start_u <- c(tau_to_u(exp(starts$lt1[k])), tau_to_u(exp(starts$lt2[k])))
    if (!is.finite(profile_u(start_u))) next
    res <- run_nm(start_u)
    if (is.finite(res$value) && res$value < best$sse) {
      best <- list(tau1 = u_to_tau(res$par[1]), tau2 = u_to_tau(res$par[2]),
                   sse = res$value, converged = res$convergence == 0)
    }
  }
  if (!best$converged) {
    cli_warn("Svensson optimisation reached its iteration limit. Results may be approximate.")
  }

  tau1 <- best$tau1
  tau2 <- best$tau2
  betas <- wls_betas(sv_loadings(maturities, tau1, tau2, type), rates, w,
                     max_cond)$beta
  beta0 <- betas[1]
  beta1 <- betas[2]
  beta2 <- betas[3]
  beta3 <- betas[4]

  fitted_rates <- sv_rate(maturities, beta0, beta1, beta2, beta3, tau1, tau2,
                          type)

  new_yc_curve(
    maturities = maturities,
    rates = rates,
    type = type,
    method = "svensson",
    params = list(beta0 = beta0, beta1 = beta1, beta2 = beta2,
                  beta3 = beta3, tau1 = tau1, tau2 = tau2),
    fitted = fitted_rates,
    residuals = rates - fitted_rates,
    date = date,
    compounding = compounding
  )
}
