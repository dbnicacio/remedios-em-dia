"""Gera as imagens da Google Play a partir das capturas em `capturas/`.

Uso: python docs/loja/gerar.py   (precisa de Playwright com Chromium)
Saída: icone-512.png, destaque-1024x500.png e tela-N.png (1080x1920).
"""
import base64
from pathlib import Path

from playwright.sync_api import sync_playwright

HERE = Path(__file__).resolve().parent
FONTS = HERE.parents[1] / "assets" / "fonts"

# Mesmo desenho de android/app/src/main/res/drawable/ic_launcher_foreground.xml
PILL = (
    '<g transform="rotate(45 54 54)">'
    '<path fill="#fff" d="M41,54 L41,43 A13,13 0 0,1 67,43 L67,54 Z"/>'
    '<path fill="#FFC88F" d="M41,54 L41,65 A13,13 0 0,0 67,65 L67,54 Z"/></g>'
)


def data(path, mime):
    return f"data:{mime};base64," + base64.b64encode(path.read_bytes()).decode()


def css():
    faces = "".join(
        f"@font-face{{font-family:A;font-weight:{w};"
        f"src:url({data(FONTS / f'AtkinsonHyperlegibleNext-{n}.ttf', 'font/ttf')})}}"
        for n, w in [("Regular", 400), ("SemiBold", 600), ("Bold", 700)]
    )
    return faces + """
*{margin:0;padding:0;box-sizing:border-box}
body{font-family:A,sans-serif;overflow:hidden;position:relative}
.phone{position:absolute;background:#0d0a1c;border-radius:64px;padding:14px;
  box-shadow:0 40px 90px rgba(10,4,40,.45),0 0 0 2px rgba(255,255,255,.14)}
.screen{border-radius:52px;overflow:hidden;position:relative}
/* A barra de status do emulador fica de fora; no lugar, só o recorte da câmera. */
.screen img{display:block;width:100%}
.cam{position:absolute;top:16px;left:50%;width:22px;height:22px;margin-left:-11px;border-radius:50%;background:#0d0a1c}
.blob{position:absolute;border-radius:50%}
"""


def phone(shot, width, left, top, extra="", dark=False):
    inner = width - 28
    scale = inner / 1280
    cut = 150 * scale
    pad = 52
    bar = "#171624" if dark else "#eef0f4"
    return (
        f'<div class="phone" style="width:{width}px;left:{left}px;top:{top}px;{extra}">'
        f'<div class="screen" style="height:{(2856 - 150) * scale + pad}px;background:{bar}">'
        f'<div style="margin-top:{pad}px;overflow:hidden">'
        f'<img style="margin-top:-{cut}px" src="{data(HERE / "capturas" / shot, "image/png")}">'
        f'</div><div class="cam"></div></div></div>'
    )


# arquivo, fundo, cor do título, cor do apoio, título, apoio, captura
SLIDES = [
    ("alarme", "#43269B", "#fff", "#FFD9B0", "Na hora certa,<br>o celular avisa", "Mesmo bloqueado ou com o app fechado", "alarme.png"),
    ("hoje", "#FFF1E3", "#241057", "#6B4A9E", "Já tomou?<br>Um toque responde", "O dia de toda a família em uma tela", "hoje.png"),
    ("compras", "#241057", "#fff", "#FFC88F", "Avisa antes<br>de acabar", "Controle simples do que resta na caixa", "compras.png"),
    ("remedios", "#EAE4FB", "#241057", "#5B3FAE", "Cada um com<br>os seus remédios", "Horários, finalidade e quem receitou", "remedios.png"),
    ("privacidade", "#0F5E55", "#fff", "#BFEBDD", "Seus dados ficam<br>no seu celular", "Sem conta, sem anúncios, sem internet", "ajustes.png"),
    ("escuro", "#13101F", "#fff", "#C4B5F5", "Letras grandes,<br>claro ou escuro", "Fácil de ler, de dia e de noite", "escuro.png"),
]


def slide(bg, ink, soft, title, sub, shot):
    return f"""<style>{css()}
body{{width:1080px;height:1920px;background:{bg};text-align:center}}
h1{{position:relative;font-size:94px;line-height:1.08;font-weight:700;letter-spacing:-1.5px;color:{ink};padding-top:108px}}
p{{position:relative;font-size:40px;font-weight:600;color:{soft};margin-top:30px}}
</style>
<div class="blob" style="width:900px;height:900px;right:-420px;top:-380px;background:rgba(255,200,143,.16)"></div>
<div class="blob" style="width:700px;height:700px;left:-380px;bottom:-250px;background:rgba(139,108,224,.22)"></div>
<h1>{title}</h1><p>{sub}</p>
{phone(shot, 690, 195, 478, dark=shot == "escuro.png")}"""


def feature():
    chip = "display:inline-block;border:2px solid rgba(255,255,255,.35);border-radius:40px;padding:7px 18px;margin-right:10px;font-size:19px;font-weight:600"
    return f"""<style>{css()}
body{{width:1024px;height:500px;background:linear-gradient(125deg,#4B2CAA 0%,#2C176E 62%,#1C0E4A 100%);color:#fff}}
</style>
<div class="blob" style="width:620px;height:620px;right:-170px;top:-190px;background:rgba(255,200,143,.2)"></div>
<div style="position:absolute;left:64px;top:62px;width:600px">
  <svg width="104" height="104" viewBox="18 18 72 72" style="border-radius:26px;background:#5B3BC4;box-shadow:0 12px 30px rgba(0,0,0,.3)">{PILL}</svg>
  <h1 style="font-size:66px;line-height:1.05;letter-spacing:-1px;margin-top:28px">Remédios em Dia</h1>
  <p style="font-size:30px;line-height:1.35;color:#FFD9B0;font-weight:600;margin-top:14px">O horário de cada remédio,<br>para toda a família.</p>
  <div style="margin-top:28px"><span style="{chip}">Alarme na hora</span><span style="{chip}">Sem internet</span><span style="{chip}">Sem anúncios</span></div>
</div>
{phone("hoje.png", 232, 622, 78, "transform:rotate(-7deg);border-radius:34px;padding:8px;opacity:.96")}
{phone("alarme.png", 232, 764, 128, "transform:rotate(7deg);border-radius:34px;padding:8px")}
<style>.screen{{border-radius:28px}} .cam{{top:7px;width:9px;height:9px;margin-left:-4px}}</style>"""


def icon():
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="18 18 72 72">'
        f'<rect x="0" y="0" width="108" height="108" fill="#43269B"/>{PILL}</svg>'
    )


with sync_playwright() as p:
    browser = p.chromium.launch()
    page = browser.new_page()

    def render(html, width, height, name):
        page.set_viewport_size({"width": width, "height": height})
        page.set_content(f"<!doctype html><meta charset=utf-8>{html}", wait_until="load")
        page.evaluate("document.fonts.ready")
        page.screenshot(path=str(HERE / name))
        print(name)

    # O ícone da Play pede PNG de 32 bits. O canvas exporta com canal alfa; a captura de tela, não.
    page.set_content("<canvas id=c width=512 height=512></canvas>")
    url = page.evaluate(
        """async svg => { const i = new Image(); i.src = 'data:image/svg+xml,' + encodeURIComponent(svg);
        await i.decode(); const c = document.getElementById('c'); c.getContext('2d').drawImage(i, 0, 0);
        return c.toDataURL('image/png'); }""",
        icon(),
    )
    (HERE / "icone-512.png").write_bytes(base64.b64decode(url.split(",")[1]))
    print("icone-512.png")
    render(feature(), 1024, 500, "destaque-1024x500.png")
    for i, (key, *rest) in enumerate(SLIDES, 1):
        render(slide(*rest), 1080, 1920, f"tela-{i}-{key}.png")
    browser.close()
