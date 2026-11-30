import 'package:flutter_test/flutter_test.dart';
import 'package:nefestal/domain/models/med_catalog.dart';
import 'package:nefestal/domain/models/medication.dart';

Medication _m(String freq, DateTime? start) => Medication(
      id: '1', name: 'X', type: 'biologic', frequency: freq, startDate: start);

void main() {
  test('katalog araması: marka, etken madde, Türkçe karakter', () {
    expect(searchCatalog('vent').map((d) => d.name), contains('Ventolin İnhaler'));
    expect(searchCatalog('symb').first.name, 'Symbicort Turbuhaler');
    expect(searchCatalog('salbutamol').length, greaterThanOrEqualTo(3));
    expect(searchCatalog('NOTTA').first.generic, 'montelukast');
    expect(searchCatalog('flutikazon').isNotEmpty, isTrue);
    expect(searchCatalog('v'), isEmpty);
  });

  test('grup çıkarımı ve eski anahtarlar', () {
    expect(inferGroup(deviceKey: 'pmdi', frequency: 'as_needed'), MedGroup.reliever);
    expect(inferGroup(deviceKey: 'injection', frequency: 'every_4_weeks'), MedGroup.biologic);
    expect(inferGroup(deviceKey: 'diskus', frequency: 'twice_daily'), MedGroup.controller);
    expect(groupFromApi('preventer'), MedGroup.controller);
    expect(normalizeDeviceKey('MDI'), 'pmdi');
    expect(deviceSummary('MDI', 'mask'), 'Basınçlı sprey · maskeli hazne');
    expect(deviceSummary('diskus', 'mask'), 'Diskus');
    expect(frequencyLabel('monthly'), 'Ayda 1');
  });

  test('doz metni', () {
    expect(composeDose(2, 'puf', ''), '2 puf');
    expect(composeDose(1, 'inhalasyon', '50/250'), '1 inhalasyon · 50/250');
    final p = parseDose('2 puf · 125 mcg');
    expect(p.count, 2);
    expect(p.strength, '125 mcg');
    expect(parseDose('2 puf').strength, '');
  });

  test('aralıklı ilaç günleri', () {
    final start = DateTime(2026, 10, 1);
    final m = _m('every_2_weeks', start);
    expect(isDueOn(m, DateTime(2026, 10, 1, 9)), isTrue);
    expect(isDueOn(m, DateTime(2026, 10, 8)), isFalse);
    expect(isDueOn(m, DateTime(2026, 10, 15)), isTrue);
    expect(isDueOn(m, DateTime(2026, 9, 17)), isFalse); // başlangıçtan önce
    expect(isDueOn(_m('twice_daily', null), DateTime(2026, 10, 8)), isTrue);
    final next = nextDueDates(m, DateTime(2026, 10, 14), count: 3);
    expect(next, [DateTime(2026, 10, 15), DateTime(2026, 10, 29), DateTime(2026, 11, 12)]);
  });
}
