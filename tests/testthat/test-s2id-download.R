# Download do S2iD: parsing do formulário no HTML real do portal (snapshot de
# 14/03/2026 do Web Archive) e fluxo completo GET -> POST -> arquivo com a
# rede simulada (httr2::req_perform falso). O S2iD bloqueia conexões de fora
# do Brasil, por isso o teste não usa a internet.

portal_html <- function() {
  con <- xzfile(arq_ext("s2id_relatorios_portal_2026-03-14.html.xz"), "rb")
  on.exit(close(con))
  paste(readLines(con, warn = FALSE, encoding = "UTF-8"), collapse = "\n")
}

csv_exemplo <- function() {
  a <- arq_ext("s2id_danos_informados_exemplo.csv")
  readBin(a, "raw", file.size(a))
}

`%||%` <- function(a, b) if (is.null(a)) b else a

# Diretório temporário novo.
withr_dir <- function() {
  d <- tempfile("s2id_")
  dir.create(d, recursive = TRUE)
  d
}

# Simula o portal: GET devolve a página; POST devolve o CSV (ou o que `resposta`
# mandar). Guarda cada POST em `reg$posts`.
simular_s2id <- function(html, corpo_post = NULL, status_post = 200L,
                         headers_post = list(), status_get = 200L, corpo_get = NULL,
                         reg = new.env()) {
  reg$posts <- list()
  corpo_post <- corpo_post %||% csv_exemplo()
  corpo_get <- corpo_get %||% charToRaw(html)
  fake <- function(req, path = NULL, verbosity = NULL) {
    if (is.null(req$body)) { # GET
      httr2::response(status_get, headers = list(`Set-Cookie` = "JSESSIONID=abc123; Path=/; HttpOnly",
                                          `Content-Type` = "text/html;charset=UTF-8"),
                      body = corpo_get, url = req$url)
    } else {
      reg$posts[[length(reg$posts) + 1L]] <- req
      httr2::response(status_post,
                      headers = utils::modifyList(list(`Content-Type` = "text/csv",
                                                       `Content-Disposition` = "attachment; filename=rel.csv"),
                                                  headers_post),
                      body = corpo_post, url = req$url)
    }
  }
  testthat::local_mocked_bindings(req_perform = fake, .package = "httr2", .env = parent.frame())
  reg
}

test_that("localizar_formulario_exportacao lê o HTML real do portal", {
  html <- rvest::read_html(portal_html())
  f <- localizar_formulario_exportacao(html, rotulo_relatorio("danos_informados"), "csv")
  expect_equal(f$botao_nome, "abas:sanfonas:j_idt95")
  expect_match(f$action, "index\\.xhtml;jsessionid=")
  expect_equal(f$form_id, "form")
  expect_true("javax.faces.ViewState" %in% names(f$campos))
  expect_equal(localizar_campos_periodo(f), c("abas:sanfonas:j_idt74", "abas:sanfonas:dt_final_danos"))

  fx <- localizar_formulario_exportacao(html, rotulo_relatorio("danos_informados"), "xls")
  expect_equal(fx$botao_nome, "abas:sanfonas:j_idt94")

  fr <- localizar_formulario_exportacao(html, rotulo_relatorio("reconhecimentos_realizados"), "csv")
  expect_equal(fr$botao_nome, "abas:sanfonas:btnExportarCsv")
  expect_equal(localizar_campos_periodo(fr), c("abas:sanfonas:j_idt101", "abas:sanfonas:dt_final_realizados"))

  expect_null(localizar_formulario_exportacao(html, "Relatório que não existe", "csv"))
  expect_null(localizar_formulario_exportacao(rvest::read_html("<html><body>x</body></html>"),
                                              "Danos informados", "csv"))
})

test_that("parece_export_s2id distingue CSV de página de erro", {
  expect_true(parece_export_s2id(csv_exemplo()))
  expect_false(parece_export_s2id(charToRaw(portal_html())))
  expect_false(parece_export_s2id(charToRaw("<?xml version=\"1.0\"?><partial-response/>")))
  expect_false(parece_export_s2id(raw(0)))
  expect_false(parece_export_s2id(charToRaw("qualquer texto")))
})

test_that("baixar_s2id monta o POST JSF e grava o CSV", {
  reg <- simular_s2id(portal_html())
  dest <- withr_dir()
  arq <- baixar_s2id("2024-05-01", "2024-06-30", "danos_informados", destino = dest, verbose = FALSE)
  expect_true(file.exists(arq))
  expect_equal(length(reg$posts), 1L)
  p <- reg$posts[[1]]
  expect_match(p$url, "s2id\\.mi\\.gov\\.br/paginas/relatorios/index\\.xhtml;jsessionid=")
  # valores do formulário chegam codificados (como no navegador)
  d <- lapply(p$body$data, function(v) utils::URLdecode(unclass(v)))
  expect_equal(d[["javax.faces.ViewState"]], "3422786703245701709:262298505351919934")
  expect_equal(d[["abas:sanfonas:j_idt74"]], "01/05/2024")
  expect_equal(d[["abas:sanfonas:dt_final_danos"]], "30/06/2024")
  expect_true("abas:sanfonas:j_idt95" %in% names(d))
  expect_false(any(grepl("_input$", names(d))))
  expect_equal(p$headers$Referer, "https://s2id.mi.gov.br/paginas/relatorios/")
  # o arquivo gravado é o CSV, sem arquivo parcial sobrando
  expect_identical(readBin(arq, "raw", n = file.size(arq)), csv_exemplo())
  expect_equal(length(list.files(dest, pattern = "parcial", all.files = TRUE)), 0)
  # segunda chamada reaproveita o arquivo
  reg2 <- simular_s2id(portal_html())
  baixar_s2id("2024-05-01", "2024-06-30", "danos_informados", destino = dest, verbose = FALSE)
  expect_equal(length(reg2$posts), 0L)
  # janelas maiores que 365 dias são divididas
  reg3 <- simular_s2id(portal_html())
  out <- baixar_s2id("2023-01-01", "2024-12-31", "danos_informados", destino = dest, verbose = FALSE)
  expect_equal(length(out), 3L)
  expect_equal(length(reg3$posts), 3L)
})

test_that("erros do S2iD têm mensagem clara", {
  # resposta HTML com mensagem de validação
  erro_html <- paste0("<html><body><div class=\"ui-messages ui-widget\"><ul><li>",
                      "<span class=\"ui-messages-error-summary\">Período máximo de 365 dias</span></li>",
                      "</ul></div></body></html>")
  simular_s2id(portal_html(), corpo_post = charToRaw(erro_html))
  expect_error(baixar_s2id("2024-01-01", "2024-12-31", destino = withr_dir(), verbose = FALSE),
               class = "desastresR_s2id_resposta_invalida")
  # a mensagem do portal aparece no erro e a página é salva para diagnóstico
  dest <- withr_dir()
  simular_s2id(portal_html(), corpo_post = charToRaw(erro_html))
  e <- tryCatch(baixar_s2id("2024-01-01", "2024-12-31", destino = dest, verbose = FALSE),
                desastresR_error = identity)
  expect_match(conditionMessage(e), "Período máximo de 365 dias", fixed = TRUE)
  expect_true(length(list.files(dest, pattern = "_mensagem_", recursive = TRUE)) >= 1)
  # HTTP 403 na página (bloqueio geográfico)
  simular_s2id("", status_get = 403L,
               corpo_get = charToRaw("Acesso bloqueado por localizacao geografica"))
  expect_error(baixar_s2id("2024-01-01", "2024-01-31", destino = withr_dir(), verbose = FALSE),
               class = "desastresR_s2id_bloqueado")
  # portal mudou (sem painel de relatórios)
  simular_s2id("<html><body><h1>novo portal</h1></body></html>")
  e <- tryCatch(baixar_s2id("2024-01-01", "2024-01-31", destino = withr_dir(), verbose = FALSE),
                desastresR_error = identity)
  expect_s3_class(e, "desastresR_s2id_resposta_invalida")
  expect_match(conditionMessage(e), "provavelmente mudou", fixed = TRUE)
})

test_that("baixar_desastres() baixa do S2iD e filtra (fluxo completo simulado)", {
  cache <- withr_dir()
  reg <- simular_s2id(portal_html())
  d <- baixar_desastres("2024-01-01", "2024-12-31", uf = "RS", tipo = "enchente",
                        cache_dir = cache, centroide = FALSE, verbose = FALSE)
  expect_s3_class(d, "tbl_df")
  expect_equal(nrow(d), 24)
  expect_true(all(d$uf == "RS"))
  expect_setequal(unique(d$cod_cobrade), c("12100", "12200", "12300"))
  expect_equal(sum(length(reg$posts)), 2L) # 365 + 1 dia
  # grupo, código e município
  g <- baixar_desastres("2024-01-01", "2024-12-31", uf = "RS", grupo = "Hidrológico",
                        cache_dir = cache, centroide = FALSE, verbose = FALSE)
  expect_equal(nrow(g), 24)
  m <- baixar_desastres("2024-01-01", "2024-12-31", municipio = "Canoas",
                        cod_cobrade = "12100", cache_dir = cache, centroide = FALSE, verbose = FALSE)
  expect_equal(nrow(m), 1)
  expect_equal(m$municipio, "Canoas")
  o <- baixar_desastres("2024-01-01", "2024-12-31", cod_cobrade_oficial = "1.2.1.0.0",
                        cache_dir = cache, centroide = FALSE, verbose = FALSE)
  expect_true(all(o$cod_cobrade == "12100"))
  # combinação impossível
  expect_error(baixar_desastres("2024-01-01", "2024-12-31", grupo = "Hidrológico", tipo = "Deslizamentos",
                                cache_dir = cache, verbose = FALSE), class = "desastresR_filtro")
  # cache: não baixa de novo; usar_cache = FALSE força novo download
  reg2 <- simular_s2id(portal_html())
  baixar_desastres("2024-01-01", "2024-12-31", uf = "RS", cache_dir = cache,
                   centroide = FALSE, verbose = FALSE)
  expect_equal(length(reg2$posts), 0L)
  baixar_desastres("2024-01-01", "2024-12-31", uf = "RS", cache_dir = cache,
                   centroide = FALSE, verbose = FALSE, usar_cache = FALSE)
  expect_equal(length(reg2$posts), 2L)
})
