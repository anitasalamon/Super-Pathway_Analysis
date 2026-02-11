# test-reactome.R
# Tests for Reactome download and parsing functions

test_that("get_reactome_cache_dir creates directory", {
  # Use a temp directory for testing

  temp_base <- tempdir()
  old_option <- options(SuperPathwayAnalysis.cache_base = temp_base)
  on.exit(options(old_option))

  cache_dir <- file.path(temp_base, "reactome", "current")
  if (dir.exists(cache_dir)) unlink(cache_dir, recursive = TRUE)

  # The function should create the directory
  result <- get_reactome_cache_dir("current")
  expect_true(dir.exists(dirname(result)))
})

test_that("get_reactome_file_urls returns correct structure", {
  urls <- get_reactome_file_urls()

  expect_type(urls, "list")
  expect_true("pe_mapping" %in% names(urls))
  expect_true("pathway_relations" %in% names(urls))

 # Check URL format
  expect_match(urls$pe_mapping, "^https://reactome.org/download/current/")
  expect_match(urls$pe_mapping, "NCBI2Reactome_PE_All_Levels.txt$")
  expect_match(urls$pathway_relations, "ReactomePathwaysRelation.txt$")
})

test_that("is_reactome_cached returns FALSE for empty directory", {
  temp_dir <- tempfile()
  dir.create(temp_dir)
  on.exit(unlink(temp_dir, recursive = TRUE))

  expect_false(is_reactome_cached(temp_dir))
})

test_that("parse_pe_mapping extracts gene symbols correctly", {
  skip_if_not(file.exists("test_data/sample_pe.txt"),
              "Sample PE file not available")

  result <- parse_pe_mapping("test_data/sample_pe.txt", species = "all")

  expect_true("gene_symbol" %in% names(result))
  expect_true("pathway_id" %in% names(result))
  expect_true("species" %in% names(result))

  # Check gene symbol extraction removes bracketed location
  expect_false(any(grepl("\\[", result$gene_symbol)))
})

test_that("parse_pathway_relations extracts species code", {
  skip_if_not(file.exists("test_data/sample_relations.txt"),
              "Sample relations file not available")

  result <- parse_pathway_relations("test_data/sample_relations.txt", species = "all")

  expect_true("species_code" %in% names(result))
  expect_true(all(result$species_code %in% c("HSA", "MMU", "BTA", "CEL", "DRE", "DME", "GGA", "RNO", "SCE", "SPO", "SSC", "XTR", "DDI", "PFA", "MTU", "SARS")))
})

test_that("find_root_pathways identifies pathways with no parents", {
  # Create mock relations data
  mock_relations <- data.frame(
    parent_id = c("P1", "P1", "P2", "P2", "P3"),
    child_id = c("P2", "P3", "P4", "P5", "P6"),
    species_code = rep("HSA", 5),
    stringsAsFactors = FALSE
  )

  roots <- find_root_pathways(mock_relations)

  # P1 is never a child, so it's a root
  expect_equal(roots, "P1")
})

test_that("find_terminal_pathways identifies pathways with no children", {
  # Create mock relations data
  mock_relations <- data.frame(
    parent_id = c("P1", "P1", "P2", "P2", "P3"),
    child_id = c("P2", "P3", "P4", "P5", "P6"),
    species_code = rep("HSA", 5),
    stringsAsFactors = FALSE
  )

  terminals <- find_terminal_pathways(mock_relations)

  # P4, P5, P6 are never parents, so they're terminal
  expect_setequal(terminals, c("P4", "P5", "P6"))
})

test_that("create_pathway_to_gene_lookup creates correct structure", {
  # Create mock PE data
  mock_pe <- data.frame(
    gene_symbol = c("GeneA", "GeneB", "GeneA", "GeneC"),
    pathway_id = c("P1", "P1", "P2", "P2"),
    stringsAsFactors = FALSE
  )

  result <- create_pathway_to_gene_lookup(mock_pe)

  expect_type(result, "list")
  expect_equal(names(result), c("P1", "P2"))
  expect_setequal(result$P1, c("GeneA", "GeneB"))
  expect_setequal(result$P2, c("GeneA", "GeneC"))
})

test_that("create_gene_to_pathway_lookup creates correct structure", {
  # Create mock PE data
  mock_pe <- data.frame(
    gene_symbol = c("GeneA", "GeneB", "GeneA", "GeneC"),
    pathway_id = c("P1", "P1", "P2", "P2"),
    stringsAsFactors = FALSE
  )

  result <- create_gene_to_pathway_lookup(mock_pe)

  expect_type(result, "list")
  expect_true("GeneA" %in% names(result))
  expect_setequal(result$GeneA, c("P1", "P2"))
  expect_equal(result$GeneB, "P1")
})

test_that("extract_pathway_names extracts unique pathway names", {
  # Create mock PE data
  mock_pe <- data.frame(
    pathway_id = c("P1", "P1", "P2", "P2", "P1"),
    pathway_name = c("Pathway One", "Pathway One", "Pathway Two", "Pathway Two", "Pathway One"),
    gene_symbol = c("A", "B", "C", "D", "E"),
    stringsAsFactors = FALSE
  )

  result <- extract_pathway_names(mock_pe)

  expect_equal(nrow(result), 2)
  expect_true("P1" %in% result$pathway_id)
  expect_true("P2" %in% result$pathway_id)
})
