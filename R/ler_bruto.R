# Reading files exported from portals
#
# The S2iD and Atlas portals are JSF applications that export reports as
# CSV (separator ";" and Latin-1 encoding), XLS (Excel 97) or XLSX. The header
# is not on the first line (there are titles), and the footer contains "Total de ..." rows.

# Key for comparing column names: lowercase, without accents or punctuation.
chave_col <- function(x) {
  x <- sem_acento(x)
  x <- gsub("[^a-z0-9]+", " ", x)
  trimws(x)
}

# Read bytes and return text, trying UTF-8 and falling back to Latin-1.
texto_de_bytes <- function(linhas) {
  txt <- enc2utf8(iconv(linhas, from = "UTF-8", to = "UTF-8", sub = ""))
  bruto <- linhas
# lines that are invalid in UTF-8 become NA during conversion
  invalidas <- is.na(iconv(bruto, from = "UTF-8", to = "UTF-8"))
  if (any(invalidas)) {
    bruto[invalidas] <- iconv(bruto[invalidas], from = "latin1", to = "UTF-8")
  }
  enc2utf8(bruto)
}

# Detect the separator in a sample of lines.
detectar_sep <- function(linhas) {
  amostra <- utils::head(linhas[nzchar(linhas)], 30)
  n_pv <- sum(lengths(gregexpr(";", amostra, fixed = TRUE)) * grepl(";", amostra))
  n_vir <- sum(lengths(gregexpr(",", amostra, fixed = TRUE)) * grepl(",", amostra))
  n_tab <- sum(lengths(gregexpr("\t", amostra, fixed = TRUE)) * grepl("\t", amostra))
  c(";", ",", "\t")[which.max(c(n_pv, n_vir, n_tab))]
}

# Split a line while respecting single and double quotation marks.
dividir_linha <- function(linha, sep) {
  x <- tryCatch(
    utils::read.table(text = linha, sep = sep, quote = "\"", comment.char = "",
                      colClasses = "character", fill = TRUE, na.strings = NULL,
                      check.names = FALSE, stringsAsFactors = FALSE,
                      encoding = "UTF-8"),
    error = function(e) NULL
  )
  if (is.null(x)) return(strsplit(linha, sep, fixed = TRUE)[[1]])
  as.character(unlist(x, use.names = FALSE))
}

# Read CSV as a text matrix.
ler_csv_bruto <- function(caminho) {
  linhas <- readLines(caminho, warn = FALSE, encoding = "bytes")
  linhas <- texto_de_bytes(linhas)
  linhas <- sub("\ufeff", "", linhas)
  sep <- detectar_sep(linhas)
  n_max <- max(lengths(strsplit(linhas, sep, fixed = TRUE)))
  m <- t(vapply(linhas, function(l) {
    v <- dividir_linha(l, sep)
    length(v) <- n_max
    v
  }, character(n_max)))
  if (is.null(dim(m))) m <- matrix(m, nrow = length(linhas), byrow = TRUE)
  list(matriz = m, formato = "csv", sep = sep)
}

# Read XLS/XLSX as a text matrix (empty cells become NA).
ler_excel_bruto <- function(caminho) {
  dados <- readxl::read_excel(caminho, col_names = FALSE, col_types = "text",
                              .name_repair = "minimal", na = c("", "NA"))
  m <- as.matrix(dados)
  m[is.na(m)] <- NA_character_
  ext <- tolower(tools::file_ext(caminho))
  list(matriz = m, formato = ext, sep = NA_character_)
}

# Read any accepted file (csv, txt, xls, xlsx).
ler_bruto <- function(caminho) {
  if (!file.exists(caminho)) {
    erro("desastresR_arquivo", sprintf("Arquivo n\u00e3o encontrado: %s", caminho))
  }
  ext <- tolower(tools::file_ext(caminho))
  if (ext %in% c("csv", "txt", "tsv")) {
    ler_csv_bruto(caminho)
  } else if (ext %in% c("xls", "xlsx")) {
    ler_excel_bruto(caminho)
  } else {
# try zip (some portals export a .zip containing a CSV)
    if (ext == "zip") {
      conteudo <- utils::unzip(caminho, exdir = tempfile("desastresR_zip"))
      alvo <- conteudo[grepl("\\.(csv|xls|xlsx)$", conteudo, ignore.case = TRUE)][1]
      if (is.na(alvo)) {
        erro("desastresR_arquivo", sprintf("O arquivo %s n\u00e3o cont\u00e9m CSV nem planilha.", basename(caminho)))
      }
      return(ler_bruto(alvo))
    }
    erro("desastresR_arquivo", sprintf(
      "Formato n\u00e3o suportado: .%s. Use CSV, XLS ou XLSX exportado do portal.", ext))
  }
}

# Locate the header row and return list(dados, preambulo, rodape).
localizar_tabela <- function(bruto, exige = list()) {
  m <- bruto$matriz
  if (nrow(m) == 0) {
    erro("desastresR_arquivo", "Arquivo vazio.")
  }
  linhas_chave <- apply(m, 1, function(l) paste(chave_col(l[!is.na(l)]), collapse = " | "))
# header: row containing "uf" in isolation and at least one identifying column
  tem_uf <- grepl("(^|\\| )uf( \\||$)", linhas_chave)
  ident <- grepl("municipio|codigo ibge|protocolo", linhas_chave)
  cab <- which(tem_uf & ident)
  if (!length(cab)) {
# alternative: row containing "codigo ibge"
    cab <- which(grepl("codigo ibge", linhas_chave))
  }
  if (!length(cab)) {
    erro("desastresR_arquivo",
         "N\u00e3o encontrei a linha de cabe\u00e7alho (uma linha com \"UF\" e \"Munic\u00edpio\" ou \"C\u00f3digo IBGE\"). Confira se o arquivo \u00e9 um export do S2iD/Atlas.")
  }
  h <- cab[1]
  nomes <- as.character(m[h, ])
  nomes[is.na(nomes)] <- ""
# preamble: text before the header
  pre <- if (h > 1) paste(apply(m[seq_len(h - 1), , drop = FALSE], 1,
                                function(l) paste(l[!is.na(l)], collapse = " ")), collapse = "\n") else ""
  corpo <- m[(h + 1):nrow(m), , drop = FALSE]
# footer: rows starting with "Total" or rows that are entirely empty
  primeira <- chave_col(corpo[, 1])
  eh_total <- grepl("^total", primeira) | grepl("^total", apply(corpo[, seq_len(min(3, ncol(corpo))), drop = FALSE], 1,
                                                               paste, collapse = " "))
  vazia <- apply(corpo, 1, function(l) all(is.na(l) | trimws(l) == ""))
  corpo <- corpo[!eh_total & !vazia, , drop = FALSE]
  df <- as.data.frame(corpo, stringsAsFactors = FALSE, check.names = FALSE)
  nomes_vazios <- nomes == ""
  nomes_vazios[1] <- FALSE
  nomes[nomes_vazios] <- paste0("V", which(nomes_vazios))
  names(df) <- nomes
  # remove colunas totalmente vazias
  df <- df[, vapply(df, function(cc) any(!is.na(cc) & trimws(cc) != ""), logical(1)), drop = FALSE]
  list(dados = df, preambulo = pre, formato = bruto$formato)
}

# Find a column whose name matches the pattern (regex in chave_col).
achar_cola <- function(nomes, padrao, obrigatoria = FALSE, rotulo = NULL) {
  j <- casar_cols(nomes, padrao)
  if (!length(j)) {
    if (obrigatoria) {
      erro("desastresR_colunas", sprintf(
        "Coluna obrigat\u00f3ria n\u00e3o encontrada: %s. Colunas no arquivo: %s.",
        if (is.null(rotulo)) padrao else rotulo, paste(nomes, collapse = ", ")))
    }
    return(NA_integer_)
  }
  j[1]
}

# Same as achar_cola, but returns all matching columns.
achar_colas <- function(nomes, padrao) {
  casar_cols(nomes, padrao)
}

# Match a pattern against column names: first with spaces ("data dou"),
# then without spaces ("datadodou", for names such as "Data do D.O.U.").
casar_cols <- function(nomes, padrao) {
  k <- chave_col(nomes)
  j <- which(grepl(padrao, k, perl = TRUE))
  if (!length(j)) {
    j <- which(grepl(gsub(" ", "", padrao), gsub(" ", "", k), perl = TRUE))
  }
  j
}

# Sum numerical columns (ignoring NA).
soma_cols <- function(df, idx) {
  idx <- idx[!is.na(idx)]
  if (!length(idx)) return(rep(NA_real_, nrow(df)))
  vals <- lapply(idx, function(j) num_br(df[[j]]))
# sum ignoring missing values; NA if all columns are missing in the row
  tudo_na <- Reduce(`&`, lapply(vals, is.na))
  vals_zero <- lapply(vals, function(v) { v[is.na(v)] <- 0; v })
  soma <- Reduce(`+`, vals_zero)
  soma[tudo_na] <- NA_real_
  soma
}
