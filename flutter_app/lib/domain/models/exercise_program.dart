/// Astımlı çocuklar için evde uygulanan solunum ve göğüs mobilitesi
/// egzersiz programı — 7 adım, SIRALI.
///
/// Sıra ve anahtarlar backend'deki `app/core/exercise_program.py` ile
/// birebir aynıdır; değiştirirseniz ikisini birlikte değiştirin (sunucu
/// sıralılığı ve anahtarları doğrular).
///
/// Her egzersiz bir "zaman çizelgesine" açılır: tekrar başına fazlar
/// (nefes al / ver / tut / kalk / otur …), setler arası dinlenme ve
/// süreli egzersizlerde toplam süre. Oynatıcı ekranı ve animasyon bu
/// çizelgeyi okur; böylece animasyon, sayaç ve sesli/yazılı yönerge
/// her zaman aynı ritimde kalır.
library;

enum PhaseKind {
  inhale, // burundan nefes al
  exhale, // büzük dudakla ver
  hold, // say / tut
  huff, // "Haaa" — açık ağızla ver
  cough, // gerekirse öksür / kısa mola
  move, // hareketin "git" yarısı (kalk, yaklaş, kaldır)
  back, // hareketin "dön" yarısı (otur, geri çekil, indir)
  holdPose, // pozisyonda kal
}

class ExercisePhase {
  const ExercisePhase(this.kind, this.seconds, this.cue, {this.count = 0});

  final PhaseKind kind;
  final double seconds;

  /// Ekranda büyük yazılan yönerge ("Burnundan al").
  final String cue;

  /// >0 ise faz boyunca 1..count sayılır (ör. "1, 2, 3, 4").
  final int count;
}

enum ExerciseCategory { breathing, flexibility, strength }

extension ExerciseCategoryX on ExerciseCategory {
  String get label => switch (this) {
        ExerciseCategory.breathing => 'Solunum egzersizi',
        ExerciseCategory.flexibility => 'Esneklik egzersizi',
        ExerciseCategory.strength => 'Kuvvetlendirme egzersizi',
      };
}

class ExerciseStep {
  const ExerciseStep({
    required this.number,
    required this.key,
    required this.category,
    required this.title,
    required this.shortTitle,
    required this.howTo,
    required this.description,
    required this.phases,
    this.sets = 1,
    this.reps = 10,
    this.restSeconds = 0,
    this.totalSeconds,
    this.equipment,
  });

  final int number;
  final String key;
  final ExerciseCategory category;
  final String title;
  final String shortTitle;

  /// Resimli kartlardaki kısa adımlar.
  final List<String> howTo;

  /// Çocuğa/ebeveyne okunacak uzun açıklama.
  final String description;

  /// Bir tekrarın fazları (süreli egzersizde bir döngü).
  final List<ExercisePhase> phases;
  final int sets;
  final int reps;

  /// Setler arası dinlenme (saniye).
  final int restSeconds;

  /// Süreli egzersiz (ör. 3 dk kesintisiz). Doluysa set/tekrar yerine
  /// döngüler bu süre dolana kadar tekrarlanır.
  final int? totalSeconds;

  /// Gereken malzeme (ör. su şişesi) — başlamadan önce hatırlatılır.
  final String? equipment;

  bool get isTimed => totalSeconds != null;

  double get cycleSeconds => phases.fold(0.0, (a, p) => a + p.seconds);

  String get dosageLabel {
    if (isTimed) {
      final m = totalSeconds! ~/ 60;
      return '$m dakika boyunca kesintisiz';
    }
    return '$sets set / $reps tekrar';
  }

  /// Tüm egzersizin düz zaman çizelgesi.
  List<TimelineSegment> buildTimeline() {
    final out = <TimelineSegment>[];
    double t = 0;
    if (isTimed) {
      var cycle = 0;
      while (t < totalSeconds! - 0.001) {
        cycle++;
        for (var i = 0; i < phases.length; i++) {
          final p = phases[i];
          out.add(TimelineSegment(
            start: t,
            seconds: p.seconds,
            phaseIndex: i,
            phase: p,
            set: 1,
            rep: cycle,
          ));
          t += p.seconds;
        }
      }
      return out;
    }
    for (var s = 1; s <= sets; s++) {
      for (var r = 1; r <= reps; r++) {
        for (var i = 0; i < phases.length; i++) {
          final p = phases[i];
          out.add(TimelineSegment(
            start: t,
            seconds: p.seconds,
            phaseIndex: i,
            phase: p,
            set: s,
            rep: r,
          ));
          t += p.seconds;
        }
      }
      if (s < sets && restSeconds > 0) {
        out.add(TimelineSegment(
          start: t,
          seconds: restSeconds.toDouble(),
          phaseIndex: -1,
          phase: ExercisePhase(
            PhaseKind.holdPose,
            restSeconds.toDouble(),
            'Dinlen, rahat nefes al',
          ),
          set: s,
          rep: reps,
          isRest: true,
        ));
        t += restSeconds;
      }
    }
    return out;
  }
}

class TimelineSegment {
  const TimelineSegment({
    required this.start,
    required this.seconds,
    required this.phaseIndex,
    required this.phase,
    required this.set,
    required this.rep,
    this.isRest = false,
  });

  final double start;
  final double seconds;

  /// Tekrar içindeki faz sırası; dinlenmede -1.
  final int phaseIndex;
  final ExercisePhase phase;
  final int set;
  final int rep;
  final bool isRest;

  double get end => start + seconds;
}

class ExerciseProgram {
  ExerciseProgram._();

  static const version = 'v1';

  static const steps = <ExerciseStep>[
    ExerciseStep(
      number: 1,
      key: 'pursed_lip_control',
      category: ExerciseCategory.breathing,
      title: 'Büzük dudak solunumuyla solunum kontrolü',
      shortTitle: 'Büzük dudak solunumu',
      howTo: [
        '1, 2 diye sayarak burnundan derin nefes al.',
        '1, 2, 3, 4 diye sayarak dudaklarını büz ve yavaşça nefes ver.',
      ],
      description:
          'Burnundan yavaşça “1, 2” diye sayarak, mis kokulu bir çiçeği '
          'koklar gibi derin bir nefes al. Sonra dudaklarını büz ve bir '
          'doğum günü mumunun alevini söndürmeyecek kadar yavaşça, '
          '“1, 2, 3, 4” diyerek nefesini dışarı üfle. Bir şarkının ritmi '
          'gibi, hiç acele etmeden 3 dakika boyunca devam et ve '
          'ciğerlerini rahatlat!',
      totalSeconds: 180,
      phases: [
        ExercisePhase(PhaseKind.inhale, 2, 'Burnundan nefes al', count: 2),
        ExercisePhase(PhaseKind.exhale, 4, 'Dudaklarını büz, yavaşça üfle',
            count: 4),
      ],
    ),
    ExerciseStep(
      number: 2,
      key: 'pursed_lip_diaphragmatic',
      category: ExerciseCategory.breathing,
      title: 'Büzük dudakla diyafragmatik solunum',
      shortTitle: 'Karın (balon) nefesi',
      howTo: [
        'Sırtüstü uzan. Bir elini göğsünün üzerine, diğer elini karnına koy.',
        'Burnundan nefes al (karnın yükselsin). Dudaklarını büzüp yavaşça '
            'ver (karnın insin).',
      ],
      description:
          'Sırtüstü rahatça uzan. Bir elini göğsünün üzerine, diğer elini '
          'karnına (kaburgalarının hemen altına) koy. Burnundan yavaşça '
          'nefes alırken karnındaki elinin bir balon gibi yukarı kalktığını '
          'hisset; göğsündeki el hiç kıpırdamasın. Dudaklarını büzüp bir '
          'mumu üfler gibi nefesini yavaşça ver ve karnındaki balonun '
          'indiğini hisset. Bu oyunu tam 10 defa üst üste tekrar et!',
      sets: 1,
      reps: 10,
      phases: [
        ExercisePhase(PhaseKind.inhale, 3, 'Burnundan al, karnın şişsin',
            count: 3),
        ExercisePhase(PhaseKind.exhale, 4, 'Dudaklarını büz, karnın insin',
            count: 4),
      ],
    ),
    ExerciseStep(
      number: 3,
      key: 'acbt',
      category: ExerciseCategory.breathing,
      title: 'Aktif solunum döngüsü tekniği',
      shortTitle: 'Haaa nefesi',
      howTo: [
        'Burnundan kocaman nefes al.',
        '3’e kadar sayıp yavaşça bırak.',
        'Ağzını açıp “Haaa” diye ver.',
        'Gerekirse öksür.',
      ],
      description:
          'Yavaşça ve sakince nefes alıp vererek göğsünü rahatlat. '
          'Burnundan kocaman bir nefes al, ciğerlerini bir balon gibi şişir. '
          '3’e kadar sayıp yavaşça bırak. Ağzını kocaman açıp, soğuk bir '
          'günde buğulu cama hohlar gibi “Haaa” diye nefesini dışarı ver. '
          'Boğazın gıdıklanırsa hafifçe öksürerek içerideki birikintileri '
          'dışarı at!',
      sets: 1,
      reps: 10,
      phases: [
        ExercisePhase(PhaseKind.inhale, 3, 'Burnundan kocaman nefes al'),
        ExercisePhase(PhaseKind.hold, 3, '3’e kadar say', count: 3),
        ExercisePhase(PhaseKind.huff, 3, 'Ağzını aç, “Haaa” de'),
        ExercisePhase(PhaseKind.cough, 2, 'Gerekirse hafifçe öksür'),
      ],
    ),
    ExerciseStep(
      number: 4,
      key: 'lower_thoracic_expansion',
      category: ExerciseCategory.breathing,
      title: 'Alt torasik genişleme egzersizi',
      shortTitle: 'Akordeon nefesi',
      howTo: [
        'Nefes alırken kaburgalarını genişlet ve ellerinle iki yana it.',
        'Nefes verirken ellerinle hafifçe bastırarak göğsünün küçülmesine '
            've havanın çıkmasına yardım et.',
      ],
      description:
          'Ellerini belinin hemen üstüne, kaburgalarının iki yanına koy '
          '(sanki kendine küçük bir sarılma veriyor gibi). Burnundan derin '
          'bir nefes alırken kaburgalarını genişlet ve ellerini iki yana '
          'doğru it — tıpkı açılan bir akordeon gibi! Nefesini yavaşça '
          'dışarı verirken ellerinle kaburgalarına hafifçe bastırarak '
          'yardım et. Bu hareketi tam 10 defa yap!',
      sets: 1,
      reps: 10,
      phases: [
        ExercisePhase(PhaseKind.inhale, 3, 'Al, kaburgaların açılsın',
            count: 3),
        ExercisePhase(PhaseKind.exhale, 4, 'Ver, ellerinle hafifçe bastır',
            count: 4),
      ],
    ),
    ExerciseStep(
      number: 5,
      key: 'wall_pectoral_stretch',
      category: ExerciseCategory.flexibility,
      title: 'Köşede göğüs (pektoral) kaslarının gerilmesi',
      shortTitle: 'Köşe germesi',
      howTo: [
        'Odanın bir köşesine yüzün dönük dur.',
        'Kollarını omuz hizasında yanlara aç, dirseklerini bük; avuçlarını '
            've ön kollarını iki duvara yasla.',
        'Bir adım köşeye doğru at, göğsünü köşeye yavaşça yaklaştır. '
            '5’e kadar say, nefes al ve ver.',
      ],
      description:
          'Odanın bir köşesine yüzün dönük dur. Kollarını omuz hizasında '
          'yanlara aç ve dirseklerini bük; kolların bir kale direği gibi '
          'olsun. Avuçlarını ve ön kollarını iki yandaki duvarlara yasla. '
          'Bir adım köşeye doğru at ve göğsünü köşeye yavaşça yaklaştır. '
          'Göğüs kaslarının tatlıca esnediğini ve kanatlarının açıldığını '
          'hisset; acıtmamalı. Bu şekilde dururken içinden 5’e kadar say ve '
          'sakince nefes alıp vermeye devam et. Yavaşça geriye çekilip '
          'rahatla. Bu eğlenceli hareketi tam 10 defa yap!',
      sets: 1,
      reps: 10,
      phases: [
        ExercisePhase(PhaseKind.move, 2, 'Köşeye bir adım, göğsünü yaklaştır'),
        ExercisePhase(PhaseKind.holdPose, 5,
            'Böyle kal — 5’e kadar say, nefes al ver', count: 5),
        ExercisePhase(PhaseKind.back, 2, 'Yavaşça geri çekil'),
      ],
    ),
    ExerciseStep(
      number: 6,
      key: 'sit_to_stand',
      category: ExerciseCategory.strength,
      title: 'Ek ağırlık kullanılmadan otur-kalk ve kuadriseps egzersizi',
      shortTitle: 'Roket otur-kalk',
      howTo: [
        'Sandalyeye dik otur, ayaklarını yere bas.',
        'Kollarını öne uzat, ayağa kalk.',
        'Yavaşça otur. (Nefesini tutma.)',
      ],
      description:
          'Bir sandalyeye dik bir şekilde otur, ayaklarını yere tam bas. '
          'Ellerinden destek almadan, kollarını öne uzatıp tıpkı roket gibi '
          'ya da uçmaya hazırlanan bir süper kahraman gibi ayağa kalk! '
          'Bacaklarının ve karnının güçlendiğini hisset. Kendini sandalyeye '
          'birden bırakmadan, yavaş ve kontrollü bir şekilde geri otur. '
          'Kalkıp otururken nefesini sakın tutma. 5 defa yap, biraz dinlen '
          've 5 defa daha yap!',
      sets: 2,
      reps: 5,
      restSeconds: 30,
      equipment: 'Kolçaksız, sağlam bir sandalye',
      phases: [
        ExercisePhase(PhaseKind.move, 2, 'Kollarını uzat, ayağa kalk'),
        ExercisePhase(PhaseKind.holdPose, 1, 'Dik dur, nefes ver'),
        ExercisePhase(PhaseKind.back, 3, 'Yavaşça otur — nefesini tutma'),
      ],
    ),
    ExerciseStep(
      number: 7,
      key: 'bottle_shoulder_biceps',
      category: ExerciseCategory.strength,
      title: 'Su şişesiyle omuz ve biseps egzersizi',
      shortTitle: 'Şişe kaldırma',
      howTo: [
        'Dirseklerini bükerek şişeleri omuzlarına kaldır.',
        'Şişeleri yukarı kaldır ve tekrar indir.',
      ],
      description:
          'İki eline de küçük birer su şişesi (500–600 ml) al. Dik otur ya '
          'da ayakta dur. Dirseklerini bükerek su şişelerini omuzlarına '
          'doğru yavaşça kaldır. Ardından şişeleri yavaşça yukarı, '
          'gökyüzüne doğru kaldır ve tekrar indir. Hareketi yaparken '
          'nefesini sakın tutma. 5 defa yap, biraz dinlen ve 5 defa daha '
          'yap!',
      sets: 2,
      reps: 5,
      restSeconds: 30,
      equipment: 'İki küçük su şişesi (500–600 ml)',
      phases: [
        ExercisePhase(PhaseKind.move, 2, 'Şişeleri omuzlarına kaldır'),
        ExercisePhase(PhaseKind.move, 2, 'Şimdi yukarı, gökyüzüne!'),
        ExercisePhase(PhaseKind.back, 2, 'Omuzlarına indir'),
        ExercisePhase(PhaseKind.back, 2, 'Kollarını aşağı indir'),
      ],
    ),
  ];

  static int get total => steps.length;

  static ExerciseStep byNumber(int n) => steps[n - 1];

  /// Yaklaşık toplam süre (dakika) — program ekranında gösterilir.
  static int get approxMinutes {
    var s = 0.0;
    for (final st in steps) {
      final tl = st.buildTimeline();
      s += tl.isEmpty ? 0 : tl.last.end;
    }
    return (s / 60).round();
  }
}
