import json
L="""v01|VOLVA|Le Ragnarök a eu lieu. Tu l'as perdu, toi aussi.
v02|THOR|Où sont-ils ?
v03|VOLVA|Morts. Tous. Quelque chose les mange encore.
v04|THOR|Mjöllnir. À moi.
v05|VOLVA|Tu l'as vu, derrière la montagne. Ne me dis pas ce que c'était.
v06|VOLVA|Trois braises divines brûlent encore dans ces ruines. Prends-les avant que les morts ne les éteignent.
v07|THOR|Les morts se relèvent. Qu'ils essaient.
v08|VOLVA|Le Veilleur est dans la grande salle. Il n'a plus d'yeux. Il surveille quand même.
h01|HEIMDALL|Qui entre ? Je ne vois plus rien. Je ne vois plus que lui.
h02|HEIMDALL|J'ai sonné du cor. Personne n'est venu. Personne, Thor.
h03|HEIMDALL|Il me regarde par mes propres orbites.
h04|THOR|Dors, gardien. Je prends la garde.
v09|VOLVA|Sa colère est entrée en toi. Laisse-la sortir.
v10|VOLVA|La forêt des pendus. Odin s'y est pendu neuf nuits. D'autres l'ont imité. Ils ne savaient pas redescendre.
v11|VOLVA|Des choses marchent entre les troncs. L'œil ne les voit pas. La foudre, si.
t03|THOR|Ils respirent encore.
v12|VOLVA|Trois cœurs battent dans les arbres. Arrête-les.
m01|MERE|Reste. Il fait doux, au bout de la corde.
m02|MERE|Mes enfants pèsent si lourd.
v13|VOLVA|Regarde ce qu'elle gardait dans son ventre. L'œil de ton père.
r01|REGARD|Thor.
t04|THOR|C'était ma voix.
v14|VOLVA|Les montagnes des géants. Ton père est enterré sous leurs pieds.
v15|VOLVA|Compte les sommets, Thor. Hier, il y en avait un de moins.
t05|THOR|La montagne a respiré.
g01|HRUNGNIR|Petit dieu.
g02|HRUNGNIR|Ton père criait moins fort.
o01|ODIN|Mon fils. J'ai échangé un œil contre la sagesse. J'aurais dû échanger les deux.
o02|ODIN|Prends ce qu'il me reste. Et ne le laisse pas te voir prier.
v16|VOLVA|Le rivage des morts. Ici, l'eau est faite de ceux qui n'ont pas eu de tombe.
v17|VOLVA|L'eau porte ta foudre. Elle porte aussi leur faim.
e01|HEL|Mon oncle. Tu as mille morts de retard.
e02|HEL|Allume les trois bateaux. Qu'ils sachent où aller.
e03|HEL|Le serpent est mort en te tuant. Il n'a pas compris.
t06|THOR|Alors j'étais mort, moi aussi.
e04|HEL|Demande-toi qui t'a réveillé.
v18|VOLVA|Les racines. Il fait noir, ici, même pour les morts.
v19|VOLVA|Quatre runes. N'en lis aucune à voix haute.
r02|REGARD|N'en lis aucune à voix haute.
t07|THOR|Völva ?
r03|REGARD|Elle n'est jamais venue, Thor. C'est moi qui te parlais.
r04|REGARD|Depuis le temple. Depuis le marteau.
t08|THOR|J'ai lu les runes. Je sais ce que tu crains. Tu as peur d'être vu.
r05|REGARD|Le vide. C'est ici que je t'ai appris.
r06|REGARD|Je t'ai réveillé parce que je ne savais pas finir. Montre-moi encore.
t09|THOR|Tu imites. Tu ne comprends pas.
r07|REGARD|Alors je vais comprendre.
t10|THOR|Il frappait comme moi. Il n'avait pas mal comme moi.
o03|ODIN|Voilà d'où tout est sorti. Une étincelle, et un cri.
r08|REGARD|Avant l'étincelle, il y avait moi. Je regardais le rien. C'était calme.
r09|REGARD|Éteins-la avec moi.
t11|THOR|Non.
r10|REGARD|Je te vois.
t12|THOR|Alors regarde.
t13|THOR|Le dernier tonnerre.
o04|ODIN|Qu'est-ce qu'il reste, mon fils ?
t14|THOR|Moi. Et le bruit de la pluie."""
json.dump({a:{"qui":b,"texte":c} for a,b,c in (l.split("|") for l in L.split("\n"))},open("data/textes.json","w"),ensure_ascii=False,indent=1)
