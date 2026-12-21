# Reading S2iD and Atlas exports

# Default output schema of the package.
colunas_padrao <- function() {
  c("id_registro", "fonte", "tipo_arquivo", "cod_ibge", "municipio", "uf",
    "cod_cobrade", "tipo_desastre", "categoria", "grupo", "subgrupo",
    "data_evento", "data_registro", "data_reconhecimento", "data_vigencia",
    "situacao", "status_processo", "populacao",
    "mortos", "feridos", "enfermos", "desabrigados", "desalojados",
    "desaparecidos", "outros_afetados", "afetados",
    "moradias_danificadas", "moradias_destruidas", "danos_instalacoes_publicas",
    "danos_materiais_valor", "prejuizo_publico", "prejuizo_privado", "prejuizo_economico",
    "protocolo", "numero_decreto", "numero_portaria", "numero_dou", "processo",
    "longitude", "latitude", "origem_coordenada", "arquivo_origem", "data_atualizacao")
}

esqueleto <- function(n) {
  nomes <- colunas_padrao()
  lista <- lapply(setNames(nomes, nomes), function(cc) rep(NA, n))
  tibble::as_tibble(lista)
}

# Identify the report type from the file columns.
detectar_tipo_arquivo <- function(nomes) {
  k <- chave_col(nomes)
  tem <- function(p) any(grepl(p, k, perl = TRUE))
  if (tem("^obitos$") && tem("cobrade")) return("atlas")
  if (tem("^protocolo$") && (tem("^dh mortos$") || tem("^dh "))) return("danos_informados")
  if (tem("codigo ibge") && tem("desastre") && (tem("dou") || tem("decreto"))) return("reconhecimentos_realizados")
  if (tem("cobrade") && tem("vigencia")) return("reconhecimentos_vigentes")
  if (tem("^protocolo$") && tem("status")) return("danos_informados")
  if (tem("codigo ibge") && tem("se ecp")) return("reconhecimentos_realizados")
  erro("desastresR_tipo_arquivo", paste0(
    "N\u00e3o consegui identificar o tipo de relat\u00f3rio deste arquivo.\n",
    "Colunas encontradas: ", paste(nomes, collapse = ", "), ".\n",
    "Relat\u00f3rios aceitos: \"Relat\u00f3rio Gerencial - Danos informados\", \"... Reconhecimentos realizados\", ",
    "\"... Reconhecimentos vigentes\" (S2iD) e a base do Atlas Digital de Desastres."))
}

# Event date from the S2iD protocol.
# Protocol: "UF-F-IBGE-COBRADE-AAAAMMDD" (e.g., MG-F-3140001-24200-20151105).
data_do_protocolo <- function(protocolo) {
  p <- trimws(as.character(protocolo))
  m <- regexpr("[0-9]{8}\\s*$", p)
  dt <- rep(as.Date(NA), length(p))
  ok <- !is.na(m) & m > 0
  if (any(ok)) {
    s <- regmatches(p[ok], regexpr("[0-9]{8}\\s*$", p[ok]))
    dt[ok] <- como_data(paste0(substr(s, 1, 4), "-", substr(s, 5, 6), "-", substr(s, 7, 8)))
    fora <- !is.na(dt) & (dt < as.Date("1990-01-01") | dt > as.Date("2100-12-31"))
    dt[fora] <- NA
  }
  dt
}

cod_ibge_do_protocolo <- function(protocolo) {
  p <- trimws(as.character(protocolo))
  p[is.na(p)] <- ""
  partes <- strsplit(p, "-", fixed = TRUE)
  out <- vapply(partes, function(v) {
    d <- v[grepl("^[0-9]{7}$", v)]
    if (length(d)) d[1] else NA_character_
  }, "")
  out[is.na(protocolo) | p == ""] <- NA_character_
  out
}

# Standardize the "Reported damages" report.
padronizar_danos <- function(df, origem) {
  n <- nrow(df)
  out <- esqueleto(n)
  nm <- names(df)
  i_uf <- achar_cola(nm, "^uf$", TRUE)
  i_mun <- achar_cola(nm, "^municipio$", TRUE)
  i_prot <- achar_cola(nm, "^protocolo$", TRUE)
  i_reg <- achar_cola(nm, "^registro$")
  i_cob <- achar_cola(nm, "^cobrade$", TRUE)
  i_st <- achar_cola(nm, "^status$|^status do processo$|situacao do processo")

  out$fonte <- "s2id"
  out$tipo_arquivo <- "danos_informados"
  out$uf <- normalizar_uf_arquivo(df[[i_uf]])
  out$protocolo <- trimws(df[[i_prot]])
  out$cod_ibge <- cod_ibge_do_protocolo(out$protocolo)
# municipality name: use IBGE when the code is known
  out$municipio <- padronizar_nomes_municipios(out$cod_ibge, trimws(df[[i_mun]]))
  if (!is.na(i_reg)) out$data_registro <- como_data(df[[i_reg]])
  out$data_evento <- data_do_protocolo(out$protocolo)
# without a date in the protocol, use the record date and warn
  sem <- is.na(out$data_evento) & !is.na(out$data_registro)
  if (any(sem)) {
    out$data_evento[sem] <- out$data_registro[sem]
    aviso(sprintf(
      "%d registro(s) sem data leg\u00edvel no protocolo; usei a data de registro no sistema como data_evento.",
      sum(sem)))
  }
  if (!is.na(i_st)) out$status_processo <- trimws(df[[i_st]])

  out$populacao <- num_br(df[[achar_cola(nm, "^populacao$")]] %||% NA)
  out$mortos <- num_br(df[[achar_cola(nm, "^dh mortos$")]] %||% NA)
  out$feridos <- num_br(df[[achar_cola(nm, "^dh feridos$")]] %||% NA)
  out$enfermos <- num_br(df[[achar_cola(nm, "^dh enfermos$")]] %||% NA)
  out$desabrigados <- num_br(df[[achar_cola(nm, "^dh desabrigados$")]] %||% NA)
  out$desalojados <- num_br(df[[achar_cola(nm, "^dh desalojados$")]] %||% NA)
  out$desaparecidos <- num_br(df[[achar_cola(nm, "^dh desaparecidos$")]] %||% NA)
  out$outros_afetados <- num_br(df[[achar_cola(nm, "^dh outros")]] %||% NA)
  dh <- c("mortos", "feridos", "enfermos", "desabrigados", "desalojados", "desaparecidos", "outros_afetados")
  out$afetados <- soma_cols(as.data.frame(out[dh]), seq_along(dh))

  out$moradias_danificadas <- num_br(df[[achar_cola(nm, "^dm unidades habitacionais danificadas$")]] %||% NA)
  out$moradias_destruidas <- num_br(df[[achar_cola(nm, "^dm unidades habitacionais destruidas$")]] %||% NA)
  out$danos_instalacoes_publicas <- soma_cols(df, c(
    achar_colas(nm, "^dm instalacoes publicas .* (danificadas|destruidas)$"),
    achar_colas(nm, "^dm obras de infraestrutura publica .* (danificadas|destruidas)$")))
  out$danos_materiais_valor <- soma_cols(df, c(
    achar_colas(nm, "^dm .* valor")))
  out$prejuizo_publico <- soma_cols(df, achar_colas(nm, "^pepl"))
  out$prejuizo_privado <- soma_cols(df, achar_colas(nm, "^pepr"))
  out$prejuizo_economico <- soma_cols(
    as.data.frame(out[c("prejuizo_publico", "prejuizo_privado")]), 1:2)

  cob <- padronizar_cobrade(df[[i_cob]])
  out$cod_cobrade <- cob$cod_cobrade
  out$tipo_desastre <- cob$tipo_desastre
  out$categoria <- cob$categoria
  out$grupo <- cob$grupo
  out$subgrupo <- cob$subgrupo
  out$id_registro <- paste0("s2id-danos-", out$protocolo)
  finalizar(out, origem)
}

# Standardize the "Granted recognitions" report.
padronizar_realizados <- function(df, origem) {
  n <- nrow(df)
  out <- esqueleto(n)
  nm <- names(df)
  out$fonte <- "s2id"
  out$tipo_arquivo <- "reconhecimentos_realizados"
  out$uf <- normalizar_uf_arquivo(df[[achar_cola(nm, "^uf$", TRUE)]])
  out$cod_ibge <- so_digitos(df[[achar_cola(nm, "codigo ibge|codigo do ibge|^ibge$", TRUE)]])
  out$municipio <- padronizar_nomes_municipios(out$cod_ibge, NA)
  cob <- padronizar_cobrade(df[[achar_cola(nm, "^desastre", TRUE)]])
  out$cod_cobrade <- cob$cod_cobrade
  out$tipo_desastre <- cob$tipo_desastre
  out$categoria <- cob$categoria
  out$grupo <- cob$grupo
  out$subgrupo <- cob$subgrupo
  out$situacao <- normalizar_situacao(df[[achar_cola(nm, "se ecp|^situacao$|^tipo de decreto$")]] %||% NA)
  out$numero_decreto <- txt(df[[achar_cola(nm, "n.* decreto")]] %||% NA)
  out$numero_portaria <- txt(df[[achar_cola(nm, "n.* portaria")]] %||% NA)
  out$numero_dou <- txt(df[[achar_cola(nm, "dou")]] %||% NA)
  out$processo <- txt(df[[achar_cola(nm, "^processo$")]] %||% NA)
  data_dou <- como_data(df[[achar_cola(nm, "data .*dou")]] %||% NA)
  data_portaria <- como_data(df[[achar_cola(nm, "data .*portaria")]] %||% NA)
# federal recognition date: publication in the Official Gazette (DOU), where the recognition ordinance is published
  out$data_reconhecimento <- data_dou
  falta <- is.na(out$data_reconhecimento)
  out$data_reconhecimento[falta] <- data_portaria[falta]
  out$id_registro <- paste0("s2id-realizados-", out$uf, "-", out$cod_ibge, "-",
                            cob$cod_cobrade, "-", ifelse(is.na(out$data_reconhecimento), "s/d",
                                                         format(out$data_reconhecimento)),
                            "-", ifelse(is.na(out$numero_portaria), "", out$numero_portaria))
  aviso(paste(
    "O relat\u00f3rio \"Reconhecimentos realizados\" n\u00e3o traz a data do evento, s\u00f3 as datas do decreto,",
    "da portaria e do DOU. Por isso `data_evento` fica vazia e o filtro por per\u00edodo n\u00e3o funciona",
    "com esse relat\u00f3rio. Use o \"Relat\u00f3rio Gerencial - Danos informados\" para consultas por per\u00edodo."))
  finalizar(out, origem)
}

# Standardize the "Current recognitions" report.
padronizar_vigentes <- function(df, origem) {
  n <- nrow(df)
  out <- esqueleto(n)
  nm <- names(df)
  out$fonte <- "s2id"
  out$tipo_arquivo <- "reconhecimentos_vigentes"
  out$uf <- normalizar_uf_arquivo(df[[achar_cola(nm, "^uf$", TRUE)]])
  mun <- trimws(df[[achar_cola(nm, "^municipio$", TRUE)]])
  out$cod_ibge <- codigo_por_nome(mun, out$uf)
  out$municipio <- padronizar_nomes_municipios(out$cod_ibge, mun)
  cob <- padronizar_cobrade(df[[achar_cola(nm, "^cobrade$", TRUE)]])
  out$cod_cobrade <- cob$cod_cobrade
  out$tipo_desastre <- cob$tipo_desastre
  out$categoria <- cob$categoria
  out$grupo <- cob$grupo
  out$subgrupo <- cob$subgrupo
  out$situacao <- normalizar_situacao(df[[achar_cola(nm, "situacao|se ecp")]] %||% NA)
  out$data_evento <- como_data(df[[achar_cola(nm, "data de ocorrencia|ocorrencia")]] %||% NA)
  out$data_vigencia <- como_data(df[[achar_cola(nm, "vigencia")]] %||% NA)
  out$id_registro <- paste0("s2id-vigentes-", out$uf, "-", out$cod_ibge, "-",
                            cob$cod_cobrade, "-", ifelse(is.na(out$data_evento), "s/d",
                                                         format(out$data_evento)))
  finalizar(out, origem)
}

# Standardize the database of the Brazilian Digital Atlas of Disasters (Atlas Digital).
padronizar_atlas <- function(df, origem) {
  n <- nrow(df)
  out <- esqueleto(n)
  nm <- names(df)
  out$fonte <- "atlas"
  out$tipo_arquivo <- "atlas"
  out$uf <- normalizar_uf_arquivo(df[[achar_cola(nm, "^uf$", TRUE)]])
  out$protocolo <- txt(df[[achar_cola(nm, "^protocolo$")]] %||% NA)
  out$cod_ibge <- cod_ibge_do_protocolo(out$protocolo)
  vazio <- is.na(out$cod_ibge)
  if (any(vazio)) {
    out$cod_ibge[vazio] <- so_digitos(df[[achar_cola(nm, "codigo ibge|^ibge$")]] %||% NA)[vazio]
  }
  mun <- trimws(df[[achar_cola(nm, "^municipio$")]] %||% NA)
  out$municipio <- padronizar_nomes_municipios(out$cod_ibge, mun)
  cob <- padronizar_cobrade(df[[achar_cola(nm, "^cobrade$|^tipo")[1]]])
  out$cod_cobrade <- cob$cod_cobrade
  out$tipo_desastre <- cob$tipo_desastre
  out$categoria <- cob$categoria
  out$grupo <- cob$grupo
  out$subgrupo <- cob$subgrupo
  col <- function(p) { j <- achar_cola(nm, p); if (is.na(j)) NA else df[[j]] }
  out$data_registro <- como_data(col("^registro$|^data"))
  out$data_evento <- data_do_protocolo(out$protocolo)
  out$data_evento[is.na(out$data_evento)] <- out$data_registro[is.na(out$data_evento)]
  out$status_processo <- txt(col("^status$"))
  out$mortos <- num_br(col("^obitos$|^dh mortos$"))
  out$feridos <- num_br(col("^feridos$|^dh feridos$"))
  out$enfermos <- num_br(col("^enfermos$|^dh enfermos$"))
  out$desabrigados <- num_br(col("^desabrigados$|^dh desabrigados$"))
  out$desalojados <- num_br(col("^desalojados$|^dh desalojados$"))
  out$desaparecidos <- num_br(col("^desaparecidos$|^dh desaparecidos$"))
  out$outros_afetados <- num_br(col("^outros$|^dh outros"))
  dh <- c("mortos", "feridos", "enfermos", "desabrigados", "desalojados", "desaparecidos", "outros_afetados")
  out$afetados <- soma_cols(as.data.frame(out[dh]), seq_along(dh))
  out$moradias_danificadas <- num_br(col("^habt danif$|^hab danif|moradias? danif"))
  out$moradias_destruidas <- num_br(col("^hab dest$|^hab dest|moradias? destr"))
  out$danos_instalacoes_publicas <- soma_cols(df, c(
    achar_colas(nm, "^(saude|ensino|outros|comuni|infra) (dest|danif)$")))
  out$prejuizo_publico <- soma_cols(df, achar_colas(nm, "^(saude|agua|esgoto|limpeza|pragas|energia|telecom|transportes|combustiveis|seguranca|ensino)$"))
  out$prejuizo_privado <- soma_cols(df, achar_colas(nm, "^(agricultura|pecuaria|industria|comercio|servicos)$"))
  out$prejuizo_economico <- soma_cols(as.data.frame(out[c("prejuizo_publico", "prejuizo_privado")]), 1:2)
  out$id_registro <- paste0("atlas-", ifelse(is.na(out$protocolo), paste0(out$cod_ibge, "-", cob$cod_cobrade,
                                                                          "-", seq_len(n)),
                                             out$protocolo))
  finalizar(out, origem)
}

# Final adjustments common to all sources.
finalizar <- function(out, origem) {
  out$arquivo_origem <- basename(origem)
  out$data_atualizacao <- Sys.Date()
  out$origem_coordenada <- NA_character_
  out$longitude <- NA_real_
  out$latitude <- NA_real_
  out <- out[, colunas_padrao(), drop = FALSE]
  out
}

txt <- function(x) {
  x <- trimws(as.character(x))
  x[x %in% c("", "NA")] <- NA_character_
  x
}

`%||%` <- function(a, b) if (is.null(a) || length(a) == 0) b else a

# UF in a file: accepts an abbreviation; full names are converted without a fatal error.
normalizar_uf_arquivo <- function(x) {
  x <- toupper(trimws(as.character(x)))
  x[x == ""] <- NA_character_
  ruins <- unique(x[!is.na(x) & !(x %in% UF_TABELA$uf)])
  for (r in ruins) {
    ok <- suppressWarnings(tryCatch(normalizar_uf(r), desastresR_error = function(e) NULL))
    if (!is.null(ok) && length(ok) == 1L) x[x == r] <- ok
  }
  x
}

# "SE", "ECP", "E.C.P.", "Situação de Emergência" -> "SE" / "ECP"
normalizar_situacao <- function(x) {
  x <- chave_col(txt(x))
  out <- rep(NA_character_, length(x))
  out[grepl("^ecp|estado de calamidade|^calamidade", x)] <- "ECP"
  out[grepl("^se$|^s e$|situacao de emergencia|^emergencia", x)] <- "SE"
  out
}

# IBGE code from the municipality name + UF.
codigo_por_nome <- function(municipio, uf) {
  tab <- tabela_municipios()
  k <- chave_texto(municipio)
  chave <- paste(tab$uf, tab$chave)
  tab$cod_ibge[match(paste(uf, k), chave)]
}

# Read the raw data and standardize it according to the file type.
padronizar_arquivo <- function(caminho, tipo_arquivo = "auto") {
  bruto <- ler_bruto(caminho)
  tab <- localizar_tabela(bruto)
  if (grepl("ilustrativ|exemplo|fictic|sintetic", chave_col(tab$preambulo))) {
    info(sprintf("%s: arquivo marcado como ilustrativo/ficct\u00edcio (n\u00e3o s\u00e3o dados oficiais).",
                 basename(caminho)))
  }
  if (nrow(tab$dados) == 0) {
    erro("desastresR_arquivo", sprintf("%s: o arquivo n\u00e3o tem registros abaixo do cabe\u00e7alho.", basename(caminho)))
  }
  tipo <- if (identical(tipo_arquivo, "auto")) detectar_tipo_arquivo(names(tab$dados)) else tipo_arquivo
  out <- switch(tipo,
    danos_informados = padronizar_danos(tab$dados, caminho),
    reconhecimentos_realizados = padronizar_realizados(tab$dados, caminho),
    reconhecimentos_vigentes = padronizar_vigentes(tab$dados, caminho),
    atlas = padronizar_atlas(tab$dados, caminho),
    erro("desastresR_tipo_arquivo", sprintf("Tipo de arquivo desconhecido: %s", tipo)))
  sem_cob <- is.na(out$cod_cobrade)
  if (any(sem_cob)) {
    aviso(sprintf("%d registro(s) em %s com tipo COBRADE n\u00e3o reconhecido (ficaram com cod_cobrade = NA).",
                  sum(sem_cob), basename(caminho)))
  }
  out
}

#' Read an exported S2iD file
#'
#' Read a report downloaded manually from the S2iD portal
#' (<https://s2id.mi.gov.br/paginas/relatorios/>) and return the records in the
#' package standard format. Useful when automatic downloading is not possible,
#' for example on connections outside Brazil (S2iD only accepts IP addresses in
#' Brazil).
#'
#' Accepted reports (JSF application exports CSV, XLS or XLSX):
#' * "Reported damages" report: has the event date (extracted from the
#' protocol), process status, human and material damages, and losses.
#' This is the recommended report for filtering by period.
#' * "Granted recognitions" report: has the federal recognition date (DOU/ordinance),
#' but does not have the event date.
#' * "Current recognitions" report: current validity periods.
#'
#' The report type is detected from the file columns.
#'
#' @param caminho File path (CSV, XLS or XLSX).
#' @param tipo_arquivo "auto" (default) detects the type; or one of
#' "danos_informados", "reconhecimentos_realizados",
#' "reconhecimentos_vigentes".
#' @param verbose Show messages (default `TRUE`).
#' @return A standardized `tibble` (without coordinates; see [baixar_desastres()]
#' to join the municipality centroid).
#' @seealso [baixar_desastres()], [ler_atlas()].
#' @export
#' @examples
#' # example file included with the package (illustrative data, in S2iD format)
#' arq <- system.file("extdata", "s2id_danos_informados_exemplo.csv", package = "desastresR")
#' ler_s2id(arq)
ler_s2id <- function(caminho, tipo_arquivo = c("auto", "danos_informados",
                                               "reconhecimentos_realizados",
                                               "reconhecimentos_vigentes"),
                     verbose = TRUE) {
  tipo_arquivo <- match.arg(tipo_arquivo)
  if (length(caminho) > 1) {
    partes <- lapply(caminho, function(cc) padronizar_arquivo(cc, tipo_arquivo))
    return(unir_padrao(partes))
  }
  padronizar_arquivo(caminho, tipo_arquivo)
}

#' Read an exported Brazilian Digital Atlas of Disasters file
#'
#' Read the exported database from the Brazilian Digital Atlas of Disasters
#' (<https://atlasdigital.mdr.gov.br/>, municipal database since 1991) and return
#' the records in the package standard format. The Atlas is a complementary source:
#' its records are aggregated by municipality and may not have a protocol.
#'
#' @param caminho File path (CSV, XLS or XLSX).
#' @param verbose Show messages.
#' @return A standardized `tibble`, with `fonte = "atlas"`.
#' @seealso [ler_s2id()], [baixar_desastres()].
#' @export
#' @examples
#' arq <- system.file("extdata", "atlas_exemplo.csv", package = "desastresR")
#' ler_atlas(arq)
ler_atlas <- function(caminho, verbose = TRUE) {
  if (length(caminho) > 1) {
    return(unir_padrao(lapply(caminho, ler_atlas)))
  }
  padronizar_arquivo(caminho, "atlas")
}

# Join standardized chunks, removing duplicates by id_registro.
unir_padrao <- function(partes) {
  out <- do.call(rbind, lapply(partes, as.data.frame, stringsAsFactors = FALSE))
  out <- out[!duplicated(out$id_registro), , drop = FALSE]
  tibble::as_tibble(out)
}
