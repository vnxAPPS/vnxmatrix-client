# vnxMATRIX: значки Windows-версии в стиле Android-значка.
#   app_icon.ico и icon.ico: неоновый треугольник assets/images/icon.png на
#   тёмно-синем скруглённом квадрате, как ic_launcher;
#   трей: status_1 выключено (серый контур), status_2 системный прокси
#   (мятный контур), status_3 TUN (мятный сплошной); status_4 (safe mode) апстрима.
# Запуск: python3 -I .github/scripts/vnx-windows-icons.py <корень репозитория> <папка вывода>
# Затем скопировать app_icon.ico в windows/runner/resources/, icon.ico в
# assets/images/, status_1..3.ico в assets/images/tray/windows/.
import math, sys
from PIL import Image, ImageDraw

root = sys.argv[1]
out = sys.argv[2]
NAVY = (11, 24, 54, 255)

def app_icon(size=256):
    big = 1024
    canvas = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(canvas)
    r = int(big * 0.23)
    d.rounded_rectangle((0, 0, big - 1, big - 1), r, fill=NAVY)
    tri = Image.open(f'{root}/assets/images/icon.png').convert('RGBA')
    tri = tri.crop(tri.getchannel('A').point(lambda v: 255 if v > 40 else 0).getbbox())
    w = int(big * 0.65)
    h = int(tri.size[1] * w / tri.size[0])
    tri = tri.resize((w, h), Image.LANCZOS)
    canvas.alpha_composite(tri, ((big - w) // 2, (big - h) // 2 + int(big * 0.01)))
    return canvas.resize((size, size), Image.LANCZOS)

def tri_points(c, half, cy):
    # equilateral triangle, apex up, centred on its centroid
    hgt = half * math.sqrt(3)
    return [(c, cy - hgt * 2 / 3), (c + half, cy + hgt / 3), (c - half, cy + hgt / 3)]

def tray(color, filled=False, size=256):
    big = 1024
    im = Image.new('RGBA', (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    stroke = int(big * 0.17)
    pts = tri_points(big / 2, big * 0.40, big * 0.56)
    if filled:
        d.polygon(pts, fill=color)
    d.line(pts + [pts[0]], fill=color, width=stroke, joint='curve')
    for x, y in pts:
        d.ellipse((x - stroke / 2, y - stroke / 2, x + stroke / 2, y + stroke / 2), fill=color)
    return im.resize((size, size), Image.LANCZOS)

ico_sizes = [(16, 16), (20, 20), (24, 24), (32, 32), (40, 40), (48, 48), (64, 64), (96, 96), (128, 128), (256, 256)]
tray_sizes = [(16, 16), (20, 20), (24, 24), (32, 32), (40, 40), (48, 48), (64, 64)]
app = app_icon(256)
app.save(f'{out}/app_icon.ico', sizes=ico_sizes)
app.save(f'{out}/icon.ico', sizes=[s for s in ico_sizes if s != (96, 96) and s != (128, 128)])
app.save(f'{out}/app_icon_256.png')
OFF = (140, 156, 166, 255)
ON = (46, 230, 168, 255)
for n, im in [(1, tray(OFF)), (2, tray(ON)), (3, tray(ON, filled=True))]:
    im64 = im.resize((64, 64), Image.LANCZOS)
    im64.save(f'{out}/status_{n}.ico', sizes=tray_sizes)
    im64.save(f'{out}/status_{n}.png')
