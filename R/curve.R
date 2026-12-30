#' Create a Yield Curve Object
#'
#' Construct a `yc_curve` object from observed maturity-rate pairs. This is
#' the core data structure used throughout the package.
#'
#' Rates on an observed curve are read between maturities by linear
#' interpolation and held flat beyond the shortest and longest maturity
#' (see [yc_predict()]). Functions that discount (for example
#' [yc_discount()], [yc_forward()] and [yc_carry()]) treat the rates as zero
#' rates, so `type` should be `"zero"` for those.
#'
#' @section Compounding:
#' The same bond has a different yield under each compounding convention: 5
#' percent compounded once a year is 4.94 percent twice a year and 4.88
#' percent continuously. Say which one the rates use with `compounding` and
#' every function reads them that way. [yc_par_to_zero()] returns rates
#' compounded `frequency` times a year; the euro area curve of the ECB and
#' the US zero-coupon curve of the Federal Reserve Board are continuously
#' compounded.
#'
#' If `compounding` is not stated, each function uses its own default and says
#' so once per session. The defaults differ:
#' * `yc_discount()`, `yc_duration()`, `yc_forward()`, `yc_carry()` and
#'   `yc_interpolate(method = "log_linear")`: continuous.
#' * `yc_zspread()` and `yc_key_rate_duration()`: annual.
#'
#' @param maturities Numeric vector of distinct maturities in years (e.g.,
#'   0.25 for 3 months, 2 for 2 years).
#' @param rates Numeric vector of yields as decimals (e.g., 0.05 for
#'   5 percent). Must be the same length as `maturities`.
#' @param type Character. The type of rate: `"zero"` (default), `"par"`, or
#'   `"forward"`.
#' @param date Optional Date for the curve observation.
#' @param compounding How the rates are compounded: `"continuous"`,
#'   `"annual"`, or `"semi_annual"`. Default is `NULL`, not stated: see the
#'   section on compounding.
#'
#' @return A `yc_curve` object (S3 class) with components:
#'   \describe{
#'     \item{maturities}{Numeric vector of maturities in years.}
#'     \item{rates}{Numeric vector of rates as decimals.}
#'     \item{type}{Character string indicating rate type.}
#'     \item{method}{Character string indicating fitting method.}
#'     \item{params}{List of model parameters (empty for observed curves).}
#'     \item{fitted}{Numeric vector of fitted rates (NULL for observed curves).}
#'     \item{residuals}{Numeric vector of residuals (NULL for observed curves).}
#'     \item{date}{Date of the curve observation.}
#'     \item{n_obs}{Integer count of maturity points.}
#'     \item{compounding}{How the rates are compounded, or NULL if not
#'       stated.}
#'   }
#'
#' @export
#' @examples
#' # US Treasury yields (2Y, 5Y, 10Y, 30Y)
#' maturities <- c(2, 5, 10, 30)
#' rates <- c(0.045, 0.042, 0.040, 0.043)
#' curve <- yc_curve(maturities, rates)
#' curve
#'
#' # Say how the rates are compounded, and every function follows
#' curve <- yc_curve(maturities, rates, compounding = "semi_annual")
#' yc_discount(curve)
yc_curve <- function(maturities, rates, type = c("zero", "par", "forward"),
                     date = NULL, compounding = NULL) {
  type <- match.arg(type)
  compounding <- validate_compounding(compounding)
  validate_maturities(maturities)
  validate_unique_maturities(maturities)
  validate_rates(rates, length(maturities))

  validate_date(date)

  # Sort by maturity
  ord <- order(maturities)
  maturities <- maturities[ord]
  rates <- rates[ord]

  new_yc_curve(
    maturities = maturities,
    rates = rates,
    type = type,
    method = "observed",
    params = list(),
    fitted = NULL,
    residuals = NULL,
    date = date,
    compounding = compounding
  )
}

#' Internal constructor for yc_curve
#' @noRd
new_yc_curve <- function(maturities, rates, type, method, params = list(),
                          fitted = NULL, residuals = NULL, date = NULL,
                          compounding = NULL) {
  structure(
    list(
      maturities = maturities,
      rates      = rates,
      type       = type,
      method     = method,
      params     = params,
      fitted     = fitted,
      residuals  = residuals,
      date       = date,
      n_obs      = length(maturities),
      compounding = compounding
    ),
    class = "yc_curve"
  )
}
