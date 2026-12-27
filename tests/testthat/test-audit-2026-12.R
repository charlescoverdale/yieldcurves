# Each test pins a fault found in the December 2026 audit.

test_that("bond functions refuse missing and infinite inputs", {
  curve <- yc_curve(c(1, 5, 10), c(0.03, 0.04, 0.045))
  for (bad in c(NA_real_, Inf)) {
    expect_error(yc_bond_duration(coupon_rate = bad, maturity = 5, yield = 0.04),
                 "coupon_rate")
    expect_error(yc_bond_duration(coupon_rate = 0.04, maturity = bad, yield = 0.04),
                 "maturity")
    expect_error(yc_bond_duration(coupon_rate = 0.04, maturity = 5, yield = bad),
                 "yield")
    expect_error(yc_bond_duration(bad, 0.04, 5, 0.04), "face")
    expect_error(yc_zspread(bad, 0.04, 5, curve), "price")
    expect_error(yc_zspread(100, bad, 5, curve), "coupon_rate")
    expect_error(yc_zspread(100, 0.04, bad, curve), "maturity")
    expect_error(yc_key_rate_duration(0.04, bad, curve), "maturity")
    expect_error(yc_key_rate_duration(bad, 5, curve), "coupon_rate")
    expect_error(yc_key_rate_duration(0.04, 5, curve, shift = bad), "shift")
  }
})

test_that("yields that leave no discount factor are refused", {
  # (yields this size also give the warning about per cent)
  suppressWarnings({
    expect_error(yc_bond_duration(coupon_rate = 0.04, maturity = 5,
                                  yield = -2.5), "above -200%")
    expect_error(yc_bond_duration(coupon_rate = 0.04, maturity = 5, yield = -1,
                                  compounding = "annual"), "above -100%")
  })
  # Negative yields themselves are fine: a 5-year zero at -0.5%
  b <- yc_bond_duration(coupon_rate = 0, maturity = 5, yield = -0.005,
                        compounding = "annual")
  expect_equal(b$price, 100 * 0.995^-5)
})

test_that("yc_par_to_zero() names the par rate that has no solution", {
  # Two coupons of 90% already discount to more than par at any final rate
  expect_error(yc_par_to_zero(1:3, c(0.02, 0.02, 0.90)), "3Y.*90%")
})

test_that("yc_pca() refuses data that do not vary", {
  expect_error(yc_pca(matrix(0.043, 10, 3)), "does not vary")
  one <- cbind(0.04, 0.05, seq(0.01, 0.05, length.out = 10))
  expect_equal(yc_pca(one)$variance_explained[1], 1)
})

test_that("log-linear interpolation warns on par and forward curves", {
  par <- yc_curve(c(1, 5, 10), c(0.03, 0.04, 0.045), type = "par")
  expect_warning(yc_interpolate(par, 3, method = "log_linear"), "par rates")
  expect_no_warning(yc_interpolate(par, 3, method = "linear"))
  zero <- yc_curve(c(1, 5, 10), c(0.03, 0.04, 0.045))
  expect_no_warning(yc_interpolate(zero, 3, method = "log_linear"))
})
