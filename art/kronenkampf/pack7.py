"""Pack 7: Piraten, ihr Schatz und alles, was auf See dazugehört."""
from style import *
from pack6 import rect, flag, wheel, WOOD, WOOD2, STONE, STONE2, STONE3
F={}
# Ein Wellenkamm quer über die ganze Karte.
SURF='q50 -54 110 -12 q-6 -34 40 -34 q-20 40 50 46'*9
STEEL='#DDE1EE';STEEL2='#9BA3C2'
def bandana(c,d,k=None):
    """Kopftuch mit Knoten an der Seite."""
    return (f'<path d="M690 720C760 720 820 760 850 830 800 830 760 810 730 790 770 850 780 900 770 950 720 900 690 830 676 760Z" fill="{d}"/>'
     f'<path d="M318 760C300 600 380 520 500 520S700 600 682 760C580 700 420 700 318 760Z" fill="{c}"/><path d="M500 520C620 520 700 600 682 760 640 736 600 722 560 718 590 640 570 570 500 520Z" fill="{d}"/>'
     f'<path d="M318 760C420 700 580 700 682 760L690 800C580 744 420 744 312 800Z" fill="{d}"/>'
     +''.join(f'<circle cx="{x}" cy="{y}" r="15" fill="{CREAM}"/>' for x,y in ((400,630),(480,580),(470,680),(570,630),(630,690)))+(suit(k,480,630,46,CREAM) if k else ''))
def patch(x=432): return f'<path d="M330 800 {x} 850 680 760" stroke="#17101F" stroke-width="13" fill="none"/><path d="M{x-56} 836C{x-20} 820 {x+20} 820 {x+56} 836 {x+54} 890 {x+24} 916 {x} 916 {x-24} 916 {x-54} 890 {x-56} 836Z" fill="#17101F"/>'
def tricorn(c,d,trim=GOLD,badge=''):
    return (f'<path d="M330 700C330 560 400 480 500 480S670 560 670 700Z" fill="{c}"/><path d="M500 480C600 480 670 560 670 700H540C590 620 570 540 500 480Z" fill="{d}"/>'
     f'<path d="M160 640C200 560 300 600 380 610 440 616 470 590 500 560 530 590 560 616 620 610 700 600 800 560 840 640 800 720 660 760 500 760S200 720 160 640Z" fill="{c}"/><path d="M500 560C530 590 560 616 620 610 700 600 800 560 840 640 800 720 660 760 500 760Z" fill="{d}"/>'
     f'<path d="M160 640C200 560 300 600 380 610 440 616 470 590 500 560 530 590 560 616 620 610 700 600 800 560 840 640" fill="none" stroke="{trim}" stroke-width="16" stroke-linecap="round" stroke-linejoin="round"/>{badge}')
def shirt(a,b):
    """Gestreiftes Hemd."""
    s=''.join(f'<path d="M-20 {y}C200 {y-60} 800 {y-60} 1020 {y}V{y+52}C800 {y-8} 200 {y-8}-20 {y+52}Z" fill="{b}"/>' for y in range(1210,1800,104))
    return cloak(a)+f'<clipPath id="shirt"><path d="M10 1740L20 1600C40 1330 170 1180 350 1120L650 1120C830 1180 960 1330 980 1600L990 1740Z"/></clipPath><g clip-path="url(#shirt)">{s}</g>'
def sabre(s=1): return f'<path d="M-24 0C-30-200-10-420 110-560 120-400 90-180 30 0Z" fill="{STEEL}"/><path d="M4 0C10-200 40-400 110-560 120-400 90-180 30 0Z" fill="{STEEL2}"/><path d="M-80 0C-60-34 60-34 90 0 60 24-50 24-80 0Z" fill="{GOLD}"/><path d="M-14 10H26L22 120H-10Z" fill="#54301A"/><path d="M70 0C120 40 100 110 20 122" fill="none" stroke="{GOLD}" stroke-width="16"/><circle cx="6" cy="130" r="20" fill="{GOLD}"/>'
def gem(s=1): return f'<path d="M-130-60-70-130H70L130-60 0 130Z" fill="#E0304A"/><path d="M-130-60H130L0 130Z" fill="#B3142B"/><path d="M-70-130-40-60 0-130 40-60 70-130ZM-40-60 0 130 40-60Z" fill="#F0697B"/><path d="M-40-60H40L0-130Z" fill="#FFB3BC"/><path d="M-130-60-70-130H70L130-60 0 130Z" fill="none" stroke="#7A0E1E" stroke-width="9" stroke-linejoin="round"/>'
def ship(s=1): return f'<path d="M-200 40H200L150 130H-140Z" fill="{WOOD}"/><path d="M-200 40H200L190 62H-190Z" fill="{GOLD}"/><path d="M-90 40V-190M60 40V-250" stroke="{WOOD2}" stroke-width="14"/><path d="M-170-160C-120-140-60-140-14-160V-10C-60-30-120-30-170-10ZM-30-220C30-200 90-200 150-220V-10C90-30 30-30-30-10Z" fill="#1B1530"/><circle cx="60" cy="-120" r="30" fill="{CREAM}"/><path d="M60-250 130-276 60-300Z" fill="{RED}"/>'
def rope(d,w=30): return f'<path d="{d}" stroke="#8A5A34" stroke-width="{w}" fill="none" stroke-linecap="round" stroke-linejoin="round"/><path d="{d}" stroke="#D9B27A" stroke-width="{w*.62:.0f}" fill="none" stroke-linecap="round" stroke-linejoin="round" stroke-dasharray="{w*.5:.0f} {w*.7:.0f}"/>'
def ball(x,y,r): return f'<circle cx="{x}" cy="{y}" r="{r}" fill="#241F38"/><circle cx="{x-r*.32}" cy="{y-r*.34}" r="{r*.24}" fill="#6A7196"/>'

# Ausguck: im Mastkorb mit Fernrohr
b,f=bob('#3B2430','#6A4356')
F['lookout']=('red',moon()+''
 +rect(470,60,60,1740,WOOD)+rect(506,60,24,1740,WOOD2)+rect(40,250,920,36,WOOD2,18)+'<path d="M80 286C200 400 200 640 90 760 260 720 400 720 470 740V286ZM530 286V740C600 720 740 720 910 760 800 640 800 400 920 286Z" fill="#F4E9D2"/><path d="M530 286V740C600 720 740 720 910 760 800 640 800 400 920 286Z" fill="#D9C8A4"/>'
 +flag(500,80,'#1B1530',.8)
 +b+tunic('#24508F')+neck()+face()+look('#5B8C5A',862,dx=14)+brows('#3B2430',-12,804)+nose()+cheeks()+smile('#A8303F',54,994,34)+f+bandana('#C1272D','#8E1A28')
 +at(690,900,f'<path d="M-90-34H130V34H-90Z" fill="{GOLD}"/><path d="M130-50H290V50H130Z" fill="#C98F2A"/><path d="M290-64H330V64H290Z" fill="{WOOD2}"/><path d="M-90-34H130V-10H-90Z" fill="#FFE08A"/><ellipse cx="330" cy="0" rx="18" ry="60" fill="#8FD3F0"/>',.9,-16)
 +fist(790,1010,True,sl='#17366A')
 +'<path d="M90 1290H910L850 1800H150Z" fill="#8A5A34"/><path d="M560 1290H910L850 1800H590Z" fill="#6E4326"/>'+''.join(f'<path d="M{x} 1300 {x+(500-x)*.12:.0f} 1800" stroke="{WOOD2}" stroke-width="11"/>' for x in (210,350,500,650,790))+rect(60,1250,880,70,GOLD,20)+rect(110,1500,780,40,'#C98F2A',10)
 +star(140,900,.34)+star(890,1130,.3))
# Bootsmann: kräftig, Pfeife am Band, zwei Karten statt einer
F['boatswain']=('red',moon()+shirt('#FDFCF7','#24508F')+'<path d="M10 1740L20 1600C40 1330 170 1180 350 1120L420 1108C400 1300 380 1540 390 1740ZM990 1740 980 1600C960 1330 830 1180 650 1120L580 1108C600 1300 620 1540 610 1740Z" fill="#6E1D2B"/>'
 +neck('#C99683')+ears('#D9A48C')+broad('#EBC0A6')+look('#4A6A8C',866)+brows('#54301A',12,806,24)+bignose('#D99A82',952)+beard('#8A4B24',1230,'#B4713E')+moustache('#A8602F',984,.98)+'<path d="M470 1046C486 1058 514 1058 530 1046" stroke="#7A1F2E" stroke-width="12" fill="none" stroke-linecap="round"/>'
 +bandana('#24508F','#17366A')+f'<circle cx="332" cy="960" r="26" fill="none" stroke="{GOLD}" stroke-width="12"/>'
 +'<path d="M400 1120C420 1300 470 1380 500 1420 530 1380 580 1300 600 1120" fill="none" stroke="#F1E2C2" stroke-width="12"/>'+at(500,1450,f'<path d="M-70-24H60C100-24 110 40 60 40H20C0 40-4 10-20 10H-70Z" fill="{STEEL}" stroke="#6A7196" stroke-width="8"/><circle cx="50" cy="8" r="18" fill="#6A7196"/>',1,-6)
 +at(180,1130,card('d'),1.35,-20)+at(270,1110,card('d'),1.35,4)+fist(236,1290,skin='#EBC0A6',sl='#54141F')
 +rope('M790 1250C700 1300 720 1420 820 1420S930 1300 840 1250 690 1330 740 1430 900 1450 910 1350',34)+fist(806,1330,True,skin='#EBC0A6',sl='#54141F')+rope('M760 1420C700 1500 720 1620 690 1760',34))
# Kanonier: Kanone, Lunte, Augenklappe
F['gunner']=('black',moon()+cloak('#7A4A24')+'<path d="M400 1130 500 1330 600 1130V1740H400Z" fill="#F1E2C2"/>'
 +neck()+ears()+face()+look('#7BA05A',862)+brows('#17101F',18,804,20)+patch(432)+nose()+smile('#8E2A35',50,1000,-14)+'<path d="M390 990C420 1080 580 1080 610 990 620 1040 580 1100 500 1100S380 1040 390 990Z" fill="#17101F" opacity=".8"/>'
 +bandana('#C1272D','#8E1A28')
 +at(780,980,f'<path d="M0 240V-150" stroke="{WOOD}" stroke-width="26" stroke-linecap="round"/><path d="M0-150C30-190-20-220 14-260" stroke="#D9B27A" stroke-width="14" fill="none" stroke-linecap="round"/>'+glow(14,-270,150)+star(14,-270,.42,'#FFE08A')+star(14,-270,.22,'#FFFFFF'),1,8)+fist(790,1150,True,sl='#54301A')
 +'<g fill="#C9CEDF" opacity=".4"><circle cx="120" cy="1090" r="80"/><circle cx="50" cy="990" r="100"/><circle cx="190" cy="980" r="60"/></g>'
 +'<path d="M170 1290C140 1290 130 1470 170 1470L700 1560C860 1580 930 1500 920 1380S820 1210 690 1230Z" fill="#33385A"/><path d="M170 1290 690 1230C780 1218 850 1250 890 1310 600 1300 380 1340 160 1350 156 1310 160 1290 170 1290Z" fill="#5A6290"/><path d="M296 1276 316 1498M560 1244 580 1540" stroke="#C98F2A" stroke-width="30"/><ellipse cx="166" cy="1380" rx="46" ry="106" fill="#6A7196"/><ellipse cx="160" cy="1380" rx="30" ry="78" fill="#120F1F"/><circle cx="944" cy="1390" r="42" fill="#33385A"/>'
 +at(480,1640,wheel(150))+at(800,1650,wheel(140))+ball(120,1690,64)+ball(236,1720,64)+ball(180,1620,64))
# Ankerwache: Mantel, Laterne, Anker
b,f=longhair('#2A2440','#5A5080')
F['anchorWatch']=('black',moon('pale','#A9A2DC')+waves(1010)+b+cloak('#1F4A5A')+'<path d="M262 1040C340 1090 420 1130 500 1140 580 1130 660 1090 738 1040 770 1140 720 1240 500 1260 280 1240 230 1140 262 1040Z" fill="#2C6E7A"/>'
 +neck()+face()+look('#4A6A8C',866,lid='#D9AE9C')+brows('#2A2440',4,808)+nose()+lips('#9E3A48')+f
 +'<path d="M300 740C290 580 380 500 500 500S710 580 700 740L720 800C600 740 400 740 280 800Z" fill="#E9B949"/><path d="M500 500C620 500 710 580 700 740L720 800C680 780 630 766 580 760 610 660 590 570 500 500Z" fill="#C98F2A"/>'
 +glow(190,1160,280)+at(190,1150,lantern(),1.2)+fist(200,1370,sl='#17394A')
 +at(690,1330,f'<g fill="none" stroke="{STEEL2}" stroke-linecap="round"><path d="M0-250V300" stroke-width="52"/><path d="M-130-150H130" stroke-width="44"/><path d="M-230 110C-210 260-80 320 0 330 80 320 210 260 230 110" stroke-width="54"/><circle cy="-310" r="54" stroke-width="30"/></g><path d="M-300 150-222 50-160 160ZM300 150 222 50 160 160Z" fill="{STEEL2}"/><path d="M14-250V310C90 300 200 250 224 120" fill="none" stroke="#6A7196" stroke-width="20" stroke-linecap="round"/>',.92,10)
 +rope('M640 1010C500 1100 760 1230 620 1330S760 1560 560 1740',34)+star(130,330,.34)+star(850,260,.3)+star(900,760,.24))
# Schiffsratte: sitzt auf einem Fass
F['shipRat']=('red',moon()+rect(-60,1330,1160,500,WOOD)+''.join(f'<path d="M-60 {y}H1060" stroke="{WOOD2}" stroke-width="10"/>' for y in (1430,1540,1650))
 +rope('M60 60C140 400 40 700 130 1000S40 1300 120 1420',44)+rope('M940 60C860 400 960 700 880 1000S960 1300 900 1420',44)
 +'<path d="M670 1180C860 1180 960 1080 900 960 860 880 770 920 800 980" fill="none" stroke="#E5A79A" stroke-width="34" stroke-linecap="round"/>'
 +'<path d="M300 1240C260 1000 340 800 500 800S740 1000 700 1240Z" fill="#8C8297"/><path d="M400 1240C380 1080 420 960 500 960S620 1080 600 1240Z" fill="#D8CFDC"/>'
 +'<circle cx="330" cy="560" r="110" fill="#8C8297"/><circle cx="330" cy="560" r="70" fill="#E5A79A"/><circle cx="670" cy="560" r="110" fill="#8C8297"/><circle cx="670" cy="560" r="70" fill="#E5A79A"/>'
 +'<path d="M310 700C310 560 400 500 500 500S690 560 690 700C690 800 590 900 500 940 410 900 310 800 310 700Z" fill="#A299AE"/><path d="M500 500C600 500 690 560 690 700 690 800 590 900 500 940Z" fill="#8C8297"/>'
 +'<circle cx="420" cy="690" r="40" fill="#1B1530"/><circle cx="580" cy="690" r="40" fill="#1B1530"/><circle cx="432" cy="676" r="13" fill="#FFF"/><circle cx="592" cy="676" r="13" fill="#FFF"/><ellipse cx="500" cy="868" rx="44" ry="34" fill="#E5788A"/><path d="M500 900V930M470 940C480 954 494 950 500 936 506 950 520 954 530 940" stroke="#54303A" stroke-width="10" fill="none" stroke-linecap="round"/><path d="M484 940H498V986H484ZM502 940H516V986H502Z" fill="#FFFBEF"/>'
 +'<path d="M420 860 220 820M420 880 210 890M430 900 230 960M580 860 780 820M580 880 790 890M570 900 770 960" stroke="#FFE9A8" stroke-width="9" stroke-linecap="round"/>'
 +at(500,530,'<path d="M-190 0C-180-110-90-170 0-170S180-110 190 0C90-40-90-40-190 0Z" fill="#24508F"/><path d="M0-170C90-170 180-110 190 0 140-20 90-28 60-30 80-90 60-140 0-170Z" fill="#17366A"/><path d="M-196-4C-90-46 90-46 196-4L200 34C90-10-90-10-200 34Z" fill="#E9B949"/>',1)
 +at(500,1090,'<path d="M-110-90 110-60 96 100-120 60Z" fill="#F3C75A"/><path d="M-110-90 110-60 104 0-114-30Z" fill="#FFE08A"/><circle cx="-40" cy="-6" r="20" fill="#C98F2A"/><circle cx="44" cy="34" r="16" fill="#C98F2A"/><circle cx="50" cy="-28" r="12" fill="#DDA032"/>',1.05)
 +'<path d="M350 1080C390 1050 420 1070 430 1100M650 1080C610 1050 580 1070 570 1100" stroke="#A299AE" stroke-width="50" fill="none" stroke-linecap="round"/>'
 +'<path d="M250 1230H750C800 1400 800 1560 750 1740H250C200 1560 200 1400 250 1230Z" fill="#8A5A34"/><path d="M560 1230H750C800 1400 800 1560 750 1740H580C620 1560 610 1400 560 1230Z" fill="#6E4326"/><path d="M360 1230C330 1400 330 1560 360 1740M500 1230V1740M640 1230C670 1400 670 1560 640 1740" stroke="#54301A" stroke-width="9" fill="none"/><path d="M226 1320H774V1370H222ZM222 1600H778V1650H226Z" fill="#8C93B5"/><ellipse cx="500" cy="1230" rx="250" ry="42" fill="#A8703F" stroke="#54301A" stroke-width="10"/>'
 +'<path d="M400 1230C380 1200 330 1200 310 1230ZM600 1230C620 1200 670 1200 690 1230Z" fill="#E5A79A"/>')
# Schaluppe: kleines Boot mit zwei Flaggen
F['dinghy']=('red',moon()+waves(1230)
 +rect(486,230,34,920,WOOD2,10)
 +'<path d="M520 250C760 420 860 700 850 1000 740 960 620 950 520 970Z" fill="#FDFCF7"/><path d="M520 610C640 600 760 620 832 760 850 840 852 920 850 1000 740 960 620 950 520 970Z" fill="#E4DCCB"/><path d="M484 330C360 480 230 700 180 980 290 950 390 950 484 970Z" fill="#C1272D"/><path d="M484 640C400 650 320 660 262 730 220 810 196 890 180 980 290 950 390 950 484 970Z" fill="#8E1A28"/>'
 +suit('d',640,790,90,'#24508F')+flag(503,250,'#24508F',.7)+f'<path d="M150 1040V820" stroke="{WOOD2}" stroke-width="14"/><path d="M156 826C210 800 240 850 300 830L280 880 306 926C240 940 210 890 156 916Z" fill="{GOLD}"/>'
 +'<path d="M70 1070C240 1120 760 1120 930 1050 900 1240 800 1350 700 1370H290C180 1350 100 1230 70 1070Z" fill="#8A5A34"/><path d="M930 1050C900 1240 800 1350 700 1370H520C680 1300 760 1200 790 1088 840 1078 890 1066 930 1050Z" fill="#6E4326"/><path d="M96 1160C300 1210 700 1210 900 1150M140 1250C320 1290 680 1290 850 1240" stroke="#54301A" stroke-width="9" fill="none"/>'
 +f'<path d="M60 1060C240 1120 760 1120 940 1040" stroke="{GOLD}" stroke-width="32" fill="none" stroke-linecap="round"/>'
 +'<path d="M-400 1370'+SURF+'V2000H-400Z" fill="#1C4C78" stroke="#CFE8F5" stroke-width="9"/>'
 +'<path d="M180 1500C260 1480 330 1500 390 1530M600 1560C690 1530 760 1550 830 1580" stroke="#8FC1DC" stroke-width="13" fill="none" stroke-linecap="round"/><g stroke="#FDFCF7" stroke-width="13" fill="none" stroke-linecap="round"><path d="M110 360C140 330 170 330 190 360 210 330 240 330 270 360M760 200C784 176 806 176 824 200 842 176 864 176 890 200"/></g>')
# Navigatorin: Karte, Zirkel, Sanduhr
b,f=longhair('#7A3E22','#B8693C')
F['navigator']=('black',moon()+star(130,300,.4)+star(870,240,.34)+star(930,520,.22)+star(80,620,.22)+'<path d="M130 300 330 160 560 90 870 240" stroke="#FFE9A8" stroke-width="5" stroke-dasharray="4 16" fill="none" stroke-linecap="round"/>'+star(330,160,.24)+star(560,90,.24)
 +b+cloak('#24407A')+f'<path d="M400 1130 500 1300 600 1130 640 1740H360Z" fill="#F1E2C2"/>'
 +neck()+face()+look('#5B8C5A',866,dx=-10,dy=6)+brows('#54301A',-6,806)+nose()+cheeks()+lips('#A83248')+f
 +'<path d="M280 720C300 560 400 520 500 520S700 560 720 720C600 670 400 670 280 720Z" fill="#17294F"/><path d="M230 750C300 670 700 670 770 750 700 780 620 730 500 730S300 780 230 750Z" fill="#24407A"/><path d="M280 720C400 670 600 670 720 720" stroke="#E9B949" stroke-width="16" fill="none"/>'+at(500,616,star(0,0,.36,GOLD))
 +'<path d="M90 1380C300 1320 420 1440 560 1390S820 1340 910 1370V1800H90Z" fill="#F1E2C2" stroke="#B79A6A" stroke-width="11"/><path d="M160 1520C260 1450 330 1540 420 1500 440 1580 330 1640 220 1620ZM620 1480C720 1430 820 1480 840 1540 760 1600 660 1580 620 1480Z" fill="#C9A570"/><path d="M430 1620C500 1560 560 1620 600 1560" stroke="#C1272D" stroke-width="15" stroke-dasharray="3 28" stroke-linecap="round" fill="none"/><path d="M640 1610 690 1660M690 1610 640 1660" stroke="#C1272D" stroke-width="17" stroke-linecap="round"/>'
 +at(210,1150,f'<path d="M-90-150H90V-116H-90ZM-90 116H90V150H-90Z" fill="{GOLD}"/><path d="M-66-116H66C66-40 20-20 14 0 20 20 66 40 66 116H-66C-66 40-20 20-14 0-20-20-66-40-66-116Z" fill="#DFF3FB" opacity=".9"/><path d="M-44-64H44C36-30 14-20 8-4H-8C-14-20-36-30-44-64ZM-54 110C-44 60-10 50 0 40 10 50 44 60 54 110Z" fill="#E0A53A"/><path d="M-76-130V130M76-130V130" stroke="#C98F2A" stroke-width="15"/>',1.05,-8)+fist(218,1370,sl='#17294F')
 +at(770,1080,f'<path d="M0-120-86 250M0-120 86 250" stroke="{GOLD}" stroke-width="26" stroke-linecap="round"/><path d="M-86 250-94 306M86 250 94 306" stroke="{STEEL}" stroke-width="13" stroke-linecap="round"/><circle cy="-126" r="36" fill="{GOLD}" stroke="#8A5A18" stroke-width="9"/><path d="M-56 120C-20 144 20 144 56 120" stroke="#C98F2A" stroke-width="15" fill="none"/>',1,10)+fist(790,1240,True,sl='#17294F'))
# Kapitänin: Dreispitz, Feder, Säbel
b,f=longhair('#B4302A','#E86A4E','#8E1F1C')
F['captain']=('black',moon()+at(850,960,ship(),.7)+b+cloak('#8E1A28')+f'<path d="M330 1126C360 1300 400 1520 390 1740H610C600 1520 640 1300 670 1126L560 1108 500 1220 440 1108Z" fill="#1B1530"/><path d="M330 1126C360 1300 400 1520 390 1740M670 1126C640 1300 600 1520 610 1740" stroke="{GOLD}" stroke-width="18" fill="none"/>'+''.join(f'<circle cx="{x}" cy="{y}" r="17" fill="{GOLD}"/>' for x in (352,648) for y in (1330,1430,1530))
 +'<path d="M420 1110C440 1180 470 1230 500 1300 530 1230 560 1180 580 1110 600 1160 590 1260 560 1330 540 1300 520 1330 500 1380 480 1330 460 1300 440 1330 410 1260 400 1160 420 1110Z" fill="#FDFCF7"/>'
 +neck()+face()+look('#4A8C6A',866,lid='#C98F7E')+brows('#8E1F1C',18,804)+nose()+lips('#A11D33')+f+f'<circle cx="352" cy="980" r="24" fill="none" stroke="{GOLD}" stroke-width="11"/>'
 +at(640,560,'<path d="M0 60C60-80 200-190 360-180 340-60 220 60 40 100Z" fill="#FDFCF7"/><path d="M20 80C120 0 220-90 330-160" stroke="#C9CEDF" stroke-width="11" fill="none"/><path d="M0 60C40-60 110-150 200-200 150-90 100 0 30 80Z" fill="#E9E4F4"/>')
 +tricorn('#241B3E','#17112B',badge=at(500,650,skull(0,0,.32)+'<path d="M-90 70 90 20M90 70-90 20" stroke="#F4EBD2" stroke-width="16" stroke-linecap="round"/>'))
 +at(180,1240,sabre(),1.0,-16)+fist(192,1330,sl='#6A1020')+at(806,1210,gem(),.62)+glow(806,1210,190)+fist(806,1350,True,sl='#6A1020'))
# Kaperbrief: Urkunde mit Siegel und Säbeln
F['letterOfMarque']=('red',moon()+at(290,1240,sabre(),1.5,16)+f'<g transform="translate(710 1240) scale(-1.5 1.5) rotate(16)">{sabre()}</g>'
 +'<path d="M230 400H770V1190H230Z" fill="#F7E8C8"/><path d="M640 400H770V1190H640Z" fill="#E6D2A6"/><path d="M190 350H810C850 350 850 430 810 430H190C150 430 150 350 190 350ZM190 1160H810C850 1160 850 1240 810 1240H190C150 1240 150 1160 190 1160Z" fill="#D9BE8C"/><circle cx="196" cy="390" r="40" fill="#B79A6A"/><circle cx="804" cy="1200" r="40" fill="#B79A6A"/>'
 +at(500,650,ship(),.86)+'<path d="M330 820H670M330 880H670M330 940H560" stroke="#8A6A3E" stroke-width="16" stroke-linecap="round"/><path d="M590 960C620 920 640 990 670 940" stroke="#24508F" stroke-width="11" fill="none" stroke-linecap="round"/>'
 +'<path d="M440 1080 380 1420 450 1370 500 1440 520 1100ZM560 1080 620 1420 550 1370 500 1440 480 1100Z" fill="#8E1A28"/><path d="M500 960C530 990 580 970 596 1010 640 1030 620 1070 640 1110 610 1140 620 1190 570 1194 540 1230 500 1206 460 1230 430 1194 380 1190 390 1140 360 1110 380 1070 360 1030 404 1010 420 970 470 990 500 960Z" fill="#C1272D"/><circle cx="500" cy="1096" r="84" fill="none" stroke="#F0525A" stroke-width="11"/>'+crown(500,1106,.32,0,'h')
 +star(130,560,.36)+star(880,620,.4)+star(120,1050,.26)+star(890,1010,.26))
# Meuterer: am Steuerrad
b,f=bob('#1F1A2E','#4A4166')
F['mutineer']=('red',moon()+cloak('#3E4A3A')+'<path d="M400 1130C410 1250 460 1310 500 1310S590 1250 600 1130L560 1100H440Z" fill="#D9A98F"/>'+neck('#C08A72')+ears('#D9A98F')+face('#EBC0A6')
 +look('#8A5A34',864)+brows('#1F1A2E',38,806,22)+nose()+'<path d="M430 1000C460 976 540 976 570 1000 560 1030 440 1030 430 1000Z" fill="#54141F"/><path d="M446 996H554V1010H446Z" fill="#FDFCF7"/><path d="M394 960C392 1040 440 1090 500 1090S608 1040 606 960C580 1040 560 1050 500 1050S420 1040 394 960Z" fill="#1F1A2E" opacity=".75"/><path d="M616 800 566 960" stroke="#B4604E" stroke-width="13" stroke-linecap="round"/>'
 +bandana('#1B1530','#120E22')
 +at(500,1470,''.join(at(0,0,f'<path d="M-20-330H20L14 0H-14Z" fill="{WOOD}"/><path d="M-26-400C-30-360-20-330-16-310H16C20-330 30-360 26-400 14-420-14-420-26-400Z" fill="#A8703F"/>',1,i*45) for i in range(8))+f'<circle r="236" fill="none" stroke="{WOOD2}" stroke-width="66"/><circle r="236" fill="none" stroke="#A8703F" stroke-width="42"/><circle r="70" fill="{GOLD}" stroke="#8A5A18" stroke-width="12"/>'+suit('d',0,0,36,RED),1.0,10)
 +fist(220,1330,skin='#EBC0A6',sl='#2C382A')+fist(780,1330,True,skin='#EBC0A6',sl='#2C382A')
 +'<g fill="none" stroke="#C9CEDF" stroke-width="17"><ellipse cx="180" cy="1500" rx="22" ry="38"/><ellipse cx="164" cy="1560" rx="22" ry="38" transform="rotate(20 164 1560)"/><ellipse cx="820" cy="1500" rx="22" ry="38"/><path d="M800 1560C790 1590 800 1620 820 1630"/></g>'+star(120,1420,.3)+star(890,1430,.26))
# Seebär: weißer Bart, Pfeife, Mütze
F['seaDog']=('black',moon('pale','#A9A2DC')+waves(1060)+cloak('#17294F')+f'<path d="M500 1180V1740" stroke="#0F1C3A" stroke-width="12"/>'+''.join(f'<circle cx="{x}" cy="{y}" r="22" fill="{GOLD}"/>' for x in (420,580) for y in (1400,1520,1640))
 +neck('#C99683')+ears('#D9A48C')+broad('#EBC0A6')+look('#4A7AA0',870)+brows('#F4F0FF',-8,806,30)+bignose('#DD8A78',956)+cheeks('#E5705F',950,.5)
 +beard('#F4F0FF',1330,'#C9C3DC')+moustache('#FDFCF7',988,1.05)
 +'<path d="M540 1040 690 1090" stroke="#54301A" stroke-width="26" stroke-linecap="round"/><path d="M660 1050H770L756 1170C740 1200 700 1200 684 1170Z" fill="#8A4B24" stroke="#54301A" stroke-width="9"/><path d="M660 1050H770L766 1080H664Z" fill="#54301A"/>'+glow(716,1046,70)
 +'<g fill="none" stroke="#FFFFFF" stroke-width="30" stroke-linecap="round" opacity=".5"><path d="M720 1020C680 960 780 920 740 850S810 740 770 670"/></g>'
 +'<path d="M280 700C270 540 390 470 500 470S730 540 720 700Z" fill="#24407A"/><path d="M500 470C610 470 730 540 720 700H580C620 610 590 530 500 470Z" fill="#17294F"/><path d="M286 660C400 620 600 620 714 660L722 750C600 700 400 700 278 750Z" fill="#FDFCF7"/><path d="M300 750C400 700 600 700 700 750 680 800 600 780 500 780S320 800 300 750Z" fill="#120E22"/>'
 +at(500,600,f'<g fill="none" stroke="{GOLD}" stroke-width="17" stroke-linecap="round"><path d="M0-50V60M-34-20H34M-56 10C-50 50-20 66 0 66S50 50 56 10"/><circle cy="-64" r="15" stroke-width="13"/></g>',.8)
 +at(170,1290,'<circle r="110" fill="#8A5A18"/><circle r="92" fill="#F7E8C8"/><path d="M0-70 20 0 0 70-20 0Z" fill="#C1272D"/><path d="M0 70 20 0H-20Z" fill="#24508F"/><circle r="11" fill="#1B1530"/>',1,24)+fist(186,1440,skin='#EBC0A6',sl='#0F1C3A')+star(880,300,.34)+star(120,320,.28))
# Querschläger: Die Kugel prallt ab und fliegt zurück
F['ricochet']=('black',moon()
 +f'<path d="M560 330C680 400 800 410 900 400 910 760 850 1040 640 1180 430 1040 370 760 380 400 460 410 500 380 560 330Z" transform="translate(60 -20) rotate(8 640 760)" fill="#24508F" stroke="{STEEL2}" stroke-width="40" stroke-linejoin="round"/>'
 +'<g transform="translate(60 -20) rotate(8 640 760)"><path d="M640 360C720 400 800 410 880 402 888 760 830 1020 640 1156Z" fill="#17366A"/></g>'
 +f'<path d="M160 1160C300 1130 480 1020 560 870" stroke="{CREAM}" stroke-width="22" stroke-dasharray="4 46" stroke-linecap="round" fill="none"/><path d="M540 760C400 600 220 620 150 860" stroke="#F0525A" stroke-width="34" fill="none" stroke-linecap="round"/><path d="M80 800 144 900 220 810" stroke="#F0525A" stroke-width="34" fill="none" stroke-linecap="round" stroke-linejoin="round"/>'
 +star(590,810,1.5,'#FFE08A')+star(590,810,.9,'#FFFFFF')+ball(560,800,92)
 +'<path d="M-60 1440C200 1400 760 1400 1060 1440V1800H-60Z" fill="#54301A"/><path d="M-60 1440C200 1400 760 1400 1060 1440V1480C760 1440 200 1440-60 1480Z" fill="#7A4A24"/>'
 +at(170,1330,'<path d="M-170 60C-190 0-160-70-100-80L210-130C250-130 260 20 220 30L-80 110C-130 116-160 100-170 60Z" fill="#33385A"/><path d="M-150-40-100-80 210-130C240-130 250-90 250-60L-160 0Z" fill="#5A6290"/><path d="M60-104 84 66M150-120 170 44" stroke="#C98F2A" stroke-width="24"/><ellipse cx="230" cy="-50" rx="30" ry="80" transform="rotate(-8 230 -50)" fill="#6A7196"/><ellipse cx="234" cy="-50" rx="18" ry="58" transform="rotate(-8 234 -50)" fill="#120F1F"/>',1.05,-10)
 +at(150,1500,wheel(110))+'<g fill="#C9CEDF" opacity=".5"><circle cx="490" cy="1190" r="56"/><circle cx="560" cy="1130" r="40"/><circle cx="430" cy="1130" r="34"/></g>'+ball(820,1540,56)+ball(920,1560,56)+ball(870,1460,56))
# Riesenpirat: ein ganzes Schiff in der Hand
F['giantPirate']=('joker',moon()+waves(1390,'#3A3A7A','#2A2A5E')
 +'<path d="M-60 1500C-20 1160 150 1000 340 960H660C850 1000 1020 1160 1060 1500V1800H-60Z" fill="#4A6A3E"/><path d="M340 960H660C700 1100 640 1240 500 1260 360 1240 300 1100 340 960Z" fill="#D9A98F"/><path d="M80 1240C300 1330 700 1330 920 1240L940 1330C700 1430 300 1430 60 1330Z" fill="#54301A"/><path d="M430 1300H570V1420H430Z" fill="none" stroke="#E9B949" stroke-width="26"/>'
 +at(0,-90,ears('#D9A98F')+broad('#EBC0A6')+look('#8A5A34',866,dx=10)+brows('#54301A',10,802,30)+patch(568)+bignose('#D9937C',960)+beard('#54301A',1290,'#7A4A24')+moustache('#6E4326',990,1.1)+'<path d="M456 1046C480 1070 520 1070 544 1046" stroke="#F4EBD2" stroke-width="15" fill="none" stroke-linecap="round"/>'+tricorn('#6E1D2B','#4A101C',badge=at(500,650,skull(0,0,.34))),1.15).replace('translate(0 -90)','translate(-75 -190)')
 +at(810,960,ship(),.86,6)+'<path d="M640 1090C700 1060 940 1060 990 1090 1000 1190 940 1250 880 1260L900 1500H740L750 1260C690 1240 640 1180 640 1090Z" fill="#EBC0A6"/><path d="M700 1086V1150M770 1076V1150M850 1076V1150M920 1086V1150" stroke="#C99683" stroke-width="11" stroke-linecap="round"/><path d="M710 1420H930L960 1800H690Z" fill="#3A5530"/>'
 +'<path d="M-400 1540'+SURF+'V2000H-400Z" fill="#2A2A5E" stroke="#B9B4E8" stroke-width="9"/>'+at(170,1560,ship(),.42)+at(420,1600,ship(),.3))
# Piratenschatz: roter Edelstein in der Truhe, mit Fluch
F['pirateTreasure']=('joker',moon()+glow(500,700,620)+''.join(f'<path d="M500 720 {500+x} {720+y} {500+x2} {720+y2}Z" fill="#FFB3BC" opacity=".2"/>' for x,y,x2,y2 in ((-520,-180,-440,-330),(-300,-470,-160,-540),(60,-560,210,-520),(360,-420,470,-310),(520,-120,540,30),(-540,40,-530,180)))
 +'<path d="M190 1010C190 780 810 780 810 1010V1120H190Z" fill="#6E381A"/><path d="M230 1010C240 840 760 840 770 1010V1120H230Z" fill="#2B1410"/><path d="M190 1010C190 780 810 780 810 1010" fill="none" stroke="#E9B949" stroke-width="34"/>'
 +'<path d="M220 1140C300 1040 380 1080 460 1040 560 1010 700 1040 780 1140Z" fill="#C98F2A"/>'+''.join(at(x,y,coin(46)) for x,y in ((270,1110),(350,1070),(640,1064),(730,1106),(440,1090),(560,1096)))
 +at(500,770,gem(),1.75)+star(400,620,.5,'#FFFFFF')+star(650,560,.34)+star(300,760,.3)
 +'<path d="M160 1130H840V1500C840 1530 820 1550 790 1550H210C180 1550 160 1530 160 1500Z" fill="#8A4B24"/><path d="M600 1130H840V1500C840 1530 820 1550 790 1550H600Z" fill="#6E381A"/><path d="M150 1120H850V1180H150ZM150 1490H850V1540H150ZM260 1130H316V1540H260ZM684 1130H740V1540H684Z" fill="#E9B949"/><path d="M160 1330H840" stroke="#54241C" stroke-width="11"/>'
 +at(500,1320,f'<circle r="120" fill="#C98F2A" stroke="#8A5A18" stroke-width="13"/>'+skull(0,16,.5))
 +'<g fill="none" stroke="#63D471" stroke-width="22" stroke-linecap="round" opacity=".75"><path d="M130 1090C60 1010 160 930 100 840S150 700 110 620M870 1090C940 1010 840 930 900 840S850 700 890 620"/></g>'
 +''.join(at(x,y,coin(44)) for x,y in ((120,1600),(230,1630),(880,1600),(770,1640),(400,1630))))
# Schwarzer Fleck: Zettel in der Knochenhand
F['blackSpot']=('joker',moon('pale','#A9A2DC')+'<path d="M-60 1150C200 1060 380 1120 540 1080 740 1040 900 1090 1060 1150V1800H-60Z" fill="#1B1030"/><path d="M140 1140V930M100 980H180M860 1120V900M816 960H904" stroke="#2F2050" stroke-width="30" stroke-linecap="round"/>'
 +at(500,740,'<path d="M-250-330C-190-350-120-316-40-336S140-316 240-340C262-220 236-100 256 20S236 230 246 330C140 346 40 316-60 338S-190 320-256 334C-236 210-262 90-244-30S-262-230-250-330Z" fill="#F1E2C2" stroke="#B79A6A" stroke-width="11"/><path d="M90-332C140-320 190-326 240-340 262-220 236-100 256 20S236 230 246 330C200 336 150 332 100 326Z" fill="#D9C396"/>'
  '<path d="M-10-170C60-180 150-130 156-40 176 40 140 130 60 150 40 200 20 150-20 156-110 160-160 90-160 10-200-60-110-170-10-170Z" fill="#120C1E"/><circle cx="170" cy="-140" r="22" fill="#120C1E"/><circle cx="-170" cy="130" r="17" fill="#120C1E"/><circle cx="130" cy="190" r="13" fill="#120C1E"/><path d="M60 150C64 200 66 230 60 262 50 230 48 200 50 160Z" fill="#120C1E"/>'+skull(-4,-6,.42,'#3A2F52','#120C1E'),1.05,-6)
 +'<path d="M400 1800 420 1420C420 1360 470 1330 520 1330S620 1360 620 1420L650 1800Z" fill="#3B2A5C"/><path d="M396 1440C460 1480 580 1480 644 1440L650 1500C580 1540 460 1540 392 1500Z" fill="#E9B949"/>'
 +'<g stroke="#F4EBD2" stroke-width="36" stroke-linecap="round" fill="none"><path d="M470 1340 410 1250M410 1250 400 1160M510 1330 500 1230M500 1230 496 1130M556 1330 590 1236M590 1236 594 1140M600 1360 676 1290M676 1290 700 1200M440 1380 330 1320M330 1320 280 1230"/></g><g fill="#FFFBEF"><circle cx="410" cy="1250" r="24"/><circle cx="500" cy="1230" r="24"/><circle cx="590" cy="1236" r="24"/><circle cx="676" cy="1290" r="24"/><circle cx="330" cy="1320" r="24"/></g><path d="M440 1330H610C630 1380 600 1430 520 1430S420 1380 440 1330Z" fill="#E0D3B4"/>'
 +'<g fill="#120C1E"><path d="M160 330C190 290 230 300 250 330 270 300 310 290 340 330 310 326 280 340 250 370 220 340 190 326 160 330ZM700 250C720 224 750 230 764 252 778 230 808 224 828 250 806 248 784 258 764 280 744 258 722 248 700 250Z"/></g>')
