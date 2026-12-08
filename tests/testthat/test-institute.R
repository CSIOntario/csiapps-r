test_that("the deployment institute determines URLs and branding", {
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

test_that("the environment or a setter must supply a valid institute", {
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

test_that("empty, absent and invalid settings preserve the legacy selection", {
  original <- package_state$INSTITUTE
  withr::defer(package_state$INSTITUTE <- original)
  set_institute("csiatlantic")
  for (value in c(NA_character_, "", " ", "CSIAtlantic", "csiatlantic ", "unknown")) {
    withr::with_envvar(c(CSIAPPS_INSTITUTE = value), {
      expect_identical(SITE_URL(), "https://apps.csiatlantic.ca")
      expect_true(suppressMessages(check_secrets(sandbox = TRUE)))
    })
  }
})
