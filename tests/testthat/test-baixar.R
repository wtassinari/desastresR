arq_danos <- function() arq_ext("s2id_danos_informados_exemplo.csv")
arq_atlas <- function() arq_ext("atlas_exemplo.csv")

# Centroides injetados (evita baixar o geobr nos testes). Valores só para teste.
centroides_fake <- data.frame(
  cod_ibge = desastresR:::tabela_municipios()$cod_ibge,
  uf = desastresR:::tabela_municipios()$uf,
  municipio = desastresR:::tabela_municipios()$municipio,
  longitude = -50, latitude = -20, stringsAsFactors = FALSE
)

com_centroides <- function(code) {
  old <- options(desastresR.centroides = centroides_fake, desastresR.verbose = TRUE)
  on.exit(options(old), add = TRUE)
  force(code)
}

test_that("baixar_desastres devolve tibble com as colunas mínimas e coordenadas do centroide", {
  com_centroides({
    cd <- tempfile("cache")
    d <- baixar_desastres("2024-01-01", "2024-12-31", uf = "RS", tipo = "enchente",
                          arquivos = arq_danos(), cache_dir = cd, verbose = FALSE)
    minimas <- c("cod_ibge", "municipio", "uf", "tipo_desastre", "cod_cobrade", "data_evento",
                 "data_reconhecimento", "situacao", "afetados", "fonte", "longitude", "latitude",
                 "origem_coordenada")
    expect_s3_class(d, "tbl_df")
    expect_true(all(minimas %in% names(d)))
    expect_true(nrow(d) > 0)
    expect_true(all(d$uf == "RS"))
    expect_true(all(d$tipo_desastre %in% c("Inundações", "Enxurradas", "Alagamentos")))
    expect_true(all(d$data_evento >= as.Date("2024-01-01") & d$data_evento <= as.Date("2024-12-31")))
    # sem coordenada na fonte: centroide do geobr, e marcado na coluna
    expect_true(all(d$origem_coordenada == "centroide_municipio_geobr"))
    expect_true(all(!is.na(d$longitude) & !is.na(d$latitude)))
    expect_true(all(nchar(d$cod_ibge) == 7))
  })
})

test_that("filtros aceitam vários valores, nomes, códigos e siglas", {
  com_centroides({
    cd <- tempfile("cache")
    todos <- baixar_desastres("2022-01-01", "2024-12-31", arquivos = arq_danos(),
                              cache_dir = cd, verbose = FALSE)
    # UF por nome e por código
    expect_equal(nrow(baixar_desastres("2022-01-01", "2024-12-31", uf = "Rio Grande do Sul",
                                       cache_dir = cd, atualizar = "nunca", verbose = FALSE)),
                 sum(todos$uf == "RS"))
    expect_equal(nrow(baixar_desastres("2022-01-01", "2024-12-31", uf = 43,
                                       cache_dir = cd, atualizar = "nunca", verbose = FALSE)),
                 sum(todos$uf == "RS"))
    # município por nome sem acento e por código IBGE
    a <- baixar_desastres("2022-01-01", "2024-12-31", municipio = "Encantado",
                          cache_dir = cd, atualizar = "nunca", verbose = FALSE)
    b <- baixar_desastres("2022-01-01", "2024-12-31", municipio = "4306809",
                          cache_dir = cd, atualizar = "nunca", verbose = FALSE)
    expect_equal(nrow(a), nrow(b))
    expect_true(all(a$municipio == "Encantado"))
    expect_true(nrow(a) >= 2)
    # vários municípios
    m <- baixar_desastres("2022-01-01", "2024-12-31", uf = "RS", municipio = c("Encantado", "Lajeado"),
                          cache_dir = cd, atualizar = "nunca", verbose = FALSE)
    expect_setequal(unique(m$municipio), c("Encantado", "Lajeado"))
    # tipo por código, prefixo, oficial e grupo
    g <- baixar_desastres("2022-01-01", "2024-12-31", tipo = "1.2", cache_dir = cd,
                          atualizar = "nunca", verbose = FALSE)
    expect_true(all(g$grupo == "Hidrológico"))
    s <- baixar_desastres("2022-01-01", "2024-12-31", tipo = c("Estiagem", "Seca"),
                          cache_dir = cd, atualizar = "nunca", verbose = FALSE)
    expect_true(all(s$cod_cobrade %in% c("14110", "14120")))
    # período: 2023 só tem dois registros de inundação no RS
    p <- baixar_desastres("2023-01-01", "2023-12-31", tipo = "enchente", cache_dir = cd,
                          atualizar = "nunca", verbose = FALSE)
    expect_equal(nrow(p), 2)
  })
})

test_that("cache evita baixar de novo e atualizar = 'nunca' funciona depois de baixado", {
  com_centroides({
    cd <- tempfile("cache")
    d1 <- baixar_desastres("2024-01-01", "2024-12-31", arquivos = arq_danos(), cache_dir = cd,
                           verbose = FALSE)
    expect_message(d2 <- baixar_desastres("2024-01-01", "2024-12-31", cache_dir = cd,
                                          atualizar = "nunca", verbose = TRUE), "registro")
    expect_equal(nrow(d1), nrow(d2))
    # período não coberto: erro claro
    expect_error(baixar_desastres("2019-01-01", "2019-12-31", cache_dir = cd, atualizar = "nunca",
                                  verbose = FALSE),
                 class = "desastresR_cache_vazio")
    # data da última atualização registrada
    expect_false(is.na(ultima_atualizacao("s2id", cd)))
    expect_equal(ultima_atualizacao(fonte = "atlas", cache_dir = tempfile("x")), as.Date(NA))
  })
})

test_that("atualizar_base_desastres registra o histórico e info_base_desastres resume", {
  com_centroides({
    cd <- tempfile("cache")
    log <- atualizar_base_desastres("2024-01-01", "2024-12-31", arquivos = arq_danos(),
                                    cache_dir = cd, verbose = FALSE)
    expect_s3_class(log, "tbl_df")
    expect_equal(nrow(log), 1)
    expect_true(grepl("arquivo manual", log$observacao))
    expect_equal(log$fonte, "s2id")
    inf <- info_base_desastres(cd)
    expect_equal(nrow(inf), 1)
    expect_equal(inf$n_registros, log$n_registros)
  })
})

test_that("formato sf devolve pontos em SIRGAS 2000", {
  skip_if_not_installed("sf")
  com_centroides({
    cd <- tempfile("cache")
    d <- baixar_desastres("2024-01-01", "2024-12-31", uf = "RS", formato = "sf",
                          arquivos = arq_danos(), cache_dir = cd, verbose = FALSE)
    expect_s3_class(d, "sf")
    expect_equal(sf::st_crs(d)$epsg, 4674)
    expect_equal(nrow(d), nrow(baixar_desastres("2024-01-01", "2024-12-31", uf = "RS",
                                                cache_dir = cd, atualizar = "nunca", verbose = FALSE)))
  })
})

test_that("Atlas como fonte complementar entra com fonte = 'atlas'", {
  com_centroides({
    cd <- tempfile("cache")
    d <- baixar_desastres("2024-01-01", "2024-12-31", uf = "RS", fonte = "atlas",
                          arquivos = arq_atlas(), cache_dir = cd, verbose = FALSE)
    expect_true(nrow(d) > 0)
    expect_true(all(d$fonte == "atlas"))
  })
})

test_that("erros de filtro são claros e com classe própria", {
  com_centroides({
    cd <- tempfile("cache")
    expect_error(baixar_desastres("2024-12-31", "2024-01-01", arquivos = arq_danos(), cache_dir = cd,
                                  verbose = FALSE), class = "desastresR_periodo")
    expect_error(baixar_desastres("não é data", "2024-01-01", cache_dir = cd, verbose = FALSE),
                 class = "desastresR_arg")
    expect_error(baixar_desastres("2024-01-01", "2024-12-31", uf = "XX", arquivos = arq_danos(),
                                  cache_dir = cd, verbose = FALSE), class = "desastresR_uf_invalida")
    expect_error(baixar_desastres("2024-01-01", "2024-12-31", municipio = "Cidade Fantasma",
                                  arquivos = arq_danos(), cache_dir = cd, verbose = FALSE),
                 class = "desastresR_municipio_invalido")
    # Lajeado existe em RS e TO: precisa informar uf
    expect_error(baixar_desastres("2024-01-01", "2024-12-31", municipio = "Lajeado",
                                  arquivos = arq_danos(), cache_dir = cd, verbose = FALSE),
                 class = "desastresR_municipio_ambiguo")
    expect_error(baixar_desastres("2024-01-01", "2024-12-31", municipio = "Encantado", uf = "SP",
                                  arquivos = arq_danos(), cache_dir = cd, verbose = FALSE),
                 class = "desastresR_filtro")
    expect_error(baixar_desastres("2024-01-01", "2024-12-31", tipo = "chuva de estrelas",
                                  arquivos = arq_danos(), cache_dir = cd, verbose = FALSE),
                 class = "desastresR_tipo_invalido")
  })
})

test_that("município não identificado fica sem coordenada e avisa (não inventa)", {
  cd <- tempfile("cache")
  arq <- arq_danos()
  tb <- suppressMessages(ler_s2id(arq))
  tb$protocolo[1] <- "RS-F-9999999-12100-20240501"
  tb$cod_ibge[1] <- NA
  tb$municipio[1] <- "Cidade Inventada"
  desastresR:::gravar_lote(tb, cd, "s2id", "danos_informados", as.Date("2022-01-01"),
                           as.Date("2024-12-31"), origem = "manual")
  old <- options(desastresR.centroides = centroides_fake)
  on.exit(options(old), add = TRUE)
  expect_warning(
    d <- baixar_desastres("2024-01-01", "2024-12-31", cache_dir = cd, atualizar = "nunca",
                          verbose = FALSE),
    "sem coordenada")
  inv <- d[d$municipio == "Cidade Inventada", ]
  expect_true(all(is.na(inv$longitude) & is.na(inv$latitude)))
})
