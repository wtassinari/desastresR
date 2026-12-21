# Error conditions and messages -------------------------------------------

# Creates and throws a package error with its own class
# ("desastresR_<tipo>", "desastresR_error", "error", "condition").
# Allows catching specific errors with tryCatch(..., desastresR_s2id_bloqueado = ...).
erro <- function(tipo, msg, ...) {
  # accepts "periodo" or "desastresR_periodo" and always generates the same class
  classe <- if (startsWith(tipo, "desastresR_")) tipo else paste0("desastresR_", tipo)
  cond <- structure(
    class = c(classe, "desastresR_error", "error", "condition"),
    list(message = paste0("\n", paste(msg, collapse = "\n"), "\n"),
         call = sys.call(-1))
  )
  stop(cond)
}

# Package warning (class "desastresR_warning").
aviso <- function(msg, ..., call. = FALSE) {
  cond <- structure(
    class = c("desastresR_warning", "warning", "condition"),
    list(message = paste(msg, collapse = "\n"),
         call = if (isTRUE(call.)) sys.call(-1) else NULL)
  )
  warning(cond)
}

# Informational message (respects option(desastresR.verbose = FALSE)).
info <- function(...) {
  if (isFALSE(getOption("desastresR.verbose", TRUE))) return(invisible(NULL))
  message(...)
  invisible(NULL)
}

# Simple text progress bar (base R, no dependencies).
#
# @param n number of steps.
# @return list with $inc() and $fim(); when disabled, the functions are no-op.
barra_progresso <- function(n, titulo = NULL) {
  ativa <- interactive() && n > 1 &&
    !isFALSE(getOption("desastresR.progresso", TRUE)) &&
    Sys.getenv("DESASTRESR_PROGRESSO", unset = "1") != "0"
  if (!ativa) {
    return(list(inc = function(...) invisible(NULL), fim = function() invisible(NULL)))
  }
  if (!is.null(titulo)) message(titulo)
  pb <- utils::txtProgressBar(min = 0, max = n, style = 3, width = 60)
  i <- 0L
  list(
    inc = function(msg = NULL) {
      i <<- i + 1L
      utils::setTxtProgressBar(pb, i)
      invisible(NULL)
    },
    fim = function() {
      close(pb)
      invisible(NULL)
    }
  )
}

# Formats a number with the Brazilian thousands separator.
fmt_num <- function(x) {
  format(x, big.mark = ".", decimal.mark = ",", scientific = FALSE, trim = TRUE)
}
