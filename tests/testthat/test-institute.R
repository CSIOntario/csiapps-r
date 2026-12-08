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

test_that("empty and absent settings preserve the legacy selection", {
  original <- package_state$INSTITUTE
  withr::defer(package_state$INSTITUTE <- original)
  withr::local_envvar(CSIAPPS_INSTITUTE = NA)
  set_institute()
  expect_identical(.get_institute(), "csipacific")
  set_institute("csiontario")
  expect_identical(.get_institute(), "csiontario")
  withr::local_envvar(CSIAPPS_INSTITUTE = "")
  expect_identical(.get_institute(), "csiontario")
})

test_that("invalid settings fail instead of using the legacy selection", {
  for (value in c(" ", "CSIAtlantic", "csiatlantic ", "unknown")) {
    withr::with_envvar(c(CSIAPPS_INSTITUTE = value), {
      expect_error(SITE_URL(), "CSIAPPS_INSTITUTE")
      expect_error(check_secrets(sandbox = TRUE), "CSIAPPS_INSTITUTE")
    })
  }
})
