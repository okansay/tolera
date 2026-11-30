/// Kayıtta okutulan ve onaylatılan metinler.
///
/// Metin değişirse [consentVersion] güncellenmeli; sunucu, kullanıcının hangi
/// sürümü onayladığını saklar (profiles.consent_version).
library;

const consentVersion = '2026-11-30b';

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
          'AiTakip uygulamasını kullanırken kişisel verilerinizin nasıl işlendiğini açıklar. '
          'Sürüm: $consentVersion.',
    ]),
    ConsentSection('1. Veri sorumlusu', [
      'AiTakip Geliştirme Ekibi (ait.turkpediatri.com). Başvuru ve sorularınız için: okandolu@gmail.com. '
          'Bu metnin aynısı ait.turkpediatri.com/privacy.html adresinde de yayımlanmaktadır.',
    ]),
    ConsentSection('2. İşlenen kişisel veriler', [
      '• Kimlik ve iletişim: ad, soyad, doğum tarihi, cinsiyet (isteğe bağlı), e-posta adresi.',
      '• Sağlık verileri (özel nitelikli): alerjen immünoterapisi bilgileri (alerjenler, ürün, uygulama '
          'yolu, protokol, tarihler, triptaz düzeyi, adrenalin otoenjektörü), doz kayıtları, belirti–ilaç '
          'günlüğü ve skorları, yan etki ve arı sokması kayıtları, ölçek (anket) yanıtları, semptomatik '
          'ilaçlar ve kullanım kayıtları.',
      '• Konum: yalnızca profilde seçtiğiniz il ve ilçe (GPS/kesin konum kullanılmaz).',
      '• Hekim bilgileri (isteğe bağlı): hekim adı, e-posta adresi, klinik.',
      '• Araştırma takip numarası (isteğe bağlı): hekiminizin verdiği numara.',
      '• Onay kayıtları: bu metnin ve tıbbi bilgilendirmenin onay tarihi ve sürümü.',
      '• Teknik veriler: uygulama sürümü, bildirim için cihaz anahtarı. İlaç hatırlatmaları '
          'telefonunuzda kurulur, zamanlaması sunucuya gönderilmez.',
    ]),
    ConsentSection('3. İşleme amaçları', [
      '• Hesabınızı oluşturmak ve yönetmek.',
      '• İmmünoterapi takibinizi kaydetmek, size grafik, özet ve hatırlatma sunmak.',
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
      '• Verileriniz Almanya\'da (Avrupa Birliği) bulunan, yalnızca bu uygulamaya ayrılmış sunucu '
          'ortamında, şifreli bağlantıyla erişilerek saklanır. Bu yurt dışı aktarım açık rızanıza dayanır.',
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
    ConsentSection('AiTakip tedavinin yerine geçmez', [
      'AiTakip bir takip ve hatırlatma aracıdır. Tanı koymaz, tedavi önermez ve hekim muayenesinin '
          'yerine geçmez. İmmünoterapi dozu, doz atlama/erteleme ve ilaç kararlarını hekiminizle birlikte verin.',
    ]),
    ConsentSection('İlaçlarınızı kendiniz değiştirmeyin', [
      'Uygulamadaki uyarılar, skor yorumları ve hatırlatmalar genel bilgi amaçlıdır; hekiminizin '
          'önerisinin yerine geçmez. Yan etki dereceleri işaretlediğiniz belirtilerden hesaplanan önerilerdir; '
          'kesin değerlendirmeyi hekiminiz yapar.',
    ]),
    ConsentSection('Acil durumda 112', [
      'Doz ya da arı sokması sonrası nefes darlığı, hırıltı, boğazda sıkışma, ses kısıklığı, yaygın kurdeşen, '
          'baş dönmesi veya bayılma hissi olursa hekiminizin verdiği adrenalin otoenjektörünü uygulayın ve '
          'vakit kaybetmeden 112\'yi arayın. Uygulamanın uyarılarını beklemeyin.',
    ]),
    ConsentSection('Enjeksiyonlar', [
      'Enjeksiyon (SCIT/VIT) dozları yalnızca sağlık kuruluşunda, acil müdahale olanağı bulunan ortamda '
          'uygulanmalı ve sonrasında hekiminizin önerdiği süre (genellikle en az 30 dakika) gözlemde kalınmalıdır.',
    ]),
    ConsentSection('Hatırlatmalar', [
      'Doz ve ilaç hatırlatmaları telefonunuzun ayarlarına, pil tasarrufu ve bildirim izinlerine bağlıdır ve '
          'her koşulda çalışacağı garanti edilemez. İlaçlarınızı yalnızca hatırlatmaya güvenerek takip etmeyin.',
    ]),
    ConsentSection('Bilgilerin doğruluğu', [
      'Girdiğiniz ilaç, ölçüm ve semptom bilgileri raporlara ve hatırlatmalara yansır. Bu bilgileri '
          'güncel ve doğru tutmak sizin sorumluluğunuzdadır.',
    ]),
    ConsentSection('Kabul', [
      'Bu metni okudum ve anladım. AiTakip\'in tıbbi tedavinin ve hekim önerisinin yerine geçmediğini '
          'kabul ediyorum.',
    ]),
  ],
);
