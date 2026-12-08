v2_response <- function(body) {
  httr2::response(
    status_code = 200L,
    headers = list(`content-type` = "application/json"),
    body = charToRaw(jsonlite::toJSON(body, auto_unbox = TRUE, null = "null"))
  )
}

test_that("registration helpers use v2 across institutes and preserve results", {
  seen <- character()
  httr2::local_mocked_responses(function(req) {
    seen <<- c(seen, req$url)
    if (grepl("organization/", req$url, fixed = TRUE)) {
      return(v2_response(list(results = list(list(id = 42L, name = "Test org")))))
    }
    profile <- list(id = 123L, person = list(first_name = "Test"))
    if (grepl("profile/123/", req$url, fixed = TRUE)) return(v2_response(profile))
    v2_response(list(count = 1L, results = list(profile)))
  })
  for (institute in VALID_INSTITUTES) {
    withr::local_envvar(c(CSIAPPS_INSTITUTE = institute))
    base <- paste0("https://apps.", institute, ".ca")
    expect_identical(CSIAPPS_USERINFO_URL(), paste0(base, "/api/csiauth/v2/me/"))
    expect_identical(CSIAPPS_AUTH_URL(), paste0(base, "/o/authorize/"))
    expect_identical(CSIAPPS_TOKEN_URL(), paste0(base, "/o/token/"))
    expect_equal(fetch_org_options(token = "fake", sandbox = FALSE),
                 list(list(label = "Test org", value = 42L)))
    expect_match(tail(seen, 1), paste0(base, "/api/registration/v2/organization/"), fixed = TRUE)
    profiles <- fetch_profiles(token = "fake", filters = list(sport_org_id = 42L), sandbox = FALSE)
    expect_equal(profiles[[1]]$id, 123L)
    expect_match(tail(seen, 1), paste0(base, "/api/registration/v2/profile/"), fixed = TRUE)
    expect_match(tail(seen, 1), "sport_org_id=42", fixed = TRUE)
    expect_equal(fetch_profile(token = "fake", profile_id = 123L, sandbox = FALSE)$id, 123L)
    expect_identical(tail(seen, 1), paste0(base, "/api/registration/v2/profile/123/"))
  }
})

test_that("AMS mapping uses the deployment institute and v2 records route", {
  withr::local_envvar(CSIAPPS_INSTITUTE = "csiatlantic")
  seen <- NULL
  httr2::local_mocked_responses(function(req) {
    seen <<- req$url
    v2_response(list(count = 0L, results = list()))
  })
  expect_equal(nrow(fetch_ams_mapping("test-source", token = "fake", sandbox = FALSE)), 0L)
  expect_match(seen, "https://apps.csiatlantic.ca/api/warehouse/v2/data-records", fixed = TRUE)
  expect_match(seen, "source_uuid=test-source", fixed = TRUE)
})

test_that("v2 warehouse sandbox routes share data with legacy routes", {
  local_clean_sandbox()
  suppressMessages(register_sandbox_schema("v2-source", test_schema()))
  schema <- suppressMessages(make_request("/api/warehouse/v2/data-sources/v2-source/", sandbox = TRUE))
  expect_identical(schema$uuid, "v2-source")
  expect_identical(schema$head_primary_definition$schema, test_schema())
  result <- suppressMessages(make_request(
    "api/warehouse/v2/ingestion/primary/", method = "POST",
    body = list(source = "v2-source", records = test_records(), subject_field = "id"),
    sandbox = TRUE
  ))
  expect_identical(result$created_records, 2L)
  read_records <- function(endpoint) suppressMessages(make_request(
    endpoint, query = list(source_uuid = "v2-source"), sandbox = TRUE
  ))
  v2 <- read_records("/api/warehouse/v2/data-records/")
  expect_length(v2$results, 2L)
  expect_identical(v2, read_records("api/warehouse/data-records"))
})
