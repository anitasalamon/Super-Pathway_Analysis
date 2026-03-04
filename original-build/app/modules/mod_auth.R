# ============================================================
# mod_auth.R — Login / Register UI + Server logic
# ============================================================

auth_js <- function() {
  tags$script(HTML('
    // Auth state tracked on the client side (synced from R server)
    window.spAuthenticated = false;
    window.spPendingTab = null;

    // Cookie management
    function setAuthCookie(token) {
      document.cookie = "sp_session=" + token + "; path=/; SameSite=Strict; max-age=604800";
    }
    function getAuthCookie() {
      var match = document.cookie.match(/(^|;)\\s*sp_session=([^;]+)/);
      return match ? match[2] : "";
    }
    function clearAuthCookie() {
      document.cookie = "sp_session=; path=/; max-age=0";
    }

    // Toggle between login and register forms inside the header dropdown
    function toggleAuthMode() {
      var login = document.getElementById("auth-login-form");
      var register = document.getElementById("auth-register-form");
      if (login && register) {
        if (login.style.display === "none") {
          login.style.display = "block";
          register.style.display = "none";
        } else {
          login.style.display = "none";
          register.style.display = "block";
        }
      }
    }

    // Open the auth dropdown
    function openAuthDropdown() {
      var dd = document.getElementById("auth-header-dropdown");
      if (dd) dd.classList.add("sp-dropdown-open");
    }
    function closeAuthDropdown() {
      var dd = document.getElementById("auth-header-dropdown");
      if (dd) dd.classList.remove("sp-dropdown-open");
      // Reset forms after closing so next open starts fresh
      setTimeout(resetAuthForms, 300);
    }

    // Reset auth forms to initial state (login visible, register hidden, fields cleared)
    function resetAuthForms() {
      var login = document.getElementById("auth-login-form");
      var register = document.getElementById("auth-register-form");
      if (login) login.style.display = "block";
      if (register) register.style.display = "none";
      // Clear input fields
      var fields = ["login_email", "login_password", "register_email", "register_password", "register_confirm"];
      fields.forEach(function(id) {
        var el = document.getElementById(id);
        if (el) { el.value = ""; $(el).trigger("change"); }
      });
    }

    // On page load, send stored cookie to Shiny for validation
    $(document).on("shiny:connected", function() {
      var token = getAuthCookie();
      if (token) {
        Shiny.setInputValue("auth_cookie_token", token, {priority: "event"});
      } else {
        Shiny.setInputValue("auth_cookie_token", "", {priority: "event"});
      }
    });

    // Listen for enter key on login/register forms
    $(document).on("keypress", "#login_email, #login_password", function(e) {
      if (e.which === 13) { $("#login_btn").click(); }
    });
    $(document).on("keypress", "#register_email, #register_password, #register_confirm", function(e) {
      if (e.which === 13) { $("#register_btn").click(); }
    });
  '))
}

# Header dropdown UI shown when NOT authenticated
auth_header_ui <- function() {
  div(
    class = "sp-user-menu",
    style = "position: relative; display: flex; align-items: center;",

    # "Sign In" trigger — styled to match .top-nav-item
    tags$a(
      id = "auth_header_toggle",
      href = "#",
      onclick = "var dd = document.getElementById('auth-header-dropdown'); dd.classList.toggle('sp-dropdown-open'); return false;",
      class = "top-nav-item",
      style = "white-space: nowrap;",
      icon("sign-in-alt", style = "font-size: 11px; margin-right: 4px;"), "Sign In"
    ),

    # Dropdown panel with login/register forms
    div(
      id = "auth-header-dropdown",
      class = "sp-dropdown",
      style = "position: absolute; right: 0; top: 100%; margin-top: 2px; width: 340px;
               background: #1e293b; border: 1px solid #334155; border-radius: 12px;
               padding: 0; display: none; z-index: 10000;
               box-shadow: 0 16px 48px rgba(0,0,0,0.4);",

      # Login Form
      div(
        id = "auth-login-form",
        style = "padding: 24px;",

        h4("Sign In", style = "color: #f1f5f9; font-weight: 600; margin: 0 0 18px 0; font-size: 16px;"),

        uiOutput("login_error_ui"),

        div(
          style = "margin-bottom: 12px;",
          tags$label("Email", `for` = "login_email",
                     style = "display: block; color: #94a3b8; font-size: 12px; font-weight: 500; margin-bottom: 4px;"),
          tags$input(id = "login_email", type = "email", placeholder = "you@example.com",
                     class = "shiny-input-text form-control",
                     style = "width: 100%; background: #0f172a; border: 1px solid #334155; border-radius: 8px;
                              color: #f1f5f9; padding: 8px 12px; font-size: 13px; outline: none;
                              box-sizing: border-box;")
        ),

        div(
          style = "margin-bottom: 18px;",
          tags$label("Password", `for` = "login_password",
                     style = "display: block; color: #94a3b8; font-size: 12px; font-weight: 500; margin-bottom: 4px;"),
          tags$input(id = "login_password", type = "password", placeholder = "Enter password",
                     class = "shiny-input-text form-control",
                     style = "width: 100%; background: #0f172a; border: 1px solid #334155; border-radius: 8px;
                              color: #f1f5f9; padding: 8px 12px; font-size: 13px; outline: none;
                              box-sizing: border-box;")
        ),

        actionButton("login_btn", "Sign In", width = "100%",
                      style = "background: #2563eb; color: #fff; border: none; border-radius: 8px;
                               padding: 10px; font-size: 13px; font-weight: 600; cursor: pointer;
                               transition: background 0.2s;"),

        div(
          style = "text-align: center; margin-top: 14px; border-top: 1px solid #334155; padding-top: 14px;",
          span("No account? ", style = "color: #64748b; font-size: 12px;"),
          tags$a("Create one", href = "javascript:void(0)", onclick = "toggleAuthMode()",
                 style = "color: #60a5fa; font-size: 12px; text-decoration: none; font-weight: 500;")
        )
      ),

      # Register Form (hidden by default)
      div(
        id = "auth-register-form",
        style = "display: none; padding: 24px;",

        h4("Create Account", style = "color: #f1f5f9; font-weight: 600; margin: 0 0 18px 0; font-size: 16px;"),

        uiOutput("register_error_ui"),

        div(
          style = "margin-bottom: 12px;",
          tags$label("Email", `for` = "register_email",
                     style = "display: block; color: #94a3b8; font-size: 12px; font-weight: 500; margin-bottom: 4px;"),
          tags$input(id = "register_email", type = "email", placeholder = "you@example.com",
                     class = "shiny-input-text form-control",
                     style = "width: 100%; background: #0f172a; border: 1px solid #334155; border-radius: 8px;
                              color: #f1f5f9; padding: 8px 12px; font-size: 13px; outline: none;
                              box-sizing: border-box;")
        ),

        div(
          style = "margin-bottom: 12px;",
          tags$label("Password", `for` = "register_password",
                     style = "display: block; color: #94a3b8; font-size: 12px; font-weight: 500; margin-bottom: 4px;"),
          tags$input(id = "register_password", type = "password", placeholder = "Min. 8 characters",
                     class = "shiny-input-text form-control",
                     style = "width: 100%; background: #0f172a; border: 1px solid #334155; border-radius: 8px;
                              color: #f1f5f9; padding: 8px 12px; font-size: 13px; outline: none;
                              box-sizing: border-box;"),
          uiOutput("password_strength_ui")
        ),

        div(
          style = "margin-bottom: 18px;",
          tags$label("Confirm Password", `for` = "register_confirm",
                     style = "display: block; color: #94a3b8; font-size: 12px; font-weight: 500; margin-bottom: 4px;"),
          tags$input(id = "register_confirm", type = "password", placeholder = "Re-enter password",
                     class = "shiny-input-text form-control",
                     style = "width: 100%; background: #0f172a; border: 1px solid #334155; border-radius: 8px;
                              color: #f1f5f9; padding: 8px 12px; font-size: 13px; outline: none;
                              box-sizing: border-box;")
        ),

        actionButton("register_btn", "Create Account", width = "100%",
                      style = "background: #2563eb; color: #fff; border: none; border-radius: 8px;
                               padding: 10px; font-size: 13px; font-weight: 600; cursor: pointer;"),

        div(
          style = "text-align: center; margin-top: 14px; border-top: 1px solid #334155; padding-top: 14px;",
          span("Already have an account? ", style = "color: #64748b; font-size: 12px;"),
          tags$a("Sign in", href = "javascript:void(0)", onclick = "toggleAuthMode()",
                 style = "color: #60a5fa; font-size: 12px; text-decoration: none; font-weight: 500;")
        )
      )
    )
  )
}

# Sign In button only (no form) — used inside uiOutput("user_menu_ui")
auth_signin_button <- function() {
  div(
    class = "sp-user-menu",
    style = "position: relative; display: flex; align-items: center;",
    tags$a(
      id = "auth_header_toggle",
      href = "#",
      onclick = "event.stopPropagation(); openAuthDropdown(); return false;",
      class = "top-nav-item",
      style = "white-space: nowrap;",
      icon("sign-in-alt", style = "font-size: 11px; margin-right: 4px;"), "Sign In"
    )
  )
}

# Static auth form panel — placed directly in dashboardBody (never inside uiOutput)
auth_form_ui <- function() {
  div(
    id = "auth-header-dropdown",
    class = "sp-dropdown",
    style = "position: fixed; right: 16px; top: 52px; width: 340px;
             background: #1e293b; border: 1px solid #334155; border-radius: 12px;
             padding: 0; display: none; z-index: 10000;
             box-shadow: 0 16px 48px rgba(0,0,0,0.4);",

    # Login Form
    div(
      id = "auth-login-form",
      style = "padding: 24px;",

      h4("Sign In", style = "color: #f1f5f9; font-weight: 600; margin: 0 0 18px 0; font-size: 16px;"),

      uiOutput("login_error_ui"),

      div(
        style = "margin-bottom: 12px;",
        tags$label("Email", `for` = "login_email",
                   style = "display: block; color: #94a3b8; font-size: 12px; font-weight: 500; margin-bottom: 4px;"),
        tags$input(id = "login_email", type = "email", placeholder = "you@example.com",
                   class = "shiny-input-text form-control",
                   style = "width: 100%; background: #0f172a; border: 1px solid #334155; border-radius: 8px;
                            color: #f1f5f9; padding: 8px 12px; font-size: 13px; outline: none;
                            box-sizing: border-box;")
      ),

      div(
        style = "margin-bottom: 18px;",
        tags$label("Password", `for` = "login_password",
                   style = "display: block; color: #94a3b8; font-size: 12px; font-weight: 500; margin-bottom: 4px;"),
        tags$input(id = "login_password", type = "password", placeholder = "Enter password",
                   class = "shiny-input-text form-control",
                   style = "width: 100%; background: #0f172a; border: 1px solid #334155; border-radius: 8px;
                            color: #f1f5f9; padding: 8px 12px; font-size: 13px; outline: none;
                            box-sizing: border-box;")
      ),

      actionButton("login_btn", "Sign In", width = "100%",
                    style = "background: #2563eb; color: #fff; border: none; border-radius: 8px;
                             padding: 10px; font-size: 13px; font-weight: 600; cursor: pointer;
                             transition: background 0.2s;"),

      div(
        style = "text-align: center; margin-top: 14px; border-top: 1px solid #334155; padding-top: 14px;",
        span("No account? ", style = "color: #64748b; font-size: 12px;"),
        tags$a("Create one", href = "javascript:void(0)", onclick = "toggleAuthMode()",
               style = "color: #60a5fa; font-size: 12px; text-decoration: none; font-weight: 500;")
      )
    ),

    # Register Form (hidden by default)
    div(
      id = "auth-register-form",
      style = "display: none; padding: 24px;",

      h4("Create Account", style = "color: #f1f5f9; font-weight: 600; margin: 0 0 18px 0; font-size: 16px;"),

      uiOutput("register_error_ui"),

      div(
        style = "margin-bottom: 12px;",
        tags$label("Email", `for` = "register_email",
                   style = "display: block; color: #94a3b8; font-size: 12px; font-weight: 500; margin-bottom: 4px;"),
        tags$input(id = "register_email", type = "email", placeholder = "you@example.com",
                   class = "shiny-input-text form-control",
                   style = "width: 100%; background: #0f172a; border: 1px solid #334155; border-radius: 8px;
                            color: #f1f5f9; padding: 8px 12px; font-size: 13px; outline: none;
                            box-sizing: border-box;")
      ),

      div(
        style = "margin-bottom: 12px;",
        tags$label("Password", `for` = "register_password",
                   style = "display: block; color: #94a3b8; font-size: 12px; font-weight: 500; margin-bottom: 4px;"),
        tags$input(id = "register_password", type = "password", placeholder = "Min. 8 characters",
                   class = "shiny-input-text form-control",
                   style = "width: 100%; background: #0f172a; border: 1px solid #334155; border-radius: 8px;
                            color: #f1f5f9; padding: 8px 12px; font-size: 13px; outline: none;
                            box-sizing: border-box;"),
        uiOutput("password_strength_ui")
      ),

      div(
        style = "margin-bottom: 18px;",
        tags$label("Confirm Password", `for` = "register_confirm",
                   style = "display: block; color: #94a3b8; font-size: 12px; font-weight: 500; margin-bottom: 4px;"),
        tags$input(id = "register_confirm", type = "password", placeholder = "Re-enter password",
                   class = "shiny-input-text form-control",
                   style = "width: 100%; background: #0f172a; border: 1px solid #334155; border-radius: 8px;
                            color: #f1f5f9; padding: 8px 12px; font-size: 13px; outline: none;
                            box-sizing: border-box;")
      ),

      actionButton("register_btn", "Create Account", width = "100%",
                    style = "background: #2563eb; color: #fff; border: none; border-radius: 8px;
                             padding: 10px; font-size: 13px; font-weight: 600; cursor: pointer;"),

      div(
        style = "text-align: center; margin-top: 14px; border-top: 1px solid #334155; padding-top: 14px;",
        span("Already have an account? ", style = "color: #64748b; font-size: 12px;"),
        tags$a("Sign in", href = "javascript:void(0)", onclick = "toggleAuthMode()",
               style = "color: #60a5fa; font-size: 12px; text-decoration: none; font-weight: 500;")
      )
    )
  )
}

auth_server <- function(input, output, session, auth) {

  # --- Login error banner ---
  output$login_error_ui <- renderUI({
    req(auth$login_error)
    div(
      style = "background: rgba(225,29,72,0.1); border: 1px solid #e11d48; border-radius: 8px;
               padding: 8px 12px; margin-bottom: 12px; color: #fda4af; font-size: 12px;",
      icon("exclamation-circle"), " ", auth$login_error
    )
  })

  # --- Register error banner ---
  output$register_error_ui <- renderUI({
    req(auth$register_error)
    div(
      style = "background: rgba(225,29,72,0.1); border: 1px solid #e11d48; border-radius: 8px;
               padding: 8px 12px; margin-bottom: 12px; color: #fda4af; font-size: 12px;",
      icon("exclamation-circle"), " ", auth$register_error
    )
  })

  # --- Password strength meter ---
  output$password_strength_ui <- renderUI({
    pwd <- input$register_password
    if (is.null(pwd) || pwd == "") return(NULL)

    n <- nchar(pwd)
    has_upper <- grepl("[A-Z]", pwd)
    has_lower <- grepl("[a-z]", pwd)
    has_digit <- grepl("[0-9]", pwd)
    has_special <- grepl("[^A-Za-z0-9]", pwd)

    score <- sum(c(n >= 8, n >= 12, has_upper, has_lower, has_digit, has_special))
    label <- if (score <= 2) "Weak" else if (score <= 3) "Fair" else if (score <= 4) "Good" else "Strong"
    color <- if (score <= 2) "#e11d48" else if (score <= 3) "#f59e0b" else if (score <= 4) "#10b981" else "#059669"
    width <- paste0(min(100, score * 20), "%")

    div(style = "margin-top: 6px;",
      div(style = "height: 3px; background: #334155; border-radius: 2px; overflow: hidden;",
        div(style = paste0("height: 100%; width: ", width, "; background: ", color,
                           "; border-radius: 2px; transition: width 0.3s, background 0.3s;"))
      ),
      span(label, style = paste0("font-size: 10px; color: ", color, "; margin-top: 3px; display: inline-block;"))
    )
  })

  # --- Cookie-based auto-login on page load ---
  observeEvent(input$auth_cookie_token, {
    token <- input$auth_cookie_token
    if (!is.null(token) && token != "") {
      user_info <- api_validate_session(token)
      if (!is.null(user_info)) {
        auth$token <- token
        auth$user_email <- user_info$email
        auth$user_role <- user_info$role
        auth$user_id <- user_info$id
        auth$user_display_name <- user_info$display_name %||% ""
        auth$is_authenticated <- TRUE
      }
    }
  }, once = TRUE)

  # --- Login ---
  observeEvent(input$login_btn, {
    cat("[AUTH] login_btn clicked. email=", input$login_email, " password_len=", nchar(input$login_password %||% ""), "\n")
    auth$login_error <- NULL
    email <- input$login_email
    password <- input$login_password

    if (is.null(email) || email == "" || is.null(password) || password == "") {
      cat("[AUTH] Empty email or password, showing error\n")
      auth$login_error <- "Please enter both email and password."
      return()
    }

    cat("[AUTH] Calling api_login...\n")
    resp <- api_login(email, password)
    cat("[AUTH] api_login returned status=", resp$status, "\n")

    if (resp$status == 200) {
      token <- resp$data$token
      user <- resp$data$user
      auth$token <- token
      auth$user_email <- user$email
      auth$user_role <- user$role
      auth$user_id <- user$id
      auth$user_display_name <- user$display_name %||% ""
      auth$is_authenticated <- TRUE
      session$sendCustomMessage("set_auth_cookie", token)
    } else {
      auth$login_error <- resp$data$detail %||% "Login failed."
    }
  })

  # --- Register ---
  observeEvent(input$register_btn, {
    auth$register_error <- NULL
    email <- input$register_email
    password <- input$register_password
    confirm <- input$register_confirm

    if (is.null(email) || email == "") {
      auth$register_error <- "Please enter an email address."
      return()
    }
    if (is.null(password) || nchar(password) < 8) {
      auth$register_error <- "Password must be at least 8 characters."
      return()
    }
    if (password != confirm) {
      auth$register_error <- "Passwords do not match."
      return()
    }

    resp <- api_register(email, password)

    if (resp$status == 201) {
      token <- resp$data$token
      user <- resp$data$user
      auth$token <- token
      auth$user_email <- user$email
      auth$user_role <- user$role
      auth$user_id <- user$id
      auth$user_display_name <- user$display_name %||% ""
      auth$is_authenticated <- TRUE
      session$sendCustomMessage("set_auth_cookie", token)
    } else {
      auth$register_error <- resp$data$detail %||% "Registration failed."
    }
  })
}
