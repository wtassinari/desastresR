# desastresR 0.2.0

## Actual S2iD download

* `baixar_s2id()` rewritten: reproduces clicking "Export CSV"/"Export XLS" in the portal
  (GET of the page, POST of the JSF form with ViewState, session, and period
  dates). Dates use the field name without the `_input` suffix
  (PrimeFaces Calendar).
* Fix for the `tokenize(css)` error: XPath selectors are now resolved
  with `xml2` (previously, one of them was treated as CSS).
* The response is validated before saving (valid file, no error page);
  portal messages are displayed and the received page is saved in
  `cache/debug/` when something fails.
* Downloaded files are stored in `cache_dir/brutos` (previously, they were
  always stored in the default cache, even when `cache_dir` was specified).
* Actual download errors are no longer masked when the cache is empty.

## New filters in `baixar_desastres()`

* `categoria`, `grupo`, `subgrupo`, `cod_cobrade`, `cod_cobrade_oficial`
  (accept multiple values; combine with one another).
* `usar_cache = FALSE` and `sobrescrever = TRUE` repeat the download.

## New functions for data frames

* `filtrar_desastres_df()`, `filtrar_periodo_df()`, `preparar_microdados_s2id()`,
  and `listar_tipos_desastres()`.

## Fixes

* `normalizar_uf()` no longer removes duplicates (preserves the input size).
* Package warnings no longer display "In FALSE :".
