# # Cache update and last update date -----------------------------------------

#' Update the local disaster database
#'
#' Downloads everything still missing for the requested period into the cache and records
#' the last update date (`atualizacoes` table in the local cache's DuckDB file).
#' What is already in the local cache is not downloaded again unless
#' `forcar = TRUE`. After updating, use [baixar_desastres()], which
#' queries the local cache and applies the filters.
#'
#' Because S2iD does not have reliable automatic download (a JSF portal without a file
#' URL that blocks foreign IPs), you can also update the local database
#' from manually exported files (`arquivos`).
#'
#' @param data_inicio Start of the period. Default: 2013-01-01 (first year of the
#'   S2iD series).
#' @param data_fim End of the period. Default: today's date.
#' @param fonte "s2id" (default), "atlas", or both. The Atlas is updated only
#'   through manual files.
#' @param relatorio S2iD report (default "danos_informados").
#' @param arquivos Manually exported files to ingest.
#' @param forcar Download again even what is already in the local cache.
#' @param cache_dir Cache directory.
#' @param verbose Show messages and the progress bar.
#' @return Invisibly, a `tibble` with the record of updates made
#'   in this call (`atualizacoes` columns). Errors: `desastresR_s2id_bloqueado`
#'   if the portal refuses the connection and the local cache is empty.
#' @seealso [baixar_desastres()], [info_base_desastres()].
#' @export
#' @examples
#' arq <- system.file("extdata", "s2id_danos_informados_exemplo.csv", package = "desastresR")
#' cd <- tempfile("cache")
#' atualizar_base_desastres("2024-01-01", "2024-12-31", arquivos = arq,
#'                          cache_dir = cd, verbose = FALSE)
#' info_base_desastres(cd)
atualizar_base_desastres <- function(data_inicio = NULL, data_fim = NULL,
                                     fonte = c("s2id", "atlas"), relatorio = "danos_informados",
                                     arquivos = NULL, forcar = FALSE, cache_dir = NULL,
                                     verbose = TRUE) {
  fonte <- unique(match.arg(fonte, several.ok = TRUE))
  relatorio <- match.arg(relatorio, c("danos_informados", "reconhecimentos_realizados",
                                      "reconhecimentos_vigentes"))
  di <- if (is.null(data_inicio)) as.Date(sprintf("%d-01-01", PRIMEIRO_ANO_S2ID)) else como_data_arg(data_inicio, "data_inicio")
  df <- if (is.null(data_fim)) Sys.Date() else como_data_arg(data_fim, "data_fim")
  if (df < di) erro("desastresR_periodo", "`data_fim` \u00e9 anterior a `data_inicio`.")
  cache_dir <- diretorio_cache(cache_dir)
  inicio_log <- nrow(ler_atualizacoes(cache_dir))

  if (!is.null(arquivos)) {
    ingerir_arquivos(arquivos, cache_dir, di, df, relatorio, verbose = verbose)
  }
  if ("s2id" %in% fonte && relatorio != "reconhecimentos_vigentes") {
    falhas <- atualizar_s2id(di, df, relatorio, cache_dir, forcar = forcar, verbose = verbose)
    if (length(falhas)) aviso(paste0(falhas, collapse = "\n"))
  }
  if ("atlas" %in% fonte && is.null(arquivos) && verbose) {
    info("Atlas: exporte a base no portal e informe `arquivos` para atualizar.")
  }
  log <- ler_atualizacoes(cache_dir)
  novo <- log[seq_len(nrow(log)) > inicio_log, , drop = FALSE]
  if (nrow(novo) == 0 && isTRUE(verbose)) {
    info("Nada a atualizar: o cache j\u00e1 cobre o per\u00edodo pedido. Use forcar = TRUE para baixar de novo.")
  }
  invisible(tibble::as_tibble(novo))
}

#' Information about the local database (cache)
#'
#' Shows what is in the local cache: sources, reports, number of disaster records, covered period,
#' and last update date for each. Also prints the path
#' to the local cache.
#'
#' @param cache_dir Cache directory.
#' @return Invisibly, a `tibble` with `fonte`, `tipo_arquivo`,
#'   `n_registros`, `periodo_inicio`, `periodo_fim`, and `data_atualizacao`
#'   (last update for each combination).
#' @export
#' @examples
#' arq <- system.file("extdata", "s2id_danos_informados_exemplo.csv", package = "desastresR")
#' cd <- tempfile("cache")
#' baixar_desastres("2024-01-01", "2024-12-31", arquivos = arq, cache_dir = cd,
#'                  centroide = FALSE, verbose = FALSE)
#' info_base_desastres(cd)
info_base_desastres <- function(cache_dir = NULL) {
  cache_dir <- diretorio_cache(cache_dir)
  cat <- ler_catalogo(cache_dir)
  if (nrow(cat) == 0) {
    info("Cache vazio: ", cache_dir, "\nUse atualizar_base_desastres() ou baixar_desastres().")
    return(invisible(tibble::tibble(fonte = character(0), tipo_arquivo = character(0),
                                    n_registros = integer(0), periodo_inicio = as.Date(character(0)),
                                    periodo_fim = as.Date(character(0)),
                                    data_atualizacao = as.POSIXct(character(0)))))
  }
  resumo <- stats::aggregate(
    cat[, c("n_registros", "periodo_inicio", "periodo_fim", "data_atualizacao")],
    by = list(fonte = cat$fonte, tipo_arquivo = cat$tipo_arquivo),
    FUN = function(v) if (inherits(v, "POSIXct")) max(v) else if (inherits(v, "Date")) if (length(v)) max(v) else as.Date(NA) else sum(v))
  resumo <- resumo[order(resumo$fonte, resumo$tipo_arquivo), , drop = FALSE]
  cat("\nCache do desastresR:", cache_dir, "\n")
  cat(sprintf("  %-8s %-26s %10s  %s a %s  (atualizado em %s)\n",
              resumo$fonte, resumo$tipo_arquivo,
              fmt_num(resumo$n_registros),
              format(resumo$periodo_inicio), format(resumo$periodo_fim),
              format(resumo$data_atualizacao, "%Y-%m-%d %H:%M")))
  cat("\nLembrete: o S2iD s\u00f3 registra desastres com pedido de reconhecimento federal.\n",
      "Aus\u00eancia de registro n\u00e3o significa aus\u00eancia de evento.\n")
  invisible(tibble::as_tibble(resumo))
}

#' Date of the last update to the local database
#'
#' @param fonte Source ("s2id" or "atlas"). `NULL` = all.
#' @param cache_dir Cache directory.
#' @return `Date` of the last update (or `NA` if the local cache is empty).
#' @export
#' @examples
#' ultima_atualizacao(cache_dir = tempfile("cache"))  # NA
ultima_atualizacao <- function(fonte = NULL, cache_dir = NULL) {
  cache_dir <- diretorio_cache(cache_dir)
  log <- ler_atualizacoes(cache_dir)
  if (!is.null(fonte)) log <- log[log$fonte %in% fonte, , drop = FALSE]
  if (!nrow(log)) return(as.Date(NA))
  as.Date(max(log$data_atualizacao))
}
