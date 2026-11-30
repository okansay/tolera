import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nefestal/core/network/offline.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// İnterneti açıp kapatabildiğimiz sahte ağ.
class FakeNet implements HttpClientAdapter {
  bool online = true;
  final sent = <String>[];
  int remaining = 60;

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    if (!online) {
      throw DioException(requestOptions: o, type: DioExceptionType.connectionError);
    }
    sent.add('${o.method} ${o.uri.path} ${o.data is Map ? jsonEncode(o.data) : ''}');
    dynamic body;
    final p = o.uri.path;
    if (p == '/api/v1/medications/') {
      body = [
        {'id': '11111111-1111-1111-1111-111111111111', 'name': 'Ventolin', 'type': 'reliever',
         'dose_count': 2, 'pack_size': 200, 'doses_remaining': remaining}
      ];
    } else if (p == '/api/v1/medications/logs/') {
      body = [];
    } else if (p == '/api/v1/scores/latest' || p == '/api/v1/symptoms/today') {
      body = null;
    } else {
      body = {'ok': true};
    }
    return ResponseBody.fromString(jsonEncode(body), 200, headers: {
      Headers.contentTypeHeader: ['application/json'],
    });
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late Dio dio;
  late FakeNet net;
  const med = '11111111-1111-1111-1111-111111111111';

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    net = FakeNet();
    dio = Dio(BaseOptions(baseUrl: 'https://astim.net'))..httpClientAdapter = net;
    dio.interceptors.add(OfflineInterceptor());
    OfflineStore.start(dio);
  });

  test('internet yokken önbellekten okur, kayıtları saklar, gelince gönderir', () async {
    // Çevrimiçi: liste önbelleğe girer
    final first = await dio.get('/api/v1/medications/');
    expect((first.data as List).first['doses_remaining'], 60);
    await dio.get('/api/v1/medications/logs/', queryParameters: {'days': 2});

    // Çevrimdışı
    net.online = false;
    final cached = await dio.get('/api/v1/medications/');
    expect((cached.data as List).first['name'], 'Ventolin');

    final sym = await dio.post('/api/v1/symptoms/', data: {'cough': 2});
    expect(sym.data['id'], startsWith('yerel-'));
    expect(sym.data['recorded_at'], isNotNull);

    final act = await dio.post('/api/v1/scores/act', data: {'q1': 4, 'q2': 4, 'q3': 4, 'q4': 4, 'q5': 3});
    expect(act.data['total_score'], 19);
    expect(act.data['control_level'], 'partial');

    final use = await dio.post('/api/v1/medications/$med/use', data: {'amount': 2});
    expect(use.data['doses_remaining'], 58);
    final t = DateTime.utc(2026, 10, 14, 5).toIso8601String();
    final tog = await dio.post('/api/v1/medications/$med/toggle', data: {'scheduled_time': t});
    expect(tog.data['action'], 'taken');
    final logs = await dio.get('/api/v1/medications/logs/', queryParameters: {'days': 2});
    expect((logs.data as List).single['status'], 'taken');
    final tog2 = await dio.post('/api/v1/medications/$med/toggle', data: {'scheduled_time': t});
    expect(tog2.data['action'], 'untaken');

    // Önbellekteki liste de güncellendi
    final after = await dio.get('/api/v1/medications/');
    expect((after.data as List).first['doses_remaining'], 58);
    expect((await OfflineStore.queue()).length, 5);
    expect(net.sent.where((s) => s.startsWith('POST')), isEmpty);

    // Bağlantı geldi → sırayla gönderilir, kayıt anı korunur
    net.online = true;
    await OfflineStore.flush();
    expect(await OfflineStore.queue(), isEmpty);
    final posts = net.sent.where((s) => s.startsWith('POST')).toList();
    expect(posts.length, 5);
    expect(posts.first, contains('/api/v1/symptoms/'));
    expect(posts.first, contains('client_time'));
    expect(posts[2], contains('used_at'));
  });

  test('çıkışta önbellek ve kuyruk silinir', () async {
    await dio.get('/api/v1/medications/');
    net.online = false;
    await dio.post('/api/v1/peakflow/', data: {'pef_value': 250});
    await OfflineStore.clearAll();
    expect(await OfflineStore.queue(), isEmpty);
    expect(() => dio.get('/api/v1/medications/'), throwsA(isA<DioException>()));
  });

  test('internetsiz ACT/semptom: ana sayfa "bugün yapıldı" görür, gönderince sinyal gelir', () async {
    expect((await dio.get('/api/v1/scores/latest')).data, isNull);
    await dio.get('/api/v1/symptoms/today');
    net.online = false;
    await dio.post('/api/v1/scores/act', data: {'q1': 4, 'q2': 4, 'q3': 3, 'q4': 4, 'q5': 4});
    await dio.post('/api/v1/symptoms/', data: {'cough': 1});
    final l = (await dio.get('/api/v1/scores/latest')).data as Map;
    expect(l['total_score'], 19);
    expect(DateTime.parse(l['scored_at'] as String).toLocal().day, DateTime.now().day);
    expect((await dio.get('/api/v1/symptoms/today')).data, isNotNull);

    final before = OfflineStore.synced.value;
    net.online = true;
    await OfflineStore.flush();
    expect(OfflineStore.synced.value, before + 1);
    expect(net.sent.where((x) => x.startsWith('POST')).length, 2);
  });
}
