/// Kayıtta okutulan ve onaylatılan metinler.
///
/// Metin değişirse [consentVersion] güncellenmeli; sunucu, kullanıcının hangi
/// sürümü onayladığını saklar (profiles.consent_version).
library;

const consentVersion = '2026-10-21';

class ConsentSection {
  const ConsentSection(this.title, this.paragraphs);
  final String? title;
  final List<String> paragraphs;
}

class ConsentDoc {
  const ConsentDoc({required this.title, required this.sections, required this.acceptLabel});
  final String title;
  final List<ConsentSection> sections;
  final String acceptLabel;
}

const kvkkDoc = ConsentDoc(
  title: 'KVKK Aydınlatma Metni ve Açık Rıza',
  acceptLabel: 'Okudum, onaylıyorum',
  sections: [
    ConsentSection(null, [
      'Bu metin, 6698 sayılı Kişisel Verilerin Korunması Kanunu (KVKK) madde 10 uyarınca, '
          'NefesAl uygulamasını kullanırken kişisel verilerinizin nasıl işlendiğini açıklar. '
          'Sürüm: $consentVersion.',
    ]),
    ConsentSection('1. Veri sorumlusu', [
      'NefesAl Geliştirme Ekibi (astim.net). Başvuru ve sorularınız için: okandolu@gmail.com. '
          'Bu metnin aynısı astim.net/privacy.html adresinde de yayımlanmaktadır.',
    ]),
    ConsentSection('2. İşlenen kişisel veriler', [
      '• Kimlik ve iletişim: ad, soyad, doğum tarihi, cinsiyet (isteğe bağlı), e-posta adresi.',
      '• Sağlık verileri (özel nitelikli): astım tipi ve tanı yılı, ilaçlar ve kullanım kayıtları, '
          'semptom günlüğü, zirve akım (PEF) ölçümleri, ACT/C-ACT ve Mini-AQLQ sonuçları, eylem planı, '
          'egzersiz programı kayıtları ve egzersiz onayı.',
      '• Konum: yalnızca profilde seçtiğiniz il ve ilçe (GPS/kesin konum kullanılmaz).',
      '• Hekim bilgileri (isteğe bağlı): hekim adı, e-posta adresi, klinik.',
      '• Araştırma takip numarası (isteğe bağlı): hekiminizin verdiği numara.',
      '• Onay kayıtları: bu metnin ve tıbbi bilgilendirmenin onay tarihi ve sürümü.',
      '• Teknik veriler: uygulama sürümü, bildirim için cihaz anahtarı. İlaç hatırlatmaları '
          'telefonunuzda kurulur, zamanlaması sunucuya gönderilmez.',
    ]),
    ConsentSection('3. İşleme amaçları', [
      '• Hesabınızı oluşturmak ve yönetmek.',
      '• Astım takibinizi kaydetmek, size grafik, özet ve hatırlatma sunmak.',
      '• İl/ilçenize göre hava kalitesi ve polen bilgisi göstermek.',
      '• İstediğinizde hekiminize PDF rapor göndermek.',
      '• Araştırma takip numarası girdiyseniz, ilgili bilimsel çalışma kapsamında verilerinizin '
          'yetkili araştırmacı hekimlerce değerlendirilmesi.',
      '• Uygulamanın güvenliğini sağlamak ve hukuki yükümlülükleri yerine getirmek.',
    ]),
    ConsentSection('4. Hukuki sebepler', [
      'Sağlık verileriniz KVKK madde 6 uyarınca açık rızanıza dayanılarak işlenir. Kimlik ve iletişim '
          'verileriniz sözleşmenin kurulması ve ifası (md. 5/2-c), teknik veriler meşru menfaat '
          '(md. 5/2-f), yetkili merci talepleri hukuki yükümlülük (md. 5/2-ç) sebebiyle işlenir. '
          'Aşağıdaki yurt dışı aktarım KVKK md. 9 uyarınca açık rızanıza dayanır.',
    ]),
    ConsentSection('5. Aktarım', [
      '• Verileriniz Türkiye\'deki sunucularda saklanır.',
      '• Araştırma takip numarası girdiyseniz: çalışmayı yürüten yetkili hekim ve araştırmacılar '
          'verilerinizi kişiye özel hesapla girilen, şifre korumalı yönetim panelinden görebilir ve dışa '
          'aktarabilir; her görüntüleme kayıt altına alınır. Bilimsel yayınlarda yalnızca kimliksiz, toplu '
          'veriler kullanılır. Çalışmadan Ayarlar\'dan istediğiniz zaman ayrılabilirsiniz.',
      '• Hekime rapor: yalnızca siz "Hekime Rapor" ile gönderdiğinizde, rapor (PDF) e-posta hizmet '
          'sağlayıcısı Resend (ABD) üzerinden belirttiğiniz adrese iletilir.',
      '• Hava kalitesi/polen sorgularında (Open-Meteo, IQAir) yalnızca il/ilçe koordinatı paylaşılır; '
          'kimliğinizle ilişkilendirilmez.',
      '• Anlık bildirimler için Firebase Cloud Messaging (Google) kullanılır; yalnızca cihaz anahtarı ve '
          'bildirim metni iletilir.',
      '• "PDF paylaş" ile raporu kendiniz başka bir uygulamayla paylaşırsanız, o uygulamanın koşulları geçerlidir.',
      '• Kanunen yetkili kurum ve kuruluşlara, talep halinde ve mevzuatın gerektirdiği ölçüde.',
      'Verileriniz satılmaz, reklam veya profil çıkarma amacıyla kullanılmaz.',
    ]),
    ConsentSection('6. Toplama yöntemi', [
      'Verileriniz uygulamaya kendinizin girmesiyle, elektronik ortamda toplanır.',
    ]),
    ConsentSection('7. Saklama süresi', [
      'Hesabınız açık olduğu sürece saklanır. Hesabınızı sildiğinizde verileriniz (çocuk profilleri '
          'dahil) canlı sistemden hemen, sunucu yedeklerinden en geç 30 gün içinde silinir. Araştırma '
          'kapsamında daha önce kimliksizleştirilerek analize alınmış toplu veriler etik kurul ve mevzuatın '
          'öngördüğü süre boyunca saklanabilir.',
    ]),
    ConsentSection('8. Çocukların verileri', [
      '18 yaşından küçük kullanıcılar için hesap açma ve tüm onaylar veli veya yasal temsilci tarafından '
          'verilir. Veliler kendi hesaplarından çocuk profili ekleyebilir.',
    ]),
    ConsentSection('9. Haklarınız (KVKK md. 11)', [
      'Verilerinizin işlenip işlenmediğini öğrenme, bilgi talep etme, amacına uygun kullanılıp '
          'kullanılmadığını öğrenme, aktarıldığı üçüncü kişileri bilme, eksik/yanlış işlenmişse düzeltilmesini, '
          'silinmesini veya yok edilmesini isteme, itiraz etme ve zarara uğramanız halinde tazminat talep '
          'etme haklarına sahipsiniz. Başvurularınız en geç 30 gün içinde sonuçlandırılır; sonuçtan memnun '
          'kalmazsanız Kişisel Verileri Koruma Kurulu\'na başvurabilirsiniz.',
    ]),
    ConsentSection('10. Açık rızanın geri alınması', [
      'Açık rızanızı dilediğiniz zaman geri alabilirsiniz. Sağlık verileri uygulamanın temel işlevi '
          'olduğundan rızanın geri alınması hesabın silinmesi anlamına gelir; bunun için hesabınızı silebilir '
          'ya da bize yazabilirsiniz. Bu metin değişirse uygulama sizden yeniden onay ister.',
    ]),
    ConsentSection('Açık rıza beyanı', [
      'Yukarıdaki aydınlatma metnini okudum ve anladım. Sağlık verilerim dahil kişisel verilerimin, '
          'belirtilen amaçlarla ve belirtilen kişilere aktarılarak işlenmesine özgür irademle açık rıza '
          'veriyorum.',
    ]),
  ],
);

const disclaimerDoc = ConsentDoc(
  title: 'Tıbbi Bilgilendirme',
  acceptLabel: 'Okudum, kabul ediyorum',
  sections: [
    ConsentSection('NefesAl tedavinin yerine geçmez', [
      'NefesAl bir takip ve hatırlatma aracıdır. Tanı koymaz, tedavi önermez ve hekim muayenesinin '
          'yerine geçmez. İlaç, doz ve eylem planı kararlarını hekiminizle birlikte verin.',
    ]),
    ConsentSection('İlaçlarınızı kendiniz değiştirmeyin', [
      'Uygulamadaki uyarılar, skor yorumları ve hatırlatmalar genel bilgi amaçlıdır; hekiminizin '
          'önerisinin yerine geçmez. Belirtileriniz kötüleşirse ya da kontrol skorunuz düşerse hekiminize başvurun.',
    ]),
    ConsentSection('Acil durumda 112', [
      'Nefes almakta veya konuşmakta zorlanma, dudaklarda ya da tırnaklarda morarma, kurtarıcı ilaca '
          'yanıt alamama, göğüs kafesinin belirgin içe çekilmesi gibi durumlarda vakit kaybetmeden 112\'yi '
          'arayın. Uygulamanın bildirim ve uyarılarını beklemeyin.',
    ]),
    ConsentSection('Egzersiz programı', [
      'Solunum ve göğüs egzersizleri hekiminizin onayıyla yapılmalıdır. Egzersiz sırasında nefes darlığı, '
          'hırıltı, göğüs ağrısı veya baş dönmesi olursa hemen durun; çocuklar egzersizleri bir yetişkin '
          'gözetiminde yapmalıdır.',
    ]),
    ConsentSection('Hatırlatmalar', [
      'İlaç hatırlatmaları telefonunuzun ayarlarına, pil tasarrufu ve bildirim izinlerine bağlıdır ve '
          'her koşulda çalışacağı garanti edilemez. İlaçlarınızı yalnızca hatırlatmaya güvenerek takip etmeyin.',
    ]),
    ConsentSection('Bilgilerin doğruluğu', [
      'Girdiğiniz ilaç, ölçüm ve semptom bilgileri raporlara ve hatırlatmalara yansır. Bu bilgileri '
          'güncel ve doğru tutmak sizin sorumluluğunuzdadır.',
    ]),
    ConsentSection('Kabul', [
      'Bu metni okudum ve anladım. NefesAl\'ın tıbbi tedavinin ve hekim önerisinin yerine geçmediğini '
          'kabul ediyorum.',
    ]),
  ],
);
