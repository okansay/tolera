#!/usr/bin/env bash
# Tolera dağıtımı — ops/agent.sh tarafından çağrılır (elle de çalıştırılabilir).
# Durum özeti herkese açık https://ait.turkpediatri.com/_ops/status.json dosyasına yazılır;
# bu yüzden çıktıya ASLA ortam değişkeni, parola ya da kişisel veri yazdırılmaz.
set -uo pipefail
APP_DIR=/opt/tolera
WEB_DIR=/opt/tolera-web
ENV_FILE=/etc/tolera/tolera.env
STATE=/var/lib/tolera
WWW=/var/www/tolera
DOMAIN=ait.turkpediatri.com
LOG="$STATE/deploy.log"
CHANGED_MAIN=${CHANGED_MAIN:-1}
CHANGED_WEB=${CHANGED_WEB:-1}
REMOTE_MAIN=${REMOTE_MAIN:-$(git -C "$APP_DIR" rev-parse HEAD)}
REMOTE_WEB=${REMOTE_WEB:-}
STARTED=$(date -u +%FT%TZ)
STEPS=()
RESULT=ok

cd "$APP_DIR" || exit 1
: > "$LOG"
step() {  # step <ad> <komut...>
  local name=$1; shift
  echo "### $name" >> "$LOG"
  if "$@" >> "$LOG" 2>&1; then STEPS+=("$name:ok"); return 0
  else STEPS+=("$name:FAIL"); RESULT=fail; return 1; fi
}
compose() { docker compose -f "$APP_DIR/docker-compose.prod.yml" --env-file "$ENV_FILE" "$@"; }
port() { grep -E '^TOLERA_API_PORT=' "$ENV_FILE" | cut -d= -f2; }

install_nginx() {
  local tmp; tmp=$(mktemp)
  sed "s/__API_PORT__/$(port)/" "$APP_DIR/infra/nginx/tolera.conf" > "$tmp"
  cp "$APP_DIR/infra/nginx/tolera_proxy_params" /etc/nginx/tolera_proxy_params
  local target=/etc/nginx/sites-available/$DOMAIN
  if ! cmp -s "$tmp" "$target"; then
    [ -f "$target" ] && cp "$target" "$target.bak"
    cp "$tmp" "$target"
    ln -sf "$target" /etc/nginx/sites-enabled/$DOMAIN
    if ! nginx -t; then
      [ -f "$target.bak" ] && cp "$target.bak" "$target"
      return 1
    fi
    systemctl reload nginx
  fi
  rm -f "$tmp"
}

health() {
  for _ in $(seq 1 30); do
    curl -fsS "http://127.0.0.1:$(port)/health" && return 0
    sleep 3
  done
  return 1
}

sync_dir() {  # sync_dir <kaynak> <hedef> — atomik değiştirme
  local src=$1 dst=$2 tmp="$2.new"
  rm -rf "$tmp"; mkdir -p "$tmp"
  cp -a "$src"/. "$tmp"/
  rm -rf "$dst.old"; [ -d "$dst" ] && mv "$dst" "$dst.old"
  mv "$tmp" "$dst"; rm -rf "$dst.old"
}

run_tasks() {  # ops/tasks/*.sh — her biri bir kez çalışır, çıktısı herkese açık loga yazılır
  mkdir -p "$STATE/tasks_done" "$WWW/ops/tasks"
  for t in "$APP_DIR"/ops/tasks/*.sh; do
    [ -e "$t" ] || continue
    local n; n=$(basename "$t")
    [ -f "$STATE/tasks_done/$n" ] && continue
    timeout 600 bash "$t" > "$WWW/ops/tasks/${n%.sh}.log" 2>&1
    echo "exit=$?" >> "$WWW/ops/tasks/${n%.sh}.log"
    touch "$STATE/tasks_done/$n"
  done
}

if [ "$CHANGED_MAIN" = 1 ]; then
  step build   compose build --pull api &&
  step up      compose up -d --remove-orphans &&
  step migrate compose run --rm api alembic upgrade head &&
  step restart compose restart api worker beat &&
  step health  health
  step nginx   install_nginx
  step admin   sync_dir "$APP_DIR/admin_panel" "$WWW/admin"
  step legal   sync_dir "$APP_DIR/web" "$WWW/legal"
  step tasks   run_tasks
fi

if [ "$CHANGED_WEB" = 1 ] && [ -n "$REMOTE_WEB" ] && [ -f "$WEB_DIR/index.html" ]; then
  step web sync_dir "$WEB_DIR" "$WWW/app" && rm -rf "$WWW/app/.git"
elif [ ! -f "$WWW/app/index.html" ]; then
  cat > "$WWW/app/index.html" <<'EOF'
<!doctype html><meta charset="utf-8"><title>Tolera</title>
<body style="font-family:system-ui;padding:3rem;color:#1f2433">
<h1>Tolera</h1><p>Alerjen immünoterapisi takip uygulaması hazırlanıyor.</p></body>
EOF
fi

# Başarılı ya da 3 kez başarısız olmuş commit tekrar denenmez
fails_file="$STATE/fail_count_$REMOTE_MAIN"
if [ "$RESULT" = ok ]; then
  echo "$REMOTE_MAIN" > "$STATE/deployed_main"
  [ -n "$REMOTE_WEB" ] && echo "$REMOTE_WEB" > "$STATE/deployed_web"
  rm -f "$STATE"/fail_count_*
else
  n=$(( $(cat "$fails_file" 2>/dev/null || echo 0) + 1 )); echo $n > "$fails_file"
  if [ "$n" -ge 3 ]; then
    echo "$REMOTE_MAIN" > "$STATE/deployed_main"
    [ -n "$REMOTE_WEB" ] && echo "$REMOTE_WEB" > "$STATE/deployed_web"
  fi
fi

mkdir -p "$WWW/ops"
CONTAINERS=$(docker ps -a --filter name=tolera_ --format '{{.Names}}|{{.Status}}' 2>/dev/null)
STEPS_STR=$(IFS=,; echo "${STEPS[*]:-}")
python3 - "$WWW/ops/status.json" <<PY
import json, re, sys
log = open("$LOG", encoding="utf-8", errors="replace").read().splitlines()
# Gizli bilgi sızmasın: anahtar=değer biçimli satırları ve uzun hex dizilerini maskele
mask = re.compile(r"(?i)(password|secret|key|token|dsn)\S*\s*[=:]\s*\S+")
log = [re.sub(r"[0-9a-f]{32,}", "<hex>", mask.sub(r"\1=<gizli>", l)) for l in log]
json.dump({
  "result": "$RESULT",
  "started": "$STARTED",
  "finished": __import__("datetime").datetime.utcnow().strftime("%Y-%m-%dT%H:%M:%SZ"),
  "commit": "$REMOTE_MAIN",
  "web_commit": "$REMOTE_WEB",
  "changed": {"main": "$CHANGED_MAIN" == "1", "web": "$CHANGED_WEB" == "1"},
  "steps": [s for s in "$STEPS_STR".split(",") if s],
  "containers": [c for c in """$CONTAINERS""".splitlines() if c],
  "log_tail": log[-80:],
}, open(sys.argv[1], "w"), ensure_ascii=False, indent=1)
PY
[ "$RESULT" = ok ]
