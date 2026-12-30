#!/usr/bin/env bash
# Deployt die statische Landingpage nach Cloudflare Pages.
# Verwendung:
#   ./deploy.sh                 Dateien pruefen, deployen, Smoke-Test
#   ./deploy.sh --dry-run       Nur pruefen, nichts hochladen
#   ./deploy.sh --skip-smoke    Deployment ohne anschliessende HTTP-Pruefung
#   ./deploy.sh --help          Hilfe anzeigen

set -euo pipefail

PROJECT_NAME="accessklar-landingpage"
PRODUCTION_BRANCH="main"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DRY_RUN=0
SKIP_SMOKE=0

usage() {
  cat <<EOF
Cloudflare-Pages-Deployment fuer die AccessAnalyzer-Landingpage

Projekt:  $PROJECT_NAME
Ordner:   $SCRIPT_DIR

Aufruf:
  ./deploy.sh                 Dateien pruefen, deployen, Smoke-Test ausfuehren
  ./deploy.sh --dry-run       Nur pruefen, nichts hochladen
  ./deploy.sh --skip-smoke    Deployment ohne anschliessende HTTP-Pruefung
  ./deploy.sh --help          Diese Hilfe anzeigen

Anmeldung (eine der beiden Varianten genuegt):
  1. OAuth-Login:  npx wrangler login
  2. API-Token:    CLOUDFLARE_API_TOKEN und CLOUDFLARE_ACCOUNT_ID als
                   Umgebungsvariablen setzen. Tokens niemals in Dateien ablegen.

Wiederholbar: Das Skript kann fuer jedes spaetere Update unveraendert erneut
ausgefuehrt werden.
EOF
}

fail() {
  echo "" >&2
  echo "FEHLER: $*" >&2
  echo "" >&2
  exit 1
}

for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=1 ;;
    --skip-smoke) SKIP_SMOKE=1 ;;
    -h|--help) usage; exit 0 ;;
    *) fail "Unbekannte Option '$arg'. Hilfe mit --help." ;;
  esac
done

cd "$SCRIPT_DIR"

echo "Cloudflare-Pages-Deployment: $PROJECT_NAME"
echo "Quellordner: $SCRIPT_DIR"

command -v npx >/dev/null 2>&1 || fail "Node.js/npx wurde nicht gefunden. Bitte Node.js installieren."

for file in index.html impressum.html datenschutz.html style.css demo.js _headers wrangler.toml; do
  [ -f "$file" ] || fail "Datei fehlt in $SCRIPT_DIR: $file"
done

grep -Eq "name[[:space:]]*=[[:space:]]*\"$PROJECT_NAME\"" wrangler.toml \
  || fail "wrangler.toml enthaelt nicht den erwarteten Projektnamen '$PROJECT_NAME'."

if [ -n "${CLOUDFLARE_API_TOKEN:-}" ]; then
  [ -n "${CLOUDFLARE_ACCOUNT_ID:-}" ] \
    || fail "CLOUDFLARE_API_TOKEN ist gesetzt, aber CLOUDFLARE_ACCOUNT_ID fehlt. Bitte beide Umgebungsvariablen setzen."
  echo "Anmeldung: API-Token aus Umgebungsvariablen (CLOUDFLARE_API_TOKEN + CLOUDFLARE_ACCOUNT_ID)."
else
  echo "Anmeldung: keine API-Token-Variablen gesetzt, pruefe gespeicherte Wrangler-Anmeldung ..."
fi

whoami_output="$(npx --yes wrangler whoami 2>&1 || true)"
if ! printf '%s' "$whoami_output" | grep -qi "logged in"; then
  printf '%s\n' "$whoami_output"
  fail "Keine gueltige Cloudflare-Anmeldung gefunden.
Bitte zuerst eine der folgenden Varianten einrichten:
  1. OAuth-Login:   npx wrangler login
  2. API-Token:     export CLOUDFLARE_API_TOKEN=\"<API-Token>\"
                    export CLOUDFLARE_ACCOUNT_ID=\"<Account-ID>\"
Die Anmeldedaten ausschliesslich in der Umgebung bzw. im Wrangler-Login speichern, niemals in Dateien oder Git."
fi
echo "Cloudflare-Anmeldung ist gueltig."

projects_output="$(npx --yes wrangler pages project list 2>&1)" \
  || fail "Cloudflare-Pages-Projekte konnten nicht abgefragt werden."

if ! printf '%s' "$projects_output" | grep -Eq "(^|[[:space:]])$PROJECT_NAME([[:space:]]|$)"; then
  if [ "$DRY_RUN" -eq 1 ]; then
    echo "[Dry-Run] Projekt '$PROJECT_NAME' existiert noch nicht und wuerde angelegt."
  else
    echo "Projekt '$PROJECT_NAME' existiert noch nicht, wird angelegt ..."
    npx --yes wrangler pages project create "$PROJECT_NAME" --production-branch "$PRODUCTION_BRANCH" \
      || fail "Cloudflare-Pages-Projekt '$PROJECT_NAME' konnte nicht angelegt werden."
  fi
else
  echo "Cloudflare-Pages-Projekt '$PROJECT_NAME' gefunden."
fi

if [ "$DRY_RUN" -eq 1 ]; then
  echo ""
  echo "[Dry-Run] Es wird nichts hochgeladen. Ausgefuehrt wuerde:"
  echo "  oeffentliche Dateien nach .deploy kopieren"
  echo "  npx wrangler pages deploy .deploy --project-name $PROJECT_NAME --branch $PRODUCTION_BRANCH --commit-dirty=true"
  echo "Dry-Run erfolgreich."
  exit 0
fi

staging_dir="$SCRIPT_DIR/.deploy"
rm -rf "$staging_dir"
mkdir -p "$staging_dir"
output_file="$(mktemp)"
cleanup() {
  rm -f "$output_file"
  rm -rf "$staging_dir"
}
trap cleanup EXIT

for entry in "$SCRIPT_DIR"/* "$SCRIPT_DIR"/.[!.]*; do
  [ -e "$entry" ] || continue
  base="$(basename "$entry")"
  case "$base" in
    wrangler.toml|deploy.ps1|deploy.sh|README.md|package.json|.gitignore|.deploy|.wrangler|node_modules) continue ;;
  esac
  cp -R "$entry" "$staging_dir/"
done

echo ""
echo "Lade Landingpage hoch ..."
if ! npx --yes wrangler pages deploy .deploy --project-name "$PROJECT_NAME" --branch "$PRODUCTION_BRANCH" --commit-dirty=true 2>&1 | tee "$output_file"; then
  fail "Deployment fehlgeschlagen."
fi

clean_output="$(sed -r 's/\x1B\][^\x07\x1B]*(\x07|\x1B\\)//g; s/\x1B\[[0-9;?]*[ -\/]*[@-~]//g' "$output_file")"
deployment_url="$(printf '%s' "$clean_output" | grep -Eo 'https://[a-z0-9.-]+\.pages\.dev' | sort -u | grep -v "^https://$PROJECT_NAME\.pages\.dev$" | head -n 1 || true)"
[ -n "$deployment_url" ] || deployment_url="$(printf '%s' "$clean_output" | grep -Eo 'https://[a-z0-9.-]+\.pages\.dev' | sort -u | head -n 1 || true)"
[ -n "$deployment_url" ] || deployment_url="https://$PROJECT_NAME.pages.dev"
alias_url="https://$PROJECT_NAME.pages.dev"

echo ""
echo "Deployment-URL: $deployment_url"
echo "Produktions-Alias: $alias_url"

check_http_200() {
  local url="$1"
  local status="keine Antwort"
  local attempt
  for attempt in 1 2 3 4 5 6 7 8; do
    status="$(curl -sS -o /dev/null -w '%{http_code}' -L --max-time 20 "$url" 2>/dev/null || true)"
    if [ "$status" = "200" ]; then
      echo "  OK  $url -> HTTP 200"
      return 0
    fi
    [ "$attempt" -lt 8 ] && sleep 3
  done
  echo "  FEHLER  $url -> HTTP $status" >&2
  return 1
}

if [ "$SKIP_SMOKE" -eq 0 ]; then
  echo ""
  echo "Smoke-Test ..."
  all_ok=1
  for path in / /impressum.html /datenschutz.html; do
    check_http_200 "${deployment_url%/}$path" || all_ok=0
  done
  [ "$all_ok" -eq 1 ] || fail "Mindestens eine Seite war nicht mit HTTP 200 erreichbar."
  echo "Smoke-Test erfolgreich (HTTP 200 fuer /, /impressum.html, /datenschutz.html)."
fi

echo ""
echo "Fertig. Fuer spaetere Updates einfach erneut ausfuehren: ./deploy.sh"
