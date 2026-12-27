# Read a report template from a JSON file: a simple, documented format anyone can author without R knowledge.
# The JSON schema is defined in @quire/contract (template-schema.ts).

#' Read a report template from a JSON file
#'
#' Converts a JSON template (see `@quire/contract` for the schema) into the internal R template format
#' used by the report builder. This lets anyone author templates without writing R code.
#'
#' A text is a string, or an object with `en` and, optionally, `fr` and `pt` (English is used where one is missing).
#' A block's `type` is `"heading"`, `"paragraph"`, `"note"`, `"pagebreak"`, `"chart"`, `"table"` or `"questions"`; its
#' other fields are the arguments of the functions in [report_blocks], and a chart may have `options` (see
#' [cd_chart_options()]).
#'
#' @param path Path to a JSON file following the template schema.
#' @return A template list with `name`, `description`, `kind`, `blocks`, `cover_patch`, and `design_patch`.
#' @examples
#' path <- tempfile(fileext = ".json")
#' writeLines('{
#'   "name": { "en": "Coverage", "fr": "Couverture" },
#'   "blocks": [
#'     { "type": "heading", "text": { "en": "National coverage" } },
#'     { "type": "chart", "kind": "coverage", "indicator": "penta3" },
#'     { "type": "questions", "items": [{ "en": "What trends do you observe?" }] }
#'   ]
#' }', path)
#' template <- report_from_json(path)
#' report_in(template$blocks, "en")
#' @export
report_from_json <- function(path) {
  if (!file.exists(path)) stop("There is no report template at ", path, ".", call. = FALSE)
  raw <- jsonlite::fromJSON(path, simplifyVector = FALSE)
  if (is.null(raw$name)) stop("The report template has no name.", call. = FALSE)

  to_tx <- function(x) {
    if (is.null(x)) return(NULL)
    if (is.character(x)) return(report_tx(x))
    report_tx(
      x$en %||% "",
      x$fr %||% x$en %||% "",
      x$pt %||% x$en %||% ""
    )
  }

  to_block <- function(b) {
    type <- b$type %||% ""
    if (identical(type, "questions")) return(to_questions(b))
    if (identical(type, "pagebreak")) return(report_page_break())
    if (identical(type, "heading")) return(report_heading(to_tx(b$text), b$level %||% 1))
    if (identical(type, "paragraph")) return(report_paragraph(to_tx(b$text)))
    if (identical(type, "note")) {
      block <- report_note(to_tx(b$text))
      if (isTRUE(b$prompt)) block$prompt <- TRUE
      return(block)
    }
    if (type %in% c("chart", "table")) return(to_chart(b, type))
    stop("The report template has a block of an unknown type: \"", type, "\".", call. = FALSE)
  }

  to_chart <- function(b, type) {
    if (is.null(b$kind)) stop("A ", type, " in the report template has no kind.", call. = FALSE)
    given <- b[intersect(names(b), c("kind", "indicator", "admin_level", "size", "variant", "region", "year"))]
    if (!is.null(b$title)) given$title <- to_tx(b$title)
    block <- do.call(report_chart, c(given, list(type = type)))
    # a table has no level unless one is given (as report_table()), and no chart options
    if (identical(type, "table")) {
      if (is.null(b$admin_level)) block$admin_level <- NULL
    } else if (length(b$options)) {
      block$options <- b$options
    }
    block
  }

  to_questions <- function(b) {
    items <- lapply(b$items %||% list(), to_tx)
    # without a title of its own, report_questions() gives the usual one
    if (!is.null(b$text)) items$title <- to_tx(b$text)
    do.call(report_questions, items)
  }

  cover <- raw$cover_patch
  for (field in intersect(names(cover), c("kicker", "subtitle"))) cover[[field]] <- to_tx(cover[[field]])

  list(
    name = to_tx(raw$name),
    description = to_tx(raw$description),
    kind = raw$kind %||% "document",
    blocks = lapply(raw$blocks %||% list(), to_block),
    cover_patch = cover,
    design_patch = raw$design_patch
  )
}
