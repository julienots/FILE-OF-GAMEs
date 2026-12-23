"""Icônes du jeu en SVG : formes rondes, deux tons, contour épais."""
import os
O='#1b2a2b'
def ico(n,corps):
    open(f'../../ui/ico/{n}.svg','w').write(f'<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="0 0 96 96"><g stroke-linejoin="round" stroke-linecap="round" stroke="{O}" stroke-width="6">{corps}</g></svg>')
P=lambda d,f,x='':f'<path d="{d}" fill="{f}" {x}/>'
L=lambda d,c,w:f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}"/>'
C=lambda x,y,r,f,e='':f'<circle cx="{x}" cy="{y}" r="{r}" fill="{f}" {e}/>'
N='stroke="none"'
ico('goutte',P('M48 9C60 28 78 42 78 60a30 28 0 0 1-60 0C18 42 36 28 48 9Z','#ffb62e')+P('M31 56c0 12 7 18 15 20','none','stroke="#fff2c0" stroke-width="7"')+C(56,46,5,'#fff2c0',N))
ico('arbre',P('M41 60c1 12-2 20-9 27h32c-7-7-10-15-9-27Z','#a56b3f')+P('M48 8c12 0 19 7 20 15 11 1 18 9 17 19-1 11-10 17-20 16-4 6-10 8-17 8s-13-2-17-8c-10 1-19-5-20-16-1-10 6-18 17-19C29 15 36 8 48 8Z','#62c950')+P('M34 26c4-6 9-8 15-8M24 40c0-4 2-7 6-9','none','stroke="#c9f59a" stroke-width="6"'))
ico('petale',''.join(f'<path d="M48 48C34 38 34 16 48 10c14 6 14 28 0 38Z" fill="#ff86a8" transform="rotate({a} 48 48)"/>' for a in range(0,360,72))+C(48,48,10,'#ffd34d'))
ico('graine',P('M60 12c18 10 24 34 12 52-11 17-33 23-46 14S12 48 24 32C33 19 47 8 60 12Z','#8bd450')+L('M58 24C46 32 36 46 32 64','#e2ffb5',7))
ico('retour',P('M44 18 16 48l28 30c5 4 11 0 11-6V60h16c7 0 11-4 11-12s-4-12-11-12H55V24c0-6-6-10-11-6Z','#fff7e6'))
ico('reglages',''.join(f'<rect x="39" y="6" width="18" height="22" rx="8" fill="#dfe9ea" transform="rotate({a} 48 48)"/>' for a in range(0,360,45))+C(48,48,29,'#dfe9ea')+C(48,48,11,'#4b8f8a'))
ico('livre',P('M48 24C38 14 22 13 12 17v56c12-4 26-2 36 7 10-9 24-11 36-7V17c-10-4-26-3-36 7Z','#fff3d6')+L('M48 26v50',O,5)+L('M22 32c6-1 11 0 16 3M22 46c6-1 11 0 16 3M74 32c-6-1-11 0-16 3','#c79a5a',5))
ico('lune',P('M60 10C34 12 16 31 18 54c2 20 20 34 40 32 12-1 22-8 27-18-26 6-46-24-25-58Z','#ffe27a')+C(74,24,5,'#fff',N)+C(82,42,3.5,'#fff',N))
ico('coeur',P('M48 82C22 64 10 50 12 33c2-19 27-24 36-6 9-18 34-13 36 6 2 17-10 31-36 49Z','#ff5a6e')+L('M25 36c0-6 4-9 8-10','#ffd0d6',6))
ico('eclair',P('M56 6 20 52c-3 4-1 8 4 8h18l-8 30 40-46c3-4 1-8-4-8H52l8-26c1-5-1-7-4-4Z','#ffd23c'))
ico('horloge',C(48,50,36,'#fff7e6')+L('M48 30v21l13 9',O,7)+L('M36 8h24',O,8))
ico('cadenas',L('M30 44V32c0-24 36-24 36 0v12',O,16)+L('M30 44V32c0-24 36-24 36 0v12','#dfe9ea',6)+'<rect x="16" y="42" width="64" height="44" rx="16" fill="#ffc04a"/>'+C(48,62,6,O,N))
ico('coche',L('M18 52l20 20 40-46',O,22)+L('M18 52l20 20 40-46','#8dff5a',11))
ico('croix',L('M24 24l48 48M72 24 24 72',O,22)+L('M24 24l48 48M72 24 24 72','#ff6b6b',11))
ico('quetes','<rect x="16" y="14" width="64" height="72" rx="14" fill="#fff3d6"/>'+'<rect x="32" y="6" width="32" height="16" rx="8" fill="#c98a4a"/>'+L('M28 42l5 5 9-10M28 63l5 5 9-10','#4fb84a',6)+L('M52 43h16M52 64h16','#b99a6a',6))
ico('chemin',L('M20 82c30 0 20-22 34-26s-4-24 22-34',O,20)+L('M20 82c30 0 20-22 34-26s-4-24 22-34','#ffdf9a',9)+C(20,80,9,'#ff86a8')+C(76,20,11,'#ffd23c'))
ico('heros',P('M20 28 22 8l18 12h16L74 8l2 20c8 10 8 30-2 42-14 16-38 16-52 0-10-12-10-32-2-42Z','#ff9a4a')+P('M30 60c6-8 12-8 18 0 6-8 12-8 18 0-4 12-10 18-18 20-8-2-14-8-18-20Z','#fff3e0',N)+C(35,45,5.5,O,N)+C(61,45,5.5,O,N)+C(48,61,5,O,N))
ico('cible',C(48,48,36,'#ff5a5a')+C(48,48,22,'#fff',N)+C(48,48,10,'#ff5a5a',N))
ico('vitesse',P('M18 66c-4-14 8-18 16-26l16-22c6 0 10 4 9 10l-4 14 21 8c10 4 10 18 0 20H26c-4 0-7 0-8-4Z','#7fd0ff')+L('M8 34h18M6 48h12','#fff',6))
ico('crane',P('M48 10c-22 0-36 15-34 34 1 11 6 16 12 20v12c0 6 4 8 8 8h28c4 0 8-2 8-8V64c6-4 11-9 12-20 2-19-12-34-34-34Z','#fff7e6')+C(34,46,8,O,N)+C(62,46,8,O,N)+L('M41 72v10M55 72v10',O,5))
ico('pause','<rect x="24" y="18" width="18" height="60" rx="9" fill="#fff"/><rect x="54" y="18" width="18" height="60" rx="9" fill="#fff"/>')
ico('jouer',P('M30 16c-6-3-10 0-10 6v52c0 6 4 9 10 6l46-25c6-4 6-10 0-14Z','#fff'))
ico('main',P('M38 86C26 78 16 62 12 54c-3-6 5-11 10-6l10 10V20c0-9 13-9 13 0v20c0-7 12-7 12 0v5c0-6 11-6 11 1v5c0-5 10-5 10 2 0 14-2 26-8 34Z','#fff3e0'))
ico('trophee',L('M24 22H12c0 18 6 26 18 28M72 22h12c0 18-6 26-18 28',O,8)+P('M24 12h48v24c0 18-10 28-24 28S24 54 24 36Z','#ffd23c')+P('M42 62h12v10h10c4 0 6 4 6 12H26c0-8 2-12 6-12h10Z','#e8a92e')+L('M36 22v14c0 6 2 9 5 12','#fff2c0',6))
ico('feuille',P('M14 82C8 44 34 12 84 12 86 60 56 88 24 76Z','#6fd15a')+L('M14 84C28 62 44 46 62 34',O,6))
ico('bouclier',P('M48 8c12 8 22 10 34 10 2 34-8 58-34 70C22 76 12 52 14 18c12 0 22-2 34-10Z','#7fd0ff')+L('M28 32c0 16 4 26 12 34','#e6f7ff',7))
ico('duel',L('M22 22l52 52M74 22 22 74',O,17)+L('M22 22l52 52M74 22 22 74','#e8f0f0',7)+C(20,76,9,'#c98a4a')+C(76,76,9,'#c98a4a'))
