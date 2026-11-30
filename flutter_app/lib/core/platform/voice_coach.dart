import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Egzersiz sırasında yönergeleri sesli okur.
///
/// Sesler önceden doğal bir sesle kaydedilip uygulamaya gömülmüştür
/// (`assets/voice/`); internet gerekmez ve her telefonda aynı duyulur.
/// Açık/kapalı tercihi cihazda saklanır; varsayılan açık.
class VoiceCoach {
  VoiceCoach._();
  static final VoiceCoach instance = VoiceCoach._();

  static const _prefKey = 'exercise_voice_enabled';

  /// Ekrandaki yönerge → ses dosyası. Yeni bir yönerge eklenirse buraya da
  /// kaydı eklenmeli (test/voice_coach_test.dart eksik olanı yakalar).
  static const clips = <String, String>{
    'Burnundan nefes al': 'nose_inhale',
    'Dudaklarını büz, yavaşça üfle': 'pursed_blow',
    'Burnundan al, karnın şişsin': 'belly_inhale',
    'Dudaklarını büz, karnın insin': 'belly_exhale',
    'Burnundan kocaman nefes al': 'big_inhale',
    '3’e kadar say': 'count3',
    'Ağzını aç, “Haaa” de': 'huff',
    'Gerekirse hafifçe öksür': 'cough',
    'Al, kaburgaların açılsın': 'ribs_inhale',
    'Ver, ellerinle hafifçe bastır': 'ribs_exhale',
    'Köşeye bir adım, göğsünü yaklaştır': 'corner_step',
    'Böyle kal — 5’e kadar say, nefes al ver': 'hold5',
    'Yavaşça geri çekil': 'step_back',
    'Kollarını uzat, ayağa kalk': 'stand_up',
    'Dik dur, nefes ver': 'stand_tall',
    'Yavaşça otur — nefesini tutma': 'sit_down',
    'Şişeleri omuzlarına kaldır': 'bottles_up',
    'Şimdi yukarı, gökyüzüne!': 'sky',
    'Omuzlarına indir': 'shoulders_down',
    'Kollarını aşağı indir': 'arms_down',
    'Dinlen, rahat nefes al': 'rest',
  };

  /// Egzersiz bitince: "Harika! Bu egzersizi bitirdin."
  static const doneClip = 'done';

  final AudioPlayer _player = AudioPlayer(playerId: 'exercise_voice');
  bool _ready = false;

  /// Bir cümle çalarken yeni aşama başlarsa sıradaki cümle burada bekler;
  /// böylece kısa aşamalarda cümle yarıda kesilmez. Arka arkaya birkaç
  /// istek gelirse yalnızca en sonuncusu bekletilir.
  bool _busy = false;
  String? _pending;

  /// Kullanıcı tercihi. Değişince ekran yeniden çizilsin diye dinlenebilir.
  final ValueNotifier<bool> enabled = ValueNotifier<bool>(true);

  Future<void> init() async {
    if (_ready) return;
    _ready = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      enabled.value = prefs.getBool(_prefKey) ?? true;
    } catch (_) {}
    _player.onPlayerComplete.listen((_) => _next());
    try {
      await _player.setReleaseMode(ReleaseMode.stop);
      // Müzik çalıyorsa kısılsın; iPhone sessiz moddayken de duyulsun.
      await _player.setAudioContext(AudioContext(
        iOS: AudioContextIOS(
          category: AVAudioSessionCategory.playback,
          options: const {
            AVAudioSessionOptions.duckOthers,
            AVAudioSessionOptions.mixWithOthers,
          },
        ),
        android: const AudioContextAndroid(
          // Medya sesi: telefon sessiz/titreşimdeyken de duyulur, medya
          // ses düğmesiyle ayarlanır (bildirim sesine bağlı değildir).
          contentType: AndroidContentType.speech,
          usageType: AndroidUsageType.media,
          audioFocus: AndroidAudioFocus.gainTransientMayDuck,
        ),
      ));
    } catch (e) {
      debugPrint('VoiceCoach init: $e');
    }
  }

  Future<void> setEnabled(bool value) async {
    enabled.value = value;
    if (!value) await stop();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, value);
    } catch (_) {}
  }

  /// Yönergenin kaydını çalar. Önceki cümle hâlâ sürüyorsa onu kesmez,
  /// bittiği an bunu çalar. Kaydı yoksa sessiz kalır.
  Future<void> say(String cue) => _play(clips[cue]);

  Future<void> sayDone() => _play(doneClip);

  Future<void> _play(String? clip) async {
    if (clip == null || !enabled.value) return;
    await init();
    if (_busy) {
      _pending = clip;
      return;
    }
    _busy = true;
    try {
      await _player.play(AssetSource('voice/$clip.mp3'), volume: 1.0);
    } catch (e) {
      debugPrint('VoiceCoach play $clip: $e');
      _busy = false;
    }
  }

  void _next() {
    _busy = false;
    final clip = _pending;
    _pending = null;
    if (clip != null) {
      // ignore: discarded_futures
      _play(clip);
    }
  }

  /// Duraklat / çık / ses kapat: çalanı ve bekleyeni bırak.
  Future<void> stop() async {
    _pending = null;
    _busy = false;
    try {
      await _player.stop();
    } catch (_) {}
  }
}
