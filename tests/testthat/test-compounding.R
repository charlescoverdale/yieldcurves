# One set of discount factors, written as zero rates under each convention.
# Every function must give the same answer whichever way they are written.
m <- c(0.5, 1, 2, 5, 10, 30)
df <- c(0.980, 0.958, 0.915, 0.800, 0.620, 0.230)
rates <- list(
  continuous  = -log(df) / m,
  annual      = df^(-1 / m) - 1,
  semi_annual = 2 * (df^(-1 / (2 * m)) - 1)
)
curves <- lapply(names(rates), function(b) {
  yc_curve(m, rates[[b]], compounding = b)
})
names(curves) <- names(rates)

test_that("discount factors follow the compounding the curve states", {
  for (b in names(curves)) {
    expect_equal(yc_discount(curves[[b]])$discount_factor, df)
  }
})

test_that("a curve that states nothing is read as before", {
  curve <- yc_curve(m, rates$annual)
  expect_null(curve$compounding)
  expect_equal(yc_discount(curve)$discount_factor, exp(-rates$annual * m))
  expect_equal(yc_discount(curve, compounding = "annual")$discount_factor, df)
  # A curve saved by an earlier version has no such element at all
  old <- curve
  old$compounding <- NULL
  expect_equal(yc_forward(old), yc_forward(curve))
})

test_that("forward rates between two observed maturities use the prices", {
  # 5-year rate 5 years ahead: the prices give 0.62 / 0.80 over 5 years
  growth <- 0.80 / 0.62
  expect_equal(yc_forward(curves$continuous, 5, horizon = 5)$forward_rate,
               log(growth) / 5)
  expect_equal(yc_forward(curves$annual, 5, horizon = 5)$forward_rate,
               growth^(1 / 5) - 1)
  expect_equal(yc_forward(curves$semi_annual, 5, horizon = 5)$forward_rate,
               2 * (growth^(1 / 10) - 1))
})

test_that("a flat curve has forward rates equal to its zero rate", {
  for (b in names(rates)) {
    flat <- yc_curve(m, rep(0.05, 6), compounding = b)
    expect_equal(yc_forward(flat)$forward_rate, rep(0.05, 6))
    expect_equal(yc_forward(flat, c(1, 5), horizon = 2)$forward_rate,
                 rep(0.05, 2))
    expect_equal(suppressWarnings(yc_interpolate(flat, c(0.1, 3, 40), "log_linear"))$rate,
                 rep(0.05, 3))
  }
})

test_that("instantaneous forward rates match the slope of the log price", {
  x <- c(0.5, 1, 2, 3, 5, 7, 10, 20, 30)
  r <- c(5.0, 4.8, 4.5, 4.3, 4.2, 4.15, 4.2, 4.5, 4.4) / 100
  at <- c(1.5, 4, 8, 15, 25)
  k <- c(continuous = Inf, annual = 1, semi_annual = 2)
  log_price <- function(fit, t, b) {
    z <- yc_predict(fit, t)$rate
    if (b == "continuous") -z * t else -k[[b]] * t * log(1 + z / k[[b]])
  }
  for (b in names(k)) {
    for (method in c("nelson_siegel", "svensson", "cubic_spline")) {
      fit <- yc_fit(x, r, method = method, compounding = b)
      expect_identical(fit$compounding, b)
      h <- 1e-4
      slope <- -(log_price(fit, at + h, b) - log_price(fit, at - h, b)) /
        (2 * h)
      own <- if (b == "continuous") slope else k[[b]] * (exp(slope / k[[b]]) - 1)
      expect_equal(yc_forward(fit, at)$forward_rate, own, tolerance = 1e-6)
    }
  }
})

test_that("carry and roll-down are the log return in excess of funding", {
  # Buy the 5-year zero at 0.80, sell it a year later as a 4-year zero
  for (b in names(curves)) {
    curve <- curves[[b]]
    r4 <- yc_predict(curve, 4)$rate
    p4 <- switch(b, continuous = exp(-4 * r4), annual = (1 + r4)^-4,
                 semi_annual = (1 + r4 / 2)^-8)
    res <- yc_carry(curve, 5, horizon = 1)
    # Funded at the one-year rate, which costs 1 / 0.958
    expect_equal(res$total, log(p4 / 0.80) - log(1 / 0.958))
    # A funding rate is read with the curve's compounding
    r1 <- rates[[b]][2]
    expect_equal(yc_carry(curve, 5, horizon = 1, funding_rate = r1), res)
  }
})

test_that("a bond priced off a curve has no Z-spread on that curve", {
  times <- seq(0.5, 10, 0.5)
  cf <- c(rep(2, 19), 102)
  for (b in names(curves)) {
    price <- sum(cf * yc_discount(curves[[b]], times)$discount_factor)
    expect_equal(yc_zspread(price, 0.04, 10, curves[[b]])$zspread, 0,
                 tolerance = 1e-9)
  }
})

test_that("durations follow the compounding the curve states", {
  r <- rates$semi_annual[5]
  d <- yc_duration(curves$semi_annual, 10)
  expect_equal(d$modified_duration, 10 / (1 + r / 2))
  krd <- yc_key_rate_duration(0, 10, curves$semi_annual)
  expect_equal(krd$key_rate_duration, c(0, 0, 0, 10 / (1 + r / 2), 0),
               tolerance = 1e-6)
})

test_that("asking for another compounding than the curve's is an error", {
  curve <- curves$semi_annual
  expect_error(yc_discount(curve, compounding = "annual"), "semi_annual")
  expect_error(yc_duration(curve, compounding = "annual"), "semi_annual")
  expect_error(yc_zspread(95, 0.04, 5, curve, compounding = "annual"),
               "semi_annual")
  expect_error(yc_key_rate_duration(0.04, 5, curve, compounding = "annual"),
               "semi_annual")
  expect_equal(yc_discount(curve, compounding = "semi_annual"),
               yc_discount(curve))
  for (bad in list("monthly", 1, NA, c("annual", "continuous"))) {
    expect_error(yc_curve(m, rates$annual, compounding = bad), "compounding")
  }
})

test_that("converted par rates price their own bonds at par", {
  par_rates <- c(0.0425, 0.0410, 0.0415, 0.0450, 0.0500)
  z <- yc_par_to_zero(c(1, 2, 5, 10, 30), par_rates, frequency = 2)
  curve <- yc_curve(z$maturity, z$zero_rate, compounding = "semi_annual")
  for (i in seq_along(par_rates)) {
    n <- 2 * z$maturity[i]
    cf <- c(rep(50 * par_rates[i], n - 1), 100 + 50 * par_rates[i])
    price <- sum(cf * yc_discount(curve, seq_len(n) / 2)$discount_factor)
    expect_equal(price, 100, tolerance = 1e-9)
  }
})
