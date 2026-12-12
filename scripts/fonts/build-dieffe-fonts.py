"""Ricrea Dieffe Sans e Dieffe Serif (DF-021).

Partenza: i woff2 latini di Host Grotesk e Crimson Pro (Google Fonts, SIL OFL 1.1),
gli stessi del mockup approvato in DF-020 (pm/schede/allegati/DF-020/mockup.html).
Glifi disegnati come l'originale; Dieffe Sans ha le lettere un po' più distanziate
(TRACK unità su 1000, metà per lato), per leggersi meglio nei testi piccoli.
Copyright e licenza restano gli originali.

Uso (serve: pip install fonttools brotli):
  python scripts/fonts/build-dieffe-fonts.py <cartella con HostGrotesk.woff2 e CrimsonPro.woff2>
Scrive src/app/fonts/*.woff2 (variabili, per sito e app Mac) e
ios/Dieffe/Resources/Fonts/*.ttf (istanze statiche, per l'app iPhone).
"""
import sys
# ── 1. rinomina ──
from fontTools.ttLib import TTFont
src, out_web, out_ios = sys.argv[1], "src/app/fonts", "ios/Dieffe/Resources/Fonts"
jobs = [("HostGrotesk", "Host Grotesk", "Dieffe Sans", "DieffeSans"),
        ("CrimsonPro", "Crimson Pro", "Dieffe Serif", "DieffeSerif")]
for fn, old, new, newps in jobs:
    f = TTFont(f"{src}/{fn}.woff2")
    oldps = old.replace(" ", "")
    for rec in f["name"].names:
        if rec.nameID in (0, 7, 8, 9, 11, 12, 13, 14):
            continue  # copyright, autori, licenza: restano gli originali
        s = rec.toUnicode()
        s2 = s.replace(old, new).replace(oldps, newps)
        if s2 != s:
            rec.string = s2
    f["name"].setName(f"{new} è una versione rinominata di {old} (SIL OFL 1.1), fatta per Dieffe Preventivi. Disegno dei glifi invariato; Dieffe Sans ha la spaziatura allargata.".replace("è","e"), 10, 3, 1, 0x409)
    # Copyright: originale + nota della versione modificata
    cp = f["name"].getDebugName(0)
    f["name"].setName(cp + f". Modified version: {new} (renamed), 2026 Dieffe Ristrutturazioni.", 0, 3, 1, 0x409)
    for rec in list(f["name"].names):
        if rec.platformID == 1:
            f["name"].names.remove(rec)
    names = {i: f["name"].getDebugName(i) for i in (1, 2, 3, 4, 6, 16, 17, 25)}
    assert old not in str(names) and oldps not in str(names), names
    print(new, names)
    f.flavor = "woff2"; f.save(f"{out_web}/{newps}.woff2")

# ── 1b. Dieffe Sans: lettere un po' più distanziate (DF-021, 2026-12-12) ──
TRACK = 18
def allarga(f, track=TRACK):
    """Aggiunge `track` unità all'avanzamento di ogni glifo (non ai segni senza
    larghezza) e sposta il disegno di metà, così lo spazio è uguale ai due lati."""
    dx = track // 2
    glyf, hm = f["glyf"], f["hmtx"].metrics
    for g in f.getGlyphOrder():
        adv, lsb = hm[g]
        if adv == 0:
            continue
        gl = glyf[g]
        if not gl.isComposite() and gl.numberOfContours > 0:
            gl.coordinates.translate((dx, 0))
            gl.recalcBounds(glyf)
        hm[g] = (adv + track, lsb + dx)
    for g in f.getGlyphOrder():  # i compositi seguono i componenti già spostati
        gl = glyf[g]
        if gl.isComposite():
            gl.recalcBounds(glyf)
            hm[g] = (hm[g][0], gl.xMin)
f = TTFont(f"{out_web}/DieffeSans.woff2")
allarga(f)
f.flavor = "woff2"; f.save(f"{out_web}/DieffeSans.woff2")

# ── 2. istanza predefinita 400 (web) e istanze statiche (iOS) ──
from fontTools.varLib import instancer
web, ios = out_web, out_ios
W = {300:"Light",400:"Regular",500:"Medium",600:"SemiBold",700:"Bold",800:"ExtraBold"}
def setnames(f, fam, ps, sub):
    n=f["name"]
    for i in (1,2,3,4,6,16,17,25):
        n.removeNames(nameID=i)
    rib = sub in ("Regular","Bold")
    n.setName(fam if rib else f"{fam} {sub}",1,3,1,0x409)
    n.setName(sub if rib else "Regular",2,3,1,0x409)
    n.setName(f"{fam} {sub}" if sub!="Regular" else fam,4,3,1,0x409)
    n.setName(f"1.003;DIEFFE;{ps}-{sub}",3,3,1,0x409)
    n.setName(f"{ps}-{sub}",6,3,1,0x409)
    if not rib:
        n.setName(fam,16,3,1,0x409); n.setName(sub,17,3,1,0x409)
for ps,fam,lo,hi,iosw in [("DieffeSans","Dieffe Sans",300,800,[300,400,500,600,700,800]),
                          ("DieffeSerif","Dieffe Serif",200,900,[400,500,600,700])]:
    # web: variabile con istanza predefinita 400
    f=TTFont(f"{web}/{ps}.woff2")
    v=instancer.instantiateVariableFont(f,{"wght":(lo,400,hi)})
    setnames(v,fam,ps,"Regular")
    if "fvar" in v:
        v["name"].setName(ps,25,3,1,0x409)
    v["OS/2"].usWeightClass=400
    v.flavor="woff2"; v.save(f"{web}/{ps}.woff2")
    # iOS: istanze statiche
    for w in iosw:
        g=TTFont(f"{web}/{ps}.woff2"); g.flavor=None
        s=instancer.instantiateVariableFont(g,{"wght":w})
        setnames(s,fam,ps,W[w]); s["OS/2"].usWeightClass=w
        fs=s["OS/2"].fsSelection & ~0b1100001; # clear italic/bold/regular bits
        fs |= 0b100000 if w==700 else (0b1000000 if w==400 else 0)
        s["OS/2"].fsSelection=fs
        s["head"].macStyle = 1 if w==700 else 0
        s.save(f"{ios}/{ps}-{W[w]}.ttf")
    print(ps,"ok")
