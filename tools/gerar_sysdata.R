# Gera R/sysdata.rda (dados internos do pacote) a partir de
# tools/municipios_ibge.tsv, que por sua vez vem da API de localidades do IBGE
# (ver tools/gerar_municipios.py).
#
# Uso: Rscript tools/gerar_sysdata.R
municipios_ibge <- read.delim("tools/municipios_ibge.tsv", colClasses = "character",
                              encoding = "UTF-8", check.names = FALSE)
stopifnot(nrow(municipios_ibge) >= 5570,
          identical(names(municipios_ibge),
                    c("cod_ibge", "municipio", "uf", "chave", "chave_sem_artigos")),
          all(nchar(municipios_ibge$cod_ibge) == 7))
save(municipios_ibge, file = "R/sysdata.rda", compress = "xz", version = 2)
cat("R/sysdata.rda:", nrow(municipios_ibge), "municípios\n")
