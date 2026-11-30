import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tolera/core/network/offline.dart';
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
    dio = Dio(BaseOptions(baseUrl: 'https://ait.turkpediatri.com'))..httpClientAdapter = net;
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

    final dose = await dio.post('/api/v1/doses/', data: {'course_id': 'c1', 'taken_at': '2026-11-30T06:00:00Z'});
    expect(dose.data['id'], startsWith('yerel-'));
    expect(dose.data['taken_at'], '2026-11-30T06:00:00Z');

    final diary = await dio.put('/api/v1/diary/', data: {
      'entry_date': '2026-11-30', 'nasal_obstruction': 3, 'rhinorrhea': 3, 'sneezing': 0,
      'nasal_itching': 0, 'ocular_itching': 0, 'ocular_watering': 0, 'meds_used': ['incs']});
    expect(diary.data['csms'], 3.0);
    expect(diary.data['dms'], 2);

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
    expect(posts.length, 4);
    expect(posts.first, contains('/api/v1/doses/'));
    expect(posts[1], contains('used_at'));
    expect(net.sent.where((x) => x.startsWith('PUT')).single, contains('/api/v1/diary/'));
  });

  test('çıkışta önbellek ve kuyruk silinir', () async {
    await dio.get('/api/v1/medications/');
    net.online = false;
    await dio.post('/api/v1/doses/', data: {'course_id': 'c1'});
    await OfflineStore.clearAll();
    expect(await OfflineStore.queue(), isEmpty);
    expect(() => dio.get('/api/v1/medications/'), throwsA(isA<DioException>()));
  });

  test('internetsiz günlük: kuyruğa alınır, gönderince sinyal gelir', () async {
    net.online = false;
    await dio.put('/api/v1/diary/', data: {'entry_date': '2026-11-30', 'meds_used': <String>[]});
    final before = OfflineStore.synced.value;
    net.online = true;
    await OfflineStore.flush();
    expect(OfflineStore.synced.value, before + 1);
    expect(net.sent.where((x) => x.startsWith('PUT')).length, 1);
  });
}
