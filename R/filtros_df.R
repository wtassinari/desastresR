# # Filters on "raw" S2iD data.frames -----------------------------------------
#
# # Functions that filter a data.frame of records using source column
# # names (S2iD export, aggregated third-party database, tibble returned by
# # baixar_desastres(), ...). Column detection ignores accents, case, and
# # punctuation. Used by baixar_desastres() and exported for users who already
# # have a data.frame.

# # Column indices whose names match the pattern (in chave_col).
indices_colunas <- function(df, padrao) {
  if (!ncol(df)) return(integer(0))
  which(grepl(padrao, chave_col(names(df)), perl = TRUE))
}

# # COBRADE code for each cell: "12200", "1.2.2.0.0", or "11321 - Deslizamentos".
# # Returns a 5-digit vector ("" when there is no code).
codigos_cobrade <- function(x) {
  x <- trimws(as.character(x))
  x[is.na(x)] <- ""
  out <- rep("", length(x))
  pos <- regexpr("[0-9](?:\\.[0-9]+){1,4}", x, perl = TRUE)
  tem_pont <- pos > 0
  if (any(tem_pont)) {
    # "1.2.1.0.0" -> "12100"; "12" fica "12"; "1.2.1" fica "121"
    out[tem_pont] <- substr(gsub(".", "", regmatches(x, pos)[tem_pont], fixed = TRUE), 1, 5)
  }
  resto <- which(!tem_pont)
  if (length(resto)) {
    pos5 <- regexpr("\\b[0-9]{5}\\b", x[resto], perl = TRUE)
    ok <- pos5 > 0
    if (any(ok)) out[resto[ok]] <- regmatches(x[resto], pos5)[ok]
  }
  out
}

# # (n x k) matrix with COBRADE codes from the df type columns.
matriz_codigos <- function(df, cols) {
  if (!length(cols)) return(NULL)
  sapply(cols, function(j) codigos_cobrade(df[[j]]), simplify = FALSE)
}

# # Type/COBRADE column names.
colunas_tipo <- function(df) {
  indices_colunas(df, "cobrade|tipo.*desastre|^tipo$|desastre|^grp$")
}

# # Municipality: IBGE codes (7 digits) searched for in code columns,
# # protocols ("UF-F-3303906-11321-20130317"), and names in municipality columns.
# # `alvo` is the result of resolver_municipios().
linhas_municipio <- function(df, alvo, uf = NULL) {
  n <- nrow(df)
  ok <- rep(FALSE, n)
  cols_mun <- indices_colunas(df, "munic")
  cols_cod <- indices_colunas(df, "ibge|cod.*mun|mun.*cod")
  cols_proto <- indices_colunas(df, "protocolo|proto")
  nomes_alvo <- unique(chave_texto(alvo$municipio))
  for (j in cols_mun) {
    ok <- ok | (chave_texto(df[[j]]) %in% nomes_alvo)
  }
  cods_alvo <- unique(alvo$cod_ibge)
  for (j in unique(c(cols_cod, cols_proto))) {
    vals <- so_digitos(as.character(df[[j]]))
    ok <- ok | (substr(vals, 1, 7) %in% cods_alvo) |
      vapply(as.character(df[[j]]), function(v)
        any(vapply(cods_alvo, function(cc) grepl(cc, v, fixed = TRUE), logical(1))),
        logical(1))
  }
  ok
}

#' Filter a data.frame of disaster records
#'
#' Filters a `data.frame` of records (raw S2iD export, aggregated third-party
#' database, or the result of [baixar_desastres()]) by state (UF), municipality,
#' and disaster type. Columns are searched for by name (accents, case, and
#' punctuation are ignored), and the type is read from the COBRADE code present in
#' the cell ("12200", "1.2.2.0.0", or "11321 - Deslizamentos").
#'
#' Type filters combine: `grupo` restricts the universe, while `tipo`,
#' `cod_cobrade`, and `cod_cobrade_oficial` refine it. All accept multiple
#' values (union within an argument, intersection between arguments).
#'
#' @param df `data.frame` of records.
#' @param uf Abbreviations ("RJ", "SP") or state names.
#' @param municipio Names ("Petrópolis") or 7-digit IBGE codes.
#' @param cod_cobrade 5-digit COBRADE codes or prefixes ("12", "12100").
#' @param categoria,grupo,subgrupo COBRADE classification levels
#'   ("Natural", "Hidrológico", "Movimento de massa"; accepts substrings such as
#'   "hidro"). See [listar_tipos_desastre()].
#' @param tipo Disaster type name ("Inundações"), keyword
#'   ("enchente"), or COBRADE code.
#' @param cod_cobrade_oficial COBRADE code in the official format ("1.2.1.0.0").
#' @return The filtered `data.frame` (same columns, renumbered rownames).
#'   Records without a readable COBRADE code are excluded when there is a
#'   type filter.
#' @export
#' @examples
#' arq <- system.file("extdata", "s2id_danos_informados_exemplo.csv", package = "desastresR")
#' bruto <- utils::read.csv(arq, sep = ";", skip = 3, fileEncoding = "latin1",
#'                          stringsAsFactors = FALSE, check.names = FALSE)
#' nrow(filtrar_desastres_df(bruto, uf = "RS", tipo = "enchente"))
filtrar_desastres_df <- function(df, uf = NULL, municipio = NULL, cod_cobrade = NULL,
                                 categoria = NULL, grupo = NULL, subgrupo = NULL,
                                 tipo = NULL, cod_cobrade_oficial = NULL) {
  if (!is.data.frame(df)) {
    erro("desastresR_arg", "`df` precisa ser um data.frame.")
  }
  if (!nrow(df)) return(df)
  manter <- rep(TRUE, nrow(df))

  # ---- UF ---------------------------------------------------------------
  ufs <- normalizar_uf(uf)
  if (!is.null(ufs)) {
    j <- indices_colunas(df, "^(uf|sigla uf|sg uf)$|^uf$")
    if (!length(j)) j <- indices_colunas(df, "^uf$")
    if (!length(j)) {
      erro("desastresR_filtro", paste(
        "N\u00e3o encontrei coluna de UF em `df`. Colunas:", paste(names(df), collapse = ", ")))
    }
    vals <- rep(FALSE, nrow(df))
    for (jj in j) vals <- vals | normalizar_uf(df[[jj]], silencioso = TRUE) %in% ufs
    manter <- manter & vals
  }

  # ---- município --------------------------------------------------------
  if (!is.null(municipio) && length(municipio)) {
    alvo <- resolver_municipios(municipio, ufs)
    manter <- manter & linhas_municipio(df, alvo, ufs)
  }

  # ---- tipo (COBRADE) ---------------------------------------------------
  prefixos <- reduzir_prefixos(list(
    resolver_tipos(tipo),
    resolver_taxonomia(categoria, "categoria", "categoria"),
    resolver_taxonomia(grupo, "grupo", "grupo"),
    resolver_taxonomia(subgrupo, "subgrupo", "subgrupo"),
    resolver_tipos(cod_cobrade),
    if (!is.null(cod_cobrade_oficial)) resolver_tipos(cod_cobrade_oficial)
  ))
  if (!is.null(prefixos)) {
    cols <- colunas_tipo(df)
    if (!length(cols)) {
      erro("desastresR_filtro", paste(
        "N\u00e3o encontrei coluna de tipo/COBRADE em `df`. Colunas:", paste(names(df), collapse = ", ")))
    }
    mats <- lapply(cols, function(j) codigos_cobrade(df[[j]]))
    ok <- rep(FALSE, nrow(df))
    for (m in mats) for (p in prefixos) ok <- ok | startsWith(m, p)
    manter <- manter & ok
  }

  out <- df[manter, , drop = FALSE]
  rownames(out) <- NULL
  out
}

#' Filter a data.frame by period
#'
#' Keeps rows whose date (`coluna_data` column, or the first date
#' column found) falls between `data_inicio` and `data_fim`. Accepted text
#' dates: "AAAA-MM-DD" and "DD/MM/AAAA".
#'
#' @param df `data.frame`.
#' @param data_inicio,data_fim Limits (`Date` or text). `NULL` = no limit.
#' @param coluna_data Name of the date column (default "data_evento").
#' @return The filtered `data.frame`.
#' @export
#' @examples
#' arq <- system.file("extdata", "s2id_danos_informados_exemplo.csv", package = "desastresR")
#' d <- ler_s2id(arq)
#' nrow(filtrar_periodo_df(d, "2024-05-01", "2024-05-31"))
filtrar_periodo_df <- function(df, data_inicio = NULL, data_fim = NULL,
                               coluna_data = "data_evento") {
  if (!is.data.frame(df) || !nrow(df)) return(df)
  if (is.null(data_inicio) && is.null(data_fim)) return(df)
  col <- coluna_data
  if (is.null(col) || !col %in% names(df)) {
    cols <- intersect(c("data_evento", "Data do Evento", "data_registro", "Data de Registro",
                        "dt", "data"), names(df))
    if (!length(cols)) cols <- names(df)[indices_colunas(df, "data|dt|ocorren|registro")]
    if (!length(cols)) return(df)
    col <- cols[1]
  }
  datas <- como_data(df[[col]])
  manter <- !is.na(datas)
  if (!is.null(data_inicio)) manter <- manter & datas >= como_data_arg(data_inicio, "data_inicio")
  if (!is.null(data_fim)) manter <- manter & datas <= como_data_arg(data_fim, "data_fim")
  out <- df[manter, , drop = FALSE]
  rownames(out) <- NULL
  out
}

#' Clean and deduplicate S2iD microdata
#'
#' Removes total rows (state (UF) column starting with "Total") and
#' duplicate rows. A duplicate is defined by `id_registro`, or by
#' protocol/record when available; if neither exists, the entire row.
#'
#' @param df `data.frame` of records.
#' @param deduplicar If `TRUE` (default), removes duplicates.
#' @return The cleaned `data.frame`.
#' @export
#' @examples
#' d <- data.frame(UF = c("RS", "RS", "Total"), Municipio = c("X", "X", NA),
#'                 Protocolo = c("RS-F-4314902-12100-20240501",
#'                               "RS-F-4314902-12100-20240501", NA),
#'                 stringsAsFactors = FALSE)
#' nrow(preparar_microdados_s2id(d))
preparar_microdados_s2id <- function(df, deduplicar = TRUE) {
  if (!is.data.frame(df) || !nrow(df)) return(df)
  j <- indices_colunas(df, "^(uf|sigla uf|sg uf)$")
  if (length(j)) {
    k <- chave_col(as.character(df[[j[1]]]))
    manter <- !is.na(k) & nzchar(k) & !grepl("^total", k)
    df <- df[manter, , drop = FALSE]
  }
  if (nrow(df) && isTRUE(deduplicar)) {
    if ("id_registro" %in% names(df)) {
      cols <- intersect(c("id_registro", "cod_cobrade", "cod_ibge"), names(df))
    } else {
      cols <- intersect(c("Protocolo", "protocolo", "Registro", "registro", "proto"), names(df))
      if (!length(cols)) cols <- names(df)
    }
    df <- df[!duplicated(df[, cols, drop = FALSE]), , drop = FALSE]
  }
  rownames(df) <- NULL
  df
}
