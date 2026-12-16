#!/usr/bin/env bash
#
# Build a runnable Kitodo.Presentation demo site without Docker.
#
# The result is a live TYPO3 13.4 + SQLite site with the dlf extension
# symlinked in, configured so the PageView viewer works end-to-end (page
# image, navigation, page grid, metadata, toolbox). No Apache Solr, no
# index, no theme CSS are required.
#
# Instead of pointing the viewer at a public document (some hosts sit behind
# anti-bot challenges that a plain HTTP client cannot pass, so a pasted URL
# may fail or return HTML), the script installs a small *local* sample
# document -- committed under examples/local-sample/ (a METS file plus three
# placeholder pages, thumbnails, ALTO fulltext and per-page PDFs) -- and
# serves it on its own static HTTP port. The on-page form is
# pre-filled with that document's URL, so the viewer works completely
# offline. A *separate* port for the data also sidesteps the built-in PHP
# server's single-threaded self-reference deadlock: the app fetches the METS
# and (via its proxy) the page images server-side, and pointing them at the
# app's own port would stall it.
#
# The script bakes in the workarounds a fresh install otherwise needs
# (documented in AGENTS.md, "Local (no-Docker) test installation"):
#
#   * composer.json pins the PHP platform to 8.4.99 (Homebrew may ship a PHP
#     newer than the one the dependencies support) and pulls dlf from the
#     local checkout as a symlinked `path` repository, plus a `github`
#     repository for ubl/php-iiif-prezi-reader (its tag is not on Packagist).
#   * `enableContentLengthHeader = 0` in the site TypoScript so the
#     PageView proxy (a non-seekable guzzle stream) is not given a bogus
#     `Content-Length: 0` by cms-frontend's content-length middleware.
#   * `plugin.tx_dlf_metadata.settings.separator` set, because the setting
#     has no default and MetadataController crashes on multivalued metadata
#     when it is null.
#   * FE `cacheHash.requireCacheHashPresenceParameters['tx_dlf[id]']` and
#     `pageNotFoundOnCHashError = 0` so a viewer request carrying `tx_dlf[id]`
#     renders uncached instead of 404ing on the missing cHash.
#   * The extension setting `general.urlAllowList` contains the host of the
#     sample data: the extension refuses to fetch documents from hosts with a
#     private address (such as 127.0.0.1) unless they are listed there.
#   * A small site extension (packages/demo-config) with the validation
#     configuration, because the extension reads that from YAML files in
#     active extensions.
#   * The viewer map container height is provided by the extension itself
#     (PageView.js falls back to 57em), so no theme CSS is needed.
#
# Usage:
#   Build/Demo/setup-demo.sh [options]
#
# Options:
#   --dir <path>      Where to create the site (default: $HOME/kitodo-demo-site)
#   --port <n>        Frontend dev-server port / base URL (default: 8090, next
#                     free port used if taken)
#   --base-url <url>  Serve the site under a public base URL instead of the
#                     localhost dev server (e.g. https://host.example/demo/
#                     when an Apache vhost or reverse proxy fronts the site).
#                     It becomes the TYPO3 site base, and the web server must
#                     serve $DEMO_DIR/public at that URL. --serve is not
#                     allowed with this option.
#   --data-url <url>  Public base URL of the sample data files
#                     ($DEMO_DIR/kitodo-demo), e.g.
#                     https://host.example/demo-data. Required with --base-url
#                     unless --no-sample is given.
#   --branch <name>   dlf branch to install (default: current git branch)
#   --user <name>     Backend admin username (default: admin)
#   --password <pw>   Backend admin password. For localhost installs (no
#                     --base-url) the default demo-Passw0rd! is used when it
#                     is not given; for web installations (--base-url) a
#                     random password is generated and printed at the end if
#                     none is given (must satisfy TYPO3 policy).
#   --style <name>    Viewer theme to use (default: aurora). The available
 #                     themes are the subdirectories of Build/Demo/styles/;
 #                     each one holds its main stylesheet <name>.css and may
 #                     carry further assets (images, scripts, ...). All
 #                     themes are copied into the site, and the page carries
 #                     a floating selector so the theme can be switched at
 #                     runtime. A "Dark" checkbox next to it toggles dark
 #                     mode for styles that support it (e.g. aurora). The
 #                     choices are remembered in localStorage, so --style is
 #                     only the default for a first visit (until the user
 #                     picks something else).
#   --serve           Start both servers in the foreground after setup
#   --no-sample       Skip the local sample document (the on-page form then
#                     starts empty; paste any METS / IIIF URL)
#   -h, --help        Show this help
#
# The script is idempotent: it can be re-run against an existing site to
# re-sync it with the current checkout.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(cd "$SCRIPT_DIR/../.." && pwd)"

DEMO_DIR="${DEMO_DIR:-$HOME/kitodo-demo-site}"
DEMO_PORT="${DEMO_PORT:-8090}"
STYLE="aurora"
BRANCH="$(git -C "$REPO" branch --show-current 2>/dev/null || true)"
BRANCH="${BRANCH:-main}"
ADMIN_USER="admin"
DEFAULT_PASSWORD="demo-Passw0rd!"
# The password is resolved later, once it is known whether the site is served
# on localhost (default password allowed) or publicly via --base-url (a web
# installation must not use the default password). An explicit --password (or
# ADMIN_PASSWORD env var) always wins.
if [ -n "${ADMIN_PASSWORD:-}" ]; then
    PASSWORD_EXPLICIT=1
else
    ADMIN_PASSWORD="$DEFAULT_PASSWORD"
    PASSWORD_EXPLICIT=0
fi
PASSWORD_GENERATED=0
SERVE=0
MAKE_SAMPLE=1
BASE_URL=""
DATA_URL=""

usage() { awk 'NR==1{next} /^set -euo/{exit} {sub(/^# ?/,""); print}' "$0"; }

while [ $# -gt 0 ]; do
    case "$1" in
        --dir) DEMO_DIR="$2"; shift 2 ;;
        --port) DEMO_PORT="$2"; shift 2 ;;
        --base-url) BASE_URL="$2"; shift 2 ;;
        --data-url) DATA_URL="$2"; shift 2 ;;
        --branch) BRANCH="$2"; shift 2 ;;
        --user) ADMIN_USER="$2"; shift 2 ;;
        --password) ADMIN_PASSWORD="$2"; PASSWORD_EXPLICIT=1; shift 2 ;;
        --style) STYLE="$2"; shift 2 ;;
        --serve) SERVE=1; shift ;;
        --no-sample) MAKE_SAMPLE=0; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
    esac
done

log() { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mWARNING:\033[0m %s\n' "$*"; }
die() { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }

# --- prerequisites -------------------------------------------------------
for tool in php composer git; do
    command -v "$tool" >/dev/null 2>&1 || die "$tool is required but not found on PATH."
done

log "Extension checkout: $REPO (branch: $BRANCH)"
log "Demo site directory: $DEMO_DIR"
log "PHP: $(php -v | head -1)"

# --- pick the viewer style -------------------------------------------------
# A style is a directory under Build/Demo/styles/ containing its main
# stylesheet <name>.css; it may carry further assets (images, scripts, ...)
# that are copied alongside it, so a style can grow into a full theme.
# --style names one of those directories; it is preselected in the page's
# floating style selector. All styles are copied into the site so the
# selector can switch between them at runtime.
STYLES_DIR="$SCRIPT_DIR/styles"
[ -d "$STYLES_DIR" ] || die "Styles directory not found: $STYLES_DIR"
STYLE_DIR="$STYLES_DIR/$STYLE"
[ -d "$STYLE_DIR" ] || die "Unknown style '$STYLE'. Available styles: $(find "$STYLES_DIR" -mindepth 1 -maxdepth 1 -type d -exec basename {} \; | tr '\n' ' ')"
[ -f "$STYLE_DIR/$STYLE.css" ] || die "Style directory '$STYLE' does not contain the main stylesheet '$STYLE.css'."
# One <option> per style directory in Build/Demo/styles/; the current one is
# preselected. New styles are picked up automatically.
STYLE_OPTIONS=""
for d in "$STYLES_DIR"/*/; do
    name="$(basename "$d")"
    sel=""
    [ "$name" = "$STYLE" ] && sel=" selected"
    STYLE_OPTIONS="${STYLE_OPTIONS}<option value=\"${name}/${name}.css\"${sel}>${name}</option>"
done
log "Viewer style: $STYLE"

# --- pick ports / base URLs ----------------------------------------------
# By default the site is served by the built-in PHP dev server on localhost.
# With --base-url the site is served by a real web server (Apache, ...) that
# frontends $DEMO_DIR/public at the given URL; the sample data must then be
# reachable at --data-url (e.g. via an Apache Alias) and the dev servers are
# not started.
PUBLIC_BASE=0
find_free_port() {
    local start="$1" p
    for ((p = start; p < start + 100; p++)); do
        if ! lsof -iTCP:"$p" -sTCP:LISTEN >/dev/null 2>&1; then
            printf '%s' "$p"
            return 0
        fi
    done
    return 1
}
if [ -n "$BASE_URL" ]; then
    PUBLIC_BASE=1
    # A web installation must not ship with the well-known demo password.
    # With no explicit --password / ADMIN_PASSWORD, generate a secure random
    # one (24 chars from a set that satisfies the TYPO3 password policy:
    # lower/upper case, digit, special character) and print it at the end.
    if [ "$PASSWORD_EXPLICIT" = "0" ]; then
        # Reuse the password generated by a previous run (stored in the site
        # directory) so re-running the script does not reset the admin
        # password; generate a new one only if none is stored.
        if [ -f "$DEMO_DIR/.admin-password" ]; then
            ADMIN_PASSWORD="$(cat "$DEMO_DIR/.admin-password")"
        else
            # 24 random characters from a set containing lower case, upper
            # case, digits and a special character; retry until all four
            # character classes are present (satisfies the TYPO3 password
            # policy). pipefail is disabled in the subshell because `head -c`
            # exits before `tr` drains /dev/urandom, and the resulting
            # SIGPIPE (141) would abort the script under `set -o pipefail`.
            ADMIN_PASSWORD="$(
                set +o pipefail
                while :; do
                    p="$(LC_ALL=C tr -dc 'A-Za-z0-9!' </dev/urandom | head -c 24)"
                    case "$p" in
                        *[a-z]*[A-Z]*[0-9]*[![:alnum:]]*) break ;;
                    esac
                done
                printf '%s' "$p"
            )"
            mkdir -p "$DEMO_DIR"
            printf '%s' "$ADMIN_PASSWORD" > "$DEMO_DIR/.admin-password"
            chmod 600 "$DEMO_DIR/.admin-password"
        fi
        PASSWORD_EXPLICIT=1
        PASSWORD_GENERATED=1
    fi
    case "$BASE_URL" in
        http://*|https://*) ;;
        *) die "--base-url must be an absolute http(s) URL (trailing slash recommended)." ;;
    esac
    case "$BASE_URL" in
        */) ;;
        *) warn "--base-url should end with a slash; appending one."
           BASE_URL="${BASE_URL}/" ;;
    esac
    [ "$SERVE" = "1" ] && die "--serve cannot be used with --base-url (the external web server serves the site)."
    # A local port for the Solr emulator's data server. The bootstrap seeds
    # the solr.host/port setting from it (and the indexing step below runs a
    # short-lived server on it to index the samples). The data *files* are
    # served by the web server at $DATA_URL; only the emulator / indexing use
    # this local port. It must be set in web mode too, because the seed step
    # always references it (even with --no-sample).
    DATA_PORT="$(find_free_port "$DEMO_PORT")" || die "Could not find a free data port."
    if [ "$MAKE_SAMPLE" = "1" ]; then
        [ -n "$DATA_URL" ] || die "--data-url is required with --base-url (unless --no-sample is given)."
        case "$DATA_URL" in
            http://*|https://*) ;;
            *) die "--data-url must be an absolute http(s) URL." ;;
        esac
    fi
elif [ -n "$DATA_URL" ]; then
    die "--data-url is only meaningful with --base-url."
else
    PORT="$(find_free_port "$DEMO_PORT")" || die "Could not find a free port at/after $DEMO_PORT."
    [ "$PORT" != "$DEMO_PORT" ] && warn "Port $DEMO_PORT is busy, using $PORT."
    DATA_PORT="$(find_free_port "$((PORT + 1))")" || die "Could not find a free data port."
    BASE_URL="http://127.0.0.1:${PORT}/"
    DATA_URL="http://127.0.0.1:${DATA_PORT}"
fi

# --- create the project --------------------------------------------------
mkdir -p "$DEMO_DIR"
cd "$DEMO_DIR"

mkdir -p public/kitodo-demo
# All styles (each a directory, copied verbatim so any extra theme assets
# come along) and the widget CSS are copied; the page's floating selector
# references them by <style>/<style>.css. The --style option only decides
# which one is preselected. (No trailing slash on the glob, so the style
# *directories* are copied, not their contents.)
cp -R "$STYLES_DIR"/* "$SCRIPT_DIR/assets/"*.{css,js} public/kitodo-demo/

# The validation configuration of the demo. The extension looks for it in
# Configuration/Kitodo/Validation/<type>.yaml of every active extension, so the
# site gets a minimal extension of its own. It is generated here and not
# committed to the dlf extension, because it contains paths of this checkout and
# must not allow 127.0.0.1 on other installations.
log "Writing the site extension packages/demo-config"
VALIDATION_DIR="packages/demo-config/Configuration/Kitodo/Validation"
mkdir -p "$VALIDATION_DIR"
cat > packages/demo-config/composer.json <<'JSON'
{
    "name": "stweil/kitodo-demo-config",
    "description": "Configuration of the Kitodo.Presentation demo site, built by Build/Demo/setup-demo.sh",
    "type": "typo3-cms-extension",
    "license": "GPL-3.0-or-later",
    "version": "1.0.0",
    "require": { "typo3/cms-core": "^13.4" },
    "extra": { "typo3/cms": { "extension-key": "kitodo_demo_config" } }
}
JSON
{
    if [ "$PUBLIC_BASE" = "0" ]; then
        # The validation ignores general.urlAllowList and needs its own list to
        # accept the local data server. The list is exclusive, so the host of
        # the online examples must be included, too. A web installation gets no
        # list: there every host with a public address is accepted.
        echo "hostAllowList: '127.0.0.1, digi.bib.uni-mannheim.de'"
    fi
    # The pure-PHP XmlSchemasValidator (no Java needed) with the schemas from
    # the committed test fixtures of this checkout.
    cat <<YAML
10:
  title: 'METS / MODS / XLink (XSD)'
  description: 'Validates the document against the METS, MODS and XLink XML schemas.'
  className: 'Kitodo\Dlf\Validation\XmlSchemasValidator'
  configuration:
    mets:
      namespace: 'http://www.loc.gov/METS/'
      schemaLocation: 'file://${REPO}/Tests/Fixtures/Schemas/mets.xsd'
    mods:
      namespace: 'http://www.loc.gov/mods/v3'
      schemaLocation: 'file://${REPO}/Tests/Fixtures/Schemas/mods.xsd'
    xlink:
      namespace: 'http://www.w3.org/1999/xlink'
      schemaLocation: 'file://${REPO}/Tests/Fixtures/Schemas/xlink.xsd'
YAML
} > "$VALIDATION_DIR/demo.yaml"

log "Writing composer.json"
cat > composer.json <<JSON
{
    "name": "stweil/kitodo-demo-site",
    "description": "Demo site for Kitodo.Presentation (no Docker), built by Build/Demo/setup-demo.sh",
    "type": "project",
    "license": "GPL-3.0-or-later",
    "require": {
        "typo3/cms-core": "^13.4",
        "typo3/cms-backend": "^13.4",
        "typo3/cms-frontend": "^13.4",
        "typo3/cms-fluid-styled-content": "^13.4",
        "typo3/cms-belog": "^13.4",
        "typo3/cms-install": "^13.4",
        "typo3/cms-fluid": "^13.4",
        "kitodo/presentation": "dev-${BRANCH}",
        "stweil/kitodo-demo-config": "^1.0"
    },
    "repositories": [
        {
            "type": "path",
            "url": "${REPO}",
            "options": { "symlink": true }
        },
        {
            "type": "path",
            "url": "packages/*",
            "options": { "symlink": true }
        },
        {
            "type": "github",
            "url": "https://github.com/kitodo/php-iiif-prezi-reader.git"
        }
    ],
    "minimum-stability": "dev",
    "prefer-stable": true,
    "config": {
        "platform": { "php": "8.4.99" },
        "preferred-install": "source",
        "allow-plugins": {
            "typo3/class-alias-loader": true,
            "typo3/cms-composer-installers": true
        }
    },
    "extra": { "typo3/cms": { "web-dir": "public" } }
}
JSON

log "composer install (this can take a while the first time)"
if [ -f composer.lock ] && ! grep -q '"name": "stweil/kitodo-demo-config"' composer.lock; then
    # A site from an older version of this script: add the site extension to the
    # lock file, because "composer install" refuses an outdated one.
    composer update --no-interaction --no-progress stweil/kitodo-demo-config
else
    composer install --no-interaction --no-progress
fi

# --- local sample document -----------------------------------------------
# A self-contained sample (METS + 3 placeholder pages, thumbnails, ALTO
# fulltext and per-page PDFs) committed under examples/local-sample/. The METS
# uses absolute FLocat URLs, so rewrite its __DATA_BASE__ placeholder to the
# data server's base URL and drop the files where the data server serves them
# ($DEMO_DIR/kitodo-demo on $DATA_PORT).
if [ "$MAKE_SAMPLE" = "1" ]; then
    log "Installing the local sample documents (examples/)"
    mkdir -p "$DEMO_DIR/kitodo-demo"
    # The image sample is installed at the top level of the data root.
    cp "$SCRIPT_DIR/examples/local-sample/"* "$DEMO_DIR/kitodo-demo/"
    sed -i.bak "s|__DATA_BASE__|${DATA_URL}|g" "$DEMO_DIR/kitodo-demo/sample_mets.xml" && rm -f "$DEMO_DIR/kitodo-demo/sample_mets.xml.bak"
    SAMPLE_URL="${DATA_URL}/sample_mets.xml"
    # The second local sample reuses the same physical page / thumbnail /
    # fulltext files, but is a distinct logical document (own title, two
    # pages), so the multi-view can compare two documents side by side.
    sed -i.bak "s|__DATA_BASE__|${DATA_URL}|g" "$DEMO_DIR/kitodo-demo/sample_mets_2.xml" && rm -f "$DEMO_DIR/kitodo-demo/sample_mets_2.xml.bak"
    SAMPLE2_URL="${DATA_URL}/sample_mets_2.xml"
    # Intro link into a pre-populated two-document multi-view (both local
    # samples). The demo has no Solr / search, so this is the only way a
    # multi-view can start with more than the one document of the root page.
    # SAMPLE_URL / SAMPLE2_URL are baked in here (known at this point); only
    # __BASE_PATH__ stays a placeholder, resolved by the sed below (which
    # expands __MULTIVIEW_TEXT__ before __BASE_PATH__).
    MULTIVIEW_TEXT=" The <a href=\"__BASE_PATH__?tx_dlf%5Bid%5D=${SAMPLE_URL}&amp;tx_dlf%5Bmultiview%5D=1&amp;tx_dlf%5BmultiViewSource%5D%5B0%5D=${SAMPLE2_URL}\">multi-view</a> compares the two local sample documents side by side."
    # The audio / video / 3D samples each live in their own subdirectory (so
    # they can share file names like sample.mp4 / poster.jpg) and their METS
    # files use the same __DATA_BASE__ placeholder, resolved to the sample's
    # own subdirectory.
    AV3D_SOURCES=()
    AV3D_SAMPLES=()
    for dir in "$SCRIPT_DIR/examples/"*/; do
        name="$(basename "$dir")"
        [ "$name" = "local-sample" ] && continue
        [ -f "${dir}sample_mets.xml" ] || continue
        # Copy the directory itself (name + contents) into the data root so each
        # sample lives in its own subdirectory (they share file names).
        cp -R "$SCRIPT_DIR/examples/$name" "$DEMO_DIR/kitodo-demo/"
        sed -i.bak "s|__DATA_BASE__|${DATA_URL}/${name}|g" "$DEMO_DIR/kitodo-demo/${name}/sample_mets.xml" && rm -f "$DEMO_DIR/kitodo-demo/${name}/sample_mets.xml.bak"
        AV3D_SOURCES+=("$name")
        AV3D_SAMPLES+=("${DATA_URL}/${name}/sample_mets.xml")
    done
    # The newspaper sample is the ideal single anchor METS (whole newspaper,
    # all years) plus one year METS per year; each year file covers all issues
    # of that year and links them to the live digi issue documents.
    NEWS_DIR="$SCRIPT_DIR/examples/newspaper"
    cp "$NEWS_DIR/DeutReunP_856399094_anchor.xml" "$DEMO_DIR/kitodo-demo/"
    # Year files are optional; guard the glob so a checkout without them (e.g. a
    # pre-newspaper-sample revision) does not leave it as a literal path and
    # break the copy / sed below.
    shopt -s nullglob
    NEWS_YEAR_FILES=("$NEWS_DIR"/DeutReunP_856399094_*_year.xml)
    shopt -u nullglob
    [ "${#NEWS_YEAR_FILES[@]}" -gt 0 ] && cp "${NEWS_YEAR_FILES[@]}" "$DEMO_DIR/kitodo-demo/"
    for f in DeutReunP_856399094_anchor.xml "${NEWS_YEAR_FILES[@]##*/}"; do
        sed -i.bak "s|__DATA_BASE__|${DATA_URL}|g" "$DEMO_DIR/kitodo-demo/$f" && rm -f "$DEMO_DIR/kitodo-demo/$f.bak"
    done
    NEWS_ANCHOR_URL="${DATA_URL}/DeutReunP_856399094_anchor.xml"
else
    SAMPLE_URL=""
    SAMPLE2_URL=""
    MULTIVIEW_TEXT=""
    AV3D_SOURCES=()
    AV3D_SAMPLES=()
    NEWS_ANCHOR_URL=""
fi

# Build the <option> list for the on-page "Examples" <select>. The digi
# samples are always present; the local samples (when generated) are added
# after them. Nothing is preselected: a hidden blank placeholder option keeps
# the select from implying a document is already open, and the inline script
# (below) syncs the selection with the URL form in both directions.
EXAMPLE_OPTIONS="<option value=\"https://digi.bib.uni-mannheim.de/periodika/fileadmin/data/DeutReunP_856399094_18710504/DeutReunP_856399094_18710504.xml\">Reichsanzeiger, 04.05.1871</option><option value=\"https://digi.bib.uni-mannheim.de/fileadmin/digi/1885328680/1885328680.xml\">Mannheimer Privilegien, 1652</option><option value=\"https://digi.bib.uni-mannheim.de/fileadmin/digi/1799303241/1799303241.xml\">Gemeinde-Registratur-Ordnung, 1843</option><option value=\"https://digi.bib.uni-mannheim.de/fileadmin/digi/1840280522/1840280522.xml\">Knabenhorten (Vortrag), 1887</option>"
if [ "$MAKE_SAMPLE" = "1" ]; then
    EXAMPLE_OPTIONS="${EXAMPLE_OPTIONS}<option value=\"${SAMPLE_URL}\">Local sample (offline)</option>"
    # The audio / video / 3D samples follow the image sample, so the on-page
    # selector offers a non page-image example for each media type. Friendly
    # labels are looked up by directory name; unknown ones fall back to the
    # directory name itself.
    av3d_label() {
        case "$1" in
            audio-sample) echo "Audio sample (offline)" ;;
            video-sample) echo "Video sample (offline)" ;;
            model3d-sample) echo "3D model sample (offline)" ;;
            *) echo "$1" ;;
        esac
    }
    for i in "${!AV3D_SOURCES[@]}"; do
        EXAMPLE_OPTIONS="${EXAMPLE_OPTIONS}<option value=\"${AV3D_SAMPLES[$i]}\">$(av3d_label "${AV3D_SOURCES[$i]}")</option>"
    done
    # The newspaper anchor (toplevel type "newspaper") drives the calendar's
    # years view and the table of contents' full hierarchy, so it is the
    # offline example of the periodical navigation.
    EXAMPLE_OPTIONS="${EXAMPLE_OPTIONS}<option value=\"${NEWS_ANCHOR_URL}\">Reichsanzeiger (newspaper anchor, offline)</option>"
fi
# The hidden placeholder is listed first so the select renders blank until
# the user picks an example (a plain disabled placeholder is still "selected"
# by default, so the browser would show it; `hidden` keeps it out of the
# display while keeping it a valid reset target).
EXAMPLE_OPTIONS="<option value=\"\" hidden></option>${EXAMPLE_OPTIONS}"

# --- write the frontend TypoScript (stored in a sys_template record) ------
# The site may be served under a subpath (see --base-url, e.g.
# https://host/demo/). The on-page links to the other demo pages must be
# relative to that base, not to the web root, so compute the base path here
# ("http://host/demo/" -> "/demo/"; "http://host/" -> "/") and substitute it.
BASE_PATH="${BASE_URL#*://}"
BASE_PATH="/${BASE_PATH#*/}"

log "Writing frontend TypoScript (demo.typoscript)"
cat > demo.typoscript <<'TS'
@import 'EXT:fluid_styled_content/Configuration/TypoScript/setup.typoscript';
@import 'EXT:fluid_styled_content/Configuration/TypoScript/Styling/setup.typoscript';
# NB: FSC's styling TypoScript references {$styles.content.textmedia.*}
# constants. Those resolve against the *constants* tree, so they are loaded
# into the sys_template's `constants` field (see the bootstrap.php below), not
# here — an @import inside this setup tree would not be available for {$...}
# substitution and the placeholders would leak into the served CSS.
@import 'EXT:dlf/Configuration/TypoScript/setup.typoscript';

config {
    pageTitle = 'Kitodo.Presentation demo'
    metaCharset = utf-8
    # cms-frontend's content-length middleware stamps Content-Length =
    # body->getSize() on every FE response. The PageView proxy body is a
    # non-seekable guzzle stream, whose getSize() is null, producing a bogus
    # "Content-Length: 0" that makes clients read an empty body. Disable it
    # so the proxy streams via connection-close / chunked framing.
    enableContentLengthHeader = 0
}

plugin.tx_dlf {
    persistence {
        storagePid = 100
    }
    settings {
        storagePid = 100
    }
}

plugin.tx_dlf_pageview {
    settings {
        # Route image / fulltext / score URLs through the local DLF proxy so
        # they are same-origin. Needed when the document's image host sends
        # no CORS headers, which would otherwise make the browser block the
        # cross-origin canvas render and show a blank viewer.
        useInternalProxy = 1
        # The "Fullscreen Mode" button toggles browser fullscreen on this
        # element. #main is the common ancestor of the page view, the
        # navigation and the toolbox, so fullscreening it keeps them visible
        # (the demo fullscreen layout in demo-widgets.css hides the other
        # frames and lays these three out). Without it, only the map
        # container goes fullscreen and the fulltext / nav / toolbox vanish.
        fullscreenElementId = main
    }
}

plugin.tx_dlf_navigation {
    settings {
        features = pageFirst,pageBack,pageSelect,pageForward,pageLast,doublePage
        pageStep = 5
    }
}

plugin.tx_dlf_metadata {
    settings {
        # No default exists for this setting (FlexForm only); without it
        # MetadataController::mergeMetadata() throws a TypeError on
        # multivalued metadata.
        separator = #
    }
}

plugin.tx_dlf_toolbox {
    settings {
        # The order of this list is the DOM order of the toolbox tools. It
        # starts with the view controls (zoom, rotation, fullscreen) because
        # those are the most important and should sit on top; the aurora theme
        # additionally groups the remaining tools into clusters via CSS order.
        # rotationTool / zoomTool always work (plain map view controls); the
        # remaining tools only render buttons when the current document has
        # the matching content (annotation lists, audio/video files, fulltext,
        # 3D model, score file, ...). multiViewAddSourceTool is last (a
        # convenience action, not a primary view control).
        tools = zoomTool,rotationTool,fulltextTool,imageManipulationTool,annotationTool,audioVideoTool,modelDownloadTool,imageDownloadTool,fulltextDownloadTool,fileDownloadTool,scoreTool,searchInDocumentTool,viewerSelectionTool,multiViewAddSourceTool
        # The fulltext control appends the OCR text to the element named here.
        # It has no default, so without it getElementById("") is null and the
        # text is silently skipped (the region overlay still works, since that
        # is a separate OpenLayers layer). Point it at the fulltext container
        # the PageView template renders (the "#" is kept, as this parser keeps
        # the value verbatim).
        fullTextScrollElement = #tx-dlf-toolbox-fulltext-selection
        # 0 = show the fulltext after clicking the toggle, 1 = on load.
        activateFullTextInitially = 0
    }
}

plugin.tx_dlf_pagegrid {
    settings {
        paginate {
            itemsPerPage = 12
        }
    }
}

# The table of contents. For newspaper issues it renders the whole logical
# hierarchy (newspaper -> year -> month -> day -> issue); entries whose METS
# node carries an mptr (the toplevel newspaper node and the year node) link to
# the external anchor / year overview documents.
plugin.tx_dlf_tableofcontents {
    settings {
        storagePid = 100
        # Expand the full hierarchy instead of only the active branch.
        showFull = 1
    }
}

# The calendar. It is the newspaper overview: opened with the anchor document
# (toplevel type "newspaper") it lists all years (dlf_calendar years view);
# opened with a year document (toplevel type "year") it shows the day calendar
# of that year's issues. Neither view needs Solr — when the documents are not
# indexed they fall back to the mptr links in the METS table of contents.
plugin.tx_dlf_calendar {
    settings {
        storagePid = 100
        # Do not pad the year list with empty decades.
        showEmptyYears = 0
    }
}

# The audio / video media player. It renders nothing for documents that have
# no audio or video file in a configured use group, so it only appears for the
# AV sample documents.
plugin.tx_dlf_mediaplayer {
    settings {
    }
}

# The embedded 3D viewer. It renders nothing unless the current document's
# toplevel type is "object" and page 1 has a model file in the model use group
# (default DEFAULT), so it only appears for the 3D sample document. It falls
# back to the built-in model-viewer for glb / gltf, so no external 3D viewer
# needs to be installed.
plugin.tx_dlf_embedded3dviewer {
    settings {
    }
}

# The OAI-PMH endpoint (a Solr-backed OAI provider; it serves raw OAI-PMH XML
# from the /oai page, which gets a raw-XML TypoScript override further below).
plugin.tx_dlf_oaipmh {
    settings {
        title = Kitodo.Presentation demo OAI-PMH
        storagePid = 100
        limit = 5
        expired = 1800
        solrLimit = 50000
    }
}

# The validation form. It validates an arbitrary XML document URL against the
# configured validators and lists the results. The form is an ordinary HTML
# page (unlike /oai), so it needs no raw-XML TypoScript override.
plugin.tx_dlf_validation {
    settings {
        # The name of the validation configuration, which is the file
        # packages/demo-config/Configuration/Kitodo/Validation/demo.yaml.
        type = demo
    }
}
# The multi-view plugin: a draggable grid of <iframe>s, each embedding the page
# viewer for one document. It shares the root page with the single-document
# viewer plugins; the two layouts are switched by the tx_dlf[multiview] URL
# param (handled by the CSS/JS in demo-widgets). Merely defining this block is
# what makes the toolbox's "Add document" (multiViewAddSourceTool) tool appear.
# multiDocumentTypes is left empty on purpose: the demo compares independent
# documents side by side, so a single document must never be expanded into its
# child documents.
plugin.tx_dlf_multiview {
    settings {
        multiDocumentTypes =
    }
}
plugin.tx_dlf_search {
    settings {
        # The emulated Solr core record (tx_dlf_solrcores uid, seeded by
        # bootstrap.php). The Solr *server* connection (host/port) comes from
        # the dlf extension config, which the bootstrap patches to point at the
        # data server running the Solr emulator (see assets/solr-emulator.php).
        solrcore = 9001
        storagePid = 100
        # Search results link to the single-document viewer on the root page
        # (uid 1) with tx_dlf[id] = the result's document uid.
        targetPidPageView = 1
    }
}
page = PAGE
page.shortcutIcon = kitodo-favicon.ico
page {
    # The floating widget styles (never switched at runtime, so safe to let
    # TYPO3 concatenate). The viewer style itself is NOT included via
    # includeCSS: the widget JS below creates its own <link id="dlf-demo-css">
    # pointing at kitodo-demo/<name>/<name>.css, because TYPO3's asset
    # pipeline concatenates includeCSS files into a single merged-*.css,
    # which a runtime link-href swap could not address.
    includeCSS.dlfDemoWidgets = kitodo-demo/demo-widgets.css
    # The widget JS is an external file (not inline in the TEXT cObject below)
    # because TYPO3's HTML sanitizer mangles inline <script> blocks (it strips
    # the curly braces of JS function bodies).
    includeJSFooter.dlfDemoWidgets = kitodo-demo/demo-widgets.js
}
# The viewer and the multi-view are two mutually exclusive views of the root
# page. PageViewController 308-redirects unconditionally whenever
# tx_dlf[multiViewSource] is present, so dlf_pageview must NOT be rendered on
# the grid request -- otherwise the grid (whose iframes load this same page)
# would 308-redirect into an infinite loop. Render exactly one set of content
# elements per request, selected by tx_dlf[multiview]: the grid plugin when
# multiview=1, the single-document viewer otherwise (this includes the
# page-viewer embedded in the grid's iframes, which carry
# tx_dlf[multiviewembedded] instead of multiview and no multiViewSource, so no
# redirect fires there).
#
# The request condition lives at the top level of the TypoScript (a request
# condition nested inside the "page { }" COA drops all following content); the
# content selection is a top-level cObject referenced by the root page.
# {#...} is the DBAL field-quoting syntax the frontend CONTENT object uses for
# column references in a where clause.
lib.demoContent < styles.content.get
[request && like(traverse(request.getQueryParams(), 'tx_dlf/multiview'), '1')]
lib.demoContent.select.where = {#colPos}=0 AND {#list_type}='dlf_multiview'
[else]
lib.demoContent.select.where = {#colPos}=0 AND {#list_type}!='dlf_multiview'
[end]

# The page body differs per page, selected by the page uid: the root page (uid
# 1) shows the viewer scaffold and widgets; /oai (uid 101) is a raw OAI-PMH XML
# endpoint; /validation (uid 102) is a plain page with only the form.
[page['uid'] == 1]
page.10 = COA
page.10 {
    10 = TEXT
    10 {
        value = <h1><a href="__BASE_PATH__">Kitodo.Presentation viewer</a></h1><p>Open a document in the viewer. You can also search the local samples.__MULTIVIEW_TEXT__</p><p class="dlf-demo-links"><a href="__BASE_PATH__oai">OAI-PMH</a> &middot; <a href="__BASE_PATH__validation">XML validation</a> &middot; <a href="__BASE_PATH__search">search (emulated Solr)</a></p><form method="get" action=""><label for="dlf-demo-doc">METS / IIIF URL: </label><input type="text" id="dlf-demo-doc" name="tx_dlf[id]" value="__SAMPLE_URL__" size="70"><button type="submit">Open</button><span class="dlf-demo-examples"><label for="dlf-demo-example">Examples:</label><select id="dlf-demo-example">__EXAMPLE_OPTIONS__</select></span></form><div class="dlf-demo-styles"><label for="dlf-demo-style">Style</label><select id="dlf-demo-style" data-base="__BASE_PATH__kitodo-demo/">__STYLE_OPTIONS__</select><label for="dlf-demo-dark"><input type="checkbox" id="dlf-demo-dark">Dark</label></div>
        insertData = 1
        htmlSanitize = 0
    }
    # Wrap the content in <div id="main"> so the demo stylesheets can
    # address the plugin frames (#main .frame:has(...)). The content elements
    # are rendered by lib.demoContent (defined above), which selects the
    # multi-view grid or the single-document viewer based on tx_dlf[multiview].
    20 = TEXT
    20.value = <div id="main">
    30 < lib.demoContent
    40 = TEXT
    40.value = </div>
}
[end]

# /oai: an OAI-PMH endpoint, not a normal HTML page. The controller forces the
# response to XML; this block strips the HTML scaffolding (doctype, <html>,
# head, content wrap) and sets the Content-Type so the page is pure OAI-PMH XML.
[page['uid'] == 101]
config {
    disableAllHeaderCode = 1
    xhtml_cleaning = none
    admPanel = 0
    debug = 0
    metaCharset = utf-8
    additionalHeaders.10.header = Content-Type:text/xml;charset=utf-8
    disablePrefixComment = 1
    linkVars >
}
page.10 < styles.content.get
tt_content.stdWrap >
tt_content.stdWrap.editPanel = 0
lib.contentElement.templateRootPaths.5 = EXT:dlf/Resources/Private/fluid_styled_content/Templates
[end]

# /validation: a plain page (no viewer scaffold) showing only the form. The
# form's URL field is pre-filled with the local sample METS by the widget JS,
# which reads the URL from the data-sample attribute on this marker element
# (the sample URL is baked at setup time, so it cannot live in the static JS).
[page['uid'] == 102]
page.10 = COA
page.10 {
    10 = TEXT
    10 {
        value = <h1><a href="__BASE_PATH__">Kitodo.Presentation viewer</a></h1><p>Validate a METS / IIIF / any XML document against the configured schemas. Paste a URL below (the local sample is pre-filled) and click <strong>Validate</strong>. The result appears underneath the form.</p><div id="dlf-demo-validation" data-sample="__SAMPLE_URL__" hidden></div><div class="dlf-demo-styles"><label for="dlf-demo-style">Style</label><select id="dlf-demo-style" data-base="__BASE_PATH__kitodo-demo/">__STYLE_OPTIONS__</select><label for="dlf-demo-dark"><input type="checkbox" id="dlf-demo-dark">Dark</label></div>
        insertData = 1
        htmlSanitize = 0
    }
    20 = TEXT
    20.value = <div id="main">
    30 < styles.content.get
    40 = TEXT
    40.value = </div>
}
[end]
# /search: the dlf_search plugin, backed by the emulated Apache Solr (see
# assets/solr-emulator.php). The form and the results are rendered by the
# plugin; a result links to the single-document viewer on the root page with
# tx_dlf[id] = the result's document uid. Content is wrapped in <div id="main">
# so the demo stylesheets can address the frames like the other pages.
[page['uid'] == 103]
page.10 = COA
page.10 {
    10 = TEXT
    10 {
        value = <h1><a href="__BASE_PATH__">Kitodo.Presentation viewer</a></h1><p>Search the local sample documents. The results are served by the emulated Apache Solr; clicking a result opens the document in the viewer.</p><div class="dlf-demo-styles"><label for="dlf-demo-style">Style</label><select id="dlf-demo-style" data-base="__BASE_PATH__kitodo-demo/">__STYLE_OPTIONS__</select><label for="dlf-demo-dark"><input type="checkbox" id="dlf-demo-dark">Dark</label></div>
        insertData = 1
        htmlSanitize = 0
    }
    20 = TEXT
    20.value = <div id="main">
    30 < styles.content.get
    40 = TEXT
    40.value = </div>
}
[end]
TS
# Escape the "&" characters of __MULTIVIEW_TEXT__ (the HTML link's &amp;) for
# sed, where an unescaped & in the replacement means "the whole match".
MULTIVIEW_TEXT_SED=${MULTIVIEW_TEXT//&/\\&}
sed -i.bak -e "s|__SAMPLE_URL__|${SAMPLE_URL}|g" -e "s|__EXAMPLE_OPTIONS__|${EXAMPLE_OPTIONS}|g" -e "s|__STYLE_OPTIONS__|${STYLE_OPTIONS}|g" -e "s|__MULTIVIEW_TEXT__|${MULTIVIEW_TEXT_SED}|g" -e "s|__BASE_PATH__|${BASE_PATH}|g" demo.typoscript && rm -f demo.typoscript.bak

# --- write the bootstrap/seed script -------------------------------------
# Patches the FE cache-hash settings and seeds the database (storage page,
# sys_template, viewer plugins). Idempotent.
log "Writing bootstrap.php (settings patch + database seed)"
cat > bootstrap.php <<'PHP'
<?php
declare(strict_types=1);

// 0. Bootstrap TYPO3 and add the default extension configuration to
//    settings.php. On a re-run, 'typo3 setup --force' writes a new settings.php
//    without it, and the patch below needs the complete configuration.
$classLoader = require __DIR__ . '/vendor/autoload.php';
\TYPO3\CMS\Core\Core\SystemEnvironmentBuilder::run(1, \TYPO3\CMS\Core\Core\SystemEnvironmentBuilder::REQUESTTYPE_CLI);
\TYPO3\CMS\Core\Core\Bootstrap::init($classLoader, true);
\TYPO3\CMS\Core\Utility\GeneralUtility::makeInstance(\TYPO3\CMS\Core\Configuration\ExtensionConfiguration::class)
    ->synchronizeExtConfTemplateWithLocalConfigurationOfAllExtensions();

// 1. Make the DLF viewer render uncached when tx_dlf[id] is present.
//    Without these two settings a viewer request 404s on the missing cHash.
$settingsFile = __DIR__ . '/config/system/settings.php';
if (is_file($settingsFile)) {
    $cfg = require $settingsFile;
    $cfg['FE']['cacheHash']['requireCacheHashPresenceParameters']['tx_dlf[id]'] = true;
    $cfg['FE']['pageNotFoundOnCHashError'] = '0';
    // Point the dlf extension's Solr connection at the local data server, which
    // serves the emulated Apache Solr under /solr/ (see assets/solr-emulator.php,
    // included by data-router.php). This is what lets the search plugin and the
    // indexer talk to "Solr" without a real Solr server.
    //   * solr.host/port -> the data server. DATA_PORT reaches bootstrap.php as
    //     the DLF_DEMO_DATA_PORT environment variable (the heredoc is quoted, so
    //     the shell value cannot be inlined directly).
    //   * solr.path -> "/" (the extension default). Solarium always prepends its
    //     own context "solr", so the base URL is <host>:<port>/solr/... -- the
    //     path must NOT repeat it, or the request hits /solr/solr/... and the
    //     emulator answers 404.
    //   * requiredMetadataFields -> "document_format" only. The default also
    //     requires "record_id", but the local samples have none, so indexing
    //     them would be rejected by the mandatory-field validation.
    if (!isset($cfg['EXTENSIONS']['dlf']['solr'], $cfg['EXTENSIONS']['dlf']['general'])) {
        fwrite(STDERR, "settings.php has no configuration of the dlf extension\n");
        exit(1);
    }
    $cfg['EXTENSIONS']['dlf']['solr']['host'] = '127.0.0.1';
    // DATA_PORT is passed in by the shell as an environment variable (the
    // bootstrap.php heredoc is quoted, so it cannot interpolate the shell
    // value directly); it is the port of the data server running the
    // Solr emulator.
    $cfg['EXTENSIONS']['dlf']['solr']['port'] = (int) getenv('DLF_DEMO_DATA_PORT');
    $cfg['EXTENSIONS']['dlf']['solr']['path'] = '/';
    $cfg['EXTENSIONS']['dlf']['general']['requiredMetadataFields'] = 'document_format';
    // Documents are only fetched from hosts with a public address unless
    // the host is listed. The host of the sample data is 127.0.0.1 for the
    // local demo, and a web server may resolve its own name to a private
    // address.
    $cfg['EXTENSIONS']['dlf']['general']['urlAllowList'] = (string) parse_url((string) getenv('DLF_DEMO_DATA_URL'), PHP_URL_HOST);
    file_put_contents($settingsFile, "<?php return " . var_export($cfg, true) . ";\n");
    echo "settings.php: FE cache-hash + Solr (emulated) + URL allow list patched\n";
}

// 2. Database access.
$pool = \TYPO3\CMS\Core\Utility\GeneralUtility::makeInstance(\TYPO3\CMS\Core\Database\ConnectionPool::class);

// 2b. Clear any previously-indexed copies of the local sample documents.
//     The indexing step at the end of setup-demo.sh re-indexes them into the
//     emulated Solr; the real indexer (kitodo:index) refuses to touch a
//     location already present in tx_dlf_documents, so stale rows from an
//     earlier run must be removed first or re-runs would skip (re)indexing.
//     The sample URLs are passed in via the DLF_DEMO_SAMPLE_URLS env var (a
//     newline-separated list; empty when --no-sample is used, in which case
//     nothing is cleared and the indexing step is skipped).
if (($sampleUrls = getenv('DLF_DEMO_SAMPLE_URLS')) !== false && trim($sampleUrls) !== '') {
    $docTable = $pool->getConnectionForTable('tx_dlf_documents');
    foreach (explode("\n", $sampleUrls) as $loc) {
        $loc = trim($loc);
        if ($loc !== '') {
            $docTable->delete('tx_dlf_documents', ['location' => $loc, 'pid' => 100]);
        }
    }
    echo "settings.php: cleared previously-indexed sample documents\n";
}

$typoScript = file_get_contents(__DIR__ . '/demo.typoscript');

// 3. Storage page (uid 100), hidden from routing.
$pages = $pool->getConnectionForTable('pages');
$pages->delete('pages', ['uid' => 100]);
$pages->insert('pages', [
    'uid' => 100, 'pid' => 0, 'title' => 'DLF data storage',
    'slug' => '/dlf-data', 'doktype' => 1, 'hidden' => 1,
]);
// Subpages of the root page (uid 1). Each carries a special layout selected by
// the [page['uid'] == ...] blocks in the TypoScript above.
$pages->delete('pages', ['uid' => 101]);
$pages->insert('pages', [
    'uid' => 101, 'pid' => 1, 'title' => 'OAI-PMH',
    'slug' => '/oai', 'doktype' => 1, 'hidden' => 0,
]);
$pages->delete('pages', ['uid' => 102]);
$pages->insert('pages', [
    'uid' => 102, 'pid' => 1, 'title' => 'XML validation',
    'slug' => '/validation', 'doktype' => 1, 'hidden' => 0,
]);
$pages->delete('pages', ['uid' => 103]);
$pages->insert('pages', [
    'uid' => 103, 'pid' => 1, 'title' => 'Search',
    'slug' => '/search', 'doktype' => 1, 'hidden' => 0,
]);

// 4. Register the metadata formats (pid = storage pid). The type must match
//    the mdWrap @MDTYPE in upper case; without the rows the parser class is
//    unknown and the document's metadata is not parsed ("No supported
//    descriptive metadata found ...").
$formatsTable = $pool->getConnectionForTable('tx_dlf_formats');
$formats = [
    [5001, 'ALTO', 'alto', 'http://www.loc.gov/standards/alto/ns-v2#', 'Kitodo\\Dlf\\Format\\Alto'],
    [5002, 'MODS', 'mods', 'http://www.loc.gov/mods/v3', 'Kitodo\\Dlf\\Format\\Mods'],
];
foreach ($formats as [$uid, $type, $root, $namespace, $class]) {
    $formatsTable->delete('tx_dlf_formats', ['uid' => $uid]);
    $formatsTable->insert('tx_dlf_formats', [
        'uid' => $uid, 'pid' => 100, 'deleted' => 0,
        'type' => $type, 'root' => $root, 'namespace' => $namespace,
        'class' => $class,
    ]);
}

// 4b. Metadata field definitions (tx_dlf_metadata). The dlf_metadata template
//     only renders fields that have a row here (it iterates over the rows to
//     decide what to show). Author / place / year are filled directly by the
//     Mods parser class, so they need no xpath; title and description come
//     from tx_dlf_metadataformat rows (below), one per format, keyed by
//     parent_id -> tx_dlf_metadata.uid and encoded -> tx_dlf_formats.uid.
//     The wrap column is parsed as TypoScript (key. / value. / all.), like
//     in the dfg-viewer seed data.
$metadataTable = $pool->getConnectionForTable('tx_dlf_metadata');
$metadataFormatTable = $pool->getConnectionForTable('tx_dlf_metadataformat');
// The wrap column holds TypoScript (key. / value. / all.). It must contain a
// REAL newline between the key. and value. lines (a literal "\n" would be
// stored verbatim, so use actual line breaks).
$dtdd = "key.wrap = <dt>|</dt>\nvalue.wrap = <dd>|</dd>";
$metadataFields = [
    // uid, label, index_name, wrap, format rows [encoded, xpath], format count
    [5101, 'Title', 'title',
        "key.wrap = <dt class=\"tx-dlf-title\">|</dt>\nvalue.wrap = <dd class=\"tx-dlf-title\">|</dd>",
        [[5002, './mods:titleInfo[not(@type="uniform")]/mods:title']], 1],
    [5102, 'Author', 'author', $dtdd, [], 0],
    [5103, 'Place', 'place', $dtdd, [], 0],
    [5104, 'Year', 'year', $dtdd, [], 0],
    [5105, 'Description', 'description', $dtdd,
        [[5002, './mods:abstract']], 1],
];
foreach ($metadataFields as $n => [$uid, $label, $indexName, $wrap, $formatRows, $formatCount]) {
    $metadataTable->delete('tx_dlf_metadata', ['uid' => $uid]);
    $metadataTable->insert('tx_dlf_metadata', [
        'uid' => $uid, 'pid' => 100, 'deleted' => 0, 'hidden' => 0,
        // mediumblob NOT NULL without a default; SQLite rejects the insert
        // without it (MariaDB fills BLOBs implicitly).
        'l18n_diffsource' => '{}',
        'sorting' => ($n + 1) * 256,
        'label' => $label,
        'index_name' => $indexName,
        'format' => $formatCount,
        'wrap' => $wrap,
        'index_stored' => 1, 'index_indexed' => 1, 'index_boost' => 1,
        'is_listed' => 1,
    ]);
    foreach ($formatRows as $fn => [$encoded, $xpath]) {
        $formatRowUid = 5151 + $n * 2 + $fn;
        $metadataFormatTable->delete('tx_dlf_metadataformat', ['uid' => $formatRowUid]);
        $metadataFormatTable->insert('tx_dlf_metadataformat', [
            'uid' => $formatRowUid, 'pid' => 100, 'deleted' => 0,
            'parent_id' => $uid, 'encoded' => $encoded,
            'xpath' => $xpath,
        ]);
    }
}

// 4c. Logical structure types (tx_dlf_structures). The table of contents
//     controller looks these up (by index_name + storage pid) to translate the
//     raw METS @TYPE (newspaper/year/month/day/issue) into human labels and to
//     order the newspaper branch. Without the rows it falls back to the raw
//     type string and skips the year sort. "newspaper" is marked toplevel so
//     the indexer would treat it as the document root.
$structuresTable = $pool->getConnectionForTable('tx_dlf_structures');
$structures = [
    [6001, 'Newspaper', 'newspaper', 1],
    [6002, 'Year', 'year', 0],
    [6003, 'Month', 'month', 0],
    [6004, 'Day', 'day', 0],
    [6005, 'Issue', 'issue', 0],
];
foreach ($structures as [$uid, $label, $indexName, $toplevel]) {
    $structuresTable->delete('tx_dlf_structures', ['uid' => $uid]);
    $structuresTable->insert('tx_dlf_structures', [
        'uid' => $uid, 'pid' => 100, 'deleted' => 0, 'hidden' => 0,
        'sys_language_uid' => 0, 'l18n_diffsource' => '{}',
        'toplevel' => $toplevel, 'label' => $label, 'index_name' => $indexName,
        'status' => 0,
    ]);
}

// 4d. The Solr core record (tx_dlf_solrcores). The dlf_search plugin and the
//     indexer both address the emulated core by this record: the plugin sets
//     solrcore = 9001 (its uid) and the indexer's -s option uses the
//     index_name. The record is purely a pointer -- the Solr core itself is
//     "created" by the emulator (which reports a positive uptime for any
//     index_name in the core-admin status), so no real Solr core exists.
$solrCoresTable = $pool->getConnectionForTable('tx_dlf_solrcores');
$solrCoresTable->delete('tx_dlf_solrcores', ['uid' => 9001]);
$solrCoresTable->insert('tx_dlf_solrcores', [
    'uid' => 9001, 'pid' => 100, 'deleted' => 0,
    'label' => 'Demo Solr Core', 'index_name' => 'dlfDemo',
]);

// 5. The frontend TypoScript. sys_template is matched by pid in the rootline,
//    so it must be attached to the root page (uid 1), not uid 0.
$templates = $pool->getConnectionForTable('sys_template');
$templates->delete('sys_template', ['uid' => 1]);
$templates->insert('sys_template', [
    'uid' => 1, 'pid' => 1, 'title' => 'DLF template', 'root' => 1,
    // FSC's styling TypoScript (Styling/setup.typoscript) emits CSS that
    // references {$styles.content.textmedia.*} constants. Those resolve against
    // the *constants* tree (this field), not the setup tree, so load FSC's
    // constants file here. Without it TYPO3 leaves the {$...} placeholders
    // literal in the served CSS, which Firefox drops as invalid declarations.
    'constants' => "@import 'EXT:fluid_styled_content/Configuration/TypoScript/constants.typoscript'",
    'config' => $typoScript,
]);

// 6. The viewer is several plugins, each its own tt_content row on the root
//    page. All read the global tx_dlf[id] / tx_dlf[page] params, so none of
//    them need Solr.
$contents = $pool->getConnectionForTable('tt_content');
$plugins = ['dlf_pageview', 'dlf_navigation', 'dlf_pagegrid', 'dlf_tableofcontents', 'dlf_calendar', 'dlf_metadata', 'dlf_toolbox', 'dlf_mediaplayer', 'dlf_embedded3dviewer'];
foreach ($plugins as $i => $plugin) {
    $uid = 20 + $i;
    $contents->delete('tt_content', ['uid' => $uid]);
    $contents->insert('tt_content', [
        'uid' => $uid, 'pid' => 1, 'CType' => 'list', 'list_type' => $plugin,
        'header' => $plugin, 'sorting' => ($i + 1) * 100,
    ]);
}
// 6b. The OAI-PMH plugin on the /oai page and the validation form on the
//     /validation page (each a single tt_content row on its subpage).
$contents->delete('tt_content', ['uid' => 29]);
$contents->insert('tt_content', [
    'uid' => 29, 'pid' => 101, 'CType' => 'list', 'list_type' => 'dlf_oaipmh',
    'header' => 'OAI-PMH', 'sorting' => 100,
]);
$contents->delete('tt_content', ['uid' => 30]);
$contents->insert('tt_content', [
    'uid' => 30, 'pid' => 102, 'CType' => 'list', 'list_type' => 'dlf_validation',
    'header' => 'XML validation', 'sorting' => 100,
]);
// 6c. The multi-view on the root page. It renders the grid of page-viewer
//     iframes next to the other viewer plugins; the CSS/JS in demo-widgets
//     hides one layout while the other is active.
$contents->delete('tt_content', ['uid' => 31]);
$contents->insert('tt_content', [
    'uid' => 31, 'pid' => 1, 'CType' => 'list', 'list_type' => 'dlf_multiview',
    'header' => 'Multi view', 'sorting' => 1100,
]);
// 6d. The dlf_search plugin on the /search page (uid 103). Its Solr core,
//     storagePid and targetPidPageView come from the plugin.tx_dlf_search
//     settings in the TypoScript above; the sample documents are indexed into
//     the emulated core by the indexing step at the end of this script.
$contents->delete('tt_content', ['uid' => 32]);
$contents->insert('tt_content', [
    'uid' => 32, 'pid' => 103, 'CType' => 'list', 'list_type' => 'dlf_search',
    'header' => 'Search', 'sorting' => 100,
]);

echo "seeded: storage page (uid 100), subpages (uid 101 /oai, 102 /validation, 103 /search), formats + metadata definitions (uid 5001-5155), structures (uid 6001-6005), solr core (uid 9001), sys_template (uid 1), viewer plugins (uid 20-28), oai (uid 29) + validation (uid 30) + search (uid 32) plugins\n";
PHP

# --- favicon (cosmetic; needs ImageMagick, skipped if absent) -------------
ICON_SRC="$REPO/Resources/Public/Icons/Extension.svg"
if command -v magick >/dev/null 2>&1 || command -v convert >/dev/null 2>&1; then
    IMAGICK="$(command -v magick || command -v convert)"
    mkdir -p public
    if "$IMAGICK" "$ICON_SRC" -define icon:auto-resize=64,48,32,16 public/kitodo-favicon.ico 2>/dev/null; then
        log "Favicon generated"
    else
        warn "ImageMagick could not derive the favicon; continuing without one."
    fi
else
    warn "ImageMagick (magick/convert) not found; skipping favicon."
fi

# --- TYPO3 setup ----------------------------------------------------------
log "Running 'typo3 setup' (database, admin user, site configuration)"
php vendor/bin/typo3 setup -n --force \
    --driver=sqlite \
    --server-type=other \
    --admin-username="$ADMIN_USER" \
    --admin-user-password="$ADMIN_PASSWORD" \
    --project-name="Kitodo.Presentation demo" \
    --create-site="$BASE_URL"

# --- clean-URL routing for a real web server -----------------------------
# --server-type=other makes 'typo3 setup' skip public/.htaccess. The built-in
# php -S dev server ignores .htaccess anyway (it routes every request to
# index.php), so the localhost demo works without it. But a real web server
# (Apache, used with --base-url) needs the rewrite rules for clean page URLs
# like /demo/oai and /demo/validation to resolve: without them Apache treats
# them as missing files and 404s before TYPO3 ever sees the request. Copy the
# canonical template (which uses %{ENV:CWD} so it needs no RewriteBase) when
# the site is being served by an external web server.
if [ "$PUBLIC_BASE" = "1" ]; then
    HTACCESS_TEMPLATE="vendor/typo3/cms-install/Resources/Private/FolderStructureTemplateFiles/root-htaccess"
    if [ -f "$HTACCESS_TEMPLATE" ]; then
        cp "$HTACCESS_TEMPLATE" public/.htaccess
        log "Wrote public/.htaccess (clean-URL rewrites for the web server)"
    else
        warn "Could not find the TYPO3 .htaccess template ($HTACCESS_TEMPLATE); clean URLs (/demo/oai, ...) will not resolve under the web server."
    fi
fi

# --- seed -----------------------------------------------------------------
# The local samples to index into the emulated Solr for the /search plugin.
# Only the two core image samples are indexed: they are always present (unless
# --no-sample), they are the documents the multi-view already uses, and they
# index quickly and deterministically. The optional AV3D / newspaper samples
# have richer METS that are not needed to demonstrate search.
INDEX_URLS=()
[ -n "$SAMPLE_URL" ] && INDEX_URLS+=("$SAMPLE_URL")
[ -n "$SAMPLE2_URL" ] && INDEX_URLS+=("$SAMPLE2_URL")
# Newline-separated, for the bootstrap (which clears the previous run's copies
# of exactly these documents so re-indexing below is idempotent).
INDEX_URLS_JOINED="$(printf '%s\n' "${INDEX_URLS[@]}")"

log "Seeding the database (settings patch + pages)"
DLF_DEMO_DATA_PORT="$DATA_PORT" DLF_DEMO_DATA_URL="$DATA_URL" DLF_DEMO_SAMPLE_URLS="$INDEX_URLS_JOINED" php bootstrap.php

log "Flushing caches"
php vendor/bin/typo3 cache:flush

# --- index the local samples into the emulated Solr ------------------------
# Search (the dlf_search plugin) needs the samples indexed. The real indexer
# (kitodo:index) creates the tx_dlf_documents rows AND pushes the Solr docs to
# the emulator, which persists them to .solr-catalog.json. It needs the data
# server running (it fetches the METS by URL, and the Solr connection IS the
# data server's /solr/ endpoint), so start it temporarily unless --serve will
# keep it up (in which case it starts later, on the same port).
if [ "${#INDEX_URLS[@]}" -gt 0 ]; then
    log "Indexing the local sample documents into the emulated Solr"
    # The indexer fetches the METS by URL and talks to the emulator over HTTP,
    # so the data server must be running. It is not up yet here (the --serve
    # servers start at the very end), so start a temporary one on the data
    # port unless something already answers there; stop it again afterwards.
    INDEX_DATA_PID=""
    if [ "$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:${DATA_PORT}/" 2>/dev/null)" = "000" ]; then
        php -S "127.0.0.1:$DATA_PORT" -t "$DEMO_DIR/kitodo-demo" "$SCRIPT_DIR/assets/data-router.php" >/dev/null 2>&1 &
        INDEX_DATA_PID=$!
        for _ in $(seq 1 50); do
            [ "$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:${DATA_PORT}/" 2>/dev/null)" != "000" ] && break
            sleep 0.2
        done
    fi
    for url in "${INDEX_URLS[@]}"; do
        if php vendor/bin/typo3 kitodo:index -d "$url" -p 100 -s dlfDemo >/dev/null 2>&1; then
            log "  indexed $(basename "$url")"
        else
            warn "  could not index $url (search will show fewer results)"
        fi
    done
    if [ -n "$INDEX_DATA_PID" ]; then
        kill "$INDEX_DATA_PID" 2>/dev/null || true
        wait "$INDEX_DATA_PID" 2>/dev/null || true
    fi
    php vendor/bin/typo3 cache:flush >/dev/null 2>&1
fi

log "Demo site ready."
echo
echo "  Site directory : $DEMO_DIR"
echo "  Frontend       : ${BASE_URL}"
echo "  Backend        : ${BASE_URL}typo3"
if [ "$PASSWORD_GENERATED" = "1" ]; then
    echo "                   (user: $ADMIN_USER, password: $ADMIN_PASSWORD)"
    echo "                    (generated because no password was given for a web"
    echo "                     installation; change it in the backend)"
elif [ "$PASSWORD_EXPLICIT" = "1" ]; then
    echo "                   (user: $ADMIN_USER, password: <as provided>)"
else
    echo "                   (user: $ADMIN_USER, password: $ADMIN_PASSWORD)"
fi
if [ "$MAKE_SAMPLE" = "1" ]; then
    echo "  Sample document: ${SAMPLE_URL}   (files in ${DEMO_DIR}/kitodo-demo)"
fi
echo "  Viewer style   : $STYLE   (switchable at runtime via the selector on the page)"
echo
if [ "$PUBLIC_BASE" = "1" ]; then
    # The external web server serves the site; make the site and var/
    # (SQLite database, caches) readable/writable by its user.
    if [ "$(id -un)" = "root" ]; then
        chown -R www-data:www-data "$DEMO_DIR" 2>/dev/null || warn "Could not chown $DEMO_DIR to www-data; do it manually if the web server cannot write var/."
    else
        warn "Make $DEMO_DIR (especially var/) writable by your web server's user so it can write the SQLite database and caches."
    fi
    echo "  The web server must serve ${DEMO_DIR}/public at ${BASE_URL}"
    if [ "$MAKE_SAMPLE" = "1" ]; then
        echo "  and ${DEMO_DIR}/kitodo-demo at ${DATA_URL} (e.g. Apache:"
        echo
        echo "      Alias /demo       $DEMO_DIR/public"
        echo "      Alias /demo-data  $DEMO_DIR/kitodo-demo"
        echo
        echo "  )."
    fi
    echo
    echo "  public/.htaccess is generated for clean URLs (/oai, /validation)."
    echo "  For it to take effect, the Apache config for ${BASE_URL} must allow"
    echo "  overrides, e.g.:"
    echo
    echo "      <Directory $DEMO_DIR/public>"
    echo "          AllowOverride All"
    echo "      </Directory>"
    echo
    if [ "$MAKE_SAMPLE" = "1" ]; then
        echo "  then flush the caches if the URLs change:"
        echo "      php vendor/bin/typo3 cache:flush"
        echo "      (in ${DEMO_DIR})."
    fi
    echo
    echo "  Then open ${BASE_URL}"
    if [ "$MAKE_SAMPLE" = "1" ]; then
        echo "  and click \"Open\" (the sample document is pre-filled)."
    else
        echo "  and paste any METS / IIIF manifest URL into the form."
    fi
else
    if [ "$MAKE_SAMPLE" = "1" ]; then
        echo "  Start the servers (two ports are needed; see the header comment):"
        echo "    php -S 127.0.0.1:$DATA_PORT -t $DEMO_DIR/kitodo-demo $SCRIPT_DIR/assets/data-router.php &"
        echo "    php -S 127.0.0.1:$PORT -t $DEMO_DIR/public"
        echo
        echo "  Then open ${BASE_URL} and click \"Open\" (the sample document is pre-filled)."
    else
        echo "  Start the server:"
        echo "    php -S 127.0.0.1:$PORT -t $DEMO_DIR/public"
        echo
        echo "  Then open ${BASE_URL} and paste any METS / IIIF manifest URL into the form."
    fi
fi
echo

if [ "$SERVE" = "1" ]; then
    if [ "$MAKE_SAMPLE" = "1" ]; then
        # The router script adds CORS headers to the data server's
        # responses: the media player fetches the media files via XHR from
        # a different port, so without them the browser blocks them.
        php -S "127.0.0.1:$DATA_PORT" -t "$DEMO_DIR/kitodo-demo" "$SCRIPT_DIR/assets/data-router.php" >/dev/null 2>&1 &
        DATA_PID=$!
        trap 'kill "$DATA_PID" 2>/dev/null || true' EXIT
        log "Data server on $DATA_URL (PID $DATA_PID)"
    fi
    log "Starting frontend on $BASE_URL (Ctrl-C to stop)"
    php -S "127.0.0.1:$PORT" -t "$DEMO_DIR/public"
fi
