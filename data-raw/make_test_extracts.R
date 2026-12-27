# Cut one day from two published Svensson curves, for the tests in
# tests/testthat/test-published-curves.R.
#
# Usage: Rscript data-raw/make_test_extracts.R <folder with the downloads>
#
# feds200628.csv, the zero-coupon curve of the Federal Reserve Board staff
# (Gurkaynak, Sack and Wright):
#   https://www.federalreserve.gov/data/yield-curve-tables/feds200628.csv
# ecb_<KEY>.csv, one file per series of the ECB's AAA euro area curve:
#   https://data-api.ecb.europa.eu/service/data/YC/B.U2.EUR.4F.G_N_A.SV_C_YM.<KEY>?lastNObservations=1&format=csvdata

src <- commandArgs(TRUE)[1]
out <- file.path("tests", "testthat", "extracts")

g <- read.csv(file.path(src, "feds200628.csv"), skip = 9,
              na.strings = c("NA", "", "-999.99"))
g <- g[!is.na(g$TAU2) & !is.na(g$SVENY30), ]
g <- g[g$Date == "2026-12-18", ]
stopifnot(nrow(g) == 1)
keep <- c("Date", "BETA0", "BETA1", "BETA2", "BETA3", "TAU1", "TAU2",
          sprintf("SVENY%02d", 1:30), sprintf("SVENF%02d", 1:30),
          sprintf("SVENPY%02d", 1:30), "SVEN1F01", "SVEN1F04", "SVEN1F09")
write.csv(g[keep], file.path(out, "fed-2026-12-18.csv"), row.names = FALSE)

keys <- c("BETA0", "BETA1", "BETA2", "BETA3", "TAU1", "TAU2",
          "SR_3M", "SR_1Y", "SR_5Y", "SR_10Y", "SR_20Y", "SR_30Y",
          "IF_1Y", "IF_5Y", "IF_10Y", "IF_30Y")
e <- do.call(rbind, lapply(keys, function(k) {
  d <- read.csv(file.path(src, paste0("ecb_", k, ".csv")))
  d <- d[d$TIME_PERIOD == "2026-12-23", ]
  stopifnot(nrow(d) == 1)
  data.frame(date = d$TIME_PERIOD, key = k, value = d$OBS_VALUE)
}))
write.csv(e, file.path(out, "ecb-2026-12-23.csv"), row.names = FALSE)
