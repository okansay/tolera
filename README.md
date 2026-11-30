# AiTakip

Alerjen immünoterapisi (aeroalerjen SCIT/SLIT ve venom immünoterapisi) alan hastaların
doz, semptom-ilaç günlüğü (EAACI CSMS), yan etki (WAO), hayat kalitesi ve tedavi
takibini yaptığı; verilerini hekimine rapor olarak gönderebildiği iOS / Android / web uygulaması.

**Adres:** https://ait.turkpediatri.com · **API:** https://ait.turkpediatri.com/api/v1 · **Panel:** /admin/

**Yığın:** Flutter (iOS/Android/Web) · FastAPI · PostgreSQL 16 · Redis · Celery · Docker

## Dağıtım (bilgisayar kapalıyken de çalışır)

```
main dalına push ──► GitHub Actions: backend testleri + Flutter web derlemesi ──► web-dist dalı
                                   │
VPS: tolera-agent.timer (2 dk) ────┴─► yeni commit? ─► ops/deploy.sh
     docker compose build/up · alembic upgrade · sağlık kontrolü · nginx · web dosyaları
```

- Sunucuya ilk kurulum tek komuttur (root): `curl -fsSL https://raw.githubusercontent.com/okansay/tolera/main/ops/bootstrap-vps.sh | bash`
- Gizli değerler yalnızca sunucudaki `/etc/tolera/tolera.env` dosyasındadır; repoda gizli bilgi yoktur.
- Son dağıtımın durumu: https://ait.turkpediatri.com/_ops/status.json
- Sunucuda tek seferlik bakım/teşhis komutu: `ops/tasks/NNNN-ad.sh` ekleyip push edin; çıktısı `/_ops/tasks/` altında yayımlanır (gizli bilgi yazdırmayın).

AiTakip, aynı sunucudaki diğer projelerden tamamen bağımsızdır: ayrı konteynerler
(`tolera_*`), ayrı veritabanı ve ağ, ayrı nginx sanal sunucusu.

## Yerel geliştirme

```bash
cd backend
pip install poetry && poetry install
export DATABASE_URL=postgresql+asyncpg://tolera:tolera@localhost/tolera_dev JWT_SECRET_KEY=dev APP_ENV=test
alembic upgrade head && pytest -q
uvicorn app.main:app --reload
```

Klinik içerik kaynakları ve ölçek lisans durumu: [docs/klinik-icerik.md](docs/klinik-icerik.md) · Yol haritası: [docs/PLAN.md](docs/PLAN.md)
