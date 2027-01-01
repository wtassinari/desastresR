
# desastresR

<img src="man/figures/logo.png" align="right" width="180" alt="sticker do pacote desastresR" />

<!-- badges: start -->
[![R-CMD-check](https://img.shields.io/badge/R--CMD--check-pending-lightgrey.svg)](https://github.com/wtassinari/desastresR/actions)
[![pkgdown](https://img.shields.io/badge/docs-pkgdown-blue.svg)](https://wtassinari.github.io/desastresR/)
[![Version](https://img.shields.io/github/v/release/wtassinari/desastresR?include_prereleases&label=Version&color=blue)](https://github.com/wtassinari/desastresR/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)
[![Lifecycle: experimental](https://img.shields.io/badge/lifecycle-experimental-orange.svg)](https://lifecycle.r-lib.org/articles/stages.html#experimental)
<!-- Zenodo DOI: after publishing the first release and connecting the repository to Zenodo,
     replace 10.5281/zenodo.XXXXXXX with your DOI and uncomment the two lines below.
[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.XXXXXXX.svg)](https://doi.org/10.5281/zenodo.XXXXXXX)
-->
<!-- badges: end -->

> **Full documentation:** [https://wtassinari.github.io/desastresR/](https://wtassinari.github.io/desastresR/)

`desastresR` makes it easy to access, clean, and analyze official disaster records in Brazil at the municipality level. Built with the same philosophy as [`queimadasR`](https://github.com/wtassinari/queimadasR), it combines simple functions with fast local storage, so you can spend less time managing files and more time on data analysis.

### Why use `desastresR`?

* **Simple workflow:** Download, standardize, cache, and filter records in a single function call (`baixar_desastres()`).
* **Flexible filtering:** Query by date range, state (`UF`), municipality (name or IBGE code), and disaster type using Brazil's official **COBRADE** classification.
* **Fast local cache:** Stores downloaded data as **Parquet** files queried via **DuckDB**, avoiding repeated downloads.
* **Analysis-ready output:** Returns clean data frames (`tibble`) or spatial objects (`sf`) ready for mapping and statistical modeling.

### Data Sources

The package integrates two official public databases maintained by Brazil's National Secretariat for Protection and Civil Defense (Sedec/MIDR):

| Source | Description | Coverage | Role in Package |
| :--- | :--- | :--- | :--- |
| [**S2iD**](https://s2id.mi.gov.br/) *(Integrated System of Information on Disasters)* | Official event records submitted with requests for federal recognition (State of Emergency / Public Calamity). | Since 2013 | Primary source |
| [**Brazilian Digital Atlas of Disasters**](https://atlasdigital.mdr.gov.br/) *(Atlas Digital, MDR)* | Consolidated historical database of disasters by municipality. | Since 1991 | Complementary source |

## Installation

``` r
# install.packages("remotes")
remotes::install_github("wtassinari/desastresR")
```

The package depends on `duckdb`, `sf`, `geobr`, `httr2`, `rvest`,
`readxl`, and `tibble`.

## Quick start

``` r
library(desastresR)

# floods, flash floods, and urban flooding in RS between May and June 2024
rs <- baixar_desastres(data_inicio = "2024-05-01", data_fim = "2024-06-30",
                       uf = "RS", tipo = c("Inundações", "Enxurradas", "Alagamentos"))

# municipality by name (accents and case do not matter) or by IBGE code
encantado <- baixar_desastres("2024-05-01", "2024-12-31", municipio = c("Encantado", "4306809"))

```

### Accepted filters

| Argument                     | Accepted values                                                                                                                                                       |
|------------------------------|-----------------------------------------------------------------------------------------------------------------------------------------------------------------------|
| `data_inicio`, `data_fim`    | `Date` or `"YYYY-MM-DD"` text (the date is the event date)                                                                                                            |
| `uf`                         | abbreviation (`"RS"`), name (`"Rio Grande do Sul"`), or IBGE code (`43`); multiple values                                                                             |
| `municipio`                  | name (`"Sao Sebastiao do Cai"`) or 7-digit IBGE code (`"4319505"`); multiple values                                                                                   |
| `tipo`                       | name (`"Enxurradas"`), COBRADE code (`"12200"` or `"1.2.2.0.0"`), prefix (`"12"` = the entire Hydrological group), group (`"Hidrológico"`), or keyword (`"enchente"`) |
| `categoria`                  | `"Natural"` or `"Tecnológico"`                                                                                                                                        |
| `grupo`                      | `"Geológico"`, `"Hidrológico"`, `"Meteorológico"`, `"Climatológico"`, … (accepts partial matches, such as `"hidro"`)                                                  |
| `subgrupo`                   | `"Movimento de massa"`, `"Inundação"`, `"Tempestade"`, …                                                                                                              |
| `cod_cobrade`                | 5-digit COBRADE code (`"12100"`) or prefix (`"12"`)                                                                                                                   |
| `cod_cobrade_oficial`        | COBRADE code in the official format (`"1.2.1.0.0"`)                                                                                                                   |
| `usar_cache`, `sobrescrever` | `FALSE` / `TRUE` repeat the download, even if the period is already in the cache                                                                                      |

Type filters (`tipo`, `categoria`, `grupo`, `subgrupo`, `cod_cobrade`,
`cod_cobrade_oficial`) combine with one another: within each argument,
the union of values is used; across arguments, the intersection is used.
Each accepts multiple values. An impossible combination (for example,
`grupo = "Hidrológico"` with `tipo = "Deslizamentos"`) produces a clear
error.

### Returned columns

`id_registro`, `fonte`, `tipo_arquivo`, `cod_ibge`, `municipio`, `uf`,
`cod_cobrade`, `tipo_desastre`, `categoria`, `grupo`, `subgrupo`,
`data_evento`, `data_registro`, `data_reconhecimento`, `data_vigencia`,
`situacao` (SE/ECP), `status_processo`, `populacao`, `mortos`,
`feridos`, `enfermos`, `desabrigados`, `desalojados`, `desaparecidos`,
`outros_afetados`, `afetados`, `moradias_danificadas`,
`moradias_destruidas`, `danos_instalacoes_publicas`,
`danos_materiais_valor`, `prejuizo_publico`, `prejuizo_privado`,
`prejuizo_economico`, `protocolo`, `numero_decreto`, `numero_portaria`,
`numero_dou`, `processo`, `longitude`, `latitude`, `origem_coordenada`,
`arquivo_origem` and `data_atualizacao`.

### Coordinates

S2iD and Atlas reports provide the municipality, but not the event
coordinates. When the source does not provide coordinates, the package
uses the **municipality centroid** (IBGE, via `geobr`) and marks this in
the `origem_coordenada` column with `"centroide_municipio_geobr"`. If
the source provided coordinates, they would have `"fonte"`. When the
municipality cannot be identified, the coordinate remains `NA` and the
package warns the user: it never invents a coordinate.


## Disaster types

Before filtering by disaster type, you can inspect the valid **COBRADE** values (Normative Instruction No. 1/2012) supported by the package or summarize what is already inside a loaded table:

```r
# List COBRADE disaster types accepted in a given group
types <- listar_tipos_desastre(grupo = "Hidrológico")
types

# Plural version: lists all supported types, or the types (and counts) present in a data.frame
all_types <- listar_tipos_desastres()
all_types
```

## Source options

Use `fonte` in `baixar_desastres()` to choose which official database to query (or combine both in a single call):

```r
# 1. S2iD only (default): recent events with federal recognition requests (since 2013)
s2id_only <- baixar_desastres(
  data_inicio = "2015-01-01",
  data_fim    = "2024-12-31",
  uf          = "RS",
  fonte       = "s2id"
)

# 2. Atlas Digital only: consolidated historical series (since 1991)
atlas_only <- baixar_desastres(
  data_inicio = "2000-01-01",
  data_fim    = "2024-12-31",
  uf          = "RS",
  fonte       = "atlas"
)

# 3. Both sources combined: merge S2iD and Atlas records in one table
both_sources <- baixar_desastres(
  data_inicio = "2015-01-01",
  data_fim    = "2024-12-31",
  uf          = "RS",
  fonte       = c("atlas", "s2id")
)
```


## Spatial objects

Pass `formato = "sf"` to `baixar_desastres()` to return an `sf` object in **SIRGAS 2000** (ready for spatial joins, CRS transformations, and mapping)[cite: 4].

```r
library(sf)
library(ggplot2)
library(geobr)

# 1. Spatial points (SIRGAS 2000) for a single state and period
pontos <- baixar_desastres(
  data_inicio = "2024-05-01",
  data_fim    = "2024-05-31",
  uf          = "RS",
  formato     = "sf"
)

# 2. Check CRS and coordinate provenance
st_crs(pontos)
table(pontos$origem_coordenada, useNA = "ifany")

# 3. Drop empty geometries (if any) and reproject to SIRGAS 2000 / UTM zone 22S
pontos_validos <- pontos[!st_is_empty(pontos), ]
pontos_proj    <- st_transform(pontos_validos, crs = 31982)

# 4. Quick base R map of affected locations
plot(st_geometry(pontos_proj), pch = 16, cex = 0.7, main = "RS - May 2024")

# 5. State outline + points colored by disaster type (same CRS)
rs_borda <- geobr::read_state(code_state = "RS", year = 2020, showProgress = FALSE) |>
  st_transform(crs = st_crs(pontos_proj))

ggplot() +
  geom_sf(
    data = rs_borda,
    fill = "grey96",
    color = "grey25",
    linewidth = 0.6
  ) +
  geom_sf(
    data = pontos_proj,
    aes(color = tipo_desastre),
    size = 2.4,
    alpha = 0.85
  ) +
  scale_color_brewer(palette = "Set1", name = "Disaster type") +
  labs(
    title = "RS — Disaster records by type",
    subtitle = "Aligned to pontos_proj CRS (SIRGAS 2000 / UTM 22S)"
  ) +
  theme_minimal()
```

## Managing the local cache

`desastresR` caches downloaded records locally (stored as **Parquet** files and queried via **DuckDB**) to avoid repeated downloads.

### Updating and bypassing the cache

Use `atualizar_base_desastres()` to refresh a specific period, or pass `usar_cache` / `sobrescrever` inside `baixar_desastres()` to control how a single query interacts with the cache:

```r
# Update the local cache for a specific window and check the last update date
atualizar_base_desastres("2023-01-01", "2024-12-31")
ultima_atualizacao()

# Bypass the local cache for this query only
sem_cache <- baixar_desastres("2024-01-01", "2024-09-30", uf = "RJ", usar_cache = FALSE)

# Force a new download and overwrite the cached period
novo <- baixar_desastres("2024-01-01", "2024-09-30", uf = "RJ", sobrescrever = TRUE)
```

### Clearing cached data generated by `desastresR`

```r
# Locate the default cache directory used by desastresR
cache_dir <- tools::R_user_dir("desastresR", which = "cache")
cache_dir

# List all cached files (e.g., raw downloads, Parquet/DuckDB files, and debug HTMLs)
list.files(cache_dir, recursive = TRUE)

# Remove only failed-download HTML debug pages (keeps downloaded/imported data intact)
unlink(file.path(cache_dir, "brutos", "debug"), recursive = TRUE, force = TRUE)

# Remove ALL cached desastresR data (it will be rebuilt from scratch on the next query)
unlink(cache_dir, recursive = TRUE, force = TRUE)

```

## Download: current status of the sources

Automatic downloads work best as a convenience layer, not a guarantee, because both official portals rely on session-based web forms rather than static CSV URLs.

### What to expect from each portal

* **S2iD** (`https://s2id.mi.gov.br/paginas/relatorios/`): JSF app (Mojarra + PrimeFaces) without a stable file URL; layouts can change without notice and connections outside Brazil can be blocked (HTTP 403).
* **Atlas Digital** (`https://atlasdigital.mdr.gov.br/`): Also JSF-based; consolidated updates are exported through the portal interface and supplied via `arquivos`.
* **How `baixar_s2id()` works**: Reproduces an **Export CSV** click (session, `javax.faces.ViewState`, and period fields) when accessed from Brazil.

### Example: most recent data (all UFs and all disaster types) 

Omitting `uf` and COBRADE filters queries all states and all disaster types in the window. Because recent windows can return an HTML error/session page instead of a CSV, check portal reachability first and keep a manual export fallback ready[cite: 4]:

```r
# 1. Check whether the portals are reachable from your network
verificar_fontes()

# 2. Try automatic download (all UFs, all COBRADE types, Dec 1–31, 2026)
dez_2026 <- baixar_desastres(
  data_inicio = "2026-12-01",
  data_fim    = "2026-12-31"
)

# 3. Manual fallback if the portal blocks or changes the form:
#    - Open [https://s2id.mi.gov.br/paginas/relatorios/](https://s2id.mi.gov.br/paginas/relatorios/) in your browser
#    - Under "Relatório Gerencial - Danos informados", set 01/12/2026 to 31/12/2026
#      (leave UF and disaster filters open for all records) and click "Export CSV"
#    - Load into the package cache:
dez_2026 <- baixar_desastres(
  data_inicio = "2026-12-01",
  data_fim    = "2026-12-31",
  arquivos    = "~/Downloads/Danos_Informados.csv"
)

# Or read directly without caching:
d_raw <- ler_s2id("~/Downloads/Danos_Informados.csv")
```


### Key caveats to keep in mind

- **Temporal & revision caveats**
  - **Event dates:** In *Reported damages*, dates are extracted from the protocol number (`UF-F-IBGE-COBRADE-AAAAMMDD`); if unreadable, the package falls back to the system entry date with a warning.
  - **Pending processes:** Rows with `status_processo == "Registro"` have not yet been analyzed and may never be recognized — filter them out if you only want approved events.
  - **Post-query revisions:** S2iD records are reviewed and can change over time; refresh affected periods with `sobrescrever = TRUE` (or `atualizar = "sempre"` / `forcar = TRUE`, depending on your version).
  - **Recent automated downloads:** Very recent windows may fail to download automatically (due to session-based portal forms, blocking outside Brazil, or pending publication). In those cases, export the CSV directly from the S2iD portal and pass it to `ler_s2id()` or `baixar_desastres(..., arquivos = ...)`.
- **Spatial & matching caveats**
  - **Municipality codes:** Name matching relies on the bundled IBGE 7-digit municipality table; if a municipality was created or abolished after that table version, filter by IBGE code instead.
  - **Approximate locations:** Coordinates default to IBGE municipality centroids (`origem_coordenada = "centroide_municipio_geobr"`) rather than exact incident sites, and unmatched municipalities stay `NA`.


### ⚠️ Limitations

- **S2iD depends on federal recognition:** S2iD only records events for which a request for federal recognition was made (State of Emergency — *SE*, or State of Public Calamity — *ECP*). Local disasters without a federal request may not appear, so **absence of a record does not mean absence of an event**. For older periods, the Atlas Digital (since 1991) supplements S2iD.
- **Event dates & pending processes:** In *Reported damages*, event dates are extracted from the protocol number (`UF-F-IBGE-COBRADE-AAAAMMDD`); if unreadable, the package falls back to the system entry date with a warning. Records with `status_processo = "Registro"` have not yet been analyzed and may never become recognitions.
- **Post-query revisions:** S2iD records are reviewed by public defenders and can change between queries. Use `sobrescrever = TRUE` (or `atualizar = "sempre"` / `forcar = TRUE`, depending on your version) to download again.
- **Portal constraints & recent data:** Both S2iD and Atlas Digital are session-based JSF applications without stable CSV URLs, and S2iD blocks connections from outside Brazil (HTTP 403). Very recent windows may fail during automatic download — in those cases, export the CSV directly from the portal and pass it to `ler_s2id()` or `baixar_desastres(..., arquivos = ...)`.
- **Municipality matching & approximate coordinates:** Municipality filters rely on the bundled IBGE 7-digit table (use the code for municipalities created/abolished after that table version). When the source does not provide coordinates, the package defaults to the IBGE municipality centroid (`origem_coordenada = "centroide_municipio_geobr"`).

## 🙏 Acknowledgements

We thank the National Secretariat for Protection and Civil Defense (Sedec) of the Ministry of Integration and Regional Development (MIDR) for maintaining and making S2iD and the Brazilian Digital Atlas of Disasters publicly available. We also acknowledge the historical technical cooperation between the World Bank and the Federal University of Santa Catarina (Ceped/UFSC) in the development of the Atlas, as well as the IBGE and `geobr` contributors for the municipal reference data.

## 📚 How to cite

> **Important:** When publishing results derived from `desastresR`, **primarily cite Sedec/MIDR (S2iD and Atlas Digital)** as the data sources — the package is only a client for downloading, standardizing, caching, and filtering published data. Cite `desastresR` alongside them to document software reproducibility.

### 1. Primary data sources (S2iD & Atlas Digital — Sedec/MIDR)

- **ABNT:** BRASIL. Ministério da Integração e do Desenvolvimento Regional (MIDR). Secretaria Nacional de Proteção e Defesa Civil (Sedec). **Sistema Integrado de Informações sobre Desastres (S2iD)**. Brasília: Sedec/MIDR, [2026]. Disponível em: https://s2id.mi.gov.br/paginas/relatorios/. Acesso em: 1 jan. 2027.
- **ABNT (Atlas Digital):** BRASIL. Ministério da Integração e do Desenvolvimento Regional (MIDR). Secretaria Nacional de Proteção e Defesa Civil (Sedec). **Atlas Digital de Desastres no Brasil**. Brasília: Sedec/MIDR, [2026]. Disponível em: https://atlasdigital.mdr.gov.br/. Acesso em: 1 jan. 2027.
- **Description:** National Secretariat for Protection and Civil Defense (Sedec/MIDR). S2iD — Integrated System of Information on Disasters (https://s2id.mi.gov.br/paginas/relatorios/) and Brazilian Digital Atlas of Disasters (https://atlasdigital.mdr.gov.br/).
- **BibTeX:**

```bibtex
@misc{midr_s2id,
  title        = {S2iD: Sistema Integrado de Informa{\c{c}}{\~o}es sobre Desastres},
  author       = {{Brasil. Minist{\'e}rio da Integra{\c{c}}{\~a}o e do Desenvolvimento Regional (MIDR). Secretaria Nacional de Prote{\c{c}}{\~a}o e Defesa Civil (Sedec)}},
  year         = {2026},
  url          = {[https://s2id.mi.gov.br/paginas/relatorios/](https://s2id.mi.gov.br/paginas/relatorios/)},
  note         = {Sedec/MIDR}
}

@misc{midr_atlas_digital,
  title        = {Atlas Digital de Desastres no Brasil},
  author       = {{Brasil. Minist{\'e}rio da Integra{\c{c}}{\~a}o e do Desenvolvimento Regional (MIDR). Secretaria Nacional de Prote{\c{c}}{\~a}o e Defesa Civil (Sedec)}},
  year         = {2026},
  url          = {[https://atlasdigital.mdr.gov.br/](https://atlasdigital.mdr.gov.br/)},
  note         = {Sedec/MIDR}
}
```

### 2. Software package (`desastresR`)

```bibtex
@Manual{desastresR,
  title       = {desastresR: Downloading, Standardizing, and Filtering Brazilian Disaster Records (S2iD and Atlas Digital)},
  author      = {Wagner Tassinari et al.},
  year        = {2026},
  note        = {R package version 0.2.0},
  url         = {[https://github.com/wtassinari/desastresR](https://github.com/wtassinari/desastresR)},
  institution = {Fundação Oswaldo Cruz e Universidade Federal Rural do Rio de Janeiro}
}
```

<p align="center"><img src="man/figures/logo.png" width="220" alt="desastresR sticker"/></p>