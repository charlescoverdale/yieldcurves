# Figures and numbers for the yieldcurves paper.
#
# Draws six figures into paper/figures and saves every number the paper
# quotes in paper/rj_submit/numbers.rds, which the paper reads: no figure in the text is
# typed by hand. Statements made in words are checked with stopifnot() at the
# end. The data come from paper/get_data.R. Run from the package root:
#   Rscript paper/make_figures.R

suppressPackageStartupMessages({
  devtools::load_all(".", quiet = TRUE)
  library(ggplot2)
  library(showtext)
  library(scales)
})

font_add("HelveticaNeue",
         regular = "/System/Library/Fonts/Helvetica.ttc",
         bold = "/System/Library/Fonts/Helvetica.ttc",
         italic = "/System/Library/Fonts/Helvetica.ttc")
showtext_auto()
showtext_opts(dpi = 300)

fig_dir <- "paper/figures"
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
out <- list()

ok_blue   <- "#0072B2"
ok_orange <- "#E69F00"
ok_green  <- "#009E73"
ok_red    <- "#D55E00"
ok_purple <- "#CC79A7"
ok_sky    <- "#56B4E9"
ok_grey   <- "#999999"

fam <- "HelveticaNeue"

theme_wp <- function(base_size = 10) {
  theme_bw(base_size = base_size, base_family = fam) +
    theme(
      plot.title = element_blank(),
      plot.subtitle = element_blank(),
      plot.caption = element_blank(),
      panel.border = element_blank(),
      panel.grid.minor = element_blank(),
      panel.grid.major.x = element_blank(),
      panel.grid.major.y = element_line(linewidth = 0.25, colour = "grey85"),
      axis.line = element_line(linewidth = 0.35, colour = "grey25"),
      axis.ticks = element_line(linewidth = 0.35, colour = "grey25"),
      axis.ticks.length = unit(2.5, "pt"),
      axis.text = element_text(size = base_size, colour = "grey20"),
      axis.title = element_text(size = base_size, colour = "grey20"),
      legend.position = "bottom",
      legend.title = element_blank(),
      legend.text = element_text(size = base_size - 1, family = fam),
      legend.key.height = unit(10, "pt"),
      legend.key.width = unit(22, "pt"),
      legend.spacing.x = unit(10, "pt"),
      legend.margin = margin(4, 0, 0, 0),
      plot.margin = margin(6, 10, 6, 6)
    )
}

save_fig <- function(name, p, height = 3.2) {
  ggsave(file.path(fig_dir, paste0(name, ".pdf")), p, width = 5.5,
         height = height, device = cairo_pdf)
}
one_row <- guides(colour = guide_legend(nrow = 1), linetype = guide_legend(nrow = 1))
years <- function(x) format(x, drop0trailing = TRUE, trim = TRUE)
log_years <- scale_x_log10(breaks = c(0.25, 0.5, 1, 2, 5, 10, 30), labels = years)
pct <- function(x) paste0(x, "%")

# ---------------------------------------------------------------------------
# Data: constant maturity Treasury yields. These are par yields with two
# coupons a year, so each curve is converted to zero rates first.
# ---------------------------------------------------------------------------
ids <- c("DGS3MO", "DGS6MO", "DGS1", "DGS2", "DGS3", "DGS5", "DGS7",
         "DGS10", "DGS20", "DGS30")
mats <- c(0.25, 0.5, 1, 2, 3, 5, 7, 10, 20, 30)
read_series <- function(id) {
  x <- read.csv(file.path("paper/data", paste0(id, ".csv")))
  setNames(x[!is.na(x[[id]]), ], c("date", id))
}
series <- setNames(lapply(ids, read_series), ids)
# The Treasury published no 30-year rate from 18 February 2002 to 8 February
# 2006. FRED has values for those days, estimated from the 20-year rate.
gap <- series$DGS30$date >= "2002-02-18" & series$DGS30$date <= "2006-02-08"
stopifnot(sum(gap) > 900)
series$DGS30 <- series$DGS30[!gap, ]
par_wide <- Reduce(function(a, b) merge(a, b, by = "date"), series)
par_wide <- par_wide[order(par_wide$date), ]
dates <- as.Date(par_wide$date)
par_rates <- as.matrix(par_wide[ids]) / 100

month <- function(d) as.integer(format(d, "%Y")) * 12L +
  as.integer(format(d, "%m"))
# The last day of each month, and the latest day. A month whose data stop
# part-way (February 2002) has no month end.
last_day <- !duplicated(month(dates), fromLast = TRUE) &
  (as.integer(format(dates, "%d")) >= 22 | dates == max(dates))
m_dates <- dates[last_day]
m_par <- par_rates[last_day, ]
to_zero <- function(r) yc_par_to_zero(mats, r, frequency = 2)$zero_rate
m_zero <- t(apply(m_par, 1, to_zero))
colnames(m_zero) <- years(mats)
continuous <- function(r) 2 * log(1 + r / 2)
rmse_bp <- function(fit) 1e4 * sqrt(mean(fit$residuals^2))

n <- length(m_dates)
now <- m_dates[n]
zero_now <- m_zero[n, ]
out$now <- now
out$months <- n
out$first_month <- m_dates[1]

# ---------------------------------------------------------------------------
# Figure 1 and Table 1: Nelson-Siegel and Svensson on the latest curve, and
# the Federal Reserve Board's own zero-coupon curve for the same day
# ---------------------------------------------------------------------------
ns <- yc_nelson_siegel(mats, zero_now, date = now, compounding = "semi_annual")
sv <- yc_svensson(mats, zero_now, date = now, compounding = "semi_annual")
out$ns <- ns$params
out$sv <- sv$params
out$ns_rmse <- rmse_bp(ns)
out$sv_rmse <- rmse_bp(sv)

fed <- read.csv("paper/data/fed_zero_curve.csv")
fed_now <- fed[fed$Date == as.character(now), ]
stopifnot(nrow(fed_now) == 1)
fed_zero <- unlist(fed_now[sprintf("SVENY%02d", 1:30)], use.names = FALSE)

at <- c(1, 2, 3, 5, 7, 10, 20, 30)
out$compare <- data.frame(
  maturity = at,
  ns = 100 * continuous(yc_predict(ns, at)$rate),
  sv = 100 * continuous(yc_predict(sv, at)$rate),
  fed = fed_zero[at]
)

grid <- exp(seq(log(0.25), log(30), length.out = 200))
line <- function(fit, label) {
  data.frame(maturity = grid, series = label,
             rate = 100 * continuous(yc_predict(fit, grid)$rate))
}
keys <- c("Nelson-Siegel", "Svensson", "Federal Reserve Board")
df <- rbind(line(ns, keys[1]), line(sv, keys[2]),
            data.frame(maturity = 1:30, series = keys[3], rate = fed_zero))
df$series <- factor(df$series, keys)
p <- ggplot(df, aes(maturity, rate)) +
  geom_line(aes(colour = series, linetype = series), linewidth = 0.8) +
  geom_point(data = data.frame(maturity = mats,
                               rate = 100 * continuous(zero_now)),
             colour = "grey20", size = 2, alpha = 0.85) +
  scale_colour_manual(values = setNames(c(ok_blue, ok_red, ok_green), keys)) +
  scale_linetype_manual(values = setNames(c("solid", "longdash", "dotted"),
                                          keys)) +
  log_years + scale_y_continuous(labels = pct) +
  labs(x = "Maturity (years, log scale)", y = "Zero rate") +
  one_row + theme_wp()
save_fig("fig1_ns_svensson", p)

# ---------------------------------------------------------------------------
# Checks: the Federal Reserve Board's curves on the last day of each year
# ---------------------------------------------------------------------------
check_day <- function(g) {
  zero <- unlist(g[sprintf("SVENY%02d", 1:30)], use.names = FALSE) / 100
  fwd <- unlist(g[sprintf("SVENF%02d", 1:30)], use.names = FALSE) / 100
  par <- unlist(g[sprintf("SVENPY%02d", 1:30)], use.names = FALSE) / 100
  # The published parameters, through the package's formulas
  curve <- new_yc_curve(1:30, zero, "zero", "svensson", params = list(
    beta0 = g$BETA0 / 100, beta1 = g$BETA1 / 100, beta2 = g$BETA2 / 100,
    beta3 = g$BETA3 / 100, tau1 = g$TAU1, tau2 = g$TAU2),
    compounding = "continuous")
  half <- seq(0.5, 30, 0.5)
  semi <- 2 * (exp(yc_predict(curve, half)$rate / 2) - 1)
  par_own <- yc_zero_to_par(half, semi, 2)$par_rate[2 * (1:30)]
  # The published zero rates, fitted from scratch
  fit <- yc_svensson(1:30, zero, compounding = "continuous")
  1e4 * c(zero = max(abs(yc_predict(curve, 1:30)$rate - zero)),
          fwd = max(abs(yc_forward(curve)$forward_rate - fwd)),
          par = max(abs(par_own - par)),
          fit_zero = max(abs(fit$residuals)),
          fit_fwd = max(abs(yc_forward(fit)$forward_rate - fwd)))
}
check <- t(sapply(seq_len(nrow(fed)), function(i) check_day(fed[i, ])))
out$fed_years <- nrow(fed)
out$fed_first <- as.integer(substr(fed$Date[1], 1, 4))
out$fed_check <- apply(check, 2, max)
out$fed_hard <- check_day(read.csv("paper/data/fed_1991-12-03.csv"))
# Every tenth day, from paper/fed_check.R: how often a forward rate is out by more
tenth <- read.csv("paper/data/fed_check.csv")
out$fed_tenth <- c(days = nrow(tenth), over = 100 * mean(tenth$forward > 0.4),
                   median = median(tenth$forward), worst = max(tenth$forward))

# USD 1 in 25 years: the package, and a yield halfway between 20 and 30 years,
# against the staff's curve. Typical (median) gap in per cent, for the README
gap25 <- t(sapply(fed$Date, function(d) {
  i <- match(d, as.character(dates))
  if (is.na(i)) return(c(NA, NA))
  staff <- exp(-25 * fed$SVENY25[fed$Date == d] / 100)
  fit <- yc_svensson(mats, to_zero(par_rates[i, ]), compounding = "semi_annual")
  100 * abs(c(yc_discount(fit, 25)$discount_factor,
              (1 + mean(par_rates[i, 9:10]) / 2)^-50) / staff - 1)
}))
gap25 <- gap25[!is.na(gap25[, 1]), ]
out$gap25 <- c(n = nrow(gap25), fit = median(gap25[, 1]), quick = median(gap25[, 2]))

# ---------------------------------------------------------------------------
# How well the data pin down the level: every month-end curve
# ---------------------------------------------------------------------------
beta0 <- t(apply(m_zero, 1, function(r) {
  c(sv = yc_svensson(mats, r)$params$beta0,
    ns = yc_nelson_siegel(mats, r)$params$beta0)
}))
out$level <- list(sv_negative = mean(beta0[, "sv"] < 0),
                  ns_negative = mean(beta0[, "ns"] < 0),
                  sv_range = range(beta0[, "sv"]))

# ---------------------------------------------------------------------------
# Figure 2: spot and forward rates from the Svensson fit
# ---------------------------------------------------------------------------
g2 <- seq(0.25, 30, length.out = 300)
keys <- c("Zero rate", "Instantaneous forward rate")
df <- rbind(data.frame(maturity = g2, series = keys[1],
                       rate = 100 * yc_predict(sv, g2)$rate),
            data.frame(maturity = g2, series = keys[2],
                       rate = 100 * yc_forward(sv, g2)$forward_rate))
df$series <- factor(df$series, keys)
p <- ggplot(df, aes(maturity, rate, colour = series, linetype = series)) +
  geom_line(linewidth = 0.8) +
  scale_colour_manual(values = setNames(c(ok_blue, ok_red), keys)) +
  scale_linetype_manual(values = setNames(c("solid", "longdash"), keys)) +
  scale_x_continuous(breaks = seq(0, 30, 5)) +
  scale_y_continuous(labels = pct) +
  labs(x = "Maturity (years)", y = "Rate") + one_row + theme_wp()
save_fig("fig2_forward", p)
z <- 100 * yc_predict(sv, g2)$rate
f <- 100 * yc_forward(sv, g2)$forward_rate
out$peak_zero <- c(maturity = g2[which.max(z)], rate = max(z))
out$peak_fwd <- c(maturity = g2[which.max(f)], rate = max(f))
out$fwd30 <- tail(f, 1)
out$fed_fwd30 <- fed_now$SVENF30
out$fwd5y5y <- 100 * yc_forward(sv, 5, horizon = 5)$forward_rate

# ---------------------------------------------------------------------------
# Figure 3: principal components of monthly changes in zero rates. Months
# with a missing maturity are dropped, and a change is used only between two
# consecutive months.
# ---------------------------------------------------------------------------
changes <- diff(m_zero)[diff(month(m_dates)) == 1, ]
pca <- yc_pca(changes)
levels_pca <- yc_pca(m_zero)
recent <- yc_pca(diff(m_zero[m_dates >= as.Date("2018-12-01"), ]))
out$pca_n <- nrow(changes)
out$pca <- pca$variance_explained
out$pca_loadings <- pca$loadings
out$pca_levels <- levels_pca$variance_explained
out$pca_recent <- recent$variance_explained
# One to ten years only, from the yields as published, as in the README
mid <- Reduce(function(a, b) merge(a, b, by = "date"),
              series[c("DGS1", "DGS2", "DGS3", "DGS5", "DGS7", "DGS10")])
mid <- mid[order(mid$date), ]
mid <- mid[mid$date >= "1976-06-01" & mid$date <= "2026-11-30", ]
mid <- mid[!duplicated(substr(mid$date, 1, 7), fromLast = TRUE), ]
stopifnot(all(diff(month(as.Date(mid$date))) == 1))
out$pca_mid <- yc_pca(diff(as.matrix(mid[-1])))$variance_explained
keys <- sprintf("PC%d (%s, %.1f%%)", 1:3, pca$shape,
                100 * pca$variance_explained)
df <- do.call(rbind, lapply(1:3, function(j) {
  data.frame(maturity = mats, loading = pca$loadings[, j], series = keys[j])
}))
df$series <- factor(df$series, keys)
p <- ggplot(df, aes(maturity, loading, colour = series, linetype = series)) +
  geom_hline(yintercept = 0, linewidth = 0.3, colour = "grey60") +
  geom_line(linewidth = 0.8) + geom_point(size = 2) +
  scale_colour_manual(values = setNames(c(ok_blue, ok_red, ok_green), keys)) +
  scale_linetype_manual(values = setNames(c("solid", "longdash", "dotted"),
                                          keys)) +
  log_years + labs(x = "Maturity (years, log scale)", y = "Loading") +
  one_row + theme_wp() + theme(legend.key.width = unit(16, "pt"),
                               legend.spacing.x = unit(4, "pt"))
save_fig("fig3_pca", p)

# ---------------------------------------------------------------------------
# Figure 4: modified duration at the curve's own yields, both semi-annual
# ---------------------------------------------------------------------------
m4 <- 1:30
half <- seq(0.5, 30, 0.5)
par_curve <- yc_zero_to_par(half, yc_predict(sv, half)$rate, 2)$par_rate[2 * m4]
zero_yield <- yc_predict(sv, m4)$rate
zero_dur <- vapply(m4, function(m) {
  yc_bond_duration(coupon_rate = 0, maturity = m,
                   yield = zero_yield[m])$modified_duration
}, numeric(1))
par_dur <- vapply(m4, function(m) {
  yc_bond_duration(coupon_rate = par_curve[m], maturity = m,
                   yield = par_curve[m])$modified_duration
}, numeric(1))
keys <- c("Zero-coupon bond", "Par bond, two coupons a year")
df <- rbind(data.frame(maturity = m4, duration = zero_dur, series = keys[1]),
            data.frame(maturity = m4, duration = par_dur, series = keys[2]))
df$series <- factor(df$series, keys)
p <- ggplot(df, aes(maturity, duration, colour = series, linetype = series)) +
  geom_line(linewidth = 0.8) +
  scale_colour_manual(values = setNames(c(ok_blue, ok_red), keys)) +
  scale_linetype_manual(values = setNames(c("solid", "longdash"), keys)) +
  scale_x_continuous(breaks = seq(0, 30, 5)) +
  labs(x = "Maturity (years)", y = "Modified duration (years)") +
  one_row + theme_wp()
save_fig("fig4_duration", p)
out$dur <- list(zero = zero_dur, par = par_dur)
out$coupon_share <- 1 - (1 + yc_predict(sv, 30)$rate / 2)^-60
out$krd <- yc_key_rate_duration(par_curve[10], 10, sv)
out$krd_total <- par_dur[10]

# ---------------------------------------------------------------------------
# Figure 5: carry and roll-down over three months
# ---------------------------------------------------------------------------
m5 <- c(2, 3, 5, 7, 10, 20, 30)
carry <- yc_carry(sv, m5, horizon = 0.25)
carry[-1] <- 1e4 * carry[-1]
out$carry <- carry
df <- rbind(
  data.frame(maturity = m5, value = carry$carry, component = "Carry"),
  data.frame(maturity = m5, value = carry$rolldown, component = "Roll-down"))
p <- ggplot(df, aes(factor(maturity), value, fill = component)) +
  geom_col(position = position_dodge(width = 0.7), width = 0.62) +
  geom_hline(yintercept = 0, linewidth = 0.3, colour = "grey40") +
  scale_fill_manual(values = c(Carry = ok_blue, `Roll-down` = ok_red)) +
  labs(x = "Maturity (years)", y = "Basis points over three months") +
  theme_wp()
save_fig("fig5_carry", p)

# ---------------------------------------------------------------------------
# Figure 6: the curve on three dates
# ---------------------------------------------------------------------------
pick <- c(which(format(m_dates, "%Y-%m") == "2019-12"),
          which(format(m_dates, "%Y-%m") == "2023-10"), n)
labels <- trimws(format(m_dates[pick], "%e %B %Y"))
fits <- lapply(pick, function(i) {
  yc_svensson(mats, m_zero[i, ], date = m_dates[i], compounding = "semi_annual")
})
df <- do.call(rbind, lapply(1:3, function(j) {
  data.frame(maturity = grid, rate = 100 * yc_predict(fits[[j]], grid)$rate,
             date = labels[j])
}))
pts <- do.call(rbind, lapply(1:3, function(j) {
  data.frame(maturity = mats, rate = 100 * m_zero[pick[j], ],
             date = labels[j])
}))
df$date <- factor(df$date, labels)
pts$date <- factor(pts$date, labels)
p <- ggplot(df, aes(maturity, rate, colour = date)) +
  geom_line(aes(linetype = date), linewidth = 0.8) +
  geom_point(data = pts, size = 1.8) +
  scale_colour_manual(values = setNames(c(ok_green, ok_red, ok_blue), labels)) +
  scale_linetype_manual(values = setNames(c("dotted", "longdash", "solid"),
                                          labels)) +
  log_years + scale_y_continuous(labels = pct) +
  labs(x = "Maturity (years, log scale)", y = "Zero rate") +
  one_row + theme_wp()
save_fig("fig6_curves", p)
out$dates3 <- m_dates[pick]
out$zero3 <- 100 * m_zero[pick, ]
out$rmse3 <- vapply(fits, rmse_bp, numeric(1))
out$slope3 <- lapply(fits, yc_slope)

# ---------------------------------------------------------------------------
# Statements the paper makes in words
# ---------------------------------------------------------------------------
L <- pca$loadings
z3 <- out$zero3
stopifnot(
  # Section on fitting
  now == as.Date("2026-12-18"), out$months == 415,
  round(out$ns$tau, 6) == 30,
  out$sv$beta0 < 0, out$ns_rmse > 4 * out$sv_rmse,
  max(abs(out$compare$sv - out$compare$fed)) < 0.17,
  which.max(abs(out$compare$sv - out$compare$fed)) == 8,
  # Checks against the Fed's curves, in basis points
  max(out$fed_check[c("zero", "fwd", "par")]) < 0.006,
  out$fed_check["fit_zero"] < 0.01, out$fed_check["fit_fwd"] < 0.4,
  out$fed_years == 42, out$fed_first == 1985,
  out$fed_hard["fit_zero"] < 1, out$fed_hard["fit_fwd"] > 10,
  substr(tenth$date[1], 1, 7) == "1985-11",
  tenth$date[which.max(tenth$forward)] == "1994-12-13",
  # Forward rates
  out$coupon_share > 0.5, all(out$krd$key_rate_duration > -1e-9),
  diff(range(zero_now[4:6])) < 0.0002, zero_now[9] > zero_now[8],
  zero_now[10] < zero_now[9],
  all(diff(out$compare$fed[4:8]) > 0), out$fwd30 < 100 * tail(zero_now, 1),
  # Principal components: signs along the curve
  identical(pca$shape, c("level", "slope", "curvature")),
  all(L[, 1] > 0), mats[which.max(L[, 1])] %in% 2:5,
  all(diff(L[, 2]) > 0), L["2", 2] < 0, L["3", 2] > 0,
  L["0.5", 3] < 0, L["1", 3] > 0, L["7", 3] > 0, L["10", 3] < 0,
  levels_pca$variance_explained[1] > pca$variance_explained[1],
  # Carry: positive at every maturity; roll-down largest at 10 years,
  # negative at 30
  all(carry$carry > 0), m5[which.max(carry$rolldown)] == 10,
  carry$rolldown[7] < 0, all(abs(carry$rolldown[2:3]) < 1),
  # The three dates: 2019 flat to 3 years, 2023 falling to 5 years
  diff(range(z3[1, 1:5])) < 0.08, all(diff(z3[2, 1:6]) < 0),
  z3[2, 7] > z3[2, 6], z3[2, 4] > z3[2, 8]
)

# The paper's folder is self-contained
out$version <- as.character(packageVersion("yieldcurves"))  # the version the paper describes
saveRDS(out, "paper/rj_submit/numbers.rds")
file.copy(list.files(fig_dir, "[.]pdf$", full.names = TRUE),
          "paper/rj_submit/figures", overwrite = TRUE)
