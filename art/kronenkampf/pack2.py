"""Pack 2: Seefahrt und Seeungeheuer."""
from style import *
import math
F={}
stripes=lambda c:''.join(f'<path d="M60 {y}C300 {y-70} 700 {y-70} 940 {y}" stroke="{c}" stroke-width="34" fill="none"/>' for y in range(1250,1800,84))
clipc='<clipPath id="u"><path d="M10 1740L20 1600C40 1330 170 1180 350 1120L650 1120C830 1180 960 1330 980 1600L990 1740Z"/></clipPath>'
# Matrose
spokes=''.join(f'<g transform="rotate({i*45})"><path d="M0 60V-250" stroke="#A8703F" stroke-width="26" stroke-linecap="round"/><circle cy="-262" r="24" fill="#8A5A34"/></g>' for i in range(8))
F['sailor']=('jack',moon()+cloak('#FDFCF7')+clipc+f'<g clip-path="url(#u)">{stripes("#24508F")}</g>'+neck()+ears()
 +'<path d="M330 760C300 860 316 920 340 950L360 800H640L660 950C684 920 700 860 670 760Z" fill="#C9813A"/>'+face()+look('#2C6E9E',866)+brows('#8A4E1C',-10,810)+bignose('#E3A48E',946)+smile('#A8434A',56,994,36)+cheeks(y=944)
 +'<path d="M262 1090C330 1100 430 1170 500 1270 570 1170 670 1100 738 1090 760 1180 700 1250 640 1290L500 1330 360 1290C300 1250 240 1180 262 1090Z" fill="#24508F"/><path d="M290 1150C370 1160 440 1220 500 1310 560 1220 630 1160 710 1150" stroke="#FDFCF7" stroke-width="11" fill="none"/><path d="M500 1262 440 1400 500 1370 560 1400Z" fill="#C1272D"/>'
 '<g transform="rotate(-9 500 700)"><path d="M250 640C240 520 380 470 500 470S760 520 750 640C740 700 640 720 500 720S260 700 250 640Z" fill="#FDFCF7"/><path d="M250 640C260 700 360 720 500 720S740 700 750 640C720 680 620 690 500 690S280 680 250 640Z" fill="#C9CEDF"/><path d="M318 690C400 660 600 660 682 690L676 780C600 750 400 750 324 780Z" fill="#24508F"/><circle cx="500" cy="462" r="26" fill="#C1272D"/><path d="M680 740C740 760 770 820 760 880M680 740C720 790 730 830 716 880" stroke="#24508F" stroke-width="18" fill="none" stroke-linecap="round"/></g>'
 +at(500,1610,'<circle r="190" fill="none" stroke="#A8703F" stroke-width="44"/><circle r="190" fill="none" stroke="#E9B949" stroke-width="9"/>'+spokes+'<circle r="52" fill="#E9B949"/><circle r="24" fill="#8A5A34"/>')
 +fist(262,1420,sl='#24508F')+fist(738,1420,True,sl='#24508F'))
# Schmugglerin
b,f=longhair('#3B2430','#6B4A56')
F['smuggler']=('red',moon()+b+cloak('#2C4A5E')+neck('#C98F72')+face('#E3B08F')+look('#4A8C6A',862,dx=-12)+brows('#2B1820',16)+nose()+lips('#B5303F')+f
 +'<path d="M312 790C300 610 390 530 500 530S700 610 688 790C640 720 570 700 500 700S360 720 312 790Z" fill="#C1272D"/><path d="M670 720C740 700 800 740 830 800 780 800 740 790 700 770 740 820 750 870 740 920 700 880 676 830 668 780Z" fill="#9E1C24"/><g fill="#FFE9A8"><circle cx="420" cy="620" r="13"/><circle cx="500" cy="590" r="13"/><circle cx="580" cy="620" r="13"/><circle cx="460" cy="668" r="11"/><circle cx="540" cy="668" r="11"/><circle cx="370" cy="690" r="11"/><circle cx="630" cy="690" r="11"/></g>'
 '<circle cx="344" cy="990" r="32" fill="none" stroke="#E9B949" stroke-width="11"/><circle cx="656" cy="990" r="32" fill="none" stroke="#E9B949" stroke-width="11"/>'
 +collar('#1D3444')+brooch('h')
 +glow(210,1170,240)+at(210,1180,lantern(),1.15)+fist(222,1400,skin='#E3B08F',line='#B5805F',sl='#38607A')
 +at(790,1230,'<path d="M-150-40H150V230H-150Z" fill="#A8703F"/><path d="M-150-40H150V10H-150ZM-150 180H150V230H-150Z" fill="#8A5A34"/><path d="M-150-40V230M150-40V230M-50 10V180M50 10V180" stroke="#5C3518" stroke-width="10"/><path d="M-120-40C-110-100-30-110-10-60 10-120 90-120 120-40Z" fill="#E9B949"/>'+at(-60,-66,coin(32))+at(50,-84,coin(32))+suit('h',0,96,44,'#5C3518'),.85)
 +fist(778,1470,True,skin='#E3B08F',line='#B5805F',sl='#38607A'))
# Wellenbrecher
F['breakwater']=('red',moon()+'<path d="M100 1740C110 1400 180 1180 330 1100L670 1100C820 1180 890 1400 900 1740Z" fill="#6A7196"/>'
 +'<path d="M330 640 420 530 560 510 680 600 720 760 700 930 720 1050 620 1150 500 1190 380 1150 280 1050 300 930 280 760Z" fill="#9BA3C2"/><path d="M560 510 680 600 720 760 700 930 720 1050 620 1150 500 1190 540 1000 600 800Z" fill="#7C84A8"/>'
 '<path d="M330 640 400 700 500 670 600 700 680 600M400 700 390 780M600 700 620 780M310 940 380 960M700 930 620 960" stroke="#5A6188" stroke-width="11" fill="none" stroke-linecap="round" stroke-linejoin="round"/>'
 '<path d="M350 800 480 840 470 890 370 880ZM650 800 520 840 530 890 630 880Z" fill="#2A2F4C"/><circle cx="430" cy="862" r="19" fill="#8FE3F0"/><circle cx="570" cy="862" r="19" fill="#8FE3F0"/><path d="M330 780 486 826M670 780 514 826" stroke="#474D70" stroke-width="28" stroke-linecap="round"/><path d="M470 880 450 970 500 990 550 970 530 880Z" fill="#B9C0DA"/><path d="M410 1050H590" stroke="#2A2F4C" stroke-width="20" stroke-linecap="round"/>'
 '<path d="M300 960C280 1060 300 1130 340 1190 350 1150 360 1130 356 1100 380 1170 410 1220 450 1250 446 1200 450 1180 440 1140 470 1200 490 1240 500 1290 510 1240 530 1200 560 1140 550 1180 554 1200 550 1250 590 1220 620 1170 644 1100 640 1130 650 1150 660 1190 700 1130 720 1060 700 960 680 1030 640 1080 590 1090 540 1096 460 1096 410 1090 360 1080 320 1030 300 960Z" fill="#2F7A5A"/>'
 +crown(500,540,.95,gem='h')
 +'<path d="M-60 1360C-40 1100 60 960 200 980 280 1000 270 1090 200 1080 260 1120 260 1200 330 1240 300 1330 200 1400 -60 1420Z" fill="#2B6E9E"/><path d="M-60 1300C-30 1100 70 990 190 1006M-20 1360C20 1180 100 1100 180 1110" stroke="#CFE8F5" stroke-width="14" fill="none" stroke-linecap="round"/><path d="M1060 1360C1040 1100 940 960 800 980 720 1000 730 1090 800 1080 740 1120 740 1200 670 1240 700 1330 800 1400 1060 1420Z" fill="#2B6E9E"/><path d="M1060 1300C1030 1100 930 990 810 1006M1020 1360C980 1180 900 1100 820 1110" stroke="#CFE8F5" stroke-width="14" fill="none" stroke-linecap="round"/>'
 '<g fill="#FDFCF7"><circle cx="250" cy="940" r="18"/><circle cx="300" cy="1010" r="13"/><circle cx="210" cy="900" r="11"/><circle cx="750" cy="940" r="18"/><circle cx="700" cy="1010" r="13"/><circle cx="800" cy="890" r="12"/></g>'
 +waves(1390))
# Fischhaendlerin
fish=lambda c,l:f'<path d="M-150 0C-90-80 40-90 120 0 40 90-90 80-150 0Z" fill="{c}"/><path d="M100 0 190-74C176-30 176 30 190 74Z" fill="{c}"/><path d="M-60-58C-20-110 30-110 50-62Z" fill="{l}"/><path d="M-84-46C-60-20-60 20-84 46" stroke="{l}" stroke-width="10" fill="none"/><path d="M-30-24C-14-10-14 10-30 24M10-30C28-12 28 12 10 30M50-22C64-8 64 8 50 22" stroke="{l}" stroke-width="8" fill="none" stroke-linecap="round"/><circle cx="-110" cy="-14" r="14" fill="#FDFCF7"/><circle cx="-110" cy="-14" r="7" fill="#1B1530"/>'
b,f=longhair('#C9813A','#EBAE66')
F['fishmonger']=('red',moon()+tunic('#2C6E7A')+neck()+broad()+look('#3F7A5A',858)+brows('#8A4E1C',-14,800)+bignose('#E8A893',930)+smile('#A8303F',60,986,46)+cheeks(y=930,o=.7)
 +'<path d="M316 800C330 740 400 710 500 712S670 740 684 800C690 720 640 660 500 660S310 720 316 800Z" fill="#C9813A"/><path d="M270 860C240 640 340 510 500 510S760 640 730 860C716 760 640 700 500 700S284 760 270 860Z" fill="#FDFCF7"/><path d="M250 850C280 740 380 690 500 690S720 740 750 850" fill="none" stroke="#C9CEDF" stroke-width="26" stroke-dasharray="6 30" stroke-linecap="round"/><path d="M430 520C370 540 330 590 316 650M570 520C630 540 670 590 684 650" stroke="#C9CEDF" stroke-width="10" fill="none" stroke-linecap="round"/>'
 '<path d="M350 1250H650L700 1740H300Z" fill="#FDFCF7"/><path d="M370 1130 380 1260M630 1130 620 1260" stroke="#FDFCF7" stroke-width="34"/><path d="M400 1430H600V1520C600 1570 400 1570 400 1520Z" fill="none" stroke="#C9CEDF" stroke-width="10"/>'+suit('d',500,1338,42,RED)
 +at(205,1190,fish('#8FB4CE','#5E86A6'),.8,-62)+fist(222,1410,sl='#38889A')
 +at(822,1160,fish('#E58A4C','#B85C24'),1.35,-104)+fist(790,1420,True,sl='#38889A'))
# Lademeister
F['loadmaster']=('red',moon()+'<path d="M-40 250H760" stroke="#5C3518" stroke-width="40"/><path d="M-40 420 260 250" stroke="#5C3518" stroke-width="26"/><path d="M740 250V360" stroke="#F1E6CB" stroke-width="12"/><path d="M740 350V400C740 470 650 470 660 410" fill="none" stroke="#8E95B4" stroke-width="24" stroke-linecap="round"/><circle cx="740" cy="340" r="26" fill="#8E95B4"/>'
 +cloak('#FDFCF7')+clipc+f'<g clip-path="url(#u)">{stripes("#C1272D")}</g>'+neck('#C98F72')+ears('#C98F72')+broad('#E3A884')+look('#3B6A4A',858)+brows('#3B1E10',18,806,24)+bignose('#C9806A',946)+beard('#5C2E16',1190,'#8A4E2C')+smile('#8E2A35',44,996,18)
 +'<path d="M320 770C300 620 390 560 500 560S700 620 680 770C610 720 390 720 320 770Z" fill="#24508F"/><path d="M306 740C420 690 580 690 694 740L696 806C580 756 420 756 304 806Z" fill="#1A3560"/>'
 +at(500,1500,'<path d="M-260-170H260V300H-260Z" fill="#B97F45"/><path d="M-260-170H260V-100H-260ZM-260 60H260V130H-260Z" fill="#8A5A34"/><path d="M-260-170V300M260-170V300" stroke="#5C3518" stroke-width="18"/><path d="M-200-100 200 60M200-100-200 60" stroke="#8A5A34" stroke-width="30"/><path d="M0-170V300" stroke="#F1E6CB" stroke-width="20"/>'+f'<circle r="74" cy="-20" fill="#F1E6CB"/>'+suit('d',0,-20,46,RED))
 +fist(240,1400,skin='#E3A884',line='#B5765A',sl='#C98F72')+fist(760,1400,True,skin='#E3A884',line='#B5765A',sl='#C98F72'))
# Galionsfigur
F['figurehead']=('black',moon()+'<path d="M500 700 470 60 530 60Z" fill="#5C3518"/><path d="M500 180 180 760M500 180 820 760" stroke="#F1E6CB" stroke-width="7"/>'
 +'<path d="M500 760C250 860 60 1060-60 1300V1760H1060V1300C940 1060 750 860 500 760Z" fill="#7A4A24"/><path d="M500 760V1760M500 900C300 980 120 1160-60 1420M500 900C700 980 880 1160 1060 1420M500 1060C340 1140 160 1300-20 1560M500 1060C660 1140 840 1300 1020 1560" stroke="#5C3518" stroke-width="12" fill="none"/><path d="M500 760C250 860 60 1060-60 1300M500 760C750 860 940 1060 1060 1300" stroke="#E9B949" stroke-width="20" fill="none"/>'
 +'<path d="M500 500C340 500 280 640 290 800 296 940 200 980 180 1080 260 1090 300 1060 330 1010 330 1080 290 1130 240 1160 320 1180 380 1140 400 1070H600C620 1140 680 1180 760 1160 710 1130 670 1080 670 1010 700 1060 740 1090 820 1080 800 980 704 940 710 800 720 640 660 500 500 500Z" fill="#E9B949"/>'
 +'<path d="M440 1010H560V1130L500 1230 440 1130Z" fill="#C98F5A"/>'+face('#EBBE8A')+eyes('#FFF3CC','#7A4A24',868)+brows('#A8703F',-6,808)+'<path d="M500 850V930C490 950 510 954 524 946" stroke="#C98F5A" stroke-width="9" fill="none" stroke-linecap="round"/>'+lips('#B5653F')
 +'<path d="M500 530C380 530 316 640 330 820 380 770 440 750 500 690 560 750 620 770 670 820 684 640 620 530 500 530Z" fill="#F3C75A"/><path d="M500 560V680M430 580C390 620 366 680 360 750M570 580C610 620 634 680 640 750" stroke="#C98F2A" stroke-width="11" fill="none" stroke-linecap="round"/>'
 '<path d="M360 700C440 650 560 650 640 700L630 740C560 694 440 694 370 740Z" fill="#B97F22"/>'
 '<path d="M340 1130C400 1180 600 1180 660 1130 700 1240 660 1340 640 1440 620 1560 560 1650 500 1700 440 1650 380 1560 360 1440 340 1340 300 1240 340 1130Z" fill="#D9A25E"/><path d="M340 1130C400 1180 600 1180 660 1130" stroke="#B97F22" stroke-width="18" fill="none"/>'
 +at(500,1400,'<path d="M0-170C60-140 110-130 160-134 170 20 110 130 0 190-110 130-170 20-160-134-110-130-60-140 0-170Z" fill="#24508F" stroke="#FFE9A8" stroke-width="16"/>'+suit('c',0,-6,72,'#FFE9A8'),1.2)
 +waves(1540))
# Flaschenpost
F['messageBottle']=('black',moon()+'<g stroke="#FDFCF7" stroke-width="12" fill="none" stroke-linecap="round"><path d="M170 330C200 300 230 300 250 330 270 300 300 300 330 330M690 250C714 226 738 226 754 250 770 226 794 226 818 250"/></g>'
 +waves(1040)
 +'<g transform="translate(500 960) rotate(17)">'+glow(0,-30,560)+'<path d="M-70-470H70V-330C70-270 190-220 190-90V330C190 380 160 400 120 400H-120C-160 400-190 380-190 330V-90C-190-220-70-270-70-330Z" fill="#BFE6D8" opacity=".55"/>'
 '<path d="M-110-90H110V330H-110Z" fill="#F7EBCB"/><path d="M-110-90C-140-90-140-40-110-40H110C140-40 140-90 110-90ZM-110 330C-140 330-140 284-110 284H110C140 284 140 330 110 330Z" fill="#D9C08C"/><path d="M-70 20H70M-70 70H50M-70 120H64" stroke="#7A5A34" stroke-width="13" stroke-linecap="round"/><path d="M0-60V300" stroke="#C1272D" stroke-width="20" opacity="0"/><circle cy="208" r="46" fill="#C1272D"/>'+suit('c',0,208,26,CREAM)
 +'<path d="M-70-470H70V-330C70-270 190-220 190-90V330C190 380 160 400 120 400H-120C-160 400-190 380-190 330V-90C-190-220-70-270-70-330Z" fill="none" stroke="#E3FFF4" stroke-width="15"/><path d="M-150-80V270" stroke="#FFFFFF" stroke-width="20" stroke-linecap="round" opacity=".85"/><path d="M-48-560H48L56-452H-56Z" fill="#A8703F"/><path d="M-84-470H84V-430H-84Z" fill="#E3FFF4"/></g>'
 +'<g transform="translate(0 300)">'+waves(1040)+'</g>')
# Lotsin
b,f=bob('#6B3A1E','#A8643A')
F['pilot']=('black',moon()+cloak('#E0A422')+b+neck()+face()+look('#3F6FA8',866)+brows('#4A2614',10,812)+nose()+smile('#A8434A',42,994,20)+cheeks()+f
 +'<path d="M130 760C190 700 260 690 300 660 300 520 390 450 500 450S700 520 700 660C740 690 810 700 870 760 780 830 700 800 640 780 560 756 440 756 360 780 300 800 220 830 130 760Z" fill="#F3C22F"/><path d="M500 450C610 450 700 520 700 660 740 690 810 700 870 760 780 830 700 800 640 780 600 768 550 760 500 760Z" fill="#D99A1E"/><path d="M296 664C400 620 600 620 704 664" stroke="#B97F22" stroke-width="16" fill="none"/>'
 '<path d="M300 1080C380 1150 620 1150 700 1080L740 1200 560 1270 500 1210 440 1270 260 1200Z" fill="#F3C22F" stroke="#B97F22" stroke-width="10" stroke-linejoin="round"/><path d="M500 1230V1740" stroke="#B97F22" stroke-width="13"/>'
 +fist(286,1440,sl='#C98A18')+fist(714,1440,True,sl='#C98A18')
 +glow(500,1430,330)+at(500,1430,'<circle r="215" fill="#C98F2A"/><circle r="182" fill="#FFF8E6"/><g stroke="#1D2433" stroke-width="12" stroke-linecap="round"><path d="M0-164V-136M0 164V136M-164 0H-136M164 0H136"/></g><path d="M0-128 24-24 128 0 24 24 0 128-24 24-128 0-24-24Z" fill="#C9CEDF"/><g transform="rotate(32)"><path d="M0-140 34 0H-34Z" fill="#C1272D"/><path d="M0 140 34 0H-34Z" fill="#24508F"/></g><circle r="17" fill="#E9B949"/>')
 +fist(286,1440,sl='#C98A18').replace(sleeve('#C98A18'),'')+fist(714,1440,True,sl='#C98A18').replace(sleeve('#C98A18'),''))
# Klabautermann
F['klabauter']=('black',moon('pale','#7FC6D9')
 +cloak('#2F5B50')+'<path d="M330 850C230 780 160 790 110 830 160 900 240 930 330 930ZM670 850C770 780 840 790 890 830 840 900 760 930 670 930Z" fill="#7FB8B0"/>'+broad('#9BD1C6')
 +'<circle cx="430" cy="860" r="50" fill="#FFF3CC"/><circle cx="570" cy="860" r="50" fill="#FFF3CC"/><circle cx="442" cy="866" r="17" fill="#1B1530"/><circle cx="558" cy="866" r="17" fill="#1B1530"/><path d="M366 790C410 780 450 800 484 830M634 790C590 780 550 800 516 830" stroke="#B5481E" stroke-width="28" stroke-linecap="round" fill="none"/>'+bignose('#E58A7A',960)
 +'<path d="M320 860C280 1000 300 1120 250 1230 320 1220 350 1190 366 1160 380 1240 420 1290 460 1330 466 1280 480 1250 500 1220 520 1250 534 1280 540 1330 580 1290 620 1240 634 1160 650 1190 680 1220 750 1230 700 1120 720 1000 680 860 670 940 640 990 590 1000 560 976 530 980 500 990 470 980 440 976 410 1000 360 990 330 940 320 860Z" fill="#D9602A"/><path d="M392 1050C400 1120 420 1180 446 1220M608 1050C600 1120 580 1180 554 1220M500 1090V1180" stroke="#F08A4C" stroke-width="13" fill="none" stroke-linecap="round"/><path d="M430 1030C470 1010 530 1010 570 1030 560 1064 440 1064 430 1030Z" fill="#3B1420"/><path d="M462 1024V1046M520 1022V1044" stroke="#FDFCF7" stroke-width="16"/>'
 '<path d="M310 780C310 610 380 470 560 420 700 390 830 470 850 620 780 540 720 530 690 580 690 660 694 720 690 780 580 730 420 730 310 780Z" fill="#C98A18"/><path d="M850 620C780 540 720 530 690 580 680 520 640 470 560 420 700 390 830 470 850 620Z" fill="#F3C22F"/><circle cx="852" cy="640" r="32" fill="#FFE9A8"/><path d="M296 768C420 706 580 706 704 768L700 826C580 768 420 768 300 826Z" fill="#8A5A18"/>'
 '<path d="M560 1040 690 1090V1040C690 1000 770 1000 770 1040V1120C770 1160 700 1160 680 1130L556 1064Z" fill="#7A4A24"/><g fill="#E3E6F2" opacity=".75"><circle cx="730" cy="970" r="24"/><circle cx="770" cy="900" r="32"/><circle cx="740" cy="820" r="22"/></g>'
 +at(205,1160,'<path d="M0 0V330" stroke="#8A5A34" stroke-width="30" stroke-linecap="round"/><path d="M-110-60H70C100-60 120-30 130 0L70 20V40H-110Z" fill="#8E95B4"/><path d="M-110-60H-70V40H-110Z" fill="#6A7196"/>',1,-12)
 +fist(240,1410,skin='#9BD1C6',line='#5E9A8E',sl='#24473F')+hand(778,1420,True,skin='#9BD1C6',sl='#24473F'))
# Krake
def arm(d,w=74): return f'<path d="{d}" fill="none" stroke="#B5456A" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/><path d="{d}" fill="none" stroke="#F0A8B8" stroke-width="{w*.24:.0f}" stroke-linecap="round" stroke-dasharray="2 {w*.52:.0f}" transform="translate(0 {w*.2:.0f})"/>'
F['kraken']=('joker',moon()+arm('M330 1000C160 960 60 820 110 640 130 560 210 560 220 630')+arm('M670 1000C840 960 940 820 890 640 870 560 790 560 780 630')
 +at(168,520,card('h'),1.05,-14)+at(836,520,card('s'),1.05,14)
 +arm('M340 1060C200 1080 100 1180 60 1330',80)+arm('M660 1060C800 1080 900 1180 940 1330',80)
 +'<path d="M500 330C300 330 200 480 220 660 236 790 290 850 300 960 310 1080 380 1160 500 1160S690 1080 700 960C710 850 764 790 780 660 800 480 700 330 500 330Z" fill="#D05C82"/><path d="M500 330C700 330 800 480 780 660 764 790 710 850 700 960 690 1080 620 1160 500 1160 620 1060 640 800 620 640 606 500 570 400 500 330Z" fill="#B5456A"/><g fill="#F0A8B8" opacity=".7"><ellipse cx="350" cy="480" rx="40" ry="54" transform="rotate(30 350 480)"/><circle cx="430" cy="420" r="20"/><circle cx="300" cy="590" r="18"/></g>'
 '<ellipse cx="400" cy="850" rx="82" ry="74" fill="#FFE27A"/><ellipse cx="600" cy="850" rx="82" ry="74" fill="#FFE27A"/><rect x="346" y="834" width="108" height="34" rx="17" fill="#1B1530"/><rect x="546" y="834" width="108" height="34" rx="17" fill="#1B1530"/><path d="M304 760C360 740 430 760 480 810M696 760C640 740 570 760 520 810" stroke="#7A2446" stroke-width="28" fill="none" stroke-linecap="round"/><path d="M430 1010C470 990 530 990 570 1010 550 1060 450 1060 430 1010Z" fill="#5E1026"/>'
 +arm('M410 1120C360 1260 230 1300 250 1420 270 1490 370 1470 356 1400',72)+arm('M590 1120C640 1260 770 1300 750 1420 730 1490 630 1470 644 1400',72)+at(336,1290,card('d'),.95,-8)+at(664,1290,card('c'),.95,8)+arm('M500 1140C490 1260 530 1340 500 1480',78)
 +waves(1430))
# Mahlstrom
def spiral(r0,r1,turn,off,sq=.52):
    p=[]
    for i in range(121):
        t=i/120;a=off+t*turn*2*math.pi;r=r0+(r1-r0)*t
        p.append(f'{500+math.cos(a)*r:.0f} {980+math.sin(a)*r*sq+(1-t)*150:.0f}')
    return 'M'+'L'.join(p)
F['maelstrom']=('joker',moon()+'<path d="M-60 60C160 120 260 40 420 90 580 140 760 40 1060 110V-140H-60Z" fill="#2A1833"/><path d="M700 80 620 260 690 250 600 440 780 210 706 220 770 90Z" fill="#FFE27A"/>'
 +'<path d="M-60 800C200 740 800 740 1060 800V1760H-60Z" fill="#1C4C78"/>'
 +''.join(f'<ellipse cx="500" cy="{980+(560-r)*.27:.0f}" rx="{r}" ry="{r*.5:.0f}" fill="{c}"/>' for r,c in ((560,'#24608F'),(450,'#2B6E9E'),(345,'#1F5684'),(245,'#174468'),(155,'#0F2E4A'),(75,'#061522')))
 +''.join(f'<path d="{spiral(60,560,1.35,o)}" fill="none" stroke="{c}" stroke-width="{w}" stroke-linecap="round"/>' for o,c,w in ((0,'#CFE8F5',17),(2.1,'#8FC1DC',13),(4.2,'#5E9BC0',13)))
 +at(290,860,'<path d="M-130 20H130L96 96H-96Z" fill="#7A4A24"/><path d="M-130 20H130L120 46H-120Z" fill="#E9B949"/><path d="M0 20V-230M-70 20V-170M70 20V-150" stroke="#5C3518" stroke-width="13"/><path d="M8-220C90-190 100-90 90-30H8ZM-62-160C-10-140-14-70-22-20H-62ZM78-140C130-120 134-60 124-20H78Z" fill="#FDFCF7"/><path d="M0-230 60-214 0-196Z" fill="#C1272D"/>',1,24)
 +at(790,1180,card('h'),.8,34)+at(640,1370,card('s'),.7,-24)+at(330,1340,card('d'),.7,18)
 +'<g fill="#E3F3FB"><circle cx="110" cy="1180" r="16"/><circle cx="170" cy="1290" r="12"/><circle cx="880" cy="900" r="15"/><circle cx="930" cy="1010" r="11"/><circle cx="520" cy="1500" r="13"/></g>')
# Sirene
b,f=longhair('#2C9C8E','#7BE0CF','#1F7A70')
note=lambda x,y,s,r=0:at(x,y,'<ellipse cx="-20" cy="50" rx="34" ry="26" transform="rotate(-20 -20 50)" fill="#FFE9A8"/><path d="M8 44V-80C30-50 66-50 70-6" fill="none" stroke="#FFE9A8" stroke-width="14" stroke-linecap="round" stroke-linejoin="round"/>',s,r)
F['siren']=('joker',moon()
 +'<path d="M760 1500C900 1360 930 1160 860 960L900 940C980 1160 960 1400 830 1580Z" fill="#2C8C86"/><path d="M880 960C800 920 720 800 740 700 820 740 860 780 880 830 900 780 940 720 1030 700 1040 800 980 910 880 960Z" fill="#5FC9B8"/><path d="M880 940C850 880 800 800 770 750M880 940C920 870 960 800 1000 740" stroke="#1F7A70" stroke-width="9" fill="none" stroke-linecap="round"/>'
 +'<path d="M224 1270C190 1420 180 1560 170 1740H830C820 1560 810 1420 776 1270Z" fill="#1F7A70"/>'
 +b+'<path d="M200 1740C200 1400 300 1180 420 1110H580C700 1180 800 1400 800 1740Z" fill="#F6DCC8"/><path d="M300 1330C380 1290 460 1310 500 1370 540 1310 620 1290 700 1330 740 1420 700 1500 600 1500 540 1500 510 1470 500 1440 490 1470 460 1500 400 1500 300 1500 260 1420 300 1330Z" fill="#B06CC0"/><path d="M400 1320V1490M340 1330 380 1480M460 1340 430 1486M600 1320V1490M660 1330 620 1480M540 1340 570 1486" stroke="#7A3B8A" stroke-width="9" stroke-linecap="round"/>'
 +neck()+face()+look('#2C8C9E',866,lid='#7FC9BE')+brows('#1F7A70',-12,804)+nose()+'<ellipse cx="500" cy="1000" rx="38" ry="30" fill="#A11D33"/><path d="M474 1010C486 1000 514 1000 526 1010 516 1026 484 1026 474 1010Z" fill="#E0757A"/>'+cheeks()+f
 +'<path d="M340 700 380 570 430 640 500 520 570 640 620 570 660 700C560 660 440 660 340 700Z" fill="#FFB9A8" stroke="#D9756A" stroke-width="9" stroke-linejoin="round"/><path d="M500 540V660M390 600 400 676M610 600 600 676" stroke="#D9756A" stroke-width="9" stroke-linecap="round"/><circle cx="500" cy="660" r="20" fill="#FDFCF7"/>'
 '<path d="M380 1140C430 1210 570 1210 620 1140" fill="none" stroke="#FDFCF7" stroke-width="18" stroke-dasharray="1 27" stroke-linecap="round"/>'
 +glow(170,1000,180)+note(170,1010,1.25,-8)+note(250,420,.95,10)+note(130,680,.8,-14)+note(700,360,.85,8)
 +waves(1500,'#2C8C9E','#1F6A84'))
