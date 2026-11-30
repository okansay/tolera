# AiTakip yol haritası

Durum işaretleri: [x] tamam · [~] sürüyor · [ ] sırada

## 1. Altyapı
- [x] GitHub reposu (okansay/tolera), CI: backend testleri + migration kontrolü
- [x] ait.turkpediatri.com DNS A kaydı
- [x] Üretim compose (tolera_* yalıtımı), nginx vhost, VPS kurulum + pull tabanlı otomatik dağıtım
- [ ] VPS'te ilk kurulum (bootstrap) ve SSL
- [ ] Flutter web derlemesi → web-dist dalı → sunucu
- [ ] Yeni Firebase projesi (push), Resend alan doğrulaması (hekim e-postası)

## 2. Backend
- [x] NefesAl çekirdeğinden bağımsız iskelet; astım modülleri çıkarıldı; yeni şema (001)
- [x] Tedavi (aero/venom, SCIT/SLIT, protokol, faz), doz, günlük CSMS + VAS, reaksiyon (WAO 2013/2024), sokma
- [x] Ölçek motoru + katalog; lisanslı metinler yönetim panelinden yüklenecek
- [x] Ebeveyn → çocuk profili adına işlem (X-Subject-Id)
- [x] Hekime PDF rapor (tedavi, uyum, CSMS, yan etki, ölçekler, sokma)
- [ ] Yönetim paneli: hasta listesi/detayı, reaksiyon derecesi onayı, ölçek metni yükleme, Excel dışa aktarım
- [ ] Hatırlatmalar: SLIT günlük doz, SCIT/VIT randevu, günlük kayıt, ölçek zamanı, otoenjektör SKT

## 3. Mobil / web uygulama
- [ ] Kimlik/isim/tema dönüşümü, astım ekranlarının kaldırılması
- [ ] Ana sayfa: bugünkü doz, günlük kaydı, aktif tedaviler, polen
- [ ] Tedavi ekleme sihirbazı (aero/venom)
- [ ] Doz kaydı (SLIT ön kontrol listesi, SCIT gözlem süresi)
- [ ] Günlük (6 belirti + ilaç + VAS) ve grafik (CSMS trendi, mevsim karşılaştırması)
- [ ] Yan etki bildirimi + acil yönlendirme ekranı
- [ ] Arı sokması kaydı + otoenjektör hatırlatması
- [ ] Ölçek doldurma (genel renderer)
- [ ] Hekime gönder
- [ ] iOS/Android mağaza derlemeleri (Codemagic / GitHub Actions)

## 4. Lisanslar
- [~] QOL Technologies (RQLQ ailesi) — e-posta gönderildi
- [ ] Oude Elberink (VQLQ/EoO)
- [ ] CARAT/CARATKids geçerli Türkçe formları
