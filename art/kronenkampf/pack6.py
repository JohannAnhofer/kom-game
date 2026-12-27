"""Pack 6: Orte und die Leute, die dort leben. Orte stehen auf einem Hügel vor dem Mond."""
from style import *
F={}
STONE='#8C93B5';STONE2='#666E95';STONE3='#454C73';WOOD='#7A4A24';WOOD2='#54301A';PLASTER='#F1E2C2'
def rect(x,y,w,h,f,r=0,extra=''): return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{r}" fill="{f}" {extra}/>'
def hill(y,f,g): return f'<path d="M-80 {y+90}C160 {y-30} 380 {y-20} 540 {y+10} 740 {y+40} 900 {y} 1080 {y+70}V1800H-80Z" fill="{f}"/><path d="M-80 {y+260}C200 {y+130} 480 {y+230} 700 {y+170} 860 {y+130} 980 {y+170} 1080 {y+210}V1800H-80Z" fill="{g}"/>'
def path(y,c='#C9A570',top=70,bottom=330): return f'<path d="M{500-top} {y}H{500+top}C{500+top+20} {y+140} {500+bottom-60} {y+260} {500+bottom} 1800H{500-bottom}C{500-bottom+60} {y+260} {500-top-20} {y+140} {500-top} {y}Z" fill="{c}"/>'
def bricks(x,y,w,h,c=STONE3,step=62,o=.55):
    """Fugen im Mauerverband."""
    d='';row=0;yy=y+step
    while yy<y+h-6:
        d+=f'M{x} {yy}H{x+w}';xx=x+(step if row%2 else step*1.7)
        while xx<x+w-8:d+=f'M{xx:.0f} {yy-step}V{yy}';xx+=step*1.7
        yy+=step;row+=1
    return f'<path d="{d}" stroke="{c}" stroke-width="7" fill="none" opacity="{o}" stroke-linecap="round"/>'
def battlements(x,y,w,n,f,h=60,gap=.42):
    u=w/(n+(n-1)*gap);return ''.join(rect(round(x+i*u*(1+gap)),y-h,round(u),h+4,f,6) for i in range(n))
def tower(x,y,w,h,f=STONE,dark=STONE2,n=3):
    b=20
    return rect(x,y,w,h,f)+rect(x+w*.66,y,w*.34,h,dark)+bricks(x,y+50,w,h-50)+rect(x-b,y-30,w+2*b,66,f,8)+battlements(x-b,y-30,w+2*b,n,f)
def slit(x,y,s=1,f='#1B1530'): return f'<path transform="translate({x} {y}) scale({s})" d="M-20 60V-30C-20-60 20-60 20-30V60Z" fill="{f}"/>'
def lit(x,y,w=90,h=120,frame=WOOD2,arch=False):
    """Erleuchtetes Fenster."""
    d=f'M{x-w/2} {y+h/2}V{y-h/2+(w/2 if arch else 0)}'+(f'A{w/2} {w/2} 0 0 1 {x+w/2} {y-h/2+w/2}' if arch else f'H{x+w/2}')+f'V{y+h/2}Z'
    return f'<path d="{d}" fill="#FFD873" stroke="{frame}" stroke-width="16" stroke-linejoin="round"/><path d="M{x} {y-h/2}V{y+h/2}M{x-w/2} {y}H{x+w/2}" stroke="{frame}" stroke-width="10"/>'
def flame(x,y,s=1): return at(x,y,glow(0,-40,170)+'<path d="M0-140C44-80 62-40 44 0 30 30-30 30-44 0-62-40-20-60 0-140Z" fill="#F08A2C"/><path d="M4-76C26-40 30-20 20 4 12 18-14 18-20 2-26-24-6-36 4-76Z" fill="#FFE9A8"/>',s)
def torch(x,y,s=1): return at(x,y,'<path d="M-16 20H16L10 190H-10Z" fill="#54301A"/><path d="M-34 0H34L22 46H-22Z" fill="#C98F2A"/>'+flame(0,0),s)
def flag(x,y,c=RED,s=1,flip=False,k=None): return f'<g transform="translate({x} {y}) scale({-s if flip else s} {s})"><path d="M0 0V-260" stroke="{WOOD2}" stroke-width="16" stroke-linecap="round"/><path d="M6-252C70-286 110-220 200-250L160-190 206-134C116-108 70-170 6-138Z" fill="{c}"/><circle cy="-268" r="17" fill="{GOLD}"/>{suit(k,80,-194,32,CREAM) if k else ""}</g>'
def tree(x,y,s=1,c='#24553F',d='#173B31'): return at(x,y,f'<path d="M-16 0H16V60H-16Z" fill="{WOOD2}"/><path d="M0-330 90-190H50L120-80H70L140 20H-140L-70-80H-120L-50-190H-90Z" fill="{c}"/><path d="M0-330 90-190H50L120-80H70L140 20H0Z" fill="{d}"/>',s)

# Turnierplatz
lance=lambda c:f'<path d="M-13 620-9-560H9L13 620Z" fill="{CREAM}"/><path d="M-12 540 12 500M-12 420 12 380M-11 300 11 260M-10 60 10 20M-10-60 10-100M-10-180 10-220" stroke="{c}" stroke-width="24"/><path d="M-22-556H22L0-650Z" fill="#DDE1EE"/><path d="M-70 210H70L26 130H-26Z" fill="{GOLD}"/><path d="M12-530C90-560 130-490 210-520L176-460 214-400C130-380 90-440 12-410Z" fill="{c}"/>'
stripes=''.join(f'<path d="M500 340L{180+i*128} 760H{244+i*128}Z" fill="#24508F"/>' for i in range(5))
wall=''.join(f'<path d="M{230+i*108} 770H{284+i*108}V1240H{230+i*108-(10 if i<2 else -10 if i>2 else 0)}Z" fill="#24508F"/>' for i in range(5))
F['tiltyard']=('red',moon()+hill(1080,'#2F6B45','#1F4B33')+flag(500,350,'#8E1A28',1.0,k='h')
 +f'<path d="M210 760H790L820 1240H180Z" fill="{CREAM}"/>{wall}<path d="M560 760H790L820 1240H600Z" fill="#17294F" opacity=".28"/><path d="M430 1240C440 1050 470 900 500 820 530 900 560 1050 570 1240Z" fill="#430D1C"/><path d="M500 820C450 900 420 1000 360 1060M500 820C550 900 580 1000 640 1060" stroke="{GOLD}" stroke-width="13" fill="none" stroke-linecap="round"/>'
 +f'<path d="M500 340C400 520 270 660 150 740L170 780H830L850 740C730 660 600 520 500 340Z" fill="{CREAM}"/><clipPath id="t6"><path d="M500 340C400 520 270 660 150 740L170 780H830L850 740C730 660 600 520 500 340Z"/></clipPath><g clip-path="url(#t6)">{stripes}<path d="M500 340 620 800H900V640Z" fill="#17294F" opacity=".25"/></g>'
 +'<path d="M150 740H850'+''.join(f'A50 50 0 0 1 {850-100*(i+1)} 740' for i in range(7))+f'Z" fill="{GOLD}"/>'
 +at(500,1000,lance('#24508F'),.98,-36)+at(500,1000,lance(RED),.98,36)
 +f'<path d="M500 860C560 900 640 914 700 906 712 1090 640 1230 500 1300 360 1230 288 1090 300 906 360 914 440 900 500 860Z" fill="{RED}" stroke="{GOLD}" stroke-width="22" stroke-linejoin="round"/>'+suit('h',500,1086,100,CREAM)
 +f'<path d="M-80 1420H1080V1800H-80Z" fill="{CREAM}"/>'+''.join(f'<path d="M{x} 1420H{x+110}L{x+50} 1800H{x-60}Z" fill="{RED}"/>' for x in range(-60,1100,220))+rect(-80,1390,1160,52,GOLD,10)+''.join(f'<circle cx="{x}" cy="1416" r="13" fill="#8A5A18"/>' for x in range(60,1000,176)))
# Feenhain
leaf=lambda x,y,r,c:f'<circle cx="{x}" cy="{y}" r="{r}" fill="{c}"/>'
def fairy(x,y,s=1,r=0): return at(x,y,glow(0,0,150)+'<g fill="#E9FBFF" opacity=".88"><path d="M0-6C-30-80-100-90-110-50-112-16-50 6 0 6ZM0-6C30-80 100-90 110-50 112-16 50 6 0 6ZM0 4C-34 20-70 50-54 76-34 88-6 40 0 14ZM0 4C34 20 70 50 54 76 34 88 6 40 0 14Z"/></g><circle cy="-34" r="20" fill="#F6DCC8"/><path d="M-20-36C-20-66 20-66 20-36 10-46-10-46-20-36Z" fill="#C98A3A"/><path d="M0-16C20 10 24 40 18 60H-18C-24 40-20 10 0-16Z" fill="#E86A8A"/><path d="M-8 60V90M8 60V90" stroke="#F6DCC8" stroke-width="9" stroke-linecap="round"/>',s,r)
def mushroom(x,y,s=1): return at(x,y,f'<path d="M-26 0C-20 50-26 90-34 116H34C26 90 20 50 26 0Z" fill="{PLASTER}"/><path d="M-96 6C-90-90 90-90 96 6 50 26-50 26-96 6Z" fill="{RED}"/><g fill="#FDFCF7"><circle cx="-44" cy="-26" r="14"/><circle cx="8" cy="-46" r="17"/><circle cx="52" cy="-18" r="12"/></g>',s)
F['fairyGrove']=('red',moon()+hill(1160,'#2F6B45','#1F4B33')
 +''.join(leaf(*a,'#1D5A3A') for a in ((190,560,170),(330,360,180),(540,280,190),(730,390,180),(830,590,160),(500,560,260),(270,720,130),(740,740,130)))
 +f'<path d="M400 1250C440 1100 420 940 380 850 330 790 270 760 220 740L250 690C330 710 390 750 430 800 440 700 430 600 400 520L460 500C490 580 500 660 505 740 530 650 570 580 620 530L670 570C610 640 590 720 585 790 630 750 690 720 760 710L780 760C700 790 640 830 610 890 580 990 580 1110 640 1250 680 1290 740 1320 790 1330H210C290 1320 360 1290 400 1250Z" fill="{WOOD}"/><path d="M505 740C530 650 570 580 620 530L670 570C610 640 590 720 585 790 630 750 690 720 760 710L780 760C700 790 640 830 610 890 580 990 580 1110 640 1250 680 1290 740 1320 790 1330H560C540 1100 560 900 505 740Z" fill="{WOOD2}"/>'
 +''.join(leaf(*a,'#2F8550') for a in ((200,500,120),(340,300,130),(550,230,140),(740,340,125),(820,540,105),(440,430,130),(630,440,120)))
 +''.join(leaf(*a,'#4DA868') for a in ((180,460,64),(320,250,74),(520,180,80),(720,290,64),(430,390,60),(800,490,50)))
 +'<path d="M430 1290V1130C430 1040 570 1040 570 1130V1290Z" fill="#FFD873" stroke="#3A2010" stroke-width="18"/><path d="M500 1064V1290" stroke="#3A2010" stroke-width="9"/><circle cx="476" cy="1190" r="10" fill="#3A2010"/>'
 +''.join(f'<path d="M{x} {y}V{y+90}" stroke="#3A2010" stroke-width="7"/>'+at(x,y+140,glow(0,0,130)+lantern(),.5) for x,y in ((270,730),(740,740),(620,620)))
 +path(1290,'#C9A570',66,210)+mushroom(180,1370,1.15)+mushroom(310,1450,.75)+mushroom(850,1400,1)
 +fairy(180,1050,1.05,-12)+fairy(830,1010,1.15,14)+fairy(400,640,.72,8)+star(300,900,.3)+star(700,1000,.26)+star(100,820,.24)+star(900,850,.3))
# Stadtmauer
F['cityWall']=('black',moon()+hill(1160,'#2F5A45','#1F4033')
 +rect(-80,820,1160,520,STONE)+bricks(-80,820,1160,520)+rect(-80,790,1160,56,STONE2,6)+battlements(-80,790,1160,9,STONE,74)
 +tower(60,600,220,760)+tower(720,600,220,760)
 +rect(320,560,360,800,STONE)+rect(560,560,120,800,STONE2)+bricks(320,600,360,760)+rect(290,520,420,70,STONE,8)+battlements(290,520,420,4,STONE,70)
 +f'<path d="M380 1360V1070C380 910 620 910 620 1070V1360Z" fill="#17112B" stroke="{STONE3}" stroke-width="26"/><path d="M430 950V1230M500 926V1250M570 950V1230M384 1030H616M382 1120H618M382 1200H618" stroke="{GOLD}" stroke-width="16"/><path d="M414 1226H446L430 1270ZM484 1246H516L500 1290ZM554 1226H586L570 1270Z" fill="{GOLD}"/>'
 +f'<path d="M400 650H600V800L500 880 400 800Z" fill="#24508F" stroke="{GOLD}" stroke-width="14" stroke-linejoin="round"/>'+suit('c',500,744,62,CREAM)
 +slit(150,760)+slit(810,760)+slit(150,1000)+slit(810,1000)+torch(330,1130,.8)+torch(670,1130,.8)
 +flag(170,510,RED,.95)+flag(830,510,RED,.95,True)+path(1360,'#B79A6A',122,320))
# Kaserne
def soldier(x,y,s,c):
    return at(x,y,f'<path d="M150-330V700" stroke="{WOOD2}" stroke-width="20"/><path d="M150-460 184-350 150-300 116-350Z" fill="#DDE1EE"/><path d="M150-460 184-350 150-300Z" fill="#9BA3C2"/><path d="M-190 700C-180 330-140 230-60 200H60C140 230 180 330 190 700Z" fill="{c}"/><path d="M-70 196C-40 260 40 260 70 196L60 150H-60Z" fill="#6A7196"/><path d="M-90 60C-90 160-40 214 0 226 40 214 90 160 90 60Z" fill="#F6DCC8"/><path d="M-60 84C-44 66-24 70-16 90-32 100-50 98-60 84ZM60 84C44 66 24 70 16 90 32 100 50 98 60 84Z" fill="#1B1530"/><path d="M-28 176H28" stroke="#8E2A35" stroke-width="9" stroke-linecap="round"/><path d="M-116 70C-126-70-70-140 0-140S126-70 116 70C70 40-70 40-116 70Z" fill="#DDE1EE"/><path d="M0-140C70-140 126-70 116 70 90 54 50 46 0 46Z" fill="#9BA3C2"/><path d="M-14 40H14V150L0 166-14 150Z" fill="#9BA3C2"/><path d="M-14-150C-60-200-20-280 60-270 30-240 50-200 14-150Z" fill="{RED}"/><path d="M-130 330C-90 350-40 350 0 330 6 470-40 560-65 584-100 550-140 470-130 330Z" fill="#24508F" stroke="{GOLD}" stroke-width="13"/>'+suit('s',-65,436,40,CREAM),s)
F['barracks']=('black',moon()+hill(1100,'#2F5A45','#1F4033')
 +rect(130,640,740,620,PLASTER)+rect(600,640,270,620,'#D8C296')
 +f'<path d="M130 660H870M130 900H870M150 640V1260M850 640V1260M330 640V900M670 640V900M150 900 330 660M850 900 670 660" stroke="{WOOD2}" stroke-width="34"/>'
 +f'<path d="M60 660 250 330H750L940 660Z" fill="#7A1F2E"/><path d="M500 330H750L940 660H560Z" fill="#5A1422"/><path d="M210 400H790M170 470H830M130 540H870M90 610H910" stroke="#430D1C" stroke-width="9" opacity=".7"/>'
 +lit(240,780,84,110)+lit(760,780,84,110)
 +at(500,776,f'<path d="M-100-96H100V40L0 116-100 40Z" fill="#24508F" stroke="{GOLD}" stroke-width="14"/><path d="M-54 40 46-66M54 40-46-66" stroke="#DDE1EE" stroke-width="18" stroke-linecap="round"/><path d="M-66 10-24 52M66 10 24 52" stroke="{GOLD}" stroke-width="15" stroke-linecap="round"/>')
 +flag(300,336,RED,.8,True)+flag(700,336,RED,.8)
 +soldier(210,1130,.92,'#6E1D2B')+soldier(760,1130,.92,'#6E1D2B')+soldier(485,1200,1.1,'#8E1A28'))
# Eilbotin
b,f=longhair('#B4552A','#E08A4E','#8C3D1C')
F['courier']=('red',moon()+f'<g stroke="{CREAM}" stroke-width="16" stroke-linecap="round" opacity=".55"><path d="M-20 560H130M-40 660H90M890 520H1040M920 640H1060M-30 1010H110"/></g>'
 +b+'<path d="M640 1120C780 1100 860 1000 1040 1010 980 1060 960 1090 1030 1140 900 1130 800 1230 640 1230Z" fill="#E9B949"/>'
 +cloak('#2C6E7A')+neck()+face()+look('#4A8C6A',862)+brows('#8C3D1C',-8,804)+nose()+cheeks()+smile('#A8303F',50,994,34)+f
 +f'<path d="M300 700C290 560 380 470 520 470 660 470 730 560 716 700 600 640 420 640 300 700Z" fill="#24508F"/><path d="M300 700C420 640 600 640 716 700 800 690 860 720 880 770 740 740 420 720 270 770 260 730 270 710 300 700Z" fill="#17366A"/><path d="M690 640C740 480 860 400 960 390 960 500 860 620 720 660Z" fill="#FDFCF7"/><path d="M706 650C770 560 850 470 940 410" stroke="#C9CEDF" stroke-width="10" fill="none" stroke-linecap="round"/><circle cx="690" cy="654" r="26" fill="{GOLD}"/>'
 +'<path d="M330 1090C400 1170 600 1170 670 1090L710 1170C600 1260 400 1260 290 1170Z" fill="#E9B949"/>'
 +'<path d="M250 1210 720 1740" stroke="#54301A" stroke-width="46"/><path d="M560 1430H960V1760H560Z" fill="#8A5A34"/><path d="M540 1410H980V1540L760 1630 540 1540Z" fill="#A8703F" stroke="#54301A" stroke-width="11"/><circle cx="760" cy="1590" r="30" fill="#E9B949" stroke="#8A5A18" stroke-width="8"/>'
 +at(690,1390,'<path d="M-100-70H100V70H-100Z" fill="#F1E2C2" stroke="#8A7A66" stroke-width="7"/><path d="M-100-70 0 10 100-70" fill="none" stroke="#8A7A66" stroke-width="7"/>',.9,14)+rect(556,1440,410,60,'#A8703F')
 +at(236,1130,'<path d="M-160-110H160V110H-160Z" fill="#FDFCF7" stroke="#C9B48A" stroke-width="9"/><path d="M-160-110 0 30 160-110M-160 110-40-6M160 110 40-6" fill="none" stroke="#C9B48A" stroke-width="9"/><circle cy="26" r="50" fill="#C1272D"/>'+suit('h',0,28,26,CREAM),1.05,-12)+fist(250,1300,sl='#1F5560'))
# Köchin
b,f=bob('#7A4A24','#B47A44')
F['cook']=('red',moon()+b+cloak('#FDFCF7')+'<path d="M600 1110C780 1160 960 1290 990 1740H640Z" fill="#DCD6E8"/>'+neck()+face()+look('#5C4630',862)+brows('#54301A',-10,806,16)+nose()+cheeks('#E5705F',950,.55)+smile('#A8303F',58,992,40)+f
 +'<path d="M316 690C200 660 190 520 300 480 300 370 440 320 510 390 590 310 730 360 720 480 830 510 820 670 690 690Z" fill="#FDFCF7"/><path d="M560 380C640 330 730 380 720 480 830 510 820 670 690 690H600C660 600 640 460 560 380Z" fill="#DCD6E8"/><path d="M380 470C400 540 400 600 390 660M620 470C600 540 600 600 610 660M500 460V660" stroke="#C9C3DC" stroke-width="10" fill="none" stroke-linecap="round"/><path d="M312 660C420 690 580 690 694 660L690 750C580 780 420 780 318 750Z" fill="#F4F0FF" stroke="#C9C3DC" stroke-width="7"/>'
 +'<path d="M350 1090C420 1150 580 1150 650 1090L690 1160C600 1240 400 1240 310 1160Z" fill="#C1272D"/><path d="M480 1190 400 1330 470 1320 520 1210ZM520 1190 610 1320 540 1330 490 1210Z" fill="#9E1C24"/>'
+'<path d="M870 760 800 1180" stroke="#A8703F" stroke-width="30" stroke-linecap="round"/><path d="M800 640C790 760 930 790 960 680Z" fill="#DDE1EE" stroke="#6A7196" stroke-width="10"/>'+fist(810,1210,True,sl='#DCD6E8')
 # Topf mit Karten
 +'<g fill="none" stroke="#FFFFFF" stroke-width="26" stroke-linecap="round" opacity=".45"><path d="M250 1230C210 1170 290 1130 250 1060M760 1240C800 1180 730 1140 770 1070"/></g>'
 +at(400,1370,card('s'),1.15,-18)+at(520,1340,card('h'),1.15,2)+at(640,1375,card('c'),1.15,20)
 +'<ellipse cx="510" cy="1450" rx="330" ry="66" fill="#2B2F4A"/><path d="M180 1450C180 1520 840 1520 840 1450L810 1800H210Z" fill="#4A5078"/><path d="M640 1498C760 1490 840 1475 840 1450L810 1800H650Z" fill="#33385A"/><path d="M180 1450C180 1520 840 1520 840 1450" fill="none" stroke="#8C93B5" stroke-width="20"/><path d="M190 1560C110 1550 110 1650 200 1650M830 1560C910 1550 910 1650 820 1650" fill="none" stroke="#8C93B5" stroke-width="26"/>')
# Schatzkammer
F['treasury']=('black',rect(-60,-100,1120,1900,'#2A3158')+bricks(-60,-100,1120,1900,'#161B38',110,.8)
 +'<path d="M130 1340V640C130 130 870 130 870 640V1340Z" fill="#454C73"/><path d="M190 1340V640C190 210 810 210 810 640V1340Z" fill="#1B1530"/>'+glow(500,900,620)+glow(500,1050,420)
 +''.join(f'<path d="M500 740 {500+x} {740+y} {500+x2} {740+y2}Z" fill="#FFE9A8" opacity=".16"/>' for x,y,x2,y2 in ((-300,-160,-240,-300),(-120,-390,20,-420),(160,-380,260,-290),(310,-130,320,20),(-320,40,-310,170)))
 +'<path d="M810 640C810 420 780 330 700 280L930 170C1040 330 1040 480 1040 640V1450L810 1340Z" fill="#7A4A24"/><path d="M826 560 1040 470V570L826 640ZM826 1100 1040 1160V1270L826 1190Z" fill="#C98F2A"/><path d="M900 250 910 1390M970 200 980 1420" stroke="#54301A" stroke-width="11"/><circle cx="880" cy="870" r="42" fill="none" stroke="#E9B949" stroke-width="20"/>'
 +crown(500,640,1.0,-4,'c')+star(300,560,.4)+star(690,480,.36)+star(720,800,.3)
 +'<path d="M-60 1420C100 1240 180 1290 270 1200 360 1130 430 1160 500 1110 580 1150 640 1130 720 1200 810 1280 900 1250 1060 1420V1800H-60Z" fill="#C98F2A"/>'
 +''.join(at(x,y,coin(46),1,r) for x,y,r in ((90,1370,0),(200,1290,0),(300,1210,0),(800,1290,0),(910,1370,0),(710,1220,0),(150,1450,0),(850,1450,0),(60,1530,0),(940,1530,0),(220,1540,0),(780,1540,0)))
 +'<path d="M250 1120C250 960 750 960 750 1120V1200H250Z" fill="#8A4B24"/><path d="M250 1120C250 960 750 960 750 1120V1140H250Z" fill="#A8602F"/><path d="M340 1010V1200M660 1010V1200" stroke="#E9B949" stroke-width="34"/><path d="M250 1190H750V1240H250Z" fill="#1B1530"/>'
 +at(390,1190,card('d'),.95,-16)+at(500,1170,card('s'),.95,0)+at(610,1190,card('h'),.95,16)
 +'<path d="M230 1230H770V1500H230Z" fill="#8A4B24"/><path d="M560 1230H770V1500H560Z" fill="#6E381A"/><path d="M230 1230H770V1276H230ZM230 1456H770V1500H230ZM330 1230H372V1500H330ZM628 1230H670V1500H628Z" fill="#E9B949"/><path d="M440 1260H560V1360L500 1410 440 1360Z" fill="#F3C75A" stroke="#8A5A18" stroke-width="9"/><circle cx="500" cy="1314" r="18" fill="#1B1530"/><path d="M490 1314H510L516 1360H484Z" fill="#1B1530"/>'
 +''.join(at(x,y,coin(50)) for x,y in ((330,1560),(460,1580),(600,1570),(710,1600),(140,1620),(860,1610),(400,1660),(540,1680))))
# Kloster
F['monastery']=('black',moon('pale','#A9A2DC')+tree(60,1200,1.1)+tree(940,1210,1.15)+hill(1130,'#2F5A45','#1F4033')
 # Schiff
 +rect(420,820,440,460,'#D9D2C0')+rect(420,820,440,460,STONE2,0,'opacity=".18"')+'<path d="M380 840 500 600H800L900 840Z" fill="#7A3A2E"/><path d="M470 660H824M440 720H850M410 780H876" stroke="#54241C" stroke-width="9" opacity=".8"/>'
 +''.join(lit(x,1010,72,180,'#5A5470',True) for x in (590,700,810))
 # Turm
 +rect(170,500,280,780,'#F1E9D8')+rect(350,500,100,780,'#CFC6D6')+bricks(170,560,280,720,'#A79FB8',70,.5)+rect(150,480,320,46,'#8A5A34',6)+'<path d="M140 490 310 150 480 490Z" fill="#7A3A2E"/><path d="M310 150 480 490H340Z" fill="#5A261E"/><path d="M310 150V90" stroke="#E9B949" stroke-width="13" stroke-linecap="round"/><circle cx="310" cy="80" r="20" fill="#E9B949"/>'
 +'<path d="M230 760V650C230 540 390 540 390 650V760Z" fill="#241B3E"/>'+at(310,690,'<path d="M0-90C46-86 50-30 56 10L78 46H-78L-56 10C-50-30-46-86 0-90Z" fill="url(#moon)" stroke="#8A5A18" stroke-width="7"/><circle cy="58" r="17" fill="#8A5A18"/>',.86)
 +'<g fill="none" stroke="#FFE9A8" stroke-width="13" stroke-linecap="round" opacity=".85"><path d="M130 620C100 660 100 710 130 750M70 590C24 650 24 720 70 780M494 620C520 650 526 700 500 740"/></g>'
 # Rosette und Tor
 +'<circle cx="310" cy="890" r="76" fill="#24508F" stroke="#5A5470" stroke-width="14"/>'+''.join(at(310,890,'<path d="M0-8C-24-30-20-60 0-68 20-60 24-30 0-8Z" fill="%s"/>'%('#E9B949' if i%2 else '#E86A8A'),1,i*60) for i in range(6))+'<circle cx="310" cy="890" r="15" fill="#FFE9A8"/>'
 +'<path d="M230 1290V1110C230 1000 390 1000 390 1110V1290Z" fill="#7A4A24" stroke="#5A5470" stroke-width="18"/><path d="M310 1030V1290" stroke="#54301A" stroke-width="10"/><circle cx="290" cy="1170" r="10" fill="#E9B949"/><circle cx="330" cy="1170" r="10" fill="#E9B949"/>'
 +'<path d="M230 1290H390C420 1420 560 1500 660 1800H200C260 1600 220 1420 230 1290Z" fill="#B79A6A"/>'
 # Mönch mit Laterne
 +at(690,1260,'<path d="M-150 560C-140 200-90 40-50 0H50C90 40 140 200 150 560Z" fill="#6B4A2E"/><path d="M20 0H50C90 40 140 200 150 560H40Z" fill="#54381F"/><path d="M-84 40C-110-90-60-170 0-190 60-170 110-90 84 40 40 80-40 80-84 40Z" fill="#7A5636"/><path d="M-50 10C-60-70-30-116 0-120 30-116 60-70 50 10 30 46-30 46-50 10Z" fill="#17101F"/><circle cx="-18" cy="-36" r="8" fill="#FFE9A8"/><circle cx="18" cy="-36" r="8" fill="#FFE9A8"/><path d="M-100 184C-50 206 50 206 100 184" stroke="#F1E6CB" stroke-width="16" fill="none"/><path d="M-30 200C-44 240-40 280-50 320M-22 200C-16 240-24 260-16 296" stroke="#F1E6CB" stroke-width="12" stroke-linecap="round" fill="none"/>',1.02)
 +glow(530,1380,210)+at(530,1400,lantern(),.72)+'<path d="M530 1320C560 1300 590 1310 620 1330" stroke="#6B4A2E" stroke-width="40" stroke-linecap="round" fill="none"/>'+star(860,330,.4)+star(700,220,.28)+star(110,340,.3))
# Poststation
horn=f'<path d="M-150 10C-150-110 40-110 40 10S-150 130-150 10Z" fill="none" stroke="{GOLD}" stroke-width="34"/><path d="M-60 90C20 100 90 80 170 130L200 40C120 50 80 40 20 62Z" fill="{GOLD}"/><ellipse cx="190" cy="86" rx="22" ry="54" transform="rotate(12 190 86)" fill="#8A5A18"/><path d="M-140-40-190-90" stroke="{GOLD}" stroke-width="24" stroke-linecap="round"/><path d="M-70 96-84 150M-40 96-40 156" stroke="{RED}" stroke-width="13" stroke-linecap="round"/>'
wheel=lambda r:f'<circle r="{r}" fill="none" stroke="{WOOD2}" stroke-width="{r*.2:.0f}"/>'+''.join(f'<path d="M0 0V{-r}" stroke="#A8703F" stroke-width="{r*.11:.0f}" transform="rotate({i*45})"/>' for i in range(8))+f'<circle r="{r*1.02:.0f}" fill="none" stroke="#DDE1EE" stroke-width="{r*.05:.0f}"/><circle r="{r*.24:.0f}" fill="{GOLD}" stroke="#8A5A18" stroke-width="7"/>'
F['postStation']=('red',moon()+hill(1120,'#2F6B45','#1F4B33')
 +rect(110,700,780,560,PLASTER)+rect(640,700,250,560,'#D8C296')+f'<path d="M110 720H890M126 700V1260M874 700V1260M110 960H890M330 700V960M670 700V960M126 960 330 720M874 960 670 720" stroke="{WOOD2}" stroke-width="32"/>'
 +'<path d="M40 730 220 390H780L960 730Z" fill="#24508F"/><path d="M520 390H780L960 730H590Z" fill="#17366A"/><path d="M186 460H814M150 526H850M112 592H888M76 660H924" stroke="#0F2650" stroke-width="9" opacity=".7"/>'+rect(640,300,90,180,STONE2)+rect(626,280,118,40,STONE3,6)
 +'<g fill="#FFFFFF" opacity=".28"><circle cx="700" cy="230" r="44"/><circle cx="750" cy="160" r="56"/><circle cx="830" cy="90" r="66"/></g>'
 +lit(230,1090,100,150)+lit(780,1090,100,150)
 +at(500,828,f'<ellipse rx="164" ry="122" fill="{RED}" stroke="{GOLD}" stroke-width="16"/>'+at(-6,-4,horn.replace(RED,CREAM),.58))
 # Kutsche
 +f'<path d="M210 1060C330 1040 660 1040 780 1060L740 1360C640 1400 350 1400 250 1360Z" fill="#8E1A28"/><path d="M540 1046C640 1046 720 1050 780 1060L740 1360C680 1384 600 1392 540 1392Z" fill="#6A1020"/><path d="M196 1064C330 1030 660 1030 794 1064" stroke="{GOLD}" stroke-width="24" fill="none" stroke-linecap="round"/><path d="M250 1360C350 1400 640 1400 740 1360" stroke="{GOLD}" stroke-width="16" fill="none"/>'
 +f'<path d="M420 1090H580V1376C530 1384 470 1384 420 1376Z" fill="#B3142B" stroke="{GOLD}" stroke-width="10"/><path d="M446 1116H554V1216H446Z" fill="#FFD873" stroke="{WOOD2}" stroke-width="9"/>'+suit('h',500,1290,34,CREAM)
 +'<path d="M280 1116H380V1210H292ZM620 1116H720L708 1210H620Z" fill="#FFD873" stroke="#54301A" stroke-width="9"/>'
 +rect(300,960,150,86,'#8A5A34',10,'stroke="#54301A" stroke-width="8"')+rect(470,930,170,116,'#A8703F',10,'stroke="#54301A" stroke-width="8"')+'<path d="M555 930V1046M375 960V1046" stroke="#E9B949" stroke-width="13"/>'
 +at(300,1450,wheel(150))+at(710,1450,wheel(150))+at(180,1190,glow(0,0,170)+lantern(),.72)+at(820,1190,glow(0,0,170)+lantern(),.72)
 +at(130,1520,'<path d="M-90-60H90V60H-90Z" fill="#FDFCF7" stroke="#C9B48A" stroke-width="7"/><path d="M-90-60 0 14 90-60" fill="none" stroke="#C9B48A" stroke-width="7"/><circle cy="16" r="22" fill="#C1272D"/>',.9,-14))
# Wirtshaus
def mug(x,y,s=1,flip=False,r=0): return f'<g transform="translate({x} {y}) rotate({r}) scale({-s if flip else s} {s})"><path d="M90-60C190-70 190 100 90 90" fill="none" stroke="#C98F2A" stroke-width="32"/><path d="M-100-110H100L92 150C40 170-40 170-92 150Z" fill="#E9A22C"/><path d="M30-110H100L92 150C70 160 50 164 30 164Z" fill="#C47F1C"/><path d="M-60-80V120M-10-80V130M44-80V126" stroke="#FFE08A" stroke-width="15" stroke-linecap="round" opacity=".7"/><path d="M-100-110H100M-94 130H94" stroke="#8A5A18" stroke-width="13"/><g fill="#FFFDF4"><circle cx="-84" cy="-130" r="44"/><circle cx="-24" cy="-156" r="54"/><circle cx="44" cy="-146" r="50"/><circle cx="92" cy="-122" r="38"/><path d="M-110-130H118V-96C100-60 84-90 60-96 40-40 10-84-10-96-40-84-60-50-84-96Z"/></g></g>'
F['tavern']=('red',moon()+hill(1100,'#5A3A2A','#3E271B')
 +rect(150,900,700,420,STONE)+rect(620,900,230,420,STONE2)+bricks(150,900,700,420)
 +rect(90,560,820,350,PLASTER)+rect(640,560,270,350,'#D8C296')+f'<path d="M90 580H910M90 900H910M106 560V910M894 560V910M300 560V910M500 560V910M700 560V910M106 900 300 580M894 900 700 580" stroke="{WOOD2}" stroke-width="32"/>'
 +lit(400,740,110,170)+lit(600,740,110,170)
 +'<path d="M20 590 270 220H730L980 590Z" fill="#8A4B24"/><path d="M530 220H730L980 590H620Z" fill="#6E381A"/><path d="M220 294H780M176 360H824M130 426H870M84 494H916M44 556H956" stroke="#4A2412" stroke-width="9" opacity=".7"/><path d="M400 460V380C400 320 500 290 500 290S600 320 600 380V460Z" fill="#54301A"/>'+lit(500,410,90,90)
 +'<path d="M390 1330V1080C390 960 610 960 610 1080V1330Z" fill="#7A4A24" stroke="#454C73" stroke-width="22"/><path d="M450 1010V1330M500 990V1330M550 1010V1330" stroke="#54301A" stroke-width="9"/><circle cx="572" cy="1180" r="15" fill="#E9B949"/>'
 +lit(260,1090,110,130)+lit(740,1090,110,130)+glow(260,1090,200)+glow(740,1090,200)
 +'<path d="M-60 1440H1060V1800H-60Z" fill="#7A4A24"/><path d="M-60 1440H1060V1484H-60Z" fill="#A8703F"/><path d="M-60 1560H1060M-60 1660H1060" stroke="#54301A" stroke-width="9" opacity=".7"/>'
 +at(500,1330,f'<ellipse rx="150" ry="150" fill="#8A5A34" stroke="{WOOD2}" stroke-width="18"/><ellipse rx="112" ry="112" fill="#A8703F"/><path d="M-50-100V100M0-112V112M50-100V100" stroke="{WOOD2}" stroke-width="8"/>'+suit('d',0,0,60,RED))
 +mug(260,1360,1.12,True,-8)+mug(740,1360,1.12,False,8))
# Intrigant
F['schemer']=('black',moon('pale','#A9A2DC')+f'<g fill="#0F1730" opacity=".9"><path d="M-60 1740V980C-60 860 20 800 60 800S180 860 180 980V1740Z"/><path d="M820 1740V980C820 860 900 800 940 800S1060 860 1060 980V1740Z"/></g>'
 +cloak('#3E1F4E')+f'<path d="M440 1200H560L600 1740H400Z" fill="#241232"/><path d="M500 1230V1740" stroke="{GOLD}" stroke-width="12" stroke-dasharray="1 70" stroke-linecap="round"/>'
 +neck()+ears()+face()+'<path d="M350 860C346 940 366 1010 396 1040 380 960 390 900 372 850ZM650 860C654 940 634 1010 604 1040 620 960 610 900 628 850Z" fill="#17101F"/>'
 +look('#7BA05A',864,dx=16,lid='#D9AE9C')+brows('#17101F',34,806,17)+nose()
 +'<path d="M500 962C470 950 430 962 396 948 420 984 466 990 500 976 534 990 580 984 604 948 570 962 530 950 500 962Z" fill="#17101F"/><path d="M440 1000C480 1020 540 1016 584 984" stroke="#8E2A35" stroke-width="12" fill="none" stroke-linecap="round"/><path d="M462 1034C480 1050 520 1050 538 1034 534 1090 516 1130 500 1150 484 1130 466 1090 462 1034Z" fill="#17101F"/>'
 +'<path d="M318 860C290 700 350 570 500 566 650 570 710 700 682 860 672 790 640 730 590 712 556 760 530 700 500 740 470 700 444 760 410 712 360 730 328 790 318 860Z" fill="#17101F"/><path d="M370 660C400 616 440 600 480 600" stroke="#4A3A5E" stroke-width="12" fill="none" stroke-linecap="round"/>'
 # Halskrause
 +'<g fill="#FDFCF7" stroke="#C9C3DC" stroke-width="8">'+''.join(f'<ellipse cx="{x}" cy="{y}" rx="42" ry="66" transform="rotate({r} {x} {y})"/>' for x,y,r in ((290,1090,60),(340,1140,42),(400,1176,24),(465,1194,8),(535,1194,-8),(600,1176,-24),(660,1140,-42),(710,1090,-60)))+'</g>'
 # Maske am Stab und erniedrigte Karte
 +at(800,1010,'<path d="M0 60V420" stroke="#C98F2A" stroke-width="20" stroke-linecap="round"/><path d="M-150-60C-100-110-40-90 0-70 40-90 100-110 150-60 150 30 100 90 40 70 20 60 10 40 0 40S-20 60-40 70C-100 90-150 30-150-60Z" fill="#FDFCF7" stroke="#C98F2A" stroke-width="11"/><path d="M-104-16C-80-46-44-42-28-10-54 14-90 10-104-16ZM104-16C80-46 44-42 28-10 54 14 90 10 104-16Z" fill="#17101F"/><path d="M0-76-26-130 0-190 26-130Z" fill="#7A4A9E" stroke="#C98F2A" stroke-width="7"/><path d="M-60-90C-90-150-140-150-170-130-140-120-120-90-110-74ZM60-90C90-150 140-150 170-130 140-120 120-90 110-74Z" fill="#7A4A9E"/>',.95,8)
 +fist(790,1330,True,sl='#54286A')
 +at(214,1130,card('h'),1.5,-12)+at(196,1400,'<g/>')+'<path d="M190 780V910M130 860 190 930 250 860" stroke="#F0525A" stroke-width="30" fill="none" stroke-linecap="round" stroke-linejoin="round"/>'+fist(236,1330,sl='#54286A'))
# Gelehrter
F['scholar']=('black',moon()
 +rect(-60,300,190,1500,WOOD2)+rect(870,300,190,1500,WOOD2)+''.join(rect(x+dx,y+140-h,w,h,c,4) for x in (-60,880) for y in (330,560,790) for dx,w,h,c in ((10,40,170,'#8E1A28'),(54,34,150,'#24508F'),(92,44,176,'#2F7A3A'),(140,32,156,'#C98F2A')))+''.join(rect(x,y,190,22,WOOD) for x in (-60,870) for y in (470,700,930))
 +cloak('#1F3F73')+neck()+ears()+face()+look('#4B6A9A',866)+brows('#E8E4F2',-12,800,22)+bignose('#E3AE98',950)
 +beard('#F4F0FF',1340,'#C9C3DC')+moustache('#FDFCF7',984,.95)+'<path d="M476 1040C490 1050 510 1050 524 1040" stroke="#A8303F" stroke-width="11" fill="none" stroke-linecap="round"/>'
 +f'<g fill="none" stroke="{GOLD}" stroke-width="12"><circle cx="430" cy="872" r="64"/><circle cx="570" cy="872" r="64"/><path d="M494 866C498 858 502 858 506 866M366 862 330 850M634 862 670 850"/></g>'
 +f'<path d="M320 740C310 660 320 620 340 600H660C680 620 690 660 680 740 580 700 420 700 320 740Z" fill="#17294F"/><path d="M500 440 860 560 500 680 140 560Z" fill="#24407A"/><path d="M500 440 860 560 500 680Z" fill="#1B3164"/><path d="M500 560C640 580 760 590 800 600V760" stroke="{GOLD}" stroke-width="11" fill="none"/><path d="M780 750H820L834 850H766Z" fill="{GOLD}"/><circle cx="500" cy="556" r="17" fill="{GOLD}"/>'
 # Buch mit zwei Zeichen
 +glow(500,1450,420)+'<path d="M500 1400C400 1330 250 1320 130 1350V1640C250 1610 400 1620 500 1690 600 1620 750 1610 870 1640V1350C750 1320 600 1330 500 1400Z" fill="#7A1F2E"/><path d="M500 1384C400 1314 270 1304 160 1328V1606C270 1582 400 1592 500 1662 600 1592 730 1582 840 1606V1328C730 1304 600 1314 500 1384Z" fill="#FBF4E0"/><path d="M500 1384V1662" stroke="#C9B48A" stroke-width="9"/>'
 +star(320,1440,.62,'#C1272D')+suit('s',680,1440,62,'#24508F')+'<path d="M220 1560C290 1546 370 1554 440 1580M560 1580C630 1554 710 1546 780 1560" stroke="#C9B48A" stroke-width="10" fill="none" stroke-linecap="round"/>'
 +fist(130,1480,sl='#2C5494')+fist(870,1480,True,sl='#2C5494'))
# Verlies
F['dungeon']=('joker',rect(-60,-100,1120,1900,'#3A2A50')+bricks(-60,-100,1120,1900,'#1E1230',120,.85)+glow(120,560,460)+glow(880,560,460)
 +'<path d="M190 1420V680C190 220 810 220 810 680V1420Z" fill="#6A5A86"/>'+''.join(f'<path d="M{500+math_x*310:.0f} {680+math_y*350:.0f}L{500+math_x*250:.0f} {680+math_y*280:.0f}" stroke="#3A2A50" stroke-width="10"/>' for math_x,math_y in ((-.94,-.34),(-.77,-.64),(-.5,-.87),(-.17,-.98),(.17,-.98),(.5,-.87),(.77,-.64),(.94,-.34)))
 +'<path d="M260 1420V680C260 310 740 310 740 680V1420Z" fill="#0D0716"/>'
 +'<path d="M330 1420V1340H670V1420ZM370 1340V1270H630V1340ZM404 1270V1210H596V1270Z" fill="#2B1C40"/><path d="M330 1340H670M370 1270H630M404 1210H596" stroke="#57407A" stroke-width="9"/>'
 +'<path d="M380 780C410 740 460 746 480 790 446 810 404 806 380 780ZM620 780C590 740 540 746 520 790 554 810 596 806 620 780Z" fill="#FFD75E"/><ellipse cx="438" cy="778" rx="9" ry="22" fill="#1B0E28"/><ellipse cx="562" cy="778" rx="9" ry="22" fill="#1B0E28"/>'
 +'<path d="M380 960C404 930 440 934 454 966 430 980 400 978 380 960ZM550 960C526 930 490 934 476 966" fill="#F0525A" opacity="0"/>'
 +''.join(f'<path d="M{x} {y}V1330" stroke="#8C93B5" stroke-width="30"/><path d="M{x+8} {y}V1330" stroke="#5A6188" stroke-width="12"/><path d="M{x-22} 1320H{x+22}L{x} 1390Z" fill="#8C93B5"/>' for x,y in ((330,500),(415,420),(500,396),(585,420),(670,500)))
 +'<path d="M264 640H736M260 920H740M260 1190H740" stroke="#8C93B5" stroke-width="30"/><path d="M264 648H736M260 928H740M260 1198H740" stroke="#5A6188" stroke-width="11"/>'+''.join(f'<circle cx="{x}" cy="{y}" r="13" fill="#DDE1EE"/>' for x in (330,415,500,585,670) for y in (640,920,1190))
 +at(500,1060,'<path d="M-62-50V-100C-62-180 62-180 62-100V-50" fill="none" stroke="#DDE1EE" stroke-width="28"/><rect x="-100" y="-56" width="200" height="170" rx="22" fill="url(#moon)" stroke="#8A5A18" stroke-width="11"/><circle cy="14" r="24" fill="#1B1530"/><path d="M-12 14H12L20 76H-20Z" fill="#1B1530"/>',1.05)
 +torch(110,640,1.15)+torch(890,640,1.15)
 +'<path d="M-60 1420H1060V1800H-60Z" fill="#241634"/><path d="M-60 1420H1060V1460H-60Z" fill="#4A3866"/>'
 +'<g fill="none" stroke="#9BA3C2" stroke-width="17">'+''.join(f'<ellipse cx="{90+(i%2)*4}" cy="{940+i*62}" rx="{22 if i%2 else 10}" ry="38"/><ellipse cx="{906+(i%2)*4}" cy="{940+i*62}" rx="{10 if i%2 else 22}" ry="38"/>' for i in range(7))+'</g><path d="M30 1410C30 1340 160 1340 160 1410 160 1490 30 1490 30 1410Z M846 1410C846 1340 976 1340 976 1410 976 1490 846 1490 846 1410Z" fill="none" stroke="#DDE1EE" stroke-width="24"/>'
 +at(620,1560,skull(0,0,.6),1,14)+'<path d="M330 1590 500 1640M340 1640 490 1590" stroke="#E0D3B4" stroke-width="24" stroke-linecap="round"/>')
# Baumeister
F['masterBuilder']=('joker',moon()
 +rect(640,560,300,1100,STONE)+rect(840,560,100,1100,STONE2)+bricks(640,560,300,1100)+rect(640,480,90,90,STONE)+rect(850,430,90,140,STONE2)+f'<path d="M600 380V1600M980 380V1600M580 700H1000M580 960H1000M600 960 980 700" stroke="{WOOD}" stroke-width="22"/><path d="M790 200V640M620 220H960M790 330 900 230" stroke="{WOOD2}" stroke-width="26"/><path d="M930 230V360" stroke="#F1E6CB" stroke-width="9"/>'+rect(880,360,100,64,STONE,6)
 +cloak('#A8602F')+f'<path d="M320 1150 360 1740H640L680 1150 600 1130 500 1260 400 1130Z" fill="{WOOD2}"/><path d="M330 1420H670" stroke="{GOLD}" stroke-width="16"/>'
 +neck()+ears()+broad()+look('#4B6A9A',862)+brows('#8A4B24',4,806,20)+bignose('#DD9A86',948)+beard('#B4622E',1250,'#E08A4E')+moustache('#C9743A',984,.9)+'<path d="M470 1036C488 1050 512 1050 530 1036" stroke="#8E2A35" stroke-width="12" fill="none" stroke-linecap="round"/>'
 +f'<path d="M312 740C300 580 380 500 500 500S700 580 688 740C580 690 420 690 312 740Z" fill="{GOLD}"/><path d="M500 500C620 500 700 580 688 740 640 716 580 702 530 700 560 640 550 560 500 500Z" fill="#C98F2A"/><path d="M270 750C400 680 600 680 730 750 740 780 730 800 710 800 580 744 420 744 290 800 270 800 260 780 270 750Z" fill="#C98F2A"/><path d="M460 504H540L548 700H452Z" fill="#F3C75A"/>'
 # Plan
 +'<path d="M250 1330 760 1290 790 1610 280 1650Z" fill="#24508F" stroke="#8FB8E8" stroke-width="12"/><g fill="none" stroke="#CFE3FF" stroke-width="10" stroke-linecap="round" stroke-linejoin="round"><path d="M340 1580 334 1470 380 1420 424 1462 430 1572ZM424 1500 650 1482 656 1554 430 1572M650 1482 644 1420 690 1372 736 1412 748 1546 656 1554M500 1566V1530C500 1500 560 1496 562 1526V1560"/></g><circle cx="250" cy="1330" r="0"/>'
 +at(216,1130,f'<path d="M-15-60H15L20 330H-20Z" fill="#A8703F"/><path d="M-130-170H90C120-170 130-150 130-120V-60H-130Z" fill="#DDE1EE"/><path d="M-130-110H130V-60H-130Z" fill="#9BA3C2"/><path d="M-60-170H0V-60H-60Z" fill="#6A7196"/>',1,-14)+fist(256,1370,sl='#C47A3E')
 +at(800,1200,f'<path d="M0-190 78 170M0-190-78 170" stroke="{GOLD}" stroke-width="26" stroke-linecap="round"/><path d="M-44 10C-20 26 20 26 44 10" stroke="#8A5A18" stroke-width="13" fill="none"/><path d="M66 150 92 150 88 214ZM-66 150-92 150-88 214Z" fill="#DDE1EE"/><circle cy="-196" r="36" fill="{GOLD}" stroke="#8A5A18" stroke-width="9"/>',.95,10)+fist(800,1330,True,sl='#C47A3E'))
# Basilisk
def coil(d,w,a='#2FA36B',b='#1F6B4A',c='#C9F08E'): return f'<g fill="none" stroke-linecap="round"><path d="{d}" stroke="#123F2E" stroke-width="{w+26}"/><path d="{d}" stroke="{b}" stroke-width="{w}"/><path d="{d}" stroke="{a}" stroke-width="{w*.62:.0f}"/><path d="{d}" stroke="{c}" stroke-width="{w*.2:.0f}" stroke-dasharray="1 {w*.42:.0f}"/></g>'
def statue(x,y,s,flip=False): return f'<g transform="translate({x} {y}) scale({-s if flip else s} {s})"><path d="M-120 420C-120 200-90 90-40 60H40C90 90 120 200 120 420Z" fill="#8C8AA6"/><path d="M20 60H40C90 90 120 200 120 420H50Z" fill="#6A6886"/><circle cy="-10" r="74" fill="#A5A3BC"/><path d="M20-82C60-70 74-40 74-10S50 50 20 62C40 20 40-40 20-82Z" fill="#7C7A98"/><circle cx="-26" cy="-16" r="12" fill="#4A4766"/><circle cx="22" cy="-16" r="12" fill="#4A4766"/><ellipse cy="26" rx="15" ry="20" fill="#4A4766"/><path d="M-60 130C-130 90-150 10-140-50" stroke="#8C8AA6" stroke-width="46" stroke-linecap="round" fill="none"/><path d="M-40 160 0 230-30 290 20 360" stroke="#4A4766" stroke-width="8" fill="none"/><path d="M-160 400H160V480H-160Z" fill="#5E5A7C"/><path d="M-160 400H160V424H-160Z" fill="#8C8AA6"/></g>'
F['basilisk']=('joker',moon('pale','#7BE07F')+glow(500,620,640,'green')+hill(1230,'#3E2A52','#2A1A3C')
 +statue(130,1130,.95)+statue(880,1130,.95,True)
 +coil('M240 1560C40 1500 80 1330 280 1340 480 1350 700 1340 800 1420 900 1510 760 1610 560 1590',150)
 +coil('M560 1590C340 1600 260 1470 400 1390 560 1310 660 1230 620 1080 600 1000 520 940 500 820',150)
 +'<path d="M500 200 560 330 660 250 650 390 770 350 700 480 800 520 700 590 740 700 620 690 500 760 380 690 260 700 300 590 200 520 300 480 230 350 350 390 340 250 440 330Z" fill="#C1272D"/><path d="M500 200 560 330 660 250 650 390 770 350 700 480 800 520 700 590 740 700 620 690 500 760Z" fill="#8E1A28"/>'
 +'<path d="M500 390C640 390 740 480 740 610 740 730 670 800 620 850 590 910 560 960 500 970 440 960 410 910 380 850 330 800 260 730 260 610 260 480 360 390 500 390Z" fill="#2FA36B" stroke="#123F2E" stroke-width="16"/><path d="M500 390C640 390 740 480 740 610 740 730 670 800 620 850 590 910 560 960 500 970Z" fill="#1F6B4A" opacity=".6"/>'
 +'<g fill="#C9F08E" opacity=".7"><circle cx="500" cy="450" r="17"/><circle cx="450" cy="480" r="13"/><circle cx="550" cy="480" r="13"/><circle cx="500" cy="510" r="13"/><circle cx="420" cy="790" r="10"/><circle cx="580" cy="790" r="10"/></g>'
 +glow(390,640,170)+glow(610,640,170)+'<path d="M290 600C330 540 440 560 470 660 420 720 320 700 290 600ZM710 600C670 540 560 560 530 660 580 720 680 700 710 600Z" fill="#FFD75E" stroke="#123F2E" stroke-width="13"/><ellipse cx="392" cy="636" rx="14" ry="50" fill="#1B1530"/><ellipse cx="608" cy="636" rx="14" ry="50" fill="#1B1530"/><path d="M270 560C340 510 430 540 480 620M730 560C660 510 570 540 520 620" stroke="#123F2E" stroke-width="26" stroke-linecap="round" fill="none"/>'
 +'<path d="M470 800C474 790 480 790 484 800M516 800C520 790 526 790 530 800" stroke="#123F2E" stroke-width="13" stroke-linecap="round" fill="none"/><path d="M396 866C450 890 550 890 604 866" stroke="#123F2E" stroke-width="14" fill="none" stroke-linecap="round"/><path d="M430 878 446 950 464 884ZM570 878 554 950 536 884Z" fill="#FDFCF7"/><path d="M500 900V1010M500 1010 466 1060M500 1010 534 1060" stroke="#F0525A" stroke-width="15" fill="none" stroke-linecap="round"/>'
 +crown(500,330,.62,gem=RED))
