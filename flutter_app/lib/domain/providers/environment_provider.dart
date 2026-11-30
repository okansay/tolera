import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/dio_client.dart';
import '../models/environment.dart';

/// Konum anahtarı: profildeki il kodu + ilçe. İkisi de null ise backend
/// profildeki konumu kullanır (yoksa İstanbul'a düşer ve
/// `locationResolved=false` döner).
typedef EnvLocation = ({int? provinceCode, String? district});

final environmentProvider = FutureProvider.autoDispose
    .family<EnvironmentSummary?, EnvLocation>((ref, loc) async {
  try {
    final r = await DioClient.instance.get(
      ApiConstants.envSummary,
      queryParameters: {
        if (loc.provinceCode != null) 'province_code': loc.provinceCode,
        if (loc.provinceCode != null && loc.district != null) 'district': loc.district,
      },
    );
    return EnvironmentSummary.fromJson(r.data as Map<String, dynamic>);
  } catch (_) {
    return null;
  }
});
