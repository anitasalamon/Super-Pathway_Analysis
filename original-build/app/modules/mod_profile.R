# ============================================================
# mod_profile.R — User Profile Page UI + Server
# ============================================================

profile_tab_ui <- function() {
  tabItem(
    tabName = "profile",

    div(
      style = "max-width: 800px; margin: 0 auto; padding: 24px 0;",

      # Header
      div(
        style = "margin-bottom: 32px;",
        h2("My Profile", style = "font-weight: 700; letter-spacing: -0.03em; margin: 0;"),
        p("Manage your account settings", style = "color: #64748b; margin-top: 4px;")
      ),

      # Account Info Card
      div(
        style = "background: #fff; border: 1px solid #e2e8f0; border-radius: 12px; padding: 24px; margin-bottom: 24px;",

        div(
          style = "display: flex; align-items: center; gap: 16px; margin-bottom: 24px;",
          # Avatar
          uiOutput("profile_avatar"),
          div(
            uiOutput("profile_email_display"),
            uiOutput("profile_role_badge"),
            uiOutput("profile_member_since")
          )
        ),

        # Edit display name
        h4("Display Name", style = "font-weight: 600; margin: 0 0 12px 0; font-size: 14px; color: #334155;"),
        div(
          style = "display: flex; gap: 12px; align-items: end; margin-bottom: 24px;",
          div(style = "flex: 1;",
            textInput("profile_display_name", label = NULL, placeholder = "Your display name",
                      width = "100%")
          ),
          actionButton("profile_save_name", "Save",
                        style = "background: #0f172a; color: #fff; border: none; border-radius: 8px;
                                 padding: 8px 20px; font-size: 13px; font-weight: 500; height: 38px;")
        ),
        uiOutput("profile_name_msg"),

        tags$hr(style = "border: none; border-top: 1px solid #e2e8f0; margin: 24px 0;"),

        # Change Password
        h4("Change Password", style = "font-weight: 600; margin: 0 0 12px 0; font-size: 14px; color: #334155;"),
        div(
          style = "max-width: 360px;",
          passwordInput("profile_current_pw", "Current Password", width = "100%"),
          passwordInput("profile_new_pw", "New Password", width = "100%"),
          passwordInput("profile_confirm_pw", "Confirm New Password", width = "100%"),
          actionButton("profile_change_pw", "Update Password",
                        style = "background: #0f172a; color: #fff; border: none; border-radius: 8px;
                                 padding: 8px 20px; font-size: 13px; font-weight: 500; margin-top: 8px;")
        ),
        uiOutput("profile_pw_msg")
      ),

      # Usage Summary Card
      div(
        style = "background: #fff; border: 1px solid #e2e8f0; border-radius: 12px; padding: 24px;",

        h3("Usage Summary", style = "font-weight: 600; margin: 0 0 20px 0; font-size: 16px;"),

        uiOutput("profile_scan_count_card"),

        tags$hr(style = "border: none; border-top: 1px solid #e2e8f0; margin: 24px 0;"),

        h4("Scan History", style = "font-weight: 600; margin: 0 0 12px 0; font-size: 14px; color: #334155;"),
        plotly::plotlyOutput("profile_scan_chart", height = "200px"),
        div(style = "margin-top: 16px;",
          DT::dataTableOutput("profile_scan_table")
        )
      )
    )
  )
}

profile_server <- function(input, output, session, auth) {

  # Refresh profile data
  profile_data <- reactiveVal(NULL)
  scan_data <- reactiveVal(NULL)

  observeEvent(input$sidebar, {
    req(input$sidebar == "profile", auth$is_authenticated)
    resp <- api_get_profile(auth$token)
    if (resp$status == 200) profile_data(resp$data)
  })

  observeEvent(input$sidebar, {
    req(input$sidebar == "profile", auth$is_authenticated)
    resp <- api_get_my_scans(auth$token)
    if (resp$status == 200) scan_data(resp$data)
  })

  # Avatar
  output$profile_avatar <- renderUI({
    email <- auth$user_email %||% ""
    letter <- toupper(substr(email, 1, 1))
    div(
      style = "width: 56px; height: 56px; border-radius: 50%; background: #2563eb;
               display: flex; align-items: center; justify-content: center;
               color: #fff; font-weight: 700; font-size: 22px; flex-shrink: 0;",
      letter
    )
  })

  output$profile_email_display <- renderUI({
    p(htmltools::htmlEscape(auth$user_email %||% ""),
      style = "font-weight: 600; margin: 0; font-size: 16px;")
  })

  output$profile_role_badge <- renderUI({
    role <- auth$user_role %||% "user"
    bg <- if (role == "admin") "#dbeafe" else "#f1f5f9"
    fg <- if (role == "admin") "#1e40af" else "#64748b"
    span(role, style = paste0("display: inline-block; background: ", bg, "; color: ", fg,
         "; font-size: 11px; font-weight: 600; padding: 2px 8px; border-radius: 9999px;
          text-transform: uppercase; letter-spacing: 0.05em;"))
  })

  output$profile_member_since <- renderUI({
    pd <- profile_data()
    if (is.null(pd)) return(NULL)
    created <- pd$created_at
    if (!is.null(created)) {
      date_str <- format(as.Date(substr(created, 1, 10)), "%B %d, %Y")
      p(paste("Member since", date_str), style = "color: #94a3b8; font-size: 12px; margin: 2px 0 0 0;")
    }
  })

  # Pre-fill display name
  observe({
    pd <- profile_data()
    if (!is.null(pd) && !is.null(pd$display_name)) {
      updateTextInput(session, "profile_display_name", value = pd$display_name)
    }
  })

  # Save display name
  observeEvent(input$profile_save_name, {
    req(auth$token)
    name <- input$profile_display_name
    resp <- api_update_profile(auth$token, name)
    if (resp$status == 200) {
      auth$user_display_name <- name
      output$profile_name_msg <- renderUI(
        div(style = "color: #059669; font-size: 13px; margin-top: 8px;",
            icon("check"), " Display name updated.")
      )
    } else {
      output$profile_name_msg <- renderUI(
        div(style = "color: #e11d48; font-size: 13px; margin-top: 8px;",
            icon("exclamation-circle"), " ", htmltools::htmlEscape(resp$data$detail %||% "Error"))
      )
    }
  })

  # Change password
  observeEvent(input$profile_change_pw, {
    req(auth$token)
    current <- input$profile_current_pw
    new_pw <- input$profile_new_pw
    confirm <- input$profile_confirm_pw

    if (is.null(new_pw) || nchar(new_pw) < 8) {
      output$profile_pw_msg <- renderUI(
        div(style = "color: #e11d48; font-size: 13px; margin-top: 8px;",
            "New password must be at least 8 characters.")
      )
      return()
    }
    if (new_pw != confirm) {
      output$profile_pw_msg <- renderUI(
        div(style = "color: #e11d48; font-size: 13px; margin-top: 8px;",
            "Passwords do not match.")
      )
      return()
    }

    resp <- api_change_password(auth$token, current, new_pw)
    if (resp$status == 200) {
      updateTextInput(session, "profile_current_pw", value = "")
      updateTextInput(session, "profile_new_pw", value = "")
      updateTextInput(session, "profile_confirm_pw", value = "")
      output$profile_pw_msg <- renderUI(
        div(style = "color: #059669; font-size: 13px; margin-top: 8px;",
            icon("check"), " Password updated successfully.")
      )
    } else {
      output$profile_pw_msg <- renderUI(
        div(style = "color: #e11d48; font-size: 13px; margin-top: 8px;",
            icon("exclamation-circle"), " ", htmltools::htmlEscape(resp$data$detail %||% "Error"))
      )
    }
  })

  # Scan count stat card
  output$profile_scan_count_card <- renderUI({
    scans <- scan_data()
    count <- if (is.null(scans)) 0 else length(scans)
    div(
      style = "display: inline-block; background: #f1f5f9; border-radius: 8px; padding: 16px 24px;",
      p("Total Scans", style = "color: #64748b; font-size: 12px; margin: 0;"),
      p(format(count, big.mark = ","),
        style = "font-size: 28px; font-weight: 700; margin: 4px 0 0 0;")
    )
  })

  # Scan history chart
  output$profile_scan_chart <- plotly::renderPlotly({
    scans <- scan_data()
    if (is.null(scans) || length(scans) == 0) {
      return(plotly::plot_ly() |>
               plotly::layout(
                 annotations = list(text = "No scans yet", showarrow = FALSE, font = list(color = "#94a3b8")),
                 xaxis = list(visible = FALSE), yaxis = list(visible = FALSE)
               ))
    }

    dates <- sapply(scans, function(s) substr(s$created_at, 1, 10))
    df <- as.data.frame(table(dates), stringsAsFactors = FALSE)
    names(df) <- c("date", "count")
    df$date <- as.Date(df$date)
    df <- df[order(df$date), ]

    plotly::plot_ly(df, x = ~date, y = ~count, type = "scatter", mode = "lines+markers",
                    line = list(color = "#2563eb"), marker = list(color = "#2563eb")) |>
      plotly::layout(
        xaxis = list(title = ""), yaxis = list(title = "Scans"),
        margin = list(t = 10, b = 30, l = 40, r = 10)
      )
  })

  # Scan history table
  output$profile_scan_table <- DT::renderDataTable({
    scans <- scan_data()
    if (is.null(scans) || length(scans) == 0) {
      return(DT::datatable(data.frame(Message = "No scans yet"), options = list(dom = "t")))
    }

    df <- do.call(rbind, lapply(scans, function(s) {
      data.frame(
        Filename = s$filename %||% "",
        Species = s$species %||% "",
        Version = s$reactome_ver %||% "",
        Status = s$status %||% "",
        Pathways = s$pathway_count %||% 0,
        Date = substr(s$created_at %||% "", 1, 16),
        stringsAsFactors = FALSE
      )
    }))

    DT::datatable(df, options = list(pageLength = 10, dom = "ftp"), rownames = FALSE)
  })
}
