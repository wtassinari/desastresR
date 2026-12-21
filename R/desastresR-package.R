#' desastresR: Brazilian disaster records
#'
#' The `desastresR` package downloads, standardizes, caches, and filters
#' Brazilian disaster records by municipality. The primary source is the
#' Integrated System of Information on Disasters (S2iD), maintained by the
#' National Secretariat for Protection and Civil Defense (Sedec/MIDR). The complementary
#' source is the Brazilian Digital Atlas of Disasters (Atlas Digital).
#'
#' The design follows the queimadasR package's philosophy: simple functions, with few
#' arguments and names in Portuguese. Downloaded data are stored in a local cache
#' (Parquet files queried via DuckDB), so repeated queries
#' do not download anything again.
#'
#' ## Main functions
#'
#' - [baixar_desastres()]: downloads (if necessary), standardizes, and filters the records.
#' - [listar_tipos_desastre()]: COBRADE classification used in the `tipo` filter.
#' - [atualizar_base_desastres()]: updates the local cache and records the last update date.
#' - [baixar_s2id()]: direct download of an S2iD report (used by [baixar_desastres()]).
#' - [listar_tipos_desastres()]: COBRADE table, or disaster types present in a data.frame.
#' - [filtrar_desastres_df()], [filtrar_periodo_df()], and [preparar_microdados_s2id()]:
#'   filter and clean a data.frame of records already loaded.
#' - [ler_s2id()] and [ler_atlas()]: read manually exported files from the portals.
#' - [info_base_desastres()]: shows what is in the local cache.
#'
#' ## Important warning
#'
#' S2iD records disasters that have submitted requests for federal recognition.
#' **Absence of a record does not mean absence of an event.**
#'
#' @keywords internal
"_PACKAGE"

#' @importFrom stats setNames
#' @importFrom utils head tail txtProgressBar setTxtProgressBar
#' @importFrom methods is
NULL
