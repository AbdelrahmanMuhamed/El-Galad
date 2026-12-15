# -*- coding: utf-8 -*-
"""رسمة أيقونة «جلاد الجلادين»: حجر دومينو + قناع الجلاد + كرباج."""
import math

BG, RED, GOLD, IVORY, IVORY2 = "#141110", "#B3202A", "#E0A83A", "#F4EDE0", "#E2D5BF"
C = 512.0


def polar(r, deg, cx=C, cy=C):
    a = math.radians(deg)
    return cx + r * math.cos(a), cy + r * math.sin(a)


def bezier(p0, p1, p2, p3, n):
    out = []
    for i in range(n):
        t = i / (n - 1)
        u = 1 - t
        out.append((
            u*u*u*p0[0] + 3*u*u*t*p1[0] + 3*u*t*t*p2[0] + t*t*t*p3[0],
            u*u*u*p0[1] + 3*u*u*t*p1[1] + 3*u*t*t*p2[1] + t*t*t*p3[1],
        ))
    return out


def taper(points, w0, w1, power=1.6):
    """بيحوّل خط لشكل مقفول عرضه بينقص من w0 لـ w1 — عشان الكرباج يبان بيرفع."""
    n = len(points)
    left, right = [], []
    for i, (x, y) in enumerate(points):
        t = i / (n - 1)
        w = (w0 + (w1 - w0) * (t ** power)) / 2.0
        if i == 0:
            dx, dy = points[1][0] - x, points[1][1] - y
        elif i == n - 1:
            dx, dy = x - points[-2][0], y - points[-2][1]
        else:
            dx = points[i+1][0] - points[i-1][0]
            dy = points[i+1][1] - points[i-1][1]
        L = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / L * w, dx / L * w
        left.append((x + nx, y + ny))
        right.append((x - nx, y - ny))
    pts = left + right[::-1]
    d = "M " + " L ".join(f"{x:.1f} {y:.1f}" for x, y in pts) + " Z"
    return d


def tile(rot=0.0, gold=GOLD, mono=False):
    ink = "#FFFFFF" if mono else BG
    face = "#FFFFFF" if mono else "url(#tileFill)"
    pip = "#FFFFFF" if mono else RED
    eye = BG if mono else gold
    g = [f'<rect x="385" y="312" width="254" height="400" rx="36" fill="{face}"/>']
    if not mono:
        g.append('<rect x="385" y="312" width="254" height="400" rx="36" fill="none" '
                 f'stroke="{BG}" stroke-width="9" stroke-opacity="0.16"/>')
    g.append(f'<rect x="385" y="503" width="254" height="17" fill="{ink}"/>')
    # القناع: واسع من فوق وبيضيق من تحت
    g.append(f'<path d="M 512 342 C 572 342 601 370 601 412 C 601 440 589 462 568 476 '
             f'C 552 486 532 490 512 490 C 492 490 472 486 456 476 '
             f'C 435 462 423 440 423 412 C 423 370 452 342 512 342 Z" fill="{ink}"/>')
    for ex in (462, 534):
        g.append(f'<rect x="{ex}" y="396" width="48" height="20" rx="10" fill="{eye}"/>')
    # الشنب
    g.append(f'<path d="M 512 455 C 500 441 476 437 460 447 C 447 455 445 468 452 474 '
             f'C 462 464 486 461 512 470 C 538 461 562 464 572 474 '
             f'C 579 468 577 455 564 447 C 548 437 524 441 512 455 Z" fill="{eye}"/>')
    for px, py in ((455, 558), (512, 613), (569, 668)):
        g.append(f'<circle cx="{px}" cy="{py}" r="27" fill="{pip}"/>')
    body = "\n    ".join(g)
    if rot:
        return f'<g transform="rotate({rot} {C} {C})">\n    {body}\n  </g>'
    return f'<g>\n    {body}\n  </g>'


def whip_ring(gold=GOLD, mono=False):
    """كرباج بيلف حوالين الحجر، القبضة تحت-يمين والطرف بيطلع من فوق."""
    col = "#FFFFFF" if mono else gold
    pts = []
    steps = 170
    a0, a1, r = 62.0, 300.0, 322.0
    for i in range(steps):
        pts.append(polar(r, a0 + (a1 - a0) * i / (steps - 1)))
    end = pts[-1]
    th = math.radians(a1)
    tx, ty = -math.sin(th), math.cos(th)          # اتجاه الحركة عند الطرف
    p1 = (end[0] + tx * 150, end[1] + ty * 150)
    p2 = (end[0] + 300, end[1] - 95)
    p3 = (end[0] + 232, end[1] - 188)
    pts += bezier(end, p1, p2, p3, 50)[1:]
    hx, hy = polar(r, a0)
    return (f'<path d="{taper(pts, 34, 5)}" fill="{col}"/>\n'
            f'    <circle cx="{hx:.1f}" cy="{hy:.1f}" r="25" fill="{col}"/>')


def whip_lash(gold=GOLD, mono=False):
    """كرباج بيعدي ورا الحجر بالقطر وبيفرقع فوق-يمين."""
    col = "#FFFFFF" if mono else gold
    start = (236, 806)
    pts = bezier(start, (250, 600), (330, 420), (512, 352), 70)
    pts += bezier((512, 352), (700, 282), (812, 330), (818, 420), 50)[1:]
    pts += bezier((818, 420), (822, 492), (742, 512), (712, 456), 40)[1:]
    return (f'<path d="{taper(pts, 36, 5)}" fill="{col}"/>\n'
            f'    <circle cx="{start[0]}" cy="{start[1]}" r="26" fill="{col}"/>')


DEFS = f'''<defs>
    <linearGradient id="tileFill" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0" stop-color="{IVORY}"/><stop offset="1" stop-color="{IVORY2}"/>
    </linearGradient>
    <radialGradient id="bgFill" cx="0.5" cy="0.40" r="0.80">
      <stop offset="0" stop-color="#3C1519"/><stop offset="0.55" stop-color="#201413"/>
      <stop offset="1" stop-color="{BG}"/>
    </radialGradient>
  </defs>'''

HEAD = '<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">'


def scene(variant, scale, background, mono=False):
    if variant == "ring":
        art = whip_ring(mono=mono) + "\n    " + tile(mono=mono)
    else:
        art = whip_lash(mono=mono) + "\n    " + tile(rot=-7, mono=mono)
    bg = '<rect width="1024" height="1024" fill="url(#bgFill)"/>' if background else ''
    inner = f'<g transform="translate({C} {C}) scale({scale}) translate({-C} {-C})">\n    {art}\n  </g>'
    return "\n  ".join([HEAD, DEFS, bg, inner, '</svg>'])


def whip_spiral(mono=False):
    """لفة كاملة بتنتهي بطرف رفيع بيعدّي فوق القبضة — كل حاجة جوه الكادر."""
    col = "#FFFFFF" if mono else GOLD
    pts, steps = [], 210
    a0, a1 = 72.0, 392.0
    for i in range(steps):
        t = i / (steps - 1)
        a = a0 + (a1 - a0) * t
        r = 318 + 52 * max(0.0, (t - 0.72) / 0.28) ** 1.4   # الطرف بيتفتح لبره شوية
        pts.append(polar(r, a))
    hx, hy = polar(318, a0)
    return (f'<path d="{taper(pts, 33, 5)}" fill="{col}"/>\n'
            f'    <circle cx="{hx:.1f}" cy="{hy:.1f}" r="25" fill="{col}"/>')


def whip_balanced(mono=False):
    """كرباج بيطلع من تحت-شمال ورا الحجر ويلف فوق-يمين، متوازن في الكادر."""
    col = "#FFFFFF" if mono else GOLD
    start = (214, 764)
    pts = bezier(start, (206, 556), (300, 402), (512, 350), 70)
    pts += bezier((512, 350), (700, 302), (790, 350), (786, 434), 46)[1:]
    pts += bezier((786, 434), (782, 500), (706, 500), (700, 440), 40)[1:]
    return (f'<path d="{taper(pts, 35, 5)}" fill="{col}"/>\n'
            f'    <circle cx="{start[0]}" cy="{start[1]}" r="25" fill="{col}"/>')


def whip_under(mono=False):
    """كرباج بسيط تحت الحجر — أنضف حاجة في الأحجام الصغيرة."""
    col = "#FFFFFF" if mono else GOLD
    start = (206, 700)
    pts = bezier(start, (300, 830), (470, 848), (640, 806), 60)
    pts += bezier((640, 806), (760, 776), (812, 700), (780, 648), 44)[1:]
    pts += bezier((780, 648), (752, 604), (688, 630), (704, 684), 36)[1:]
    return (f'<path d="{taper(pts, 34, 5)}" fill="{col}"/>\n'
            f'    <circle cx="{start[0]}" cy="{start[1]}" r="25" fill="{col}"/>')


def scene2(variant, scale, background, mono=False):
    if variant == "spiral":
        art = whip_spiral(mono) + "\n    " + tile(mono=mono)
    elif variant == "balanced":
        art = whip_balanced(mono) + "\n    " + tile(rot=-6, mono=mono)
    else:
        art = whip_under(mono) + "\n    " + tile(rot=0, mono=mono)
    bg = '<rect width="1024" height="1024" fill="url(#bgFill)"/>' if background else ''
    inner = (f'<g transform="translate({C} {C}) scale({scale}) translate({-C} {-C})">'
             f'\n    {art}\n  </g>')
    return "\n  ".join([HEAD, DEFS, bg, inner, '</svg>'])


def whip_hug(mono=False):
    """الكرباج بيحضن الحجر من تحت وبيطلع يلف على اليمين."""
    col = "#FFFFFF" if mono else GOLD
    start = (186, 516)
    pts = bezier(start, (168, 762), (330, 862), (512, 862), 60)
    pts += bezier((512, 862), (702, 862), (848, 758), (846, 556), 50)[1:]
    pts += bezier((846, 556), (844, 450), (736, 438), (744, 534), 40)[1:]
    return (f'<path d="{taper(pts, 36, 6)}" fill="{col}"/>\n'
            f'    <circle cx="{start[0]}" cy="{start[1]}" r="26" fill="{col}"/>')


def scene3(variant, scale, background, mono=False, dy=0):
    art = {
        "hug": lambda: whip_hug(mono) + "\n    " + tile(mono=mono),
        "balanced": lambda: whip_balanced(mono) + "\n    " + tile(rot=-6, mono=mono),
        "under": lambda: whip_under(mono) + "\n    " + tile(mono=mono),
    }[variant]()
    bg = '<rect width="1024" height="1024" fill="url(#bgFill)"/>' if background else ''
    inner = (f'<g transform="translate({C} {C + dy}) scale({scale}) translate({-C} {-C})">'
             f'\n    {art}\n  </g>')
    return "\n  ".join([HEAD, DEFS, bg, inner, '</svg>'])


# مركز الرسمة الحقيقي ومقاسها، مقيسين من الرندر (مش تخمين)
ART_CX, ART_CY = 507.5, 592.0


def tile_mono():
    """الحجر أبيض والقناع والنقط ثقوب فيه — عشان أيقونة أندرويد 13 الأحادية."""
    holes = [
        '<rect x="385" y="503" width="254" height="17" fill="#000"/>',
        '<path d="M 512 342 C 572 342 601 370 601 412 C 601 440 589 462 568 476 '
        'C 552 486 532 490 512 490 C 492 490 472 486 456 476 '
        'C 435 462 423 440 423 412 C 423 370 452 342 512 342 Z" fill="#000"/>',
    ]
    for px, py in ((455, 558), (512, 613), (569, 668)):
        holes.append(f'<circle cx="{px}" cy="{py}" r="27" fill="#000"/>')
    # العين والشنب بيرجعوا يبانوا جوه القناع
    back = []
    for ex in (462, 534):
        back.append(f'<rect x="{ex}" y="396" width="48" height="20" rx="10" fill="#fff"/>')
    back.append('<path d="M 512 455 C 500 441 476 437 460 447 C 447 455 445 468 452 474 '
                'C 462 464 486 461 512 470 C 538 461 562 464 572 474 '
                'C 579 468 577 455 564 447 C 548 437 524 441 512 455 Z" fill="#fff"/>')
    body = "\n      ".join(holes + back)
    return ('<mask id="tileHoles" maskUnits="userSpaceOnUse" x="0" y="0" '
            'width="1024" height="1024">\n      '
            '<rect width="1024" height="1024" fill="#fff"/>\n      '
            f'{body}\n    </mask>\n    '
            '<rect x="385" y="312" width="254" height="400" rx="36" fill="#FFFFFF" '
            'mask="url(#tileHoles)"/>')


def final(kind):
    """kind: full | fg | mono"""
    mono = kind == "mono"
    art = whip_hug(mono) + "\n    " + (tile_mono() if mono else tile())
    # الحجم: الأيقونة الكاملة بتملا الكادر، وبتاعة أندرويد بتفضل جوه الدايرة الآمنة
    # flutter_launcher_icons بيحط inset 16% على طبقة أندرويد، فالرسم هنا
    # بيتكبّر عشان بعد الـinset يفضل جوه الدايرة الآمنة (66dp من 108dp).
    scale = 1.08 if kind == "full" else 1.23
    bg = ('<rect width="1024" height="1024" fill="url(#bgFill)"/>'
          if kind == "full" else '')
    defs = DEFS if kind != "mono" else '<defs></defs>'
    inner = (f'<g transform="translate({C} {C}) scale({scale}) '
             f'translate({-ART_CX} {-ART_CY})">\n    {art}\n  </g>')
    return "\n  ".join([HEAD, defs, bg, inner, '</svg>'])
