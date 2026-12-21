# Text normalization, UF, municipalities, and numbers --------------------

# IBGE table of municipalities: cod_ibge, municipio, uf, key (name without accents,
# lowercase, only letters and digits). Generated from the IBGE localities
# API (see tools/gerar_sysdata.R) and saved in R/sysdata.rda.

# Removes accents, punctuation, and repeated spaces.
#
# @param x character vector.
# @return lowercase vector, without accents or extra spaces.
sem_acento <- function(x) {
  x <- as.character(x)
  out <- suppressWarnings(iconv(x, from = "", to = "ASCII//TRANSLIT"))
  # iconv fails on some systems; in that case it replaces known accents
  falhas <- is.na(out) & !is.na(x)
  if (any(falhas)) {
    out[falhas] <- chartr(
      "\u00e1\u00e0\u00e2\u00e3\u00e4\u00e9\u00e8\u00ea\u00eb\u00ed\u00ec\u00ee\u00ef\u00f3\u00f2\u00f4\u00f5\u00f6\u00fa\u00f9\u00fb\u00fc\u00e7\u00c1\u00c0\u00c2\u00c3\u00c4\u00c9\u00c8\u00ca\u00cb\u00cd\u00cc\u00ce\u00cf\u00d3\u00d2\u00d4\u00d5\u00d6\u00da\u00d9\u00db\u00dc\u00c7\u00f1\u00d1",
      "aaaaaeeeeiiiiooooouuuucAAAAAEEEEIIIIOOOOOUUUUCnN",
      enc2utf8(x[falhas])
    )
  }
  out <- gsub("['`\u00b4\u2019\u2018]", "", out)
  out <- gsub("[[:space:]]+", " ", out)
  out <- trimws(tolower(out))
  out[is.na(x)] <- NA_character_
  out
}

# Comparison key: no accents, only letters and digits.
# "Sant`Ana do Livramento" -> "santana do livramento" -> "santanadolivramento"
chave_texto <- function(x) {
  x <- sem_acento(x)
  na <- is.na(x)
  x <- gsub("[^a-z0-9 ]", "", x)
  x <- gsub(" ", "", x)
  x[na] <- NA_character_
  x
}

# Extracts only the digits.
so_digitos <- function(x) {
  x <- as.character(x)
  out <- gsub("[^0-9]", "", x)
  out[!is.na(x) & out == ""] <- NA_character_
  out[is.na(x)] <- NA_character_
  out
}

# Converts text to a number, accepting Brazilian format ("1.234,56"),
# American format ("1,234.56"), "-" and empty as missing.
num_br <- function(x) {
  if (is.numeric(x)) return(as.numeric(x))
  x <- as.character(x)
  x <- trimws(x)
  x[x %in% c("", "-", "--", "NA", "na", "N/A", "null", "NULL", "n\u00e3o informado")] <- NA
  out <- rep(NA_real_, length(x))
  for (i in seq_along(x)) {
    v <- x[i]
    if (is.na(v)) next
    v <- gsub("[R$%[:space:]]", "", v)
    v <- gsub("[^0-9,.-]", "", v)
    if (v == "") next
    if (grepl(",", v, fixed = TRUE)) {
      v <- gsub("\\.", "", v)
      v <- gsub(",", ".", v, fixed = TRUE)
    } else if (grepl("\\.[0-9]{3}", v) && !grepl("\\.[0-9]{1,2}$", v)) {
      v <- gsub("\\.", "", v)
    }
    out[i] <- suppressWarnings(as.numeric(v))
  }
  out
}

# Converts dates in several formats: "05/11/2015", "2015-11-05",
# "05/11/2015 00:00:00", Excel serial numbers, and Date/POSIXct objects.
como_data <- function(x) {
  if (inherits(x, "Date")) return(x)
  if (inherits(x, c("POSIXct", "POSIXlt"))) return(as.Date(x))
  if (is.numeric(x)) {
    out <- as.Date(x, origin = "1899-12-30")
    out[x < 1 | x > 80000] <- NA
    return(out)
  }
  x <- trimws(as.character(x))
  x[x %in% c("", "-", "NA")] <- NA
  out <- rep(as.Date(NA), length(x))
  fmt <- c("%d/%m/%Y", "%Y-%m-%d", "%d-%m-%Y", "%d.%m.%Y", "%Y/%m/%d", "%m/%d/%Y")
  pend <- !is.na(x)
  for (f in fmt) {
    if (!any(pend)) break
    txt <- substr(x[pend], 1, 10)
    tent <- as.Date(txt, format = f)
    # only accepts if the date exists and the text matches the format (R accepts
    # different separators and impossible dates, such as 31/02)
    ok <- !is.na(tent) & format(tent, f) == txt
    idx <- which(pend)[ok]
    out[idx] <- tent[ok]
    pend[idx] <- FALSE
  }
  # 2-digit year: 05/11/15
  if (any(pend)) {
    txt <- x[pend]
    tent <- as.Date(txt, format = "%d/%m/%y")
    ok <- !is.na(tent) & nchar(txt) == 8 & format(tent, "%d/%m/%y") == txt
    idx <- which(pend)[ok]
    out[idx] <- tent[ok]
    pend[idx] <- FALSE
  }
  # Excel serial number as text
  if (any(pend)) {
    num <- suppressWarnings(as.numeric(x[pend]))
    ok <- !is.na(num) & num > 20000 & num < 80000
    idx <- which(pend)[ok]
    out[idx] <- as.Date(num[ok], origin = "1899-12-30")
  }
  out
}

# Accepts Date, POSIXct, or "AAAA-MM-DD" / "DD/MM/AAAA" text and returns Date.
como_data_arg <- function(x, nome, obrigatorio = TRUE) {
  if (is.null(x)) {
    if (obrigatorio) erro("desastresR_arg", sprintf("Informe `%s`.", nome))
    return(NULL)
  }
  d <- como_data(x)
  if (length(d) != 1L || is.na(d)) {
    erro("desastresR_arg", sprintf(
      "`%s` deve ser uma data v\u00e1lida (ex.: \"2024-05-01\" ou as.Date(\"2024-05-01\")), n\u00e3o %s.",
      nome, paste(deparse(x), collapse = " ")))
  }
  d
}

# States (UF): abbreviation, name, or IBGE code -> abbreviation.
UF_TABELA <- data.frame(
  uf = c("AC","AL","AP","AM","BA","CE","DF","ES","GO","MA","MT","MS","MG","PA",
         "PB","PR","PE","PI","RJ","RN","RS","RO","RR","SC","SP","SE","TO"),
  cod_uf_ibge = c(12, 27, 16, 13, 29, 23, 53, 32, 52, 21, 51, 50, 31, 15,
                  25, 41, 26, 22, 33, 24, 43, 11, 14, 42, 35, 28, 17),
  nome = c("Acre","Alagoas","Amap\u00e1","Amazonas","Bahia","Cear\u00e1",
           "Distrito Federal","Esp\u00edrito Santo","Goi\u00e1s","Maranh\u00e3o",
           "Mato Grosso","Mato Grosso do Sul","Minas Gerais","Par\u00e1",
           "Para\u00edba","Paran\u00e1","Pernambuco","Piau\u00ed","Rio de Janeiro",
           "Rio Grande do Norte","Rio Grande do Sul","Rond\u00f4nia","Roraima",
           "Santa Catarina","S\u00e3o Paulo","Sergipe","Tocantins"),
  stringsAsFactors = FALSE
)

# Normalizes UF(s). Accepts "rs", "RS", "Rio Grande do Sul", "43".
# Throws an error with a clear message for invalid values.
# `silencioso = TRUE`: unknown values become NA (used to compare
# UF columns in a database, not to validate user input).
normalizar_uf <- function(uf, silencioso = FALSE) {
  if (is.null(uf)) return(NULL)
  # no unique(): output preserves input size (vectorized by row)
  uf <- as.character(uf)
  chave_nome <- chave_texto(UF_TABELA$nome)
  out <- rep(NA_character_, length(uf))
  for (i in seq_along(uf)) {
    v <- uf[i]
    cand <- toupper(trimws(v))
    if (cand %in% UF_TABELA$uf) {
      out[i] <- cand
      next
    }
    k <- chave_texto(v)
    j <- which(chave_nome == k)
    if (length(j) == 0 && grepl("^[0-9]{1,2}$", k)) {
      j <- which(UF_TABELA$cod_uf_ibge == as.integer(k))
    }
    if (length(j) == 0) {
      if (isTRUE(silencioso)) next
      erro("desastresR_uf_invalida", sprintf(
        "UF inv\u00e1lida: \"%s\". Use a sigla (\"RS\"), o nome (\"Rio Grande do Sul\") ou o c\u00f3digo IBGE (43). UFs v\u00e1lidas: %s.",
        v, paste(UF_TABELA$uf, collapse = ", ")))
    }
    out[i] <- UF_TABELA$uf[j[1]]
  }
  out
}

uf_por_codigo_ibge <- function(cod_ibge) {
  UF_TABELA$uf[match(substr(as.character(cod_ibge), 1, 2),
                     sprintf("%02d", UF_TABELA$cod_uf_ibge))]
}

# Resolves municipalities (name or 7-digit IBGE code) to IBGE codes.
#
# @param municipio vector of names or codes.
# @param uf UF(s) supplied by the user (can be NULL) to break ties.
# @return data.frame with municipio_informado, cod_ibge, municipio, uf.
resolver_municipios <- function(municipio, uf = NULL) {
  if (is.null(municipio)) return(NULL)
  municipio <- unique(as.character(municipio))
  uf <- normalizar_uf(uf)
  tab <- tabela_municipios()
  res <- vector("list", length(municipio))
  for (i in seq_along(municipio)) {
    v <- municipio[i]
    d <- so_digitos(v)
    if (!is.na(d) && nchar(d) == 7) {
      j <- which(tab$cod_ibge == d)
      if (length(j) == 0) {
        erro("desastresR_municipio_invalido", sprintf(
          "O c\u00f3digo IBGE \"%s\" n\u00e3o existe na lista de munic\u00edpios (IBGE 2024). Confira os 7 d\u00edgitos.", v))
      }
      res[[i]] <- data.frame(municipio_informado = v, cod_ibge = tab$cod_ibge[j],
                             municipio = tab$municipio[j], uf = tab$uf[j],
                             stringsAsFactors = FALSE)
      next
    }
    if (!is.na(d) && grepl("^[0-9]+$", d) && nchar(d) != 7) {
      erro("desastresR_municipio_invalido", sprintf(
        "C\u00f3digo de munic\u00edpio \"%s\" inv\u00e1lido: o c\u00f3digo IBGE tem 7 d\u00edgitos.", v))
    }
    k <- chave_texto(v)
    cand <- tab[tab$chave == k, , drop = FALSE]
    if (nrow(cand) == 0) {
      cand <- tab[tab$chave_sem_artigos == k, , drop = FALSE]
    }
    if (!is.null(uf)) cand <- cand[cand$uf %in% uf, , drop = FALSE]
    if (nrow(cand) == 0) {
      # municipality exists, but in another UF?
      outro <- tab[tab$chave == k | tab$chave_sem_artigos == k, , drop = FALSE]
      if (nrow(outro) > 0) {
        erro("desastresR_filtro", sprintf(
          "O munic\u00edpio \"%s\" existe, mas em %s, n\u00e3o em %s. Confira `uf` ou `municipio`.",
          v, paste(sprintf("%s (%s)", outro$municipio, outro$uf), collapse = ", "),
          paste(uf, collapse = "/")))
      }
      sug <- tab$municipio[agrep(k, tab$chave, max.distance = 0.15)][1:5]
      sug <- sug[!is.na(sug)]
      erro("desastresR_municipio_invalido", sprintf(
        "Munic\u00edpio n\u00e3o encontrado: \"%s\"%s.%s", v,
        if (is.null(uf)) "" else sprintf(" na UF %s", paste(uf, collapse = "/")),
        if (length(sug)) sprintf(" Voc\u00ea quis dizer: %s?", paste(unique(sug), collapse = ", ")) else ""))
    }
    if (length(unique(cand$cod_ibge)) > 1L) {
      erro("desastresR_municipio_ambiguo", sprintf(
        "O munic\u00edpio \"%s\" existe em mais de um estado (%s). Informe tamb\u00e9m `uf`.",
        v, paste(sprintf("%s-%s", cand$municipio, cand$uf), collapse = ", ")))
    }
    res[[i]] <- data.frame(municipio_informado = v, cod_ibge = cand$cod_ibge[1],
                           municipio = cand$municipio[1], uf = cand$uf[1],
                           stringsAsFactors = FALSE)
  }
  do.call(rbind, res)
}

# IBGE table of municipalities (saved in R/sysdata.rda).
tabela_municipios <- function() {
  if (!exists("municipios_ibge", envir = sysdata_env(), inherits = FALSE)) {
    erro("desastresR_interno", "Tabela interna de munic\u00edpios (IBGE) n\u00e3o encontrada. Reinstale o pacote.")
  }
  sysdata_env()$municipios_ibge
}

sysdata_env <- function() asNamespace("desastresR")

# Checks whether the source municipality name matches the IBGE name and corrects
# variations (case, accents, apostrophe).
padronizar_nomes_municipios <- function(cod_ibge, municipio) {
  tab <- tabela_municipios()
  i <- match(as.character(cod_ibge), tab$cod_ibge)
  out <- as.character(municipio)
  ok <- !is.na(i)
  out[ok] <- tab$municipio[i[ok]]
  out
}
