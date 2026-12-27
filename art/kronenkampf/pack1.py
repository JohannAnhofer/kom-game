"""Pack 1: die Figuren vom Markt, aus der Burg und aus den Bergen."""
from style import *
F={}
# Kobold
F['goblin']=('jack',moon()+cloak('#7A4A24')
 +'<path d="M340 800C240 700 130 660 40 690 70 800 180 900 330 930Z" fill="#5E9A3C"/><path d="M660 800C760 700 870 660 960 690 930 800 820 900 670 930Z" fill="#5E9A3C"/><path d="M330 830C260 760 180 720 110 722 150 800 230 860 330 890Z" fill="#C98A7A"/><path d="M670 830C740 760 820 720 890 722 850 800 770 860 670 890Z" fill="#C98A7A"/>'
 '<path d="M330 760C300 880 320 1000 400 1070 460 1112 540 1112 600 1070 680 1000 700 880 670 760Z" fill="#7DBB4F"/>'
 '<circle cx="428" cy="850" r="56" fill="#FFE27A"/><circle cx="572" cy="850" r="56" fill="#FFE27A"/><ellipse cx="438" cy="852" rx="14" ry="32" fill="#1B1530"/><ellipse cx="562" cy="852" rx="14" ry="32" fill="#1B1530"/><path d="M364 792 484 826M636 792 516 826" stroke="#2F5A22" stroke-width="20" stroke-linecap="round"/>'
 '<path d="M500 860C520 900 560 930 540 954 520 970 480 970 460 954 440 930 480 900 500 860Z" fill="#5E9A3C"/>'
 '<path d="M372 968C440 1000 560 1000 628 968 610 1060 560 1086 500 1086S390 1060 372 968Z" fill="#3B1420"/><path d="M400 982 420 1022 446 992ZM470 996 490 1032 512 996ZM600 982 580 1022 554 992Z" fill="#FDFCF7"/>'
 '<path d="M300 790C320 560 420 470 560 380 660 320 780 330 820 420 740 400 690 430 690 500 700 600 704 700 700 790 580 740 420 740 300 790Z" fill="#C1272D"/><path d="M560 380C660 320 780 330 820 420 740 400 690 430 690 500 660 450 610 420 560 430Z" fill="#E4625F"/><circle cx="826" cy="436" r="34" fill="#FFE9A8"/><path d="M290 776C420 712 580 712 710 776L704 834C580 772 420 772 296 834Z" fill="#E9B949"/>'
 +'<path d="M330 1130C400 1190 600 1190 670 1130L640 1240 590 1190 550 1270 500 1200 450 1270 410 1190 360 1240Z" fill="#E9B949"/>'
 +at(700,1210,cardback(),1.25,-12)+at(850,1230,cardback(),1.25,14)+hand(222,1400,skin='#7DBB4F',sl='#5C3518')+fist(778,1420,True,skin='#7DBB4F',line='#4C8230',sl='#5C3518'))
# Gauklerin
ball=lambda x,y,c:f'<circle cx="{x}" cy="{y}" r="50" fill="{c}"/><path d="M{x-30} {y-18}A36 36 0 0 1 {x} {y-36}" stroke="#FFFFFF" stroke-width="9" fill="none" stroke-linecap="round" opacity=".8"/>'
F['juggler']=('red',moon()+cloak('#2C8C86')+'<path d="M500 1090 350 1120C170 1180 40 1330 20 1600V1740H500Z" fill="#6B2C6F"/>'
 +neck()+face()+'<path d="M500 700H650C654 800 654 880 634 940 612 1010 556 1066 500 1084Z" fill="#FDFCF7"/>'
 '<path d="M566 780 590 862 566 944 542 862Z" fill="#6B2C6F"/>'+look('#2C8C86',862)+brows('#3B2430',-8,800)+nose()+suit('h',408,956,24,'#D9535B')
 +'<path d="M430 984C460 1000 540 1000 570 984 560 1040 440 1040 430 984Z" fill="#A11D33"/><path d="M446 992C480 1002 520 1002 554 992L546 1008C520 1014 480 1014 454 1008Z" fill="#FFFFFF"/>'
 +'<path d="M340 760C300 600 210 540 90 620 60 640 70 700 110 700 180 660 230 760 330 830Z" fill="#6B2C6F"/><path d="M660 760C700 600 790 540 910 620 940 640 930 700 890 700 820 660 770 760 670 830Z" fill="#2C8C86"/><path d="M340 780C340 640 420 560 500 380 580 560 660 640 660 780 560 730 440 730 340 780Z" fill="#E9B949"/><path d="M500 380C580 560 660 640 660 780 610 755 555 742 500 742Z" fill="#C98F2A"/>'
 '<path d="M322 760C430 700 570 700 678 760L672 826C570 770 430 770 328 826Z" fill="#C1272D"/>'
 +''.join(at(x,y,'<circle r="32" fill="#FFE9A8" stroke="#B97F22" stroke-width="7"/><path d="M-18 6H18M0 6V22" stroke="#8A5A24" stroke-width="7" stroke-linecap="round"/>') for x,y in ((92,706),(908,706),(500,372)))
 +'<path d="M320 1110 380 1210 440 1130 500 1240 560 1130 620 1210 680 1110C600 1060 400 1060 320 1110Z" fill="#FDFCF7" stroke="#C1272D" stroke-width="10" stroke-linejoin="round"/>'
 +''.join(ball(*b) for b in ((130,1160,'#E9B949'),(150,460,'#C1272D'),(330,250,'#2C8C86'),(670,250,'#E4625F'),(850,460,'#7A9BE0'),(870,1160,'#E9B949')))
 +hand(222,1400,sl='#8A4A90')+hand(778,1400,True,sl='#3FA79F'))
# Richter
curl=lambda x,y,r=44:f'<circle cx="{x}" cy="{y}" r="{r}" fill="#F4F1EA" stroke="#C9C3D6" stroke-width="8"/><path d="M{x-r*.4} {y}A{r*.4} {r*.4} 0 1 1 {x} {y+r*.4}" stroke="#C9C3D6" stroke-width="8" fill="none" stroke-linecap="round"/>'
F['judge']=('red',moon()+cloak('#1F1830')
 +'<path d="M500 500C330 500 270 620 270 780L250 1200H750L730 780C730 620 670 500 500 500Z" fill="#DAD5E4"/>'
 +neck()+face()+bignose(y=940)+look('#4B6A8C',866,lid='#E3BBA8')+brows('#BDB6C9',34,806,22)+'<path d="M446 1020C470 1002 530 1002 554 1020" stroke="#8E2A35" stroke-width="12" fill="none" stroke-linecap="round"/><path d="M410 940C420 970 424 990 420 1010M590 940C580 970 576 990 580 1010" stroke="#D9AE9C" stroke-width="9" fill="none" stroke-linecap="round"/>'
 '<path d="M500 510C350 510 290 620 296 790 340 720 420 690 500 690S660 720 704 790C710 620 650 510 500 510Z" fill="#F4F1EA"/><path d="M500 516V690M420 540C390 580 370 640 366 700M580 540C610 580 630 640 634 700" stroke="#C9C3D6" stroke-width="9" fill="none" stroke-linecap="round"/>'
 +''.join(curl(x,y) for y in (800,884,968,1052,1136) for x in (304,696))
 +'<path d="M450 1110H550L590 1330 500 1290 410 1330Z" fill="#FDFCF7"/><path d="M500 1120V1280M470 1130 456 1290M530 1130 544 1290" stroke="#C9C3D6" stroke-width="8" stroke-linecap="round"/>'
 '<path d="M350 1130 420 1740M650 1130 580 1740" stroke="#C1272D" stroke-width="26"/>'
 +at(795,1160,'<path d="M0-10V320" stroke="#8A5A34" stroke-width="32" stroke-linecap="round"/><rect x="-130" y="-90" width="260" height="140" rx="20" fill="#A8703F"/><path d="M-90-90V50M90-90V50" stroke="#E9B949" stroke-width="20"/><rect x="-150" y="-70" width="30" height="100" rx="10" fill="#6B4020"/><rect x="120" y="-70" width="30" height="100" rx="10" fill="#6B4020"/>',1,16)
 +fist(735,1420,True,sl='#352850')
 +at(225,1230,'<path d="M0-130 113-50 70 90H-70L-113-50Z" fill="#E9B949"/><path d="M0-130 70 40H-70Z" fill="#FFE9A8"/><path d="M0-130 113-50 70 40ZM0-130-113-50-70 40Z" fill="#F3C75A"/><path d="M-70 40H70L0 110Z" fill="#C98F2A"/><path d="M0-130 70 40H-70ZM-113-50-70 40 0 110 70 40 113-50" fill="none" stroke="#9A651A" stroke-width="6" stroke-linejoin="round"/>',.9)
 +hand(222,1450,sl='#352850'))
# Jaegerin
b,f=longhair('#8A4B24','#C27C48','#6B3718')
F['huntress']=('red',moon()
 +'<path d="M240 330C60 560 40 1000 200 1330" fill="none" stroke="#7A4A24" stroke-width="30" stroke-linecap="round"/><path d="M240 330 330 850 200 1330" fill="none" stroke="#FDFCF7" stroke-width="6"/>'
 +b+cloak('#2E5B34')+neck()+face()+look('#5B8C3A',862)+brows('#5B2E14',18)+nose()+smile('#A8434A',40,994,14)+cheeks()+f
 +'<path d="M500 430C350 450 270 620 262 830 256 960 230 1040 200 1110 280 1150 330 1130 350 1090 320 960 320 760 500 660 680 760 680 960 650 1090 670 1130 720 1150 800 1110 770 1040 744 960 738 830 730 620 650 450 500 430Z" fill="#3E7A45"/><path d="M500 430C350 450 270 620 262 830M500 660C420 700 360 770 344 870" stroke="#67A66C" stroke-width="12" fill="none" stroke-linecap="round"/>'
 '<path d="M650 1090C590 1190 550 1230 500 1250 450 1230 410 1190 350 1090 300 1120 250 1130 200 1110 260 1260 380 1360 500 1380 620 1360 740 1260 800 1110 750 1130 700 1120 650 1090Z" fill="#2E5B34"/>'
 +brooch('d')
 +'<path d="M150 850H640" stroke="none"/>'+at(860,1010,'<path d="M0 330V-240" stroke="#8A5A34" stroke-width="16"/><path d="M0-320 34-230H-34Z" fill="#DDE1EE"/>',1,10)
 +at(800,1000,'<path d="M0 330V-240" stroke="#A8703F" stroke-width="16"/><path d="M0-320 34-230H-34Z" fill="#DDE1EE"/>',1,-3)
 +fist(778,1390,True,sl='#24492A')+fist(196,1050,sl='#24492A'))
# Zoellner
F['collector']=('red',moon()+cloak('#24508F')+neck()+ears()+broad()+look('#4A3A2A',858,dx=8,lid='#E3BBA8')+brows('#4A2A18',12,802,20)+bignose('#E09A86',940)+moustache('#6B3A1E',992,.95)+'<path d="M470 1040C486 1050 514 1050 530 1040" stroke="#8E2A35" stroke-width="11" fill="none" stroke-linecap="round"/>'+cheeks(y=930)
 +'<path d="M300 760C290 900 270 940 250 1010 300 1020 340 980 344 900ZM700 760C710 900 730 940 750 1010 700 1020 660 980 656 900Z" fill="#F4F1EA"/>'
 '<path d="M110 640C160 560 260 520 330 440 400 380 600 380 670 440 740 520 840 560 890 640 860 730 760 780 700 780 600 730 400 730 300 780 240 780 140 730 110 640Z" fill="#1F3F73"/><path d="M110 640C250 700 360 640 500 520 640 640 750 700 890 640" fill="none" stroke="#E9B949" stroke-width="18" stroke-linecap="round" stroke-linejoin="round"/>'+suit('d',500,640,52,GOLD)
 +'<path d="M330 1110C420 1160 580 1160 670 1110L640 1230 500 1180 360 1230Z" fill="#FDFCF7"/><path d="M500 1230V1740" stroke="#E9B949" stroke-width="14"/><g fill="#E9B949"><circle cx="450" cy="1320" r="16"/><circle cx="450" cy="1420" r="16"/><circle cx="550" cy="1320" r="16"/><circle cx="550" cy="1420" r="16"/></g>'
 +at(212,1220,'<path d="M-40-96C-120-20-140 110-60 130H60C140 110 120-20 40-96Z" fill="#A8703F"/><path d="M-50-140C-20-120 20-120 50-140L36-90H-36Z" fill="#8A5A34"/><path d="M-46-92H46" stroke="#E9B949" stroke-width="18" stroke-linecap="round"/>'+suit('d',0,30,42,GOLD),1.15)
 +hand(222,1450,sl='#1A3560')+glow(790,1140,190)+at(790,1150,coin(92,'d'))+hand(778,1410,True,sl='#1A3560'))
# Waechterin
F['guard']=('black',moon()
 +'<path d="M850 1740V360" stroke="#8A5A34" stroke-width="28"/><path d="M850 130C900 220 910 300 850 380 790 300 800 220 850 130Z" fill="#DDE1EE"/><path d="M850 130C900 220 910 300 850 380Z" fill="#9BA3C2"/>'
 +'<path d="M500 420C540 260 700 180 820 240 760 260 740 320 760 400 700 380 640 420 620 500Z" fill="#C1272D"/>'
 +cloak('#8E95B4')+neck()+face()+look('#3F6FA8',866)+brows('#6B3A1E',26,812)+nose()+lips('#B5505A')
 +'<path d="M500 430C330 430 270 580 276 760L262 1040C310 1080 360 1060 372 1000L360 800H470L500 930 530 800H640L628 1000C640 1060 690 1080 738 1040L724 760C730 580 670 430 500 430Z" fill="#B9C0DA"/><path d="M500 430C670 430 730 580 724 760L738 1040C690 1080 640 1060 628 1000L640 800H530L500 930Z" fill="#8E95B4"/><path d="M276 760C400 720 600 720 724 760" stroke="#E9B949" stroke-width="22" fill="none"/><path d="M500 430V760" stroke="#E9B949" stroke-width="22"/>'
 +'<path d="M300 1090C400 1160 600 1160 700 1090L720 1200C600 1270 400 1270 280 1200Z" fill="#6A7196"/>'
 +fist(842,1370,True,skin='#B9C0DA',line='#6A7196',sl='#6A7196')
 +'<path d="M70 1080C200 1120 330 1100 400 1050 470 1100 600 1120 730 1080 740 1350 620 1580 400 1690 180 1580 60 1350 70 1080Z" fill="#E9B949"/><path d="M112 1128C220 1150 330 1140 400 1100 470 1140 580 1150 688 1128 690 1350 590 1540 400 1640 210 1540 110 1350 112 1128Z" fill="#24508F"/><path d="M400 1100C470 1140 580 1150 688 1128 690 1350 590 1540 400 1640Z" fill="#1A3560"/>'+suit('c',400,1350,130,'#FFE9A8'))
# Wiedergaenger
F['revenant']=('black',moon('pale','#A9D6B0')
 +'<path d="M80 760C80 640 160 580 250 580S420 640 420 760V1400H80Z" fill="#6A7196" transform="translate(-40 60)"/><path d="M210 740V900M150 800H270" stroke="#474D70" stroke-width="24" stroke-linecap="round"/>'
 +cloak('#4B3A52')+'<path d="M440 1010H560V1130L500 1230 440 1130Z" fill="#7F9F7E"/>'+ears('#8DB08A')+broad('#A5C79F')
 +'<path d="M326 760C380 700 420 780 470 720 520 790 570 710 674 770V680H326Z" fill="#2B3A33"/>'
 '<ellipse cx="428" cy="868" rx="58" ry="52" fill="#3E5546"/><ellipse cx="572" cy="868" rx="58" ry="52" fill="#3E5546"/><circle cx="428" cy="872" r="26" fill="#FFF3CC"/><circle cx="572" cy="872" r="26" fill="#FFF3CC"/><circle cx="432" cy="876" r="9" fill="#1B1530"/><circle cx="568" cy="876" r="9" fill="#1B1530"/>'
 '<path d="M500 900 476 952H524Z" fill="#3E5546"/><path d="M400 1004C460 984 540 984 600 1004 590 1050 410 1050 400 1004Z" fill="#1F2B26"/><path d="M430 996V1022M470 992V1016M520 992V1020M566 998V1024" stroke="#F1E6CB" stroke-width="15" stroke-linecap="round"/>'
 '<path d="M600 780 660 850M612 830 646 796M632 854 666 820" stroke="#4E6B52" stroke-width="9" stroke-linecap="round"/>'
 +crown(500,660,.95,-7,gem='c')+'<path d="M560 520 600 470 640 560Z" fill="#8F88BE" opacity="0"/>'
 +'<path d="M320 1110C400 1170 600 1170 680 1110L700 1230 640 1200 610 1280 560 1220 510 1300 460 1220 400 1290 370 1200 300 1240Z" fill="#2E2436"/>'
 +'<path d="M-60 1480C80 1400 160 1440 260 1410 400 1370 520 1440 640 1400 780 1370 900 1430 1060 1420V1760H-60Z" fill="#3A2A22"/><path d="M-60 1560C140 1500 300 1560 480 1520 680 1490 860 1550 1060 1510V1760H-60Z" fill="#281B16"/><g fill="#5B4536"><ellipse cx="330" cy="1470" rx="30" ry="18"/><ellipse cx="660" cy="1460" rx="24" ry="15"/><ellipse cx="500" cy="1500" rx="20" ry="12"/></g>'
 +hand(215,1330,skin='#A5C79F',sl='#3A2D42')+hand(785,1330,True,skin='#A5C79F',sl='#3A2D42')
 +'<path d="M60 1500C140 1430 300 1430 370 1500 380 1600 60 1600 60 1500ZM630 1500C700 1430 860 1430 940 1500 940 1600 620 1600 630 1500Z" fill="#3A2A22"/>')
# Diebin
F['thief']=('black',moon()+cloak('#2B2536')
 +'<path d="M500 430C340 440 262 620 256 830 250 980 210 1080 170 1160L500 1400 830 1160C790 1080 750 980 744 830 738 620 660 440 500 430Z" fill="#3A3350"/><path d="M500 540C390 560 330 690 330 860 330 1010 400 1120 500 1180 600 1120 670 1010 670 860 670 690 610 560 500 540Z" fill="#15101F"/>'
 +'<path d="M356 760C400 700 600 700 644 760V960H356Z" fill="url(#skin)"/><path d="M350 780C400 700 470 720 560 690 500 760 420 770 366 860Z" fill="#6B3A1E"/>'
 +look('#7A5AC0',866,dx=12,lid='#3B2A5C')+brows('#4A2614',22,806)
 +'<path d="M340 920C440 950 560 950 660 920 664 1040 600 1130 500 1190 400 1130 336 1040 340 920Z" fill="#8E1A28"/><path d="M360 980C440 1000 560 1000 640 980M390 1050C450 1070 550 1070 610 1050" stroke="#5E1026" stroke-width="9" fill="none" stroke-linecap="round"/>'
 +'<path d="M500 430C340 440 262 620 256 830" stroke="#6A5F90" stroke-width="13" fill="none" stroke-linecap="round"/><path d="M240 1130C340 1180 430 1230 500 1320 570 1230 660 1180 760 1130" fill="none" stroke="#6A5F90" stroke-width="13" stroke-linecap="round"/>'
 +at(772,1130,card('s'),1.35,12)+fist(780,1380,True,sl='#201B2B')
 +at(212,1260,'<path d="M-40-96C-120-20-140 110-60 130H60C140 110 120-20 40-96Z" fill="#7A4A24"/><path d="M-50-140C-20-120 20-120 50-140L36-90H-36Z" fill="#5C3518"/><path d="M-46-92H46" stroke="#E9B949" stroke-width="18" stroke-linecap="round"/>',.9)+at(180,1140,coin(34))+at(236,1120,coin(34))+fist(222,1420,sl='#201B2B'))
# Riese
pine=lambda x,y,s:at(x,y,'<path d="M0-150 60-50H30L80 30H14V70H-14V30H-80L-30-50H-60Z" fill="#12291F"/>',s)
F['giant']=('black',moon()
 +'<g transform="translate(500 760) scale(1.28) translate(-500 -800)">'+cloak('#7A4A24')+ears('#D9A58E')+broad('#EBBFA6')
 +'<path d="M320 800C300 620 380 540 500 540S700 620 680 800C660 740 620 722 500 722S340 740 320 800Z" fill="#8A3B1C"/>'
 +look('#4A3A2A',856,dy=6)+'<path d="M370 806C420 776 470 790 500 812 530 790 580 776 630 806L620 832C580 812 540 816 500 838 460 816 420 812 380 832Z" fill="#6B2C14"/>'
 +bignose('#D98F78',952)+beard('#8A3B1C',1230,'#B85C30')+'<path d="M450 1000C480 1018 520 1018 550 1000" stroke="#5E1026" stroke-width="13" fill="none" stroke-linecap="round"/></g>'
 +'<g fill="#FDFCF7" opacity=".9"><path d="M-20 900C20 840 90 850 110 890 160 870 200 910 190 950H-40Z"/><path d="M820 1010C850 950 930 950 950 1000 1000 980 1050 1020 1040 1060H800C790 1040 800 1016 820 1010Z"/></g>'
 +'<path d="M-60 1420 120 1190 230 1330 340 1210 480 1400 640 1230 760 1370 900 1180 1060 1400V1760H-60Z" fill="#33476E"/><path d="M120 1190 176 1262 140 1286 110 1262 76 1292ZM340 1210 392 1282 350 1300 320 1272 288 1292ZM640 1230 700 1300 650 1318 616 1290 586 1300ZM900 1180 966 1262 920 1290 880 1262 846 1286Z" fill="#FDFCF7"/>'
 '<path d="M-60 1540C200 1440 760 1430 1060 1530V1760H-60Z" fill="#1F4A38"/>'+pine(100,1560,1)+pine(210,1590,.8)+pine(880,1560,1.05)+pine(780,1600,.75)
 +at(500,1530,'<path d="M-110 60V-60H-76V-34H-50V-60H-24V-34H24V-60H50V-34H76V-60H110V60Z" fill="#C9C3D6"/><path d="M-20 60V10A20 20 0 0 1 20 10V60Z" fill="#1B1530"/><path d="M-84-60V-120L-40-104-84-90M84-60V-120L128-104 84-90" fill="#C1272D" stroke="#6A7196" stroke-width="7"/>'))
# Gestaltwandler
F['shifter']=('joker',moon()
 +'<clipPath id="l"><rect x="-100" y="-100" width="600" height="1900"/></clipPath><clipPath id="r"><rect x="500" y="-100" width="600" height="1900"/></clipPath>'
 +'<g clip-path="url(#l)">'+cloak('#2C6E7A')+'<path d="M500 540C330 540 290 680 300 880 300 960 320 1010 340 1040L500 900Z" fill="#3B2430"/>'+neck()+face()+look('#2C8C86',862)+brows('#3B2430',10)+nose()+lips('#B5505A')+'<path d="M500 560C380 560 326 650 322 790 380 770 460 760 500 700Z" fill="#3B2430"/></g>'
 +'<g clip-path="url(#r)">'+cloak('#6B5A78')+'<path d="M560 700C640 640 690 520 700 380 790 470 820 640 770 800Z" fill="#6B5A78"/><path d="M620 700C680 640 710 560 718 470 760 540 770 640 740 760Z" fill="#C98A9A"/>'
 '<path d="M500 580C650 580 760 680 780 830 800 930 860 960 880 1010 830 1010 810 1020 800 1060 760 1040 730 1060 720 1110 680 1100 650 1130 640 1180 590 1170 540 1200 500 1240Z" fill="#8A7A9A"/><path d="M500 800C560 860 640 880 700 860 690 980 620 1090 500 1120Z" fill="#D8CFE2"/>'
 '<path d="M540 850C570 800 640 800 670 840 640 880 570 886 540 850Z" fill="#FFD75E"/><ellipse cx="606" cy="846" rx="10" ry="28" fill="#1B1530"/><path d="M530 830C570 780 640 770 690 806" stroke="#3B2A4C" stroke-width="18" fill="none" stroke-linecap="round"/><path d="M500 960H540C556 990 530 1010 500 1016Z" fill="#1B1530"/><path d="M500 1040C540 1070 590 1060 620 1030" stroke="#1B1530" stroke-width="13" fill="none" stroke-linecap="round"/><path d="M548 1056 562 1094 582 1052Z" fill="#FFFFFF"/></g>'
 +'<path d="M500 560V1240" stroke="#FFE9A8" stroke-width="12" stroke-dasharray="4 26" stroke-linecap="round"/>'
 +glow(500,1420,260)+'<g fill="none" stroke="#FFE9A8" stroke-width="26" stroke-linecap="round"><path d="M390 1390A116 116 0 0 1 600 1360"/><path d="M610 1450A116 116 0 0 1 400 1480"/></g><path d="M640 1300 624 1400 540 1346ZM360 1540 376 1440 460 1494Z" fill="#FFE9A8"/>'
 +hand(190,1420,sl='#24596A')+at(800,1430,sleeve('#54465F')+'<path d="M-106 116C-114 0-80-80 0-90S114 0 106 116C70 184-70 184-106 116Z" fill="#8A7A9A"/><g fill="#1B1530"><path d="M-84-40-104-110-54-60ZM-30-80-34-160 10-86ZM34-84 50-160 70-70ZM80-36 116-90 100-10Z"/></g><path d="M-50 60C-50 10 50 10 50 60 50 110-50 110-50 60Z" fill="#C98A9A"/>'))
# Kerkermeister
key=lambda r:f'<g transform="rotate({r})"><circle cy="66" r="26" fill="none" stroke="#C98F2A" stroke-width="14"/><path d="M0 92V210M0 170H34M0 204H40" stroke="#C98F2A" stroke-width="16" stroke-linecap="round"/></g>'
F['jailer']=('joker','<rect x="-60" y="-100" width="1120" height="1900" fill="#2A1833" opacity=".55"/><g stroke="#1B0F22" stroke-width="8" opacity=".6"><path d="M-60 60H1060M-60 260H100M900 260H1060M-60 460H100M900 460H1060M-60 660H100M900 660H1060M-60 860H1060M160-90V60M560-90V60M900-90V60M20 60V260M40 460V660M960 260V460M950 660V860"/></g>'
 +'<path d="M130 960V520C130 300 300 170 500 170S870 300 870 520V960Z" fill="#17101F"/><clipPath id="w"><path d="M160 960V520C160 320 320 200 500 200S840 320 840 520V960Z"/></clipPath><g clip-path="url(#w)"><rect width="1000" height="1000" fill="#33264C"/><circle cx="500" cy="560" r="310" fill="url(#moon)"/></g><g stroke="#0F0A15" stroke-width="28"><path d="M250 260V960M375 200V960M500 190V960M625 200V960M750 260V960M150 430H850"/></g>'
 +cloak('#4B3A52')+neck()+ears('#D9A58E')+broad('#E9BFA8')+look('#3B2430',862,lid='#D9A58E')+brows('#1F1830',36,812,26)+bignose('#D98F78',950)+beard('#1F1830',1170,'#4B4066')+'<path d="M450 1006C480 992 520 992 550 1006" stroke="#8E2A35" stroke-width="13" fill="none" stroke-linecap="round"/>'
 +'<path d="M310 770C290 600 380 540 500 540S710 600 690 770C600 720 400 720 310 770Z" fill="#5E3A28"/><path d="M300 742C420 690 580 690 700 742L700 800C580 750 420 750 300 800Z" fill="#8A5A34"/><g fill="#E9B949"><circle cx="360" cy="758" r="12"/><circle cx="430" cy="742" r="12"/><circle cx="500" cy="736" r="12"/><circle cx="570" cy="742" r="12"/><circle cx="640" cy="758" r="12"/></g>'
 +'<path d="M340 1130 430 1740M660 1130 570 1740" stroke="#7A4A24" stroke-width="44"/><path d="M200 1540H800" stroke="#7A4A24" stroke-width="50"/><rect x="440" y="1500" width="120" height="84" rx="12" fill="none" stroke="#E9B949" stroke-width="18"/>'
 +glow(205,1220,200)+at(205,1210,lantern(),1.05)+fist(222,1400,sl='#5E4A68')
 +fist(778,1120,True,sl='#5E4A68')+at(784,1290,'<circle r="92" fill="none" stroke="#E9B949" stroke-width="18"/>'+at(0,60,key(26)+key(-26)+key(0))))
# Drache
F['dragon']=('joker',moon()
 +'<path d="M340 1040C320 1200 190 1300 130 1740H870C810 1300 680 1200 660 1040Z" fill="#1F6B4A"/>'
 +'<g fill="#F1E6CB"><path d="M330 640C240 560 200 420 240 230 310 340 400 420 440 580Z"/><path d="M670 640C760 560 800 420 760 230 690 340 600 420 560 580Z"/></g><path d="M250 330C290 330 310 320 320 310M250 430C300 430 330 420 356 400M290 530C340 520 370 510 400 490M750 330C710 330 690 320 680 310M750 430C700 430 670 420 644 400M710 530C660 520 630 510 600 490" stroke="#C9B48A" stroke-width="10" fill="none" stroke-linecap="round"/>'
 +'<path d="M300 760C200 700 120 700 40 640 60 760 60 860 120 960 180 940 240 960 290 1000ZM700 760C800 700 880 700 960 640 940 760 940 860 880 960 820 940 760 960 710 1000Z" fill="#C1272D"/><path d="M70 690 280 830M110 880 280 900M930 690 720 830M890 880 720 900" stroke="#7A1420" stroke-width="10" stroke-linecap="round"/>'
 +'<path d="M500 540C370 540 280 640 270 790 264 900 320 960 330 1060 340 1180 420 1250 500 1250S660 1180 670 1060C680 960 736 900 730 790 720 640 630 540 500 540Z" fill="#2FA36B"/><path d="M500 540C630 540 720 640 730 790 736 900 680 960 670 1060 660 1180 580 1250 500 1250Z" fill="#268A5A"/>'
 '<path d="M500 560 540 640 500 700 460 640ZM500 700 532 770 500 830 468 770ZM500 830 526 890 500 940 474 890Z" fill="#7BE07F"/>'
 '<path d="M320 800C360 740 440 760 470 840 430 880 350 870 320 800ZM680 800C640 740 560 760 530 840 570 880 650 870 680 800Z" fill="#FFD75E"/><ellipse cx="408" cy="814" rx="13" ry="38" fill="#1B1530"/><ellipse cx="592" cy="814" rx="13" ry="38" fill="#1B1530"/><path d="M296 770C350 710 440 730 484 830M704 770C650 710 560 730 516 830" stroke="#14593A" stroke-width="24" fill="none" stroke-linecap="round"/>'
 '<path d="M400 1010C420 980 450 990 456 1020 440 1040 410 1040 400 1010ZM600 1010C580 980 550 990 544 1020 560 1040 590 1040 600 1010Z" fill="#0F3B26"/>'
 +glow(500,1380,420)+'<path d="M350 1096C430 1140 570 1140 650 1096 650 1170 700 1260 760 1330 740 1330 716 1326 700 1318 740 1400 740 1500 690 1590 690 1540 680 1500 660 1476 650 1580 590 1660 500 1700 410 1660 350 1580 340 1476 320 1500 310 1540 310 1590 260 1500 260 1400 300 1318 284 1326 260 1330 240 1330 300 1260 350 1170 350 1096Z" fill="#F08A2C"/><path d="M400 1130C460 1150 540 1150 600 1130 600 1220 650 1300 640 1400 620 1380 610 1370 600 1360 610 1460 570 1560 500 1620 430 1560 390 1460 400 1360 390 1370 380 1380 360 1400 350 1300 400 1220 400 1130Z" fill="#FFD75E"/><path d="M450 1144C480 1150 520 1150 550 1144 550 1260 570 1360 500 1500 430 1360 450 1260 450 1144Z" fill="#FFF8DC"/>'
 '<path d="M350 1092C430 1140 570 1140 650 1092" stroke="#0F3B26" stroke-width="18" fill="none" stroke-linecap="round"/><path d="M380 1108 400 1170 428 1124ZM620 1108 600 1170 572 1124Z" fill="#FFFFFF"/>')
