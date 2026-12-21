test_that("dividir_periodo respeita o limite de 365 dias do S2iD", {
  j <- desastresR:::dividir_periodo(as.Date("2023-01-01"), as.Date("2024-12-31"), 365L)
  # 2023 (365 dias) + 2024 (366 dias, bissexto) = 731 dias -> 3 janelas
  expect_length(j, 3)
  expect_equal(as.Date(j[[1]]$inicio), as.Date("2023-01-01"))
  expect_equal(as.numeric(as.Date(j[[1]]$fim) - as.Date(j[[1]]$inicio)), 364)
  expect_equal(as.Date(j[[2]]$inicio), as.Date("2024-01-01"))
  expect_equal(as.Date(j[[3]]$fim), as.Date("2024-12-31"))
  expect_true(all(vapply(j, function(w) as.numeric(as.Date(w$fim) - as.Date(w$inicio)), 0) <= 364))
  expect_error(desastresR:::dividir_periodo(as.Date("2024-02-01"), as.Date("2024-01-01")),
               class = "desastresR_periodo")
})

test_that("periodos_faltantes calcula o que ainda não está no cache", {
  pf <- desastresR:::periodos_faltantes
  # cache vazio: o período inteiro
  f <- pf(as.Date(character(0)), as.Date(character(0)), "2024-01-01", "2024-12-31")
  expect_equal(f, list(c(as.Date("2024-01-01"), as.Date("2024-12-31"))))
  # coberto no meio: dois buracos
  f <- pf(c("2024-02-01", "2024-09-01"), c("2024-03-31", "2024-10-31"), "2024-01-01", "2024-12-31")
  expect_length(f, 3)
  expect_equal(f[[1]], c(as.Date("2024-01-01"), as.Date("2024-01-31")))
  expect_equal(f[[3]], c(as.Date("2024-11-01"), as.Date("2024-12-31")))
  # intervalos adjacentes se fundem
  f <- pf(c("2024-01-01", "2024-07-01"), c("2024-06-30", "2024-12-31"), "2024-01-01", "2024-12-31")
  expect_length(f, 0)
  # cobertura maior que o período pedido
  f <- pf(as.Date("2020-01-01"), as.Date("2030-12-31"), "2024-01-01", "2024-12-31")
  expect_length(f, 0)
})

test_that("gravar_lote grava Parquet, cataloga e substitui o lote do mesmo período", {
  cd <- tempfile("cache")
  tb <- suppressMessages(ler_s2id(arq_ext("s2id_danos_informados_exemplo.csv")))
  desastresR:::gravar_lote(tb, cd, "s2id", "danos_informados", as.Date("2022-01-01"),
                           as.Date("2024-12-31"), origem = "manual")
  cat1 <- desastresR:::ler_catalogo(cd)
  expect_equal(nrow(cat1), 1)
  expect_equal(cat1$n_registros, nrow(tb))
  expect_true(file.exists(cat1$arquivo))
  # regravar o mesmo período remove o arquivo antigo
  arq_antigo <- cat1$arquivo
  Sys.sleep(1.1)
  desastresR:::gravar_lote(tb[1:10, ], cd, "s2id", "danos_informados", as.Date("2022-01-01"),
                           as.Date("2024-12-31"), origem = "manual2")
  cat2 <- desastresR:::ler_catalogo(cd)
  expect_equal(nrow(cat2), 1)
  expect_equal(cat2$n_registros, 10)
  expect_false(file.exists(arq_antigo))
})

test_that("cache consulta filtra por período, UF, município e COBRADE no DuckDB", {
  cd <- tempfile("cache")
  tb <- suppressMessages(ler_s2id(arq_ext("s2id_danos_informados_exemplo.csv")))
  desastresR:::gravar_lote(tb, cd, "s2id", "danos_informados", as.Date("2022-01-01"),
                           as.Date("2024-12-31"), origem = "manual")
  r <- desastresR:::consultar_cache(cd, "2024-01-01", "2024-12-31", ufs = "RS")
  expect_true(nrow(r$dados) > 0)
  expect_true(all(r$dados$uf == "RS"))
  expect_true(all(r$dados$data_evento >= as.Date("2024-01-01") & r$dados$data_evento <= as.Date("2024-12-31")))
  r2 <- desastresR:::consultar_cache(cd, "2024-01-01", "2024-12-31", ufs = "RS",
                                     cods_ibge = "4306809", prefixos_cobrade = "12")
  expect_true(all(r2$dados$cod_ibge == "4306809"))
  expect_true(all(startsWith(r2$dados$cod_cobrade, "12")))
  # sem dados
  r3 <- desastresR:::consultar_cache(cd, "2030-01-01", "2030-12-31")
  expect_equal(nrow(r3$dados), 0)
  expect_true(all(c("cod_ibge", "municipio", "uf", "cod_cobrade") %in% names(r3$dados)))
})

test_that("limpar_cache apaga os arquivos do cache", {
  cd <- tempfile("cache")
  arq <- arq_ext("s2id_danos_informados_exemplo.csv")
  suppressMessages(baixar_desastres("2024-01-01", "2024-12-31", arquivos = arq, cache_dir = cd,
                                    verbose = FALSE))
  expect_true(length(list.files(cd, recursive = TRUE)) > 0)
  suppressMessages(limpar_cache(cd, confirmar = FALSE))
  expect_equal(length(list.files(cd, recursive = TRUE)), 0)
})
