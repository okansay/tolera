import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform, SocketException;

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Çevrimdışı çalışma — ağ katmanında, ekranlara dokunmadan.
///
/// * **Okuma:** Başarılı her GET yanıtı telefonda saklanır. İnternet yokken
///   aynı istek saklanan yanıtla karşılanır (ilaç listesi, eylem planı,
///   geçmiş kayıtlar, skorlar… açılır).
/// * **Yazma:** Semptom, PEF, ACT/ACQ, AQLQ, "aldım/almadım", "kurtarıcı
///   kullandım", yeni kutu ve eylem planı internet yokken kuyruğa alınır;
///   ekran kayıt başarılıymış gibi devam eder. Kayıt anı (`client_time`)
///   isteğe eklenir, böylece sonradan gönderilse de doğru saatle saklanır.
/// * **Gönderim:** Bağlantı gelince, uygulama öne gelince ve kuyruk doluyken
///   dakikada bir sırayla gönderilir. Kullanıcıya ayrıca bir şey gösterilmez.
/// * Çıkış yapınca önbellek ve kuyruk silinir (cihazı başkası kullanabilir).
class OfflineStore {
  OfflineStore._();

  static const _cachePrefix = 'offline.cache.';
  static const _queueKey = 'offline.queue';
  static const _maxEntryBytes = 400 * 1024;

  /// Kuyruktan en az bir kayıt sunucuya ulaştığında artar; ekranlar bunu
  /// dinleyip verilerini sunucudan tazeler.
  static final synced = ValueNotifier<int>(0);

  static String _cacheKey(RequestOptions o) =>
      '$_cachePrefix${o.headers['X-Profile-Id'] ?? '-'}|${o.uri.path}?${o.uri.query}';

  static Future<void> saveCache(RequestOptions o, dynamic data) async {
    try {
      final raw = jsonEncode(data);
      if (raw.length > _maxEntryBytes) return;
      final p = await SharedPreferences.getInstance();
      await p.setString(_cacheKey(o), raw);
    } catch (_) {}
  }

  static Future<dynamic> readCache(RequestOptions o) async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(_cacheKey(o));
      return raw == null ? null : jsonDecode(raw);
    } catch (_) {
      return null;
    }
  }

  /// Önbellekteki bir GET yanıtını yerinde günceller (çevrimdışı yazma
  /// sonrası listeler güncel görünsün diye).
  static Future<void> mutateCache(
    String pathEndsWith,
    dynamic Function(dynamic current) f, {
    String? profileId,
  }) async {
    try {
      final p = await SharedPreferences.getInstance();
      for (final k in p.getKeys().where((k) => k.startsWith(_cachePrefix))) {
        final rest = k.substring(_cachePrefix.length);
        final sep = rest.indexOf('|');
        final prof = rest.substring(0, sep);
        final path = rest.substring(sep + 1).split('?').first;
        if (!path.endsWith(pathEndsWith)) continue;
        if (prof != (profileId ?? '-')) continue;
        final raw = p.getString(k);
        if (raw == null) continue;
        final next = f(jsonDecode(raw));
        if (next != null) await p.setString(k, jsonEncode(next));
      }
    } catch (_) {}
  }

  static Future<List<Map<String, dynamic>>> queue() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString(_queueKey);
    if (raw == null) return [];
    try {
      return (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
    } catch (_) {
      return [];
    }
  }

  static Future<void> _saveQueue(List<Map<String, dynamic>> q) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_queueKey, jsonEncode(q));
  }

  static Future<void> enqueue(RequestOptions o) async {
    final q = await queue();
    q.add({
      'method': o.method,
      'url': o.uri.toString(),
      'data': o.data,
      'profile': o.headers['X-Profile-Id'],
      'queued_at': DateTime.now().toUtc().toIso8601String(),
      'attempts': 0,
    });
    await _saveQueue(q);
  }

  static Future<void> clearAll() async {
    final p = await SharedPreferences.getInstance();
    for (final k in p.getKeys().where((k) => k.startsWith(_cachePrefix)).toList()) {
      await p.remove(k);
    }
    await p.remove(_queueKey);
  }

  // ── Gönderim ──────────────────────────────────────────────────────────

  static Dio? _dio;
  static bool _flushing = false;
  static Timer? _timer;
  static StreamSubscription<List<ConnectivityResult>>? _conn;
  static _Lifecycle? _life;

  /// Uygulama başlarken bir kez çağrılır.
  static void start(Dio dio) {
    _dio = dio;
    if (kIsWeb || Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      _conn ??= Connectivity().onConnectivityChanged.listen((r) {
        if (r.any((x) => x != ConnectivityResult.none)) {
          // ignore: discarded_futures
          flush();
        }
      });
    } catch (_) {}
    _life ??= _Lifecycle()..attach();
    _timer ??= Timer.periodic(const Duration(seconds: 60), (_) async {
      if ((await queue()).isNotEmpty) await flush();
    });
    // ignore: discarded_futures
    flush();
  }

  /// Kuyruğu sırayla gönderir. Ağ hatasında durur (sıra korunur);
  /// sunucu kaydı geçersiz sayarsa (4xx) o kayıt atlanır.
  static Future<void> flush() async {
    final dio = _dio;
    if (dio == null || _flushing) return;
    _flushing = true;
    try {
      var q = await queue();
      var sent = 0;
      while (q.isNotEmpty) {
        final item = q.first;
        try {
          await dio.request<dynamic>(
            item['url'] as String,
            data: item['data'],
            options: Options(
              method: item['method'] as String,
              headers: {if (item['profile'] != null) 'X-Profile-Id': item['profile']},
              extra: {'offline_replay': true},
            ),
          );
          q.removeAt(0);
          sent++;
        } on DioException catch (e) {
          if (isNetworkError(e)) break;
          final code = e.response?.statusCode ?? 0;
          if (code >= 400 && code < 500 && code != 401 && code != 429) {
            if (kDebugMode) debugPrint('offline: dropped ${item['url']} ($code)');
            q.removeAt(0);
          } else {
            item['attempts'] = (item['attempts'] as int? ?? 0) + 1;
            if ((item['attempts'] as int) > 50) q.removeAt(0);
            break;
          }
        }
        await _saveQueue(q);
      }
      if (sent > 0) synced.value++;
    } finally {
      _flushing = false;
    }
  }

  static bool isNetworkError(DioException e) {
    if (e.response != null) return false;
    return switch (e.type) {
      DioExceptionType.connectionError ||
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout =>
        true,
      DioExceptionType.unknown => e.error is SocketException || e.error == null,
      _ => false,
    };
  }
}

class _Lifecycle with WidgetsBindingObserver {
  void attach() => WidgetsBinding.instance.addObserver(this);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // ignore: discarded_futures
      OfflineStore.flush();
    }
  }
}

/// Dio ara katmanı: GET önbelleği + çevrimdışı yazma kuyruğu.
class OfflineInterceptor extends Interceptor {
  static final _rxMedAction = RegExp(r'/api/v1/medications/([0-9a-f-]{36})/(mark|use|refill|toggle)$');
  static const _timestamped = [
    '/api/v1/symptoms/',
    '/api/v1/peakflow/',
    '/api/v1/scores/act',
    '/api/v1/scores/acq',
    '/api/v1/aqlq/',
  ];

  static bool _cacheable(RequestOptions o) =>
      o.method == 'GET' &&
      o.uri.path.startsWith('/api/v1/') &&
      !o.uri.path.contains('/auth/') &&
      !o.uri.path.contains('/reports/');

  static bool _queueable(RequestOptions o) {
    final p = o.uri.path;
    if (o.method == 'POST' && _timestamped.contains(p)) return true;
    if (o.method == 'POST' && _rxMedAction.hasMatch(p)) return true;
    if (o.method == 'POST' && p == '/api/v1/actionplan/') return true;
    return false;
  }

  @override
  void onRequest(RequestOptions o, RequestInterceptorHandler handler) {
    // Kayıt anını ekle (çevrimdışı gönderilse de doğru zaman)
    if (o.method == 'POST' && _timestamped.contains(o.uri.path) && o.data is Map) {
      final m = Map<String, dynamic>.from(o.data as Map);
      m.putIfAbsent('client_time', () => DateTime.now().toUtc().toIso8601String());
      o.data = m;
    }
    final med = _rxMedAction.firstMatch(o.uri.path);
    if (o.method == 'POST' && med != null && med.group(2) == 'use' && o.data is Map) {
      final m = Map<String, dynamic>.from(o.data as Map);
      m.putIfAbsent('used_at', () => DateTime.now().toUtc().toIso8601String());
      o.data = m;
    }
    handler.next(o);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final o = response.requestOptions;
    if (_cacheable(o) && response.statusCode == 200) {
      // ignore: discarded_futures
      OfflineStore.saveCache(o, response.data);
    }
    if (o.extra['offline_replay'] != true && o.method != 'GET') {
      // Bağlantı var — bekleyen kayıt varsa arkadan gönder
      // ignore: discarded_futures
      OfflineStore.flush();
    }
    handler.next(response);
  }

  @override
  Future<void> onError(DioException e, ErrorInterceptorHandler handler) async {
    final o = e.requestOptions;
    if (!OfflineStore.isNetworkError(e) || o.extra['offline_replay'] == true) {
      return handler.next(e);
    }
    if (_cacheable(o)) {
      final cached = await OfflineStore.readCache(o);
      if (cached != null) {
        return handler.resolve(Response(requestOptions: o, data: cached, statusCode: 200, extra: {'offline': true}));
      }
      return handler.next(e);
    }
    if (_queueable(o)) {
      await OfflineStore.enqueue(o);
      final data = await _synthetic(o);
      return handler.resolve(Response(requestOptions: o, data: data, statusCode: 200, extra: {'offline': true}));
    }
    handler.next(e);
  }

  /// Ekranın beklediği biçimde geçici yanıt (+ önbelleği güncelle).
  static Future<dynamic> _synthetic(RequestOptions o) async {
    final body = o.data is Map ? Map<String, dynamic>.from(o.data as Map) : <String, dynamic>{};
    final now = DateTime.now().toUtc().toIso8601String();
    final id = 'yerel-${DateTime.now().microsecondsSinceEpoch}';
    final prof = o.headers['X-Profile-Id'] as String?;
    final p = o.uri.path;

    // Ana sayfadaki "bugün yapıldı" göstergeleri internetsiz de doğru olsun:
    // ilgili "son kayıt" önbelleğini yerel kayıtla güncelle.
    if (p == '/api/v1/symptoms/') {
      final sym = {...body, 'id': id, 'recorded_at': body['client_time'] ?? now};
      await OfflineStore.mutateCache('/api/v1/symptoms/today', (_) => sym, profileId: prof);
      return sym;
    }
    if (p == '/api/v1/peakflow/') {
      final pf = {...body, 'id': id, 'measured_at': body['client_time'] ?? now};
      await OfflineStore.mutateCache('/api/v1/peakflow/latest', (_) => pf, profileId: prof);
      return pf;
    }
    if (p == '/api/v1/scores/act' || p == '/api/v1/scores/acq') {
      final act = p.endsWith('act');
      final vals = body.entries.where((e) => e.key.startsWith(act ? 'q' : 'acq_q')).map((e) => (e.value as num?) ?? 0);
      final total = act ? vals.fold<num>(0, (a, b) => a + b) : (vals.isEmpty ? 0 : vals.reduce((a, b) => a + b) / vals.length);
      final level = act
          ? (total >= 20 ? 'controlled' : total >= 16 ? 'partial' : 'uncontrolled')
          : (total <= 0.75 ? 'controlled' : total < 1.5 ? 'partial' : 'uncontrolled');
      final sc = {...body, 'id': id, 'scored_at': body['client_time'] ?? now, 'tool': act ? 'ACT' : 'ACQ',
        'total_score': total, 'control_level': level};
      await OfflineStore.mutateCache('/api/v1/scores/latest', (_) => sc, profileId: prof);
      return sc;
    }
    if (p == '/api/v1/aqlq/') {
      final vals = body.entries.where((e) => RegExp(r'^q\d+$').hasMatch(e.key)).map((e) => (e.value as num?) ?? 0).toList();
      final mean = vals.isEmpty ? null : vals.reduce((a, b) => a + b) / vals.length;
      return {...body, 'id': id, 'scored_at': body['client_time'] ?? now, 'total_score': mean};
    }
    if (p == '/api/v1/actionplan/') {
      final plan = {...body, 'id': id, 'created_at': now, 'is_active': true};
      await OfflineStore.mutateCache('/api/v1/actionplan/', (_) => plan, profileId: prof);
      return plan;
    }
    final m = _rxMedAction.firstMatch(p);
    if (m != null) {
      final medId = m.group(1)!;
      final action = m.group(2)!;
      Map<String, dynamic>? med;
      int delta = 0;
      String? toggled;
      final sched = body['scheduled_time'] as String?;

      // Bugünkü kayıtlar önbelleği: aldım işaretleri ekranda doğru görünsün
      await OfflineStore.mutateCache('/api/v1/medications/logs/', (cur) {
        if (cur is! List || sched == null) return null;
        final list = cur.cast<dynamic>().toList();
        final at = DateTime.tryParse(sched)?.toUtc();
        int idx = list.indexWhere((x) =>
            x is Map && x['medication_id'] == medId && DateTime.tryParse('${x['scheduled_time']}')?.toUtc() == at);
        final prevTaken = idx >= 0 && list[idx]['status'] == 'taken';
        if (action == 'toggle') {
          if (prevTaken) {
            list.removeAt(idx);
            toggled = 'untaken';
          } else {
            if (idx >= 0) list.removeAt(idx);
            list.add({'id': id, 'medication_id': medId, 'scheduled_time': sched, 'status': 'taken', 'taken_at': now});
            toggled = 'taken';
          }
        } else if (action == 'mark') {
          final st = body['status'] as String? ?? 'taken';
          if (idx >= 0) list.removeAt(idx);
          list.add({'id': id, 'medication_id': medId, 'scheduled_time': sched, 'status': st, 'taken_at': st == 'taken' ? now : null});
          if (st == 'taken' && !prevTaken) delta = -1;
          if (st != 'taken' && prevTaken) delta = 1;
        }
        return list;
      }, profileId: prof);

      await OfflineStore.mutateCache('/api/v1/medications/', (cur) {
        if (cur is! List) return null;
        final list = cur.cast<dynamic>().toList();
        final i = list.indexWhere((x) => x is Map && x['id'] == medId);
        if (i < 0) return null;
        final x = Map<String, dynamic>.from(list[i] as Map);
        final per = (x['dose_count'] as int?) ?? 1;
        int? rem = x['doses_remaining'] as int?;
        if (rem != null) {
          if (action == 'use') rem -= (body['amount'] as int? ?? 1);
          if (action == 'mark') rem += delta * per;
          if (action == 'toggle') rem += (toggled == 'taken' ? -per : per);
          if (action == 'refill') rem = (body['doses_remaining'] as int?) ?? (x['pack_size'] as int? ?? rem);
          x['doses_remaining'] = rem < 0 ? 0 : rem;
        }
        med = x;
        list[i] = x;
        return list;
      }, profileId: prof);

      if (action == 'toggle') return {'action': toggled ?? 'taken'};
      return med ?? {'id': medId, 'name': '', 'type': 'controller'};
    }
    return {...body, 'id': id};
  }
}
