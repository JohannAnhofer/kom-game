"""Pack 9: Geheimnisse der Nacht. Masken, Rätsel und Leute, die mehr wissen."""
from style import *
from pack6 import rect, flame, torch, STONE, STONE2, STONE3, WOOD, WOOD2
import math
F={}
NIGHT='#120F1F'
def bat(x,y,s=1,f=NIGHT): return at(x,y,f'<path d="M0-10C-6-26-14-30-18-44-24-30-34-26-40-16-70-56-120-50-150-20-124-20-112-4-108 18-88 6-70 10-60 30-44 16-20 20 0 50 20 20 44 16 60 30 70 10 88 6 108 18 112-4 124-20 150-20 120-50 70-56 40-16 34-26 24-30 18-44 14-30 6-26 0-10Z" fill="{f}"/>',s)
def hood(a,b,hole=NIGHT):
    """Kapuze mit dunkler Öffnung, darunter der Umhang."""
    return (f'<path d="M10 1740L30 1560C60 1300 190 1160 350 1090L650 1090C810 1160 940 1300 970 1560L990 1740Z" fill="{a}"/><path d="M650 1090C810 1160 940 1300 970 1560L990 1740H640C700 1500 690 1260 600 1090Z" fill="{b}"/>'
     f'<path d="M500 430C320 470 250 660 256 880 260 1030 300 1140 380 1220 460 1290 540 1290 620 1220 700 1140 740 1030 744 880 750 660 680 470 500 430Z" fill="{a}"/><path d="M500 430C680 470 750 660 744 880 740 1030 700 1140 620 1220 580 1256 540 1272 500 1274 640 1160 700 1000 690 840 680 660 620 520 500 430Z" fill="{b}"/>'
     f'<path d="M500 590C390 610 340 740 344 890 348 1030 410 1140 500 1180 590 1140 652 1030 656 890 660 740 610 610 500 590Z" fill="{hole}"/>')
def candle(x,y,h=150,s=1): return at(x,y,rect(-30,0,60,h,'#F4EBD2',10)+rect(8,0,22,h,'#D9C8A4',10)+f'<path d="M-30 14C-34 50-22 60-18 34-10 70 2 60 4 26 14 40 28 40 30 12V0H-30Z" fill="#FFFBEF"/>'+flame(0,-20,.62),s)

# Maskierter: ein Gast auf dem Maskenball, zwei Gesichter
def domino(a,b,trim=GOLD): return f'<path d="M-190-40C-130-90-60-70 0-34 60-70 130-90 190-40 180 50 130 84 70 74 30 66 14 40 0 34-14 40-30 66-70 74-130 84-180 50-190-40Z" fill="{a}"/><path d="M0-34C60-70 130-90 190-40 180 50 130 84 70 74 30 66 14 40 0 34Z" fill="{b}"/><path d="M-190-40C-130-90-60-70 0-34 60-70 130-90 190-40 180 50 130 84 70 74 30 66 14 40 0 34-14 40-30 66-70 74-130 84-180 50-190-40Z" fill="none" stroke="{trim}" stroke-width="13" stroke-linejoin="round"/>'
def holes(f): return f'<path d="M-122-4C-104-34-60-34-34 0-56 30-104 30-122-4ZM122-4C104-34 60-34 34 0 56 30 104 30 122-4Z" fill="{f}"/>'
b,f=bob('#241C40','#4B3D78')
F['masked']=('jack',moon()+b+cloak('#7A1630')+'<path d="M500 1130 420 1740H580Z" fill="#FDFCF7"/>'+collar('#54102A')+neck()+face()
 +at(500,862,domino('#4B2C82','#321C5C')+holes('#FDFCF7'))+'<circle cx="430" cy="862" r="21" fill="#2F9A8E"/><circle cx="430" cy="862" r="10" fill="#1B1530"/><circle cx="574" cy="862" r="21" fill="#2F9A8E"/><circle cx="574" cy="862" r="10" fill="#1B1530"/>'
 +nose()+smile('#A8303F',56,1000,34)+f
 +'<path d="M640 800C700 640 800 560 880 560 860 660 780 760 660 830Z" fill="#E9B949"/><path d="M650 790C680 640 740 520 820 460 830 580 760 720 664 816Z" fill="#C1272D"/><path d="M640 790C640 640 670 530 720 440 760 560 730 700 660 806Z" fill="#2F9A8E"/>'+at(660,806,coin(28))
 +rect(208,880,22,330,WOOD2,8)+at(219,800,'<path d="M-130-110C-60-140 60-140 130-110 140 20 90 140 0 180-90 140-140 20-130-110Z" fill="#FDFCF7"/><path d="M0-132C50-134 96-126 130-110 140 20 90 140 0 180 50 100 50-60 0-132Z" fill="#D6CFE6"/><path d="M-94-26C-76-56-40-56-22-26-44-10-74-10-94-26ZM94-26C76-56 40-56 22-26 44-10 74-10 94-26Z" fill="#1B1530"/><path d="M-60 62C-20 110 20 110 60 62 30 80-30 80-60 62Z" fill="#C1272D"/><path d="M-58 0V34" stroke="#4FA3E0" stroke-width="13" stroke-linecap="round"/>',.95,-8)
 +fist(219,1240,sl='#54102A')+at(786,1130,card('h'),1.0,-12)+at(850,1140,card('s'),1.0,12)+fist(800,1300,True,sl='#54102A')+star(130,520,.3)+star(900,960,.3))
# Schwarze Katze: buckelt vor dem Mond, der Spiegel ist zerbrochen
F['blackCat']=('red',moon()+star(160,240,.3)+star(860,300,.36)+star(120,960,.24)
 +rect(-60,1420,1120,60,'#8A3A2A')+rect(-60,1470,1120,400,'#5A1F1C')+''.join(rect(x,y,180,8,'#33101A') for x in (-20,220,460,700,940) for y in (1560,1720))+''.join(rect(x,1564,8,156,'#33101A') for x in (90,330,570,810))
 +'<path d="M690 1380C900 1400 960 1180 880 1040 820 930 900 820 940 880" fill="none" stroke="#17131F" stroke-width="66" stroke-linecap="round"/>'
 +'<path d="M300 1430C250 1180 330 1000 420 930H590C690 1000 760 1200 740 1430Z" fill="#1E1930"/><path d="M590 930C690 1000 760 1200 740 1430H600C650 1240 640 1060 560 930Z" fill="#120E1E"/>'
 +'<path d="M300 760C280 620 290 520 310 420 370 460 420 520 440 560 480 550 540 550 580 560 600 520 650 460 710 420 730 520 740 620 720 760 710 920 620 1010 510 1010S310 920 300 760Z" fill="#1E1930"/><path d="M510 556C536 554 560 556 580 560 600 520 650 460 710 420 730 520 740 620 720 760 710 920 620 1010 510 1010 640 900 640 700 510 556Z" fill="#120E1E"/><path d="M326 480C356 510 384 540 398 576 366 590 342 610 328 640 320 580 320 530 326 480ZM694 480C664 510 636 540 622 576 654 590 678 610 692 640 700 580 700 530 694 480Z" fill="#8A3F5C"/>'
 +'<path d="M340 770C370 700 450 710 474 790 430 830 370 820 340 770ZM680 770C650 700 570 710 546 790 590 830 650 820 680 770Z" fill="#FFD75E"/><ellipse cx="412" cy="768" rx="13" ry="42" fill="#17101F"/><ellipse cx="608" cy="768" rx="13" ry="42" fill="#17101F"/><circle cx="426" cy="744" r="9" fill="#FFF"/><circle cx="622" cy="744" r="9" fill="#FFF"/>'
 +'<path d="M480 860H540L510 894Z" fill="#E88AA0"/><path d="M510 894V920M510 920C490 946 460 940 450 920M510 920C530 946 560 940 570 920" stroke="#E88AA0" stroke-width="10" fill="none" stroke-linecap="round"/><path d="M390 880 230 850M390 904 226 920M630 880 790 850M630 904 794 920" stroke="#D6CFE6" stroke-width="8" stroke-linecap="round"/>'
 +'<path d="M372 1000C450 1050 570 1050 648 1000L640 1040C560 1086 460 1086 380 1040Z" fill="#C1272D"/>'+at(510,1080,coin(38,'h'))
 +'<path d="M350 1430C330 1300 360 1200 420 1160 470 1200 470 1320 460 1430ZM560 1430C550 1320 560 1200 620 1160 690 1200 700 1320 680 1430Z" fill="#2B2444"/><path d="M340 1430C340 1380 470 1380 470 1430ZM550 1430C550 1380 690 1380 690 1430Z" fill="#3A3158"/>'
 +at(190,1330,'<path d="M-92-120H92V120H-92Z" fill="#C98F2A"/><path d="M-70-98H70V98H-70Z" fill="#BFE3F2"/><path d="M-70-98H20L-70 40Z" fill="#E8F6FC"/><path d="M-10 10-70-60M-10 10-20-98M-10 10 70-50M-10 10 60 98M-10 10-50 98M-10 10 24-30 10-98" stroke="#33506E" stroke-width="8" fill="none"/>',1,-14))
# Sphinx: Löwenkörper, Kopftuch, Rätsel
F['sphinx']=('red',moon()+'<path d="M-80 1180 180 760 440 1180Z" fill="#C98F4A"/><path d="M180 760 440 1180H250Z" fill="#8F5A2C"/><path d="M640 1180 850 860 1080 1180Z" fill="#C98F4A"/><path d="M850 860 1080 1180H900Z" fill="#8F5A2C"/><path d="M-80 1160H1080V1800H-80Z" fill="#7A3A24"/><path d="M-80 1300C200 1240 700 1380 1080 1280V1800H-80Z" fill="#5C2620"/>'
 +'<path d="M180 1700C120 1400 220 1180 380 1100H620C780 1180 880 1400 820 1700Z" fill="#D9A45A"/><path d="M620 1100C780 1180 880 1400 820 1700H640C700 1480 690 1260 580 1100Z" fill="#B17A38"/>'
 +'<path d="M500 470C350 470 270 580 262 720 250 900 210 1040 170 1160H390L410 1000H590L610 1160H830C790 1040 750 900 738 720 730 580 650 470 500 470Z" fill="#E9B949"/>'
 +''.join(f'<path d="M{262-i*13} {740+i*84}C{300-i*6} {720+i*84} {330} {724+i*84} {372} {740+i*84}V{782+i*84}C{330} {766+i*84} {300-i*6} {762+i*84} {258-i*13} {784+i*84}ZM{738+i*13} {740+i*84}C{700+i*6} {720+i*84} {670} {724+i*84} {628} {740+i*84}V{782+i*84}C{670} {766+i*84} {700+i*6} {762+i*84} {742+i*13} {784+i*84}Z" fill="#24508F"/>' for i in range(5))
 +'<path d="M330 540C400 500 600 500 670 540L690 590C590 550 410 550 310 590ZM500 470C440 470 400 480 366 500 450 480 550 480 634 500 600 480 560 470 500 470Z" fill="#24508F"/>'
 +'<path d="M356 690H644C650 800 650 880 632 940 610 1020 556 1070 500 1084 444 1070 390 1020 368 940 350 880 350 800 356 690Z" fill="#E9B27A"/><path d="M500 690H644C650 800 650 880 632 940 610 1020 556 1070 500 1084 590 960 600 820 560 690Z" fill="#CF9258"/><path d="M300 700C380 640 620 640 700 700L704 748C620 690 380 690 296 748Z" fill="#C98F2A"/>'
 +'<path d="M372 830C400 790 460 794 482 832 456 862 402 862 372 830ZM628 830C600 790 540 794 518 832 544 862 598 862 628 830Z" fill="#FFFBEF"/><circle cx="430" cy="830" r="20" fill="#1B6E5A"/><circle cx="570" cy="830" r="20" fill="#1B6E5A"/><path d="M340 846C370 780 460 776 486 830M660 846C630 780 540 776 514 830M372 836 320 850M628 836 680 850" stroke="#1B1530" stroke-width="13" fill="none" stroke-linecap="round"/><path d="M366 770C400 748 450 750 480 768M634 770C600 748 550 750 520 768" stroke="#1B1530" stroke-width="15" fill="none" stroke-linecap="round"/>'
 +'<path d="M484 846 468 930C480 946 520 946 532 930L516 846Z" fill="#B87A42"/>'+lips('#A8303F')+'<path d="M470 1084H530L520 1190H480Z" fill="#24508F"/><path d="M478 1110H524M480 1140H521M482 1168H519" stroke="#E9B949" stroke-width="10"/>'
 +'<path d="M500 510 552 584 500 664 448 584Z" fill="#2FA36B" stroke="#FFE9A8" stroke-width="11" stroke-linejoin="round"/><path d="M500 510 552 584 500 664Z" fill="#1F7A50"/>'
 +''.join(f'<path d="M{x} 1700C{x} 1500 {x+20} 1420 {x+100} 1420S{x+200} 1500 {x+200} 1700Z" fill="#E9B27A"/><path d="M{x+66} 1700V1600M{x+134} 1700V1600" stroke="#8F5A2C" stroke-width="11" stroke-linecap="round"/>' for x in (200,600))
 +glow(500,1420,240)+'<path d="M440 1390C440 1290 570 1290 570 1380 570 1440 504 1430 504 1500" fill="none" stroke="#FFF3CC" stroke-width="36" stroke-linecap="round"/><circle cx="504" cy="1566" r="24" fill="#FFF3CC"/>'+star(150,420,.3)+star(870,470,.34))
# Mitternacht: Der Mond ist eine stehen gebliebene Uhr
F['midnight']=('red','<circle cx="500" cy="600" r="560" fill="#C9C3E8" opacity=".10"/><circle cx="500" cy="600" r="465" fill="#C9C3E8" opacity=".14"/>'
 +'<path d="M150 1800V900H850V1800Z" fill="#33244A"/><path d="M620 900H850V1800H620Z" fill="#211733"/><path d="M60 860H940V950H60Z" fill="#4B3868"/>'+''.join(rect(x,1010,56,56,'#241A38',6) for x in (190,290,650,760))
 +'<circle cx="500" cy="600" r="420" fill="#8A5A18"/><circle cx="500" cy="600" r="400" fill="#E9B949"/><circle cx="500" cy="600" r="352" fill="url(#pale)"/>'
 +''.join(f'<path d="M500 {272 if i%3 else 268}V{306 if i%3 else 336}" stroke="#241C40" stroke-width="{13 if i%3 else 26}" stroke-linecap="round" transform="rotate({i*30} 500 600)"/>' for i in range(12))
 +'<path d="M500 640 462 600 486 420 470 410 500 330 530 410 514 420 538 600Z" fill="#241C40"/><path d="M500 680 478 600 500 292 522 600Z" fill="#C1272D"/><circle cx="500" cy="600" r="38" fill="#241C40"/><circle cx="500" cy="600" r="17" fill="#E9B949"/>'
 +'<path d="M320 1800V1330C320 1180 680 1180 680 1330V1800Z" fill="#17101F"/>'+glow(500,1420,240)
 +'<path d="M500 1200V1290M430 1290H570" stroke="#8A5A18" stroke-width="24" stroke-linecap="round"/><path d="M500 1290C400 1290 400 1400 390 1470 384 1520 350 1540 340 1570H660C650 1540 616 1520 610 1470 600 1400 600 1290 500 1290Z" fill="url(#moon)"/><path d="M500 1290C600 1290 600 1400 610 1470 616 1520 650 1540 660 1570H560C560 1460 560 1360 500 1290Z" fill="#B97F22"/><circle cx="500" cy="1600" r="38" fill="#C98F2A"/>'
 +'<g fill="none" stroke="#C9C3E8" stroke-width="16" stroke-linecap="round" opacity=".8"><path d="M250 1360C220 1420 220 1480 250 1540M750 1360C780 1420 780 1480 750 1540"/></g>'
 +bat(170,250,.9)+bat(850,190,.7)+bat(900,760,.55)+star(80,520,.26)+star(930,440,.3))
# Geheimgang: Hinter dem Bücherregal geht es weiter
def books(x,y,w,seq):
    o='';p=x
    for bw,h,c in seq:
        o+=rect(p,y-h,bw,h,c,5)+rect(p,y-h+22,bw,12,GOLD);p+=bw+5
    return o
cs=('#C1272D','#24508F','#2F827E','#8A5A34','#57245D','#C98F2A','#3C6B4A')
F['secretPassage']=('red',rect(-60,-200,1120,2100,'#6E1D2B')+rect(40,140,920,1700,WOOD2)+rect(70,170,860,1700,'#33190E')
 +''.join(books(84,y,0,[(34+(i*7+y)%16,150+(i*37+y)%60,cs[(i*3+y//50)%7]) for i in range(5)])+rect(70,y,250,30,WOOD) for y in (430,700,970,1240,1510,1780))
 +rect(330,230,600,1600,'#17101F')+'<path d="M330 1800V230H930V1800Z" fill="#241C38"/><path d="M400 1800V520C400 330 860 330 860 520V1800Z" fill="#0F0B1A"/>'
 +'<path d="M400 1800V520C400 330 860 330 860 520V1800" fill="none" stroke="#6B6585" stroke-width="40" stroke-dasharray="90 12"/>'
 +glow(630,800,420)+''.join(f'<path d="M{440+i*24} {1700-i*120}H{820-i*24}V{1760-i*120}H{440+i*24}Z" fill="{c1}"/><path d="M{440+i*24} {1760-i*120}H{820-i*24}V{1820-i*120}H{440+i*24}Z" fill="{c2}"/>' for i,(c1,c2) in enumerate((('#8B85A6','#4A4560'),('#7C769A','#423D58'),('#6B6585','#393450'),('#5C5676','#302B46'),('#4A4560','#28233C'))))
 +'<path d="M548 1140C540 960 560 800 630 780S720 960 712 1140Z" fill="#120E1E"/><circle cx="630" cy="740" r="64" fill="#120E1E"/>'+at(752,870,lantern(),.72)+'<path d="M690 860 752 790" stroke="#120E1E" stroke-width="32" stroke-linecap="round"/>'
 +'<path d="M930 1840V210L780 330V1800Z" fill="#A8703F"/><path d="M930 1840V210L906 230V1834Z" fill="#54301A"/>'+''.join(f'<path d="M{800+i*21} {y+(14 if y>900 else -14)*0}V{y-150-(i*37+y)%40}h17V{y}Z" fill="{cs[(i*2+y//50)%7]}"/>' for y in (560,830,1100,1370,1640) for i in range(5))+''.join(f'<path d="M786 {y}H912V{y+24}H786Z" fill="#7A4A24"/>' for y in (560,830,1100,1370,1640))
 +star(520,480,.3)+star(740,560,.24))
# Gedankenleserin: drittes Auge, fremde Karten in den Gedanken
b,f=longhair('#6B3FA0','#A77BD8','#47277A')
F['mindReader']=('black',moon('pale','#A9A2DC')+b+cloak('#1E6A74')+collar('#0F3F4A')+brooch('c')+neck()+face()+look('#8E5BC8',866,lid='#6B4A9C')+brows('#47277A',-6,806)+nose()+lips('#B03A6A')+f
 +'<path d="M356 700C420 660 580 660 644 700" stroke="#E9B949" stroke-width="16" fill="none"/>'+glow(500,690,190)+'<path d="M426 690C460 640 540 640 574 690 540 736 460 736 426 690Z" fill="#FFFBEF" stroke="#E9B949" stroke-width="13"/><circle cx="500" cy="688" r="26" fill="#2FA0B0"/><circle cx="500" cy="688" r="11" fill="#1B1530"/>'
 +'<g fill="none" stroke="#9FE3EC" stroke-width="16" stroke-linecap="round"><path d="M430 560C460 530 540 530 570 560M390 500C440 450 560 450 610 500M350 440C420 370 580 370 650 440"/></g>'
 +''.join(at(x,y,'<ellipse rx="150" ry="128" fill="#FDFCF7" opacity=".92"/>'+at(-32,0,card(k1),.88,-12)+at(36,0,card(k2),.88,12)) for x,y,k1,k2 in ((190,250,'h','s'),(810,250,'d','c')))
 +'<g fill="#FDFCF7" opacity=".92"><circle cx="280" cy="420" r="28"/><circle cx="326" cy="486" r="17"/><circle cx="720" cy="420" r="28"/><circle cx="674" cy="486" r="17"/></g>'
 +hand(196,1130,sl='#154B56',s=.95)+hand(804,1130,True,sl='#154B56',s=.95)+star(120,760,.3)+star(890,760,.3))
# Geheimrat: Perücke, Monokel und eine versiegelte Rolle
F['privyCouncil']=('black',moon()+cloak('#24508F')+'<path d="M10 1740L20 1600C40 1330 170 1180 350 1120L430 1108 470 1740Z" fill="#2E63AE"/><path d="M500 1120V1740" stroke="#17366A" stroke-width="14"/>'+''.join(at(500,y,coin(24)) for y in (1420,1530,1640))
 +'<path d="M500 520C310 520 250 660 250 820 200 860 200 960 246 990 210 1040 230 1130 300 1150H700C770 1130 790 1040 754 990 800 960 800 860 750 820 750 660 690 520 500 520Z" fill="#E4E0F0"/>'
 +neck('#D9AE9C')+face('#F0CDB8')+look('#6B7BA8',870)+brows('#BDB6D4',10,812,24)+bignose('#D99A82',952)+cheeks('#D98A80')+'<path d="M446 1016C480 1006 520 1006 554 1016" stroke="#8E2A35" stroke-width="12" fill="none" stroke-linecap="round"/><path d="M400 990 416 1010M600 990 584 1010" stroke="#D09A88" stroke-width="8" stroke-linecap="round"/>'
 +'<path d="M500 540C360 540 310 650 320 790 380 760 420 720 440 680 480 720 560 720 580 680 600 720 640 760 680 790 690 650 640 540 500 540Z" fill="#FDFCF7"/><path d="M420 620C450 590 550 590 580 620M390 690C360 730 350 740 340 750M610 690C640 730 650 740 660 750" stroke="#C9C3DC" stroke-width="11" fill="none" stroke-linecap="round"/>'
 +''.join(f'<ellipse cx="{x}" cy="{y}" rx="62" ry="42" fill="#FDFCF7"/><ellipse cx="{x}" cy="{y}" rx="32" ry="19" fill="none" stroke="#C9C3DC" stroke-width="10"/>' for x in (290,710) for y in (850,940,1030))
 +'<circle cx="568" cy="870" r="62" fill="#CFF3FB" opacity=".25"/><circle cx="568" cy="870" r="62" fill="none" stroke="#E9B949" stroke-width="13"/><path d="M600 926C640 1010 620 1100 590 1180" stroke="#E9B949" stroke-width="7" fill="none"/>'
 +'<path d="M430 1110C400 1130 400 1180 420 1220L470 1390 500 1330 530 1390 580 1220C600 1180 600 1130 570 1110Z" fill="#FDFCF7"/><path d="M500 1330 530 1390 580 1220C600 1180 600 1130 570 1110H500Z" fill="#DAD4E8"/>'
 +at(200,1010,'<path d="M-50-190H50V170H-50Z" fill="#F4E9D2"/><path d="M14-190H50V170H14Z" fill="#D9C8A4"/><path d="M-64-200H64V-170H-64ZM-64 150H64V180H-64Z" fill="#C98F2A"/><path d="M-54-40H54V0H-54Z" fill="#8E1A28"/><circle cx="0" cy="-20" r="46" fill="#C1272D"/>'+suit('c',0,-20,22,'#5E1026'),1,-10)+fist(214,1290,sl='#17366A')
 +at(806,1050,'<path d="M0 150C-14 40 20-120 90-200 120-100 90 40 30 150Z" fill="#FDFCF7"/><path d="M0 150C10 40 50-90 90-200 120-100 90 40 30 150Z" fill="#C9C3DC"/><path d="M14 210 44-10" stroke="#54301A" stroke-width="13" stroke-linecap="round"/>',1,-8)+fist(806,1290,True,sl='#17366A')+star(120,560,.3)+star(890,640,.3))
# Geheimbund: drei Kapuzen um eine Kerze
def member(x,y,s,a,b,eyec): return at(x,y,at(-500,-900,hood(a,b)+f'<path d="M410 880C436 856 466 862 480 890 456 904 428 902 410 880ZM590 880C564 856 534 862 520 890 544 904 572 902 590 880Z" fill="{eyec}"/>'),s)
F['secretSociety']=('black',moon('pale','#A9A2DC')+member(230,900,.72,'#2C2049','#1A1330','#9FE3EC')+member(770,900,.72,'#2C2049','#1A1330','#9FE3EC')+member(500,840,.92,'#5B2350','#3A1536','#FFD75E')
 +glow(500,1290,380)+candle(500,1290,230,1.1)+'<path d="M120 1530H880L960 1800H40Z" fill="#3A2B5E"/><path d="M90 1500H910V1560H90Z" fill="#574388"/>'
 +''.join(at(x,1500,card(None,'#FDFCF7')+f'<path d="M-40 0C-20-28 20-28 40 0 20 28-20 28-40 0Z" fill="none" stroke="#3A1536" stroke-width="9"/><circle r="13" fill="#3A1536"/>',1.1,r) for x,r in ((250,-20),(360,-6),(640,6),(750,20)))+star(110,360,.3)+star(890,330,.36))
# Abgrund: Karten stürzen in die Tiefe
F['abyss']=('black',moon()+'<path d="M-80 900H330L300 980 340 1080 280 1200 330 1340 260 1480 300 1800H-80Z" fill="#4A4560"/><path d="M330 900 300 980 340 1080 280 1200 330 1340 260 1480 300 1800H180L210 1500 150 1340 220 1180 160 1040 220 900Z" fill="#332E48"/>'
 +'<path d="M1080 900H670L710 1000 660 1110 730 1240 680 1370 740 1500 700 1800H1080Z" fill="#6B6585"/><path d="M670 900 710 1000 660 1110 730 1240 680 1370 740 1500 700 1800H820L790 1500 850 1350 790 1210 840 1080 780 900Z" fill="#4A4560"/>'
 +'<path d="M330 900 300 980 340 1080 280 1200 330 1340 260 1480 300 1800H700L740 1500 680 1370 730 1240 660 1110 710 1000 670 900Z" fill="#0B0914"/>'
 +'<path d="M-80 870C80 850 200 880 336 866L330 930C200 940 80 920-80 940ZM1080 870C920 850 800 880 664 866L670 930C800 940 920 920 1080 940Z" fill="#3C6B4A"/>'
 +'<path d="M336 880C420 960 440 940 520 960M664 880C600 940 580 950 556 958" stroke="#8A5A34" stroke-width="22" fill="none" stroke-linecap="round"/><path d="M380 916V976M440 944V1000M620 916V970" stroke="#8A5A34" stroke-width="13" stroke-linecap="round"/><path d="M336 800C400 860 440 870 500 930M664 800C620 850 600 860 574 900" stroke="#D9B27A" stroke-width="13" fill="none" stroke-linecap="round"/>'+rect(310,760,26,130,WOOD2,6)+rect(664,760,26,130,WOOD2,6)
 +'<g stroke="#9FA8D8" stroke-width="11" stroke-linecap="round" opacity=".6"><path d="M430 1060V1180M590 1140V1270M500 1420V1540M400 1460V1560M620 1500V1600"/></g>'
 +at(480,780,card('s'),1.25,-24)+at(600,1040,card('h'),1.1,34)+at(410,1260,card('s'),.95,-50)+at(560,1400,card('d'),.75,20)+at(480,1600,card('c'),.55,-30)
 +'<path d="M150 870C150 780 130 740 90 690M150 800 200 730M110 740 60 760" stroke="#241A38" stroke-width="18" fill="none" stroke-linecap="round"/>'+star(860,320,.36)+star(140,340,.3))
# Phantom: halb durchsichtig, nur Maske und Handschuhe sind zu sehen
F['phantom']=('joker',moon('pale','#B58CE0')
 +'<path d="M500 420C300 460 220 680 210 960 200 1240 120 1420 60 1640 160 1600 220 1660 280 1720 350 1620 430 1700 500 1760 570 1700 650 1620 720 1720 780 1660 840 1600 940 1640 880 1420 800 1240 790 960 780 680 700 460 500 420Z" fill="#5E3A8C" opacity=".78"/><path d="M500 420C700 460 780 680 790 960 800 1240 880 1420 940 1640 840 1600 780 1660 720 1720 700 1690 680 1674 660 1672 720 1300 700 700 500 420Z" fill="#331D55" opacity=".8"/>'
 +'<path d="M500 560C380 580 330 720 336 880 342 1030 400 1140 500 1190 600 1140 658 1030 664 880 670 720 620 580 500 560Z" fill="#150C24"/>'
 +'<path d="M500 640C420 640 370 690 370 800 370 950 420 1060 500 1100Z" fill="#FDFCF7"/><path d="M500 640V1100C470 1086 446 1062 426 1030 470 1000 480 960 484 900L500 880Z" fill="#D6CFE6"/><path d="M392 830C420 790 460 800 480 840 450 866 412 862 392 830Z" fill="#150C24"/><circle cx="440" cy="836" r="14" fill="#FF5E7A"/><path d="M608 830C580 790 540 800 520 840 550 866 588 862 608 830Z" fill="#FF5E7A"/><circle cx="562" cy="836" r="10" fill="#150C24"/><path d="M430 1000C450 1016 476 1020 500 1018" stroke="#150C24" stroke-width="10" fill="none" stroke-linecap="round"/>'
 +'<path d="M250 460H750C780 460 780 510 750 510H250C220 510 220 460 250 460Z" fill="#1B1030"/><path d="M340 470 320 170H680L660 470Z" fill="#241640"/><path d="M560 170H680L660 470H580Z" fill="#150C24"/><path d="M334 400H666L662 460H338Z" fill="#C1272D"/>'
 +at(170,1080,cardback(),1.15,-20)+hand(210,1250,skin='#FDFCF7',sl='#331D55',s=.95)+hand(790,1250,True,skin='#FDFCF7',sl='#241640',s=.95)+at(830,1080,card(None,'#D6CFE6'),1.15,20)+star(830,1080,.4,'#8E4594')
 +'<g fill="none" stroke="#D6B8F5" stroke-width="22" stroke-linecap="round" opacity=".45"><path d="M80 1520C200 1460 260 1560 380 1500M620 1540C740 1480 800 1580 920 1500M340 1620C440 1570 540 1660 660 1600"/></g>'+star(110,520,.3)+star(890,560,.3))
# Siebter Sinn: ein Auge mit sieben Strahlen
F['seventhSense']=('joker',moon()+glow(500,760,640)
 +''.join(at(500,780,f'<path d="M-46-330 0-560 46-330C20-344-20-344-46-330Z" fill="{"#FFE9A8" if i%2==0 else "#F3B63C"}" stroke="#8A4F12" stroke-width="7" stroke-linejoin="round"/>'+star(0,-600,.26,'#FFFFFF'),1,(i-3)*360/7) for i in range(7))
 +'<circle cx="500" cy="780" r="310" fill="#331D55"/><circle cx="500" cy="780" r="310" fill="none" stroke="#E9B949" stroke-width="24"/><circle cx="500" cy="780" r="268" fill="none" stroke="#8E5BC8" stroke-width="7" stroke-dasharray="4 26" stroke-linecap="round"/>'
 +'<path d="M250 780C330 640 670 640 750 780 670 920 330 920 250 780Z" fill="#FDFCF7"/><path d="M250 780C330 640 670 640 750 780 670 700 330 700 250 780Z" fill="#C9C3DC"/><circle cx="500" cy="776" r="104" fill="#8E3FC0"/><circle cx="500" cy="776" r="76" fill="#5A2090"/><circle cx="500" cy="776" r="46" fill="#150C24"/><circle cx="536" cy="740" r="22" fill="#FFFFFF"/><path d="M250 780C330 640 670 640 750 780" fill="none" stroke="#1B1030" stroke-width="24" stroke-linecap="round"/><path d="M330 676 296 620M420 634 400 570M500 622V556M580 634 600 570M670 676 704 620" stroke="#1B1030" stroke-width="17" stroke-linecap="round" transform="translate(0 14)"/>'
 +at(500,1400,'<path d="M-150-120H150L170-90V120L0 220-170 120V-90Z" fill="#8E3FC0"/><path d="M0-120H150L170-90V120L0 220Z" fill="#6B2C96"/><path d="M-150-120H150L170-90V120L0 220-170 120V-90Z" fill="none" stroke="#E9B949" stroke-width="16" stroke-linejoin="round"/><path d="M-76-62H76L-16 134" fill="none" stroke="#FFE9A8" stroke-width="44" stroke-linecap="round" stroke-linejoin="round"/>',.95)
 +star(160,1280,.4)+star(840,1280,.4)+star(260,1490,.24)+star(740,1490,.24))
# Namenloser: Unter der Kapuze ist nur ein Fragezeichen
F['nameless']=('joker',moon()+hood('#4A3A6E','#2C2049','#0E0A18')+glow(500,880,300)
 +'<path d="M410 800C410 660 600 660 600 800 600 890 504 880 504 980" fill="none" stroke="#FFE08A" stroke-width="50" stroke-linecap="round"/><circle cx="504" cy="1064" r="32" fill="#FFE08A"/>'
 +'<path d="M380 1220C440 1290 560 1290 620 1220" stroke="#E9B949" stroke-width="13" fill="none" stroke-linecap="round"/>'+at(500,1300,coin(44)+'<circle r="17" fill="#0E0A18"/>')
 +at(190,1090,card(None),1.15,-16)+at(810,1090,card(None),1.15,16)+''.join(at(x,1090,'<path d="M-20-20C-20-52 22-52 22-20 22 4 0 0 0 24" fill="none" stroke="#6B3FA0" stroke-width="13" stroke-linecap="round"/><circle cy="48" r="9" fill="#6B3FA0"/>',1.15,r) for x,r in ((190,-16),(810,16)))
 +fist(214,1300,skin='#2C2049',line='#5E4A8C',sl='#3A2B5E')+fist(786,1300,True,skin='#2C2049',line='#5E4A8C',sl='#241A40')
 +star(140,400,.34)+star(870,360,.3)+star(890,780,.24))
