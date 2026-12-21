# # Local cache: Parquet + DuckDB catalog -------------------------------------
#
# # Standardized records are saved in Parquet files (one per
# # ingestion batch), in cache/parquet/<fonte>/<tipo_arquivo>/. The catalog (`catalogo`
# # table) and update history (`atualizacoes` table) are kept in a
# # DuckDB file, cache/catalogo.duckdb. Queries read the Parquet files via
# # read_parquet() and remove duplicates by id_registro.

abrir_db <- function(cache_dir) {
  con <- DBI::dbConnect(duckdb::duckdb(), dbdir = caminho_db(cache_dir))
  DBI::dbExecute(con, "
    CREATE TABLE IF NOT EXISTS catalogo (
      id INTEGER, fonte VARCHAR, tipo_arquivo VARCHAR, periodo_inicio DATE,
      periodo_fim DATE, arquivo VARCHAR, n_registros BIGINT,
      data_atualizacao TIMESTAMP, origem VARCHAR)")
  DBI::dbExecute(con, "
    CREATE TABLE IF NOT EXISTS atualizacoes (
      id INTEGER, data_atualizacao TIMESTAMP, fonte VARCHAR, relatorio VARCHAR,
      periodo_inicio DATE, periodo_fim DATE, n_arquivos INTEGER,
      n_registros BIGINT, observacao VARCHAR)")
  con
}

fechar_db <- function(con) {
  try(DBI::dbDisconnect(con, shutdown = TRUE), silent = TRUE)
}

ler_catalogo <- function(cache_dir) {
  con <- abrir_db(cache_dir)
  on.exit(fechar_db(con), add = TRUE)
  out <- DBI::dbGetQuery(con, "SELECT * FROM catalogo ORDER BY id")
  out$periodo_inicio <- as.Date(out$periodo_inicio)
  out$periodo_fim <- as.Date(out$periodo_fim)
  out
}

ler_atualizacoes <- function(cache_dir) {
  con <- abrir_db(cache_dir)
  on.exit(fechar_db(con), add = TRUE)
  out <- DBI::dbGetQuery(con, "SELECT * FROM atualizacoes ORDER BY id")
  if (nrow(out)) {
    out$periodo_inicio <- as.Date(out$periodo_inicio)
    out$periodo_fim <- as.Date(out$periodo_fim)
  }
  out
}

proximo_id <- function(con, tabela) {
  r <- DBI::dbGetQuery(con, sprintf("SELECT COALESCE(MAX(id), 0) + 1 AS id FROM %s", tabela))
  as.integer(r$id)
}

# # Stores a standardized batch in Parquet and registers it in the catalog.
gravar_lote <- function(tb, cache_dir, fonte, tipo_arquivo, periodo_inicio,
                        periodo_fim, origem, data_atualizacao = Sys.time()) {
  dir_arq <- file.path(cache_dir, "parquet", fonte, tipo_arquivo)
  dir.create(dir_arq, recursive = TRUE, showWarnings = FALSE)
  # remove lotes anteriores do mesmo período (substituição)
  cat <- ler_catalogo(cache_dir)
  antigos <- cat$arquivo[cat$fonte == fonte & cat$tipo_arquivo == tipo_arquivo &
                         cat$periodo_inicio == as.Date(periodo_inicio) &
                         cat$periodo_fim == as.Date(periodo_fim)]
  arq <- file.path(dir_arq, sprintf("%s_%s_%s.parquet", format(as.Date(periodo_inicio), "%Y%m%d"),
                                    format(as.Date(periodo_fim), "%Y%m%d"),
                                    format(data_atualizacao, "%Y%m%d%H%M%S")))
  con <- abrir_db(cache_dir)
  on.exit(fechar_db(con), add = TRUE)
  if (length(antigos)) {
    DBI::dbExecute(con, "DELETE FROM catalogo WHERE fonte = ? AND tipo_arquivo = ? AND periodo_inicio = ? AND periodo_fim = ?",
                   params = list(fonte, tipo_arquivo, as.Date(periodo_inicio), as.Date(periodo_fim)))
  }
  DBI::dbWriteTable(con, "lote_temp", as.data.frame(tb, stringsAsFactors = FALSE),
                    overwrite = TRUE, temporary = TRUE)
  DBI::dbExecute(con, sprintf("COPY (SELECT * FROM lote_temp) TO '%s' (FORMAT PARQUET, COMPRESSION ZSTD)",
                              gsub("'", "''", arq)))
  DBI::dbExecute(con, "DROP TABLE lote_temp")
  DBI::dbExecute(con, paste(
    "INSERT INTO catalogo (id, fonte, tipo_arquivo, periodo_inicio, periodo_fim,",
    "arquivo, n_registros, data_atualizacao, origem) VALUES (?,?,?,?,?,?,?,?,?)"),
    params = list(proximo_id(con, "catalogo"), fonte, tipo_arquivo,
                  as.Date(periodo_inicio), as.Date(periodo_fim), arq, nrow(tb),
                  as.POSIXct(data_atualizacao), origem))
  unlink(antigos)
  invisible(arq)
}

# # Registers an update in the history.
registrar_atualizacao <- function(cache_dir, fonte, relatorio, periodo_inicio,
                                  periodo_fim, n_arquivos, n_registros, observacao = NA_character_) {
  con <- abrir_db(cache_dir)
  on.exit(fechar_db(con), add = TRUE)
  DBI::dbExecute(con, paste(
    "INSERT INTO atualizacoes (id, data_atualizacao, fonte, relatorio, periodo_inicio,",
    "periodo_fim, n_arquivos, n_registros, observacao) VALUES (?,?,?,?,?,?,?,?,?)"),
    params = list(proximo_id(con, "atualizacoes"), as.POSIXct(Sys.time()), fonte, relatorio,
                  as.Date(periodo_inicio), as.Date(periodo_fim), as.integer(n_arquivos),
                  as.numeric(n_registros), as.character(observacao)))
  invisible(TRUE)
}

# # Joins intervals [ini, fim] and returns windows of [di, df] that are NOT covered.
periodos_faltantes <- function(cobertos_ini, cobertos_fim, di, df) {
  di <- as.Date(di); df <- as.Date(df)
  ok <- !is.na(cobertos_ini) & !is.na(cobertos_fim)
  if (!any(ok)) return(list(c(di, df)))
  ini <- pmax(as.Date(cobertos_ini[ok]), di - 1L)
  fim <- pmin(as.Date(cobertos_fim[ok]), df)
  # mescla intervalos (representados como dias inteiros: ini .. fim)
  ord <- order(ini)
  ini <- ini[ord]; fim <- fim[ord]
  merg_ini <- ini[1]; merg_fim <- fim[1]; res <- list()
  for (i in seq_along(ini)[-1]) {
    if (ini[i] <= merg_fim + 1L) {
      merg_fim <- max(merg_fim, fim[i])
    } else {
      res[[length(res) + 1L]] <- c(merg_ini, merg_fim)
      merg_ini <- ini[i]; merg_fim <- fim[i]
    }
  }
  res[[length(res) + 1L]] <- c(merg_ini, merg_fim)
  # subtrai [di, df]
  falt <- list()
  cursor <- di
  for (p in res) {
    if (p[1] > cursor) falt[[length(falt) + 1L]] <- c(cursor, min(p[1] - 1L, df))
    cursor <- max(cursor, p[2] + 1L)
    if (cursor > df) break
  }
  if (cursor <= df) falt[[length(falt) + 1L]] <- c(cursor, df)
  falt <- Filter(function(p) p[1] <= p[2], falt)
  falt
}

# # Queries cached records with the filters, using parameterized SQL.
consultar_cache <- function(cache_dir, data_inicio, data_fim, ufs = NULL,
                            cods_ibge = NULL, prefixos_cobrade = NULL, fontes = NULL,
                            tipos_arquivo = NULL) {
  cat <- ler_catalogo(cache_dir)
  if (!is.null(fontes)) cat <- cat[cat$fonte %in% fontes, , drop = FALSE]
  if (!is.null(tipos_arquivo)) cat <- cat[cat$tipo_arquivo %in% tipos_arquivo, , drop = FALSE]
  if (nrow(cat) == 0) {
    return(list(dados = esqueleto(0), n_sem_data = 0L))
  }
  con <- abrir_db(cache_dir)
  on.exit(fechar_db(con), add = TRUE)
  lista <- paste(sprintf("'%s'", gsub("'", "''", cat$arquivo)), collapse = ", ")
  sql <- sprintf(
    "SELECT * EXCLUDE (rn) FROM (
       SELECT *, row_number() OVER (PARTITION BY id_registro ORDER BY data_atualizacao DESC) AS rn
       FROM read_parquet([%s], union_by_name = true, hive_partitioning = false)
       WHERE data_evento BETWEEN ? AND ?
     ) WHERE rn = 1", lista)
  params <- list(as.Date(data_inicio), as.Date(data_fim))
  conds <- c()
  if (!is.null(ufs)) {
    conds <- c(conds, sprintf("uf IN (%s)", paste(rep("?", length(ufs)), collapse = ",")))
    params <- c(params, as.list(ufs))
  }
  if (!is.null(cods_ibge)) {
    conds <- c(conds, sprintf("cod_ibge IN (%s)", paste(rep("?", length(cods_ibge)), collapse = ",")))
    params <- c(params, as.list(cods_ibge))
  }
  if (!is.null(prefixos_cobrade)) {
    # aceita o código completo e qualquer código que comece por ele (prefixo)
    conds <- c(conds, paste0("(", paste(rep("cod_cobrade LIKE ? || '%'", length(prefixos_cobrade)),
                                       collapse = " OR "), ")"))
    for (p in prefixos_cobrade) params <- c(params, list(p))
  }
  sql_f <- if (length(conds)) paste0("SELECT * FROM (", sql, ") WHERE ", paste(conds, collapse = " AND ")) else sql
  dados <- tryCatch(
    DBI::dbGetQuery(con, sql_f, params = params),
    error = function(e) {
      erro("desastresR_cache", paste("Falha ao consultar o cache DuckDB:", conditionMessage(e)))
  })
  list(dados = tibble::as_tibble(dados), n_sem_data = NA_integer_)
}

# # Counts records without data_evento (to notify the user), considering state (UF) and municipality.
contar_sem_data <- function(cache_dir, ufs = NULL, cods_ibge = NULL, fontes = NULL,
                            tipos_arquivo = NULL) {
  cat <- ler_catalogo(cache_dir)
  if (!is.null(fontes)) cat <- cat[cat$fonte %in% fontes, , drop = FALSE]
  if (!is.null(tipos_arquivo)) cat <- cat[cat$tipo_arquivo %in% tipos_arquivo, , drop = FALSE]
  if (nrow(cat) == 0) return(0L)
  con <- abrir_db(cache_dir)
  on.exit(fechar_db(con), add = TRUE)
  lista <- paste(sprintf("'%s'", gsub("'", "''", cat$arquivo)), collapse = ", ")
  sql <- sprintf("SELECT count(*) AS n FROM read_parquet([%s], union_by_name = true) WHERE data_evento IS NULL", lista)
  params <- list()
  conds <- c()
  if (!is.null(ufs)) {
    conds <- c(conds, sprintf("uf IN (%s)", paste(rep("?", length(ufs)), collapse = ",")))
    params <- c(params, as.list(ufs))
  }
  if (!is.null(cods_ibge)) {
    conds <- c(conds, sprintf("cod_ibge IN (%s)", paste(rep("?", length(cods_ibge)), collapse = ",")))
    params <- c(params, as.list(cods_ibge))
  }
  if (length(conds)) sql <- paste(sql, "AND", paste(conds, collapse = " AND "))
  r <- tryCatch(DBI::dbGetQuery(con, sql, params = params), error = function(e) data.frame(n = 0L))
  as.integer(r$n)
}
