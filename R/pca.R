#' Principal Component Analysis of Yield Curves
#'
#' Perform PCA on a time series of yield curves to find the few movements
#' that account for most of the variation, following Litterman and Scheinkman
#' (1991).
#'
#' In most samples the first three components are a movement of all rates
#' together (level), of long against short rates (slope), and of the middle
#' against both ends (curvature). That is a finding about the data and not
#' something the method ensures. A component is given one of these names only
#' if its loadings have the shape: the first is a level if they all have one
#' sign, the second a slope if the sign changes once from the shortest tenor
#' to the longest, and the third a curvature if it changes twice (loadings
#' below 0.01 in absolute value are ignored). Otherwise it has no name: look
#' at its loadings.
#'
#' @param curves_matrix Numeric matrix where each row is a yield curve
#'   observation (e.g., daily curves) and each column is a tenor, ordered
#'   from shortest to longest. Column names should be maturity labels.
#'   `NA` is not allowed: drop incomplete days first.
#'   Litterman and Scheinkman work with changes in yields; pass
#'   `diff(curves)` to follow them, or levels to describe the curve's
#'   shape over the sample.
#' @param n_components Integer. Number of principal components to retain.
#'   Default is 3.
#' @param scale Logical. `FALSE` (default) works on the covariance matrix, so
#'   tenors that move more count for more. `TRUE` works on the correlation
#'   matrix.
#'
#' @return A `yc_pca` object (S3 class) with components:
#'   \describe{
#'     \item{loadings}{Matrix of factor loadings (tenors x components).
#'       The sign of a component is arbitrary, so it is set by its shape: a
#'       level is positive, a slope rises from the shortest to the longest
#'       tenor, a curvature is higher in the middle than at the ends, and a
#'       component without a name has its largest loading positive.}
#'     \item{shape}{Character vector: `"level"`, `"slope"`, `"curvature"`, or
#'       `NA` for a component without a name (see above).}
#'     \item{scores}{Matrix of factor scores (observations x components).}
#'     \item{variance_explained}{Numeric vector of proportion of variance
#'       explained by each component, out of the variance of all tenors.}
#'     \item{cumulative_variance}{Numeric vector of cumulative variance
#'       explained.}
#'     \item{sdev}{Standard deviations of each component.}
#'     \item{n_components}{Number of components retained.}
#'     \item{center}{Column means removed before the decomposition.}
#'     \item{tenors}{Column names from the input matrix.}
#'   }
#'
#' @references
#' Litterman, R. and Scheinkman, J. (1991). Common Factors Affecting Bond
#' Returns. *The Journal of Fixed Income*, 1(1), 54--61.
#' \doi{10.3905/jfi.1991.692347}
#'
#' @export
#' @examples
#' # Simulate 100 days of yield curves at 5 tenors
#' set.seed(42)
#' n_days <- 100
#' tenors <- c(1, 2, 5, 10, 30)
#' base_rates <- c(0.045, 0.043, 0.042, 0.040, 0.043)
#' curves <- matrix(NA, n_days, length(tenors))
#' colnames(curves) <- paste0(tenors, "Y")
#' level <- cumsum(rnorm(n_days, 0, 0.001))
#' slope <- cumsum(rnorm(n_days, 0, 0.0005))
#' for (i in seq_len(n_days)) {
#'   curves[i, ] <- base_rates + level[i] + slope[i] * (tenors - mean(tenors)) / 30
#' }
#' # Components of the daily changes
#' pca_result <- yc_pca(diff(curves))
#' pca_result
yc_pca <- function(curves_matrix, n_components = 3, scale = FALSE) {
  if (!is.matrix(curves_matrix) && !is.data.frame(curves_matrix)) {
    cli_abort("{.arg curves_matrix} must be a matrix or data frame.")
  }

  curves_matrix <- as.matrix(curves_matrix)

  if (!is.numeric(curves_matrix)) {
    cli_abort("{.arg curves_matrix} must contain only numeric columns.")
  }

  if (any(is.na(curves_matrix))) {
    cli_abort("{.arg curves_matrix} must not contain NA values.")
  }

  if (any(!is.finite(curves_matrix))) {
    cli_abort("{.arg curves_matrix} must contain only finite values.")
  }

  if (!is.numeric(n_components) || length(n_components) != 1 ||
      is.na(n_components) || n_components < 1 ||
      n_components != round(n_components)) {
    cli_abort("{.arg n_components} must be a single positive whole number.")
  }

  if (!is.logical(scale) || length(scale) != 1 || is.na(scale)) {
    cli_abort("{.arg scale} must be {.code TRUE} or {.code FALSE}.")
  }

  if (nrow(curves_matrix) < 3) {
    cli_abort("{.arg curves_matrix} must have at least 3 rows (observations).")
  }

  if (ncol(curves_matrix) < 2) {
    cli_abort("{.arg curves_matrix} must have at least 2 columns (tenors).")
  }

  if (all(apply(curves_matrix, 2, function(v) diff(range(v))) == 0)) {
    cli_abort("{.arg curves_matrix} does not vary over time, so it has no principal components.")
  }

  if (scale) {
    flat <- apply(curves_matrix, 2, function(v) diff(range(v))) == 0
    if (any(flat)) {
      constant <- as.character(which(flat))
      cli_abort(c(
        "{.code scale = TRUE} divides each tenor by its standard deviation, but {cli::qty(constant)}column{?s} {constant} {?does/do} not vary.",
        "i" = "Drop {cli::qty(constant)}{?it/them} or use {.code scale = FALSE}."
      ))
    }
  }

  n_components <- min(n_components, ncol(curves_matrix), nrow(curves_matrix) - 1)

  pca <- prcomp(curves_matrix, center = TRUE, scale. = scale)

  # Eigenvector signs are arbitrary (they flip with the data order or the
  # platform's LAPACK), so fix them by shape: level is positive, slope starts
  # negative and ends positive, curvature is negative at both ends. Other
  # components put their largest loading positive.
  rot <- pca$rotation
  shape <- vapply(seq_len(ncol(rot)), function(j) loading_shape(rot[, j], j),
                  character(1))
  for (j in seq_len(ncol(rot))) {
    v <- rot[, j]
    first <- v[abs(v) >= min_loading][1]
    flip <- switch(if (is.na(shape[j])) "other" else shape[j],
      level = first < 0,
      slope = ,
      curvature = first > 0,
      other = v[which.max(abs(v))] < 0
    )
    if (isTRUE(flip)) {
      rot[, j] <- -rot[, j]
      pca$x[, j] <- -pca$x[, j]
    }
  }
  pca$rotation <- rot

  var_explained <- pca$sdev^2 / sum(pca$sdev^2)

  tenors <- colnames(curves_matrix)
  if (is.null(tenors)) tenors <- paste0("V", seq_len(ncol(curves_matrix)))

  structure(
    list(
      loadings = pca$rotation[, seq_len(n_components), drop = FALSE],
      shape = shape[seq_len(n_components)],
      scores = pca$x[, seq_len(n_components), drop = FALSE],
      variance_explained = var_explained[seq_len(n_components)],
      cumulative_variance = cumsum(var_explained)[seq_len(n_components)],
      sdev = pca$sdev[seq_len(n_components)],
      center = pca$center,
      n_components = n_components,
      tenors = tenors
    ),
    class = "yc_pca"
  )
}

#' Smallest loading that counts towards a component's shape
#' @noRd
min_loading <- 0.01

#' Name of the j-th component, if its loadings have the shape the name means:
#' no change of sign along the curve for the first, one for the second, two
#' for the third
#' @noRd
loading_shape <- function(v, j) {
  s <- sign(v[abs(v) >= min_loading])
  changes <- sum(diff(s) != 0)
  if (j > 3 || changes != j - 1) return(NA_character_)
  c("level", "slope", "curvature")[j]
}

#' Label of the i-th component: "PC1 (level)", or "PC4" if it has no name
#' @noRd
pc_label <- function(x, i) {
  shape <- loading_shape(x$loadings[, i], i)
  if (is.na(shape)) paste0("PC", i) else paste0("PC", i, " (", shape, ")")
}

#' Print Method for Yield Curve PCA Objects
#'
#' @param x A `yc_pca` object.
#' @param ... Additional arguments (currently unused).
#'
#' @return The input object, invisibly.
#'
#' @export
print.yc_pca <- function(x, ...) {
  cli_h1("Yield Curve PCA")
  cli_bullets(c(
    "*" = "Components: {.val {x$n_components}}",
    "*" = "Tenors: {.val {length(x$tenors)}} ({paste(x$tenors, collapse = ', ')})"
  ))
  for (i in seq_len(x$n_components)) {
    label <- pc_label(x, i)
    cli_bullets(c(
      "*" = "{label}: {.val {round(x$variance_explained[i] * 100, 1)}}% of variance"
    ))
  }
  cli_bullets(c(
    "*" = "Cumulative: {.val {round(x$cumulative_variance[x$n_components] * 100, 1)}}%"
  ))
  invisible(x)
}

#' Summary Method for Yield Curve PCA Objects
#'
#' @param object A `yc_pca` object.
#' @param ... Additional arguments (currently unused).
#'
#' @return The input object, invisibly.
#'
#' @export
summary.yc_pca <- function(object, ...) {
  print(object, ...)
  invisible(object)
}

#' Plot Method for Yield Curve PCA Objects
#'
#' Plots the loadings of the first five components at most, by tenor.
#'
#' @param x A `yc_pca` object.
#' @param ... Arguments passed to [plot()], such as `main`, `ylab` or `ylim`.
#'   They replace the method's own.
#'
#' @return The input object, invisibly.
#'
#' @export
plot.yc_pca <- function(x, ...) {
  shown <- seq_len(min(x$n_components, 5))
  cols <- c("#1b9e77", "#d95f02", "#7570b3", "#e7298a", "#66a61e")[shown]
  tenor_idx <- seq_along(x$tenors)

  # Leave room above the loadings for the key, one line per component
  ylim <- range(0, x$loadings[, shown])
  ylim[2] <- ylim[2] + 0.075 * length(shown) * diff(ylim)

  args <- utils::modifyList(
    list(ylim = ylim, xlab = "Tenor", ylab = "Loading",
         main = "PCA loadings", xaxt = "n"),
    list(...)
  )
  args$type <- "n"
  do.call(plot, c(list(tenor_idx, x$loadings[, 1]), args))
  grid(nx = NA, ny = NULL)
  if (identical(args$xaxt, "n")) {
    axis(1, at = tenor_idx, labels = x$tenors)
  }
  abline(h = 0, lty = 2, col = "grey60")
  for (i in shown) {
    lines(tenor_idx, x$loadings[, i], type = "b", pch = 19, col = cols[i])
  }

  legend_labels <- vapply(shown, function(i) {
    paste0(pc_label(x, i), ": ",
           round(x$variance_explained[i] * 100, 1), "%")
  }, character(1))
  legend("topleft", legend = legend_labels, col = cols, lty = 1, pch = 19,
         bty = "n", cex = 0.8)

  invisible(x)
}
