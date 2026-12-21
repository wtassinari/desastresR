# Contributing to desastresR

Thank you for your interest. This document explains how to report problems, suggest improvements, and submit code changes.

## Reporting a problem or suggesting an improvement

Use the [Issues](https://github.com/wtassinari/desastresR/issues) tab. There are two templates: **Report a bug** and **Suggest an improvement**. For usage questions, use the [Discussions](https://github.com/wtassinari/desastresR/discussions) tab.

A good bug report includes:

- the smallest code excerpt that reproduces the problem;
- the full error message (if the download failed, the package shows the path to the HTML saved in `cache/debug/`);
- the output of `sessionInfo()`;
- where the code ran (a computer in Brazil, abroad, or a server). The S2iD portal blocks connections from outside Brazil, so this changes the likely cause of the error.

Problems with official data (an incorrect record, the wrong municipality) are not package bugs: `desastresR` only downloads, standardizes, and filters what Sedec/MIDR publishes. In these cases, contact the state's civil defense agency or Sedec.

## Submitting a code change

1. Fork the repository and create a branch from `main`:

   ```bash
   git clone https://github.com/YOUR_USERNAME/desastresR.git
   git checkout -b fix-municipality-filter
   ```

2. Make the change following the package's style:
   - function and argument names in Portuguese, as in the rest of the package and in `queimadasR` (documentation is in English, but user-facing error and warning messages stay in Portuguese);
   - documentation with `roxygen2` (`devtools::document()` generates the `man/` files);
   - error messages with `erro("desastresR_arg", ...)` and warnings with `aviso(...)`, so users know what to do;
   - code messages (errors and warnings) in ASCII, with accented characters written as `\u00e3`; comments and documentation may contain accented characters normally.

3. Write a test in `tests/testthat/` for the change. Tests that depend on the portal use the real HTML stored in `inst/extdata/` and a simulated network (a mocked `httr2::req_perform`), so they can run without internet access and outside Brazil.

4. Update `NEWS.md` at the top, in the section for the development version.

5. Run the checks:

   ```r
   devtools::document()
   devtools::test()
   devtools::check()
   ```

6. Commit, push to your fork, and open a Pull Request to `main`. Describe what changes, why, and cite the related issue (`Closes #12`).

GitHub Actions runs `R CMD check` on Linux, Windows, and macOS for each Pull Request. A Pull Request is accepted only if all checks pass.

## What to avoid

- Adding new dependencies unnecessarily. The current dependencies are listed in `DESCRIPTION`.
- Changing existing column or argument names without notice in `NEWS.md` (the package is still at version 0.x, but backward compatibility helps existing users).
- Inventing coordinates, dates, or classifications that do not come from the source. When information is missing, the package leaves it as `NA` and gives a warning.
- Committing downloaded data, `.tar.gz` files, the generated site (`docs/`), or `.Rcheck`.

## Code of conduct

By participating in the project, you agree to follow the [Code of Conduct](CODE_OF_CONDUCT.md).
