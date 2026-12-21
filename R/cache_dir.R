# Cache directory ---------------------------------------------------------

#' Local cache directory for desastresR
#'
#' Downloaded files (Parquet) and the catalog (DuckDB) are stored in a local
#' directory. By default, `tools::R_user_dir("desastresR", "cache")`; this can be
#' changed with the `desastresR.cache_dir` option or the `cache_dir` argument
#' of the functions.
#'
#' @param cache_dir Directory path. `NULL` uses the
#'   `desastresR.cache_dir` option or the default.
#' @return Directory path (created if it does not exist), as text.
#' @export
#' @examples
#' d <- diretorio_cache(tempdir())
#' d
diretorio_cache <- function(cache_dir = NULL) {
  if (is.null(cache_dir)) cache_dir <- getOption("desastresR.cache_dir", NULL)
  if (is.null(cache_dir)) {
    cache_dir <- tryCatch(tools::R_user_dir("desastresR", which = "cache"),
                          error = function(e) file.path(path.expand("~"), ".desastresR"))
  }
  cache_dir <- normalizePath(cache_dir, mustWork = FALSE)
  for (sub in c("parquet", "centroides")) {
    dir.create(file.path(cache_dir, sub), recursive = TRUE, showWarnings = FALSE)
  }
  cache_dir
}

caminho_db <- function(cache_dir) file.path(cache_dir, "catalogo.duckdb")

#' Clear the local cache
#'
#' Deletes the Parquet files, the DuckDB catalog, and the saved centroids in the
#' cache directory. The data will be downloaded again on the next query.
#'
#' @param cache_dir Cache directory (see [diretorio_cache()]).
#' @param confirmar Request confirmation before deleting (default `TRUE` in
#'   interactive sessions).
#' @return Invisibly `TRUE`.
#' @export
limpar_cache <- function(cache_dir = NULL, confirmar = interactive()) {
  cache_dir <- diretorio_cache(cache_dir)
  if (confirmar) {
    r <- utils::askYesNo(sprintf("Apagar todo o cache em %s?", cache_dir))
    if (!isTRUE(r)) {
      info("Cache n\u00e3o foi apagado.")
      return(invisible(FALSE))
    }
  }
  arquivos <- list.files(cache_dir, recursive = TRUE, full.names = TRUE, all.files = TRUE)
  unlink(arquivos, recursive = TRUE, force = TRUE)
  info("Cache apagado: ", cache_dir)
  invisible(TRUE)
}
