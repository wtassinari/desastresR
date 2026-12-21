# Main function: baixar_desastres() -----------------------------------------

#' Download and filter Brazilian disaster records
#'
#' Downloads disaster records (primary source: S2iD/Sedec; complementary:
#' Brazilian Digital Atlas of Disasters (Atlas Digital)), standardizes them, stores them in a local cache (Parquet +
#' DuckDB), and returns only those matching the period, state (UF), municipality, and
#' disaster type filters. Repeated queries use the cache and do not download again,
#' unless the requested period has not yet been downloaded.
#'
#' ## Filters
#' * `data_inicio`, `data_fim`: period (the event date).
#' * `uf`: abbreviation ("RS"), name ("Rio Grande do Sul"), or IBGE code (43).
#' * `municipio`: name ("Encantado", "Sao Sebastiao do Cai") or a 7-digit
#'   IBGE code ("4304689"). Accepts multiple values. Accents, case, and apostrophes
#'   are ignored.
#' Type filters (`tipo`, `cod_cobrade`, `cod_cobrade_oficial`,
#' `categoria`, `grupo`, `subgrupo`) combine: each accepts multiple
#' values (union within an argument, intersection between arguments).
#' * `categoria`, `grupo`, `subgrupo`: COBRADE classification levels.
#' * `cod_cobrade`: 5-digit code ("12100") or prefix ("12").
#' * `cod_cobrade_oficial`: official code ("1.2.1.0.0").
#' * `tipo`: name ("Enxurradas"), COBRADE code ("12200", "1.2.2.0.0", or
#'   prefix "12" for the entire Hydrological group), group ("Hidrológico"), or
#'   keyword ("enchente"). See [listar_tipos_desastre()].
#'
#' ## Location
#' When the source does not contain coordinates, the package uses the municipality centroid
#' from IBGE (the 'geobr' package) and records this in the `origem_coordenada` column
#' ("centroide_municipio_geobr"). If the municipality cannot be identified, the
#' coordinate remains `NA`; the package never invents a coordinate.
#'
#' ## S2iD limitations
#' S2iD contains only disasters that submitted a federal recognition request
#' registered in the system. **Absence of a record does not mean absence of an
#' event.** The portal blocks connections from outside Brazil and does not provide a file
#' URL; in this case, export the report in your browser and pass the file in
#' `arquivos`.
#'
#' @param data_inicio,data_fim Start and end of the period (`Date` or "AAAA-MM-DD").
#' @param uf Vector of states (UF) (abbreviation, name, or IBGE code). `NULL` = all.
#' @param municipio Vector of municipalities (name or IBGE code). `NULL` = all.
#' @param tipo Vector of disaster types (name, code, or COBRADE prefix).
#'   `NULL` = all.
#' @param categoria Vector with "Natural" and/or "Tecnológico". `NULL` = all.
#' @param grupo Vector with the COBRADE group ("Geológico", "Hidrológico",
#'   "Meteorológico", "Climatológico", ...; accepts substrings such as
#'   "hidro"). `NULL` = all.
#' @param subgrupo Vector with the COBRADE subgroup ("Movimento de massa",
#'   "Inundação", "Tempestade", ...). `NULL` = all.
#' @param cod_cobrade Vector of 5-digit COBRADE codes ("12100") or
#'   prefixes ("12" = Hydrological group). `NULL` = all.
#' @param cod_cobrade_oficial Vector of COBRADE codes in the official format
#'   ("1.2.1.0.0"). `NULL` = all.
#' @param formato "tibble" (default) or "sf" (points in SIRGAS 2000).
#' @param fonte Sources: "s2id" (default) and/or "atlas".
#' @param arquivos Manually exported files (CSV/XLS/XLSX from S2iD or the
#'   Atlas) to ingest into the cache. Useful when automatic download is
#'   blocked. Multiple files: use a vector of paths.
#' @param relatorio S2iD report to use: "danos_informados" (default; contains the
#'   event date and damages), "reconhecimentos_realizados", or
#'   "reconhecimentos_vigentes". The last two do not contain event dates.
#' @param atualizar "auto" (default): downloads only what is missing from the cache;
#'   "sempre": forces download of the requested period; "nunca": uses only the cache (error if
#'   the period is not covered).
#' @param usar_cache `TRUE` (default): reuses the cache. `FALSE`:
#'   ignores the cache and repeats the download (equivalent to `atualizar = "sempre"`).
#' @param sobrescrever `TRUE`: repeats the download even if the period is already
#'   in the cache (equivalent to `atualizar = "sempre"`).
#' @param cache_dir Cache directory (see [diretorio_cache()]).
#' @param centroide Use the municipality centroid when coordinates are missing
#'   (default `TRUE`).
#' @param verbose Show messages and the progress bar.
#' @return A `tibble` (or `sf`) with the columns `id_registro`, `fonte`,
#'   `tipo_arquivo`, `cod_ibge`, `municipio`, `uf`, `cod_cobrade`,
#'   `tipo_desastre`, `categoria`, `grupo`, `subgrupo`, `data_evento`,
#'   `data_registro`, `data_reconhecimento`, `data_vigencia`, `situacao`,
#'   `status_processo`, `populacao`, `mortos`, `feridos`, `enfermos`,
#'   `desabrigados`, `desalojados`, `desaparecidos`, `outros_afetados`,
#'   `afetados`, `moradias_danificadas`, `moradias_destruidas`,
#'   `danos_instalacoes_publicas`, `danos_materiais_valor`, `prejuizo_publico`,
#'   `prejuizo_privado`, `prejuizo_economico`, `protocolo`, `numero_decreto`,
#'   `numero_portaria`, `numero_dou`, `processo`, `longitude`, `latitude`,
#'   `origem_coordenada`, `arquivo_origem`, and `data_atualizacao`.
#' @seealso [listar_tipos_desastre()], [listar_tipos_desastres()],
#'   [filtrar_desastres_df()], [atualizar_base_desastres()],
#'   [ler_s2id()], [ler_atlas()], [verificar_fontes()].
#' @export
#' @examples
#' # sample file (illustrative data, in S2iD format)
#' arq <- system.file("extdata", "s2id_danos_informados_exemplo.csv", package = "desastresR")
#' d <- baixar_desastres("2024-01-01", "2024-12-31", uf = "RS", tipo = "enchente",
#'                       arquivos = arq, cache_dir = tempfile("cache"),
#'                       centroide = FALSE, verbose = FALSE)
#' nrow(d)
#'
#' \donttest{
#' # with the municipality centroid (downloads the IBGE mesh via geobr the first time)
#' d <- baixar_desastres("2024-01-01", "2024-12-31", uf = "RS", tipo = "enchente",
#'                       arquivos = arq, cache_dir = tempfile("cache"))
#' table(d$origem_coordenada)
#' }
#'
#' \dontrun{
#' # real download (requires a connection from Brazil)
#' rs <- baixar_desastres("2024-05-01", "2024-06-30", uf = "RS", tipo = "enchente")
#' }
baixar_desastres <- function(data_inicio, data_fim, uf = NULL, municipio = NULL,
                             tipo = NULL, cod_cobrade = NULL,
                             cod_cobrade_oficial = NULL, categoria = NULL,
                             grupo = NULL, subgrupo = NULL,
                             formato = c("tibble", "sf"),
                             fonte = c("s2id", "atlas"), arquivos = NULL,
                             relatorio = c("danos_informados", "reconhecimentos_realizados",
                                           "reconhecimentos_vigentes"),
                             atualizar = c("auto", "sempre", "nunca"),
                             usar_cache = TRUE, sobrescrever = FALSE,
                             cache_dir = NULL, centroide = TRUE, verbose = TRUE) {
  formato <- match.arg(formato)
  fonte <- unique(match.arg(fonte, several.ok = TRUE))
  relatorio <- match.arg(relatorio)
  atualizar <- match.arg(atualizar)
  if (!isTRUE(usar_cache) || isTRUE(sobrescrever)) atualizar <- "sempre"

  di <- como_data_arg(data_inicio, "data_inicio")
  df <- como_data_arg(data_fim, "data_fim")
  if (df < di) {
    erro("desastresR_periodo", sprintf(
      "`data_fim` (%s) \u00e9 anterior a `data_inicio` (%s).", format(df), format(di)))
  }
  cache_dir <- diretorio_cache(cache_dir)

  # ---- filtros ----------------------------------------------------------
  ufs <- normalizar_uf(uf)
  muns <- resolver_municipios(municipio, ufs)
  if (!is.null(muns)) {
    fora <- !is.null(ufs) & !(muns$uf %in% ufs)
    if (any(fora)) {
      erro("desastresR_filtro", sprintf(
        "O munic\u00edpio %s n\u00e3o pertence \u00e0 UF pedida (%s).",
        paste(sprintf("%s (%s)", muns$municipio[fora], muns$uf[fora]), collapse = ", "),
        paste(ufs, collapse = ", ")))
    }
    cods_ibge <- unique(muns$cod_ibge)
  } else {
    cods_ibge <- NULL
  }
  prefixos <- reduzir_prefixos(list(
    resolver_tipos(tipo),
    resolver_taxonomia(categoria, "categoria", "categoria"),
    resolver_taxonomia(grupo, "grupo", "grupo"),
    resolver_taxonomia(subgrupo, "subgrupo", "subgrupo"),
    resolver_tipos(cod_cobrade),
    if (!is.null(cod_cobrade_oficial)) resolver_tipos(cod_cobrade_oficial)
  ))
  if (!is.null(prefixos) && isTRUE(verbose)) {
    tab <- tabela_cobrade()
    sel <- tab$cod_cobrade[vapply(tab$cod_cobrade, function(cc)
      any(startsWith(cc, prefixos)), logical(1))]
    info("Tipos selecionados: ", paste(sprintf("%s %s", sel, tab$tipo_desastre[match(sel, tab$cod_cobrade)]),
                                       collapse = "; "))
  }
  if ("s2id" %in% fonte && relatorio == "reconhecimentos_vigentes" && atualizar != "nunca") {
    aviso(paste("O relat\u00f3rio \"Reconhecimentos vigentes\" s\u00f3 \u00e9 lido de arquivos manuais;",
                "use arquivos = ... . O download autom\u00e1tico segue com os outros relat\u00f3rios."))
    fonte <- setdiff(fonte, "s2id")
    if (!length(fonte)) fonte <- "atlas"
  }

  # ---- ingestão de arquivos manuais --------------------------------------
  if (!is.null(arquivos)) {
    ingerir_arquivos(arquivos, cache_dir, di, df, relatorio, verbose = verbose)
  }

  # ---- atualização automática ---------------------------------------------
  falhas <- character(0)
  if (atualizar != "nunca") {
    for (f in intersect(fonte, "s2id")) {
      falhas <- c(falhas, atualizar_s2id(di, df, relatorio, cache_dir,
                                         forcar = atualizar == "sempre", verbose = verbose))
    }
    for (f in intersect(fonte, "atlas")) {
      if (atualizar == "sempre" && is.null(arquivos)) {
        aviso(paste("O Atlas Digital n\u00e3o tem download autom\u00e1tico no desastresR.",
                    "Exporte a base no portal (atlasdigital.mdr.gov.br) e use arquivos = ... ou ler_atlas()."))
      }
    }
    if (length(falhas)) {
      aviso(paste0(falhas, collapse = "\n"))
    }
  } else if (atualizar == "nunca") {
    faltas <- cobertura_faltante(cache_dir, "s2id", relatorio, di, df)
    if (length(faltas) && !length(arquivos)) {
      erro("desastresR_cache_vazio", sprintf(
        "Com `atualizar = \"nunca\"`, o per\u00edodo %s a %s precisa estar no cache, e n\u00e3o est\u00e1 (%s). Baixe com atualizar = \"auto\" ou use arquivos = ...",
        format(di), format(df), descrever_faltas(faltas)))
    }
  }

  # ---- consulta -----------------------------------------------------------
  res <- consultar_cache(cache_dir, di, df, ufs = ufs, cods_ibge = cods_ibge,
                         prefixos_cobrade = prefixos, fontes = fonte,
                         tipos_arquivo = if ("s2id" %in% fonte) relatorio else NULL)
  dados <- res$dados
  n_sem_data <- contar_sem_data(cache_dir, ufs = ufs, cods_ibge = cods_ibge, fontes = fonte,
                                tipos_arquivo = if ("s2id" %in% fonte) relatorio else NULL)
  if (n_sem_data > 0) {
    aviso(sprintf(paste(
      "%s registro(s) dos filtros de UF/munic\u00edpio n\u00e3o entraram porque n\u00e3o t\u00eam data do evento.",
      "(O relat\u00f3rio \"Reconhecimentos realizados\" n\u00e3o traz a data do evento;",
      "use \"danos_informados\".)"), fmt_num(n_sem_data)))
  }

  # tipos não reconhecidos e município sem código IBGE
  if (nrow(dados)) {
    sem_cob <- is.na(dados$cod_cobrade)
    if (!is.null(prefixos) && any(sem_cob)) {
      dados <- dados[!sem_cob, , drop = FALSE]
    }
    dados <- completar_cod_ibge(dados)
  }
  dados <- adicionar_coordenadas(dados, centroide = centroide, cache_dir = cache_dir)
  if (nrow(dados) == 0) {
    info(sprintf(
      "Nenhum registro encontrado entre %s e %s%s%s. Lembre que o S2iD s\u00f3 tem desastres com pedido de reconhecimento federal: aus\u00eancia de registro n\u00e3o significa aus\u00eancia de evento.",
      format(di), format(df),
      if (is.null(ufs)) "" else paste0(" na UF ", paste(ufs, collapse = "/")),
      if (is.null(prefixos)) "" else paste0(" para o tipo ", paste(c(tipo, cod_cobrade, cod_cobrade_oficial, categoria, grupo, subgrupo), collapse = ", "))))
  } else {
    info(sprintf("%s registro(s) entre %s e %s.", fmt_num(nrow(dados)), format(di), format(df)))
  }
  if (formato == "sf") {
    return(para_sf(dados))
  }
  dados
}

# # Completes cod_ibge from the municipality name + state (UF) when missing.
completar_cod_ibge <- function(dados) {
  if (!nrow(dados)) return(dados)
  falta <- is.na(dados$cod_ibge) & !is.na(dados$municipio)
  if (any(falta)) {
    dados$cod_ibge[falta] <- codigo_por_nome(dados$municipio[falta], dados$uf[falta])
  }
  dados
}

descrever_faltas <- function(faltas) {
  paste(sprintf("%s a %s", format(faltas[[1]][1]), format(faltas[[1]][2])), collapse = "; ")
}

# # Ingests manual files into the local cache.
ingerir_arquivos <- function(arquivos, cache_dir, di, df, relatorio, verbose = TRUE) {
  for (arq in arquivos) {
    tb <- padronizar_arquivo(arq, "auto")
    fonte <- tb$fonte[1]
    tipo_arq <- tb$tipo_arquivo[1]
    if (fonte == "s2id" && tipo_arq == "reconhecimentos_realizados" && relatorio == "danos_informados") {
      aviso(sprintf("%s: \u00e9 o relat\u00f3rio \"Reconhecimentos realizados\", n\u00e3o \"Danos informados\".", basename(arq)))
    }
    # guarda só o que interessa ao período (registros sem data ficam)
    dentro <- is.na(tb$data_evento) | (tb$data_evento >= di & tb$data_evento <= df)
    tb <- tb[dentro, , drop = FALSE]
    if (!nrow(tb)) {
      aviso(sprintf("%s: nenhum registro entre %s e %s; arquivo ignorado.", basename(arq), format(di), format(df)))
      next
    }
    gravar_lote(tb, cache_dir, fonte, tipo_arq, di, df, origem = arq)
    registrar_atualizacao(cache_dir, fonte, tipo_arq, di, df, 1L, nrow(tb),
                          observacao = sprintf("arquivo manual: %s", basename(arq)))
    if (verbose) info(sprintf("%s registros de %s guardados no cache (%s).",
                              fmt_num(nrow(tb)), basename(arq), tipo_arq))
  }
  invisible(TRUE)
}

# # Coverage: windows of the period not yet downloaded for (source, report).
cobertura_faltante <- function(cache_dir, fonte, relatorio, di, df) {
  cat <- ler_catalogo(cache_dir)
  cat <- cat[cat$fonte == fonte & cat$tipo_arquivo == relatorio, , drop = FALSE]
  periodos_faltantes(cat$periodo_inicio, cat$periodo_fim, di, df)
}

# # Downloads what is missing from S2iD and ingests it into the local cache. Returns failure messages
# # (without raising an error, to allow use of the partial local cache).
atualizar_s2id <- function(di, df, relatorio, cache_dir, forcar = FALSE, verbose = TRUE) {
  di_efet <- max(di, as.Date(sprintf("%d-01-01", PRIMEIRO_ANO_S2ID)))
  if (di < di_efet && verbose) {
    info(sprintf("O S2iD come\u00e7a em %d; o per\u00edodo foi ajustado para %s.", PRIMEIRO_ANO_S2ID, format(di_efet)))
  }
  faltas <- if (forcar) list(c(di_efet, df)) else cobertura_faltante(cache_dir, "s2id", relatorio, di_efet, df)
  faltas <- Filter(function(p) p[2] >= di_efet, faltas)
  faltas <- lapply(faltas, function(p) c(max(p[1], di_efet), p[2]))
  if (!length(faltas)) return(character(0))
  if (isTRUE(verbose)) {
    info(sprintf("Faltam %d trecho(s) no cache; baixando do S2iD...", length(faltas)))
  }
  msg <- character(0)
  primeiro_erro <- NULL
  janelas <- unlist(lapply(faltas, function(p) dividir_periodo(as.Date(p[1]), as.Date(p[2]), 365L)), recursive = FALSE)
  barra <- barra_progresso(length(janelas), NULL)
  on.exit(barra$fim(), add = TRUE)
  for (w in janelas) {
    ini <- as.Date(w[["inicio"]]); fim <- as.Date(w[["fim"]])
    ok <- tryCatch({
      arquivos <- baixar_s2id(ini, fim, relatorio, sobrescrever = forcar,
                                 destino = file.path(cache_dir, "brutos"), verbose = FALSE)
      n <- 0
      for (a in arquivos) {
        tb <- padronizar_arquivo(a, relatorio)
        dentro <- is.na(tb$data_evento) | (tb$data_evento >= ini & tb$data_evento <= fim)
        tb <- tb[dentro, , drop = FALSE]
        gravar_lote(tb, cache_dir, "s2id", relatorio, ini, fim, origem = a)
        registrar_atualizacao(cache_dir, "s2id", relatorio, ini, fim, length(arquivos), nrow(tb))
        n <- n + nrow(tb)
      }
      TRUE
    }, desastresR_error = function(e) {
      if (is.null(primeiro_erro)) primeiro_erro <<- e
      msg <<- c(msg, sprintf("S2iD: %s a %s n\u00e3o baixado (%s).", format(ini), format(fim),
                             gsub("\n", " ", conditionMessage(e))))
      FALSE
    })
    barra$inc()
    if (!ok) {
      # bloqueio de acesso ou portal mudado: não adianta tentar as outras janelas
      break
    }
  }
  if (length(msg)) {
    cat_existe <- nrow(ler_catalogo(cache_dir)) > 0
    if (!cat_existe) {
      # sem cache, repassa o erro real do download (com a causa e as dicas)
      if (!is.null(primeiro_erro)) stop(primeiro_erro)
      erro("s2id_indisponivel", paste(msg, collapse = "\n"))
    }
    msg <- c(msg, "Os resultados usam apenas o que j\u00e1 estava no cache.")
  }
  msg
}
