# Filtros sobre data.frames brutos, validados na base real s2id_master
# (Zenodo, 2013-2025; amostra com RJ, RS, SP de 2023-2024 e todos os anos de
# Petrópolis e Porto Alegre desde 2022). As contagens esperadas foram
# calculadas de forma independente (script Python) a partir do mesmo arquivo.

master <- function() {
  utils::read.csv(test_path("fixtures", "s2id_master_amostra.csv"),
                  stringsAsFactors = FALSE, fileEncoding = "UTF-8")
}

test_that("filtrar_desastres_df filtra UF, município e código", {
  m <- master()
  expect_equal(nrow(m), 2617)
  a <- filtrar_desastres_df(m, uf = "RJ")
  expect_equal(nrow(a), 250)
  expect_true(all(a$uf == "RJ"))
  # aceita nome do estado
  expect_equal(nrow(filtrar_desastres_df(m, uf = "Rio de Janeiro")), 250)
  # município por nome (sem acento) e por código IBGE
  b <- filtrar_desastres_df(m, uf = "RJ", municipio = "Petropolis")
  expect_equal(nrow(b), 9)
  expect_true(all(b$mun == "Petrópolis"))
  expect_equal(nrow(filtrar_desastres_df(m, municipio = "3303906")), 9)
  # códigos COBRADE de 5 dígitos e formato oficial
  expect_equal(nrow(filtrar_desastres_df(m, cod_cobrade = "12100")), 110)
  expect_equal(nrow(filtrar_desastres_df(m, cod_cobrade_oficial = "1.2.1.0.0")), 110)
  expect_equal(nrow(filtrar_desastres_df(m, uf = "RS", cod_cobrade = "12100")), 90)
  expect_equal(nrow(filtrar_desastres_df(m, uf = c("RJ", "SP"), cod_cobrade = "12100")), 20)
  # tipo por nome/palavra-chave, grupo e subgrupo
  expect_equal(nrow(filtrar_desastres_df(m, uf = "RS", tipo = "enchente")), 278)
  expect_equal(nrow(filtrar_desastres_df(m, uf = "RS", grupo = "Hidrológico")), 278)
  expect_equal(nrow(filtrar_desastres_df(m, grupo = "hidro")), 344)
  # categoria + grupo + subgrupo
  g <- filtrar_desastres_df(m, uf = "RJ", categoria = "Natural", grupo = "Geológico",
                            subgrupo = "Movimento de massa")
  expect_true(all(g$cobrade %in% c("11311", "11321", "11331", "11332", "11313", "11312", "11314", "11340")))
  g2 <- filtrar_desastres_df(m, uf = "RJ", municipio = "Petrópolis", subgrupo = "Movimento de massa")
  expect_equal(sort(as.character(g2$cobrade)), c("11311", "11311", "11331"))
  # combinação incompatível: erro claro
  expect_error(filtrar_desastres_df(m, grupo = "Hidrológico", tipo = "Deslizamentos"),
               class = "desastresR_filtro")
  # valor inválido
  expect_error(filtrar_desastres_df(m, grupo = "Mágico"), class = "desastresR_filtro")
})

test_that("filtrar_desastres_df aceita colunas com nomes variados", {
  d <- data.frame(
    UF = c("RS", "SP", "RJ"),
    `Município` = c("Porto Alegre", "São Paulo", "Niterói"),
    `Desastre` = c("1.2.1.0.0 - Inundações", "11321 - Deslizamentos", "13112 - Ressacas"),
    check.names = FALSE, stringsAsFactors = FALSE
  )
  expect_equal(nrow(filtrar_desastres_df(d, cod_cobrade = "12100")), 1)
  expect_equal(nrow(filtrar_desastres_df(d, grupo = "Geológico")), 1)
  expect_equal(nrow(filtrar_desastres_df(d, municipio = "Sao Paulo")), 1)
  expect_equal(nrow(filtrar_desastres_df(d, municipio = "4306809")), 0) # código de outro município
  expect_equal(nrow(filtrar_desastres_df(d, uf = "RJ")), 1)
})

test_that("filtrar_periodo_df e preparar_microdados_s2id", {
  m <- master()
  p <- filtrar_periodo_df(m, "2024-05-01", "2024-05-31", coluna_data = "dt")
  expect_equal(nrow(p), 384)
  expect_true(all(p$dt >= "2024-05-01" & p$dt <= "2024-05-31"))
  expect_equal(nrow(filtrar_periodo_df(m, data_fim = "2023-12-31", coluna_data = "dt")),
               sum(m$dt <= "2023-12-31"))
  # sem filtros: devolve tudo
  expect_equal(nrow(filtrar_periodo_df(m)), nrow(m))
  # linhas de total e duplicatas saem
  tot <- setNames(as.data.frame(list("2024", "Total", "RJ", "x", "12100", NA, NA, "2024-05-01", "0"),
                                stringsAsFactors = FALSE), names(m))
  s <- preparar_microdados_s2id(rbind(m[1:3, ], m[1:2, ], tot))
  expect_equal(nrow(s), 3)
})

test_that("listar_tipos_desastres usa a tabela COBRADE ou um data.frame", {
  t <- listar_tipos_desastres()
  expect_s3_class(t, "tbl_df")
  expect_equal(nrow(t), nrow(listar_tipos_desastre()))
  h <- listar_tipos_desastres(grupo = "Hidrológico")
  expect_setequal(h$cod_cobrade, c("12100", "12200", "12300"))
  m <- master()
  l <- listar_tipos_desastres(m)
  expect_true(all(c("coluna", "cod_cobrade", "tipo_desastre", "n") %in% names(l)))
  expect_equal(sum(l$n), nrow(m))
  expect_equal(l$cod_cobrade[l$tipo_desastre == "Inundações"], "12100")
  expect_error(listar_tipos_desastres(data.frame(a = 1)), class = "desastresR_filtro")
})
