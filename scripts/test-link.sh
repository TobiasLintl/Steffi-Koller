#!/usr/bin/env bash
# Starts the complete platform with fictional test data and a temporary public link
# (Cloudflare quick tunnel), e.g. inside a Claude Code cloud session.
#
#   ./scripts/test-link.sh          start (or restart) everything and print the link
#   ./scripts/test-link.sh stop     stop app and tunnel
#
# Needs: Node 22 + pnpm, PostgreSQL 16 binaries (or a running PostgreSQL on localhost:5432),
# network access to github.com (cloudflared download) and api.trycloudflare.com.
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT="$(pwd)"
RUN_DIR="${TEST_LINK_DIR:-/var/tmp/seelenzeit-test}"
PORT="${PORT:-3000}"
PG_BIN="$(ls -d /usr/lib/postgresql/*/bin 2>/dev/null | sort -V | tail -1 || true)"
PG_DATA="$RUN_DIR/pgdata"
mkdir -p "$RUN_DIR"

stop() {
  for name in app tunnel; do
    if [ -f "$RUN_DIR/$name.pid" ]; then
      kill "$(cat "$RUN_DIR/$name.pid")" 2>/dev/null || true
      rm -f "$RUN_DIR/$name.pid"
    fi
  done
}

if [ "${1:-}" = "stop" ]; then
  stop
  echo "Gestoppt."
  exit 0
fi
stop

echo "▸ 1/6 Datenbank"
if ! pg_isready -h localhost -q 2>/dev/null; then
  [ -n "$PG_BIN" ] || { echo "PostgreSQL nicht gefunden (apt-get install -y postgresql)"; exit 1; }
  if [ ! -d "$PG_DATA" ]; then
    mkdir -p "$PG_DATA" && chown postgres "$RUN_DIR" "$PG_DATA"
    su postgres -c "$PG_BIN/initdb -D $PG_DATA -U seelenzeit --auth=trust" >/dev/null
  fi
  su postgres -c "$PG_BIN/pg_ctl -D $PG_DATA -o '-k /tmp' -l $RUN_DIR/postgres.log start" >/dev/null
  for _ in $(seq 1 20); do pg_isready -h localhost -q && break; sleep 1; done
fi
psql -h localhost -U seelenzeit -d postgres -tAc "select 1 from pg_database where datname='seelenzeit'" | grep -q 1 \
  || psql -h localhost -U seelenzeit -d postgres -qc "create database seelenzeit"

echo "▸ 2/6 Abhängigkeiten und Konfiguration"
[ -f .env ] || cp .env.example .env
pnpm install --frozen-lockfile --silent

echo "▸ 3/6 Migrationen und fiktive Testdaten"
pnpm -s db:migrate
pnpm -s db:seed

echo "▸ 4/6 Öffentlicher Test-Link"
CLOUDFLARED="$RUN_DIR/cloudflared"
if [ ! -x "$CLOUDFLARED" ]; then
  curl -fsSL -o "$CLOUDFLARED" https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64
  chmod +x "$CLOUDFLARED"
fi
: >"$RUN_DIR/tunnel.log"
nohup "$CLOUDFLARED" tunnel --no-autoupdate --url "http://localhost:$PORT" >"$RUN_DIR/tunnel.log" 2>&1 &
echo $! >"$RUN_DIR/tunnel.pid"
URL=""
for _ in $(seq 1 30); do
  # The quick-tunnel URL has several hyphenated words; api.trycloudflare.com is the API host.
  URL="$(grep -oE 'https://[a-z0-9]+(-[a-z0-9]+)+\.trycloudflare\.com' "$RUN_DIR/tunnel.log" | head -1 || true)"
  [ -n "$URL" ] && break
  if grep -qiE "provisioning failed|failed to (request|unmarshal) quick tunnel" "$RUN_DIR/tunnel.log"; then break; fi
  sleep 1
done
if [ -z "$URL" ]; then
  echo "Kein Link erhalten – ist api.trycloudflare.com im Netzwerk freigegeben? Log:"
  tail -5 "$RUN_DIR/tunnel.log"
  exit 1
fi

echo "▸ 5/6 Seite bauen (für $URL)"
NEXT_PUBLIC_APP_URL="$URL" pnpm -s build >"$RUN_DIR/build.log" 2>&1 || { tail -30 "$RUN_DIR/build.log"; exit 1; }

echo "▸ 6/6 Seite starten"
NEXT_PUBLIC_APP_URL="$URL" AUTH_RATE_LIMIT=off nohup pnpm start --port "$PORT" >"$RUN_DIR/app.log" 2>&1 &
echo $! >"$RUN_DIR/app.pid"
for _ in $(seq 1 30); do curl -fsS "http://localhost:$PORT/api/health" >/dev/null 2>&1 && break; sleep 1; done
for _ in $(seq 1 30); do curl -fsS "$URL/api/health" >/dev/null 2>&1 && break; sleep 2; done

cat <<EOF

✅ Seelenzeit läuft:  $URL
   Anmelden:          $URL/anmelden

   Testzugänge (fiktiv), Passwort jeweils: seelenzeit-dev-123
   - kundin@example.test   Kundin mit aktivem und abgelaufenem Kurs
   - kunde.ch@example.test Kunde mit dem großen Kurs (Drip)
   - neu@example.test      Mitarbeiterin (Redaktion) – richtet beim ersten Adminbesuch 2FA ein
   - admin@example.test    Admin – braucht einen 2FA-Code (Secret in src/server/db/seed.ts)

   Mails (Anmeldelinks, Newsletter) erscheinen nicht im Postfach, sondern in: $RUN_DIR/app.log
   Der Link gilt nur, solange diese Sitzung läuft. Stoppen: ./scripts/test-link.sh stop
EOF
cd "$ROOT"
