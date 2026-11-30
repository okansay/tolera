import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// AiTakip marka işareti — uygulama ikonuyla aynı kalkan görseli.
///
/// Açılış, karşılama ve ana ekranda kullanılır; launcher ikonuyla birebir
/// aynı görünmesi için ikon setinden üretilen raster kullanılır
/// (assets/icons/brand_mark.png, 384×384).
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 88, this.glow = true}) : bare = false;

  /// Zeminsiz, yalnızca kalkan figürü — küçük boyutlarda (ana ekran
  /// başlığı) kare zemin figürü küçülttüğü için bu kullanılır.
  const BrandMark.bare({super.key, this.size = 44})
      : glow = false,
        bare = true;

  static const asset = 'assets/icons/brand_mark.png';
  static const bareAsset = 'assets/icons/brand_glyph.png';

  final double size;
  final bool glow;
  final bool bare;

  @override
  Widget build(BuildContext context) {
    if (bare) {
      return Image.asset(bareAsset, width: size, height: size, filterQuality: FilterQuality.medium);
    }
    final radius = BorderRadius.circular(size * 0.24);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: glow
            ? const [
                BoxShadow(
                  color: Color(0x330F766E),
                  blurRadius: 28,
                  offset: Offset(0, 14),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Image.asset(
          asset,
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}


/// "AiTakip" yazısı — ikonun turkuaz paletiyle uyumlu.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key, this.size = 20});

  static const deep = Color(0xFF0F766E);
  static const aqua = Color(0xFF14B8A6);
  /// Logodaki arı/çiçek kehribarı (açık zeminde okunur koyu tonu)
  static const amber = Color(0xFFE39B0B);

  static const tAsset = 'assets/icons/t_ornate.svg';

  final double size;

  @override
  Widget build(BuildContext context) {
    final base = TextStyle(
      fontFamily: 'PlusJakartaSans',
      fontSize: size,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.03 * size,
      height: 1.0,
    );
    // AİT + Takip ortak "T" harfini paylaşır: kıvrık uçlu, kehribar renkli süslü T
    final tH = size * 1.42;
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text('Ai', style: base.copyWith(color: deep)),
        Padding(
          padding: EdgeInsets.only(left: size * 0.02, right: size * 0.01, bottom: size * 0.04),
          // Üst çizgi "a"nın üzerine taşabilsin diye yerleşim genişliği daraltılır
          child: SizedBox(
            width: tH * 120 / 130 * 0.84,
            height: tH,
            child: OverflowBox(
              alignment: Alignment.centerLeft,
              maxWidth: tH * 120 / 130,
              child: SvgPicture.asset(tAsset, height: tH, width: tH * 120 / 130),
            ),
          ),
        ),
        Text('akip', style: base.copyWith(color: deep)),
      ],
    );
  }
}
