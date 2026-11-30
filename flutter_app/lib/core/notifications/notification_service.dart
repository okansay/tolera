import 'dart:io' show Platform;
import 'dart:typed_data';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../constants/api_constants.dart';
import '../network/dio_client.dart';
import '../platform/lock_screen.dart';

/// Notification setup — local-first, FCM-optional.
///
/// **Why "local-first":** Firebase Cloud Messaging requires a `google-services.json`
/// from a Firebase project, which has to be set up by the project owner. The
/// app should still nag users about their meds even before that's wired up,
/// so we schedule daily reminders directly on the device with
/// `flutter_local_notifications.zonedSchedule()`. Those alarms fire even with
/// no network and survive a reboot (see manifest receivers).
///
/// **Lifecycle:**
///   1. `init()` — runs from main(). Initialises tz database, the local
///      notifications plugin, the Android channel, and asks for OS
///      permission. Then *attempts* Firebase init; if that fails (no
///      `google-services.json`), the rest of the service still works.
///   2. After login + on med list change, call
///      [syncMedicationReminders] with the user's meds; it cancels and
///      re-schedules a daily notification per (medication × reminder time).
///   3. Foreground FCM messages (when Firebase is configured) are surfaced
///      via the same local plugin so they look identical to scheduled ones.
///
/// **What we do NOT use Firebase for:**
///   - Daily medication reminders → all local schedules.
///   - Test notification button → local one-shot.
/// Firebase is reserved for server-pushed events (ACT nudges, weekly
/// summaries, dynamic AQI alerts) which only fire when the backend has
/// real data to share.
class NotificationService {
  NotificationService._();

  static final FlutterLocalNotificationsPlugin _local =
      FlutterLocalNotificationsPlugin();

  static const _androidChannel = AndroidNotificationChannel(
    'tolera_default',
    'AiTakip bildirimleri',
    description: 'Doz, günlük kayıt ve ilaç hatırlatmaları.',
    importance: Importance.high,
    enableVibration: true,
    playSound: true,
  );

  /// True after the *local* layer is up. Doesn't require Firebase.
  static bool ready = false;

  /// True once Firebase + FCM are wired. Token registration is gated on this.
  static bool _firebaseReady = false;

  /// Last error from init / scheduling, surfaced in the Notifications
  /// screen's diagnostics card so users see *why* nothing is firing instead
  /// of staring at a silent app.
  static String? lastError;

  /// Bildirime dokunulunca açılacak rota. Uygulama çalışıyorsa
  /// [onNavigate] hemen çağrılır; soğuk açılışta [pendingRoute] tutulur ve
  /// ana ekran ilk açıldığında [consumePendingRoute] ile tüketilir.
  static void Function(String route)? onNavigate;
  static String? pendingRoute;

  static String? consumePendingRoute() {
    final r = pendingRoute;
    pendingRoute = null;
    return r;
  }

  static void _handleResponse(NotificationResponse r) {
    final payload = r.payload;
    if (payload != null && payload.startsWith('med|')) {
      final parts = payload.split('|');
      if (parts.length < 3) return;
      if (r.actionId == 'snooze') {
        // ignore: discarded_futures
        snooze(medId: parts[1], hhmm: parts[2], minutes: 10,
            style: payload.endsWith('|A') ? 'alarm' : 'sound');
        return;
      }
      final action = r.actionId == 'taken' ? '&action=taken' : '';
      _handlePayload('route:/med-alarm?med=${parts[1]}&t=${parts[2]}$action');
      return;
    }
    _handlePayload(payload);
  }

  static void _handlePayload(String? payload) {
    if (payload == null || !payload.startsWith('route:')) return;
    final route = payload.substring('route:'.length);
    if (onNavigate != null) {
      onNavigate!(route);
    } else {
      pendingRoute = route;
    }
  }

  static Future<void> init() async {
    // Web push needs a separate Service Worker setup; skip in this phase.
    if (kIsWeb) return;

    // ── Local layer (always set up, no Firebase dependency) ──────────────
    try {
      // Time zone DB so zonedSchedule fires at the user's local clock time
      // (not UTC). Without this every reminder would fire 3h early in TR.
      tzdata.initializeTimeZones();
      try {
        final localName = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(localName));
      } catch (_) {
        // If the platform call fails (rare), fall back to TR's tz —
        // better than UTC for our user base.
        tz.setLocalLocation(tz.getLocation('Europe/Istanbul'));
      }

      final initSettings = InitializationSettings(
        android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
          notificationCategories: [
            DarwinNotificationCategory('med', actions: [
              DarwinNotificationAction.plain('taken', 'Aldım ✓',
                  options: {DarwinNotificationActionOption.foreground}),
              DarwinNotificationAction.plain('snooze', '10 dk ertele'),
            ]),
          ],
        ),
      );
      await _local.initialize(
        initSettings,
        onDidReceiveNotificationResponse: _handleResponse,
        onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
      );
      try {
        final launch = await _local.getNotificationAppLaunchDetails();
        if (launch?.didNotificationLaunchApp ?? false) {
          pendingRoute = null;
          final resp = launch!.notificationResponse;
          if (resp != null) _handleResponse(resp);
        }
      } catch (_) {}

      if (Platform.isAndroid) {
        await _local
            .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin>()
            ?.createNotificationChannel(_androidChannel);
        await _createMedChannels();
      }

      await _requestPermission();
      ready = true;

      // Arm the standard recurring reminders according to the user's
      // stored preferences (defaults on). Fire-and-forget — schedule
      // failures shouldn't block app startup, they'll just surface on
      // the Notifications screen.
      // ignore: discarded_futures
      _armStandardReminders();
    } catch (e, st) {
      lastError = 'init: $e';
      if (kDebugMode) debugPrint('Local notif init failed: $e\n$st');
    }

    // ── Firebase layer (best-effort) ─────────────────────────────────────
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onMessage.listen(_onForegroundMessage);
      _firebaseReady = true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint(
          'Firebase init skipped — server-pushed notifications disabled. '
          'Run `flutterfire configure` and add google-services.json to enable. '
          '($e)',
        );
      }
    }
  }

  static Future<void> _requestPermission() async {
    if (kIsWeb) return;

    if (Platform.isIOS) {
      // iOS native flow — works whether or not Firebase is configured.
      await _local
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>()
          ?.requestPermissions(alert: true, badge: true, sound: true);
    } else if (Platform.isAndroid) {
      // Android 13+ (API 33) runtime permission. Older versions: granted
      // at install time, this no-ops.
      final status = await Permission.notification.status;
      if (!status.isGranted) {
        await Permission.notification.request();
      }
      // Kesin alarm izni açılışta İSTENMEZ (Android 14'te ayarlar sayfası
      // açar, kullanıcıyı rahatsız eder). Hatırlatmalı ilaç kaydedilirken
      // gerekirse istenir; izin yoksa hatırlatma yaklaşık saatte gelir.
    }
  }

  // ── Test notification ─────────────────────────────────────────────────
  /// Fires an immediate notification — used by the "Test bildirim" button
  /// so users (and us) can confirm the OS layer works even when there's
  /// no Firebase / no scheduled meds yet.
  static Future<bool> showTestNotification() async {
    if (!ready) return false;
    try {
      await _local.show(
        99001,
        'AiTakip çalışıyor 👋',
        'Bildirim sistemi tamam. İlaç saatlerinde benzer bir uyarı alacaksın.',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'tolera_default',
            'AiTakip bildirimleri',
            channelDescription:
                'Doz, günlük kayıt ve ilaç hatırlatmaları.',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
          ),
        ),
      );
      return true;
    } catch (e) {
      lastError = 'show: $e';
      if (kDebugMode) debugPrint('Test notif failed: $e');
      return false;
    }
  }

  // ── Diagnostics ───────────────────────────────────────────────────────
  /// Snapshot of every signal that could explain why a notification didn't
  /// fire. Rendered as a key/value list in the Notifications screen so
  /// users (and remote support) can see at a glance what's blocking.
  static Future<NotifDiagnostics> diagnose() async {
    PermissionStatus? notif;
    PermissionStatus? alarm;
    int pending = 0;
    final scheduled = <PendingReminderInfo>[];
    if (!kIsWeb) {
      try {
        notif = await Permission.notification.status;
      } catch (_) {}
      try {
        alarm = await Permission.scheduleExactAlarm.status;
      } catch (_) {}
      try {
        final list = await _local.pendingNotificationRequests();
        pending = list.length;
        // Surface the actual reminders we've scheduled so the user (and us)
        // can verify the alarm clock is set, even if it hasn't fired yet.
        for (final r in list) {
          if (r.id >= 10000 && r.id < 99000) {
            scheduled.add(PendingReminderInfo(
              id: r.id,
              title: r.title ?? '',
              body: r.body ?? '',
            ));
          }
        }
      } catch (_) {}
    }
    return NotifDiagnostics(
      ready: ready,
      firebaseReady: _firebaseReady,
      platform: kIsWeb
          ? 'web'
          : Platform.isAndroid
              ? 'android'
              : Platform.isIOS
                  ? 'ios'
                  : 'other',
      notificationPermission: notif?.toString() ?? 'unknown',
      exactAlarmPermission: alarm?.toString() ?? 'unknown',
      pendingScheduledCount: pending,
      lastError: lastError,
      pendingReminders: scheduled,
    );
  }

  /// Re-run the permission prompts. Useful when the user denied at first
  /// install and now wants notifications enabled — we send them through
  /// the dialog again, or to the system settings if it's permanently
  /// denied.
  static Future<bool> requestPermissionsInteractive() async {
    if (kIsWeb) return false;
    try {
      if (Platform.isAndroid) {
        var status = await Permission.notification.status;
        if (status.isPermanentlyDenied) {
          await openAppSettings();
          return false;
        }
        if (!status.isGranted) {
          status = await Permission.notification.request();
        }
        try {
          var alarm = await Permission.scheduleExactAlarm.status;
          if (!alarm.isGranted && !alarm.isPermanentlyDenied) {
            await Permission.scheduleExactAlarm.request();
          }
        } catch (_) {}
        return status.isGranted;
      } else if (Platform.isIOS) {
        final result = await _local
            .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin>()
            ?.requestPermissions(alert: true, badge: true, sound: true);
        return result ?? false;
      }
    } catch (e) {
      lastError = 'permission: $e';
    }
    return false;
  }

  // ── Medication reminders ──────────────────────────────────────────────
  //
  // Her ilaç için hatırlatma türü seçilebilir (FindAir benzeri):
  //   sound → sesli bildirim, alarm → tam ekran alarm (kilit ekranında da),
  //   quiet → sessiz bildirim, off → hatırlatma yok.
  // Bildirimde "Aldım" ve "10 dk ertele" butonları vardır; bildirime ya da
  // "Aldım"a dokununca uygulama alarm ekranını açar (/med-alarm).
  // Android kanal ayarları sonradan değiştirilemediği için her tür ayrı kanal.

  static const _chSound = AndroidNotificationChannel(
    'med_sound', 'İlaç hatırlatmaları',
    description: 'Sesli ilaç hatırlatmaları',
    importance: Importance.high,
  );
  // v2: telefonun alarm sesiyle çalar. Kanal sesi sonradan değiştirilemediği
  // için yeni kimlik; eski 'med_alarm' kanalı silinir.
  static const _alarmSound = UriAndroidNotificationSound('content://settings/system/alarm_alert');
  static final _alarmVibration = Int64List.fromList([0, 800, 600, 800, 600, 800]);
  static final _chAlarm = AndroidNotificationChannel(
    'med_alarm_v2', 'İlaç alarmı',
    description: 'Tam ekran, alarm sesli ilaç hatırlatmaları',
    importance: Importance.max,
    audioAttributesUsage: AudioAttributesUsage.alarm,
    sound: _alarmSound,
    playSound: true,
    enableVibration: true,
    vibrationPattern: _alarmVibration,
  );
  static const _chQuiet = AndroidNotificationChannel(
    'med_quiet', 'Sessiz ilaç hatırlatmaları',
    description: 'Ses ve titreşim olmadan',
    importance: Importance.low,
    playSound: false,
    enableVibration: false,
  );
  static const _chStock = AndroidNotificationChannel(
    'med_stock', 'İlaç bitiyor uyarıları',
    description: 'İlacın bitmesine az kaldığında',
    importance: Importance.defaultImportance,
  );

  static Future<void> _createMedChannels() async {
    final android = _local.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    for (final c in [_chSound, _chAlarm, _chQuiet, _chStock]) {
      await android?.createNotificationChannel(c);
    }
    try {
      await android?.deleteNotificationChannel('med_alarm');
    } catch (_) {}
  }

  /// Stable integer id from a (UUID, slot) pair, range [10000, 89000).
  static int _reminderId(String medId, int slotIndex) {
    final base = medId.hashCode.abs() % 7900;
    return 10000 + base * 10 + slotIndex;
  }

  static int _snoozeId(String medId) => 89100 + medId.hashCode.abs() % 800;
  static int _stockId(String medId) => 98000 + medId.hashCode.abs() % 900;

  static NotificationDetails _medDetails(String style) {
    const actions = <AndroidNotificationAction>[
      AndroidNotificationAction('taken', 'Aldım ✓', showsUserInterface: true),
      AndroidNotificationAction('snooze', '10 dk ertele', cancelNotification: true),
    ];
    final AndroidNotificationDetails android = switch (style) {
      'alarm' => AndroidNotificationDetails(
          _chAlarm.id, _chAlarm.name,
          channelDescription: _chAlarm.description,
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
          fullScreenIntent: true,
          audioAttributesUsage: AudioAttributesUsage.alarm,
          sound: _alarmSound,
          vibrationPattern: _alarmVibration,
          // FLAG_INSISTENT: kullanıcı bir şey seçene kadar ses tekrarlar
          additionalFlags: Int32List.fromList(<int>[4]),
          // Unutulursa 10 dk sonra susar (bildirim kalkar)
          timeoutAfter: 10 * 60 * 1000,
          visibility: NotificationVisibility.public,
          ongoing: true,
          autoCancel: false,
          icon: '@mipmap/ic_launcher',
          actions: actions,
        ),
      'quiet' => AndroidNotificationDetails(
          _chQuiet.id, _chQuiet.name,
          channelDescription: _chQuiet.description,
          importance: Importance.low,
          priority: Priority.low,
          playSound: false,
          enableVibration: false,
          icon: '@mipmap/ic_launcher',
          actions: actions,
        ),
      _ => AndroidNotificationDetails(
          _chSound.id, _chSound.name,
          channelDescription: _chSound.description,
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
          icon: '@mipmap/ic_launcher',
          actions: actions,
        ),
    };
    return NotificationDetails(
      android: android,
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: style != 'quiet',
        categoryIdentifier: 'med',
        interruptionLevel: style == 'quiet'
            ? InterruptionLevel.passive
            : InterruptionLevel.timeSensitive,
      ),
    );
  }

  /// Kesin alarm izni varsa tam saatinde, yoksa yaklaşık (birkaç dk sapma).
  ///
  /// [alarm]: tam ekran ilaç alarmı → `alarmClock` (AlarmManager.setAlarmClock).
  /// Saat uygulamalarının kullandığı yol; telefon derin uykudayken (Doze) bile
  /// ertelenmez, ekranı uyandırır. Diğer kipler ekran kapalıyken gecikebiliyor
  /// ya da hiç gelmiyordu.
  static Future<AndroidScheduleMode> _scheduleMode({bool alarm = false}) async {
    if (kIsWeb || !Platform.isAndroid) return AndroidScheduleMode.exactAllowWhileIdle;
    try {
      final ok = await _local
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.canScheduleExactNotifications();
      if (ok == false) return AndroidScheduleMode.inexactAllowWhileIdle;
      return alarm ? AndroidScheduleMode.alarmClock : AndroidScheduleMode.exactAllowWhileIdle;
    } catch (_) {
      return AndroidScheduleMode.inexactAllowWhileIdle;
    }
  }

  /// Hatırlatmalar tam saatinde gelsin diye "Alarmlar ve hatırlatıcılar"
  /// izni (Android 12+). Uygulama açılışında DEĞİL, yalnızca hatırlatmalı
  /// bir ilaç kaydedilirken istenir. true → zaten var / verildi.
  static Future<bool> hasExactAlarmPermission() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      return await _local
              .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin>()
              ?.canScheduleExactNotifications() ??
          true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> requestExactAlarmPermission() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _local
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestExactAlarmsPermission();
    } catch (_) {}
  }

  /// Tam ekran alarm izni (Android 14+ kullanıcı onayı ister). Yalnızca
  /// kullanıcı "Alarm" türünü seçtiğinde çağrılır.
  static Future<void> requestFullScreenPermission() async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _local
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestFullScreenIntentPermission();
    } catch (_) {}
  }

  /// med|<id>|HH:MM[|snz][|A] — sondaki |A tam ekran alarm demektir; Android
  /// tarafı (MainActivity) uygulamayı buna göre kilit ekranının üstünde açar.
  static String _medPayload(String medId, int h, int m, {bool snooze = false, bool alarm = false}) =>
      'med|$medId|${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}${snooze ? '|snz' : ''}${alarm ? '|A' : ''}';

  /// Tek bir ilaç saati için hatırlatma. `onDate` verilirse tek seferlik
  /// (aralıklı ilaç), verilmezse her gün tekrar eder.
  static Future<void> scheduleMedicationReminder({
    required String medId,
    required int slotIndex,
    required String medName,
    required String dosage,
    required int hour,
    required int minute,
    String style = 'sound',
    DateTime? onDate,
  }) async {
    if (!ready || style == 'off') return;

    final id = _reminderId(medId, slotIndex);
    final scheduled = onDate == null
        ? _nextInstanceOfTime(hour, minute)
        : tz.TZDateTime(tz.local, onDate.year, onDate.month, onDate.day, hour, minute);
    if (onDate != null && scheduled.isBefore(tz.TZDateTime.now(tz.local))) return;

    try {
      await _local.zonedSchedule(
        id,
        style == 'alarm' ? '⏰ İlaç zamanı: $medName' : 'İlaç zamanı 💊',
        dosage.isEmpty ? medName : '$medName — $dosage',
        scheduled,
        _medDetails(style),
        androidScheduleMode: await _scheduleMode(alarm: style == 'alarm'),
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: onDate == null ? DateTimeComponents.time : null,
        payload: _medPayload(medId, hour, minute, alarm: style == 'alarm'),
      );
    } catch (e) {
      lastError = 'schedule-med: $e';
      if (kDebugMode) debugPrint('Schedule reminder failed for $medName: $e');
    }
  }

  /// Erteleme: [minutes] dakika sonra aynı ilaç için tek seferlik hatırlatma.
  /// Arka plan isolate'ından da çağrılabilir (yerel saat dilimi gerekmez,
  /// UTC an kullanılır).
  static Future<void> snooze({
    required String medId,
    required String hhmm,
    required int minutes,
    String title = 'İlaç zamanı 💊',
    String body = 'Ertelenen ilaç hatırlatması',
    String style = 'sound',
  }) async {
    try {
      tzdata.initializeTimeZones();
    } catch (_) {}
    final when = tz.TZDateTime.now(tz.UTC).add(Duration(minutes: minutes));
    final p = hhmm.split(':');
    await _local.zonedSchedule(
      _snoozeId(medId),
      title,
      body,
      when,
      _medDetails(style),
      androidScheduleMode: await _scheduleMode(alarm: style == 'alarm'),
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      payload: _medPayload(medId, int.tryParse(p.first) ?? 0,
          int.tryParse(p.length > 1 ? p[1] : '0') ?? 0,
          snooze: true, alarm: style == 'alarm'),
    );
  }

  static Future<void> cancelMedNotification(String medId, String hhmm) async {
    try {
      await _local.cancel(_snoozeId(medId));
      // Tam ekran alarm "ongoing" — aldım/almadım sonrası kapat.
      final active = await _local.getActiveNotifications();
      for (final a in active) {
        if ((a.payload ?? '').startsWith('med|$medId|$hhmm') && a.id != null) {
          // Günlük tekrar eden alarmı silmemek için yalnızca ekrandakini kaldır.
          // (Eklentinin cancel'ı aynı id'li zamanlamayı da siler; ertesi günün
          // alarmı çalmıyordu.)
          if (!await LockScreen.dismiss(a.id!)) await _local.cancel(a.id!);
        }
      }
    } catch (_) {}
  }

  /// Cancel every scheduled medication reminder and re-add from `meds`.
  /// Her map: {id, name, dosage, times, style, due_dates?, low_stock?, days_left?}
  static Future<void> syncMedicationReminders(
    List<Map<String, dynamic>> meds,
  ) async {
    if (!ready) return;
    final prefs = await readPrefs();
    final pending = await _local.pendingNotificationRequests();
    for (final p in pending) {
      if (p.id >= 10000 && p.id < 89000) {
        await _local.cancel(p.id);
      }
    }
    // Stok uyarıları, hatırlatma tercihinden bağımsız
    // ignore: discarded_futures
    _notifyLowStock(meds);
    if (!prefs.meds) return;
    for (final med in meds) {
      final medId = med['id'] as String?;
      final name = med['name'] as String? ?? 'İlaç';
      final dosage = med['dosage'] as String? ?? '';
      final style = med['style'] as String? ?? 'sound';
      final times = (med['times'] as List?)?.cast<String>() ?? const [];
      if (medId == null || style == 'off') continue;
      final dueDates = (med['due_dates'] as List?)?.cast<DateTime>();
      if (dueDates != null) {
        if (times.isEmpty) continue;
        final parts = times.first.split(':');
        final h = parts.length > 1 ? int.tryParse(parts[0]) : null;
        final m = parts.length > 1 ? int.tryParse(parts[1]) : null;
        if (h == null || m == null) continue;
        for (var k = 0; k < dueDates.length && k < 9; k++) {
          await scheduleMedicationReminder(
            medId: medId, slotIndex: k, medName: name, dosage: dosage,
            hour: h, minute: m, style: style, onDate: dueDates[k],
          );
        }
        continue;
      }
      for (var i = 0; i < times.length && i < 10; i++) {
        final parts = times[i].split(':');
        if (parts.length < 2) continue;
        final h = int.tryParse(parts[0]);
        final m = int.tryParse(parts[1]);
        if (h == null || m == null) continue;
        await scheduleMedicationReminder(
          medId: medId, slotIndex: i, medName: name, dosage: dosage,
          hour: h, minute: m, style: style,
        );
      }
    }
  }

  /// İlacın bitmesine ≤3 gün (ya da kurtarıcıda birkaç kullanım) kaldığında
  /// günde en fazla bir kez uyarı.
  static Future<void> _notifyLowStock(List<Map<String, dynamic>> meds) async {
    try {
      final sp = await SharedPreferences.getInstance();
      final today = DateTime.now().toIso8601String().split('T').first;
      for (final med in meds) {
        if (med['low_stock'] != true) continue;
        final id = med['id'] as String;
        final key = 'stock_warned.$id';
        if (sp.getString(key) == today) continue;
        final name = med['name'] as String? ?? 'İlaç';
        final left = (med['days_left'] as num?)?.toDouble();
        final rem = med['remaining'] as int?;
        final body = rem == 0
            ? '$name bitti. Yeni kutuya geçtiyseniz uygulamada "Yeni kutu" deyin.'
            : left != null
                ? '$name yaklaşık ${left < 1 ? '1 günden az' : '${left.floor()} gün'} yetecek. Yenisini temin edin.'
                : '$name azaldı (${rem ?? '?'} doz kaldı). Yenisini temin edin.';
        await _local.show(
          _stockId(id),
          'İlacınız bitmek üzere',
          body,
          NotificationDetails(
            android: AndroidNotificationDetails(
              _chStock.id, _chStock.name,
              channelDescription: _chStock.description,
              icon: '@mipmap/ic_launcher',
            ),
            iOS: const DarwinNotificationDetails(presentAlert: true, presentSound: true),
          ),
          payload: 'route:/home/meds',
        );
        await sp.setString(key, today);
      }
    } catch (_) {}
  }

  /// Wipe ALL scheduled reminders. Call on logout.
  static Future<void> cancelAllReminders() async {
    try {
      await _local.cancelAll();
    } catch (_) {}
  }

  // ── Standard recurring reminders ─────────────────────────────────────
  //
  // Reserved id range [90000, 90099) — keeps them outside the per-med
  // slot space ([10000, 89000)) and the test ids (99001/99002).
  static const int _idDailyCheckin = 90001;
  static const int _idDailyAct     = 90002;
  static const int _idWeeklyAqlq   = 90003;

  /// Daily 09:00 nudge for the catch-all "today's tasks" that have no
  /// fixed time — ACT, symptom log, peak flow, etc. Idempotent: re-calling
  /// with the same time just replaces the schedule.
  static Future<void> scheduleDailyCheckin({
    int hour = 9,
    int minute = 0,
  }) async {
    await _scheduleDaily(
      id: _idDailyCheckin,
      hour: hour,
      minute: minute,
      title: 'Günlük takip 🌱',
      body: 'Bugün dozunu ve belirtilerini kaydetmeyi unutma.',
    );
  }

  static Future<void> cancelDailyCheckin() => _local.cancel(_idDailyCheckin);

  /// Evening ACT nudge — same pattern, fires at 20:00 by default
  /// (canonical "before bed" ACT slot from the spec).
  static Future<void> scheduleDailyAct({
    int hour = 20,
    int minute = 0,
  }) async {
    await _scheduleDaily(
      id: _idDailyAct,
      hour: hour,
      minute: minute,
      title: 'Günlük kaydı ✨',
      body: 'Bugünkü belirti ve ilaç günlüğünü 1 dakikada doldur.',
    );
  }

  static Future<void> cancelDailyAct() => _local.cancel(_idDailyAct);

  /// Weekly AQLQ (yaşam kalitesi) reminder — defaults to Sunday 10:00.
  /// flutter_local_notifications repeats by day-of-week + time when we set
  /// `matchDateTimeComponents: dayOfWeekAndTime`.
  static Future<void> scheduleWeeklyAqlq({
    int weekday = DateTime.sunday,
    int hour = 10,
    int minute = 0,
  }) async {
    if (!ready) return;
    final fire = _nextInstanceOfWeekday(weekday, hour, minute);
    try {
      await _local.zonedSchedule(
        _idWeeklyAqlq,
        'Haftalık değerlendirme 🌿',
        'Tedavine ait kısa ölçekleri doldurma zamanı.',
        fire,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'tolera_default',
            'AiTakip bildirimleri',
            channelDescription:
                'Doz, günlük kayıt ve ilaç hatırlatmaları.',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
            category: AndroidNotificationCategory.reminder,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
            interruptionLevel: InterruptionLevel.timeSensitive,
          ),
        ),
        androidScheduleMode: await _scheduleMode(),
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        payload: 'route:/questionnaires',
      );
    } catch (e) {
      lastError = 'schedule-weekly-aqlq: $e';
    }
  }

  static Future<void> cancelWeeklyAqlq() => _local.cancel(_idWeeklyAqlq);

  // SharedPreferences keys for each toggle. Defaulting to true means a
  // fresh install gets the standard reminders without the user having to
  // discover the settings screen.
  static const _prefDailyCheckin = 'notif.daily_checkin';
  static const _prefDailyAct     = 'notif.daily_act';
  static const _prefWeeklyAqlq   = 'notif.weekly_aqlq';
  static const _prefMeds         = 'notif.meds';
  static const _prefExercise     = 'notif.exercise';
  static const _prefExerciseTime = 'notif.exercise_time';

  /// Read all preference toggles in one shot. Defaults are `true` for
  /// every reminder so the app behaves out of the box.
  static Future<NotifPrefs> readPrefs() async {
    final p = await SharedPreferences.getInstance();
    return NotifPrefs(
      meds:        p.getBool(_prefMeds) ?? true,
      dailyCheckin:p.getBool(_prefDailyCheckin) ?? true,
      dailyAct:    p.getBool(_prefDailyAct) ?? true,
      weeklyAqlq:  p.getBool(_prefWeeklyAqlq) ?? true,
      exercise:    p.getBool(_prefExercise) ?? true,
      exerciseTime: p.getString(_prefExerciseTime) ?? defaultExerciseTime,
    );
  }

  /// Persist a single toggle and immediately apply it (schedule or
  /// cancel the corresponding reminder). Returns the resulting prefs so
  /// callers can update their UI in one round-trip.
  static Future<NotifPrefs> setPref(NotifPrefKey key, bool value) async {
    final p = await SharedPreferences.getInstance();
    switch (key) {
      case NotifPrefKey.meds:
        await p.setBool(_prefMeds, value);
        if (!value) await cancelAllMedicationReminders();
        break;
      case NotifPrefKey.dailyCheckin:
        await p.setBool(_prefDailyCheckin, value);
        value ? await scheduleDailyCheckin() : await cancelDailyCheckin();
        break;
      case NotifPrefKey.dailyAct:
        await p.setBool(_prefDailyAct, value);
        value ? await scheduleDailyAct() : await cancelDailyAct();
        break;
      case NotifPrefKey.weeklyAqlq:
        await p.setBool(_prefWeeklyAqlq, value);
        await cancelWeeklyAqlq();
        if (!value) await cancelQuestionnaireReminders();
        break;
      case NotifPrefKey.exercise:
        await p.setBool(_prefExercise, value);
        await rescheduleExerciseReminders();
        break;
    }
    return readPrefs();
  }

  /// Cancel just the per-medication slots without touching standard
  /// recurring reminders. Used when the user disables med reminders
  /// from the settings screen.
  static Future<void> cancelAllMedicationReminders() async {
    try {
      final pending = await _local.pendingNotificationRequests();
      for (final r in pending) {
        if (r.id >= 10000 && r.id < 89000) await _local.cancel(r.id);
      }
    } catch (_) {}
  }

  /// Read prefs and schedule whatever is enabled. Called from `init()`
  /// and from the Notifications screen after a toggle change.
  static Future<void> _armStandardReminders() async {
    final prefs = await readPrefs();
    if (prefs.dailyCheckin) {
      await scheduleDailyCheckin();
    } else {
      await cancelDailyCheckin();
    }
    if (prefs.dailyAct) {
      await scheduleDailyAct();
    } else {
      await cancelDailyAct();
    }
    // Eski sabit haftalık hatırlatma kaldırıldı; ölçek hatırlatmaları sunucudaki
    // takvime göre syncQuestionnaireReminders() ile kurulur.
    await cancelWeeklyAqlq();
    if (!prefs.weeklyAqlq) await cancelQuestionnaireReminders();
    await rescheduleExerciseReminders();
  }

  // ── Ölçek takvimi hatırlatmaları ─────────────────────────────────────
  // Kimlik aralığı [90200, 90230): 90200 = sırası gelmiş ölçekler için toplu
  // hatırlatma, 90201+ = ileri tarihli her ölçek için tek seferlik bildirim.
  static const int _idQBase = 90200;
  static const int _qMax = 25;
  static const int questionnaireHour = 10;

  static Future<void> cancelQuestionnaireReminders() async {
    for (var i = 0; i <= _qMax; i++) {
      try {
        await _local.cancel(_idQBase + i);
      } catch (_) {}
    }
  }

  /// [due]: sırası gelmiş/gecikmiş ölçek kısa adları; [upcoming]: (kısa ad, tarih).
  static Future<void> syncQuestionnaireReminders({
    required List<String> due,
    required List<(String, DateTime)> upcoming,
  }) async {
    if (!ready || kIsWeb) return;
    final prefs = await readPrefs();
    await cancelQuestionnaireReminders();
    if (!prefs.weeklyAqlq) return;
    final now = tz.TZDateTime.now(tz.local);
    if (due.isNotEmpty) {
      // Bugün 10:00 ya da 19:00 geçmediyse o saat, aksi halde yarın 10:00
      var at = tz.TZDateTime(tz.local, now.year, now.month, now.day, questionnaireHour);
      if (!at.isAfter(now)) at = tz.TZDateTime(tz.local, now.year, now.month, now.day, 19);
      if (!at.isAfter(now)) at = at.add(const Duration(days: 1)).subtract(const Duration(hours: 9));
      await _scheduleOnce(
        _idQBase, at, 'Ölçek zamanı 📝',
        due.length == 1
            ? '${due.first} ölçeğini doldurma zamanı geldi.'
            : '${due.take(3).join(', ')}${due.length > 3 ? ' ve diğerleri' : ''} doldurma zamanı geldi.',
      );
    }
    var i = 1;
    final sorted = [...upcoming]..sort((a, b) => a.$2.compareTo(b.$2));
    for (final (name, d) in sorted) {
      if (i > _qMax) break;
      final at = tz.TZDateTime(tz.local, d.year, d.month, d.day, questionnaireHour);
      if (!at.isAfter(now)) continue;
      await _scheduleOnce(_idQBase + i, at, 'Ölçek zamanı 📝', '$name ölçeğini doldurma zamanı geldi.');
      i++;
    }
  }

  // ── Tedavi hatırlatmaları: SCIT/VIT randevusu, otoenjektör SKT ───────
  // Kimlik aralığı [90300, 90340)
  static const int _idCourseBase = 90300;

  /// [injections]: (tedavi adı, sonraki enjeksiyon tarihi); [aaiExpiry]: otoenjektör SKT listesi.
  static Future<void> syncCourseReminders({
    required List<(String, DateTime)> injections,
    required List<DateTime> aaiExpiry,
  }) async {
    if (!ready || kIsWeb) return;
    for (var i = 0; i < 40; i++) {
      try {
        await _local.cancel(_idCourseBase + i);
      } catch (_) {}
    }
    final prefs = await readPrefs();
    if (!prefs.dailyCheckin) return;
    final now = tz.TZDateTime.now(tz.local);
    var id = _idCourseBase;
    for (final (name, d) in injections.take(8)) {
      final dayBefore = tz.TZDateTime(tz.local, d.year, d.month, d.day, 19).subtract(const Duration(days: 1));
      final sameDay = tz.TZDateTime(tz.local, d.year, d.month, d.day, 9);
      if (dayBefore.isAfter(now)) {
        await _scheduleOnce(id++, dayBefore, 'Yarın immünoterapi enjeksiyonu 💉',
            '$name — randevunu kontrol et. Ateşin, enfeksiyonun ya da astım kötüleşmen varsa önce hekimine haber ver.');
      }
      if (sameDay.isAfter(now)) {
        await _scheduleOnce(id++, sameDay, 'Bugün enjeksiyon günü 💉',
            '$name — enjeksiyon sonrası 30 dakika klinikte beklemeyi unutma.');
      }
    }
    for (final d in aaiExpiry.take(4)) {
      final warn = tz.TZDateTime(tz.local, d.year, d.month, d.day, 10).subtract(const Duration(days: 30));
      if (warn.isAfter(now)) {
        await _scheduleOnce(id++, warn, 'Otoenjektör son kullanma tarihi yaklaşıyor',
            'Adrenalin otoenjektörünün SKT\'sine 30 gün kaldı; yenisini temin et.');
      }
    }
  }

  static Future<void> _scheduleOnce(int id, tz.TZDateTime at, String title, String body) async {
    try {
      await _local.zonedSchedule(
        id, title, body, at,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'tolera_default', 'AiTakip bildirimleri',
            channelDescription: 'Doz, günlük kayıt ve ilaç hatırlatmaları.',
            importance: Importance.high, priority: Priority.high,
            icon: '@mipmap/ic_launcher', category: AndroidNotificationCategory.reminder,
          ),
          iOS: DarwinNotificationDetails(presentAlert: true, presentBadge: true, presentSound: true),
        ),
        androidScheduleMode: await _scheduleMode(),
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        payload: 'route:/questionnaires',
      );
    } catch (e) {
      lastError = 'schedule-q-$id: $e';
    }
  }

  // ── Günlük egzersiz programı hatırlatması ────────────────────────────
  //
  // Neden tekrarlayan tek alarm değil de 14 tek seferlik alarm?
  // Program bugün bittiyse BUGÜNKÜ hatırlatma gitmemeli; günlük tekrarlayan
  // bir alarmda "sadece bugünü atla" yapılamıyor (iOS'ta hiç, Android'de
  // güvenilir değil). Bu yüzden önümüzdeki 14 günün her biri için ayrı
  // alarm kuruyoruz ve her uygulama açılışında / program bitiminde
  // yeniden kuruyoruz. 14 gün açılmayan uygulamada hatırlatma susar —
  // iOS'un 64 bekleyen bildirim sınırı içinde kalmak için bilinçli tercih.
  static const int _idExerciseBase = 90100; // 90100–90113
  static const int _exerciseDays = 14;
  static const String defaultExerciseTime = '09:00';

  // "exercise" adı geriye dönük uyumluluk için korunur; AiTakip'te dil altı
  // (SLIT) günlük doz hatırlatmasıdır.
  static const _exerciseMessages = <(String, String)>[
    ('Dil altı doz zamanı 💧', 'Bugünkü immünoterapi dozunu alıp uygulamada işaretle.'),
    ('İmmünoterapi hatırlatması', 'Düzenli doz, tedavinin başarısının anahtarı. Bugünkü dozunu unutma.'),
  ];

  static String _todayKey() {
    final n = DateTime.now();
    return 'slit.done.${n.year}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
  }

  /// Bugünkü SLIT dozu işaretlendi → bugünün hatırlatması iptal edilir.
  static Future<void> markSlitDoneToday() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_todayKey(), true);
    await rescheduleExerciseReminders(todayComplete: true);
  }

  static Future<void> setExerciseTime(int hour, int minute) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(
      _prefExerciseTime,
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}',
    );
    await rescheduleExerciseReminders();
  }

  static Future<void> cancelExerciseReminders() async {
    for (var i = 0; i < _exerciseDays; i++) {
      try {
        await _local.cancel(_idExerciseBase + i);
      } catch (_) {}
    }
  }

  /// Önümüzdeki 14 günün egzersiz hatırlatmalarını yeniden kurar.
  /// [todayComplete] verilmezse bugünkü yerel ilerlemeden okunur.
  static Future<void> rescheduleExerciseReminders({bool? todayComplete}) async {
    if (!ready) return;
    await cancelExerciseReminders();
    final prefs = await readPrefs();
    if (!prefs.exercise) return;

    final parts = prefs.exerciseTime.split(':');
    final hour = int.tryParse(parts.first) ?? 18;
    final minute = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
    final done = todayComplete ??
        ((await SharedPreferences.getInstance()).getBool(_todayKey()) ?? false);

    final now = tz.TZDateTime.now(tz.local);
    var slot = 0;
    for (var day = 0; day < _exerciseDays + 1 && slot < _exerciseDays; day++) {
      final fire = tz.TZDateTime(
        tz.local, now.year, now.month, now.day + day, hour, minute,
      );
      if (!fire.isAfter(now)) continue;
      if (day == 0 && done) continue;
      final (title, body) =
          _exerciseMessages[(fire.day + fire.month) % _exerciseMessages.length];
      try {
        await _local.zonedSchedule(
          _idExerciseBase + slot,
          title,
          body,
          fire,
          const NotificationDetails(
            android: AndroidNotificationDetails(
              'tolera_default',
              'AiTakip bildirimleri',
              channelDescription:
                  'Doz, günlük kayıt ve ilaç hatırlatmaları.',
              importance: Importance.high,
              priority: Priority.high,
              icon: '@mipmap/ic_launcher',
              category: AndroidNotificationCategory.reminder,
            ),
            iOS: DarwinNotificationDetails(
              presentAlert: true,
              presentBadge: true,
              presentSound: true,
            ),
          ),
          androidScheduleMode: await _scheduleMode(),
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          payload: 'route:/dose',
        );
      } catch (e) {
        lastError = 'schedule-exercise: $e';
      }
      slot++;
    }
  }

  /// Internal helper for daily-recurring alarms — single place to keep
  /// the channel + sound + scheduling flags consistent across reminders.
  static Future<void> _scheduleDaily({
    required int id,
    required int hour,
    required int minute,
    required String title,
    required String body,
  }) async {
    if (!ready) return;
    final fire = _nextInstanceOfTime(hour, minute);
    try {
      await _local.zonedSchedule(
        id,
        title,
        body,
        fire,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'tolera_default',
            'AiTakip bildirimleri',
            channelDescription:
                'Doz, günlük kayıt ve ilaç hatırlatmaları.',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
            category: AndroidNotificationCategory.reminder,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
            interruptionLevel: InterruptionLevel.timeSensitive,
          ),
        ),
        androidScheduleMode: await _scheduleMode(),
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (e) {
      lastError = 'schedule-daily-$id: $e';
    }
  }

  /// Next [tz.TZDateTime] for a given weekday + clock time. Advances by
  /// days until weekday matches and we're past "now".
  static tz.TZDateTime _nextInstanceOfWeekday(
    int weekday,
    int hour,
    int minute,
  ) {
    var scheduled = _nextInstanceOfTime(hour, minute);
    while (scheduled.weekday != weekday) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  /// Schedule a one-shot test alarm `seconds` from now. Used by the debug
  /// "X saniye sonra hatırlat" button to verify zonedSchedule works without
  /// waiting hours for the next med-time. Returns false if scheduling
  /// itself failed (which is the diagnostic signal the user needs).
  static Future<bool> scheduleDelayedTest({int seconds = 10}) async {
    if (!ready) return false;
    final fire = tz.TZDateTime.now(tz.local).add(Duration(seconds: seconds));
    try {
      await _local.zonedSchedule(
        99002,
        'Zamanlanmış test 🔔',
        '$seconds saniye sonraydı — alarm motoru çalışıyor.',
        fire,
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'tolera_default',
            'AiTakip bildirimleri',
            channelDescription:
                'Doz, günlük kayıt ve ilaç hatırlatmaları.',
            importance: Importance.high,
            priority: Priority.high,
            icon: '@mipmap/ic_launcher',
            category: AndroidNotificationCategory.reminder,
          ),
          iOS: DarwinNotificationDetails(
            presentAlert: true,
            presentBadge: true,
            presentSound: true,
            interruptionLevel: InterruptionLevel.timeSensitive,
          ),
        ),
        androidScheduleMode: await _scheduleMode(),
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
      );
      return true;
    } catch (e) {
      lastError = 'schedule-test: $e';
      if (kDebugMode) debugPrint('Delayed test failed: $e');
      return false;
    }
  }

  /// Returns the next [tz.TZDateTime] for the given local clock time. If
  /// the time has already passed today, advances to the same time tomorrow.
  static tz.TZDateTime _nextInstanceOfTime(int hour, int minute) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!scheduled.isAfter(now)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  // ── FCM (server-pushed) ───────────────────────────────────────────────
  /// Call after login. Pushes the FCM token to the backend so the user's
  /// medication reminders / ACT nudges get delivered to this device.
  /// No-ops cleanly when Firebase isn't configured.
  static Future<void> registerToken() async {
    if (!_firebaseReady || kIsWeb) return;

    String? token;
    try {
      token = await FirebaseMessaging.instance.getToken();
    } catch (e) {
      if (kDebugMode) debugPrint('FCM getToken failed: $e');
      return;
    }
    if (token == null) return;

    final platform = Platform.isIOS ? 'ios' : 'android';
    try {
      await DioClient.instance.post(
        ApiConstants.pushToken,
        data: {'token': token, 'platform': platform},
      );
    } catch (e) {
      if (kDebugMode) debugPrint('Token registration failed: $e');
    }

    FirebaseMessaging.instance.onTokenRefresh.listen((newToken) async {
      try {
        await DioClient.instance.post(
          ApiConstants.pushToken,
          data: {'token': newToken, 'platform': platform},
        );
      } catch (_) {}
    });
  }

  /// Call before logout so the backend stops targeting this device.
  static Future<void> unregisterToken() async {
    if (!_firebaseReady || kIsWeb) return;
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null) return;
      await DioClient.instance.delete(
        ApiConstants.pushToken,
        data: {'token': token},
      );
    } catch (_) {}
  }

  static Future<void> _onForegroundMessage(RemoteMessage message) async {
    final notif = message.notification;
    if (notif == null) return;
    await _local.show(
      notif.hashCode,
      notif.title,
      notif.body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'tolera_default',
          'AiTakip bildirimleri',
          channelDescription:
              'Doz, günlük kayıt ve ilaç hatırlatmaları.',
          importance: Importance.high,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      ),
      payload: message.data.isNotEmpty ? message.data.toString() : null,
    );
  }
}

/// Snapshot returned by [NotificationService.diagnose]. Plain data —
/// rendered as a list of rows on the Notifications screen so users can see
/// exactly what's blocking notifications.
class NotifDiagnostics {
  const NotifDiagnostics({
    required this.ready,
    required this.firebaseReady,
    required this.platform,
    required this.notificationPermission,
    required this.exactAlarmPermission,
    required this.pendingScheduledCount,
    required this.lastError,
    this.pendingReminders = const [],
  });

  final bool ready;
  final bool firebaseReady;
  final String platform;
  final String notificationPermission;
  final String exactAlarmPermission;
  final int pendingScheduledCount;
  final String? lastError;
  final List<PendingReminderInfo> pendingReminders;
}

/// One row in the "scheduled reminders" debug list shown on the
/// Notifications screen. Title + body lets the user confirm the alarm is
/// armed for the right medication.
class PendingReminderInfo {
  const PendingReminderInfo({
    required this.id,
    required this.title,
    required this.body,
  });
  final int id;
  final String title;
  final String body;
}

/// Persisted user preferences for which standard reminders are on. Mirrors
/// the four switches on the Notifications screen.
class NotifPrefs {
  const NotifPrefs({
    required this.meds,
    required this.dailyCheckin,
    required this.dailyAct,
    required this.weeklyAqlq,
    required this.exercise,
    required this.exerciseTime,
  });
  final bool meds;
  final bool dailyCheckin;
  final bool dailyAct;
  final bool weeklyAqlq;

  /// Günlük egzersiz programı hatırlatması açık mı + saati ("HH:MM").
  final bool exercise;
  final String exerciseTime;
}

/// Identifier for [NotificationService.setPref]. Kept as an enum (not
/// stringly typed) so the switch in setPref is exhaustively checked.
enum NotifPrefKey { meds, dailyCheckin, dailyAct, weeklyAqlq, exercise }

/// Bildirim butonu uygulama kapalıyken basıldığında (ayrı isolate).
/// Yalnızca "ertele" burada işlenir; "Aldım" uygulamayı açar.
@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse r) {
  final payload = r.payload;
  if (r.actionId != 'snooze' || payload == null || !payload.startsWith('med|')) return;
  final parts = payload.split('|');
  if (parts.length < 3) return;
  // ignore: discarded_futures
  NotificationService.snooze(medId: parts[1], hhmm: parts[2], minutes: 10,
      style: payload.endsWith('|A') ? 'alarm' : 'sound');
}
