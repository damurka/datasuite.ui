template_file <- function(json) {
  path <- tempfile(fileext = ".json")
  writeLines(json, path)
  path
}

test_that("a JSON template gives the blocks its R functions give", {
  t <- report_from_json(template_file('{
    "name": { "en": "Coverage", "fr": "Couverture" },
    "blocks": [
      { "type": "heading", "text": { "en": "Section" }, "level": 2 },
      { "type": "paragraph", "text": "Plain" },
      { "type": "pagebreak" },
      { "type": "chart", "kind": "coverage", "indicator": "penta3", "size": "half" },
      { "type": "table", "kind": "national" },
      { "type": "questions", "items": ["What trends?", { "en": "Why?", "fr": "Pourquoi ?" }] }
    ]
  }'))
  expect_identical(t$name, report_tx("Coverage", "Couverture", "Coverage"))
  expect_identical(t$kind, "document")
  expect_equal(t$blocks, list(
    report_heading(report_tx("Section"), 2),
    report_paragraph(report_tx("Plain")),
    report_page_break(),
    report_chart("coverage", "penta3", size = "half"),
    report_table("national"),
    report_questions(report_tx("What trends?"), report_tx("Why?", "Pourquoi ?", "Why?"))
  ))
})

test_that("a chart keeps its options, and the questions their title and prompt", {
  t <- report_from_json(template_file('{
    "name": "T",
    "blocks": [
      { "type": "chart", "kind": "coverage", "options": { "show_labels": true } },
      { "type": "questions", "text": { "en": "Discuss" }, "items": ["Why?"] }
    ]
  }'))
  expect_identical(t$blocks[[1]]$options, list(show_labels = TRUE))
  expect_true(t$blocks[[2]]$prompt)
  expect_match(t$blocks[[2]]$text$en, "<b>Discuss</b>", fixed = TRUE)
})

test_that("the cover's texts are in every language", {
  t <- report_from_json(template_file('{ "name": "T", "blocks": [], "cover_patch": { "layout": "band", "kicker": "Report" } }'))
  expect_identical(t$cover_patch, list(layout = "band", kicker = report_tx("Report")))
})

test_that("a mistake in the file is said plainly", {
  expect_error(report_from_json("no-such-file.json"), "no report template at")
  expect_error(report_from_json(template_file('{ "blocks": [] }')), "has no name")
  expect_error(report_from_json(template_file('{ "name": "T", "blocks": [{ "type": "chart" }] }')), "has no kind")
  expect_error(report_from_json(template_file('{ "name": "T", "blocks": [{ "type": "graph" }] }')), "unknown type: \"graph\"")
})
