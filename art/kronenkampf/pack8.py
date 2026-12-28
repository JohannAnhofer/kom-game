"""Pack 8: Im Bergwerk. Ereignisse unter Tage und die Statuen der Zwerge."""
from style import *
from pack6 import rect, wheel, flame, torch, STONE, STONE2, STONE3, WOOD, WOOD2
from pack7 import rope, STEEL, STEEL2
F={}
ROCK='#4A4560';ROCK2='#332E48';ROCK3='#6B6585'
def cave(a=ROCK2,b='#221E34'):
    """Felsen rund um das Bild: Der Mond scheint in den Stollen."""
    return (f'<path d="M-60-200H1060V1800H-60ZM130 1800C90 1500 40 1250 110 960 60 700 190 420 330 330 430 200 620 180 720 320 860 420 950 700 890 960 960 1250 900 1500 870 1800Z" fill="{b}" fill-rule="evenodd"/>'
     f'<path d="M-60-200H1060V1800H-60ZM80 1800C40 1500-10 1250 60 960 0 660 150 360 300 270 420 120 640 100 750 260 910 360 1000 680 940 960 1010 1250 950 1500 920 1800Z" fill="{a}" fill-rule="evenodd"/>')
def props():
    """Stützbalken eines Stollens."""
    return rect(90,420,90,1400,WOOD)+rect(150,420,30,1400,WOOD2)+rect(820,420,90,1400,WOOD)+rect(880,420,30,1400,WOOD2)+rect(40,330,920,110,'#A8703F',10)+rect(40,400,920,40,WOOD2,10)+'<path d="M180 560 300 440H360L180 640ZM820 560 700 440H640L820 640Z" fill="#7A4A24"/>'
def rock(x,y,s=1,r=0,a=ROCK3,b=ROCK): return at(x,y,f'<path d="M-90 20-60-70 20-90 90-40 80 50 10 90-60 70Z" fill="{a}"/><path d="M20-90 90-40 80 50 10 90 30 0Z" fill="{b}"/><path d="M-60-70 30 0 20-90Z" fill="#8B85A6"/>',s,r)
def nugget(x,y,s=1,r=0): return at(x,y,'<path d="M-60 10-40-44 14-56 62-20 50 36-10 54Z" fill="#F3C75A"/><path d="M14-56 62-20 50 36-10 54 16 0Z" fill="#C98F2A"/><path d="M-40-44 16 0 14-56Z" fill="#FFF0B8"/>',s,r)
def helmet(c='#E9B949',d='#C98F2A',lamp=True):
    return (f'<path d="M296 740C286 580 380 480 500 480S714 580 704 740Z" fill="{c}"/><path d="M500 480C620 480 714 580 704 740H580C620 640 590 550 500 480Z" fill="{d}"/><path d="M250 730C330 690 670 690 750 730 760 770 740 784 710 780 600 740 400 740 290 780 260 784 240 770 250 730Z" fill="{d}"/>'
     +(glow(500,620,210)+'<circle cx="500" cy="620" r="60" fill="#54301A"/><circle cx="500" cy="620" r="44" fill="#FFF7D9"/><circle cx="500" cy="620" r="26" fill="#FFE08A"/>' if lamp else ''))
def pick(s=1): return f'<path d="M-15-120H15V330H-15Z" fill="{WOOD}"/><path d="M4-120H15V330H4Z" fill="{WOOD2}"/><path d="M-250-60C-170-180 170-180 250-60 160-120 60-130 0-130S-160-120-250-60Z" fill="{STEEL2}"/><path d="M0-150C90-150 200-130 250-60 160-120 60-130 0-130Z" fill="#6A7196"/><path d="M-34-164H34V-96H-34Z" fill="#54301A"/>'
def statue(a,b,c,d,s,eyes,hat,extra='',front=''):
    """Zwergenstatue auf einem Sockel. a hell, b Fläche, c Schatten, d dunkel."""
    return (f'<path d="M120 1560H880L930 1800H70Z" fill="{ROCK}"/><path d="M620 1560H880L930 1800H640Z" fill="{ROCK2}"/><path d="M80 1500H920V1580H80Z" fill="{ROCK3}"/>'
     +f'<path d="M240 1500C200 1300 220 1080 340 1000H660C780 1080 800 1300 760 1500Z" fill="{b}"/><path d="M560 1000H660C780 1080 800 1300 760 1500H600C650 1300 640 1120 560 1000Z" fill="{c}"/>'
     +f'<path d="M300 1500V1400H470V1500ZM530 1500V1400H700V1500Z" fill="{d}"/><path d="M230 1300H770V1370H230Z" fill="{d}"/><path d="M430 1280H570V1390H430Z" fill="{a}"/><path d="M460 1306H540V1364H460Z" fill="{d}"/>'
     +extra
     +f'<path d="M330 800C330 640 400 560 500 560S670 640 670 800V970H330Z" fill="{b}"/><path d="M540 566C630 590 670 660 670 800V970H570C620 780 600 660 540 566Z" fill="{c}"/>'
     +f'<path d="M350 790C400 750 450 760 480 790L470 812C440 790 400 790 360 816ZM650 790C600 750 550 760 520 790L530 812C560 790 600 790 640 816Z" fill="{d}"/>'
     +f'<path d="M376 830C400 810 450 810 470 834 440 856 400 856 376 830ZM624 830C600 810 550 810 530 834 560 856 600 856 624 830Z" fill="{eyes}"/>'
     +f'<path d="M480 810H520L550 920C530 944 470 944 450 920Z" fill="{a}"/><path d="M506 810H520L550 920C540 934 520 938 506 940Z" fill="{c}"/>'
     +f'<path d="M330 880C400 950 440 930 500 930S600 950 670 880C700 1000 690 1140 620 1240L580 1200 540 1300 500 1240 460 1300 420 1200 380 1240C310 1140 300 1000 330 880Z" fill="{a}"/><path d="M500 930C560 930 600 950 670 880 700 1000 690 1140 620 1240L580 1200 540 1300 500 1240Z" fill="{b}"/>'
     +f'<path d="M420 990 410 1180M500 970V1210M580 990 590 1180" stroke="{d}" stroke-width="9" stroke-linecap="round"/><path d="M400 950C440 920 480 930 500 956 520 930 560 920 600 950 580 990 530 990 500 970 470 990 420 990 400 950Z" fill="{c}"/>'
     +hat+suit(s,500,1335,26,a)+front)
def arm(x,y,c,d,flip=False):
    g=f'<path d="M-70 10C-90-50-40-90 10-84 70-80 90-30 70 30 40 74-40 70-70 10Z" fill="{c}"/><path d="M-50-20H50M-56 10H56" stroke="{d}" stroke-width="10" stroke-linecap="round"/>'
    return f'<g transform="translate({x} {y})'+(' scale(-1 1)' if flip else '')+f'">{g}</g>'
def horned(a,b,c,d): return f'<path d="M310 760C300 600 390 500 500 500S700 600 690 760C600 720 400 720 310 760Z" fill="{c}"/><path d="M500 500C610 500 700 600 690 760 660 746 620 738 580 734 610 640 580 560 500 500Z" fill="{d}"/><path d="M478 496H522V740H478Z" fill="{a}"/><path d="M306 760C400 710 600 710 694 760L700 806C600 750 400 750 300 806Z" fill="{a}"/><path d="M320 640C220 640 160 560 170 440 220 520 280 540 340 560ZM680 640C780 640 840 560 830 440 780 520 720 540 660 560Z" fill="{a}"/>'

# Goldader: glänzt im Fels, davor die Hacke
F['goldVein']=('red',moon()+cave()+'<path d="M120 1800C90 1500 200 1300 180 1120 260 900 430 860 560 780 700 760 850 800 900 960 960 1250 900 1500 870 1800Z" fill="#4A4560"/><path d="M560 780C700 760 850 800 900 960 960 1250 900 1500 870 1800H620C740 1500 760 1100 560 780Z" fill="#332E48"/>'
 +glow(480,1200,460)+'<path d="M200 1640C260 1500 330 1560 380 1420S360 1260 470 1220 640 1240 650 1100 560 960 680 860L740 880C680 980 760 1040 740 1150S600 1300 530 1310 480 1420 470 1500 320 1640 280 1720Z" fill="#E0A53A"/><path d="M230 1640C290 1520 350 1580 400 1440S390 1290 480 1250 650 1260 670 1120 590 980 690 880L720 890C650 980 730 1050 712 1140S600 1270 510 1290 450 1400 440 1480 300 1620 262 1690Z" fill="#FFE08A"/><path d="M470 1220C400 1180 380 1100 300 1100M650 1100C760 1200 800 1180 860 1240M380 1420C300 1400 260 1330 210 1340" stroke="#E0A53A" stroke-width="28" fill="none" stroke-linecap="round"/>'
 +''.join(nugget(*n) for n in ((470,1300,1,10),(680,1080,.9,-20),(350,1500,.9,30),(560,1240,.6,0),(700,900,.7,40)))
 +at(770,1340,pick(),1.15,16)+star(480,1200,.6,'#FFFFFF')+star(720,840,.45,'#FFFFFF')+star(300,1560,.36,'#FFFFFF')
 +''.join(nugget(*n) for n in ((160,1700,1.1,0),(270,1740,.9,40),(840,1720,1.0,-20),(740,1750,.8,20))))
# Stolleneinsturz: gebrochene Balken, fallende Felsen
F['caveIn']=('red',moon()+cave()+rect(90,700,90,1100,WOOD)+rect(150,700,30,1100,WOOD2)+rect(820,560,90,1300,WOOD)+rect(880,560,30,1300,WOOD2)
 +at(300,560,rect(-280,-55,540,110,'#A8703F',6)+rect(-280,10,540,45,WOOD2,6)+'<path d="M250-60 330-30 270-14 340 14 262 24 310 56H240V-60Z" fill="#D9B27A"/>',1,24)+at(740,520,rect(-220,-55,450,110,'#A8703F',6)+rect(-220,10,450,45,WOOD2,6)+'<path d="M-210-60-290-26-230-10-300 20-220 26-260 56H-200V-60Z" fill="#D9B27A"/>',1,-20)
 +'<path d="M420 100 470 230 430 330 500 480M620 120 580 250 640 360" stroke="#120E22" stroke-width="24" fill="none" stroke-linecap="round" stroke-linejoin="round"/>'
 +'<g stroke="#FFE9A8" stroke-width="13" stroke-linecap="round" opacity=".7"><path d="M420 560V720M560 470V640M660 720V860M350 860V980"/></g>'
 +''.join(rock(*r) for r in ((490,860,1.3,14),(650,1010,1.0,-30),(360,1100,.95,40),(560,680,.6,10),(720,820,.5,70),(300,860,.45,0)))
 +'<g fill="#C9BFA8" opacity=".5"><circle cx="190" cy="1450" r="150"/><circle cx="420" cy="1400" r="160"/><circle cx="660" cy="1420" r="170"/><circle cx="860" cy="1460" r="150"/></g>'
 +''.join(rock(*r) for r in ((170,1560,1.9,10),(400,1520,1.8,80),(640,1540,2.0,-20),(860,1570,1.8,50),(280,1700,1.8,130),(520,1690,1.9,0),(760,1710,1.9,200)))
 +at(430,1390,card('d'),1.2,-28)+at(700,1400,card(None,RED),1.1,24))
# Förderkorb: fährt nach oben
F['mineLift']=('black',moon()+cave()+at(500,330,wheel(150))+'<path d="M380 330V80M620 330V80" stroke="#54301A" stroke-width="26"/>'
 +rope('M352 330V1740',22)+rope('M648 330V900',22)+rope('M500 640V900',22)
 +'<path d="M310 900 500 690 690 900" fill="none" stroke="#8C93B5" stroke-width="30" stroke-linejoin="round"/>'+rect(270,880,460,60,'#6A7196',12)+'<path d="M290 940H710V1420H290Z" fill="#241F38"/>'
 +glow(500,1090,260)+at(500,1040,lantern(),1.15)
 +''.join(rect(x,940,20,480,'#8C93B5') for x in (290,370,610,690))+'<path d="M280 1230H720V1440H280Z" fill="#A8703F"/><path d="M600 1230H720V1440H600Z" fill="#7A4A24"/><path d="M280 1300H720M280 1370H720" stroke="#54301A" stroke-width="10"/>'+rect(256,1210,488,40,GOLD,12)+rect(256,1420,488,46,'#6A7196',12)
 +at(420,1236,card('c'),1.0,-14)+at(500,1226,card('c'),1.0,2)+at(580,1236,card('c'),1.0,16)+'<path d="M280 1290H720V1440H280Z" fill="#A8703F"/><path d="M600 1290H720V1440H600Z" fill="#7A4A24"/><path d="M280 1365H720" stroke="#54301A" stroke-width="10"/>'
 +'<g stroke="#FFE08A" stroke-width="34" fill="none" stroke-linecap="round" stroke-linejoin="round"><path d="M160 1180V840M90 920 160 840 230 920M840 1180V840M770 920 840 840 910 920"/></g>'
 +rock(180,1700,1.4)+rock(840,1710,1.5,60)+star(170,640,.3)+star(850,660,.3))
# Grubenrettung: Retter mit Lampe und Seil
F['mineRescue']=('black',moon()+cloak('#C1622A')+f'<path d="M500 1130V1740" stroke="#7A3A16" stroke-width="13"/>'
 +neck('#C99683')+ears('#D9A48C')+broad('#EBC0A6')+look('#5B8C5A',866)+brows('#6E4326',-4,806,22)+bignose('#D99A82',950)+cheeks()+moustache('#8A5A34',986,.95)+'<path d="M452 1036C476 1066 524 1066 548 1036" stroke="#7A1F2E" stroke-width="13" fill="none" stroke-linecap="round"/>'+helmet('#C1272D','#8E1A28')
 +at(500,1430,'<circle r="150" fill="#FDFCF7" stroke="#C9CEDF" stroke-width="13"/><g fill="#33385A"><path d="M-14-60H14V110H-14ZM-60-104H60V-56H-60Z" transform="rotate(45)"/><path d="M-14-60H14V110H-14ZM-56-104H36L74-80 36-56H-56Z" transform="rotate(-45)"/></g>')
 +glow(180,1130,260)+at(176,1130,lantern(),1.15)+fist(186,1340,skin='#EBC0A6',sl='#8E431A')
 +''.join(f'<ellipse cx="820" cy="{1180+i*26}" rx="112" ry="{92-i*4}" fill="none" stroke="{c}" stroke-width="24"/>' for i,c in ((0,'#8A5A34'),(1,'#D9B27A'),(2,'#B98A52'),(3,'#D9B27A')))+fist(806,1360,True,skin='#EBC0A6',sl='#8E431A')+star(120,420,.3)+star(890,560,.3))
# Leiterschacht: lange Leiter, Karten auf den Sprossen
F['ladderShaft']=('red',moon()+cave()
 +'<path d="M390 1800 430 250M610 1800 570 250" stroke="#54301A" stroke-width="56" stroke-linecap="round"/><path d="M390 1800 430 250M610 1800 570 250" stroke="#A8703F" stroke-width="36" stroke-linecap="round"/>'
 +''.join(f'<path d="M{430-(y-250)*.0258:.0f} {y}H{570+(y-250)*.0258:.0f}" stroke="#54301A" stroke-width="44" stroke-linecap="round"/><path d="M{430-(y-250)*.0258:.0f} {y-4}H{570+(y-250)*.0258:.0f}" stroke="#D9B27A" stroke-width="26" stroke-linecap="round"/>' for y in range(330,1780,150))
 +at(420,1390,card('h'),1.55,-10)+at(500,1110,card('h'),1.55,5)+at(585,820,card('h'),1.55,14)
 +'<g fill="none" stroke="#FFE08A" stroke-width="26" stroke-linecap="round" stroke-linejoin="round"><path d="M250 1280C230 1180 280 1100 360 1060M300 1040 366 1058 350 1130M730 1010C790 930 780 850 730 780"/><path d="M720 850 728 776 800 796"/></g>'
 +glow(170,980,200)+at(170,980,lantern(),.85)+glow(850,1360,200)+at(850,1360,lantern(),.85)+rock(150,1700,1.4)+rock(850,1710,1.4,70)+star(470,200,.3)+star(640,300,.24))
# Dickschädel: ein Widder mit Helm
F['stubborn']=('red',moon()+'<path d="M60 1800C80 1400 260 1060 500 1060S920 1400 940 1800Z" fill="#E9E4F4"/><path d="M500 1060C740 1060 920 1400 940 1800H660C720 1560 680 1280 500 1060Z" fill="#C9C3DC"/>'+''.join(f'<path d="M{x-60} {y}C{x-60} {y+60} {x+60} {y+60} {x+60} {y}" stroke="#A9A2C4" stroke-width="13" fill="none" stroke-linecap="round"/>' for x,y in ((250,1320),(750,1320),(260,1560),(430,1640),(600,1560),(760,1640),(340,1440),(680,1440),(230,1700),(620,1730)))
 +'<path d="M330 900C200 920 130 860 120 800 200 780 300 800 350 850ZM670 900C800 920 870 860 880 800 800 780 700 800 650 850Z" fill="#D8CFDC"/>'
 +'<path d="M330 740C320 620 400 560 500 560S680 620 670 740C680 900 620 1080 580 1160 550 1210 450 1210 420 1160 380 1080 320 900 330 740Z" fill="#F4EBD2"/><path d="M500 560C600 560 680 620 670 740 680 900 620 1080 580 1160 566 1184 534 1198 500 1198 590 1000 600 760 500 560Z" fill="#DCCBA8"/>'
 +'<path d="M380 860C410 830 460 840 474 880 440 900 400 896 380 860ZM620 860C590 830 540 840 526 880 560 900 600 896 620 860Z" fill="#FFFBEF"/><circle cx="436" cy="868" r="19" fill="#3A1D10"/><circle cx="564" cy="868" r="19" fill="#3A1D10"/><path d="M360 810 484 862M640 810 516 862" stroke="#7A5638" stroke-width="24" stroke-linecap="round"/><path d="M450 1100C470 1080 530 1080 550 1100 540 1130 516 1136 500 1136S460 1130 450 1100Z" fill="#54303A"/><path d="M500 1136V1160M460 1176C480 1156 520 1156 540 1176" stroke="#54303A" stroke-width="12" fill="none" stroke-linecap="round"/>'
 +'<path d="M340 700C330 560 410 480 500 480S670 560 660 700C560 660 440 660 340 700Z" fill="#8C93B5"/><path d="M500 480C590 480 670 560 660 700 630 688 600 680 570 676 590 600 570 530 500 480Z" fill="#6A7196"/><path d="M330 700C440 650 560 650 670 700L674 744C560 694 440 694 326 744Z" fill="#E9B949"/>'
 +''.join(f'<g transform="{t}"><path d="M390 600C260 440 60 480 50 680S180 960 300 900 360 720 270 700 170 760 200 800" fill="none" stroke="#6E4326" stroke-width="104" stroke-linecap="round"/><path d="M390 600C260 440 60 480 50 680S180 960 300 900 360 720 270 700 170 760 200 800" fill="none" stroke="#C99A62" stroke-width="80" stroke-linecap="round"/><path d="M390 600C260 440 60 480 50 680S180 960 300 900 360 720 270 700 170 760 200 800" fill="none" stroke="#A8703F" stroke-width="80" stroke-dasharray="11 44"/></g>' for t in ('translate(6 40) scale(.9)','translate(994 40) scale(-.9 .9)'))
 +star(500,420,.7,'#FFE08A')+star(400,390,.34)+star(600,390,.34))
# Heilquelle: Becken mit warmem Wasser
F['hotSpring']=('black',moon('pale','#A9A2DC')+cave()
 +'<path d="M430 640C440 800 420 940 400 1160H600C580 940 560 800 570 640Z" fill="#5BB8D8"/><path d="M500 640C520 800 530 960 540 1160H600C580 940 560 800 570 640Z" fill="#3B8FB8"/><path d="M460 680C460 820 446 960 440 1130M510 700C520 840 524 980 528 1130" stroke="#CFF3FB" stroke-width="13" stroke-linecap="round" fill="none"/>'
 +rock(400,640,1.3,10)+rock(600,630,1.3,120)+rock(500,590,1.0,60)
 +'<ellipse cx="500" cy="1330" rx="400" ry="170" fill="#33305A"/><ellipse cx="500" cy="1300" rx="360" ry="140" fill="#3B8FB8"/><ellipse cx="500" cy="1280" rx="320" ry="112" fill="#5BB8D8"/><ellipse cx="500" cy="1210" rx="150" ry="40" fill="#CFF3FB" opacity=".8"/><path d="M260 1320C330 1350 400 1350 460 1330M560 1350C640 1366 700 1340 740 1310" stroke="#CFF3FB" stroke-width="13" fill="none" stroke-linecap="round"/>'
 +''.join(rock(*r) for r in ((130,1370,1.4,0),(270,1490,1.4,40),(440,1540,1.35,100),(610,1540,1.4,10),(770,1480,1.4,70),(880,1360,1.3,150)))
 +'<g fill="none" stroke="#FFFFFF" stroke-width="30" stroke-linecap="round" opacity=".45"><path d="M280 1160C230 1090 330 1040 280 960S330 850 290 780M720 1160C670 1090 770 1040 720 960S770 850 730 780"/></g>'
 +at(500,1010,'<path d="M0 90C-120 10-130-80-70-110-30-130 0-100 0-70 0-100 30-130 70-110 130-80 120 10 0 90Z" fill="#E0304A"/><path d="M0 90C120 10 130-80 70-110 30-130 0-100 0-70Z" fill="#B3142B"/><path d="M-84-60C-80-84-60-90-46-86" stroke="#FFB3BC" stroke-width="13" fill="none" stroke-linecap="round"/>',1.05)+glow(500,1010,230)
 +star(330,1080,.3,'#FFFFFF')+star(690,1100,.36,'#FFFFFF')+star(610,880,.26,'#FFFFFF')
 +''.join(f'<g transform="translate({x} {y})"><path d="M0 0V-70" stroke="#3E8F4F" stroke-width="13"/>'+''.join(f'<circle cx="{22*a}" cy="{-80+22*b}" r="17" fill="#F3C5DA"/>' for a,b in ((0,-1),(1,0),(0,1),(-1,0)))+'<circle cy="-80" r="13" fill="#E9B949"/></g>' for x,y in ((210,1400),(810,1390),(340,1470))))
# Bergecho: Rufer vor den Bergen, der Schall kommt zurück
b,f=bob('#6E4326','#A8703F')
F['echo']=('black',moon()+'<path d="M-60 1200 160 760 270 900 420 600 560 860 700 700 860 960 1060 780V1800H-60Z" fill="#3A3A66"/><path d="M420 600 560 860 500 1000 420 800 340 760ZM160 760 270 900 200 940ZM700 700 860 960 760 920Z" fill="#6A6A9E"/><path d="M420 600 466 686 420 720 376 690ZM700 700 744 772 700 790 666 742Z" fill="#FFFFFF"/>'
 +'<g fill="none" stroke="#FFE08A" stroke-width="28" stroke-linecap="round"><path d="M560 1070C600 1110 600 1170 560 1210M620 1010C690 1080 690 1200 620 1270M680 950C780 1050 780 1230 680 1330"/></g><g fill="none" stroke="#F0525A" stroke-width="28" stroke-linecap="round"><path d="M860 1010C770 900 800 760 930 700" opacity="1"/><path d="M850 720 940 694 950 790" /></g>'
 +at(-190,330,b+cloak('#5A7A3A')+neck()+face()+look('#5B8C5A',862,dx=16)+brows('#6E4326',-16,796)+nose()+cheeks()+'<path d="M450 980C470 966 530 966 550 980 566 1040 540 1074 500 1074S434 1040 450 980Z" fill="#54141F"/><path d="M462 984H538V1000H462Z" fill="#FFF"/>'+f+'<path d="M290 720C310 580 400 540 500 540S690 580 710 720C600 670 400 670 290 720Z" fill="#8E1A28"/><path d="M250 740C340 670 660 670 750 740 660 760 600 740 500 740S340 760 250 740Z" fill="#C1272D"/>',1)
 +at(500,1390,'<path d="M-60 20C-80-40-40-90 10-90 50-86 60-40 50 10 40 60-30 70-60 20Z" fill="#F6DACB"/><path d="M-40-60C-10-70 20-70 40-56M-50-28C-16-40 20-40 48-26M-54 4C-20-8 20-8 46 4" stroke="#D9AE9C" stroke-width="8" fill="none" stroke-linecap="round"/>',1.25,14)+'<path d="M420 1470 540 1440 620 1800H430Z" fill="#445E2A"/>'
 +star(140,330,.3)+star(860,340,.34))
# Statuen
GA=('#FFE9A8','#F0BE4A','#C98F2A','#7A4E12')
F['goldDwarf']=('red',moon()+cave()+glow(500,900,560)+statue(*GA,'h','#C1272D','<path d="M300 760 270 520 390 620 500 460 610 620 730 520 700 760C600 716 400 716 300 760Z" fill="#FFE08A"/><path d="M500 460 610 620 730 520 700 760C660 744 600 732 560 730Z" fill="#E0A53A"/><circle cx="270" cy="510" r="26" fill="#C1272D"/><circle cx="500" cy="450" r="30" fill="#C1272D"/><circle cx="730" cy="510" r="26" fill="#C1272D"/>',
  '',at(300,1200,pick(),.95,-24)+arm(280,1230,'#F0BE4A','#7A4E12')+arm(720,1180,'#F0BE4A','#7A4E12',True)+nugget(720,1090,1.3,10))+star(360,640,.5,'#FFFFFF')+star(740,900,.4,'#FFFFFF')+star(220,1080,.34,'#FFFFFF')
  +''.join(at(x,y,coin(42)) for x,y in ((190,1680),(290,1710),(800,1690),(700,1720))))
LE=('#A5A8B8','#7A7D92','#585B72','#2E3044')
F['leadDwarf']=('red',moon()+cave()+statue(*LE,'d','#F0BE4A',horned(*LE),'',''.join(f'<ellipse cx="{x}" cy="{y}" rx="26" ry="40" fill="none" stroke="#2E3044" stroke-width="17" transform="rotate({r} {x} {y})"/>' for x,y,r in ((250,1300,20),(236,1370,-10),(250,1440,10),(750,1300,-20),(764,1370,10),(750,1440,-10)))
  +arm(270,1210,'#7A7D92','#2E3044')+arm(730,1210,'#7A7D92','#2E3044',True)
  +''.join(at(x,1610,'<path d="M-60-110C-60-170 60-170 60-110" fill="none" stroke="#2E3044" stroke-width="26"/><path d="M-90-110H90L140 100H-140Z" fill="#585B72"/><path d="M30-110H90L140 100H60Z" fill="#3E4056"/>'+suit('d',0,10,40,'#A5A8B8')) for x in (210,790)))
  +'<path d="M130 520V760M80 700 130 770 180 700M870 520V760M820 700 870 770 920 700" stroke="#C9CEDF" stroke-width="26" fill="none" stroke-linecap="round" stroke-linejoin="round"/>')
SI=('#FFFFFF','#CDD3E4','#9BA3C2','#4E5678')
F['silverDwarf']=('black',moon('pale','#A9A2DC')+cave()+glow(500,900,520,)+statue(*SI,'c','#4AA0D8','<path d="M310 760C300 640 380 580 440 440 480 380 540 380 560 440 620 580 700 640 690 760 600 716 400 716 310 760Z" fill="#CDD3E4"/><path d="M520 396C544 400 556 424 560 440 620 580 700 640 690 760 650 744 610 736 580 732 610 620 580 500 520 396Z" fill="#9BA3C2"/><path d="M304 760C400 712 600 712 696 760L700 808C600 756 400 756 300 808Z" fill="#FFFFFF"/>'+star(500,620,.6,'#4AA0D8'),
  '',at(250,1080,card('c'),1.35,-16)+at(750,1080,card('c'),1.35,16)+arm(270,1240,'#CDD3E4','#4E5678')+arm(730,1240,'#CDD3E4','#4E5678',True)
  +'<g fill="none" stroke="#FFE08A" stroke-width="28" stroke-linecap="round" stroke-linejoin="round"><path d="M130 900V700M80 760 130 700 180 760M870 700V900M820 840 870 900 920 840"/></g>')+star(350,560,.4,'#FFFFFF')+star(690,640,.34,'#FFFFFF')+star(150,560,.3,'#FFFFFF'))
IR=('#8C93B5','#5A6290','#3E4468','#1B1E36')
F['ironDwarf']=('black',moon()+cave()+statue(*IR,'s','#F0525A','<path d="M310 860C290 600 390 500 500 500S710 600 690 860L640 880V770H560L540 900H460L440 770H360V880Z" fill="#5A6290"/><path d="M500 500C610 500 710 600 690 860L640 880V770H580C620 660 590 560 500 500Z" fill="#3E4468"/><path d="M480 490H520V780H480Z" fill="#8C93B5"/><path d="M500 500C470 440 480 380 540 340 530 400 580 420 560 500Z" fill="#C1272D"/>',
  '',at(730,1140,'<path d="M-14-330H14V420H-14Z" fill="#54301A"/><path d="M14-300C100-340 170-330 210-280 190-200 190-150 210-70 170-20 100-10 14-50ZM-14-300C-60-320-90-310-110-290-100-220-100-130-110-60-90-40-60-30-14-50Z" fill="#8C93B5"/><path d="M160-316C184-308 200-294 210-280 190-200 190-150 210-70 200-56 186-42 160-32 130-120 130-230 160-316Z" fill="#DDE1EE"/>',.95,8)
  +at(260,1210,f'<path d="M0-170C60-130 110-124 150-124 154 30 120 130 0 200-120 130-154 30-150-124-110-124-60-130 0-170Z" fill="#3E4468" stroke="#8C93B5" stroke-width="20" stroke-linejoin="round"/>'+suit('s',0,10,64,'#8C93B5'),1.1)+arm(724,1240,'#5A6290','#1B1E36',True)))
# Grubenherr: ein Riese unter Tage, der sich alles nimmt
F['pitLord']=('joker',moon()+cave('#2F2050','#1B1030')+'<path d="M20 1800C40 1340 180 1120 400 1060H600C820 1120 960 1340 980 1800Z" fill="#5E7A5A"/><path d="M600 1060C820 1120 960 1340 980 1800H700C760 1500 720 1260 600 1060Z" fill="#456044"/>'
 +'<path d="M250 1160 700 1800H560L170 1240Z" fill="#54301A"/><circle cx="380" cy="1420" r="50" fill="#E9B949" stroke="#8A5A18" stroke-width="11"/>'
 +at(0,-60,'<path d="M300 860C190 800 130 830 110 900 180 960 250 990 320 980ZM700 860C810 800 870 830 890 900 820 960 750 990 680 980Z" fill="#7A9A70"/><path d="M280 820C270 640 370 540 500 540S730 640 720 820C740 980 680 1160 500 1170 320 1160 260 980 280 820Z" fill="#7A9A70"/><path d="M500 540C630 540 730 640 720 820 740 980 680 1160 500 1170 620 1000 620 740 500 540Z" fill="#5E7A5A"/>'
  '<path d="M330 810C390 770 450 790 480 840L470 860C420 830 380 830 340 850ZM670 810C610 770 550 790 520 840L530 860C580 830 620 830 660 850Z" fill="#33472F"/><path d="M374 880C400 850 450 856 470 890 440 910 400 910 374 880ZM626 880C600 850 550 856 530 890 560 910 600 910 626 880Z" fill="#FFE08A"/><circle cx="430" cy="882" r="15" fill="#2B1410"/><circle cx="570" cy="882" r="15" fill="#2B1410"/>'
  '<path d="M440 960C440 900 560 900 560 960 570 1010 430 1010 440 960Z" fill="#5E7A5A"/><circle cx="474" cy="976" r="11" fill="#33472F"/><circle cx="526" cy="976" r="11" fill="#33472F"/><path d="M380 1050C440 1090 560 1090 620 1050" stroke="#33472F" stroke-width="17" fill="none" stroke-linecap="round"/><path d="M410 1066 396 980 446 1078ZM590 1066 604 980 554 1078Z" fill="#FFFBEF"/>'
  '<path d="M270 720C300 560 390 480 500 480S700 560 730 720C600 670 400 670 270 720Z" fill="#6A7196"/><path d="M500 480C610 480 700 560 730 720 680 700 630 690 580 686 610 600 570 520 500 480Z" fill="#4A5070"/><path d="M300 690 340 590M700 690 660 590" stroke="#33385A" stroke-width="11"/>'+crown(500,560,.9))
 +at(150,1180,torch(0,0),1.1)+at(170,1440,'<path d="M-90 10C-110-60-50-110 20-104 90-100 110-40 90 40 50 90-50 90-90 10Z" fill="#7A9A70"/><path d="M-64-40C-20-54 30-54 70-34M-74 0C-24-14 36-14 82 4" stroke="#456044" stroke-width="13" fill="none" stroke-linecap="round"/>',1.05)
 +at(820,1420,'<path d="M-150-40C-110 80 110 80 150-40L110 150H-110Z" fill="#7A9A70"/>',1)+at(720,1320,card('h'),1.2,-22)+at(810,1290,card('s'),1.2,2)+at(900,1320,card('d'),1.2,24)
 +'<path d="M660 1400C740 1450 900 1450 980 1400 990 1500 940 1560 900 1580H740C690 1560 650 1500 660 1400Z" fill="#7A9A70"/><path d="M730 1420V1490M800 1430V1500M870 1430V1500" stroke="#456044" stroke-width="13" stroke-linecap="round"/>')
# Steinschlag: Felsen stürzen den Hang herab
F['rockfall']=('joker',moon()+'<path d="M-60 300C100 340 160 520 300 640 420 760 440 960 620 1080 800 1200 900 1400 1060 1480V1800H-60Z" fill="#4A4560"/><path d="M-60 300C100 340 160 520 300 640 420 760 440 960 620 1080 800 1200 900 1400 1060 1480V1560C880 1500 760 1300 580 1190 400 1080 380 860 260 740 140 620 80 460-60 420Z" fill="#6B6585"/><path d="M60 900 200 1100 160 1300 320 1500M300 1100 420 1300M560 1400 640 1600" stroke="#332E48" stroke-width="17" fill="none" stroke-linecap="round" stroke-linejoin="round"/>'
 +'<g stroke="#FFE9A8" stroke-width="17" stroke-linecap="round" opacity=".75"><path d="M330 330 420 450M470 420 540 520M250 420 330 520M560 700 640 800M700 560 770 660M760 880 830 980"/></g>'
 +''.join(rock(*r) for r in ((560,650,2.3,20),(790,800,1.4,-30),(400,480,1.0,60),(690,1010,1.2,100),(880,1100,.8,0),(600,400,.6,10),(850,600,.6,40),(880,1290,.9,30)))
 +'<g fill="#C9BFA8" opacity=".5"><circle cx="420" cy="860" r="70"/><circle cx="530" cy="990" r="90"/><circle cx="660" cy="1130" r="80"/><circle cx="800" cy="1250" r="100"/><circle cx="930" cy="1400" r="110"/></g>'
 +''.join(f'<g transform="translate({x} {y}) scale({s})"><path d="M0 0V-60" stroke="#54301A" stroke-width="20"/><path d="M-70-50 0-190 70-50ZM-54-120 0-240 54-120Z" fill="#3E6A4A"/><path d="M0-190 70-50H0ZM0-240 54-120H0Z" fill="#2C4E38"/></g>' for x,y,s in ((160,1560,1.2),(330,1680,1.4),(520,1720,1.1),(80,1720,1.3))))
# Nachbeben: Spalt in der Erde, der Turm wankt
F['aftershock']=('joker',moon()+'<path d="M-60 1080C200 1010 400 1050 500 1060 640 1050 820 1010 1060 1080V1800H-60Z" fill="#54402E"/><path d="M-60 1080C200 1010 400 1050 500 1060 640 1050 820 1010 1060 1080V1130C820 1060 640 1100 500 1110 400 1100 200 1060-60 1130Z" fill="#6E8A4A"/>'
 +at(260,1070,rect(-100,-420,200,430,'#A9AFC9')+rect(30,-420,70,430,'#7D85A8')+'<path d="M-120-420V-510H-70V-470H-25V-510H25V-470H70V-510H120V-420Z" fill="#A9AFC9"/><path d="M-30-300C-30-340 30-340 30-300V-230H-30Z" fill="#1B1530"/><path d="M-90-200-20-150-60-80 10-20" stroke="#33385A" stroke-width="13" fill="none" stroke-linejoin="round"/>',1,-13)
 +at(760,1070,'<path d="M-110-200H110V10H-110Z" fill="#E6D2A6"/><path d="M40-200H110V10H40Z" fill="#C9A570"/><path d="M-150-190 0-350 150-190Z" fill="#C1272D"/><path d="M0-350 150-190H50Z" fill="#8E1A28"/><path d="M-36-110H36V10H-36Z" fill="#54301A"/>',1.05,14)
 +'<path d="M470 1050 540 1050 500 1180 600 1290 520 1400 640 1540 560 1800H400L470 1560 370 1430 450 1290 390 1180Z" fill="#17101F"/><path d="M480 1130 470 1190 540 1290 470 1410 560 1540 500 1800H460L510 1560 420 1430 490 1290 430 1190Z" fill="#F0525A"/><path d="M476 1190 520 1290 450 1420 540 1550 490 1800" stroke="#FFE08A" stroke-width="13" fill="none"/>'
 +'<path d="M390 1180 260 1240 200 1220M600 1290 740 1330 800 1310M370 1430 240 1500M640 1540 780 1600" stroke="#17101F" stroke-width="22" fill="none" stroke-linecap="round" stroke-linejoin="round"/>'
 +'<g fill="none" stroke="#FFE08A" stroke-width="22" stroke-linecap="round"><path d="M60 620C40 680 44 740 70 800M8 660C-4 700-2 740 10 780M390 540C420 590 430 640 424 700M940 800C964 850 966 890 954 940M610 720C590 770 588 810 596 850"/></g>'
 +rock(470,900,.7,20)+rock(560,760,.45,60)+rock(520,1000,.4,0)+rock(120,1240,.5,40)+rock(880,1240,.6,10)+star(130,330,.3)+star(880,360,.3))
