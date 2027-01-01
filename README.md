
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
  data_inicio = "2015-01-01",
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


## Other examples

```r
# spatial points (SIRGAS 2000)
pontos <- baixar_desastres("2024-05-01", "2024-05-31", uf = "RS", formato = "sf")

# update the cache and view the date of the last update
atualizar_base_desastres("2023-01-01", "2024-12-31")
ultima_atualizacao()

# filters by COBRADE classification level
hidro <- baixar_desastres("2024-01-01", "2024-12-31", uf = "RJ", grupo = "Hidrológico")
g121  <- baixar_desastres("2024-05-01", "2024-09-30", uf = c("RJ", "SP"), cod_cobrade = "12100")
ofic  <- baixar_desastres("2024-01-01", "2024-09-30", cod_cobrade_oficial = "1.2.1.0.0")
petr  <- baixar_desastres("2022-01-01", "2024-12-31", uf = "RJ", municipio = "Petrópolis",
                          categoria = "Natural", subgrupo = "Movimento de massa")

# ignore the cache or force a new download
sem_cache <- baixar_desastres("2024-01-01", "2024-09-30", uf = "RJ", usar_cache = FALSE)
novo      <- baixar_desastres("2024-01-01", "2024-09-30", uf = "RJ", sobrescrever = TRUE)

# disaster types (COBRADE) accepted in the filter
listar_tipos_desastre(grupo = "Hidrológico")
listar_tipos_desastres()          # plural version; with a data.frame, lists the types present in it
```


## Download: current status of the sources

Tests performed on December 16, 2026 showed that:

- S2iD (<https://s2id.mi.gov.br/paginas/relatorios/>) is a JSF
  application (Mojarra + PrimeFaces) **without a stable file URL**:
  reports are generated on demand through a form, with a session, and
  the page changes without notice;
- S2iD **blocks connections from outside Brazil** (HTTP 403, “Access
  blocked by geographic location”);
- the Atlas Digital (<https://atlasdigital.mdr.gov.br/>) is also a JSF
  application and does not provide a file URL: the database is exported
  through the portal interface.

Automatic S2iD downloads (`baixar_s2id()`, used by `baixar_desastres()`)
**reproduce a click on “Export CSV”**: they open the page, retain the
session and `javax.faces.ViewState`, fill in the dates for the period,
and submit the form. This works from a computer in Brazil. The form
structure was checked against the portal’s actual HTML (a Web Archive
snapshot from March 14, 2026, saved in `inst/extdata/`), and the full
flow is tested with a simulated network
(`tests/testthat/test-s2id-download.R`).

If the portal changes or the download fails, the error explains why, the
package saves the received page in `cache/debug/`, and you can export
the file in your browser and pass it to the package:

``` r
verificar_fontes()   # indicates whether the portal is accessible from your computer

# 1. open https://s2id.mi.gov.br/paginas/relatorios/ in your browser
# 2. under "Relatório Gerencial - Danos informados" ("Reported damages" report), select the period (up to 365 days) and click "Export CSV"
# 3. read the file:
rs <- baixar_desastres("2024-05-01", "2024-05-31", uf = "RS", arquivos = "~/Downloads/s2id_danos.csv")

# or just read it without saving to the cache:
d <- ler_s2id("~/Downloads/s2id_danos.csv")
```

Periods longer than 365 days are automatically divided into smaller
windows. Each window is cached; repeated queries do not download it
again.

### Filtering data frames already loaded

If you already have the database in a `data.frame` (an S2iD export, the
aggregated `s2id_master` database from Zenodo, or a `tibble` returned by
the package), use `filtrar_desastres_df()`, `filtrar_periodo_df()`, and
`preparar_microdados_s2id()`:

``` r
m <- utils::read.csv("s2id_master_2013_2025.csv", stringsAsFactors = FALSE)
filtrar_desastres_df(m, uf = "RJ", municipio = "Petrópolis", grupo = "Geológico")
filtrar_periodo_df(m, "2024-05-01", "2024-05-31", coluna_data = "dt")
preparar_microdados_s2id(m)          # removes total rows and duplicates
listar_tipos_desastres(m)            # types present and their counts
```

The reports read by the package are:

- **Reported damages**: contains the event date (extracted from the
  protocol), process status, and human and material damage and losses.
  This is the recommended report for filtering by period (default).
- **Granted recognitions**: contains decrees, ordinances, the Official
  Gazette (DOU), and status (SE/ECP), but **does not contain the event
  date**; these records are excluded from queries by period.
- **Current recognitions**: ongoing validity periods (manual read only).
- **Atlas Digital**: Atlas database export (`ler_atlas()`).

The sample files in `inst/extdata/` follow the S2iD export format, but
their records are **fictional** (the column names, Latin-1 encoding, `;`
separator, and “Total de …” footer are real).

## Limitations

> **Caution: S2iD depends on federal recognition.** S2iD only records
> events for which a request for federal recognition was made (state of
> emergency or state of public calamity). A local disaster, or a record
> for which recognition was never requested, may not appear. **Absence
> of a record does not mean absence of an event.** For older periods,
> the Atlas Digital database (since 1991) supplements S2iD.

Other limitations:

- The event date in the Reported damages report comes from the protocol
  number (`UF-F-IBGE-COBRADE-AAAAMMDD`). When the date cannot be read,
  the package uses the date the record was entered in the system and
  warns the user.
- S2iD data are reviewed by public defenders and may change between
  queries. Use `atualizar = "sempre"` or `forcar = TRUE` to download
  again.
- Municipality filters use the IBGE municipality table (7-digit code).
  Municipalities created or abolished after the table version may not be
  recognized by name; in that case, use the code.
- Records with `status_processo = "Registro"` have not yet been analyzed
  and may never become recognitions. Filter them out if necessary.

## Vignette

The `vignette("enchentes_rs_2024")` vignette shows how to aggregate the
2024 floods in Rio Grande do Sul by municipality and month.

## Documentation

- Reference site (all functions, articles, and changelog):
  <https://wtassinari.github.io/desastresR/>
- In R: `?baixar_desastres`, `?listar_tipos_desastre`, and
  `vignette("enchentes_rs_2024")`
- Version history: [NEWS.md](NEWS.md)

## How to cite

When using `desastresR` in publications, cite the package. The version
cited is identified by the Zenodo DOI for the release:

``` r
citation("desastresR")
```

Or, in text: Tassinari, W. (2026). *desastresR: downloading,
standardizing, and filtering Brazilian disaster records (S2iD and Atlas
Digital)*. R package, version 0.2.0.
<https://github.com/wtassinari/desastresR>.

Also cite the original data sources: S2iD (Sedec/MIDR) and the Brazilian
Digital Atlas of Disasters (MDR).

## Contributing

Suggestions, issue reports, and code contributions are welcome on the
[Issues page](https://github.com/wtassinari/desastresR/issues). See the
[contributing guide](CONTRIBUTING.md) and the [code of
conduct](CODE_OF_CONDUCT.md). This project follows the Contributor
Covenant.

## Credits

S2iD and Atlas Digital data are public and are the responsibility of the
National Secretariat for Protection and Civil Defense (Sedec/MIDR). The
COBRADE classification follows Normative Instruction No. 1/2012. This
package only downloads, standardizes, and filters these data.

## License

MIT © Wagner Tassinari (UFRRJ). See the [LICENSE.md](LICENSE.md) file.
