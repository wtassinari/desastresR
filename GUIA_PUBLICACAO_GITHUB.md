# Guide: publishing desastresR on GitHub

This guide takes the package from the local computer to a public repository on GitHub, with a documentation site, automated tests, releases, and a DOI in Zenodo. The commands assume the GitHub username `wtassinari` and the repository `desastresR`. If your username or the repository name are different, change them everywhere `wtassinari` and `desastresR` appear, including in the `DESCRIPTION`, `_pkgdown.yml`, `README.Rmd`, `CITATION.cff`, and `.zenodo.json` files and in the workflows.

The order matters: the release comes after the repository is configured, and Zenodo comes after the first release.

---

## 1. Files that make up the project

| File | Purpose |
|---|---|
| `DESCRIPTION`, `NAMESPACE`, `R/`, `man/`, `tests/`, `vignettes/` | The package itself |
| `_pkgdown.yml` | Documentation site configuration (pkgdown): reference sections, colors, language |
| `pkgdown/extra.css` | Fine-tuning for the site (hides the README logo copy; pkgdown already displays the logo in the header) |
| `.github/workflows/R-CMD-check.yaml` | Runs `R CMD check` on Linux, Windows, and macOS for each push and Pull Request |
| `.github/workflows/pkgdown.yaml` | Builds the site and publishes it to the `gh-pages` branch for each push to `main` |
| `.github/workflows/release.yaml` | When you push a `v*` tag, runs the check and creates a draft release with the tarball |
| `.github/ISSUE_TEMPLATE/` | Issue templates (bug report and improvement request) |
| `CONTRIBUTING.md` | How to report problems and submit code |
| `CODE_OF_CONDUCT.md` | Code of conduct (Contributor Covenant 2.1) |
| `CITATION.cff` | How to cite the package; GitHub shows a "Cite this repository" button |
| `inst/CITATION` | The same information for `citation("desastresR")` in R |
| `.zenodo.json` | Metadata used by Zenodo to generate the DOI |
| `LICENSE`, `LICENSE.md` | MIT license |
| `man/figures/logo.png` | Package icon (used in the README and on the site) |
| `.gitignore`, `.Rbuildignore` | What is not included in Git and what is not included in the built package |
| `GUIA_PUBLICACAO_GITHUB.md` | This guide (not included in the built package) |

---

## 2. Prerequisites

Install R, RStudio (or Positron), and Git. Check Git in the terminal:

```bash
git --version
```

In R, install the development tools (only once):

```r
install.packages(c("devtools", "usethis", "pkgdown", "desc", "spelling"))
```

---

## 3. Step 1: Check the package before publishing

Open the package project in RStudio and run:

```r
devtools::document()          # regenerates man/ and NAMESPACE from roxygen
devtools::test()              # tests (must finish without FAIL)
devtools::check()             # full check; the goal is 0 errors, 0 warnings, 0 notes
pkgdown::build_site()         # builds the site in docs/ and opens the preview in the browser
```

Version 0.2.0 of the package was checked with `R CMD check` and passed with `Status: OK` and 275 passing tests. Check that the `docs/` folder created by `build_site()` is **not** going to be pushed: it is already in `.gitignore`. The site is published by GitHub Actions, not from your computer.

To see the site at the address it will have on GitHub, run `pkgdown::preview_site()`.

---

## 4. Step 2: Create the repository on GitHub

In the browser, go to <https://github.com/new> and fill in:

- **Repository name**: `desastresR` (it must be exactly this for the site and badge addresses to work);
- **Description**: "Download, standardization and filtering of disaster records from Brazil (S2iD and Atlas Digital)";
- **Public**;
- **do not** check "Add a README file", "Add .gitignore", or "Choose a license" (the package already has its own).

Click **Create repository**.

> Alternative in R: if you have the `gh` package installed and authenticated (`gh auth login`), the command below creates the repository and pushes the code at once: `usethis::use_github(private = FALSE)`. Steps 3 and 4 of the guide are then complete.

---

## 5. Step 3: Push the code (first push)

In the terminal, inside the package folder:

```bash
git init
git add .
git commit -m "Versão 0.2.0: download real do S2iD e filtros COBRADE"
git branch -M main
git remote add origin https://github.com/wtassinari/desastresR.git
git push -u origin main
```

Before `git add`, run `git status` and review the list. `docs/`, `README.html`, `*.tar.gz`, `.Rcheck/`, and the cache folder should not appear.

**Authentication.** GitHub does not accept a password in the terminal. Use one of these options:

1. **Personal token** (recommended): GitHub → *Settings* → *Developer settings* → *Personal access tokens* → *Tokens (classic)* → *Generate new token* → check `repo` (and `workflow`, because the repository has workflows). When the terminal prompts for a password, paste the token.
2. **GitHub CLI**: `gh auth login` and then `gh auth setup-git`.
3. **SSH**: generate the key with `ssh-keygen -t ed25519 -C "your-email"`, register the public key in *Settings* → *SSH and GPG keys*, and use the address `git@github.com:wtassinari/desastresR.git` in `git remote`.

> Note: the package push must include the `.github/` folder (workflows and issue templates). If Git does not show it, it was ignored; check that the `.github/workflows/R-CMD-check.yaml` file exists.

---

## 6. Step 4: Configure the repository

In the repository, click the gear icon next to "About":

- **Description**: the same as in step 2;
- **Website**: `https://wtassinari.github.io/desastresR`;
- **Topics**: `r`, `r-package`, `desastres`, `defesa-civil`, `s2id`, `cobrade`, `brasil`, `dados-abertos`, `epidemiologia`.

In **Settings → Features**, keep **Issues** and **Discussions** enabled. The `config.yml` template links to the Discussions tab.

---

## 7. Step 5: Enable GitHub Actions

1. **Actions** tab → "I understand my workflows, go ahead and enable them" (if it appears).
2. **Settings → Actions → General → Workflow permissions** → check **Read and write permissions** and **Allow GitHub Actions to create and approve pull requests**. The pkgdown workflow needs write access to update the `gh-pages` branch.

After the first push, the `R-CMD-check` workflow starts automatically. The first run takes longer because it installs `sf`, `duckdb`, `geobr`, and `pkgdown` from scratch (about 5 to 15 minutes). `setup-r-dependencies` caches dependencies, and subsequent runs are much faster.

Click **Actions** → `R-CMD-check` → the run → *build (ubuntu-latest, release)* to see the log. If there is an error, the step that failed shows the message.

> Limitation: the real S2iD download is not tested in GitHub Actions because the portal blocks connections from outside Brazil (HTTP 403). The download tests use the real portal HTML stored in `inst/extdata/` and a simulated network, so they run anywhere.

---

## 8. Step 6: Enable GitHub Pages (documentation site)

1. **Settings → Pages**.
2. Under **Source**, choose **Deploy from a branch**.
3. Under **Branch**, choose `gh-pages` and the `/ (root)` folder. Click **Save**.

The `gh-pages` branch exists only after the first successful run of the `pkgdown` workflow. If it does not appear in the list, wait for the run to finish (Actions tab) and reload the page.

Open the site at <https://wtassinari.github.io/desastresR/>. The first deployment may take a few minutes.

The workflow runs again for each push to `main` and each published release.

---

## 9. Step 7: Protect the main branch (optional, recommended)

**Settings → Branches → Add branch protection rule**, on `main`:

- check **Require a pull request before merging**;
- check **Require status checks to pass before merging** and choose `R-CMD-check`.

This prevents anything from being merged into `main` without passing the tests.

---

## 10. Step 8: First release (version 0.2.0)

The version used for the release is the one in the `Version` field in `DESCRIPTION`. Check that it is `0.2.0` and that `NEWS.md` has the section `# desastresR 0.2.0`.

```bash
git tag v0.2.0
git push origin v0.2.0
```

The `release.yaml` workflow runs `R CMD check` and, if it passes, creates a **draft release** with the tarball `desastresR_0.2.0.tar.gz`. Open the **Releases** tab, click *Edit*, review the notes (GitHub already generates the notes from commits and Pull Requests), and click **Publish release**.

If you prefer not to use a tag: run `devtools::build()` in R, which creates `desastresR_0.2.0.tar.gz`, and attach it to the release created in **Releases → Draft a new release**.

The package can be installed using:

```r
remotes::install_github("wtassinari/desastresR")
# or a specific version:
remotes::install_github("wtassinari/desastresR@v0.2.0")
```

---

## 11. Step 9: DOI in Zenodo (for citing the package)

1. Go to <https://zenodo.org> and click **Log in → Log in with GitHub**. Authorize access.
2. At <https://zenodo.org/account/settings/github/>, find `wtassinari/desastresR` and **turn on the switch**. If the repository does not appear, click "Sync now".
3. **The first DOI is generated only when a release is published after this step.** Hence the order: connect Zenodo before the first release. If you already published 0.2.0 before connecting Zenodo, publish a new release (for example, 0.2.1).
4. Zenodo creates the DOI and displays the badge. Copy the DOI, for example `10.5281/zenodo.1234567`, and update:

**README.Rmd** (and run `devtools::build_readme()` to regenerate `README.md`):

```r
[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.1234567.svg)](https://doi.org/10.5281/zenodo.1234567)
```

Uncomment the lines in the `<!-- Zenodo DOI ... -->` section and replace `XXXXXXX`.

**CITATION.cff** (add the `doi` field):

```yaml
doi: 10.5281/zenodo.1234567
```

The final number in the DOI identifies the version; the DOI's "concept" (the one shown on the Zenodo page badge) is fixed and always points to the latest version. Use the concept DOI in the README and the version DOI in CITATION.cff.

---

## 12. Maintenance cycle (upcoming versions)

1. In `DESCRIPTION`, change the version to the development version: `0.2.0.9000` (`usethis::use_dev_version()`).
2. Make the changes in a branch (`git checkout -b nome-da-mudanca`) and open a Pull Request. `R-CMD-check` runs.
3. Before each release: update `NEWS.md`, change the version to `0.3.0` (`usethis::use_version("minor")`), commit, run `git tag v0.3.0` and `git push origin v0.3.0`.
4. Review and publish the draft release. Zenodo generates a new version DOI and the pkgdown site is updated.

`usethis::use_release_issue()` creates an issue with the checklist for each version.

---

## 13. Common problems

| Symptom | Likely cause and solution |
|---|---|
| `R-CMD-check` fails on Ubuntu because a `sf` library is missing | Usually resolved automatically: `setup-r-dependencies` installs `libgdal-dev`, `libgeos-dev`, etc. If it persists, add a step with `sudo apt-get install -y libgdal-dev libgeos-dev libudunits2-dev libproj-dev` before setup. |
| `R-CMD-check` fails with "unable to connect" or 403 | The S2iD portal blocks IP addresses outside Brazil. The package tests do not access the real portal; check whether a new test uses the network. |
| The `pkgdown` workflow fails with "URL not set" | Check the `url` field at the top of `_pkgdown.yml`. |
| The GitHub Pages page returns 404 | Wait a few minutes; check Settings → Pages to confirm that the branch is `gh-pages` and the folder is `/ (root)`; the repository name must be `desastresR`. |
| The "Cite this repository" button does not appear | `CITATION.cff` must be on `main` and valid (check at <https://citation-file-format.github.io/cff-initializer-javascript/>). |
| Zenodo does not show the repository | Authorize again at zenodo.org/account/settings/github/ and click Sync. |
| Zenodo did not generate a DOI | The release must be **published** (not a draft) and Zenodo must be connected to the repository **before** it. |
| `git push` is rejected with 403 or asks for a password | Use a token or `gh auth login`; your account password does not work. |
| `git push` is rejected with "protected branch" | Make the change in a branch and open a Pull Request. |

---

## 14. Final checklist

- [ ] `devtools::check()` without errors, warnings, or notes
- [ ] `git status` clean of `docs/`, `*.tar.gz`, `.Rcheck`
- [ ] Repository created as public, named `desastresR`
- [ ] `.github/workflows/` pushed (three workflows)
- [ ] Actions with write permission
- [ ] Pages pointing to `gh-pages`
- [ ] About with description, website, and topics
- [ ] Tag `v0.2.0` pushed and release published
- [ ] Zenodo connected and DOI in the README and CITATION.cff
- [ ] `remotes::install_github("wtassinari/desastresR")` works on a clean machine
