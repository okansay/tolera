class AirQuality {
  AirQuality({
    required this.aqi,
    required this.category,
    this.pm25,
    this.pm10,
  });
  final int aqi;
  final String category;
  final double? pm25;
  final double? pm10;

  factory AirQuality.fromJson(Map<String, dynamic> j) => AirQuality(
        aqi: j['aqi'] as int,
        category: j['category'] as String,
        pm25: (j['pm25'] as num?)?.toDouble(),
        pm10: (j['pm10'] as num?)?.toDouble(),
      );
}

class Weather {
  Weather({
    required this.temperatureC,
    required this.humidityPct,
    required this.windKmh,
    this.feelsLikeC,
    this.windDirection,
    this.cloudCoverPct,
  });
  final double temperatureC;
  final int humidityPct;
  final double windKmh;
  final double? feelsLikeC;
  final String? windDirection;
  final int? cloudCoverPct;

  factory Weather.fromJson(Map<String, dynamic> j) => Weather(
        temperatureC: (j['temperature_c'] as num).toDouble(),
        humidityPct: j['humidity_pct'] as int,
        windKmh: (j['wind_kmh'] as num).toDouble(),
        feelsLikeC: (j['feels_like_c'] as num?)?.toDouble(),
        windDirection: j['wind_direction'] as String?,
        cloudCoverPct: j['cloud_cover_pct'] as int?,
      );
}

class Pollen {
  Pollen({
    required this.tree,
    required this.grass,
    required this.weed,
    required this.mold,
    this.alder = 0,
    this.birch = 0,
    this.olive = 0,
    this.mugwort = 0,
    this.ragweed = 0,
    this.forecast = const [],
    this.dataAvailable = true,
    this.inSeason = true,
  });

  // Aggregated (legacy)
  final int tree;
  final int grass;
  final int weed;
  final int mold;

  // Per-species (new — see backend Pollen schema). 0–5, same scale.
  final int alder;     // Kızılağaç
  final int birch;     // Huş
  final int olive;     // Zeytin
  final int mugwort;   // Pelin / misk otu
  final int ragweed;   // Amerikan otu / yabani ot

  /// 4 günlük tahmin (günlük en yüksek düzey).
  final List<PollenDay> forecast;

  /// Model bu konum için veri döndürdü mü.
  final bool dataAvailable;

  /// Bugün + önümüzdeki 4 günde ölçülebilir polen var mı.
  final bool inSeason;

  int get maxLevel => [alder, birch, olive, grass, mugwort, ragweed]
      .fold(0, (a, b) => a > b ? a : b);

  factory Pollen.fromJson(Map<String, dynamic> j) => Pollen(
        tree: j['tree'] as int? ?? 0,
        grass: j['grass'] as int? ?? 0,
        weed: j['weed'] as int? ?? 0,
        mold: j['mold'] as int? ?? 0,
        alder: j['alder'] as int? ?? 0,
        birch: j['birch'] as int? ?? 0,
        olive: j['olive'] as int? ?? 0,
        mugwort: j['mugwort'] as int? ?? 0,
        ragweed: j['ragweed'] as int? ?? 0,
        forecast: ((j['forecast'] as List?) ?? const [])
            .map((e) => PollenDay.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        dataAvailable: j['data_available'] as bool? ?? true,
        inSeason: j['in_season'] as bool? ?? true,
      );

  /// Display-ordered (label, level) pairs for the per-species widget.
  /// Keeping the labelling on the model means the widget stays thin and
  /// any future localisation lives in one place.
  List<({String label, int level})> get bySpecies => [
        (label: 'Kızılağaç',    level: alder),
        (label: 'Huş',           level: birch),
        (label: 'Zeytin',        level: olive),
        (label: 'Çayır otu',     level: grass),
        (label: 'Pelin',         level: mugwort),
        (label: 'Amerikan otu',  level: ragweed),
      ];
}

class PollenDay {
  const PollenDay({required this.date, required this.levels});
  final DateTime date;

  /// Tür → düzey (0–5), [Pollen.bySpecies] ile aynı sıra/etiketler.
  final Map<String, int> levels;

  int get maxLevel => levels.values.fold(0, (a, b) => a > b ? a : b);

  /// En yüksek düzeydeki tür(ler)in etiketi.
  String? get topSpecies {
    if (maxLevel == 0) return null;
    const labels = {
      'alder': 'Kızılağaç',
      'birch': 'Huş',
      'olive': 'Zeytin',
      'grass': 'Çayır otu',
      'mugwort': 'Pelin',
      'ragweed': 'Amerikan otu',
    };
    return levels.entries
        .where((e) => e.value == maxLevel)
        .map((e) => labels[e.key] ?? e.key)
        .join(', ');
  }

  factory PollenDay.fromJson(Map<String, dynamic> j) => PollenDay(
        date: DateTime.parse(j['date'] as String),
        levels: {
          for (final k in ['alder', 'birch', 'olive', 'grass', 'mugwort', 'ragweed'])
            k: (j[k] as num?)?.toInt() ?? 0,
        },
      );
}

class EnvironmentSummary {
  EnvironmentSummary({
    required this.city,
    required this.riskLevel,
    required this.advice,
    this.air,
    this.weather,
    this.pollen,
    this.provinceCode,
    this.district,
    this.locationResolved = true,
  });

  final String city;
  final int? provinceCode;
  final String? district;

  /// false → profilde geçerli il yok; kullanıcıdan seçmesi istenmeli.
  final bool locationResolved;
  final String riskLevel; // low|moderate|high
  final String advice;
  final AirQuality? air;
  final Weather? weather;
  final Pollen? pollen;

  factory EnvironmentSummary.fromJson(Map<String, dynamic> j) => EnvironmentSummary(
        city: j['city'] as String,
        riskLevel: j['risk_level'] as String,
        advice: j['advice'] as String,
        air: j['air'] == null ? null : AirQuality.fromJson(j['air'] as Map<String, dynamic>),
        weather: j['weather'] == null ? null : Weather.fromJson(j['weather'] as Map<String, dynamic>),
        pollen: j['pollen'] == null ? null : Pollen.fromJson(j['pollen'] as Map<String, dynamic>),
        provinceCode: (j['province_code'] as num?)?.toInt(),
        district: j['district'] as String?,
        locationResolved: j['location_resolved'] as bool? ?? true,
      );
}
