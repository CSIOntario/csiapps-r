test_that("a valid deployment value overrides a conflicting setter for URLs and branding", {
  original <- package_state$INSTITUTE
  withr::defer(package_state$INSTITUTE <- original)

  for (institute in VALID_INSTITUTES) {
    set_institute(if (institute == "csiontario") "csiatlantic" else "csiontario")
    withr::with_envvar(c(CSIAPPS_INSTITUTE = institute), {
      host <- paste0("https://apps.", institute, ".ca")
      expect_identical(SITE_URL(), host)
      expect_identical(CSIAPPS_AUTH_URL(), paste0(host, "/o/authorize/"))
      expect_identical(CSIAPPS_TOKEN_URL(), paste0(host, "/o/token/"))
      expect_identical(CSIAPPS_USERINFO_URL(), paste0(host, "/api/csiauth/v2/me/"))
      expect_match(as.character(navbar_ui()), INSTITUTE_LOGOS[[institute]], fixed = TRUE)
      expect_match(as.character(footer_ui()), INSTITUTE_NAMES[[institute]], fixed = TRUE)
    })
  }
})

test_that("the footer links to each institute's bug report app", {
  for (institute in VALID_INSTITUTES) {
    withr::local_envvar(CSIAPPS_INSTITUTE = institute)
    expect_match(
      as.character(footer_ui()),
      paste0('href="', BUG_REPORT_URLS[[institute]], '"'),
      fixed = TRUE
    )
  }
})

test_that("URL resolution and app startup require at least one valid institute", {
  original <- package_state$INSTITUTE
  withr::defer(package_state$INSTITUTE <- original)
  package_state$INSTITUTE <- NULL
  withr::local_envvar(CSIAPPS_INSTITUTE = NA)
  expect_error(SITE_URL(), "Set CSIAPPS_INSTITUTE")
  expect_error(check_secrets(sandbox = TRUE), "Set CSIAPPS_INSTITUTE")

  for (value in c("", " ", "CSIAtlantic", "csiatlantic ", "unknown")) {
    withr::with_envvar(c(CSIAPPS_INSTITUTE = value), {
      expect_error(SITE_URL(), "Set CSIAPPS_INSTITUTE")
    })
  }
  withr::local_envvar(CSIAPPS_INSTITUTE = "csiontario")
  expect_identical(SITE_URL(), "https://apps.csiontario.ca")
})

test_that("an unset, empty or invalid variable uses the legacy setter", {
  original <- package_state$INSTITUTE
  withr::defer(package_state$INSTITUTE <- original)
  set_institute("csiatlantic")
  for (value in c(NA_character_, "", " ", "CSIAtlantic", "csiatlantic ", "unknown")) {
    withr::with_envvar(c(CSIAPPS_INSTITUTE = value), {
      expect_identical(SITE_URL(), "https://apps.csiatlantic.ca")
    })
  }
})

test_that("the legacy setter rejects an unsupported institute", {
  expect_error(set_institute("csiquebec"))
})
