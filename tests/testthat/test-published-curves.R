# The Federal Reserve Board staff and the ECB publish the parameters of their
# Svensson curves together with the rates they imply. The extracts are cut
# from their files by data-raw/make_test_extracts.R.

published_svensson <- function(p, m, rates) {
  new_yc_curve(m, rates, "zero", "svensson",
               params = list(beta0 = p[["BETA0"]] / 100,
                             beta1 = p[["BETA1"]] / 100,
                             beta2 = p[["BETA2"]] / 100,
                             beta3 = p[["BETA3"]] / 100,
                             tau1 = p[["TAU1"]], tau2 = p[["TAU2"]]),
               fitted = rates, residuals = 0 * rates,
               compounding = "continuous")
}

test_that("the Fed's curve of 18 December 2026 is reproduced", {
  fed <- read.csv(test_path("extracts", "fed-2026-12-18.csv"))
  m <- 1:30
  zero <- unlist(fed[sprintf("SVENY%02d", m)], use.names = FALSE) / 100
  forward <- unlist(fed[sprintf("SVENF%02d", m)], use.names = FALSE) / 100
  par <- unlist(fed[sprintf("SVENPY%02d", m)], use.names = FALSE) / 100

  # From the published parameters (file rounded to 0.01 basis points)
  curve <- published_svensson(fed, m, zero)
  expect_equal(yc_predict(curve, m)$rate, zero, tolerance = 1e-5)
  expect_equal(yc_forward(curve)$forward_rate, forward, tolerance = 1e-5)
  half <- seq(0.5, 30, 0.5)
  semi <- 2 * (exp(yc_predict(curve, half)$rate / 2) - 1)
  expect_equal(yc_zero_to_par(half, semi, 2)$par_rate[2 * m], par,
               tolerance = 1e-5)
  # The one-year forward rates are published with semi-annual compounding
  semi_curve <- yc_curve(half, semi, compounding = "semi_annual")
  one_year <- unlist(fed[c("SVEN1F01", "SVEN1F04", "SVEN1F09")],
                     use.names = FALSE) / 100
  expect_equal(yc_forward(semi_curve, c(1, 4, 9), horizon = 1)$forward_rate,
               one_year, tolerance = 1e-4)

  # From the published zero rates alone: the fit finds the same curve
  fit <- yc_svensson(m, zero, compounding = "continuous")
  expect_lt(max(abs(fit$residuals)), 1e-6)
  expect_lt(max(abs(yc_forward(fit)$forward_rate - forward)), 5e-5)
})

test_that("the ECB's curve of 23 December 2026 is reproduced", {
  ecb <- read.csv(test_path("extracts", "ecb-2026-12-23.csv"))
  v <- setNames(ecb$value, ecb$key)
  curve <- published_svensson(as.list(v), c(0.25, 30), c(0.03, 0.03))
  expect_equal(yc_predict(curve, c(0.25, 1, 5, 10, 20, 30))$rate,
               unname(v[c("SR_3M", "SR_1Y", "SR_5Y", "SR_10Y", "SR_20Y",
                          "SR_30Y")]) / 100, tolerance = 1e-9)
  expect_equal(yc_forward(curve, c(1, 5, 10, 30))$forward_rate,
               unname(v[c("IF_1Y", "IF_5Y", "IF_10Y", "IF_30Y")]) / 100,
               tolerance = 1e-9)
})
