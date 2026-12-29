# Download the data behind the paper into paper/data. Run from the package
# root. Needs the fred package and a FRED API key; the Federal Reserve
# Board's zero-coupon curve needs neither.
#
#   Rscript paper/get_data.R [last date, default 2026-12-18]

last <- commandArgs(TRUE)[1]
if (is.na(last)) last <- "2026-12-18"
out <- "paper/data"

# Constant maturity Treasury yields (H.15), per cent, business days
ids <- c("DGS3MO", "DGS6MO", "DGS1", "DGS2", "DGS3", "DGS5", "DGS7",
         "DGS10", "DGS20", "DGS30")
for (id in ids) {
  x <- fred::fred_series(id, to = last)
  x <- setNames(data.frame(x$date, x$value), c("observation_date", id))
  write.csv(x, file.path(out, paste0(id, ".csv")), row.names = FALSE,
            na = "", quote = FALSE)
}

# Zero-coupon curve of Gurkaynak, Sack and Wright: the last day of each year
# that has the full 30 maturities, and the last date above
url <- "https://www.federalreserve.gov/data/yield-curve-tables/feds200628.csv"
f <- tempfile(fileext = ".csv")
download.file(url, f, quiet = TRUE, mode = "wb")
g <- read.csv(f, skip = 9, na.strings = c("NA", "", "-999.99"))
g <- g[g$Date <= last & !is.na(g$TAU2) & !is.na(g$SVENY30), ]
g <- g[order(g$Date), ]
hard <- g[g$Date == "1991-12-03", ]  # a day on which the fit does worse
g <- g[!duplicated(substr(g$Date, 1, 4), fromLast = TRUE), ]
stopifnot(tail(g$Date, 1) == last)
keep <- c("Date", "BETA0", "BETA1", "BETA2", "BETA3", "TAU1", "TAU2",
          sprintf("SVENY%02d", 1:30), sprintf("SVENF%02d", 1:30),
          sprintf("SVENPY%02d", 1:30))
write.csv(g[keep], file.path(out, "fed_zero_curve.csv"), row.names = FALSE,
          quote = FALSE)
write.csv(hard[keep], file.path(out, "fed_1991-12-03.csv"), row.names = FALSE,
          quote = FALSE)
