# Sources, URLs, and access verification
#
# Source status verified on 16/12/2026:
# * S2iD (https://s2id.mi.gov.br/paginas/relatorios/): JSF application (files
# .xhtml), with NO stable file URL. Reports are generated on demand
# by form (POST with a session), and access is BLOCKED outside Brazil
# (HTTP 403 "Acesso bloqueado por localizacao geografica"). Therefore, the package
# attempts an automatic download and, if it fails, requests the exported file
# manually (see ler_s2id()).
# * Atlas Digital (https://atlasdigital.mdr.gov.br/): also JSF (.xhtml), with
# table export through the interface (GET returned 200 on 17/12/2026, but
# there is no file URL). Read using ler_atlas().

URL_S2ID_RELATORIOS <- "https://s2id.mi.gov.br/paginas/relatorios/"
URL_S2ID_SERIES    <- "https://s2id.mi.gov.br/paginas/series/"
URL_ATLAS          <- "https://atlasdigital.mdr.gov.br/"
PRIMEIRO_ANO_S2ID  <- 2013L
PRIMEIRO_ANO_ATLAS <- 1991L
USER_AGENT_DESASTRESR <- paste0("desastresR/",
  tryCatch(as.character(utils::packageVersion("desastresR")), error = function(e) "0.1.0"),
  " (R package; https://github.com/wtassinari/desastresR)")

# Report name as displayed in the S2iD panel.
rotulo_relatorio <- function(relatorio) {
  switch(relatorio,
    danos_informados = "Danos informados",
    reconhecimentos_realizados = "Reconhecimentos realizados",
    reconhecimentos_vigentes = "Reconhecimentos vigentes",
    erro("desastresR_arg", sprintf("Relat\u00f3rio desconhecido: %s", relatorio)))
}

# Classify the response to a source request.
classificar_resposta <- function(status, corpo_txt) {
  if (is.na(status)) return("sem_conexao")
  if (status == 200) return("acessivel")
  if (status == 403) {
    if (grepl("bloqueado por localiza|codigo geografico", sem_acento(corpo_txt), ignore.case = TRUE)) {
      return("bloqueio_geografico")
    }
    return("bloqueado_waf")
  }
  if (status == 404) return("url_inexistente")
  if (status >= 500) return("erro_servidor")
  "indefinido"
}

# Perform a simple GET (without following infinite redirects) and return
# status + body text, without raising a network error.
requisicao_teste <- function(url, timeout = 20) {
  res <- tryCatch(
    httr2::req_perform(httr2::req_options(
      httr2::request(url) |>
        httr2::req_user_agent(USER_AGENT_DESASTRESR) |>
        httr2::req_timeout(timeout) |>
        httr2::req_error(is_error = function(resp) FALSE))),
    error = function(e) NULL
  )
  if (is.null(res)) return(list(status = NA_integer_, txt = "", html = NULL))
  txt <- tryCatch(httr2::resp_body_string(res), error = function(e) "")
  list(status = httr2::resp_status(res), txt = substr(txt, 1, 5000), html = NULL)
}

#' Verify access to data sources
#'
#' Perform a simple test (one request) on each portal and report whether it is
#' accessible from the current computer. Useful for discovering, before
#' downloading, that S2iD blocks access from outside Brazil.
#'
#' @param fonte "s2id", "atlas" or "all" (default).
#' @return A `tibble` with `fonte`, `url`, `status_http`, `situacao` and `mensagem`.
#' `situacao` can be "acessivel", "bloqueio_geografico", "bloqueado_waf",
#' "sem_conexao", "erro_servidor", "url_inexistente" or "indefinido".
#' @export
#' @examples
#' \donttest{
#' verificar_fontes()
#' }
verificar_fontes <- function(fonte = c("todas", "s2id", "atlas")) {
  fonte <- match.arg(fonte)
  fontes <- switch(fonte, todas = c("s2id", "atlas"), s2id = "s2id", atlas = "atlas")
  urls <- c(s2id = URL_S2ID_RELATORIOS, atlas = URL_ATLAS)
  out <- lapply(fontes, function(f) {
    r <- requisicao_teste(urls[[f]])
    sit <- classificar_resposta(r$status, r$txt)
    tibble::tibble(
      fonte = f, url = urls[[f]], status_http = r$status, situacao = sit,
      mensagem = mensagem_fonte(f, sit)
    )
  })
  do.call(rbind, out)
}

mensagem_fonte <- function(fonte, situacao) {
  switch(situacao,
    acessivel = "Fonte respondeu normalmente.",
    bloqueio_geografico = paste(
      "O portal s\u00f3 aceita conex\u00f5es a partir de IP no Brasil (HTTP 403).",
      "Exporte o relat\u00f3rio manualmente e use ler_s2id() ou o argumento arquivos."),
    bloqueado_waf = paste(
      "O firewall do portal recusou a requisi\u00e7\u00e3o automatizada.",
      "Exporte o relat\u00f3rio manualmente e use ler_s2id()/ler_atlas()."),
    sem_conexao = "N\u00e3o foi poss\u00edvel conectar (verifique a internet ou o proxy).",
    erro_servidor = "O servidor respondeu com erro. Tente mais tarde.",
    url_inexistente = "A URL n\u00e3o existe mais. A fonte pode ter mudado; confira o README do pacote.",
    "Resposta inesperada.")
}

# Check whether S2iD is accessible; if it is not, throw an error with guidance.
exigir_acesso_s2id <- function(fonte = "s2id") {
  v <- verificar_fontes(fonte)
  if (v$situacao[1] != "acessivel") {
    classe <- switch(v$situacao[1],
      bloqueio_geografico = "s2id_bloqueado",
      bloqueado_waf = "s2id_bloqueado",
      "s2id_indisponivel")
    msg <- sprintf(
      "N\u00e3o foi poss\u00edvel baixar do S2iD (%s): %s\n%s\n\nComo resolver:\n  1. Abra %s em um navegador (de prefer\u00eancia no Brasil), escolha o relat\u00f3rio e clique em \"Exportar CSV\";\n  2. Salve o arquivo no seu computador;\n  3. Leia com: baixar_desastres(..., arquivos = \"caminho/do/arquivo.csv\") ou ler_s2id(\"caminho/do/arquivo.csv\").\nVeja a vignette \"desastresR\" (se\u00e7\u00e3o sobre download manual).",
      fonte, v$url[1], v$mensagem[1], URL_S2ID_RELATORIOS)
    erro(classe, msg)
  }
  invisible(TRUE)
}
