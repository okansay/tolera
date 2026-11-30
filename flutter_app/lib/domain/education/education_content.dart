/// Hasta eğitimi metinleri. Kısa, uygulanabilir bilgiler; hekimin kişisel önerisi her
/// zaman önceliklidir. Video bağlantıları hekim panelinden konu koduna atanır.
library;

class EduSection {
  const EduSection(this.heading, this.points);
  final String heading;
  final List<String> points;
}

class EduTopic {
  const EduTopic({
    required this.code,
    required this.title,
    required this.summary,
    required this.sections,
    this.group = 'ait',
    this.urgent = false,
  });
  final String code;
  final String title;
  final String summary;
  final List<EduSection> sections;
  final String group; // ait | safety | technique | plan
  final bool urgent;
}

const eduGroups = {
  'plan': 'Acil eylem planları',
  'ait': 'İmmünoterapiyi tanı',
  'safety': 'Güvenlik ve yan etkiler',
  'technique': 'Doğru ilaç kullanımı',
};

const educationTopics = <EduTopic>[
  // ── Acil eylem planları ─────────────────────────────────────────────
  EduTopic(
    code: 'plan_anaphylaxis',
    group: 'plan',
    urgent: true,
    title: 'Anafilaksi acil eylem planı',
    summary: 'Ağır alerjik reaksiyonda adım adım ne yapılır.',
    sections: [
      EduSection('Ağır belirtiler — HEMEN adrenalin', [
        'Nefes darlığı, hışıltı, sürekli öksürük',
        'Boğazda daralma, ses kısıklığı, yutma güçlüğü, dil şişmesi',
        'Baş dönmesi, bayılma hissi, solukluk, bilinç bulanıklığı',
        'Arı sokması ya da enjeksiyon sonrası hızla yayılan belirtiler ve tekrarlayan kusma',
      ]),
      EduSection('Ne yapmalı', [
        '1. Adrenalin otoenjektörünü uyluğun dış yan orta kısmına uygula (kıyafet üzerinden olabilir).',
        '2. 112\'yi ara; "anafilaksi" de.',
        '3. Sırt üstü yat, bacakları yukarı kaldır. Nefes almakta zorlanıyorsan otur. Ayağa kalkma, yürüme.',
        '4. 5–15 dakikada düzelme yoksa ya da belirtiler geri gelirse ikinci otoenjektörü uygula.',
        '5. Düzelsen bile acil serviste en az birkaç saat gözlem gerekir.',
      ]),
      EduSection('Hafif–orta belirtiler', [
        'Yalnızca ciltte kurdeşen, kaşıntı, dudak/göz kapağı şişmesi, burun akıntısı: hekimin önerdiği antihistaminiği al.',
        'Yanında kal, otoenjektörü hazır tut; ağır belirtilerden biri başlarsa hemen adrenalin.',
      ]),
      EduSection('Unutma', [
        'Her zaman 2 otoenjektör taşı; son kullanma tarihini kontrol et.',
        'Antihistaminik ya da astım spreyi adrenalinin yerini tutmaz.',
        'Hekiminin verdiği kişisel eylem planı bu genel bilgilerden önceliklidir.',
      ]),
    ],
  ),
  EduTopic(
    code: 'plan_asthma',
    group: 'plan',
    urgent: true,
    title: 'Astım eylem planı (yeşil–sarı–kırmızı)',
    summary: 'Astımın durumuna göre ne yapacağını bil.',
    sections: [
      EduSection('Yeşil — iyiyim', [
        'Gündüz belirti yok ya da çok az, gece uyanma yok, oyun/spor rahat.',
        'Koruyucu ilacını hekimin dediği gibi her gün kullanmaya devam et.',
      ]),
      EduSection('Sarı — kötüleşiyorum', [
        'Öksürük, hışıltı, göğüste sıkışma, gece uyanma ya da kurtarıcıyı daha sık kullanma.',
        'Kurtarıcı ilacını eylem planındaki dozda kullan; koruyucu tedaviyi hekimin dediği gibi artır.',
        'Bu dönemde immünoterapi dozunu almadan / enjeksiyona gitmeden önce hekimine danış.',
        '24–48 saatte düzelme yoksa hekimine başvur.',
      ]),
      EduSection('Kırmızı — tehlike', [
        'Konuşmakta ya da yürümekte zorlanma, dudaklarda morarma, kaburgalar arası çekilme.',
        'Kurtarıcı ilaç rahatlatmıyor ya da etkisi kısa sürüyor.',
        'Kurtarıcıyı hemen kullan ve 112\'yi ara. Alerjik reaksiyon belirtileri de varsa adrenalin uygula.',
      ]),
    ],
  ),
  // ── İmmünoterapiyi tanı ─────────────────────────────────────────────
  EduTopic(
    code: 'ait',
    title: 'Alerjen immünoterapisi (AİT) nedir?',
    summary: 'Alerjinin nedenine yönelik tek tedavi.',
    sections: [
      EduSection('Nasıl çalışır?', [
        'Alerjiye yol açan madde (ev tozu akarı, polen, arı venomu…) düzenli ve giderek artan dozlarda verilir.',
        'Bağışıklık sistemi zamanla bu maddeye karşı "tolerans" geliştirir; belirtiler ve ilaç ihtiyacı azalır.',
      ]),
      EduSection('Ne beklemeli?', [
        'Etki genellikle ilk aylarda başlar, giderek artar.',
        'Kalıcı fayda için tedavi genellikle 3–5 yıl sürdürülür; bırakıldıktan sonra da yıllarca sürebilir.',
        'Arı alerjisinde immünoterapi, yeniden sokulmada ciddi reaksiyon riskini çoğu hastada büyük ölçüde azaltır.',
        'Çocuklarda alerjik rinitin astıma ilerleme riskini azaltabileceğine dair kanıtlar vardır.',
      ]),
      EduSection('Başarının anahtarı', [
        'Dozları düzenli almak / randevuları aksatmamak.',
        'Yan etkileri ve belirtileri kaydetmek; kontrol ölçeklerini zamanında doldurmak.',
      ]),
    ],
  ),
  EduTopic(
    code: 'scit',
    title: 'Enjeksiyonla immünoterapi (SCIT) nedir?',
    summary: 'Koldan, deri altına yapılan aşılar.',
    sections: [
      EduSection('Uygulama', [
        'Kolun üst-dış arka yüzüne deri altına yapılır; kollar dönüşümlü kullanılır.',
        'Doz artırma döneminde sık (çoğunlukla haftalık), idamede 4–8 haftada bir yapılır.',
        'Her enjeksiyondan sonra en az 30 dakika klinikte gözlem gerekir.',
      ]),
      EduSection('Enjeksiyon günü', [
        'Ateşin, akut enfeksiyonun ya da astım kötüleşmesi varsa enjeksiyondan önce mutlaka söyle.',
        'Enjeksiyondan sonraki birkaç saat yoğun egzersiz, sauna/çok sıcak banyo ve alkolden kaçın.',
        'Yeni başladığın ilaçları (özellikle tansiyon ve kalp ilaçları) hekimine bildir.',
      ]),
      EduSection('Doz kaçarsa', [
        'Aralık uzarsa bir sonraki doz azaltılabilir; kendi kendine telafi etme, hekimine danış.',
      ]),
    ],
  ),
  EduTopic(
    code: 'slit',
    title: 'Dil altı immünoterapi (SLIT) nedir?',
    summary: 'Evde her gün dil altına damla ya da tablet.',
    sections: [
      EduSection('Doğru kullanım', [
        'İlk doz hekim gözetiminde alınır.',
        'Her gün aynı saatte, dil altına damlat ya da tableti koy; ürün talimatındaki süre kadar (genellikle 1–2 dakika ya da tablet eriyene dek) tut, sonra yut.',
        'Sonrasında 5 dakika yiyip içme.',
      ]),
      EduSection('Sık görülen yan etkiler', [
        'Ağız içi/dil altı kaşıntı, hafif şişlik, boğazda tahriş özellikle ilk haftalarda sıktır ve genellikle kendiliğinden azalır.',
        'Mide rahatsızlığı olabilir. Bunları uygulamaya kaydet; rahatsız ediyorsa hekimine söyle.',
      ]),
      EduSection('Ara vermen gereken durumlar', [
        'Ağızda yara, diş çekimi ya da ağız içi cerrahi, astım atağı, ateşli hastalık: dozu alma ve hekimine danış.',
        'Birkaç günden uzun ara verdiysen nasıl devam edeceğini hekimine sor.',
        'Nefes darlığı, yaygın kurdeşen, yutma güçlüğü gibi belirtilerde anafilaksi planını uygula.',
      ]),
    ],
  ),
  // ── Güvenlik ────────────────────────────────────────────────────────
  EduTopic(
    code: 'first_dose',
    group: 'safety',
    title: 'İlk doz (ve her doz) sonrası ne yapılmalı?',
    summary: 'Gözlem süresi ve ilk 24 saat.',
    sections: [
      EduSection('Hemen sonra', [
        'En az 30 dakika klinikte kal; kendini farklı hissedersen hemen söyle.',
        'Otoenjektörün varsa yanında olsun.',
      ]),
      EduSection('O gün', [
        'Birkaç saat ağır egzersiz, sauna/çok sıcak duş ve alkolden kaçın.',
        'Enjeksiyon yerinde kızarıklık/şişlik olursa soğuk uygulama yapabilirsin; boyutunu ve fotoğrafını kaydet.',
        'Geç başlayan belirtiler nadirdir ama olabilir; ilk 24 saat belirtilerini izle ve uygulamaya kaydet.',
      ]),
    ],
  ),
  EduTopic(
    code: 'warning_signs',
    group: 'safety',
    title: 'AİT sonrası hangi belirtiler önemlidir?',
    summary: 'Lokal ve sistemik reaksiyon farkı.',
    sections: [
      EduSection('Lokal (genellikle zararsız)', [
        'Enjeksiyon yerinde kızarıklık, şişlik, kaşıntı, ağrı.',
        'SLIT\'te ağız içi kaşıntı/şişlik, boğazda tahriş, hafif mide rahatsızlığı.',
        '10 cm\'den büyük ya da 24 saatten uzun süren şişliği hekimine bildir.',
      ]),
      EduSection('Sistemik (hemen harekete geç)', [
        'Vücudun başka yerinde kurdeşen, kaşıntı, kızarıklık; dudak/göz kapağı şişmesi',
        'Hapşırma nöbeti, burun tıkanıklığı ile birlikte boğazda sıkışma, ses kısıklığı',
        'Öksürük, hışıltı, nefes darlığı, göğüste sıkışma',
        'Karın ağrısı, kusma, ishal; baş dönmesi, bayılma hissi',
        'Bu belirtilerde AiTakip\'teki "Yan etki bildir" ekranı derecelendirme ve yönlendirme yapar; ağır belirtide önce adrenalin ve 112.',
      ]),
    ],
  ),
  EduTopic(
    code: 'anaphylaxis',
    group: 'safety',
    urgent: true,
    title: 'Anafilaksi belirtileri',
    summary: 'Hızlı başlayan, hayatı tehdit edebilen reaksiyon.',
    sections: [
      EduSection('Tanı ipuçları', [
        'Genellikle dakikalar içinde başlar ve birden fazla sistemi tutar.',
        'Solunum: nefes darlığı, hışıltı, boğazda daralma, ses kısıklığı',
        'Dolaşım: baş dönmesi, bayılma, solukluk, nabız zayıflığı',
        'Cilt: yaygın kurdeşen, şişlik (her zaman olmayabilir!)',
        'Sindirim: karın ağrısı, kusma (özellikle arı sokmasında)',
      ]),
      EduSection('Ne yapmalı', [
        'Adrenalin otoenjektörü → 112 → yatar pozisyon. Ayrıntılar için "Anafilaksi acil eylem planı".',
      ]),
    ],
  ),
  EduTopic(
    code: 'venom_prevention',
    group: 'safety',
    title: 'Arı sokmasından korunma',
    summary: 'Venom alerjisi olanlar için günlük önlemler.',
    sections: [
      EduSection('Önlemler', [
        'Dışarıda yalın ayak yürüme; açık alanda kapalı ayakkabı giy.',
        'Açık kutu/şişeden içme, bardağın üstünü kapat; açıkta yemek ve çöp bırakma.',
        'Parlak renkli, çiçekli kıyafet ve yoğun parfümden kaçın.',
        'Arı kovanı, çiçekli bahçe, meyve ağaçları ve çöp kutularına yakın durma.',
        'Doz artırma döneminde arı ile karşılaşma riskini en aza indir; arıcılığa ara ver.',
      ]),
      EduSection('Sokulursan', [
        'Bal arısı iğnesini tırnakla ya da kartla kazıyarak hemen çıkar.',
        'Soğuk uygula; yalnızca lokal şişlik varsa izlemek yeterlidir.',
        'Sistemik belirti başlarsa anafilaksi planını uygula ve sokmayı uygulamaya kaydet.',
      ]),
    ],
  ),
  // ── Teknik ──────────────────────────────────────────────────────────
  EduTopic(
    code: 'autoinjector',
    group: 'technique',
    urgent: true,
    title: 'Adrenalin otoenjektörü nasıl kullanılır?',
    summary: 'Adımlar markaya göre küçük farklar gösterir; kendi kaleminin talimatına bak.',
    sections: [
      EduSection('Uygulama', [
        '1. Kalemi tam ortasından sıkıca kavra; parmağını uç kısma koyma.',
        '2. Güvenlik kapağını çıkar.',
        '3. Ucu uyluğun dış yan orta kısmına dik olarak bastır (kıyafet üzerinden olabilir); tık sesini duy.',
        '4. Kalemi ürün talimatındaki süre kadar (genellikle 3–10 saniye) yerinde tut, sonra çek.',
        '5. 112\'yi ara; kullanılmış kalemi sağlık ekibine ver.',
        'Çocukta uygularken bacağı sabitle.',
      ]),
      EduSection('Bakım', [
        'Oda sıcaklığında, güneşten uzak sakla; buzdolabına koyma, arabada bırakma.',
        'Penceresinden kontrol et: sıvı berrak olmalı; renk değişmişse yenile.',
        'Son kullanma tarihini AiTakip\'e gir; yaklaşınca hatırlatılır.',
        'Eğitim kalemiyle düzenli pratik yap.',
      ]),
    ],
  ),
  EduTopic(
    code: 'asthma_attack',
    group: 'technique',
    title: 'Astım atağında ne yapılmalı?',
    summary: 'Kurtarıcı ilacı doğru kullan, tehlike işaretlerini bil.',
    sections: [
      EduSection('Atak başladığında', [
        'Dik otur, sakin ve yavaş nefes almaya çalış.',
        'Kurtarıcı ilacını eylem planındaki dozda, varsa hazne ile kullan.',
        '20 dakika içinde düzelme yoksa planındaki şekilde tekrarla ve hekimine ulaş.',
      ]),
      EduSection('Hemen 112', [
        'Konuşamıyor, yürüyemiyorsan; dudakların morarıyorsa; kurtarıcı işe yaramıyorsa.',
      ]),
      EduSection('Sonrası', [
        'Atağı ve kullandığın puf sayısını günlüğe kaydet.',
        'Astımın kötüyken immünoterapi dozu alma / enjeksiyon yaptırma; önce hekimine danış.',
      ]),
    ],
  ),
  EduTopic(
    code: 'nasal_spray',
    group: 'technique',
    title: 'Burun spreyi doğru nasıl kullanılır?',
    summary: 'Doğru teknik etkiyi artırır, burun kanamasını azaltır.',
    sections: [
      EduSection('Adımlar', [
        'Burnunu hafifçe sümkür; şişeyi çalkala (ilk kullanımda havaya birkaç kez sıkarak hazırla).',
        'Başını hafifçe öne eğ.',
        'Sağ burun deliği için spreyi sol elinle, sol burun deliği için sağ elinle tut.',
        'Ucu burun deliğine yerleştir ve hafifçe dışa (aynı taraftaki göz köşesine) doğru yönlendir; orta bölmeye (septum) doğru sıkma.',
        'Hafifçe nefes alırken sık; sert çekme, hemen sümkürme.',
      ]),
      EduSection('İpuçları', [
        'Kortizonlu spreylerin etkisi birkaç gün içinde artar; düzenli kullan.',
        'Burun kanaması ya da yanma olursa tekniğini hekiminle gözden geçir.',
      ]),
    ],
  ),
  EduTopic(
    code: 'inhaler',
    group: 'technique',
    title: 'İnhaler doğru teknik',
    summary: 'Basınçlı sprey (hazne ile) ve kuru toz inhaler.',
    sections: [
      EduSection('Basınçlı sprey + hazne', [
        'Kapağı aç, inhaleri çalkala ve hazneye tak.',
        'Nefesini ver, ağızlığı dudaklarınla sıkıca sar (küçük çocukta maske yüzü tam kapatmalı).',
        'Bir kez sık; yavaş ve derin nefes al, 5–10 saniye tut ya da 4–6 normal nefes al.',
        'İkinci puf için 30–60 saniye bekle ve tekrar çalkala.',
      ]),
      EduSection('Kuru toz inhaler', [
        'Çalkalama gerekmez; dozu hazırla.',
        'Nefesini cihazdan uzağa ver; ağızlığı sar ve HIZLI, DERİN nefes çek; 5–10 saniye tut.',
      ]),
      EduSection('Her ikisinde', [
        'Kortizonlu inhalerden sonra ağzını çalkala, suyu tükür.',
        'Sayaçtan kalan dozu takip et; AiTakip stok hatırlatması yapabilir.',
      ]),
    ],
  ),
  EduTopic(
    code: 'pollen',
    group: 'technique',
    title: 'Polen döneminde korunma',
    summary: 'Maruziyeti azaltmanın pratik yolları.',
    sections: [
      EduSection('Önlemler', [
        'Ana sayfadaki polen kartını takip et; rüzgârlı, kuru günlerde dışarıda daha az zaman geçir.',
        'Ev ve araç pencerelerini kapalı tut; araçta polen filtresi kullan.',
        'Eve dönünce duş al, saçını yıka, kıyafet değiştir; çamaşırı dışarıda kurutma.',
        'Güneş gözlüğü ve şapka kullan; çim biçilirken uzak dur.',
        'Burnunu tuzlu su ile yıkamak belirtileri azaltabilir.',
      ]),
      EduSection('İlaçlar', [
        'Hekimin önerdiyse koruyucu ilaçlara polen başlamadan 1–2 hafta önce başla.',
        'Mevsim öncesi/içi immünoterapide dozları aksatma.',
      ]),
    ],
  ),
];
