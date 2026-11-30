#!/usr/bin/env bash
# Zamanlayıcıyı takvim tabanlı yap (2 dakikada bir, açılıştan bağımsız)
cat > /etc/systemd/system/tolera-agent.timer <<'T'
[Unit]
Description=Tolera: 2 dakikada bir GitHub'ı kontrol et

[Timer]
OnCalendar=*:0/2
RandomizedDelaySec=15
Persistent=true

[Install]
WantedBy=timers.target
T
systemctl daemon-reload
systemctl restart tolera-agent.timer
systemctl list-timers tolera-agent.timer --no-pager | head -3
