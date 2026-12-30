test_that("yc_zspread: zero spread when price equals benchmark PV", {
  curve <- yc_curve(c(1, 2, 5, 10), c(0.04, 0.042, 0.044, 0.045))

  # Price the bond at the benchmark curve (no spread)
  maturity <- 5
  freq <- 2
  step <- 1 / freq
  cf_times <- seq(step, maturity, by = step)
  coupon <- 100 * 0.04 / freq
  cfs <- rep(coupon, length(cf_times))
  cfs[length(cfs)] <- cfs[length(cfs)] + 100

  z <- approx(c(1, 2, 5, 10), c(0.04, 0.042, 0.044, 0.045),
              xout = cf_times, rule = 2)$y
  benchmark_price <- sum(cfs * (1 + z)^(-cf_times))

  result <- yc_zspread(price = benchmark_price, coupon_rate = 0.04,
                        maturity = 5, curve = curve, frequency = 2)
  expect_equal(result$zspread, 0, tolerance = 1e-6)
})

test_that("yc_zspread: positive spread when price is below benchmark", {
  curve <- yc_curve(c(1, 2, 5, 10), c(0.04, 0.042, 0.044, 0.045))

  # Price the bond at the benchmark curve
  maturity <- 5
  freq <- 2
  step <- 1 / freq
  cf_times <- seq(step, maturity, by = step)
  coupon <- 100 * 0.04 / freq
  cfs <- rep(coupon, length(cf_times))
  cfs[length(cfs)] <- cfs[length(cfs)] + 100

  z <- approx(c(1, 2, 5, 10), c(0.04, 0.042, 0.044, 0.045),
              xout = cf_times, rule = 2)$y
  benchmark_price <- sum(cfs * (1 + z)^(-cf_times))

  # Lower price means positive spread
  result <- yc_zspread(price = benchmark_price - 2, coupon_rate = 0.04,
                        maturity = 5, curve = curve, frequency = 2)
  expect_true(result$zspread > 0)
})

test_that("yc_zspread: negative spread when price is above benchmark", {
  curve <- yc_curve(c(1, 2, 5, 10), c(0.04, 0.042, 0.044, 0.045))

  maturity <- 5
  freq <- 2
  step <- 1 / freq
  cf_times <- seq(step, maturity, by = step)
  coupon <- 100 * 0.04 / freq
  cfs <- rep(coupon, length(cf_times))
  cfs[length(cfs)] <- cfs[length(cfs)] + 100

  z <- approx(c(1, 2, 5, 10), c(0.04, 0.042, 0.044, 0.045),
              xout = cf_times, rule = 2)$y
  benchmark_price <- sum(cfs * (1 + z)^(-cf_times))

  result <- yc_zspread(price = benchmark_price + 1, coupon_rate = 0.04,
                        maturity = 5, curve = curve, frequency = 2)
  expect_true(result$zspread < 0)
})

test_that("yc_zspread: model_price matches input price", {
  curve <- yc_curve(c(1, 2, 5, 10), c(0.04, 0.042, 0.044, 0.045))
  result <- yc_zspread(price = 95, coupon_rate = 0.04, maturity = 5,
                        curve = curve, frequency = 2)
  expect_equal(result$model_price, 95, tolerance = 1e-6)
})

test_that("yc_zspread works with annual frequency", {
  curve <- yc_curve(c(1, 2, 5, 10), c(0.04, 0.042, 0.044, 0.045))
  result <- yc_zspread(price = 98, coupon_rate = 0.04, maturity = 5,
                        curve = curve, frequency = 1)
  expect_true(result$zspread > 0)
  expect_equal(result$model_price, 98, tolerance = 1e-6)
})

test_that("yc_zspread accepts list-style curve", {
  curve <- list(maturities = c(1, 2, 5, 10), rates = c(0.04, 0.042, 0.044, 0.045))
  result <- yc_zspread(price = 95, coupon_rate = 0.04, maturity = 5,
                        curve = curve, frequency = 2)
  expect_true(result$zspread > 0)
})

test_that("yc_zspread rejects bad inputs", {
  curve <- yc_curve(c(1, 2, 5), c(0.04, 0.042, 0.044))
  expect_error(yc_zspread(price = -1, coupon_rate = 0.04, maturity = 5,
                           curve = curve), "positive")
  expect_error(yc_zspread(price = 95, coupon_rate = 0.04, maturity = 5,
                           curve = curve, frequency = 4), "frequency")
})

# Key rate duration tests

test_that("yc_key_rate_duration returns correct structure", {
  curve <- yc_curve(c(1, 2, 5, 10, 30), c(0.03, 0.035, 0.04, 0.042, 0.045))
  result <- yc_key_rate_duration(coupon_rate = 0.04, maturity = 10,
                                  curve = curve)
  expect_true(is.data.frame(result))
  expect_true(all(c("tenor", "key_rate_duration") %in% names(result)))
  expect_equal(nrow(result), 5)
})

test_that("yc_key_rate_duration: sum approximates total modified duration", {
  curve <- yc_curve(c(1, 2, 5, 10, 30), c(0.04, 0.042, 0.044, 0.045, 0.046))

  # Price the bond at the curve
  maturity <- 10
  freq <- 2
  step <- 1 / freq
  cf_times <- seq(step, maturity, by = step)
  coupon <- 100 * 0.05 / freq
  cfs <- rep(coupon, length(cf_times))
  cfs[length(cfs)] <- cfs[length(cfs)] + 100
  z <- approx(c(1, 2, 5, 10, 30), c(0.04, 0.042, 0.044, 0.045, 0.046),
              xout = cf_times, rule = 2)$y
  price <- sum(cfs * (1 + z)^(-cf_times))

  krd <- yc_key_rate_duration(coupon_rate = 0.05, maturity = 10,
                               curve = curve, key_rates = c(1, 2, 5, 10, 30))

  # Compute total modified duration via parallel shift
  shift <- 0.0001
  z_up <- z + shift
  price_up <- sum(cfs * (1 + z_up)^(-cf_times))
  total_mod_dur <- -(price_up - price) / (shift * price)

  sum_krd <- sum(krd$key_rate_duration)

  # Bumps partition the curve, so KRDs sum to the parallel-shift duration
  # up to second-order terms in the 1bp shift
  expect_equal(sum_krd, total_mod_dur, tolerance = 1e-3)
})

test_that("yc_key_rate_duration: all values non-negative for standard bond", {
  curve <- yc_curve(c(1, 2, 5, 10, 30), c(0.04, 0.042, 0.044, 0.045, 0.046))
  result <- yc_key_rate_duration(coupon_rate = 0.05, maturity = 10,
                                  curve = curve)
  # For a standard bond, all KRDs should be non-negative
  expect_true(all(result$key_rate_duration >= -0.01))
})

test_that("yc_key_rate_duration: short bond has KRD concentrated at short end", {
  curve <- yc_curve(c(1, 2, 5, 10, 30), c(0.04, 0.042, 0.044, 0.045, 0.046))
  result <- yc_key_rate_duration(coupon_rate = 0.05, maturity = 2,
                                  curve = curve)
  # For a 2Y bond, KRDs at 10Y and 30Y should be near zero
  expect_true(abs(result$key_rate_duration[result$tenor == 10]) < 0.01)
  expect_true(abs(result$key_rate_duration[result$tenor == 30]) < 0.01)
})

test_that("yc_key_rate_duration rejects bad inputs", {
  curve <- yc_curve(c(1, 2, 5), c(0.04, 0.042, 0.044))
  expect_error(yc_key_rate_duration(coupon_rate = 0.04,
                                     maturity = -5, curve = curve), "positive")
  expect_error(yc_key_rate_duration(coupon_rate = 0.04,
                                     maturity = 5, curve = curve,
                                     frequency = 4), "frequency")
})

# Fractional maturities (same fault as #1) and key rate end weighting.
# Reference prices discount each remaining cash flow at its true time,
# counting back from maturity, on annually compounded zero rates.

flat_curve <- function(r = 0.04) {
  list(maturities = c(0.25, 1, 2, 5, 10, 30), rates = rep(r, 6))
}

test_that("yc_zspread: maturity shorter than one coupon period (#1)", {
  # One cash flow, 103 at 0.25y; flat 4% curve; price it at 4.5%
  price <- 103 / 1.045^0.25
  result <- yc_zspread(price = price, coupon_rate = 0.06, maturity = 0.25,
                       curve = flat_curve())
  expect_equal(result$zspread, 0.005, tolerance = 1e-8)
})

test_that("yc_zspread: 0.75 years keeps its short first period (#1)", {
  # Cash flows 3 at 0.25y and 103 at 0.75y, priced at 5% on a 4% curve
  price <- 3 / 1.05^0.25 + 103 / 1.05^0.75
  result <- yc_zspread(price = price, coupon_rate = 0.06, maturity = 0.75,
                       curve = flat_curve())
  expect_equal(result$zspread, 0.01, tolerance = 1e-8)
  expect_equal(result$model_price, price, tolerance = 1e-10)
})

test_that("yc_zspread: principal is paid at maturity, not the last whole period (#1)", {
  # 2.3y annual-coupon bond: cash flows at 0.3, 1.3, 2.3
  t <- c(0.3, 1.3, 2.3)
  price <- sum(c(5, 5, 105) / 1.04^t)
  result <- yc_zspread(price = price, coupon_rate = 0.05, maturity = 2.3,
                       curve = flat_curve(), frequency = 1)
  expect_equal(result$zspread, 0, tolerance = 1e-8)
})

test_that("yc_key_rate_duration: short maturities return results (#1)", {
  for (t in c(0.1, 0.25, 0.75)) {
    expect_no_error(
      yc_key_rate_duration(coupon_rate = 0.06, maturity = t,
                           curve = flat_curve())
    )
  }
})

test_that("yc_key_rate_duration: KRDs sum to parallel-shift duration", {
  # Separate bumps differ from one parallel bump only by second-order
  # (convexity) terms, which scale with the shift; a tiny shift isolates
  # the first-order identity
  curve <- flat_curve()
  shift <- 1e-7
  for (t in c(0.25, 0.75, 2.3, 10, 35)) {
    s <- bond_cash_flows(100, 0.06, t, 2)
    p0 <- sum(s$cf * 1.04^(-s$times))
    p1 <- sum(s$cf * (1.04 + shift)^(-s$times))
    parallel <- -(p1 - p0) / (shift * p0)

    krd <- suppressWarnings(yc_key_rate_duration(coupon_rate = 0.06, maturity = t,
                                                 curve = curve, shift = shift))
    expect_equal(sum(krd$key_rate_duration), parallel, tolerance = 1e-5,
                 info = paste("maturity", t))
  }
})

test_that("yc_key_rate_duration: cash flows before the first key rate load on it", {
  # 0.25y bond: all of its sensitivity sits on the 1y key rate
  krd <- yc_key_rate_duration(coupon_rate = 0.06, maturity = 0.25,
                              curve = flat_curve())
  expected <- 0.25 / 1.04
  expect_equal(krd$key_rate_duration[krd$tenor == 1], expected,
               tolerance = 1e-3)
  expect_equal(sum(abs(krd$key_rate_duration[krd$tenor != 1])), 0)
})

test_that("yc_key_rate_duration rejects bad face and key_rates", {
  expect_error(yc_key_rate_duration(coupon_rate = 0.04, maturity = 5,
                                    curve = flat_curve(), face = -1),
               "face")
  expect_error(yc_key_rate_duration(coupon_rate = 0.04, maturity = 5,
                                    curve = flat_curve(),
                                    key_rates = c(1, 2, 2, 5)),
               "distinct")
  expect_error(yc_key_rate_duration(coupon_rate = 0.04, maturity = 5,
                                    curve = flat_curve(),
                                    key_rates = c(0, 2, 5)),
               "positive")
})
