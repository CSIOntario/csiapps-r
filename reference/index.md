# Package index

## Functions

### Shiny

Functions for developing Shiny web applications.

- [`ui_wrapper()`](https://csiontario.github.io/csiapps-r/reference/ui_wrapper.md)
  : Wrapper UI for Shiny apps
- [`server_wrapper()`](https://csiontario.github.io/csiapps-r/reference/server_wrapper.md)
  : Wrapper server function for Shiny apps
- [`token_ready()`](https://csiontario.github.io/csiapps-r/reference/token_ready.md)
  : Is a CSIAPPS access token available yet?
- [`global_wrapper()`](https://csiontario.github.io/csiapps-r/reference/global_wrapper.md)
  : Wrap Global code for Shiny apps
- [`csiapps-institute`](https://csiontario.github.io/csiapps-r/reference/csiapps-institute.md)
  [`set_institute`](https://csiontario.github.io/csiapps-r/reference/csiapps-institute.md)
  : Select the institute for a deployment
- [`check_secrets()`](https://csiontario.github.io/csiapps-r/reference/check_secrets.md)
  : Function to check that required environment variables for APPS
  authentication are set and valid

### Quarto

Functions for authenticated interactive Quarto documents.

- [`quarto_setup()`](https://csiontario.github.io/csiapps-r/reference/quarto_setup.md)
  : Add CSI authentication to an interactive Quarto document

### REST API

Functions for interfacing with the CSIAPPS REST API.

- [`make_request()`](https://csiontario.github.io/csiapps-r/reference/make_request.md)
  : Make an authenticated API request to CSIAPPS
- [`fetch_ams_mapping()`](https://csiontario.github.io/csiapps-r/reference/fetch_ams_mapping.md)
  : Fetch the current AMS athlete mapping
- [`fetch_org_options()`](https://csiontario.github.io/csiapps-r/reference/fetch_org_options.md)
  : Fetch organisation options from the CSIAPPS registration API
- [`fetch_profiles()`](https://csiontario.github.io/csiapps-r/reference/fetch_profiles.md)
  : Fetch profiles from the CSIAPPS registration API
- [`fetch_profile()`](https://csiontario.github.io/csiapps-r/reference/fetch_profile.md)
  : Fetch a single profile from the CSIAPPS registration API

### Sandbox

Functions for simulating warehouse workflows in a local sandbox.

- [`csiapps-sandbox`](https://csiontario.github.io/csiapps-r/reference/csiapps-sandbox.md)
  : Sandbox mode for local development
- [`is_sandbox_mode()`](https://csiontario.github.io/csiapps-r/reference/is_sandbox_mode.md)
  : Check whether sandbox mode is enabled globally
- [`register_sandbox_schema()`](https://csiontario.github.io/csiapps-r/reference/register_sandbox_schema.md)
  : Register a JSON schema in the local sandbox
- [`create_sport_org()`](https://csiontario.github.io/csiapps-r/reference/create_sport_org.md)
  : Create a dummy sport organization in the sandbox
- [`create_profile()`](https://csiontario.github.io/csiapps-r/reference/create_profile.md)
  : Create dummy athlete profiles in the sandbox
- [`clear_sandbox()`](https://csiontario.github.io/csiapps-r/reference/clear_sandbox.md)
  : Clear the local sandbox
- [`browse_sandbox()`](https://csiontario.github.io/csiapps-r/reference/browse_sandbox.md)
  : Open the sandbox payload directory in the system file explorer
