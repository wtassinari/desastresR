# Script to validate actual S2iD downloads (run on a computer in Brazil)
#
# Each block downloads from the portal https://s2id.mi.gov.br and filters the data.
# Comments provide the expected result; run with source("script_teste2.R").
library(desastresR)
verificar_fontes("s2id")   # should return "Fonte respondeu normalmente."

# 1. Query the reference table of disaster types / COBRADE codes
desastres <- listar_tipos_desastres()
listar_tipos_desastres(grupo = "Hidrológico")
listar_tipos_desastres(categoria = "Natural", grupo = "Geológico")

# 2. First run: downloads the period, assembles the database, and saves it to the cache (.rds)
df_rj_hidro <- baixar_desastres(
  data_inicio = "2024-01-01",
  data_fim    = "2024-09-30",
  uf          = "RJ",
  grupo       = "Hidrológico"
)

# 3. Subsequent queries for the same period: read directly from the cache (.rds) and filter quickly
df_rj_inund <- baixar_desastres(
  data_inicio = "2024-01-01",
  data_fim    = "2024-09-30",
  uf          = "RJ",
  tipo        = "Inundações"
)

df_cobrade <- baixar_desastres(
  data_inicio = "2024-05-01",
  data_fim    = "2024-09-30",
  uf          = c("RJ", "SP"),
  cod_cobrade = "12100"
)

df_oficial <- baixar_desastres(
  data_inicio         = "2024-01-01",
  data_fim            = "2024-09-30",
  cod_cobrade_oficial = "1.2.1.0.0"
)

# 4. Combining taxonomy filters and municipality (name or IBGE code)
df_mun <- baixar_desastres(
  data_inicio = "2023-01-01",
  data_fim    = "2024-12-31",
  uf          = "RJ",
  municipio   = "Petrópolis",
  categoria   = "Natural",
  grupo       = "Geológico",
  subgrupo    = "Movimento de massa"
)

df_mun2 <- baixar_desastres(
  data_inicio = "2023-01-01",
  data_fim    = "2024-12-31",
  uf          = "RJ",
  municipio   = "Petrópolis",
  categoria   = "Natural"
)

df_mun3 <- baixar_desastres(
  data_inicio = "2022-01-01",
  data_fim    = "2024-12-31",
  uf          = "RS",
  municipio   = "Porto Alegre",
  grupo       = "Hidrológico"
)


# 5. Ignoring the cache or forcing a new download / reprocessing
df_sem_cache <- baixar_desastres(
  data_inicio = "2024-01-01",
  data_fim    = "2024-09-30",
  uf          = "RJ",
  grupo       = "Hidrológico",
  usar_cache  = FALSE
)

df_atualizado <- baixar_desastres(
  data_inicio  = "2024-01-01",
  data_fim     = "2024-09-30",
  uf           = "RJ",
  grupo        = "Hidrológico",
  sobrescrever = TRUE
)

df_geral <- baixar_desastres(
  data_inicio  = "2024-01-01",
  data_fim     = "2024-09-30",
  uf           = "RJ"
)

# 6. Inspect the types present in a data.frame already returned
listar_tipos_desastres(df = df_rj_hidro)
