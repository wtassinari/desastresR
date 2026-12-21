# Automatic S2iD download
#
# The portal <https://s2id.mi.gov.br/paginas/relatorios/> is a JSF application
# (Mojarra) using PrimeFaces 5.2. Each report is in an accordion panel
# (<h3 class="ui-accordion-header"> + <div class="ui-accordion-content">) e tem
# and has "Export CSV" and "Export XLS" buttons (p:commandButton). The form is
# single (id "form"). The flow reproduced here is the browser flow:
# 1. GET the page: obtains javax.faces.ViewState and the session (JSESSIONID,
# via cookie and/or ;jsessionid in the URL);
# 2. POST the form with its hidden fields (including ViewState), the
# export button name, and the period dates;
# 3. the server responds with the file (Content-Disposition: attachment).
# Structure verified in the portal snapshot from 14/03/2026 (Web Archive); the
# same HTML is used in the tests (inst/extdata).
#
# The dates are sent in a PrimeFaces Calendar: the visible <input ..._input> is
# display-only (readonly), and the submitted value uses the name WITHOUT the
# "_input" suffix (e.g., "abas:sanfonas:j_idt74" and "abas:sanfonas:dt_final_danos"). This hidden
# input does not exist in the initial HTML (it is created by JavaScript in the browser),
# so it must be added to the POST manually.
#
# Only checked UF checkboxes are submitted; omitting them is equivalent to
# "all UFs".

# Divide an interval into windows of at most `dias` days (inclusive).
# The S2iD form limits each query to 365 days.
dividir_periodo <- function(data_inicio, data_fim, dias = 365L) {
  if (data_fim < data_inicio) {
    erro("desastresR_periodo", sprintf(
      "A data final (%s) \u00e9 anterior \u00e0 data inicial (%s).", format(data_fim), format(data_inicio)))
  }
  inicio <- data_inicio
  janelas <- list()
  while (inicio <= data_fim) {
    fim <- min(inicio + (dias - 1L), data_fim)
    janelas[[length(janelas) + 1L]] <- list(inicio = inicio, fim = fim)
    inicio <- fim + 1L
  }
  janelas
}

# Portal URL (can be changed through an option, useful for tests).
url_s2id_relatorios <- function() {
  getOption("desastresR.url_s2id", URL_S2ID_RELATORIOS)
}

# Parsing utilities (direct xml2, without relying on CSS selectors)

xp1 <- function(x, path) xml2::xml_find_first(x, path)
xpall <- function(x, path) xml2::xml_find_all(x, path)

eh_vazio <- function(x) length(x) == 0 || inherits(x, "xml_missing")

texto_no <- function(x) {
  if (eh_vazio(x)) return("")
  trimws(gsub("\\s+", " ", xml2::xml_text(x)))
}

# Report panel (content div) whose header contains `rotulo`.
localizar_painel <- function(html, rotulo) {
  h3 <- xpall(html, "//h3[contains(@class,'ui-accordion-header')]")
  if (!length(h3)) return(NULL)
  alvo <- sem_acento(rotulo)
  textos <- sem_acento(vapply(h3, texto_no, ""))
  i <- which(grepl(alvo, textos, fixed = TRUE))
  if (!length(i)) return(NULL)
  painel <- xp1(h3[[i[1]]], "following-sibling::div[contains(@class,'ui-accordion-content')][1]")
  if (eh_vazio(painel)) return(NULL)
  painel
}

# Extract the export form (fields to submit in the POST) from a panel.
# Return list(action, form_id, campos, botao_nome, botao_valor, painel)
# or NULL if the panel/button does not exist.
localizar_formulario_exportacao <- function(html, rotulo, formato = "csv") {
  painel <- localizar_painel(html, rotulo)
  if (is.null(painel)) return(NULL)
  rotulo_botao <- toupper(formato)
  btn <- xp1(painel, sprintf(
    ".//button[.//span[normalize-space(.)='Exportar %s']]", rotulo_botao))
  if (eh_vazio(btn)) {
    btn <- xp1(painel, sprintf(
      ".//input[contains(@type,'submit') and contains(translate(@value,'abcdefghijklmnopqrstuvwxyz','ABCDEFGHIJKLMNOPQRSTUVWXYZ'),'%s')]",
      rotulo_botao))
  }
  if (eh_vazio(btn)) return(NULL)
  form <- xp1(btn, "ancestor::form[1]")
  if (eh_vazio(form)) return(NULL)
  action <- xml2::xml_attr(form, "action")
  if (is.na(action)) action <- ""

  inputs <- xpall(form, ".//input")
  nomes <- xml2::xml_attr(inputs, "name")
  tipos <- tolower(xml2::xml_attr(inputs, "type"))
  valores <- xml2::xml_attr(inputs, "value")
  marcado <- !is.na(xml2::xml_attr(inputs, "checked"))
  readonly <- !is.na(xml2::xml_attr(inputs, "readonly"))
  tipos[is.na(tipos)] <- "text"
# keep only fields with a name and value: hidden fields (ViewState etc.) and filled-in
# text fields; checkbox/radio only if checked (JSF submits only checked fields);
# ignore buttons and the visible calendar input (readonly, _input suffix).
  manter <- !is.na(nomes) & nzchar(nomes) & !is.na(valores) &
    !tipos %in% c("submit", "image", "button", "reset", "file") &
    !(tipos %in% c("checkbox", "radio") & !marcado) &
    !(readonly & grepl("_input$", nomes))
  campos <- as.list(valores[manter])
  names(campos) <- nomes[manter]
# duplicates (e.g., ViewState in two nested forms): keep the last occurrence
  campos <- campos[!duplicated(names(campos), fromLast = TRUE)]
  list(
    action = action,
    form_id = xml2::xml_attr(form, "id"),
    campos = campos,
    botao_nome = xml2::xml_attr(btn, "name"),
    botao_valor = { v <- xml2::xml_attr(btn, "value"); if (is.na(v)) "" else v },
    painel = painel
  )
}

# Names of the date fields ("* Period: ... to ...") in the panel, without the
# "_input" suffix (the name expected by the server in the POST).
localizar_campos_periodo <- function(form) {
  inputs <- xpall(form$painel, ".//input[contains(@id,'_input')]")
  ids <- xml2::xml_attr(inputs, "id")
  ids <- ids[!is.na(ids) & nzchar(ids)]
  ids <- unique(sub("_input$", "", ids))
  utils::head(ids, 2)
}

# Validation messages returned by the portal (p:messages).
mensagens_jsf <- function(html) {
  m <- xpall(html, paste0(
    "//*[contains(@class,'ui-message-error-detail') or contains(@class,'ui-messages-error-detail')",
    " or contains(@class,'ui-message-error-summary') or contains(@class,'ui-messages-error-summary')]"))
  m <- unique(vapply(m, texto_no, ""))
  m <- m[nzchar(m)]
  if (!length(m)) {
    corpo <- texto_no(xp1(html, "//body"))
    m <- substr(corpo, 1, 300)
  }
  m
}

# Save a received HTML page (for diagnosis) and return its path.
salvar_debug_html <- function(conteudo, prefixo, destino = NULL) {
  dir <- file.path(if (is.null(destino)) diretorio_cache() else destino, "debug")
  dir.create(dir, showWarnings = FALSE, recursive = TRUE)
  arq <- file.path(dir, sprintf("s2id_%s_%s.html", prefixo, format(Sys.time(), "%Y%m%d_%H%M%S")))
  writeBin(conteudo, arq)
  arq
}

parece_html <- function(txt) {
  grepl("^[[:space:]]*(<\\?xml|<\\!DOCTYPE|<html|<partial-response)", substr(txt, 1, 200),
        ignore.case = TRUE)
}

# Check whether the received bytes look like an S2iD export (CSV with a header
# containing UF, Municipality, and ";"), rather than an HTML/XML page returned by
# the portal (expired session, rejected parameters etc.).
parece_export_s2id <- function(bruto, n = 65536L) {
  if (!length(bruto)) return(FALSE)
  bruto <- bruto[seq_len(min(length(bruto), n))]
  topo <- tryCatch(rawToChar(bruto[bruto != as.raw(0)]), error = function(e) "")
  if (!nzchar(topo)) return(FALSE)
  topo <- suppressWarnings(iconv(topo, from = "latin1", to = "UTF-8", sub = ""))
  if (is.na(topo) || !nzchar(topo)) return(FALSE)
  if (parece_html(topo)) return(FALSE)
# XLS file (Excel 97) starts with the "magic number" D0 CF 11 E0
  if (length(bruto) >= 4 && identical(as.integer(bruto[1:4]), c(208L, 207L, 17L, 224L))) return(TRUE)
  k <- chave_col(topo)
  grepl(";", topo, fixed = TRUE) && grepl("(^|\\W)uf(\\W|$)", k) && grepl("munic|ibge", k)
}

url_do_formulario <- function(url_pagina, action) {
  if (!nzchar(action)) return(url_pagina)
  if (grepl("^https?://", action)) return(action)
  base <- sub("^(https?://[^/]+).*$", "\\1", url_pagina)
  if (startsWith(action, "/")) paste0(base, action) else paste0(base, "/paginas/relatorios/", action)
}

#' Download an S2iD report
#'
#' Download one of the S2iD management reports
#' (JSF portal at <https://s2id.mi.gov.br/paginas/relatorios/>) in CSV or XLS
#' for a period, simulating a click on "Export CSV" or "Export XLS".
#' The portal **does not have a stable file URL**: reports are generated by a
#' form, using a session (jsessionid), and the page changes without notice. Also,
#' access is blocked for IP addresses outside Brazil. If the download fails
#' (for example, because of a geographic block), export the report in the browser and
#' use [ler_s2id()].
#'
#' Usually you do not need to call this function directly: use
#' [baixar_desastres()], which downloads, caches, and filters.
#'
#' @param data_inicio,data_fim Start and end of the period (`Date` or
#' "YYYY-MM-DD"). Each query covers at most 365 days; larger intervals
#' are divided automatically.
#' @param relatorio "danos_informados" (default; the only one with the event date),
#' "reconhecimentos_realizados" or "reconhecimentos_vigentes"
#' (the latter can only be read from a manual file, for now).
#' @param formato "csv" (default) or "xls".
#' @param destino Directory where files will be saved (default: package cache).
#' @param sobrescrever Download again even if the file already exists.
#' @param verbose Show messages.
#' @return Vector containing the paths of the saved files (one per window of
#' up to 365 days). Errors: `desastresR_s2id_bloqueado` (geographic block
#' or firewall) and `desastresR_s2id_resposta_invalida` (the portal changed or
#' rejected the parameters; in this case, the returned page is saved in
#' `cache/debug/` for diagnosis).
#' @seealso [baixar_desastres()], [ler_s2id()], [verificar_fontes()].
#' @export
#' @examples
#' \dontrun{
#' # requires a connection from Brazil
#' baixar_s2id("2024-05-01", "2024-05-31")
#' }
baixar_s2id <- function(data_inicio, data_fim,
                        relatorio = c("danos_informados", "reconhecimentos_realizados",
                                      "reconhecimentos_vigentes"),
                        formato = c("csv", "xls"),
                        destino = NULL, sobrescrever = FALSE, verbose = TRUE) {
  relatorio <- match.arg(relatorio)
  formato <- match.arg(formato)
  di <- como_data_arg(data_inicio, "data_inicio")
  df <- como_data_arg(data_fim, "data_fim")
  if (relatorio == "reconhecimentos_vigentes") {
    erro("desastresR_nao_suportado", paste(
      "O download autom\u00e1tico do relat\u00f3rio \"Reconhecimentos vigentes\" ainda n\u00e3o \u00e9 suportado",
      "(o portal exporta um arquivo por UF). Exporte manualmente e use ler_s2id()."))
  }
  if (di < as.Date(sprintf("%d-01-01", PRIMEIRO_ANO_S2ID))) {
    erro("desastresR_periodo", sprintf(
      "O S2iD tem s\u00e9rie a partir de %d. Pe\u00e7a datas a partir de %d-01-01.", PRIMEIRO_ANO_S2ID, PRIMEIRO_ANO_S2ID))
  }
  destino <- if (is.null(destino)) file.path(diretorio_cache(), "brutos") else destino
  dir.create(destino, showWarnings = FALSE, recursive = TRUE)
  janelas <- dividir_periodo(di, df, 365L)
  barra <- barra_progresso(length(janelas), sprintf("Baixando %s do S2iD", gsub("_", " ", relatorio)))
  on.exit(barra$fim(), add = TRUE)
  saida <- character(0)
  for (w in janelas) {
    ini <- as.Date(w[["inicio"]]); fim <- as.Date(w[["fim"]])
    arq <- file.path(destino, sprintf("s2id_%s_%s_a_%s.%s", relatorio, format(ini, "%Y%m%d"), format(fim, "%Y%m%d"), formato))
    if (file.exists(arq) && !sobrescrever && parece_export_s2id(readBin(arq, "raw", 65536L))) {
      barra$inc()
      saida <- c(saida, arq)
      next
    }
    baixar_janela_s2id(ini, fim, relatorio, arq, formato, verbose = verbose, destino = destino)
    barra$inc()
    saida <- c(saida, arq)
  }
  invisible(saida)
}

# GET the report page in a session (cookies preserved).
abrir_sessao_s2id <- function(verbose = TRUE) {
  cookies <- tempfile("cookies_s2id_")
  req <- httr2::request(url_s2id_relatorios()) |>
    httr2::req_user_agent(USER_AGENT_DESASTRESR) |>
    httr2::req_headers(Accept = "text/html,application/xhtml+xml,*/*;q=0.8") |>
    httr2::req_cookie_preserve(cookies) |>
    httr2::req_timeout(60) |>
    httr2::req_error(is_error = function(resp) FALSE)
  resp <- tryCatch(httr2::req_perform(req), error = function(e) {
    unlink(cookies)
    erro("s2id_indisponivel", sprintf("Falha de conex\u00e3o com o S2iD (%s).", conditionMessage(e)))
  })
  st <- httr2::resp_status(resp)
  corpo <- tryCatch(httr2::resp_body_string(resp), error = function(e) "")
  sit <- classificar_resposta(st, corpo)
  if (sit != "acessivel") {
    unlink(cookies)
    erro("s2id_bloqueado", sprintf(
      "O S2iD respondeu %s (%s): %s", st, sit, mensagem_fonte("s2id", sit)))
  }
  list(cookies = cookies, url = httr2::resp_url(resp), corpo = corpo,
       html = rvest::read_html(corpo))
}

# Download one window (up to 365 days) of the report and write the file.
baixar_janela_s2id <- function(ini, fim, relatorio, arq, formato = "csv",
                               verbose = TRUE, destino = NULL) {
  rotulo <- rotulo_relatorio(relatorio)
  if (isTRUE(verbose)) {
    info(sprintf("S2iD: pedindo %s de %s a %s...", gsub("_", " ", relatorio), format(ini), format(fim)))
  }
  pg <- abrir_sessao_s2id()
  on.exit(unlink(pg$cookies), add = TRUE)
  form <- localizar_formulario_exportacao(pg$html, rotulo, formato)
  if (is.null(form)) {
    dbg <- salvar_debug_html(pg$corpo, paste0(relatorio, "_pagina"), destino)
    erro("s2id_resposta_invalida", sprintf(
      "N\u00e3o encontrei o painel \"%s\" nem o bot\u00e3o \"Exportar %s\" na p\u00e1gina do S2iD. O portal provavelmente mudou.\nA p\u00e1gina recebida foi salva em: %s",
      rotulo, toupper(formato), dbg))
  }
  campos <- form$campos
  campos_datas <- localizar_campos_periodo(form)
  if (length(campos_datas) < 2) {
    dbg <- salvar_debug_html(pg$corpo, paste0(relatorio, "_periodo"), destino)
    erro("s2id_resposta_invalida", sprintf(
      "N\u00e3o encontrei os campos de data do relat\u00f3rio \"%s\". O portal provavelmente mudou.\nA p\u00e1gina recebida foi salva em: %s",
      rotulo, dbg))
  }
# names already omit the "_input" suffix (see localizar_campos_periodo)
  campos[[campos_datas[1]]] <- format(ini, "%d/%m/%Y")
  campos[[campos_datas[2]]] <- format(fim, "%d/%m/%Y")
  if (!is.na(form$botao_nome) && nzchar(form$botao_nome)) {
    campos[[form$botao_nome]] <- form$botao_valor
  }
  url <- url_do_formulario(pg$url, form$action)
  host <- sub("^(https?://[^/]+).*$", "\\1", pg$url)
  req <- httr2::request(url) |>
    httr2::req_user_agent(USER_AGENT_DESASTRESR) |>
    httr2::req_headers(Referer = pg$url, Origin = host,
                       Accept = "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8") |>
    httr2::req_body_form(!!!campos) |>
    httr2::req_timeout(600) |>
    httr2::req_error(is_error = function(resp) FALSE) |>
    httr2::req_cookie_preserve(pg$cookies)
  resp <- tryCatch(httr2::req_perform(req), error = function(e) {
    erro("s2id_indisponivel", sprintf("Falha ao pedir o relat\u00f3rio ao S2iD (%s).", conditionMessage(e)))
  })
  st <- httr2::resp_status(resp)
  conteudo <- httr2::resp_body_raw(resp)
  if (st != 200) {
    sit <- classificar_resposta(st, rawToChar(utils::head(conteudo, 5000L)))
    dbg <- salvar_debug_html(conteudo, paste0(relatorio, "_resposta_", st), destino)
    erro("s2id_resposta_invalida", sprintf(
      "O S2iD respondeu %s (%s) ao pedir o relat\u00f3rio. Resposta salva em: %s", st, sit, dbg))
  }
# the CSV is in Latin-1; convert it only to inspect the beginning of the text
  txt <- tryCatch(iconv(rawToChar(conteudo), from = "latin1", to = "UTF-8", sub = "?"),
                  error = function(e) "")
  if (is.na(txt)) txt <- ""
  if (parece_html(txt)) {
# the portal returned the page with validation error messages
    dbg <- salvar_debug_html(conteudo, paste0(relatorio, "_mensagem"), destino)
    html <- tryCatch(rvest::read_html(conteudo), error = function(e) NULL)
    msgs <- if (is.null(html)) character(0) else mensagens_jsf(html)
    erro("s2id_resposta_invalida", paste(c(
      "O S2iD n\u00e3o gerou o arquivo e devolveu uma p\u00e1gina (sess\u00e3o expirada, par\u00e2metros recusados ou portal mudado).",
      if (length(msgs)) paste0("Mensagem do portal: ", paste(utils::head(msgs, 3), collapse = " | ")),
      sprintf("A p\u00e1gina recebida foi salva em: %s", dbg)), collapse = "\n"))
  }
  if (!parece_export_s2id(conteudo)) {
    dbg <- paste0(arq, ".bruto")
    writeBin(conteudo, dbg)
    erro("s2id_resposta_invalida", sprintf(paste(
      "A resposta do S2iD n\u00e3o parece um relat\u00f3rio (tipo: %s).",
      "O formul\u00e1rio do portal mudou ou faltou algum campo. Resposta salva em %s."),
      httr2::resp_content_type(resp), dbg))
  }
# write to a temporary file, check whether it can be read, and only then rename it
# temporary file with the same extension (the reader determines the format from the extension)
  tmp <- file.path(dirname(arq), paste0(".parcial_", basename(arq)))
  writeBin(conteudo, tmp)
  on.exit(if (file.exists(tmp)) unlink(tmp), add = TRUE)
  ok <- tryCatch(suppressMessages(padronizar_arquivo(tmp, relatorio)), error = function(e) e)
  if (inherits(ok, "error")) {
    dbg <- paste0(arq, ".bruto")
    file.rename(tmp, dbg)
    erro("s2id_resposta_invalida", sprintf(
      "O arquivo baixado do S2iD n\u00e3o foi reconhecido como o relat\u00f3rio \"%s\": %s\nO arquivo bruto foi mantido em: %s",
      rotulo, gsub("\n", " ", conditionMessage(ok)), dbg))
  }
  if (!file.rename(tmp, arq)) {
    file.copy(tmp, arq, overwrite = TRUE)
    unlink(tmp)
  }
  if (isTRUE(verbose)) {
    info(sprintf("S2iD: %s a %s baixado (%s registros) -> %s",
                 format(ini), format(fim), fmt_num(nrow(ok)), basename(arq)))
  }
  invisible(arq)
}
