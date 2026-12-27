# Figures for the slides: copies of the paper's figures and a QR code to its
# PDF. Run paper/make_figures.R first, then, from this folder:
#   Rscript make_slide_figures.R
# Needs the qrcode package.

figures <- c(fig1_ns_svensson.pdf = "fig1_ns_svensson.pdf",
             fig3_pca.pdf = "fig3_pca.pdf",
             fig4_duration.pdf = "fig4_duration.pdf",
             fig5_carry.pdf = "fig5_carry.pdf",
             hero_figure.pdf = "fig6_curves.pdf")
dir.create("figures", showWarnings = FALSE)
ok <- file.copy(file.path("..", "figures", figures),
                file.path("figures", names(figures)), overwrite = TRUE)
stopifnot(ok)

url <- paste0("https://github.com/charlescoverdale/yieldcurves/blob/main/",
              "paper/rj_submit/RJwrapper.pdf")
png("figures/qrcode_paper.png", width = 800, height = 800, res = 300,
    bg = "white")
par(mar = rep(0, 4))
plot(qrcode::qr_code(url, ecl = "M"))
invisible(dev.off())
