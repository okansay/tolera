"""Tolera sevimli logo: kedi (aeroalerjen), kulakta polen çiçeği, yanında arı (venom).
Renkler uygulama paletinden: nane/turkuaz zemin, koyu turkuaz çizgiler, kehribar sarısı, şeftali."""
import math
import os
import subprocess

OUT = "/home/claude/tolera/flutter_app/assets/icons"
WEB = "/home/claude/tolera/flutter_app/web"
ADMIN = "/home/claude/tolera/admin_panel"
TMP = "/tmp/brand"
os.makedirs(TMP, exist_ok=True)

INK = "#0D4F4A"        # koyu turkuaz (göz, ağız, arı çizgisi)
STRIPE = "#0F5E57"
CREAM = "#FFF8EE"
PINK = "#F6AE9F"
CHEEK = "#F7A493"
AMBER = "#F5B83D"
AMBER_L = "#FFD36E"
BEE = "#F8C74B"
BG1, BG2 = "#D3F5EE", "#93E0D2"


def flower(cx, cy, r):
    petals = "".join(
        f'<circle cx="{cx + r * 1.05 * math.cos(a):.1f}" cy="{cy + r * 1.05 * math.sin(a):.1f}" r="{r * 0.62:.1f}"/>'
        for a in (i * math.pi / 4 for i in range(8))
    )
    return (f'<g fill="{AMBER}">{petals}<circle cx="{cx}" cy="{cy}" r="{r * 1.15:.1f}"/></g>'
            f'<circle cx="{cx}" cy="{cy}" r="{r * 0.45:.1f}" fill="{AMBER_L}"/>')


def art():
    """1024x1024 koordinatlarda figür (zeminsiz)."""
    return f'''
  <defs>
    <clipPath id="beeBody"><circle cx="770" cy="790" r="160"/></clipPath>
    <filter id="soft" x="-20%" y="-20%" width="140%" height="140%">
      <feDropShadow dx="0" dy="10" stdDeviation="14" flood-color="#0D4F4A" flood-opacity="0.16"/>
    </filter>
  </defs>
  <!-- kedi başı -->
  <g filter="url(#soft)">
    <g fill="{CREAM}" stroke="{CREAM}" stroke-width="70" stroke-linejoin="round">
      <path d="M188,470 Q150,260 232,142 Q345,190 452,300 Z"/>
      <path d="M772,470 Q810,260 728,142 Q615,190 508,300 Z"/>
    </g>
    <ellipse cx="480" cy="585" rx="365" ry="318" fill="{CREAM}"/>
  </g>
  <g fill="{PINK}" stroke="{PINK}" stroke-width="26" stroke-linejoin="round">
    <path d="M238,392 Q222,272 258,206 Q322,240 378,302 Z"/>
    <path d="M722,392 Q738,272 702,206 Q638,240 582,302 Z"/>
  </g>
  {flower(790, 252, 56)}
  <!-- yüz -->
  <ellipse cx="236" cy="690" rx="72" ry="48" fill="{CHEEK}" opacity="0.9"/>
  <ellipse cx="724" cy="690" rx="72" ry="48" fill="{CHEEK}" opacity="0.9"/>
  <ellipse cx="342" cy="575" rx="62" ry="78" fill="{INK}"/>
  <ellipse cx="618" cy="575" rx="62" ry="78" fill="{INK}"/>
  <circle cx="320" cy="540" r="21" fill="#fff"/><circle cx="596" cy="540" r="21" fill="#fff"/>
  <circle cx="360" cy="606" r="9" fill="#fff" opacity="0.85"/><circle cx="636" cy="606" r="9" fill="#fff" opacity="0.85"/>
  <path d="M448,640 Q480,628 512,640 Q503,664 480,682 Q457,664 448,640 Z" fill="{INK}" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>
  <path d="M414,702 Q446,748 480,704 Q514,748 546,702" fill="none" stroke="{INK}" stroke-width="20" stroke-linecap="round" stroke-linejoin="round"/>
  <!-- arı -->
  <g filter="url(#soft)">
    <ellipse cx="868" cy="640" rx="66" ry="92" transform="rotate(28 868 640)" fill="#FFFFFF" opacity="0.92"/>
    <ellipse cx="930" cy="720" rx="62" ry="80" transform="rotate(62 930 720)" fill="#FFFFFF" opacity="0.92"/>
    <circle cx="770" cy="790" r="160" fill="{BEE}"/>
  </g>
  <g clip-path="url(#beeBody)" fill="{STRIPE}">
    <rect x="560" y="842" width="440" height="44" transform="rotate(-14 770 790)"/>
    <rect x="560" y="918" width="440" height="44" transform="rotate(-14 770 790)"/>
  </g>
  <g fill="none" stroke="{INK}" stroke-width="13" stroke-linecap="round">
    <path d="M735,640 Q722,600 700,585"/>
    <path d="M800,636 Q812,598 836,586"/>
  </g>
  <circle cx="696" cy="582" r="17" fill="{INK}"/><circle cx="840" cy="583" r="17" fill="{INK}"/>
  <circle cx="726" cy="745" r="21" fill="{INK}"/><circle cx="812" cy="742" r="21" fill="{INK}"/>
  <circle cx="719" cy="737" r="7" fill="#fff"/><circle cx="805" cy="734" r="7" fill="#fff"/>
  <ellipse cx="698" cy="784" rx="20" ry="13" fill="{CHEEK}"/><ellipse cx="842" cy="780" rx="20" ry="13" fill="{CHEEK}"/>
  <path d="M752,780 Q770,800 788,779" fill="none" stroke="{INK}" stroke-width="9" stroke-linecap="round"/>
'''


def bg_square(rounded=False):
    r = 'rx="230"' if rounded else ""
    return (f'<defs><linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">'
            f'<stop offset="0" stop-color="{BG1}"/><stop offset="1" stop-color="{BG2}"/></linearGradient></defs>'
            f'<rect width="1024" height="1024" {r} fill="url(#bg)"/>')


def bg_circle():
    return (f'<defs><linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">'
            f'<stop offset="0" stop-color="{BG1}"/><stop offset="1" stop-color="{BG2}"/></linearGradient></defs>'
            f'<circle cx="512" cy="512" r="512" fill="url(#bg)"/>')


def svg(body):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1024 1024" width="1024" height="1024">{body}</svg>'


def scaled(scale):
    off = 512 * (1 - scale)
    return f'<g transform="translate({off:.1f} {off:.1f}) scale({scale})">{art()}</g>'


VARIANTS = {
    # tam ikon (iOS, web): kare zemin, figür hafif küçültülmüş
    "full": svg(bg_square() + scaled(0.92)),
    # yuvarlatılmış köşeli marka işareti
    "rounded": svg(bg_square(True) + scaled(0.88)),
    # Android uyarlanabilir ön plan: güvenli alan (%66) içinde
    "fg": svg(scaled(0.64)),
    # açık zeminlerde kullanılan rozet (başlık, açılış ekranı)
    "badge": svg(bg_circle() + scaled(0.84)),
}


def render(name, size, out):
    src = f"{TMP}/{name}.svg"
    with open(src, "w") as f:
        f.write(VARIANTS[name])
    subprocess.run(["rsvg-convert", "-w", str(size), "-h", str(size), src, "-o", out], check=True)


if __name__ == "__main__":
    render("full", 1024, f"{OUT}/app_icon.png")
    render("fg", 1024, f"{OUT}/app_icon_foreground.png")
    render("rounded", 384, f"{OUT}/brand_mark.png")
    render("badge", 256, f"{OUT}/brand_glyph.png")
    render("badge", 512, f"{OUT}/splash_logo.png")
    for nm, sz in (("Icon-192", 192), ("Icon-512", 512)):
        render("full", sz, f"{WEB}/icons/{nm}.png")
    for nm, sz in (("Icon-maskable-192", 192), ("Icon-maskable-512", 512)):
        render("full", sz, f"{WEB}/icons/{nm}.png")
    render("rounded", 64, f"{WEB}/favicon.png")
    render("rounded", 128, f"/tmp/brand/admin_logo.png")
    render("full", 1024, "/tmp/brand/preview_full.png")
    print("ok")
