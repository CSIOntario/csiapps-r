test_that("quarto_setup requires a Shiny session", {
  expect_error(quarto_setup(), "active Shiny session")
})

test_that("quarto_setup accepts an authenticated sandbox session", {
  withr::local_envvar(CSIAPPS_INSTITUTE = "csipacific")
  withr::local_envvar(CSIAPPS_ACCESS_TOKEN = "quarto-dev-token")
  testthat::local_mocked_bindings(CSIAPPS_USERINFO_URL = function() "")
  protected_body <- withr::local_tempfile()
  writeLines("<main>Protected report</main>", protected_body, useBytes = TRUE)

  server <- function(input, output, session) {
    quarto_setup(
      protected_body = protected_body,
      config_file = "does-not-exist.json",
      sandbox = TRUE
    )
  }

  suppressMessages(shiny::testServer(server, {
    session$flushReact()
    expect_true(shiny::isolate(token_ready()))
    expect_true(session$userData$csiapps_quarto_initialized)
    session$flushReact()
    expect_true(session$userData$csiapps_quarto_initialized)
  }))
})

test_that("quarto_setup reveals sandbox reports without contacting CSI", {
  withr::local_envvar(CSIAPPS_INSTITUTE = "csipacific")
  withr::local_envvar(CSIAPPS_ACCESS_TOKEN = NA)
  protected_body <- withr::local_tempfile()
  writeLines("<main>Local sandbox report</main>", protected_body, useBytes = TRUE)

  server <- function(input, output, session) {
    quarto_setup(
      protected_body = protected_body,
      config_file = "does-not-exist.json",
      sandbox = TRUE
    )
  }

  suppressMessages(shiny::testServer(server, {
    session$flushReact()
    expect_false(shiny::isolate(token_ready()))
    expect_true(session$userData$csiapps_quarto_initialized)

    session$setInputs(logout = 1)
    session$flushReact()
    expect_false(shiny::isolate(token_ready()))
    expect_match(output$auth_status$html, "Signed out")
  }))
})

test_that("shared redirects use the existing browser message channel", {
  messages <- list()
  session <- list(
    clientData = list(url_pathname = "/report/"),
    sendCustomMessage = function(type, message) {
      messages[[type]] <<- message
    }
  )

  expect_identical(.redirect_current(session), "/report/")
  expect_identical(messages$csip_redirect, "/report/")
})


test_that("Quarto applies deployment configuration before authentication", {
  original <- package_state$INSTITUTE
  withr::defer(package_state$INSTITUTE <- original)
  withr::local_envvar(CSIAPPS_INSTITUTE = NA)
  config_file <- withr::local_tempfile()
  auth_hosts <- character()
  sent <- list()
  testthat::local_mocked_bindings(server_wrapper = function(...) {
    auth_hosts <<- c(auth_hosts, SITE_URL())
    function(...) invisible(NULL)
  })
  server <- function(input, output, session) {
    session$sendCustomMessage <- function(type, payload) sent[[type]] <<- payload
    quarto_setup(config_file = config_file, sandbox = TRUE)
  }
  jsonlite::write_json(list(schema_version = 1L, institute = "csiontario"),
                       config_file, auto_unbox = TRUE)
  shiny::testServer(server, {})
  expect_identical(auth_hosts, "https://apps.csiontario.ca")
  expect_length(sent, 0L)

  withr::with_envvar(c(CSIAPPS_INSTITUTE = "typo"), {
    shiny::testServer(server, {})
    expect_identical(tail(auth_hosts, 1), "https://apps.csiontario.ca")
  })

  withr::local_envvar(CSIAPPS_INSTITUTE = "csiatlantic")
  expect_error(shiny::testServer(server, {}), "rendered Quarto branding")
  expect_length(auth_hosts, 2L)

  jsonlite::write_json(list(schema_version = 2L, institute = "csiontario"),
                       config_file, auto_unbox = TRUE)
  shiny::testServer(server, session$flushReact())
  expect_identical(tail(auth_hosts, 1), "https://apps.csiatlantic.ca")
  expect_identical(sent$csiapps_quarto_brand,
                   list(name = "CSI Atlantic", logo = INSTITUTE_LOGOS[["csiatlantic"]]))
})
