"""Zeichnet die kleinen Zeichen (24er Raster) und baut daraus die Schrift."""
import math
import pathops
from fontTools.svgLib.path import parse_path
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
def P(d,t=(1,0,0,1,0,0)):
    p=pathops.Path();parse_path(d,TransformPen(p.getPen(),t));p.simplify(fix_winding=True);return p
def S(d,w,t=(1,0,0,1,0,0)):
    p=pathops.Path();parse_path(d,TransformPen(p.getPen(),t));p.stroke(w,pathops.LineCap.ROUND_CAP,pathops.LineJoin.ROUND_JOIN,4);p.convertConicsToQuads(.02);p.simplify(fix_winding=True);return p
def C(x,y,r,ry=None):
    ry=ry or r;return P(f'M{x-r} {y}A{r} {ry} 0 1 0 {x+r} {y}A{r} {ry} 0 1 0 {x-r} {y}Z')
def U(*a):
    o=a[0]
    for b in a[1:]:o=pathops.op(o,b,pathops.PathOp.UNION)
    return o
def D(a,*b):
    for x in b:a=pathops.op(a,x,pathops.PathOp.DIFFERENCE)
    return a
def rot(deg,cx=12,cy=12):
    a=math.radians(deg);c,s=math.cos(a),math.sin(a);return (c,s,-s,c,cx-c*cx+s*cy,cy-s*cx-c*cy)
def star(x,y,r): return P(f'M{x} {y-r}Q{x+r*.16} {y-r*.16} {x+r} {y}Q{x+r*.16} {y+r*.16} {x} {y+r}Q{x-r*.16} {y+r*.16} {x-r} {y}Q{x-r*.16} {y-r*.16} {x} {y-r}Z')
G={}
sk=(.062,0,0,.056,12,13.2)
skull=D(P('M-150-40C-150-170-80-220 0-220S150-170 150-40C150 10 130 40 118 70 112 96 96 104 78 106L74 160C40 178-40 178-74 160L-78 106C-96 104-112 96-118 70-130 40-150 10-150-40Z',sk),
 C(8.1,12.6,2.6,2.7),C(15.9,12.6,2.6,2.7),P('M0 45-22 90H22Z',sk),S('M10.300 20.500V22.600M13.700 20.500V22.600',1.0))
G['skeleton']=skull
burst='M'+'L'.join(f'{15.2+math.cos(i*math.pi/8)*r:.2f} {8.6+math.sin(i*math.pi/8)*r:.2f}' for i in range(16) for r in [7.9 if i%2==0 else 4.1])+'Z'
G['apprentice']=U(D(P(burst),C(15.2,8.6,1.9)),S('M2.600 21.400 7.800 16.200',3.1))
G['darkMage']=U(*[P(d) for d in ['M6.300 15.200C8 11.800 8.500 8.400 10 5.200 11.300 2.300 14.900 1.100 19.200 4 16.900 3.900 15.500 4.700 15.700 6.500 16 9.600 16.700 12.500 17.900 15.200 14.300 16.600 9.900 16.600 6.300 15.200Z', 'M5.500 16.700C9.700 18.400 14.500 18.400 18.700 16.700 20.900 17.200 22.500 18 23.200 19 21 21.300 17 22.400 12 22.400S3 21.300 .8 19C1.500 18 3.300 17.200 5.500 16.700Z', 'M4.300 5.200 5.250 8.050 8.100 9 5.250 9.950 4.300 12.800 3.350 9.950 .5 9 3.350 8.050Z', 'M20.500 7.200 21.300 9.700 23.800 10.500 21.300 11.300 20.500 13.800 19.700 11.300 17.200 10.500 19.700 9.700Z']])
G['vampire']=D(P('M12 9.200C11.500 8 10.900 7.200 10.300 5.400L9.100 7.400C7 4.800 4 4 .7 5.500 2.700 6.800 3.500 8.800 3.300 12.200 5.200 10.900 6.700 11.900 7.300 14.300 8.900 13 10.900 13.900 12 18.500 13.100 13.900 15.100 13 16.700 14.300 17.300 11.900 18.800 10.900 20.700 12.200 20.500 8.800 21.300 6.800 23.300 5.500 20 4 17 4.800 14.900 7.400L13.700 5.400C13.100 7.200 12.500 8 12 9.200Z'))
G['curseWeaver']=U(C(12,15.6,3.9,4.7),C(12,9.6,2.7),S('M12 1.200V7',1.3),
 S('M9.600 11.500 5.200 8.600 3.600 3.800M9 13.800 4.200 13 1.400 9.800M8.900 16.600 4.600 17.400 2.400 21M14.400 11.500 18.800 8.600 20.400 3.800M15 13.800 19.800 13 22.600 9.800M15.100 16.600 19.400 17.400 21.600 21M9.600 18.700 7.200 22.600M14.400 18.700 16.800 22.600',1.5))
G['warlock']=U(P('M5 8.600 3.800 2.600 8.400 5.200 12 .8 15.600 5.200 20.200 2.600 19 8.600Z'),
 D(P('M5 10.200H19C19.200 16 17.400 19.600 12 23.600 6.600 19.600 4.800 16 5 10.200Z'),P('M6.600 10.200H17.400C17.500 12.900 16.500 14.800 14.600 14.900 13.200 14.900 12.400 14.300 12 13.700 11.600 14.300 10.800 14.900 9.400 14.900 7.500 14.800 6.500 12.900 6.600 10.200Z'),S('M10.800 17H13.200',1.1)),
 C(9.500,12.100,1.0),C(14.500,12.100,1.0))
G['poltergeist']=D(P('M12 1.200C7 1.200 4.600 5 4.600 9.600 4.600 14 4.400 17.600 2.600 21.200 4.200 23 6.400 22.600 7.600 21 8.600 23.200 11 23.400 12.200 21.400 13.400 23.400 15.800 23.200 16.800 21 18 22.600 20 22.800 21.400 21.200 19.600 17.600 19.400 14 19.400 9.600 19.400 5 17 1.200 12 1.200Z'),
 P('M7.200 6.700 11 8.200C10.900 10.700 7.200 10.900 7.200 6.700ZM16.800 6.700 13 8.200C13.100 10.700 16.800 10.900 16.800 6.700Z'),P('M7.600 12.200C10.400 13.400 13.600 13.400 16.400 12.200 16.400 15.700 14.600 17.600 12 17.600S7.600 15.700 7.600 12.200Z'))
mask=D(P('M1 3.200C4.600 1.900 9 2.200 12 3.500 15 2.200 19.400 1.900 23 3.200 23.400 8 20.400 11 16.600 10.300 14.300 9.900 13.600 7.900 12 7.900S9.700 9.900 7.400 10.300C3.600 11 .6 8 1 3.200Z'),P('M4 5.700C6 4.500 8.700 4.900 9.700 6.600 8.200 7.900 5.200 7.800 4 5.700ZM20 5.700C18 4.500 15.300 4.900 14.300 6.600 15.800 7.900 18.800 7.800 20 5.700Z'))
m2=pathops.Path();mask.draw(TransformPen(m2.getPen(),rot(180)))
G['doppelganger']=U(mask,m2)
hornL='M8.200 7.200C5.800 3.200 1.400 4.800 1.700 9.400 2 13 5.600 13.200 5.500 10.600'
G['necromancer']=U(D(P('M12 3.600C9 3.600 7.300 5.600 7.500 8.600 7.700 11 9 11.800 9.300 13.700L10 20.500C10.300 23 13.700 23 14 20.500L14.700 13.700C15 11.800 16.300 11 16.500 8.600 16.700 5.600 15 3.600 12 3.600Z'),P('M8.500 8.800C9.300 7.900 11 8.500 11.300 10.900 10.300 11.700 8.700 10.900 8.500 8.800ZM15.500 8.800C14.700 7.900 13 8.500 12.700 10.900 13.700 11.700 15.300 10.900 15.500 8.800Z'),S('M11.300 18V20M12.700 18V20',.8)),
 S(hornL,2.300),S(hornL,2.300,(-1,0,0,1,24,0)))
G['willOWisp']=D(P('M13.600 .8C14 4.800 20.200 7.900 20.200 15 20.200 20.100 16.700 23.300 12 23.300S3.800 20.100 3.800 15C3.800 11.300 6.200 9.600 6.500 5.600 8.200 6.600 8.900 7.900 9.100 9.500 11.100 7.500 11.700 3.700 13.600 .8Z'),
 P('M7 12.900 11 14.500C10.800 16.900 7.200 16.700 7 12.900ZM17 12.900 13 14.500C13.200 16.900 16.800 16.700 17 12.900Z'),P('M7.900 18.200C10.500 19.500 13.500 19.500 16.100 18.200 15.400 21.700 8.600 21.700 7.900 18.200Z'))
ring=S('M1.900 12A10.100 10.100 0 1 0 22.100 12A10.100 10.100 0 1 0 1.900 12Z',1.8)
G['ward']=U(ring,S('M12 3.800 20.200 12 12 20.200 3.800 12Z',1.5),S('M6.200 6.200H17.800V17.800H6.200Z',1.5) if 0 else C(12,12,2.9))
G['reaper']=U(S('M20.200 22.400 17.600 1.900',2.0),P('M17.200 2C11 .1 4 2.200 .7 10.600 5.800 6 11.600 5.500 18 7.500Z'),S('M16.200 14.300 19 14',1.8))
def svg(p):
    q=SVGPathPen(None,ntos=lambda v:f'{v:.2f}'.rstrip('0').rstrip('.'));p.draw(q);return q.getCommands()
def font(out,names,family='KroneZeichen',start=0xE900):
    order=['.notdef']+names;gl={'.notdef':TTGlyphPen(None).glyph()}
    for n in names:
        t=TTGlyphPen(None)
        # 24er Raster auf 960 Einheiten, y nach oben
        G[n].draw(TransformPen(Cu2QuPen(t,1.0,reverse_direction=True),(40,0,0,-40,0,960)))
        gl[n]=t.glyph()
    fb=FontBuilder(960,isTTF=True);fb.setupGlyphOrder(order);fb.setupCharacterMap({start+i:n for i,n in enumerate(names)})
    fb.setupGlyf(gl);fb.setupHorizontalMetrics({n:(960,gl[n].xMin if hasattr(gl[n],'xMin') else 0) for n in order})
    fb.setupHorizontalHeader(ascent=960,descent=0);fb.setupNameTable({'familyName':family,'styleName':'Regular'});fb.setupOS2(sTypoAscender=960,sTypoDescender=0,sTypoLineGap=0,usWinAscent=960,usWinDescent=0);fb.setupPost()
    fb.font['head'].created=fb.font['head'].modified=0;fb.font.recalcTimestamp=False
    fb.save(out)
