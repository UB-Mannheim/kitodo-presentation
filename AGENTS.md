# AGENTS.md

## What this is

TYPO3 CMS extension (extension key **`dlf`**), not a plain app. PHP 8.2–8.4,
TYPO3 12.4/13.4. `Classes/` maps to namespace `Kitodo\Dlf\` — the directory
name does not match the vendor prefix. `Tests/` mirrors `Classes/` with
namespace `Kitodo\Dlf\Tests\`. The repo is large but only `Classes/`,
`Configuration/`, `Resources/`, `Tests/`, `Build/` and `public/` are
extension source; everything else (e.g. `typo3_13.4/`, `madabi/`, `contrib/`,
`issues/`, loose `*.patch` files, files `1`/`2`) is local working scratch,
not part of the extension.

This local checkout is a UB Mannheim fork. Remotes: `kitodo` (upstream
github.com/kitodo/kitodo-presentation), `origin` (stweil's fork), `UB-Mannheim`
and `code` (code.bib.uni-mannheim.de:digi/typo3.git). Upstream `main` is being
adapted for TYPO3 14; many local branches (incl. current `ubma/*` ones) target
 TYPO3 12.4. Commit subjects use bracketed scope prefixes `[BUGFIX]` /
`[FEATURE]` / `[TASK]` / `[MAINTENANCE]` (matching upstream `kitodo/main` and
the local `ubma/*` branches; the `origin/main` branch alone uses the colon
form `BUGFIX: ...`).

## OpenCode Commit-Attribution

Every commit carries `Signed-off-by`. Commits made by OpenCode additionally
carry an `Assisted-by` trailer in the form

    Assisted-by: <ModelName> <Version> (<Vendor>)

e.g.

    Assisted-by: GPT-5.4 (OpenAI)
    Assisted-by: Sonnet 4.6 (Anthropic)
    Assisted-by: Qwen 3.8-27B-Thinking (Alibaba)
    Signed-off-by: <git user.name> <git user.email>

The `Signed-off-by` value is read from the git identity (`git config
user.name` / `user.email`), so it always matches the committing user.

Both trailers are added by the `prepare-commit-msg` hook:
- `Signed-off-by` on **every** commit.
- `Assisted-by` only when OpenCode sets the env var before committing.
  `OPENCODE_MODEL` holds the full `<ModelName> <Version> (<Vendor>)` string.
  The current model (provider `maki`) is `Qwen 3.8-27B-Thinking (Alibaba)`.
  If the model is being used as an Orchestrator (farming out to sub-agents),
  only declare the Orchestrator's model name and version.

(Note: `git config format.signoff` only affects `git format-patch`, not
`git commit` — the hook is the single source for both trailers.)

So OpenCode, before `git commit`, set the variable (full model string):

    OPENCODE_MODEL="Qwen 3.8-27B-Thinking (Alibaba)" git commit -m "[BUGFIX] ..."

For commit rewrites (rebase, squash, cherry-pick, interactive reword) do
**not** set `OPENCODE_MODEL`: rebased commits keep the trailers they
already carry (the hook never duplicates them) and must not gain a new
`Assisted-by` — the rewrite itself is not AI-assisted work.

Do **not** write the trailers into the message by hand — the hook adds them.
A manually-run `git commit` (without `OPENCODE_MODEL`) still gets
`Signed-off-by`, but no `Assisted-by`.
The hook must be installed in this repo; the main repo's
`scripts/install-git-hooks.sh` does that for all submodules.

## Running the extension locally

- Local TYPO3 install for manual work lives in `typo3_13.4/` (composer
  project, gitignored). Extension code is reached via the symlink
  `public/typo3conf/ext/dlf -> ../..`, recreated by the composer
  `post-autoload-dump` script — don't delete `public/typo3conf/ext/dlf`.
- CLI commands from the TYPO3 install dir (not this repo):
  `vendor/bin/typo3 kitodo:dbdocs` regenerates
  `Documentation/Developers/Database.rst`.
- `ext_tables.sql` / TCA changes: dbdocs is generated, never hand-edit the
  generated doc page.

## Tests (Docker)

- `composer install-via-docker -- -t 12.4` (or `-t 13.4`) must run before any
  test; it reinstalls `vendor/` for that TYPO3 version.
- `composer test:unit` / `composer test:func` run `Build/Test/runTests.sh`,
  which spawns and tears down a docker compose stack (MariaDB/MySQL + Solr
  9.7 for functional tests). Solr config comes from
  `Configuration/ApacheSolr/configsets`; functional tests expect Solr at
  `solr:8983` inside the stack — they will not run without it.
- Single test file: `Build/Test/runTests.sh -s unit Tests/Unit/Foo/BarTest.php`
  (same pattern for `-s functional`); extra PHPUnit args via
  `-e "-v --filter testFoo"`; `-w` for watch mode; `-p 8.2|8.3|8.4`.
- Unit tests can also run locally (if PHP + vendor match):
  `composer test:unit:local`, or
  `vendor/bin/phpunit -c Build/Test/UnitTests.xml Tests/Unit/...`.
- Functional tests only run via Docker (`composer test:func`).
- Functional tests need a second web server on port 8001 (started by
  docker-compose) for `PageViewProxy` tests; don't assume port 8000 is the
  only one in use.
- Fixture datasets in `Tests/Fixtures`: use large, unique, grep-able `uid`s
  to avoid merge conflicts (convention in existing fixtures).

## JavaScript (webpack, under `Build/`)

- Source: `Resources/Private/JavaScript/`; output:
  `Resources/Public/JavaScript/DlfMediaPlayer/` + `Resources/Public/Css/`.
- **Built assets are committed to the repo.** A push to upstream `main`
  triggers `webpack-main-build-and-commit.yaml`, which rebuilds and commits
  them as `webpack-builder[bot]`. On PRs the build only checks.
- Trap: the `DlfMediaPlayer` webpack entry actually compiles
  `Resources/Private/JavaScript/SlubMediaPlayer/` (a rename that never
  finished). Don't "fix" paths based on the bundle name alone.
- `Build/` is a separate npm project (its own `package.json`, `.nvmrc` —
  install there with `npm ci`, not in the repo root):
  - `npm run build` (production), `npm run watch` (dev)
  - `npm run typecheck` (tsc via `../jsconfig.json` — run from `Build/`)
  - `npm test` (jest; rootDir is the repo root, roots
    `Resources/Private/JavaScript`)
  - `npm run compat` / `npm run compat-build` (eslint browser-compat checks)
- The webpack dev server (`npm run serve`, port 9000) runs **HTTPS** —
  required for AudioWorklet (Equalizer) testing.

## QA

- PHPStan: `composer phpstan` runs with `.github/phpstan_13.4.neon`;
  `.github/phpstan_12.4.neon` is the TYPO3 12.4 variant — pick the config
  matching the installed TYPO3. CI checks both.
- PSR-12 via PHP CS Fixer (`composer php-cs-fixer:check` / `:fix`), scoped to
  `Classes/`, `Configuration/`, `Tests/` only (`.php-cs-fixer.dist.php`).
  A stale `.php-cs-fixer.php-2` in the repo root is not the active config.
- `composer.lock` covers TYPO3 13; `composer.lock.v12` exists for TYPO3 12.4
  testing.

## Documentation

- Sphinx/reST under `Documentation/`; `composer docs:build` (Docker) renders
  to `Documentation-GENERATED-temp/`.

## Commit-Doku: Rebase-Doku-Liste

Auch bei **jedem Rebase/Squash in diesem Repo** (die main-Repo-Doku ist die
`presentation-commit-doku-*`-Familie) ändern sich SHAs, und zwar **kaskadierend**:
Jeder Squash erzeugt neue SHAs für **alle Commits oberhalb der Squash-Basis**
bis HEAD. Die Doku-Dateien sind nach **Commit-Datum** sortiert, die Kaskade ist
aber **topologisch** — ein Squash im September verschiebt auch Oktober-/November-
Hashes. **Checke daher bei jedem Rebase die SHAs in ALLEN Doku-Dateien per
`grep`, nicht nur in dem Teil, dessen Datum den Squash enthält.**

Anzupassende Dokumente (main repo, `doku/`):

- `presentation-commit-doku-00-uebersicht.odt` — zentrale Tabelle (alle SHAs),
  Teile-Zählungen, Stand-/Squash-Historie am Ende.
- `presentation-commit-doku-01-teil1-feb-mai-2026.odt`
- `presentation-commit-doku-02-teil2-juli-august-2026.odt`
- `presentation-commit-doku-03-teil3-september-2026.odt`
- `presentation-commit-doku-04-teil4-oktober-2026.odt`
- `presentation-commit-doku-05-teil5-november-2026.odt`
  (je Teil: nummerierte Einträge, SHA-Referenzen, Querschnitts-Themenfäden;
  bei verschmolzenen Einträgen die **laufende Nummerierung** fortsetzen)
- `presentation-commit-details.md` — kuratierte Sektion + Rebase/Squash-Mapping-Block.
- `presentation-local-changes.md` — Tabelle (eigene/Upstream-Counts), Commit-Liste,
  Themen-Zusammenfassung.
- `presentation-local-changes.odt` — wie `.md` (oft älter als das `.md`, vor der
  Bearbeitung prüfen, auf welchem Stand sie steht).

Ablauf bei einem Rebase/Squash:
1. **Backup-Branch** auf den alten HEAD anlegen (`backup/pre-<name>-<yyyymmdd>`).
2. Rebase/Squash im presentation-Repo (siehe "OpenCode Commit-Attribution":
   **kein** `OPENCODE_MODEL` für den Rewrite).
3. **Verifikation**: `git diff <alt-HEAD> <neuer-HEAD>` muss leer sein (Tree
   unverändert), `git range-diff`, Commit-Zahl, `php -l` für geänderte Dateien.
4. **SHA-Mapping** alt→neu für **alle** kaskadierten Commits erzeugen (Grundlage
   für alle Doku-Editionen).
5. **Doku-Dateien** aus Punkt oben per SHA-Mapping aktualisieren (ODT: `content.xml`
   in-place im ZIP, andere Teile byte-identisch; danach `unzip -t`). Zählungen
   (eigene-Commit-Anzahl, Teile-Counts, "über die N Commits") und Stand-/Squash-
   Historie mit anpassen.
6. **Submodule-Gitlink** im main repo (`digi/typo3.git`) auf den neuen
   presentation-HEAD setzen (separater `[MAINTENANCE]`-Commit).
7. **Kein Push** von OpenCode — der Force-Push auf die betroffenen
   Remote-Branches erfolgt manuell, erst nach Abschluss **aller** Rebase.
