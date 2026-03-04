# ============================================================
# mod_api.R — R helper functions to call the FastAPI backend
# ============================================================

library(httr2)

# Null-coalescing operator (available via rlang but define for safety)
if (!exists("%||%")) {
  `%||%` <- function(x, y) if (is.null(x)) y else x
}

# Base URL for the internal API (set via environment variable in Docker)
API_BASE <- Sys.getenv("API_URL", "http://api:8000")

# --- Internal helper ---
api_request <- function(method, path, token = NULL, body = NULL) {
  url <- paste0(API_BASE, path)
  req <- request(url)

  if (!is.null(token)) {
    req <- req |> req_headers(Authorization = paste("Bearer", token))
  }

  if (method == "POST") {
    req <- req |> req_method("POST")
    if (!is.null(body)) req <- req |> req_body_json(body)
  } else if (method == "PUT") {
    req <- req |> req_method("PUT")
    if (!is.null(body)) req <- req |> req_body_json(body)
  } else {
    req <- req |> req_method("GET")
  }

  req <- req |> req_error(is_error = function(resp) FALSE)
  req <- req |> req_timeout(5)

  tryCatch({
    resp <- req_perform(req)
    status <- resp_status(resp)
    parsed <- tryCatch(resp_body_json(resp), error = function(e) list())
    list(status = status, data = parsed)
  }, error = function(e) {
    list(status = 500, data = list(detail = e$message))
  })
}

# --- Auth ---

api_login <- function(email, password) {
  api_request("POST", "/auth/login", body = list(email = email, password = password))
}

api_register <- function(email, password) {
  api_request("POST", "/auth/register", body = list(email = email, password = password))
}

api_logout <- function(token) {
  api_request("POST", "/auth/logout", token = token)
}

api_validate_session <- function(token) {
  if (is.null(token) || token == "") return(NULL)
  resp <- api_request("GET", "/auth/session", token = token)
  if (resp$status == 200) resp$data else NULL
}

# --- Users ---

api_get_profile <- function(token) {
  api_request("GET", "/users/me", token = token)
}

api_update_profile <- function(token, display_name) {
  api_request("PUT", "/users/me", token = token, body = list(display_name = display_name))
}

api_change_password <- function(token, current_password, new_password) {
  api_request("PUT", "/users/me/password", token = token,
              body = list(current_password = current_password, new_password = new_password))
}

api_get_all_users <- function(token) {
  api_request("GET", "/users", token = token)
}

api_toggle_role <- function(token, user_id, new_role) {
  api_request("PUT", paste0("/users/", user_id, "/role"), token = token,
              body = list(role = new_role))
}

api_toggle_active <- function(token, user_id, is_active) {
  api_request("PUT", paste0("/users/", user_id, "/active"), token = token,
              body = list(is_active = is_active))
}

# --- Scans ---

api_log_scan <- function(token, filename, species, reactome_ver, padj_thresh = NULL) {
  body <- list(
    filename = filename,
    species = species,
    reactome_ver = reactome_ver
  )
  if (!is.null(padj_thresh)) body$padj_thresh <- padj_thresh
  resp <- api_request("POST", "/scans", token = token, body = body)
  if (resp$status == 201) resp$data$id else NULL
}

api_update_scan <- function(token, scan_id, status, pathway_count = NULL,
                            de_gene_count = NULL, error_message = NULL) {
  body <- list(status = status)
  if (!is.null(pathway_count)) body$pathway_count <- pathway_count
  if (!is.null(de_gene_count)) body$de_gene_count <- de_gene_count
  if (!is.null(error_message)) body$error_message <- error_message
  api_request("PUT", paste0("/scans/", scan_id), token = token, body = body)
}

api_get_my_scans <- function(token) {
  api_request("GET", "/scans/me", token = token)
}

api_get_all_scans <- function(token) {
  api_request("GET", "/scans", token = token)
}

api_get_metrics <- function(token) {
  api_request("GET", "/scans/metrics", token = token)
}
