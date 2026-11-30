#!/usr/bin/env bash
# Sunucu ortamı özeti (gizli bilgi yok)
echo "== os"; lsb_release -ds 2>/dev/null || cat /etc/os-release | head -2
echo "== nginx"; nginx -v 2>&1
echo "== docker"; docker --version; docker compose version
echo "== disk"; df -h / | tail -1
echo "== mem"; free -m | head -2
echo "== tolera containers"; docker ps --filter name=tolera_ --format '{{.Names}} {{.Status}}'
echo "== tolera health"; curl -fsS "http://127.0.0.1:$(grep -E '^TOLERA_API_PORT=' /etc/tolera/tolera.env | cut -d= -f2)/health"
echo; echo "== cert"; ls /etc/letsencrypt/live/ | grep -c turkpediatri
