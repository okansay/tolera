import 'package:flutter/material.dart';

/// NefesAl marka işareti — uygulama ikonuyla aynı "gülen akciğer" görseli.
///
/// Açılış, karşılama ve ana ekranda kullanılır; launcher ikonuyla birebir
/// aynı görünmesi için ikon setinden üretilen raster kullanılır
/// (assets/icons/brand_mark.png, 384×384).
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 88, this.glow = true}) : bare = false;

  /// Zeminsiz, yalnızca akciğer figürü — küçük boyutlarda (ana ekran
  /// başlığı) kare zemin figürü küçülttüğü için bu kullanılır.
  const BrandMark.bare({super.key, this.size = 44})
      : glow = false,
        bare = true;

  static const asset = 'assets/icons/brand_mark.png';
  static const bareAsset = 'assets/icons/brand_lungs.png';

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
                  color: Color(0x3326A6C4),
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


/// "NefesAl" yazısı — ikonun nane/turkuaz paletiyle uyumlu.
/// "Nefes" koyu deniz yeşili, "Al" turkuaz; eğik değil, yuvarlak ve dolgun.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key, this.size = 20});

  static const deep = Color(0xFF0F6E78);
  static const aqua = Color(0xFF22AFC0);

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
        TextSpan(text: 'Nefes', style: base.copyWith(color: deep)),
        TextSpan(text: 'Al', style: base.copyWith(color: aqua)),
      ]),
    );
  }
}
