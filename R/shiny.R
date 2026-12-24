#' Wrap Global code for Shiny apps
#'
#' Allows for global variable assignment and function definitions to be accessible by the server function.
#'
#' @param code A block of R code
#'
#' @return The result of evaluating the code block in the Global Environment
#' @export
global_wrapper <- function(code) {
  # Capture the code block passed in (...)
  expr <- substitute(code)

  # Evaluate it specifically in the Global Environment
  eval(expr, envir = .GlobalEnv)
}


#' Wrapper UI for Shiny apps
#'
#' Provides a consistent navbar and footer, and handles authentication redirects.
#' The footer links to the institute's bug report app.
#'
#' @param ... Additional UI elements to include in the main content area
#' @param sandbox If TRUE, a "sandbox mode" banner is shown so it is obvious the
#' app is not connected to the live warehouse. Defaults to [is_sandbox_mode()].
#' See [csiapps-sandbox].
#'
#' @return A Shiny UI object with a navbar, footer, and main content area
#' @export
ui_wrapper <- function(..., sandbox = is_sandbox_mode()) {
  sandbox_banner <- if (isTRUE(sandbox)) {
    tags$div(
      class = "text-center border-bottom",
      style = "background:#faf6ec;color:#8a6d3b;font-size:12px;padding:3px 0;letter-spacing:.02em;",
      # HTML entity (not a literal em-dash) so it renders correctly regardless
      # of the served page's charset.
      HTML("Sandbox mode &mdash; not connected to the live warehouse")
    )
  }

  tagList(
    tags$head(
      tags$script(HTML(
        "
      Shiny.addCustomMessageHandler('csip_redirect', function(url) {
        if (url && typeof url === 'string') {
          window.top.location.href = url;
        }
      });
      "
      )),
      tags$link(
        rel = " shortcut icon",
        href = if (.get_institute() == "csiontario") {
          "https://csiontario.ca/wp-content/uploads/2022/04/cropped-CSIO-Favicon-192x192.png"
        } else {
          unname(INSTITUTE_LOGOS[.get_institute()])
        }
      ),
      csi_chrome_styles()
    ),
    navbar_ui(),
    sandbox_banner,
    fluidPage(
      shinyjs::useShinyjs(),
      style = "padding-bottom: 80px;",
      uiOutput("auth_status"), # Signed in as X Y + Logout or redirect text
      # Application
      ...
    ),
    footer_ui()
  )
}

#' Wrapper server function for Shiny apps
#'
#' Handles OAuth2 PKCE authentication flow with CSIAPPS, managing user tokens and info, and providing a consistent authentication status UI.
#'
#' @param app_specific_logic Existing server logic of shiny web application
#' @param sandbox If TRUE, the real OAuth2 redirect is skipped and the session is
#' seeded from the developer's existing `CSIAPPS_ACCESS_TOKEN`, so a wrapped app
#' can be run locally without client credentials. If no token is set, the app
#' shell renders with an unauthenticated notice. Defaults to [is_sandbox_mode()],
#' which is **TRUE by default**. Disable it for deployment with
#' `options(csiapps.sandbox = FALSE)` (or `CSIAPPS_ENV=production`) to use the
#' real login flow. See [csiapps-sandbox] for details and limitations.
#' @param pause_on_logout If `TRUE`, logout clears the session without starting
#'   authentication again. This is used by authenticated Quarto documents so an
#'   existing CSI SSO session does not immediately log the viewer back in.
#'   Defaults to `FALSE` for compatibility with existing Shiny apps.
#'
#' @return A Shiny server function that wraps the provided app-specific logic with authentication handling and user info retrieval.
#' @export
server_wrapper <- function(
  app_specific_logic,
  sandbox = is_sandbox_mode(),
  pause_on_logout = FALSE
) {
  function(input, output, session) {
    .get_institute()

    # Legacy compatibility: older apps gate their reactives on
    # nzchar(Sys.getenv("CSIAPPS_ACCESS_TOKEN")), which this wrapper used to
    # satisfy by exporting the real token process-wide. Keep those guards
    # passing with a non-secret placeholder (never a real token); actual auth
    # gating happens per-session inside make_request()/token_ready().
    if (!isTRUE(sandbox)) {
      .seed_env_placeholder()
    }

    user_token <- reactiveVal(NULL)
    userinfo <- reactiveVal(NULL)
    logged_out <- reactiveVal(FALSE)

    if (isTRUE(sandbox)) {
      # ---------------- Sandbox: simulate the redirect ----------------
      # Skip the OAuth handshake entirely and seed the token from the
      # environment; the shared observeEvent() below consumes it exactly
      # as it would a token obtained from a real login.
      .sandbox_seed_session(user_token)
    } else {
      # ---------------- CSI OAuth2 PKCE flow ----------------

      observe({
        if (isTRUE(logged_out())) {
          return()
        }
        query <- parseQueryString(session$clientData$url_search)
        code <- query$code
        state <- query$state
        err <- query$error
        err_desc <- query$error_description

        if (!is.null(err)) {
          # encodeString: these come from the URL, so a newline could forge a log line.
          message("[csiapps] login failed: ", encodeString(err), " ", encodeString(err_desc))
          user_token(list(error = err, error_description = err_desc))
          .set_session_token(session, NULL)
          return()
        }

        # 1) No code + no token -> redirect to CSI
        if (is.null(code) && is.null(user_token())) {
          pk <- httr2::oauth_flow_auth_code_pkce()
          st <- pkce_state_encode(pk$verifier)

          csi_client <- httr2::oauth_client(
            id = Sys.getenv("CSIAPPS_CLIENT_ID"),
            token_url = CSIAPPS_TOKEN_URL(),
            secret = if (nzchar(Sys.getenv("CSIAPPS_CLIENT_SECRET"))) {
              Sys.getenv("CSIAPPS_CLIENT_SECRET")
            } else {
              NULL
            }
          )

          auth_url <- httr2::oauth_flow_auth_code_url(
            client = csi_client,
            auth_url = CSIAPPS_AUTH_URL(),
            redirect_uri = Sys.getenv("CSIAPPS_REDIRECT_URI"),
            scope = Sys.getenv("CSIAPPS_SCOPE", "read write"),
            auth_params = list(
              code_challenge = pk$challenge,
              code_challenge_method = pk$method,
              state = st
            )
          )

          session$sendCustomMessage("csip_redirect", auth_url)
          return()
        }

        # 2) Have code but no token yet -> exchange
        if (!is.null(code) && is.null(user_token())) {
          verifier <- NULL
          if (!is.null(state)) {
            decoded <- pkce_state_decode(state)
            verifier <- decoded$v
          }
          token <- tryCatch(
            exchange_code_for_token(code, code_verifier = verifier),
            error = function(e) {
              message("[csiapps] token exchange failed: ", conditionMessage(e))
              list(error = "token_exchange_failed")
            }
          )
          user_token(token)
        }
      })
    }

    # Load /me after a token becomes available for this session.
    # Shared by the production and sandbox paths: in sandbox the token is the
    # developer's own and is used only to load the real `/me` identity; all
    # other data (orgs, athletes, warehouse) is served from the local sandbox.
    observeEvent(user_token(), {
      tok <- user_token()

      # Clear any old token
      .set_session_token(session, NULL)

      # Bail if token exchange failed
      if (is.null(tok) || !is.null(tok$error)) {
        return()
      }

      access_token <- tok$access_token

      if (is.null(access_token) || !nzchar(access_token)) {
        return()
      }

      # 1) Store the token per-session (never a process-global env var -> no
      #    cross-user leakage). It goes into a reactiveVal so app reactives
      #    gated on it (via make_request()/token_ready()) re-run on login.
      .set_session_token(session, access_token)
      if (!isTRUE(sandbox)) {
        # The path, not "": an empty address keeps ?code=, and a reload would reuse the spent code.
        shiny::updateQueryString(session$clientData$url_pathname, mode = "replace", session = session)
      }

      # 2) Load /me for first_name / last_name (for header). Guarded so an
      #    expired or rejected token degrades gracefully instead of crashing
      #    the session (e.g. a stale local token in sandbox mode).
      if (!is.null(CSIAPPS_USERINFO_URL()) && nzchar(CSIAPPS_USERINFO_URL())) {
        ui_me <- tryCatch(
          {
            req <- httr2::request(CSIAPPS_USERINFO_URL()) |>
              httr2::req_auth_bearer_token(access_token)
            resp <- httr2::req_perform(req)
            httr2::resp_body_json(resp, simplifyVector = TRUE)
          },
          error = function(e) {
            message("[csiapps] loading user info failed: ", conditionMessage(e))
            showNotification(
              paste("Error loading user info:", conditionMessage(e)),
              type = "error"
            )
            NULL
          }
        )
        if (!is.null(ui_me)) userinfo(ui_me)
      }
    })

    # A rejected API token invalidates the session instead of leaving protected data visible.
    observe({
      if (!token_ready() && !is.null(isolate(user_token())$access_token)) {
        userinfo(NULL)
        user_token(list(error = "session_expired"))
      }
    })

    observeEvent(input$csiapps_sign_in, {
      logged_out(FALSE)
      user_token(NULL)
      .redirect_current(session)
    })

    # Auth status UI: first/last name + logout
    output$auth_status <- renderUI({
      if (isTRUE(logged_out())) {
        return(tagList(
          tags$p("Signed out. Select Sign in to continue."),
          actionButton("csiapps_sign_in", "Sign in")
        ))
      }

      tok <- user_token()

      if (is.null(tok)) {
        return(tags$p("Redirecting to CSIAPPS for authentication..."))
      }

      if (!is.null(tok$error)) {
        return(tagList(
          tags$p(
            if (identical(tok$error, "session_expired")) {
              "Your session has expired. Please sign in again."
            } else {
              "Authentication error (see logs)."
            }
          ),
          actionButton("csiapps_sign_in", "Sign in")
        ))
      }

      if (isTRUE(tok$unauthenticated)) {
        return(tags$p(HTML(
          "Not authenticated &mdash; set CSIAPPS_ACCESS_TOKEN to emulate login in sandbox mode."
        )))
      }

      ui_me <- userinfo()
      name_text <- if (
        !is.null(ui_me$first_name) && !is.null(ui_me$last_name)
      ) {
        sprintf("Signed in as %s %s", ui_me$first_name, ui_me$last_name)
      } else {
        "Signed in"
      }
      if (isTRUE(sandbox)) {
        name_text <- paste0(name_text, " (sandbox)")
      }

      tagList(
        br(),
        tags$p(name_text)
      )
    })

    observeEvent(input$logout, {
      userinfo(NULL)
      .set_session_token(session, NULL)
      if (isTRUE(pause_on_logout)) {
        logged_out(TRUE)
        user_token(NULL)
        session$sendCustomMessage("csiapps_quarto_signed_out", list())
      } else if (isTRUE(sandbox)) {
        # No IdP to redirect to; re-seed the simulated session instead
        .sandbox_seed_session(user_token)
      } else {
        user_token(NULL)
        .redirect_current(session)
      }
    })

    # Call the app's server function normally so it keeps its own lexical
    # environment. Re-evaluating body() in the wrapper env severed the closure,
    # so helpers/values the server fn captured from its defining scope became
    # unreachable ("could not find ...") from inside its observers.
    app_specific_logic(input, output, session)
  }
}

.redirect_current <- function(session) {
  path <- shiny::isolate(session$clientData$url_pathname)
  if (is.null(path) || !nzchar(path)) {
    path <- "/"
  }
  session$sendCustomMessage("csip_redirect", path)
  invisible(path)
}

# -------------------------------------------------------------------
# Navbar, footer, profile card, tabs
# -------------------------------------------------------------------

# Scoped, high-specificity styles that pin the CSI navbar/footer appearance so
# it does not depend on the wrapped app's Bootstrap theme or CSS. Targeted by id
# and marked `!important` so an app that sets `bs_theme()` or injects CSS cannot
# override the brand background, text colour, or stacking. Injected into
# `ui_wrapper()`'s <head>.
csi_chrome_styles <- function() {
  # Chrome appearance. The default "neutral frame" keeps the bar on a white
  # surface so it complements any app palette and the CSI logo sits on its
  # native background; a thin CSI-red accent line carries the brand, and a soft
  # shadow + hairline separate the chrome from any app colour. Flip `theme` to
  # "dark" for the older dark-slab look (which adds a white plate behind the
  # logo for contrast). Everything is scoped by id and marked `!important` so a
  # wrapped app's theme/CSS cannot override it.
  theme <- "neutral"
  accent <- "#d81f26" # CSI red

  if (identical(theme, "dark")) {
    bar_bg <- "#212529"
    bar_text <- "#ffffff"
    navbar_shadow <- ""
    logo_plate <- "
    #csi-navbar .navbar-brand img {
      background: #ffffff; padding: 4px 8px; border-radius: 6px;
    }"
    footer_border <- sprintf("border-top: 3px solid %s !important;", accent)
  } else {
    bar_bg <- "#ffffff"
    bar_text <- "#1f2937"
    navbar_shadow <- "box-shadow: 0 2px 4px rgba(0,0,0,.06), 0 1px 2px rgba(0,0,0,.04);"
    logo_plate <- ""
    footer_border <- "border-top: 1px solid #e6e6e6 !important;"
  }

  tags$style(HTML(sprintf(
    "
    #csi-navbar {
      background-color: %1$s !important;
      border-bottom: 3px solid %3$s !important;  /* CSI-red brand accent */
      %4$s
      position: sticky;
      top: 0;
      z-index: 1030;
    }
    #csi-navbar .navbar-brand,
    #csi-navbar .navbar-brand:hover,
    #csi-navbar .navbar-nav .nav-link {
      color: %2$s !important;
    }
    /* Bootstrap 3 gives .navbar-brand a fixed 50px height with 15px vertical
       padding. Let the brand box grow around the logo so the navbar border is
       laid out below it instead of crossing the overflowing image. */
    #csi-navbar .navbar-brand {
      height: auto !important;
      padding-top: 8px !important;
      padding-bottom: 8px !important;
    }
    /* Pin the logo size. The height is set as an HTML attribute (low priority),
       so a wrapped app's own `img {}` rule (e.g. `height:auto`/`max-width:100%%`
       from a theme or Bootstrap) would otherwise resize the logo and push it
       through the red accent line. */
    #csi-navbar .navbar-brand img {
      height: 48px !important;
      width: auto !important;
      max-width: none !important;
    }
    %5$s
    #footer {
      background-color: %1$s !important;
      color: %2$s !important;
      %6$s
      z-index: 1030;
    }
    #footer p { color: %2$s !important; }
    #footer a { color: #0d6efd !important; text-decoration: underline !important; }
    ",
    bar_bg,
    bar_text,
    accent,
    navbar_shadow,
    logo_plate,
    footer_border
  )))
}

INSTITUTE_LOGOS <- c(
  csipacific = "https://www.csipacific.ca/wp-content/uploads/2024/05/csi-pacific-logo-main.png",
  csiontario = "https://csiontario.ca/wp-content/uploads/2022/03/logo-csi-ontario.png",
  csiatlantic = "https://www.csiatlantic.ca/sites/default/files/logo-institute.png"
)

INSTITUTE_NAMES <- c(
  csipacific = "CSI Pacific",
  csiontario = "CSI Ontario",
  csiatlantic = "CSI Atlantic"
)

# Deployments of CSIOntario/bug-reports.
BUG_REPORT_URLS <- c(
  csiontario = "https://01a291c1-5839-2139-a76f-6940b5fa377b.share.connect.posit.cloud/",
  csipacific = "https://01a2a50e-ec83-219f-23a8-a14836a564f8.share.connect.posit.cloud/",
  csiatlantic = "https://01a2a518-2881-5c50-b55d-6ce4f7522bc5.share.connect.posit.cloud/"
)

navbar_ui <- function() {
  tags$nav(
    id = "csi-navbar",
    # Fallback classes for the default neutral theme; csi_chrome_styles() is the
    # authority (overrides via id + !important regardless of these).
    class = "navbar navbar-expand-lg navbar-light bg-white px-3",
    tags$div(
      class = "container-fluid",
      tags$a(
        class = "navbar-brand d-flex align-items-center",
        href = "#",
        tags$img(
          src = unname(INSTITUTE_LOGOS[.get_institute()]),
          height = "48px",
          style = "margin-right: 8px;"
        )
      )
    )
  )
}

footer_ui <- function() {
  bug_report_url <- unname(BUG_REPORT_URLS[.get_institute()])
  tags$footer(
    id = "footer",
    class = "mt-4 bg-dark text-white border-top border-light fixed-bottom",
    tags$div(
      class = "d-flex flex-wrap justify-content-between align-items-center py-3 container",
      # Inline because Bootstrap 3 apps do not have the flex classes above.
      style = "display: flex; align-items: baseline !important;",
      tags$p(
        HTML(paste0(
          "&copy; ",
          format(Sys.Date(), "%Y"),
          " ",
          unname(INSTITUTE_NAMES[.get_institute()])
        )),
        class = "col-md-4 mb-0"
      ),
      tags$a(
        "Report a bug",
        href = bug_report_url,
        target = "_blank",
        rel = "noopener",
        style = "margin-left: auto; padding: 0 15px;",
        # Tells the bug report app which app to preselect.
        onclick = sprintf(
          "this.href = '%s?from=' + encodeURIComponent(location.hostname + location.pathname)",
          bug_report_url
        )
      )
    )
  )
}
