"""Mağaza görselleri: ham ekran görüntülerinden başlıklı kompozisyonlar,
Play öne çıkan görseli (1024x500) ve 512 simge üretir."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "flutter_app/build/screens"
OUT = ROOT / "store/images"
FONT_B = str(ROOT / "flutter_app/assets/fonts/PlusJakartaSans-ExtraBold.ttf")
FONT_M = str(ROOT / "flutter_app/assets/fonts/PlusJakartaSans-Medium.ttf")
LOGO = ROOT / "docs/brand/tolera_logo_1024.png"
BRAND = (15, 118, 110)
DEEP = (10, 84, 79)
MINT = (180, 235, 225)
AMBER = (227, 155, 11)
CREAM = (250, 248, 245)

SHOTS = [
    ("dashboard", "Tedavin tek ekranda", "Doz, günlük ve ölçekler için günlük özet"),
    ("course_detail", "Hekimin için hasta özeti", "Faz, uyum, uygulama kolu, reaksiyonlar"),
    ("dose_scit", "Doz ve enjeksiyon kaydı", "Sıradaki kol önerisi ve gözlem süresi"),
    ("diary", "Günlük belirti–ilaç skoru", "EAACI belirti ve ilaç skorlarıyla"),
    ("trends", "Aylık birleşik seyir", "AİT dozu, rinit skoru, astım, FEV1, FeNO"),
    ("reaction_scit", "Yan etkiyi anında bildir", "Lokal boyut, belirtiler, fotoğraf"),
    ("questionnaires", "Tanına göre ölçekler", "Kontrol ve hayat kalitesi hatırlatmalı"),
    ("education_plan", "Acil eylem planları", "Anafilaksi ve astım için adım adım"),
]


def rounded(im, r):
    m = Image.new("L", im.size, 0)
    ImageDraw.Draw(m).rounded_rectangle([0, 0, im.size[0] - 1, im.size[1] - 1], r, fill=255)
    out = Image.new("RGBA", im.size)
    out.paste(im, (0, 0), m)
    return out


def fit_font(draw, text, path, size, maxw):
    while size > 20:
        f = ImageFont.truetype(path, size)
        if draw.textlength(text, font=f) <= maxw:
            return f
        size -= 2
    return ImageFont.truetype(path, size)


def compose(raw, title, sub, W, H):
    bg = Image.new("RGB", (W, H), BRAND)
    d = ImageDraw.Draw(bg)
    # yumuşak açık daire süsleri
    deco = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    dd = ImageDraw.Draw(deco)
    dd.ellipse([int(W * .62), -int(W * .25), int(W * 1.25), int(W * .38)], fill=(255, 255, 255, 22))
    dd.ellipse([-int(W * .3), int(H * .78), int(W * .35), int(H * 1.1)], fill=(255, 255, 255, 16))
    bg.paste(deco, (0, 0), deco)
    pad = int(W * .07)
    top = int(H * .055)
    tf = fit_font(d, title, FONT_B, int(W * .082), W - 2 * pad)
    sf = fit_font(d, sub, FONT_M, int(W * .042), W - 2 * pad)
    tw = d.textlength(title, font=tf)
    d.text(((W - tw) / 2, top), title, font=tf, fill="white")
    th = tf.getbbox(title)[3]
    sw = d.textlength(sub, font=sf)
    d.text(((W - sw) / 2, top + th + int(H * .015)), sub, font=sf, fill=MINT)
    cap_bottom = top + th + int(H * .015) + sf.getbbox(sub)[3] + int(H * .035)
    # telefon çerçevesi
    avail_h = H - cap_bottom - int(H * .0)
    sh_w = int(W * .80)
    sh_h = int(sh_w * raw.size[1] / raw.size[0])
    if sh_h > avail_h + int(H * .08):
        sh_h = avail_h + int(H * .08)
        sh_w = int(sh_h * raw.size[0] / raw.size[1])
    shot = raw.convert("RGB").resize((sh_w, sh_h), Image.LANCZOS)
    bez = int(sh_w * .028)
    frame = Image.new("RGB", (sh_w + 2 * bez, sh_h + 2 * bez), (24, 32, 36))
    frame = rounded(frame, int(sh_w * .11))
    frame.paste(rounded(shot, int(sh_w * .09)), (bez, bez), rounded(shot, int(sh_w * .09)))
    shadow = Image.new("RGBA", (frame.size[0] + 80, frame.size[1] + 80), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([40, 50, frame.size[0] + 40, frame.size[1] + 40], int(sh_w * .11), fill=(0, 0, 0, 90))
    shadow = shadow.filter(ImageFilter.GaussianBlur(28))
    x = (W - frame.size[0]) // 2
    y = cap_bottom
    bg.paste(shadow, (x - 40, y - 40), shadow)
    bg.paste(frame, (x, y), frame)
    return bg


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for sub_dir, (W, H) in {"ios_6_9": (1290, 2796), "ios_6_5": (1284, 2778), "android_phone": (1080, 1920)}.items():
        (OUT / sub_dir).mkdir(exist_ok=True)
        for i, (name, title, sub) in enumerate(SHOTS, 1):
            raw = Image.open(RAW / f"{name}.png")
            compose(raw, title, sub, W, H).save(OUT / sub_dir / f"{i:02d}_{name}.png", optimize=True)
    # Play öne çıkan görsel 1024x500
    W, H = 1024, 500
    fg = Image.new("RGB", (W, H), BRAND)
    deco = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    dd = ImageDraw.Draw(deco)
    dd.ellipse([700, -200, 1200, 300], fill=(255, 255, 255, 25))
    dd.ellipse([-150, 330, 250, 700], fill=(255, 255, 255, 18))
    fg.paste(deco, (0, 0), deco)
    logo = Image.open(LOGO).convert("RGBA").resize((300, 300), Image.LANCZOS)
    fg.paste(rounded(logo, 64), (60, 100), rounded(logo, 64))
    d = ImageDraw.Draw(fg)
    f1 = ImageFont.truetype(FONT_B, 96)
    x = 410
    d.text((x, 120), "Ai", font=f1, fill="white")
    x2 = x + d.textlength("Ai", font=f1)
    fT = ImageFont.truetype(FONT_B, int(96 * 1.18))
    d.text((x2, 120 - 17), "T", font=fT, fill=AMBER)
    x3 = x2 + d.textlength("T", font=fT)
    d.text((x3, 120), "akip", font=f1, fill="white")
    f2 = ImageFont.truetype(FONT_M, 36)
    d.text((x + 4, 260), "Alerji aşısı (immünoterapi)", font=f2, fill=MINT)
    d.text((x + 4, 306), "takibi: doz, belirti, yan etki", font=f2, fill=MINT)
    fg.save(OUT / "play_feature_1024x500.png", optimize=True)
    # 512 simge (Play) — saydamsız
    ic = Image.open(LOGO).convert("RGBA").resize((512, 512), Image.LANCZOS)
    base = Image.new("RGB", (512, 512), (180, 235, 225))
    base.paste(ic, (0, 0), ic)
    base.save(OUT / "play_icon_512.png", optimize=True)
    # App Store 1024 simge (saydamsız, köşesiz)
    ic = Image.open(LOGO).convert("RGBA").resize((1024, 1024), Image.LANCZOS)
    base = Image.new("RGB", (1024, 1024), (180, 235, 225))
    base.paste(ic, (0, 0), ic)
    base.save(OUT / "appstore_icon_1024.png", optimize=True)
    print("ok", sorted(p.name for p in OUT.rglob("*.png"))[:5], len(list(OUT.rglob("*.png"))))


if __name__ == "__main__":
    main()
