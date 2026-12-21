arq_exemplo <- arq_ext

test_that("ler_s2id lê o relatório Danos informados (CSV Latin-1 com ';')", {
  d <- suppressMessages(ler_s2id(arq_exemplo("s2id_danos_informados_exemplo.csv")))
  expect_s3_class(d, "tbl_df")
  expect_equal(nrow(d), 39)
  expect_equal(anyDuplicated(d$id_registro), 0)
  expect_true(all(d$fonte == "s2id"))
  expect_true(all(d$tipo_arquivo == "danos_informados"))
  expect_true(all(d$uf == "RS" | d$uf %in% c("SP", "MG", "PE")))
  # data do evento vem do protocolo (últimos 8 dígitos)
  expect_equal(d$data_evento[d$protocolo == "RS-F-4306809-12100-20240501"], as.Date("2024-05-01"))
  expect_s3_class(d$data_evento, "Date")
  # protocolo com data inválida: usa a data de registro e avisa
  poa <- d[d$protocolo == "RS-F-4314902-13214-20241350", ]
  expect_equal(poa$data_evento, as.Date("2024-11-05"))
  expect_warning(d2 <- ler_s2id(arq_exemplo("s2id_danos_informados_exemplo.csv")), "data de registro")
})

test_that("nomes de município são padronizados (acentos, apóstrofo, espaços)", {
  d <- suppressMessages(ler_s2id(arq_exemplo("s2id_danos_informados_exemplo.csv")))
  expect_true("Encantado" %in% d$municipio)
  expect_false(any(grepl(" $", d$municipio)))
  expect_true("São Sebastião do Caí" %in% d$municipio)
  expect_true("Sant'Ana do Livramento" %in% d$municipio)
  expect_true(all(nchar(d$cod_ibge) == 7))
  expect_true(all(substr(d$cod_ibge, 1, 2) == 43 | d$uf != "RS"))
})

test_that("valores numéricos, datas e COBRADE são convertidos", {
  d <- suppressMessages(ler_s2id(arq_exemplo("s2id_danos_informados_exemplo.csv")))
  e <- d[d$protocolo == "RS-F-4306809-12100-20240501", ]
  expect_equal(e$mortos, 2)
  expect_equal(e$afetados, e$mortos + e$feridos + e$enfermos + e$desabrigados +
                 e$desalojados + e$desaparecidos + e$outros_afetados)
  expect_true(e$afetados > 0)
  expect_equal(e$moradias_danificadas, 319)
  # soma das colunas DM_* Valor (unidades habitacionais + instalações públicas)
  expect_gte(e$danos_materiais_valor, 51756700)
  # prejuízo público = soma de todas as colunas PEPL_ do arquivo
  bruto <- suppressMessages(ler_s2id(arq_exemplo("s2id_danos_informados_exemplo.csv")))
  expect_true(e$prejuizo_publico >= 744407.89)
  expect_true(is.na(e$prejuizo_privado) || e$prejuizo_privado >= 0)
  expect_equal(e$prejuizo_economico, e$prejuizo_publico + e$prejuizo_privado, tolerance = 1e-6)
  expect_equal(e$cod_cobrade, "12100")
  expect_equal(e$tipo_desastre, "Inundações")
  expect_equal(e$grupo, "Hidrológico")
  expect_equal(e$status_processo, "Reconhecido")
  expect_s3_class(e$data_registro, "Date")
})

test_that("ler_s2id lê o formato antigo (nomes de coluna diferentes)", {
  d <- suppressMessages(ler_s2id(arq_exemplo("s2id_danos_informados_exemplo_formato_antigo.csv")))
  expect_equal(nrow(d), 35)
  expect_true(all(d$status_processo %in% c("Reconhecido", "Registro", "Não reconhecido")))
  expect_true(all(d$cod_cobrade %in% c("12100", "12200", "12300", "13214", "13215", "11321", "24200", "14110", "14120")))
})

test_that("ler_s2id lê Reconhecimentos realizados (XLSX) e avisa sobre a falta da data do evento", {
  expect_warning(
    d <- ler_s2id(arq_exemplo("s2id_reconhecimentos_realizados_exemplo.xlsx")),
    "não traz a data do evento")
  expect_equal(nrow(d), 4)
  expect_true(all(d$tipo_arquivo == "reconhecimentos_realizados"))
  expect_true(all(d$situacao %in% c("SE", "ECP")))
  expect_true(all(is.na(d$data_evento)))
  expect_equal(d$data_reconhecimento[d$uf == "RS" & d$cod_ibge == "4306809"], as.Date("2024-06-06"))
  expect_equal(d$numero_decreto[1], "57646/2024")
  expect_equal(anyDuplicated(d$id_registro), 0)
})

test_that("ler_s2id lê Reconhecimentos vigentes (CSV) e acha o código IBGE pelo nome", {
  d <- suppressMessages(ler_s2id(arq_exemplo("s2id_reconhecimentos_vigentes_exemplo.csv")))
  expect_equal(nrow(d), 3)
  expect_true(all(d$tipo_arquivo == "reconhecimentos_vigentes"))
  expect_equal(d$cod_ibge[d$municipio == "Bagé"], "4301602")
  expect_equal(d$data_evento[d$municipio == "Bagé"], as.Date("2024-02-10"))
  expect_s3_class(d$data_vigencia, "Date")
  expect_equal(d$cod_cobrade, c("14110", "14110", "14120"))
})

test_that("ler_atlas lê a base do Atlas Digital", {
  d <- suppressMessages(ler_atlas(arq_exemplo("atlas_exemplo.csv")))
  expect_true(all(d$fonte == "atlas"))
  expect_true(all(d$tipo_arquivo == "atlas"))
  expect_equal(nrow(d), 27)
  expect_true(all(d$cod_ibge %in% desastresR:::tabela_municipios()$cod_ibge))
  expect_true(all(d$cod_cobrade %in% listar_tipos_desastre()$cod_cobrade))
  expect_true(any(d$mortos > 0))
  expect_true(any(d$prejuizo_publico > 0))
  expect_true(any(d$prejuizo_privado > 0))
  expect_equal(d$data_evento[d$protocolo == "RS-F-4306809-12100-20240501"], as.Date("2024-05-01"))
})

test_that("ler_s2id erra com mensagem clara em arquivo sem cabeçalho ou inexistente", {
  expect_error(ler_s2id("arquivo_que_nao_existe.csv"), class = "desastresR_arquivo")
  tmp <- tempfile(fileext = ".csv")
  writeLines(c("a;b;c", "1;2;3"), tmp)
  expect_error(ler_s2id(tmp), class = "desastresR_arquivo")
  writeLines(c("x", "y"), tmp)
  expect_error(ler_s2id(tmp, tipo_arquivo = "danos_informados"), class = "desastresR_arquivo")
})
