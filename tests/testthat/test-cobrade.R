test_that("listar_tipos_desastre devolve a classificação COBRADE completa", {
  t <- listar_tipos_desastre()
  expect_s3_class(t, "tbl_df")
  expect_equal(nrow(t), 65)
  expect_true(all(c("cod_cobrade", "tipo_desastre", "categoria", "grupo", "subgrupo",
                    "tipo", "subtipo", "cod_cobrade_oficial", "palavras_chave") %in% names(t)))
  expect_equal(anyDuplicated(t$cod_cobrade), 0)
  expect_true(all(nchar(t$cod_cobrade) == 5))
  expect_true(all(grepl("^[12]\\.[0-9]\\.[0-9]\\.[0-9]\\.[0-9]$", t$cod_cobrade_oficial)))
  # o código de 5 dígitos é o código oficial sem os pontos
  expect_true(all(gsub("\\.", "", t$cod_cobrade_oficial) == t$cod_cobrade))
  expect_true(all(t$categoria %in% c("Natural", "Tecnológico")))
  # hierarquia
  expect_equal(unique(t$grupo[t$cod_cobrade %in% c("12100", "12200", "12300")]), "Hidrológico")
  expect_equal(t$subgrupo[t$cod_cobrade == "11321"], "Movimento de massa")
  expect_equal(t$tipo_desastre[t$cod_cobrade == "13214"],
               "Tempestade Local/Convectiva - Chuvas Intensas")
  # filtros
  expect_equal(nrow(listar_tipos_desastre(grupo = "Hidrológico")), 3)
  expect_equal(nrow(listar_tipos_desastre(categoria = "Tecnológico")), 22)
  expect_error(listar_tipos_desastre(grupo = "Vulcânico"), class = "desastresR_arg")
})

test_that("resolver_tipos aceita nome, código, prefixo, grupo e palavra-chave", {
  rt <- desastresR:::resolver_tipos
  expect_equal(rt("Enxurradas"), "12200")
  expect_equal(rt("enxurradas"), "12200")
  expect_equal(rt("12200"), "12200")
  expect_equal(rt("1.2.2.0.0"), "12200")
  expect_setequal(rt("12"), c("12100", "12200", "12300"))
  expect_setequal(rt("Hidrológico"), c("12100", "12200", "12300"))
  expect_true(all(c("12100", "12200", "12300") %in% rt("enchente")))
  expect_equal(rt("Rompimento/colapso de barragens"), "24200")
  expect_equal(rt("barragem"), "24200")
  expect_equal(rt(c("Seca", "Estiagem"))[1], "14120")
  expect_true("14110" %in% rt(c("Seca", "Estiagem")))
  expect_null(rt(NULL))
  expect_error(rt("terremoto no mar"), class = "desastresR_tipo_invalido")
  expect_error(rt("99999"), class = "desastresR_tipo_invalido")
})

test_that("padronizar_cobrade associa códigos vindos de texto livre", {
  pc <- desastresR:::padronizar_cobrade
  r <- pc(c("12100 - Inundações", "24200 - Rompimento /colapso de barragens", "1.2.2.0.0 - Enxurradas",
            "13214 - Tempestade Local/Convectiva - Chuvas Intensas"))
  expect_equal(r$cod_cobrade, c("12100", "24200", "12200", "13214"))
  expect_equal(r$grupo[1], "Hidrológico")
  r2 <- pc("Seca")
  expect_equal(r2$cod_cobrade, "14120")
})
