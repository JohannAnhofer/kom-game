"""Gemeinsame Teile aller Figurenbilder: Farben, Hintergrund, Umhang, Hände.

Jedes Bild hat 1000 x 1600 Einheiten. Die Farbe des Hintergrunds steht für die
Kartenfarbe: Rot, Schwarz (nachtblau), Joker (violett), Buben (petrol, weil es
sie in allen vier Farben gibt).
"""
GOLD='#E9B949';CREAM='#FFE9A8';SKIN='#F6DCC8';INK='#1B1530';RED='#C1272D'
BG={'red':('#C1272D','#8E1A28','#430D1C'),'black':('#34558C','#1F3158','#0B1226'),'joker':('#8E4594','#57245D','#210B29'),'jack':('#2F827E','#17494E','#08232A')}
SUIT={'d':'M0-1Q.33-.45 .8 0Q.33 .45 0 1Q-.33 .45-.8 0Q-.33-.45 0-1Z',
'h':'M0 1C-.4 .52-1 .2-1-.4C-1-1.08-.16-1.12 0-.48C.16-1.12 1-1.08 1-.4C1 .2 .4 .52 0 1Z',
's':'M0-1C.36-.52 1-.28 1 .2C1 .72 .24 .76 .06 .34Q.08 .8 .4 1H-.4Q-.08 .8-.06 .34C-.24 .76-1 .72-1 .2C-1-.28-.36-.52 0-1Z',
'c':'M-.06 .3Q-.08 .8-.4 1H.4Q.08 .8 .06 .3A.46 .46 0 1 0 .4-.22A.47 .47 0 1 0-.4-.22A.46 .46 0 1 0-.06 .3Z'}
def suit(k,x,y,s,f,extra=''): return f'<path d="{SUIT[k]}" transform="translate({x} {y}) scale({s})" fill="{f}" {extra}/>'
def defs(bg):
    a,b,c=BG[bg]
    return f'''<defs>
<radialGradient id="bg" gradientUnits="userSpaceOnUse" cx="500" cy="620" r="1050"><stop offset="0" stop-color="{a}"/><stop offset=".5" stop-color="{b}"/><stop offset="1" stop-color="{c}"/></radialGradient>
<radialGradient id="moon" cx=".42" cy=".38" r=".7"><stop offset="0" stop-color="#FFE9A8"/><stop offset=".6" stop-color="#F3C75A"/><stop offset="1" stop-color="#DDA032"/></radialGradient>
<radialGradient id="pale" cx=".42" cy=".38" r=".7"><stop offset="0" stop-color="#F4F0FF"/><stop offset=".6" stop-color="#C9C3E8"/><stop offset="1" stop-color="#8F88BE"/></radialGradient>
<linearGradient id="dark" x1="0" y1="0" x2="1" y2="0"><stop offset="0" stop-color="#3B2A5C"/><stop offset=".45" stop-color="#251C40"/><stop offset="1" stop-color="#151224"/></linearGradient>
<linearGradient id="cloak" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2C2049"/><stop offset="1" stop-color="#120F1F"/></linearGradient>
<linearGradient id="skin" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#E3BBA8"/><stop offset=".45" stop-color="#F6DCC8"/><stop offset="1" stop-color="#F9E6D6"/></linearGradient>
<linearGradient id="bone" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#FFFBEF"/><stop offset="1" stop-color="#E0D3B4"/></linearGradient>
<radialGradient id="glow"><stop offset="0" stop-color="#FFE08A" stop-opacity=".85"/><stop offset=".35" stop-color="#F3B63C" stop-opacity=".4"/><stop offset="1" stop-color="#F3B63C" stop-opacity="0"/></radialGradient>
<radialGradient id="green"><stop offset="0" stop-color="#C9FFB0" stop-opacity=".85"/><stop offset=".35" stop-color="#63D471" stop-opacity=".42"/><stop offset="1" stop-color="#3FB65E" stop-opacity="0"/></radialGradient>
</defs>'''
def moon(f='moon',ring='#F3B63C',craters=True):
    c='#D79A35' if f=='moon' else '#8F88BE'
    o=f'<circle cx="500" cy="600" r="560" fill="{ring}" opacity=".10"/><circle cx="500" cy="600" r="465" fill="{ring}" opacity=".14"/><circle cx="500" cy="600" r="385" fill="url(#{f})"/>'
    if craters:o+=f'<g fill="{c}" opacity=".35"><circle cx="270" cy="520" r="44"/><circle cx="330" cy="400" r="24"/><circle cx="235" cy="650" r="22"/><circle cx="740" cy="600" r="34"/></g>'
    return o
def cloak(f='url(#cloak)'): return f'<path d="M10 1740L20 1600C40 1330 170 1180 350 1120L650 1120C830 1180 960 1330 980 1600L990 1740Z" fill="{f}"/>'
def neck(f='#D9AE9C'): return f'<path d="M440 1010H560V1130L500 1230 440 1130Z" fill="{f}"/>'
def collar(f=INK,trim=GOLD): return f'<path d="M262 1040C340 1070 430 1150 500 1262 570 1150 660 1070 738 1040 752 1140 700 1260 500 1440 300 1260 248 1140 262 1040Z" fill="{f}"/><path d="M262 1040C340 1070 430 1150 500 1262 570 1150 660 1070 738 1040" fill="none" stroke="{trim}" stroke-width="14" stroke-linecap="round" stroke-linejoin="round"/>'
def brooch(k):
    dark=k in 'sc'
    return f'<path d="M500 1232 552 1300 500 1368 448 1300Z" fill="{"#FDFCF7" if dark else RED}" stroke="{GOLD}" stroke-width="12"/>'+(suit(k,500,1300,27,'#1D2433' if dark else CREAM) if k!='d' else '')
FACE='M350 700H650C654 800 654 880 634 940 612 1010 556 1066 500 1084 444 1066 388 1010 366 940 346 880 346 800 350 700Z'
def sleeve(f='#3A2B5E'): return f'<path d="M-170 900-150 420C-150 250-120 160-78 118L92 118C120 190 130 300 120 420L140 900Z" fill="{f}"/><path d="M-84 128C-40 150 50 152 98 126L92 104C44 126-34 126-76 106Z" fill="{GOLD}"/>'
def hand(x,y,flip=False,skin=SKIN,sl='#3A2B5E',s=1):
    return f'<g transform="translate({x} {y}) scale({-s if flip else s} {s})">{sleeve(sl)}<path d="M-70 40C-74 76-66 104-56 122-26 134 40 134 72 118 88 98 84 60 54 40 30 10-30 4-70 40Z" fill="{skin}"/><g fill="none" stroke="{skin}" stroke-linecap="round" stroke-width="37"><path d="M-52 54C-72 26-100-2-122-26"/><path d="M-32 40C-44 0-58-44-72-84"/><path d="M2 36C2-6-6-60-10-108"/><path d="M36 42C44 2 50-42 54-88"/><path d="M56 96C86 78 106 48 122 14"/></g></g>'
def fist(x,y,flip=False,skin=SKIN,line='#C99683',sl='#3A2B5E',bone=False):
    g=''.join(f'<path d="M-46 {yy}H44" stroke="{skin}" stroke-width="36" stroke-linecap="round"/>' for yy in (-34,2,38,74))
    l=''.join(f'<path d="M-52 {yy}H36" stroke="{line}" stroke-width="{12 if bone else 6}" stroke-linecap="round"/>' for yy in (-16,20,56))
    return f'<g transform="translate({x} {y}) scale({-1 if flip else 1} 1)">{sleeve(sl)}<path d="M-50 60H60V130H-50Z" fill="{skin}"/>{g}{l}</g>'
def skull(x,y,s=1,f='url(#bone)',eye='#1B1530',pupil=None,jaw=True):
    o=f'<g transform="translate({x} {y}) scale({s})"><path d="M-150-40C-150-170-80-220 0-220S150-170 150-40C150 10 130 40 118 70 112 96 96 104 78 106L74 160C40 178-40 178-74 160L-78 106C-96 104-112 96-118 70-130 40-150 10-150-40Z" fill="{f}"/><path d="M-108-22C-108-66-22-60-20-8-18 44-108 40-108-22ZM108-22C108-66 22-60 20-8 18 44 108 40 108-22Z" fill="{eye}"/><path d="M0 40-20 82C-10 92-4 86 0 78 4 86 10 92 20 82Z" fill="{eye}"/><path d="M-52 124V160M-26 126V168M0 126V170M26 126V168M52 124V160M-72 122C-30 132 30 132 72 122" stroke="{eye}" stroke-width="7" stroke-linecap="round" fill="none"/>'
    if pupil:o+=f'<circle cx="-62" cy="-8" r="16" fill="{pupil}"/><circle cx="62" cy="-8" r="16" fill="{pupil}"/>'
    return o+'</g>'
def eyes(c='#FFD75E',p='#2A1734',y=870,white=False):
    return f'<g transform="translate(0 {y-842})"><path d="M392 842C420 806 462 812 480 850 450 866 416 862 392 842Z" fill="{c}"/><path d="M608 842C580 806 538 812 520 850 550 866 584 862 608 842Z" fill="{c}"/><ellipse cx="440" cy="838" rx="8" ry="20" fill="{p}"/><ellipse cx="560" cy="838" rx="8" ry="20" fill="{p}"/></g>'
def nose(): return '<path d="M476 948C486 962 514 962 524 948" fill="none" stroke="#C98F7E" stroke-width="9" stroke-linecap="round"/>'
def lips(c='#A11D33'): return f'<path d="M438 990C462 976 486 972 500 982 514 972 538 976 562 990 540 1022 460 1022 438 990Z" fill="{c}"/><path d="M438 990C470 998 530 998 562 990" fill="none" stroke="#5E1026" stroke-width="6"/>'
def glow(x,y,r,f='glow'): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="url(#{f})"/>'
def star(x,y,s=1,f=CREAM): return f'<path transform="translate({x} {y}) scale({s})" d="M0-150C14-46 46-14 150 0 46 14 14 46 0 150-14 46-46 14-150 0-46-14-14-46 0-150Z" fill="{f}"/>'
def crown(x,y,s=1,rot=0,gem=RED): return f'<g transform="translate({x} {y}) rotate({rot}) scale({s})"><path d="M-170 40-200-120-105-50 0-170 105-50 200-120 170 40C60 70-60 70-170 40Z" fill="url(#moon)" stroke="#B97F22" stroke-width="8" stroke-linejoin="round"/><path d="M-170 40C-60 70 60 70 170 40L166 78C60 106-60 106-166 78Z" fill="#C98F2A"/><circle cx="-200" cy="-124" r="20" fill="{CREAM}"/><circle cx="0" cy="-176" r="22" fill="{CREAM}"/><circle cx="200" cy="-124" r="20" fill="{CREAM}"/>{f'<path d="M0-50 30-8 0 34-30-8Z" fill="{gem}"/>' if len(gem)>1 else suit(gem,0,-6,40,RED if gem in 'hd' else '#1D2433')}</g>'
def wrap(bg,body,scaled=True):
    if scaled: body=f'<g transform="translate(50 74) scale(.9)">{body}</g>'
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1000 1600" width="1000" height="1600">{defs(bg)}<rect width="1000" height="1600" fill="url(#bg)"/>{body}</svg>'


# --- Bausteine für Personen ---------------------------------------------------
def tunic(f,trim=GOLD,inner=SKIN):
    """Schultern mit rundem Halsausschnitt statt hohem Kragen."""
    return cloak(f)+f'<path d="M400 1108C410 1210 450 1262 500 1262S590 1210 600 1108L560 1090H440Z" fill="{inner}"/><path d="M392 1112C404 1222 448 1276 500 1276S596 1222 608 1112" fill="none" stroke="{trim}" stroke-width="16" stroke-linecap="round"/>'
def face(f='url(#skin)'): return f'<path d="{FACE}" fill="{f}"/>'
def broad(f='url(#skin)'):
    """Breites Gesicht für kräftige Männer."""
    return f'<path d="M326 700H674C684 800 690 880 670 960 646 1040 574 1090 500 1092 426 1090 354 1040 330 960 310 880 316 800 326 700Z" fill="{f}"/>'
def look(iris='#5B8C5A',y=862,dx=0,dy=0,lid=None,w=1):
    """Offene Augen, freundlicher als die Schlitze von `eyes`."""
    o=''
    for x in (432,568):
        o+=f'<path d="M{x-46*w} {y+4}C{x-26*w} {y-34} {x+26*w} {y-34} {x+46*w} {y+4} {x+24*w} {y+30} {x-24*w} {y+30} {x-46*w} {y+4}Z" fill="#FDFCF7"/><circle cx="{x+dx}" cy="{y+dy}" r="21" fill="{iris}"/><circle cx="{x+dx}" cy="{y+dy}" r="10" fill="#1B1530"/><circle cx="{x+dx+7}" cy="{y+dy-8}" r="5" fill="#FFFFFF"/>'
        if lid:o+=f'<path d="M{x-52*w} {y+2}C{x-30*w} {y-44} {x+30*w} {y-44} {x+52*w} {y+2} {x+26*w} {y-16} {x-26*w} {y-16} {x-52*w} {y+2}Z" fill="{lid}"/>'
    return o
def brows(c='#3B2430',tilt=0,y=806,w=15):
    """tilt > 0: streng, tilt < 0: besorgt."""
    return f'<path d="M382 {y-tilt/2+6}C406 {y-16-tilt/4} 448 {y-14+tilt/4} 480 {y+tilt/2+4}M618 {y-tilt/2+6}C594 {y-16-tilt/4} 552 {y-14+tilt/4} 520 {y+tilt/2+4}" stroke="{c}" stroke-width="{w}" fill="none" stroke-linecap="round"/>'
def smile(c='#8E2A35',w=46,y=996,d=26): return f'<path d="M{500-w} {y}C{500-w*.5} {y+d} {500+w*.5} {y+d} {500+w} {y}" stroke="{c}" stroke-width="11" fill="none" stroke-linecap="round"/>'
def bignose(c='#DDAA94',y=950): return f'<path d="M478 {y-90}C474 {y-50} 448 {y-24} 462 {y+2} 476 {y+20} 524 {y+20} 538 {y+2} 552 {y-24} 526 {y-50} 522 {y-90}Z" fill="{c}"/>'
def moustache(c,y=980,s=1): return f'<path transform="translate(500 {y}) scale({s})" d="M0-14C-30-40-80-34-110 14-124 34-150 30-156 14-150 60-100 66-64 42-36 26-14 24 0 12 14 24 36 26 64 42 100 66 150 60 156 14 150 30 124 34 110 14 80-34 30-40 0-14Z" fill="{c}"/>'
def beard(c,l=1200,light=None):
    o=f'<path d="M322 800C312 960 320 1060 380 {l-90} 420 {l-30} 460 {l-10} 500 {l} 540 {l-10} 580 {l-30} 620 {l-90} 680 1060 688 960 678 800 662 880 640 920 596 934 560 916 530 916 500 926 470 916 440 916 404 934 360 920 338 880 322 800Z" fill="{c}"/>'
    if light:o+=f'<path d="M400 1050C410 {l-110} 440 {l-70} 460 {l-50}M600 1050C590 {l-110} 560 {l-70} 540 {l-50}M500 1070V{l-60}" stroke="{light}" stroke-width="11" fill="none" stroke-linecap="round"/>'
    return o
def longhair(c,light,back=None):
    """(hinten, vorne): langes Haar mit Mittelscheitel."""
    b=f'<path d="M500 520C330 520 280 680 290 860 296 1000 240 1100 220 1290H780C760 1100 704 1000 710 860 720 680 670 520 500 520Z" fill="{back or c}"/>'
    f=f'<path d="M500 560C380 560 320 660 318 800 316 960 350 1020 300 1180 380 1110 400 1000 380 900 366 800 410 730 500 700 590 730 634 800 620 900 600 1000 620 1110 700 1180 650 1020 684 960 682 800 680 660 620 560 500 560Z" fill="{c}"/><path d="M352 780C348 920 376 980 350 1080M648 780C652 920 624 980 650 1080M500 580C430 590 390 630 374 690" stroke="{light}" stroke-width="10" fill="none" stroke-linecap="round"/>'
    return b,f
def bob(c,light):
    """Kurzes Haar bis zum Kinn."""
    b=f'<path d="M500 540C340 540 276 680 280 860 282 980 290 1040 330 1080H670C710 1040 718 980 720 860 724 680 660 540 500 540Z" fill="{c}"/>'
    f=f'<path d="M500 556C360 556 310 660 306 830 304 950 316 1020 352 1050 372 960 352 880 372 800 440 790 540 760 590 700 620 740 640 780 638 860 640 950 632 1000 650 1050 686 1020 696 950 694 830 690 660 640 556 500 556Z" fill="{c}"/><path d="M360 720C390 640 440 600 510 592" stroke="{light}" stroke-width="12" fill="none" stroke-linecap="round"/>'
    return b,f
def ears(c='#EBC6B2'): return f'<ellipse cx="338" cy="890" rx="30" ry="48" fill="{c}"/><ellipse cx="662" cy="890" rx="30" ry="48" fill="{c}"/>'
def cheeks(c='#E58E83',y=950,o=.45): return f'<ellipse cx="404" cy="{y}" rx="34" ry="22" fill="{c}" opacity="{o}"/><ellipse cx="596" cy="{y}" rx="34" ry="22" fill="{c}" opacity="{o}"/>'
def at(x,y,body,s=1,r=0): return f'<g transform="translate({x} {y}) rotate({r}) scale({s})">{body}</g>'
def card(k=None,f='#FDFCF7',label=''):
    """Kleine Spielkarte, Mittelpunkt im Ursprung."""
    c=RED if k in ('h','d') else '#1D2433'
    return f'<rect x="-62" y="-90" width="124" height="180" rx="15" fill="{f}" stroke="#1B1530" stroke-width="6"/>'+(suit(k,0,0,38,c) if k else '')
def cardback(): return '<rect x="-62" y="-90" width="124" height="180" rx="15" fill="#FDFCF7" stroke="#1B1530" stroke-width="6"/><rect x="-46" y="-74" width="92" height="148" rx="8" fill="#24508F"/><path d="M-46-74 46 74M46-74-46 74M-46 0 0-74 46 0 0 74Z" stroke="#E9B949" stroke-width="6" fill="none"/>'
def coin(r=50,mark=None): return f'<circle r="{r}" fill="url(#moon)" stroke="#B97F22" stroke-width="{r*.12}"/><circle r="{r*.72}" fill="none" stroke="#C98F2A" stroke-width="{r*.09}"/>'+(suit(mark,0,0,r*.42,'#9A651A') if mark else '')
def lantern(): return '<path d="M-34-96C-34-150 34-150 34-96" fill="none" stroke="#C98F2A" stroke-width="11"/><path d="M-56-96H56L70-66H-70ZM-70 78H70L60 108H-60Z" fill="#C98F2A"/><path d="M-60-66H60V78H-60Z" fill="#FFE9A8"/><path d="M0-44C32 0 34 44 0 66-34 44-32 0 0-44Z" fill="#F08A2C"/><path d="M0 0C16 20 16 44 0 58-16 44-16 20 0 0Z" fill="#FFF3CC"/><path d="M-60-66V78M60-66V78M-22-66V78M22-66V78" stroke="#8A5A24" stroke-width="8"/>'
def waves(y,c1='#2B6E9E',c2='#1C4C78',foam='#CFE8F5'):
    """Meer ab der Höhe y, drei Wellenreihen."""
    def row(yy,off,f,st):
        d=f'M{-400+off} {yy}'+''.join(f'q50 -54 110 -12 q-6 -34 40 -34 q-20 40 50 46' for _ in range(9))
        return f'<path d="{d}V2000H{-400+off}Z" fill="{f}"/><path d="{d}" fill="none" stroke="{st}" stroke-width="9" stroke-linecap="round" stroke-linejoin="round"/>'
    return row(y,0,c1,foam)+row(y+110,-96,c2,'#8FC1DC')+row(y+220,-40,'#143757','#5E93B5')
