# ============================================================
# mod_admin.R — Admin Panel UI + Server
# ============================================================

admin_tab_ui <- function() {
  tabItem(
    tabName = "admin",

    # Access denied message (shown via conditionalPanel when not admin)
    conditionalPanel(
      condition = "!output.is_admin",
      div(
        style = "max-width: 600px; margin: 60px auto; text-align: center; padding: 48px;
                 background: #fff; border: 1px solid #e2e8f0; border-radius: 12px;",
        icon("lock", style = "font-size: 40px; color: #94a3b8; margin-bottom: 16px;"),
        h3("Access Denied", style = "font-weight: 600; margin: 0 0 8px 0;"),
        p("You don't have permission to access the admin panel.",
          style = "color: #64748b; margin: 0;")
      )
    ),

    # Admin content (shown via conditionalPanel when admin)
    conditionalPanel(
      condition = "output.is_admin",

      div(
        style = "max-width: 1200px; margin: 0 auto; padding: 24px 0;",

        # Header
        div(
          style = "margin-bottom: 32px;",
          h2("Admin Panel", style = "font-weight: 700; letter-spacing: -0.03em; margin: 0;"),
          p("Platform overview and user management", style = "color: #64748b; margin-top: 4px;")
        ),

        # Metrics Cards Row
        div(
          style = "display: grid; grid-template-columns: repeat(4, 1fr); gap: 16px; margin-bottom: 32px;",
          uiOutput("admin_metric_cards")
        ),

        # Analytics Charts
        div(
          style = "display: grid; grid-template-columns: 2fr 1fr; gap: 24px; margin-bottom: 32px;",

          div(
            style = "background: #fff; border: 1px solid #e2e8f0; border-radius: 12px; padding: 24px;",
            h4("Scans Over Time", style = "font-weight: 600; margin: 0 0 16px 0;"),
            plotly::plotlyOutput("admin_scans_chart", height = "260px")
          ),

          div(
            style = "background: #fff; border: 1px solid #e2e8f0; border-radius: 12px; padding: 24px;",
            h4("Top Users", style = "font-weight: 600; margin: 0 0 16px 0;"),
            plotly::plotlyOutput("admin_top_users_chart", height = "260px")
          )
        ),

        # User Management Table
        div(
          style = "background: #fff; border: 1px solid #e2e8f0; border-radius: 12px; padding: 24px;",
          div(
            style = "display: flex; justify-content: space-between; align-items: center; margin-bottom: 16px;",
            h3("User Management", style = "font-weight: 600; margin: 0; font-size: 16px;"),
            actionButton("admin_refresh_users", "Refresh", icon = icon("sync"),
                          style = "background: #f1f5f9; border: 1px solid #e2e8f0; border-radius: 8px;
                                   padding: 6px 16px; font-size: 13px;")
          ),
          DT::dataTableOutput("admin_user_table")
        )
      )
    )
  )
}

admin_server <- function(input, output, session, auth) {

  metrics_data <- reactiveVal(NULL)
  users_data <- reactiveVal(NULL)

  # Fetch metrics only when admin tab is actually active
  observeEvent(input$sidebar, {
    req(input$sidebar == "admin", auth$is_authenticated, auth$user_role == "admin")
    resp <- api_get_metrics(auth$token)
    if (resp$status == 200) metrics_data(resp$data)
  })

  # Fetch users
  load_users <- function() {
    req(auth$token)
    resp <- api_get_all_users(auth$token)
    if (resp$status == 200) users_data(resp$data)
  }

  observeEvent(input$sidebar, {
    req(input$sidebar == "admin", auth$is_authenticated, auth$user_role == "admin")
    load_users()
  })

  observeEvent(input$admin_refresh_users, {
    req(auth$user_role == "admin")
    load_users()
    resp <- api_get_metrics(auth$token)
    if (resp$status == 200) metrics_data(resp$data)
  })

  # Metric cards
  output$admin_metric_cards <- renderUI({
    req(auth$user_role == "admin")
    m <- metrics_data()
    if (is.null(m)) return(NULL)

    make_card <- function(label, value, icon_name, color) {
      div(
        style = "background: #fff; border: 1px solid #e2e8f0; border-radius: 12px; padding: 20px;",
        div(
          style = "display: flex; justify-content: space-between; align-items: start;",
          div(
            p(label, style = "color: #64748b; font-size: 12px; font-weight: 500; margin: 0;"),
            p(format(value, big.mark = ","),
              style = "font-size: 28px; font-weight: 700; margin: 4px 0 0 0;")
          ),
          div(
            style = paste0("width: 40px; height: 40px; border-radius: 8px; background: ", color, "15;
                            display: flex; align-items: center; justify-content: center;"),
            icon(icon_name, style = paste0("color: ", color, "; font-size: 16px;"))
          )
        )
      )
    }

    tagList(
      make_card("Total Users", m$total_users %||% 0, "users", "#2563eb"),
      make_card("Total Scans", m$total_scans %||% 0, "flask", "#059669"),
      make_card("Active Sessions", m$active_sessions %||% 0, "wifi", "#8b5cf6"),
      make_card("Scans Today", m$scans_today %||% 0, "calendar-day", "#f59e0b")
    )
  })

  # Scans over time chart
  output$admin_scans_chart <- plotly::renderPlotly({
    req(auth$user_role == "admin")
    m <- metrics_data()
    if (is.null(m) || is.null(m$daily_scans) || length(m$daily_scans) == 0) {
      return(plotly::plot_ly() |>
               plotly::layout(
                 annotations = list(text = "No scan data", showarrow = FALSE, font = list(color = "#94a3b8")),
                 xaxis = list(visible = FALSE), yaxis = list(visible = FALSE)
               ))
    }

    df <- do.call(rbind, lapply(m$daily_scans, function(d) {
      data.frame(date = as.Date(d$date), count = d$count, stringsAsFactors = FALSE)
    }))

    plotly::plot_ly(df, x = ~date, y = ~count, type = "scatter", mode = "lines",
                    fill = "tozeroy", fillcolor = "rgba(37,99,235,0.1)",
                    line = list(color = "#2563eb")) |>
      plotly::layout(
        xaxis = list(title = ""), yaxis = list(title = "Scans"),
        margin = list(t = 10, b = 30, l = 40, r = 10)
      )
  })

  # Top users chart
  output$admin_top_users_chart <- plotly::renderPlotly({
    req(auth$user_role == "admin")
    m <- metrics_data()
    if (is.null(m) || is.null(m$top_users) || length(m$top_users) == 0) {
      return(plotly::plot_ly() |>
               plotly::layout(
                 annotations = list(text = "No data", showarrow = FALSE, font = list(color = "#94a3b8")),
                 xaxis = list(visible = FALSE), yaxis = list(visible = FALSE)
               ))
    }

    df <- do.call(rbind, lapply(m$top_users, function(u) {
      data.frame(email = u$email, count = u$count, stringsAsFactors = FALSE)
    }))

    plotly::plot_ly(df, x = ~count, y = ~reorder(email, count), type = "bar",
                    orientation = "h", marker = list(color = "#2563eb")) |>
      plotly::layout(
        xaxis = list(title = "Scans"), yaxis = list(title = ""),
        margin = list(t = 10, b = 30, l = 120, r = 10)
      )
  })

  # User management table
  output$admin_user_table <- DT::renderDataTable({
    req(auth$user_role == "admin")
    users <- users_data()
    if (is.null(users) || length(users) == 0) {
      return(DT::datatable(data.frame(Message = "No users"), options = list(dom = "t")))
    }

    df <- do.call(rbind, lapply(users, function(u) {
      data.frame(
        ID = u$id,
        Email = htmltools::htmlEscape(u$email %||% ""),
        Role = u$role %||% "user",
        `Display Name` = htmltools::htmlEscape(u$display_name %||% ""),
        Active = u$is_active %||% TRUE,
        `Last Login` = substr(u$last_login %||% "Never", 1, 16),
        Scans = u$scan_count %||% 0,
        stringsAsFactors = FALSE, check.names = FALSE
      )
    }))

    DT::datatable(
      df,
      options = list(pageLength = 20, dom = "ftp"),
      rownames = FALSE,
      selection = "single",
      escape = FALSE
    )
  })

  # Toggle role on button click
  observeEvent(input$admin_toggle_role_btn, {
    req(auth$user_role == "admin")
    users <- users_data()
    selected <- input$admin_user_table_rows_selected
    if (is.null(selected) || length(selected) == 0) {
      showNotification("Select a user first", type = "warning")
      return()
    }

    user <- users[[selected]]
    new_role <- if (user$role == "admin") "user" else "admin"
    resp <- api_toggle_role(auth$token, user$id, new_role)
    if (resp$status == 200) {
      showNotification(paste("Role updated to", new_role), type = "message")
      load_users()
    } else {
      showNotification(resp$data$detail %||% "Error", type = "error")
    }
  })

  # Toggle active on button click
  observeEvent(input$admin_toggle_active_btn, {
    req(auth$user_role == "admin")
    users <- users_data()
    selected <- input$admin_user_table_rows_selected
    if (is.null(selected) || length(selected) == 0) {
      showNotification("Select a user first", type = "warning")
      return()
    }

    user <- users[[selected]]
    new_active <- !(user$is_active %||% TRUE)
    resp <- api_toggle_active(auth$token, user$id, new_active)
    if (resp$status == 200) {
      showNotification(paste("User", if (new_active) "activated" else "deactivated"), type = "message")
      load_users()
    } else {
      showNotification(resp$data$detail %||% "Error", type = "error")
    }
  })
}
