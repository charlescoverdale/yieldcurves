test_that("yc_interpolate linear works", {
  curve <- yc_curve(c(1, 2, 10), c(0.04, 0.05, 0.06))
  result <- yc_interpolate(curve, c(1.5, 5))
  expect_equal(nrow(result), 2)
  # Linear interpolation: 1.5 should be midpoint of 0.04 and 0.05
  expect_equal(result$rate[1], 0.045, tolerance = 1e-10)
})

test_that("yc_interpolate log_linear works", {
  curve <- yc_curve(c(1, 10), c(0.04, 0.06))
  result <- yc_interpolate(curve, 5, method = "log_linear")
  expect_equal(nrow(result), 1)
  expect_true(result$rate > 0.04 & result$rate < 0.06)
})

test_that("yc_interpolate cubic works", {
  d <- make_us_yields()
  curve <- yc_curve(d$maturities, d$rates)
  result <- yc_interpolate(curve, c(3, 7, 15), method = "cubic")
  expect_equal(nrow(result), 3)
})

test_that("yc_interpolate uses predict for fitted curves", {
  d <- make_us_yields()
  fit <- yc_nelson_siegel(d$maturities, d$rates)
  interp <- yc_interpolate(fit, c(3, 7))
  pred <- yc_predict(fit, c(3, 7))
  expect_equal(interp$rate, pred$rate)
})

test_that("yc_interpolate rejects bad inputs", {
  expect_error(yc_interpolate(list(), c(1, 2)), "yc_curve")
  d <- make_simple_yields()
  curve <- yc_curve(d$maturities, d$rates)
  expect_error(yc_interpolate(curve, c(-1)), "positive")
})

test_that("log-linear interpolation warns on par and forward curves", {
  par <- yc_curve(c(1, 5, 10), c(0.03, 0.04, 0.045), type = "par")
  expect_warning(yc_interpolate(par, 3, method = "log_linear"), "par rates")
  expect_no_warning(yc_interpolate(par, 3, method = "linear"))
  zero <- yc_curve(c(1, 5, 10), c(0.03, 0.04, 0.045))
  expect_no_warning(yc_interpolate(zero, 3, method = "log_linear"))
})

test_that("yc_interpolate warns past the longest maturity", {
  curve <- yc_curve(c(1, 5, 10), c(0.04, 0.045, 0.05), compounding = "continuous")
  for (method in c("linear", "cubic")) {
    expect_warning(x <- yc_interpolate(curve, c(5, 60), method), "The last rate is used")
    expect_equal(x$rate[2], 0.05)
  }
  expect_warning(x <- yc_interpolate(curve, 60, "log_linear"), "The last forward rate is used")
  # 5% to year 10 and then (0.05 * 10 - 0.045 * 5) / 5 = 5.5%
  expect_equal(x$rate, (0.05 * 10 + 0.055 * 50) / 60)
  expect_no_warning(yc_interpolate(curve, c(0.5, 10), "log_linear"))
})
