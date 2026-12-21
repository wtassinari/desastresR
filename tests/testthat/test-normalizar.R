test_that("sem_acento e chave_texto removem acentos e variações de grafia", {
  expect_equal(desastresR:::sem_acento(c("São Paulo", "Açúcar", "Ó")), c("sao paulo", "acucar", "o"))
  expect_equal(desastresR:::chave_texto("Sant`Ana do Livramento"),
               desastresR:::chave_texto("Sant'Ana do Livramento"))
  expect_equal(desastresR:::chave_texto("Sao Sebastiao do Cai"),
               desastresR:::chave_texto("São Sebastião do Caí"))
  expect_true(is.na(desastresR:::chave_texto(NA_character_)))
})

test_that("normalizar_uf aceita sigla, nome e código IBGE", {
  expect_equal(desastresR:::normalizar_uf(c("rs", "RS")), c("RS", "RS"))
  expect_equal(desastresR:::normalizar_uf("Rio Grande do Sul"), "RS")
  expect_equal(desastresR:::normalizar_uf("sao paulo"), "SP")
  expect_equal(desastresR:::normalizar_uf("43"), "RS")
  expect_equal(desastresR:::normalizar_uf(c("Rio de Janeiro", "MG")), c("RJ", "MG"))
  expect_null(desastresR:::normalizar_uf(NULL))
})

test_that("UF inválida gera erro com classe própria e mensagem clara", {
  expect_error(desastresR:::normalizar_uf("XX"), class = "desastresR_uf_invalida")
  expect_error(desastresR:::normalizar_uf("XX"), "UFs válidas")
})

test_that("resolver_municipios aceita nome, variações e código IBGE", {
  r <- desastresR:::resolver_municipios("Encantado", "RS")
  expect_equal(r$cod_ibge, "4306809")
  r <- desastresR:::resolver_municipios("Sao Sebastiao do Cai", "RS")
  expect_equal(r$cod_ibge, "4319505")
  r <- desastresR:::resolver_municipios("Sant`Ana do Livramento", uf = "rs")
  expect_equal(r$municipio, "Sant'Ana do Livramento")
  r <- desastresR:::resolver_municipios("4311403")
  expect_equal(r$municipio, "Lajeado")
  # Lajeado existe em RS e TO: precisa informar uf
  r <- desastresR:::resolver_municipios(c("Lajeado", "porto alegre"), "RS")
  expect_setequal(r$cod_ibge, c("4311403", "4314902"))
  expect_error(desastresR:::resolver_municipios("Lajeado"), class = "desastresR_municipio_ambiguo")
})

test_that("resolver_municipios erra de forma clara", {
  expect_error(desastresR:::resolver_municipios("Cidade Inexistente"), class = "desastresR_municipio_invalido")
  expect_error(desastresR:::resolver_municipios("123"), class = "desastresR_municipio_invalido")
  expect_error(desastresR:::resolver_municipios("0000000"), class = "desastresR_municipio_invalido")
  expect_error(desastresR:::resolver_municipios("Bom Jesus"), class = "desastresR_municipio_ambiguo")
  expect_silent(desastresR:::resolver_municipios("Bom Jesus", "RS"))
})

test_that("num_br converte formatos brasileiros e marca ausentes", {
  expect_equal(desastresR:::num_br(c("1.234.567,89", "380715,00", "-", "", "15", NA)),
               c(1234567.89, 380715, NA, NA, 15, NA))
  expect_equal(desastresR:::num_br(c(1.5, 2)), c(1.5, 2))
})

test_that("como_data entende vários formatos", {
  expect_equal(desastresR:::como_data("05/11/2015"), as.Date("2015-11-05"))
  expect_equal(desastresR:::como_data("2015-11-05"), as.Date("2015-11-05"))
  expect_equal(desastresR:::como_data("05/11/2015 00:00:00"), as.Date("2015-11-05"))
  expect_equal(desastresR:::como_data(45750), as.Date("2025-04-03"))
  expect_true(is.na(desastresR:::como_data("31/02/2024")))
  expect_equal(desastresR:::como_data_arg(as.Date("2024-05-01"), "x"), as.Date("2024-05-01"))
  expect_error(desastresR:::como_data_arg("não é data", "data_inicio"), class = "desastresR_arg")
  expect_error(desastresR:::como_data_arg(NULL, "data_inicio"), class = "desastresR_arg")
})
