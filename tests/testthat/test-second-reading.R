# Statements in the help, checked against definitions written out here.

x <- c(0.25, 0.5, 1, 2, 3, 5, 7, 10, 20, 30)

test_that("type = \"forward\" recovers the model behind forward rates", {
  ns <- 0.05 - 0.02 * exp(-x / 2) + 0.02 * (x / 2) * exp(-x / 2)
  fit <- yc_nelson_siegel(x, ns, type = "forward")
  expect_equal(unlist(fit$params),
               c(beta0 = 0.05, beta1 = -0.02, beta2 = 0.02, tau = 2),
               tolerance = 1e-5)
  expect_equal(yc_predict(fit, x)$rate, ns, tolerance = 1e-8)

  sv <- ns + 0.03 * (x / 9) * exp(-x / 9)
  fit <- yc_svensson(x, sv, type = "forward")
  expect_lt(max(abs(fit$residuals)), 1e-6)
  expect_equal(yc_predict(fit, c(4, 15))$rate,
               0.05 - 0.02 * exp(-c(4, 15) / 2) +
                 0.02 * (c(4, 15) / 2) * exp(-c(4, 15) / 2) +
                 0.03 * (c(4, 15) / 9) * exp(-c(4, 15) / 9),
               tolerance = 1e-4)

  # The same parameters give the zero rates: the average forward rate
  zero <- yc_nelson_siegel(x, vapply(x, function(t) {
    integrate(function(u) {
      0.05 - 0.02 * exp(-u / 2) + 0.02 * (u / 2) * exp(-u / 2)
    }, 0, t, rel.tol = 1e-10)$value / t
  }, numeric(1)))
  expect_equal(zero$params$tau, 2, tolerance = 1e-4)
  expect_error(yc_forward(fit), "yc_predict")
})

test_that("rates typed in per cent give a warning", {
  expect_warning(yc_curve(c(1, 2, 5), c(4.5, 4.3, 4.2)), "450%")
  expect_warning(yc_curve(1, 1), "100%")
  expect_no_warning(yc_curve(1:3, c(-0.01, 0.15, 0.29)))
  # Treasury yields of 4 August 2020, as the Treasury prints them
  expect_warning(yc_nelson_siegel(c(0.25, 0.5, 1, 2, 3, 5, 7, 10),
                                  c(0.09, 0.11, 0.14, 0.11, 0.10, 0.19, 0.36, 0.52)), "52%")
  expect_warning(yc_bond_duration(coupon_rate = 0.005, maturity = 10, yield = 0.52),
                 "yield")
  expect_warning(yc_bond_duration(coupon_rate = 5, maturity = 2, yield = 0.04),
                 "coupon_rate")
  expect_warning(yc_bond_duration(coupon_rate = 0.05, maturity = 2, yield = 4),
                 "yield")
  curve <- yc_curve(c(0.25, 1, 5), c(0.04, 0.041, 0.042))
  expect_warning(yc_carry(curve, funding_rate = 4.5), "funding_rate")
  expect_warning(yc_par_to_zero(1, 4.5), "par_rates")
  # Price for 100 nominal, face for 1000
  expect_warning(yc_zspread(100, 0.04, 5, curve, face = 1000),
                 "nominal amount")
})

test_that("yc_forward() says when it goes past the data", {
  curve <- yc_curve(c(1, 5, 10, 30), c(0.04, 0.041, 0.042, 0.043))
  expect_no_warning(yc_forward(curve))
  expect_no_warning(yc_forward(curve, c(5, 20), horizon = 10))
  # The maturities it picks itself stay on the curve
  expect_no_warning(own <- yc_forward(curve, horizon = 10))
  expect_equal(own$maturity, curve$maturities[curve$maturities <= 20])
  expect_equal(own, yc_forward(curve, own$maturity, horizon = 10))
  expect_warning(yc_forward(curve, c(5, 30), horizon = 10), "40Y.*30Y")
  expect_warning(yc_forward(curve, horizon = 40), "longest maturity")
  expect_warning(yc_forward(curve, 40), "longest maturity")
})

test_that("yc_par_to_zero() says when par yields imply an odd zero rate", {
  expect_warning(yc_par_to_zero(c(1, 10, 30), c(0.01, 0.05, 0.12)), "30Y is 3")
  # The highest US yields: 30 September 1981
  expect_no_warning(yc_par_to_zero(c(1, 5, 10, 30), c(0.165, 0.160, 0.158, 0.152), 2))
})

test_that("print() says when the search stopped at a limit", {
  # Zero rates of 18 December 2026: tau is at 30 years
  par <- c(4.42, 4.61, 4.74, 4.81, 4.82, 4.82, 4.88, 4.98, 5.41, 5.37) / 100
  zero <- yc_par_to_zero(x, par, 2)$zero_rate
  expect_message(print(yc_nelson_siegel(x, zero)), "30-year limit")
  # A curve that comes from the formula
  true <- 0.05 - 0.02 * (1 - exp(-x / 2)) / (x / 2)
  expect_no_match(paste(capture.output(print(yc_nelson_siegel(x, true)), type = "message"),
                        collapse = " "), "Read the curve")
  expect_no_match(paste(capture.output(print(yc_curve(x, true)), type = "message"),
                        collapse = " "), "Read the curve")
})

test_that("yc_carry() says when the curve starts long after the horizon", {
  late <- yc_curve(c(2, 5, 10, 30), c(0.045, 0.042, 0.040, 0.043))
  expect_warning(yc_carry(late), "shortest rate: 4.5%")
  expect_no_warning(yc_carry(late, funding_rate = 0.05))
  fit <- yc_nelson_siegel(late$maturities, late$rates)
  expect_warning(yc_carry(fit), "extrapolated")
  expect_no_warning(yc_carry(yc_curve(c(0.25, 5), c(0.05, 0.04))))
})

test_that("yc_slope() returns the spreads its names say", {
  curve <- yc_curve(c(0.25, 2, 5, 10, 30),
                    c(0.030, 0.034, 0.039, 0.041, 0.046))
  expect_equal(yc_slope(curve),
               list(spread_2s10s = 0.007, spread_2s30s = 0.012,
                    spread_5s30s = 0.007, spread_3m10y = 0.011,
                    butterfly_2s5s10s = 0.003))
})

test_that("level, slope and curvature of an observed curve", {
  curve <- yc_curve(c(1, 2, 5, 10), c(0.03, 0.035, 0.041, 0.042))
  expect_equal(yc_level_slope_curvature(curve),
               list(level = 0.037, slope = -0.012, curvature = -0.002))
  two <- yc_level_slope_curvature(yc_curve(c(2, 10), c(0.03, 0.04)))
  expect_equal(two$slope, -0.01)
  expect_identical(two$curvature, NA_real_)
})

test_that("a level the data do not pin down gives a warning", {
  # The Fed's zero rates of 18 December 2026: the published beta0 is 0.003%
  fed <- read.csv(test_path("extracts", "fed-2026-12-18.csv"))
  zero <- unlist(fed[sprintf("SVENY%02d", 1:30)], use.names = FALSE) / 100
  expect_warning(yc_level_slope_curvature(yc_svensson(1:30, zero)),
                 "infinite maturity")
  fit <- yc_nelson_siegel(x, 0.04 - 0.01 * (1 - exp(-x / 2)) / (x / 2))
  expect_no_warning(yc_level_slope_curvature(fit))
})

# Random walks with chosen loadings, columns in order of maturity
walk <- function(shapes, sd, n = 400, noise = 0) {
  set.seed(1)
  out <- 0.04
  for (j in seq_along(sd)) {
    out <- out + outer(cumsum(rnorm(n, 0, sd[j])), shapes[[j]])
  }
  out <- out + rnorm(length(out), 0, noise)
  colnames(out) <- c("1Y", "2Y", "5Y", "10Y", "30Y")
  out
}

test_that("components are named only if the loadings have the shape", {
  level <- rep(1, 5)
  slope <- c(-2, -1, 0, 1, 2)
  hump <- c(-1, 0.5, 1, 0.5, -1)
  p <- yc_pca(diff(walk(list(level, slope, hump), c(6, 2, 1) / 1e3)))
  expect_identical(p$shape, c("level", "slope", "curvature"))
  # A sample in which slope dominates must not call it the level, nor call
  # the level a slope because it comes second
  p <- yc_pca(diff(walk(list(level, slope, hump), c(1, 4, 1) / 1e3)))
  expect_identical(p$shape[1:2], c(NA_character_, NA_character_))
  expect_gt(p$loadings[5, 1], p$loadings[1, 1])
  expect_message(print(p), "PC1: ", fixed = TRUE)
  expect_true(all(is.na(yc_pca(diff(walk(list(level, slope, hump),
                                         c(6, 2, 1) / 1e3, noise = 1e-3)),
                               5)$shape[4:5])))
})

test_that("loadings, scores and shares agree with the covariance matrix", {
  z <- diff(walk(list(rep(1, 5), c(-2, -1, 0, 1, 2)), c(2, 1) / 1e3,
                 noise = 2e-4))
  e <- eigen(cov(z))
  p <- yc_pca(z, n_components = 5)
  expect_equal(p$variance_explained, e$values / sum(e$values))
  expect_equal(abs(unname(p$loadings)), abs(e$vectors), tolerance = 1e-7)
  expect_equal(unname(p$scores),
               unname(scale(z, scale = FALSE) %*% p$loadings))
  e <- eigen(cor(z))
  expect_equal(yc_pca(z, 5, scale = TRUE)$variance_explained, e$values / 5)
  z[, 3] <- 0.04
  expect_error(yc_pca(z, scale = TRUE), "column 3 does not vary")
  expect_s3_class(yc_pca(z), "yc_pca")
})

test_that("key rate durations match a derivative worked out by hand", {
  curve <- yc_curve(c(1, 2, 5, 10, 30), c(0.03, 0.035, 0.04, 0.042, 0.045),
                    compounding = "annual")
  t <- seq(0.5, 10, 0.5)
  cf <- c(rep(2, 19), 102)
  z <- approx(c(1, 2, 5, 10, 30), c(0.03, 0.035, 0.04, 0.042, 0.045), t,
              rule = 2)$y
  price <- sum(cf * (1 + z)^-t)
  # d price / d z_i = -t cf (1 + z)^(-t - 1), weighted by each key rate's hat
  hat <- cbind(pmin(1, pmax(0, 2 - t)),
               pmax(0, pmin(t - 1, (5 - t) / 3)),
               pmax(0, pmin((t - 2) / 3, (10 - t) / 5)),
               pmax(0, pmin((t - 5) / 5, 1)), 0)
  expect_equal(rowSums(hat), rep(1, 20))
  by_hand <- colSums(hat * t * cf * (1 + z)^(-t - 1)) / price
  krd <- yc_key_rate_duration(0.04, 10, curve)
  expect_equal(krd$key_rate_duration, by_hand, tolerance = 1e-6)
  # The size of the bump hardly matters
  big <- yc_key_rate_duration(0.04, 10, curve, shift = 0.01)
  expect_equal(sum(big$key_rate_duration), sum(by_hand), tolerance = 0.005)
})

test_that("charts take the user's titles and share a page", {
  pdf(NULL)
  on.exit(dev.off())
  curve <- yc_curve(x, seq(0.03, 0.05, length.out = 10))
  fit <- yc_nelson_siegel(curve$maturities, curve$rates)
  p <- yc_pca(diff(walk(list(rep(1, 5), c(-2, -1, 0, 1, 2)), c(2, 1) / 1e3,
                        noise = 1e-4)), n_components = 5)
  for (obj in list(curve, fit, p)) {
    expect_no_error(plot(obj, main = "Mine", sub = "s", xlab = "x",
                         ylab = "y", ylim = c(-1, 5)))
  }
  expect_no_error(plot(fit, col = "blue", pch = 1, type = "b", log = "x"))
  par(mfrow = c(1, 2))
  plot(fit)
  first <- par("mfg")[1:2]
  plot(p)
  second <- par("mfg")[1:2]
  expect_identical(list(first, second), list(c(1L, 1L), c(1L, 2L)))
  expect_identical(par("mfrow"), c(1L, 2L))
})

test_that("odd arguments are refused by name", {
  expect_error(yc_curve(1:2, c(0.04, 0.05),
                        date = as.Date(c("2026-01-01", "2026-01-02"))),
               "single")
  for (bad in list(c(1, 2), "2", 4, NA)) {
    expect_error(yc_bond_duration(coupon_rate = 0.04, maturity = 5,
                                  yield = 0.04, frequency = bad), "frequency")
    expect_error(yc_zspread(95, 0.04, 5, yc_curve(1, 0.04), frequency = bad),
                 "frequency")
    expect_error(yc_key_rate_duration(0.04, 5, yc_curve(1, 0.04),
                                      frequency = bad), "frequency")
  }
  expect_error(yc_key_rate_duration(0.04, 5, yc_curve(1, 0.04),
                                    key_rates = c(1, Inf)), "key_rates")
  expect_error(yc_forward(yc_curve(1, 0.04), horizon = Inf), "horizon")
})

test_that("an exact fit prints no error", {
  ns <- 0.05 - 0.02 * (1 - exp(-x / 2)) / (x / 2)
  expect_message(print(yc_cubic_spline(x, ns)), "RMSE: 0 bps")
  expect_message(print(yc_curve(1, 0.04)), "not stated")
  expect_message(print(yc_curve(1, 0.04, compounding = "annual")), "annual")
})

test_that("every function that prices with a curve warns past its longest maturity", {
  m <- c(0.25, 0.5, 1, 2, 3, 5, 7, 10, 20, 30)
  r <- c(0.036, 0.036, 0.035, 0.035, 0.036, 0.037, 0.039, 0.042, 0.048, 0.049)
  curves <- list(
    yc_svensson(m, r, compounding = "continuous"),
    yc_curve(m, r, compounding = "continuous")
  )
  for (curve in curves) {
    expect_warning(yc_predict(curve, 50), "longest maturity")
    expect_warning(yc_discount(curve, 50), "longest maturity")
    expect_warning(yc_duration(curve, 50), "longest maturity")
    expect_warning(yc_zspread(90, 0.05, 50, curve), "longest maturity")
    expect_warning(yc_key_rate_duration(0.05, 50, curve), "longest maturity")
    expect_warning(yc_carry(curve, horizon = 1, maturities = 50), "longest maturity")
    expect_no_warning(yc_zspread(90, 0.05, 30, curve))
    expect_no_warning(yc_discount(curve, c(0.1, 30)))
  }
  expect_warning(yc_zspread(90, 0.05, 50, list(maturities = m, rates = r)), "longest maturity")
})

test_that("a guess at the compounding is said, and only when there is one", {
  for (id in c("continuous", "annual")) rlang::reset_message_verbosity(paste0("yieldcurves_", id))
  curve <- yc_curve(c(1, 5, 10), c(0.04, 0.04, 0.04))
  expect_message(p <- sum(4 * yc_discount(curve, 1:10)$discount_factor) + 100 * yc_discount(curve, 10)$discount_factor,
                 "continuously")
  expect_message(yc_zspread(p, 0.04, 10, curve, frequency = 1), "once a year")
  expect_no_message(yc_discount(curve, compounding = "annual"))
  stated <- yc_curve(c(1, 5, 10), c(0.04, 0.04, 0.04), compounding = "continuous")
  expect_no_message(z <- yc_zspread(p, 0.04, 10, stated, frequency = 1))
  expect_equal(z$zspread, 0, tolerance = 1e-8)
})
