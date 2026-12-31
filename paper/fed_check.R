# How far a Svensson curve fitted from scratch to the Federal Reserve Board's zero
# rates is from the Board's own curve, on every tenth day that has all 30
# maturities. Writes paper/data/fed_check.csv: the largest gap over maturities of
# one to thirty years, in basis points, in the zero and in the forward rates. Run
# from the package root, about a minute after the download (17 MB):
#
#   Rscript paper/fed_check.R [last date, default 2026-12-18] [a copy of the file]

pkgload::load_all(".", quiet = TRUE)
arg <- commandArgs(TRUE)
last <- if (length(arg) > 0) arg[1] else "2026-12-18"
file <- if (length(arg) > 1) arg[2] else tempfile(fileext = ".csv")
if (!file.exists(file)) {
  url <- "https://www.federalreserve.gov/data/yield-curve-tables/feds200628.csv"
  download.file(url, file, quiet = TRUE, mode = "wb")
}
g <- read.csv(file, skip = 9, na.strings = c("NA", "", "-999.99"))
g <- g[g$Date <= last & !is.na(g$TAU2) & !is.na(g$SVENY30), ]
g <- g[order(g$Date), ]
stopifnot(tail(g$Date, 1) == last)
g <- g[seq(1, nrow(g), by = 10), ]

gap <- function(i) {
  zero <- unlist(g[i, sprintf("SVENY%02d", 1:30)], use.names = FALSE) / 100
  forward <- unlist(g[i, sprintf("SVENF%02d", 1:30)], use.names = FALSE) / 100
  fit <- yc_svensson(1:30, zero, compounding = "continuous")
  1e4 * c(max(abs(yc_predict(fit, 1:30)$rate - zero)),
          max(abs(yc_forward(fit)$forward_rate - forward)))
}
cores <- if (.Platform$OS.type == "unix") 3 else 1
gaps <- do.call(rbind, parallel::mclapply(seq_len(nrow(g)), gap, mc.cores = cores))
stopifnot(is.numeric(gaps), nrow(gaps) == nrow(g))
out <- data.frame(date = g$Date, zero = round(gaps[, 1], 4), forward = round(gaps[, 2], 4))
write.csv(out, "paper/data/fed_check.csv", row.names = FALSE, quote = FALSE)
print(c(days = nrow(out), over = 100 * mean(out$forward > 0.4)))
print(apply(out[-1], 2, quantile, c(0.5, 0.9, 0.95, 0.97, 0.99, 1)))
