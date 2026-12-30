# Correctness checks against independent calculations (December 2026 audit).
# Each test computes the expected value without the package's own helpers.

us_m <- c(0.25, 0.5, 1, 2, 3, 5, 7, 10, 20, 30)
us_r <- c(0.052, 0.050, 0.048, 0.045, 0.043, 0.042, 0.041, 0.040, 0.042, 0.043)

ns_ref <- function(m, b0, b1, b2, tau) {
  x <- m / tau
  b0 + b1 * (1 - exp(-x)) / x + b2 * ((1 - exp(-x)) / x - exp(-x))
}

# Best NS sum of squares by brute force: for each tau on a fine grid solve
# the betas by ordinary least squares
ns_brute_sse <- function(m, r) {
  taus <- exp(seq(log(0.05), log(30), length.out = 4000))
  min(vapply(taus, function(tau) {
    x <- m / tau
    X <- cbind(1, (1 - exp(-x)) / x, (1 - exp(-x)) / x - exp(-x))
    sum(stats::lm.fit(X, r)$residuals^2)
  }, numeric(1)))
}

# ---- Nelson-Siegel and Svensson fitting ------------------------------------

test_that("yc_nelson_siegel reaches the least-squares optimum on noisy data", {
  set.seed(2026)
  for (i in 1:5) {
    r <- ns_ref(us_m, runif(1, 0.02, 0.06), runif(1, -0.03, 0.03),
                runif(1, -0.03, 0.03), runif(1, 0.5, 5)) +
      rnorm(length(us_m), 0, 3e-4)
    fit <- yc_nelson_siegel(us_m, r)
    # Within 0.1% of the brute-force optimum (the grid is finite)
    expect_lte(sum(fit$residuals^2), ns_brute_sse(us_m, r) * 1.001)
  }
})

test_that("yc_nelson_siegel moves tau off its starting grid (README example)", {
  fit <- yc_nelson_siegel(us_m, us_r)
  expect_lte(sum(fit$residuals^2), ns_brute_sse(us_m, us_r) * 1.001)
  expect_false(fit$params$tau %in% c(0.5, 1, 2, 3, 5, 8, 12))
})

test_that("yc_nelson_siegel recovers known parameters without warnings", {
  r <- ns_ref(us_m, 0.06, -0.02, 0.01, 2)
  expect_no_warning(fit <- yc_nelson_siegel(us_m, r, tau_init = 10))
  expect_equal(fit$params$beta0, 0.06, tolerance = 1e-6)
  expect_equal(fit$params$beta1, -0.02, tolerance = 1e-6)
  expect_equal(fit$params$beta2, 0.01, tolerance = 1e-6)
  expect_equal(fit$params$tau, 2, tolerance = 1e-6)
})

test_that("yc_svensson recovers known parameters without warnings", {
  sv <- function(m) {
    ns_ref(m, 0.05, -0.02, 0.015, 1.5) +
      -0.01 * ((1 - exp(-m / 8)) / (m / 8) - exp(-m / 8))
  }
  expect_no_warning(fit <- yc_svensson(us_m, sv(us_m)))
  expect_lt(max(abs(fit$residuals)), 1e-8)
  # Fitted curve matches the true one between the knots too
  grid <- seq(0.25, 30, by = 0.25)
  expect_lt(max(abs(yc_predict(fit, grid)$rate - sv(grid))), 1e-6)
})

test_that("yc_svensson fits at least as well as Nelson-Siegel on noisy data", {
  set.seed(7)
  for (i in 1:5) {
    r <- us_r + rnorm(length(us_m), 0, 3e-4)
    ns <- yc_nelson_siegel(us_m, r)
    sv <- yc_svensson(us_m, r)
    # Svensson nests Nelson-Siegel
    expect_lte(sum(sv$residuals^2), sum(ns$residuals^2) * (1 + 1e-6))
  }
})

test_that("yc_svensson betas stay economically sensible", {
  set.seed(11)
  for (i in 1:10) {
    r <- us_r + rnorm(length(us_m), 0, 3e-4)
    fit <- yc_svensson(us_m, r)
    betas <- unlist(fit$params[c("beta0", "beta1", "beta2", "beta3")])
    # Near-collinear decay parameters would let betas explode in
    # offsetting pairs (e.g. +0.8 and -0.8 on a 4% curve)
    expect_lt(max(abs(betas)), 0.5)
    expect_gt(abs(log(fit$params$tau1 / fit$params$tau2)), 0.05)
  }
})

test_that("exact fits through few points do not warn about convergence", {
  expect_warning(yc_nelson_siegel(c(1, 2, 5), c(0.04, 0.042, 0.043)),
                 "fewer than 4")
  expect_warning(yc_svensson(c(1, 2, 5, 10), c(0.04, 0.042, 0.043, 0.045)),
                 "fewer than 6")
})

test_that("fitters validate weights", {
  r <- seq(0.04, 0.045, length.out = 6)
  expect_error(yc_nelson_siegel(1:6, r, weights = c(1, NA, 1, 1, 1, 1)),
               "NA")
  expect_error(yc_nelson_siegel(1:6, r, weights = rep(0, 6)), "positive")
  expect_error(yc_svensson(1:6, r, weights = c(1, 1, 1, 1, 1, Inf)), "NA")
})

test_that("weighted fit minimises the weighted sum of squares", {
  w <- c(rep(1, 8), 10, 10)
  fit <- yc_nelson_siegel(us_m, us_r, weights = w)
  wsse <- function(tau) {
    x <- us_m / tau
    X <- cbind(1, (1 - exp(-x)) / x, (1 - exp(-x)) / x - exp(-x))
    sum(stats::lm.wfit(X, us_r, w)$residuals^2 * w)
  }
  best <- min(vapply(exp(seq(log(0.05), log(30), length.out = 4000)), wsse,
                     numeric(1)))
  expect_lte(sum(w * fit$residuals^2), best * 1.001)
})

# ---- Input validation --------------------------------------------------------

test_that("duplicate maturities are rejected where rates are interpolated", {
  expect_error(yc_curve(c(1, 2, 2, 5), c(0.04, 0.041, 0.042, 0.043)),
               "duplicates")
  expect_error(yc_cubic_spline(c(1, 2, 2, 5), c(0.04, 0.041, 0.042, 0.043)),
               "duplicates")
  expect_error(yc_par_to_zero(c(1, 2, 2), c(0.04, 0.041, 0.042)),
               "duplicates")
  # Regression fits accept repeated maturities (several bonds per tenor)
  expect_s3_class(
    yc_nelson_siegel(c(1, 2, 2, 5, 10), c(0.04, 0.041, 0.042, 0.043, 0.044)),
    "yc_curve"
  )
})

test_that("non-finite rates and maturities are rejected", {
  expect_error(yc_curve(c(1, 2), c(0.04, Inf)), "finite")
  expect_error(yc_curve(c(1, Inf), c(0.04, 0.05)), "finite")
})

# ---- Interpolation, extrapolation and forward rates ------------------------

curve5 <- yc_curve(c(1, 2, 5, 10, 30), c(0.045, 0.043, 0.042, 0.040, 0.043))

test_that("log-linear interpolation is linear in log discount factor", {
  # Between 2y and 5y: log DF linear from -0.086 to -0.21
  m <- 3.5
  ldf <- -0.043 * 2 + (m - 2) / 3 * (-0.042 * 5 + 0.043 * 2)
  out <- yc_interpolate(curve5, m, method = "log_linear")$rate
  expect_equal(out, -ldf / m, tolerance = 1e-12)
})

test_that("log-linear interpolation is flat-forward outside the data", {
  # Below the first maturity: forward = first rate, so rate = first rate
  short <- yc_interpolate(curve5, c(0.1, 0.25, 0.5), method = "log_linear")
  expect_equal(short$rate, rep(0.045, 3), tolerance = 1e-12)
  # Beyond the last: the 10y-30y forward is held flat
  f_last <- (0.043 * 30 - 0.040 * 10) / 20
  long <- suppressWarnings(yc_interpolate(curve5, 40, method = "log_linear"))$rate
  expect_equal(long, (0.043 * 30 + f_last * 10) / 40, tolerance = 1e-12)
})

test_that("cubic splines are held flat beyond the data", {
  for (meth in c("natural", "fmm")) {
    sp <- yc_cubic_spline(c(1, 2, 5, 10, 30),
                          c(0.045, 0.043, 0.042, 0.040, 0.043),
                          method = meth)
    expect_warning(late <- yc_predict(sp, c(40, 60)), "longest maturity")
    expect_equal(late$rate, c(0.043, 0.043))
    expect_equal(yc_predict(sp, 0.1)$rate, 0.045)
  }
  expect_equal(suppressWarnings(yc_interpolate(curve5, 60, method = "cubic"))$rate, 0.043)
})

test_that("instantaneous forwards match a numerical derivative", {
  fit <- yc_nelson_siegel(us_m, us_r)
  m <- c(0.5, 2, 7, 15)
  h <- 1e-5
  r <- function(x) yc_predict(fit, x)$rate
  num <- r(m) + m * (r(m + h) - r(m - h)) / (2 * h)
  expect_equal(yc_forward(fit, m)$forward_rate, num, tolerance = 1e-7)

  sp <- yc_cubic_spline(us_m, us_r)
  rs <- function(x) yc_predict(sp, x)$rate
  num_sp <- rs(m) + m * (rs(m + h) - rs(m - h)) / (2 * h)
  expect_equal(yc_forward(sp, m)$forward_rate, num_sp, tolerance = 1e-7)
})

test_that("observed-curve forwards use the data's own segments", {
  fwd <- yc_forward(curve5)$forward_rate
  # At 10y the right segment (10y-30y) applies; at 30y the left one
  expect_equal(fwd[4], 0.040 + 10 * (0.003 / 20))
  expect_equal(fwd[5], 0.043 + 30 * (0.003 / 20))
  # Beyond the data the curve is flat, so forward equals the zero rate
  expect_warning(beyond <- yc_forward(curve5, 40), "longest maturity")
  expect_equal(beyond$forward_rate, 0.043)
})

test_that("rate functions warn on a curve that is not zero rates", {
  par_curve <- yc_curve(c(1, 2, 5), c(0.04, 0.041, 0.042), type = "par")
  expect_warning(yc_forward(par_curve), "zero rates")
  expect_warning(yc_discount(par_curve), "zero rates")
  expect_warning(yc_duration(par_curve), "zero rates")
  expect_warning(yc_carry(par_curve, horizon = 1), "zero rates")
  expect_warning(
    yc_zspread(price = 100, coupon_rate = 0.04, maturity = 2,
               curve = par_curve),
    "zero rates"
  )
})

# ---- Carry -------------------------------------------------------------------

test_that("carry plus roll-down is the exact excess log return", {
  fit <- yc_nelson_siegel(us_m, us_r)
  h <- 0.25
  m <- c(1, 5, 10)
  res <- yc_carry(fit, maturities = m, horizon = h, funding_rate = 0.03)
  r <- function(x) yc_predict(fit, x)$rate
  log_return <- log(exp(-r(m - h) * (m - h)) / exp(-r(m) * m))
  expect_equal(res$total, log_return - 0.03 * h, tolerance = 1e-12)
  # Default funding is the curve's rate at the horizon
  res0 <- yc_carry(fit, maturities = m, horizon = h)
  expect_equal(res0$carry, (r(m) - r(h)) * h, tolerance = 1e-12)
})

# ---- Par and zero rates --------------------------------------------------------

test_that("par and zero conversions invert each other", {
  m <- c(0.25, 0.5, 1, 1.25, 2, 5, 7.5, 30)
  z <- c(0.050, 0.049, 0.048, 0.047, 0.046, 0.044, 0.043, 0.045)
  for (f in 1:2) {
    p <- yc_zero_to_par(m, z, frequency = f)$par_rate
    expect_equal(yc_par_to_zero(m, p, frequency = f)$zero_rate, z,
                 tolerance = 1e-12)
  }
})

test_that("yc_par_to_zero interpolates through the unknown zero rate", {
  # 5y par bond at 4.5% with a 1y zero of 4%: coupons at 1-4y are
  # discounted at zero rates linear between 4% and the 5y zero
  z5 <- yc_par_to_zero(c(1, 5), c(0.04, 0.045))$zero_rate[2]
  z <- approx(c(1, 5), c(0.04, z5), xout = 1:5)$y
  pv <- sum(c(rep(0.045, 4), 1.045) / (1 + z)^(1:5))
  expect_equal(pv, 1, tolerance = 1e-12)
  expect_equal(z5, 0.04523116, tolerance = 1e-6)
})

test_that("short instruments use the money-market convention", {
  # 3-month bill with a 4% semi-annually compounded zero rate
  par <- yc_zero_to_par(0.25, 0.04, frequency = 2)$par_rate
  expect_equal(par, ((1 + 0.02)^0.5 - 1) / 0.25, tolerance = 1e-12)
  expect_no_error(yc_par_to_zero(c(0.25, 0.5, 1, 2), c(0.05, 0.049, 0.048,
                                                       0.046)))
})

test_that("fractional maturities are not truncated", {
  par <- yc_zero_to_par(c(0.5, 1, 1.25, 2), c(0.05, 0.049, 0.048, 0.046),
                        frequency = 2)$par_rate
  expect_false(isTRUE(all.equal(par[2], par[3])))
})

# ---- Spread functions on fitted curves ---------------------------------------

test_that("yc_zspread reads a fitted curve through the model", {
  fit <- yc_nelson_siegel(us_m, us_r)
  t <- seq(0.5, 7, by = 0.5)
  cf <- c(rep(2, length(t) - 1), 102)
  z <- yc_predict(fit, t)$rate
  price <- sum(cf / (1 + z + 0.01)^t)
  res <- yc_zspread(price = price, coupon_rate = 0.04, maturity = 7,
                    curve = fit)
  expect_equal(res$zspread, 0.01, tolerance = 1e-9)
})

test_that("yc_zspread honours the compounding convention", {
  flat <- list(maturities = c(1, 10), rates = c(0.04, 0.04))
  t <- seq(0.5, 5, by = 0.5)
  cf <- c(rep(2.5, 9), 102.5)
  price <- sum(cf * exp(-(0.04 + 0.002) * t))
  res <- yc_zspread(price = price, coupon_rate = 0.05, maturity = 5,
                    curve = flat, compounding = "continuous")
  expect_equal(res$zspread, 0.002, tolerance = 1e-9)
})

# ---- yc_fit and PCA ------------------------------------------------------------

test_that("yc_fit passes the spline type through", {
  fit <- yc_fit(c(1, 2, 5, 10, 30), c(0.045, 0.043, 0.042, 0.040, 0.043),
                method = "cubic_spline", spline_method = "fmm")
  expect_equal(fit$params$spline_method, "fmm")
})

test_that("yc_pca signs follow level, slope and curvature", {
  set.seed(3)
  tenors <- c(1, 2, 5, 10, 30)
  slope_load <- (1 - exp(-tenors / 2)) / (tenors / 2)
  curv_load <- slope_load - exp(-tenors / 2)
  X <- outer(rnorm(200, 0, 1e-3), rep(1, 5)) +
    outer(rnorm(200, 0, 5e-4), -slope_load) +
    outer(rnorm(200, 0, 3e-4), curv_load)
  for (dat in list(X, X[200:1, ], -X)) {
    L <- yc_pca(dat)$loadings
    expect_gt(sum(L[, 1]), 0)
    expect_gt(L[5, 2] - L[1, 2], 0)
    expect_gt(L[3, 3] - (L[1, 3] + L[5, 3]) / 2, 0)
  }
  # Scores keep their meaning: reconstructing the centred data
  p <- yc_pca(X, n_components = 5)
  expect_equal(p$scores %*% t(p$loadings), scale(X, scale = FALSE),
               ignore_attr = TRUE, tolerance = 1e-10)
})

test_that("yc_pca validates its inputs", {
  X <- matrix(rnorm(40), 10, 4)
  expect_error(yc_pca(X, n_components = 0), "positive whole")
  expect_error(yc_pca(X, n_components = 1.5), "positive whole")
  expect_error(yc_pca(data.frame(a = letters[1:5], b = 1:5)), "numeric")
  expect_error(yc_pca(X, scale = NA), "TRUE")
})

test_that("a single-point observed curve is flat", {
  c1 <- yc_curve(5, 0.04)
  expect_equal(suppressWarnings(yc_predict(c1, c(1, 5, 10)))$rate, rep(0.04, 3))
  for (meth in c("linear", "log_linear", "cubic")) {
    expect_equal(suppressWarnings(yc_interpolate(c1, c(1, 10), meth))$rate, c(0.04, 0.04))
  }
  expect_equal(yc_forward(c1)$forward_rate, 0.04)
  expect_equal(suppressWarnings(yc_forward(c1, horizon = 1))$forward_rate, 0.04)
  expect_equal(yc_carry(c1, funding_rate = 0.04)$total, 0)
})
