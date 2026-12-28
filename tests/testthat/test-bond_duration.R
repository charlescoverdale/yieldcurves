test_that("yc_bond_duration returns correct structure", {
  result <- yc_bond_duration(face = 100, coupon_rate = 0.05, maturity = 2,
                              yield = 0.04, frequency = 2)
  expect_type(result, "list")
  expect_true(all(c("macaulay_duration", "modified_duration", "convexity",
                     "price") %in% names(result)))
})

test_that("yc_bond_duration: hand-computed 2Y 5% at 4% semi-annual", {
  # 2-year, 5% coupon, semi-annual, yield = 4%

  # 4 periods, coupon = 2.5, face = 100
  # CF: 2.5, 2.5, 2.5, 102.5
  # y_per = 0.02
  # PV factors: 1/1.02, 1/1.02^2, 1/1.02^3, 1/1.02^4
  # times: 0.5, 1.0, 1.5, 2.0
  pv1 <- 2.5 / 1.02
  pv2 <- 2.5 / 1.02^2
  pv3 <- 2.5 / 1.02^3
  pv4 <- 102.5 / 1.02^4

  price_expected <- pv1 + pv2 + pv3 + pv4
  mac_expected <- (0.5 * pv1 + 1.0 * pv2 + 1.5 * pv3 + 2.0 * pv4) / price_expected
  mod_expected <- mac_expected / 1.02

  # Convexity: sum(t*(t+0.5)*CF/(1+y/2)^i) / (P * (1+y/2)^2)
  conv_expected <- (0.5 * 1.0 * pv1 + 1.0 * 1.5 * pv2 +
                      1.5 * 2.0 * pv3 + 2.0 * 2.5 * pv4) / (price_expected * 1.02^2)

  result <- yc_bond_duration(face = 100, coupon_rate = 0.05, maturity = 2,
                              yield = 0.04, frequency = 2)

  expect_equal(result$price, price_expected, tolerance = 1e-6)
  expect_equal(result$macaulay_duration, mac_expected, tolerance = 1e-6)
  expect_equal(result$modified_duration, mod_expected, tolerance = 1e-6)
  expect_equal(result$convexity, conv_expected, tolerance = 1e-6)
})

test_that("yc_bond_duration: zero coupon is just maturity", {
  result <- yc_bond_duration(face = 100, coupon_rate = 0, maturity = 5,
                              yield = 0.04, frequency = 2)
  expect_equal(result$macaulay_duration, 5, tolerance = 1e-6)
})

test_that("yc_bond_duration: annual compounding", {
  result <- yc_bond_duration(face = 100, coupon_rate = 0.06, maturity = 3,
                              yield = 0.05, frequency = 1,
                              compounding = "annual")
  expect_true(result$macaulay_duration > 0)
  expect_true(result$modified_duration < result$macaulay_duration)
  expect_true(result$price > 100) # coupon > yield means premium bond
})

test_that("yc_bond_duration: continuous compounding", {
  result <- yc_bond_duration(face = 100, coupon_rate = 0.05, maturity = 2,
                              yield = 0.04, frequency = 2,
                              compounding = "continuous")
  expect_true(result$macaulay_duration > 0)
  # For continuous, modified = macaulay
  expect_equal(result$macaulay_duration, result$modified_duration, tolerance = 1e-10)
})

test_that("yc_bond_duration: higher coupon means lower duration", {
  d1 <- yc_bond_duration(face = 100, coupon_rate = 0.02, maturity = 10,
                          yield = 0.04, frequency = 2)
  d2 <- yc_bond_duration(face = 100, coupon_rate = 0.08, maturity = 10,
                          yield = 0.04, frequency = 2)
  expect_true(d1$macaulay_duration > d2$macaulay_duration)
})

test_that("yc_bond_duration rejects bad inputs", {
  expect_error(yc_bond_duration(face = -100, coupon_rate = 0.05, maturity = 2,
                                 yield = 0.04), "positive")
  expect_error(yc_bond_duration(face = 100, coupon_rate = "a", maturity = 2,
                                 yield = 0.04), "coupon_rate")
  expect_error(yc_bond_duration(face = 100, coupon_rate = 0.05, maturity = 2,
                                 yield = 0.04, frequency = 4), "frequency")
})

# Regression tests for #1: maturities that are not a whole number of coupon
# periods. Reference values discount each remaining cash flow at its true
# time, counting back from maturity.

test_that("yc_bond_duration: 0.25 years left is one final payment (#1)", {
  # Only cash flow is 103 in a quarter of a year, 4% semi-annual
  result <- yc_bond_duration(coupon_rate = 0.06, maturity = 0.25, yield = 0.04)
  price_expected <- 103 / 1.02^0.5
  expect_equal(result$price, price_expected, tolerance = 1e-10)
  expect_equal(result$macaulay_duration, 0.25, tolerance = 1e-10)
  expect_equal(result$modified_duration, 0.25 / 1.02, tolerance = 1e-10)
  expect_equal(result$convexity, 0.25 * 0.75 / 1.02^2, tolerance = 1e-10)
})

test_that("yc_bond_duration: short maturities never return price 0 or NaN (#1)", {
  for (t in c(0.01, 0.1, 0.2, 0.25, 0.3)) {
    for (comp in c("semi_annual", "annual", "continuous")) {
      result <- yc_bond_duration(coupon_rate = 0.06, maturity = t,
                                  yield = 0.04, compounding = comp)
      expect_true(result$price > 100, info = paste(t, comp))
      expect_equal(result$macaulay_duration, t, tolerance = 1e-10,
                   info = paste(t, comp))
    }
  }
})

test_that("yc_bond_duration: 0.75 years keeps its short first period (#1)", {
  # Cash flows: 3 at 0.25y, 103 at 0.75y
  pv1 <- 3 / 1.02^0.5
  pv2 <- 103 / 1.02^1.5
  price_expected <- pv1 + pv2
  mac_expected <- (0.25 * pv1 + 0.75 * pv2) / price_expected

  result <- yc_bond_duration(coupon_rate = 0.06, maturity = 0.75, yield = 0.04)
  expect_equal(result$price, price_expected, tolerance = 1e-10)
  expect_equal(result$macaulay_duration, mac_expected, tolerance = 1e-10)

  # Reporter's reference price
  expect_equal(result$price, 102.9559, tolerance = 1e-4)
})

test_that("yc_bond_duration: continuous compounding uses true dates (#1)", {
  pv1 <- 3 * exp(-0.04 * 0.25)
  pv2 <- 103 * exp(-0.04 * 0.75)
  price_expected <- pv1 + pv2

  result <- yc_bond_duration(coupon_rate = 0.06, maturity = 0.75, yield = 0.04,
                              compounding = "continuous")
  expect_equal(result$price, price_expected, tolerance = 1e-10)
  expect_equal(result$macaulay_duration,
               (0.25 * pv1 + 0.75 * pv2) / price_expected, tolerance = 1e-10)
})

test_that("yc_bond_duration: frequency sets the coupon schedule", {
  # Annual coupons, semi-annual compounded yield: 6 at 1y, 106 at 2y
  pv1 <- 6 / 1.02^2
  pv2 <- 106 / 1.02^4
  price_expected <- pv1 + pv2

  annual <- yc_bond_duration(coupon_rate = 0.06, maturity = 2, yield = 0.04,
                              frequency = 1)
  semi <- yc_bond_duration(coupon_rate = 0.06, maturity = 2, yield = 0.04,
                            frequency = 2)
  expect_equal(annual$price, price_expected, tolerance = 1e-10)
  expect_equal(annual$macaulay_duration,
               (1 * pv1 + 2 * pv2) / price_expected, tolerance = 1e-10)
  expect_false(isTRUE(all.equal(annual$price, semi$price)))
})

test_that("yc_bond_duration: floating-point noise adds no extra coupon", {
  exact <- yc_bond_duration(coupon_rate = 0.06, maturity = 1, yield = 0.04)
  noisy_low <- yc_bond_duration(coupon_rate = 0.06, maturity = 0.7 + 0.1 + 0.2,
                                 yield = 0.04)
  noisy_high <- yc_bond_duration(coupon_rate = 0.06, maturity = 1 + 1e-14,
                                  yield = 0.04)
  expect_equal(noisy_low$price, exact$price, tolerance = 1e-10)
  expect_equal(noisy_high$price, exact$price, tolerance = 1e-10)
})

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
