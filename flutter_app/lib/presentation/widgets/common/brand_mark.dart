import 'package:flutter/material.dart';

/// Tolera marka işareti — uygulama ikonuyla aynı kalkan görseli.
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


/// "Tolera" yazısı — ikonun turkuaz paletiyle uyumlu.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key, this.size = 20});

  static const deep = Color(0xFF0F766E);
  static const aqua = Color(0xFF14B8A6);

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
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: 'Tole', style: base.copyWith(color: deep)),
        TextSpan(text: 'ra', style: base.copyWith(color: aqua)),
      ]),
    );
  }
}
