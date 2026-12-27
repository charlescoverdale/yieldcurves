#' Fit a Yield Curve
#'
#' Unified interface for fitting a yield curve using different methods.
#' Dispatches to [yc_nelson_siegel()], [yc_svensson()], or
#' [yc_cubic_spline()].
#'
#' @param maturities Numeric vector of maturities in years.
#' @param rates Numeric vector of observed yields as decimals.
#' @param method Character. Fitting method: `"nelson_siegel"` (default),
#'   `"svensson"`, or `"cubic_spline"`.
#' @param type Character. Rate type: `"zero"` (default), `"par"`, or
#'   `"forward"`. See [yc_nelson_siegel()] for what it does to the fit.
#' @param date Optional Date for the curve.
#' @param compounding How the rates are compounded: `"continuous"`,
#'   `"annual"`, or `"semi_annual"`. Default is `NULL`, not stated. The fit is
#'   the same either way; the functions that use the curve need it (see
#'   [yc_curve()]).
#' @param ... Additional arguments passed to the fitting function. For
#'   `method = "cubic_spline"`, pass the spline type as `spline_method`
#'   (`"natural"` or `"fmm"`), since `method` here selects the model.
#'
#' @return A `yc_curve` object.
#'
#' @export
#' @examples
#' maturities <- c(0.25, 0.5, 1, 2, 5, 10, 30)
#' rates <- c(0.052, 0.050, 0.048, 0.045, 0.042, 0.040, 0.043)
#' fit <- yc_fit(maturities, rates, method = "nelson_siegel")
#' fit
yc_fit <- function(maturities, rates,
                    method = c("nelson_siegel", "svensson", "cubic_spline"),
                    type = c("zero", "par", "forward"),
                    date = NULL, compounding = NULL, ...) {
  method <- match.arg(method)
  type <- match.arg(type)

  switch(method,
    nelson_siegel = yc_nelson_siegel(maturities, rates, type = type,
                                     date = date, compounding = compounding,
                                     ...),
    svensson      = yc_svensson(maturities, rates, type = type,
                                date = date, compounding = compounding, ...),
    cubic_spline  = {
      args <- list(...)
      if (!is.null(args$spline_method)) {
        args$method <- args$spline_method
        args$spline_method <- NULL
      }
      do.call(yc_cubic_spline,
              c(list(maturities, rates, type = type, date = date,
                     compounding = compounding), args))
    }
  )
}
