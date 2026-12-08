
<!-- README.md is generated from README.Rmd. Please edit that file -->

# csiapps <img src="man/figures/logo.png" align="right" height="139" alt="" />

<!-- badges: start -->
[![R-CMD-check](https://github.com/CSIOntario/csiapps-r/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/CSIOntario/csiapps-r/actions/workflows/R-CMD-check.yaml)
<!-- badges: end -->

Set `CSIAPPS_INSTITUTE` before starting the app. Use `csipacific`,
`csiontario`, or `csiatlantic` to select the OAuth and API host and the app
branding. Set the variable in the deployment environment or in a local
`.Renviron` file.

## Installation

`csiapps` is distributed from
[GitHub](https://github.com/CSIOntario/csiapps-r) — there is no CRAN
release, so the ref you install decides what you get:

``` r
# install.packages("remotes")
remotes::install_github("CSIOntario/csiapps-r")          # main — the last released state
remotes::install_github("CSIOntario/csiapps-r@v0.1.4")   # a pinned release (use this in apps)
remotes::install_github("CSIOntario/csiapps-r@staging")  # unreleased, pre-validation
```

Deployed apps should pin a tag rather than track `main`; on Posit Connect
Cloud that pin lives in the app’s `manifest.json` as a commit SHA. See
[CONTRIBUTING.md](CONTRIBUTING.md#branches-which-ref-serves-whom).

## Usage

Please refer to `vignette("csiapps")` and `vignette("api")` for more
information on how to use this library.

Interactive Quarto HTML documents and dashboards use `quarto_setup()` in
Quarto's standard `server.R` together with the language-neutral
`csiapps-quarto` extension. See the
[Quarto guide](https://csiontario.github.io/csiapps/quarto-docs/) for CSI
login, protected delivery, and Connect Cloud deployment.

`csiapps` is also available for Python. The [cross-language
documentation](https://csiontario.github.io/csiapps/) shows R and Python
usage side by side and includes a [parity
checklist](https://csiontario.github.io/csiapps/parity/) mapping every
function between the two.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Shipping a change to the package
itself goes through [Releasing
csiapps](https://csiontario.github.io/csiapps/releasing/) — validate
against the [`dummy-r-shiny`](https://github.com/CSIOntario/dummy-r-shiny)
harness first.
