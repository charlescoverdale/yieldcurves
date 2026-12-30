# A zero-coupon bond, where the answers are known from its maturity and its yield

zero <- function(maturity, yield, ...) yc_bond_duration(coupon_rate = 0, maturity = maturity, yield = yield, ...)

test_that("a zero-coupon bond has a duration equal to its maturity", {
  for (compounding in c("annual", "semi_annual", "continuous")) {
    for (maturity in c(1, 5, 10)) {
      expect_equal(zero(maturity, 0.04, compounding = compounding)$macaulay_duration, maturity)
    }
  }
})

test_that("modified duration divides by one period's yield", {
  expect_equal(zero(10, 0.05, compounding = "continuous")$modified_duration, 10)
  expect_equal(zero(10, 0.05, compounding = "annual")$modified_duration, 10 / 1.05)
  expect_equal(zero(10, 0.06, compounding = "semi_annual")$modified_duration, 10 / 1.03)
})

test_that("convexity is the second derivative of the price", {
  expect_equal(zero(10, 0.04, compounding = "continuous")$convexity, 100)
  expect_equal(zero(10, 0.05, compounding = "annual")$convexity, 10 * 11 / 1.05^2)
  expect_equal(zero(10, 0.06, compounding = "semi_annual")$convexity, 10 * 10.5 / 1.03^2)
})
