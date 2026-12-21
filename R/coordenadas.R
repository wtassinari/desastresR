# Location: source coordinates or municipality centroid (geobr) -----------

ORIGEM_CENTROIDE <- "centroide_municipio_geobr"
ORIGEM_FONTE <- "fonte"

#' Municipality centroids in Brazil (geobr)
#'
#' Calculates the centroid (geometric midpoint) of IBGE municipality polygons
#' downloaded through the 'geobr' package, in SIRGAS 2000 (EPSG:4674). The result
#' is saved in the cache and is used when the disaster source does not provide
#' coordinates.
#'
#' @param uf Filters by state (UF) abbreviation. `NULL` returns all.
#' @param cache_dir Cache directory.
#' @param forcar Download again, ignoring the cache.
#' @return A `data.frame` with `cod_ibge`, `uf`, `municipio`, `longitude`, and `latitude`.
#' @export
#' @examples
#' \donttest{
#' c <- centroides_municipios(uf = "RJ")
#' head(c)
#' }
centroides_municipios <- function(uf = NULL, cache_dir = NULL, forcar = FALSE) {
  # allows injecting a table (used in tests)
  injetado <- getOption("desastresR.centroides", NULL)
  if (!is.null(injetado)) {
    tab <- injetado
  } else {
    cache_dir <- diretorio_cache(cache_dir)
    arq <- file.path(cache_dir, "centroides", "centroides_municipios.rds")
    if (file.exists(arq) && !forcar) {
      tab <- readRDS(arq)
    } else {
      tab <- baixar_centroides_geobr()
      saveRDS(tab, arq)
    }
  }
  if (!is.null(uf)) {
    uf <- normalizar_uf(uf)
    tab <- tab[tab$uf %in% uf, , drop = FALSE]
  }
  rownames(tab) <- NULL
  tab
}

baixar_centroides_geobr <- function() {
  anos <- c(2022, 2021, 2020, 2019, 2018)
  mun <- NULL
  ultimo_erro <- NULL
  for (a in anos) {
    mun <- tryCatch(
      geobr::read_municipality(code_muni = "all", year = a, simplified = TRUE, showProgress = FALSE),
      error = function(e) { ultimo_erro <<- e; NULL })
    if (!is.null(mun)) break
  }
  if (is.null(mun)) {
    erro("desastresR_geobr", paste(
      "N\u00e3o foi poss\u00edvel baixar os munic\u00edpios do IBGE via geobr.",
      "Verifique a conex\u00e3o com a internet ou, se preferir, informe `centroide = FALSE` em baixar_desastres().",
      if (!is.null(ultimo_erro)) paste0("Erro do geobr: ", conditionMessage(ultimo_erro)) else ""))
  }
  geom <- sf::st_geometry(mun)
  cent <- suppressWarnings(sf::st_centroid(geom))
  ll <- sf::st_coordinates(cent)
  tab <- data.frame(
    cod_ibge = as.character(mun$code_muni),
    uf = as.character(mun$abbrev_state),
    municipio = as.character(mun$name_muni),
    longitude = ll[, 1],
    latitude = ll[, 2],
    stringsAsFactors = FALSE
  )
  tab[!is.na(tab$cod_ibge), , drop = FALSE]
}

# Joins coordinates to records, indicating the origin of each.
#
# * If the record already contains longitude/latitude from the source, uses those ("fonte").
# * If not, uses the municipality centroid from geobr ("centroide_municipio_geobr").
# * If the municipality cannot be identified, leaves NA and warns. Never invents
#   a coordinate.
adicionar_coordenadas <- function(dados, centroide = TRUE, cache_dir = NULL) {
  n <- nrow(dados)
  dados$origem_coordenada <- as.character(dados$origem_coordenada)
  dados$longitude <- as.numeric(dados$longitude)
  dados$latitude <- as.numeric(dados$latitude)
  if (n == 0) return(dados)
  tem_fonte <- !is.na(dados$longitude) & !is.na(dados$latitude)
  dados$origem_coordenada[tem_fonte] <- ORIGEM_FONTE
  precisa <- !tem_fonte & !is.na(dados$cod_ibge)
  if (!centroide) {
    dados$origem_coordenada[!tem_fonte] <- NA_character_
    return(dados)
  }
  if (any(precisa)) {
    cen <- tryCatch(centroides_municipios(cache_dir = cache_dir),
                    error = function(e) {
                      aviso(paste("N\u00e3o foi poss\u00edvel obter o centroide dos munic\u00edpios;",
                                  "os registros ficaram sem coordenada.", conditionMessage(e)))
                      NULL
                    })
    if (!is.null(cen)) {
      i <- match(dados$cod_ibge[precisa], cen$cod_ibge)
      dados$longitude[precisa] <- cen$longitude[i]
      dados$latitude[precisa] <- cen$latitude[i]
      achou <- precisa & !is.na(dados$longitude)
      dados$origem_coordenada[achou] <- ORIGEM_CENTROIDE
    }
  }
  n_sem <- sum(is.na(dados$longitude) | is.na(dados$latitude))
  if (n_sem > 0) {
    aviso(sprintf(paste(
      "%d de %d registro(s) ficaram sem coordenada (munic\u00edpio n\u00e3o identificado).",
      "Eles continuam no resultado; em `formato = \"sf\"` aparecem com geometria vazia."), n_sem, n))
  }
  dados
}

# Converts the tibble to an sf object (points in SIRGAS 2000).
para_sf <- function(dados, crs = 4674) {
  sem <- is.na(dados$longitude) | is.na(dados$latitude)
  geom <- sf::st_sfc(lapply(seq_len(nrow(dados)), function(i) {
    if (sem[i]) sf::st_point() else sf::st_point(c(dados$longitude[i], dados$latitude[i]))
  }), crs = crs)
  sf::st_sf(dados, geometry = geom, crs = crs)
}
