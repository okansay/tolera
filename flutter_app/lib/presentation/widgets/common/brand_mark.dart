import 'package:flutter/material.dart';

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
    // AİT + Takip ortak "T" harfini paylaşır: bir tık büyük ve kehribar renkte
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: 'Ai', style: base.copyWith(color: deep)),
        TextSpan(text: 'T', style: base.copyWith(color: amber, fontSize: size * 1.18, letterSpacing: 0)),
        TextSpan(text: 'akip', style: base.copyWith(color: deep)),
      ]),
    );
  }
}
