class_name Donnees
## Toutes les valeurs du jeu : héros, Secs, progression, quêtes, chapitres.

const ALLIE := Color("35a7ff")
const ADVERSE := Color("ff4d5a")
const JOUEUR := Color("b8ff3c")
const SEVE := Color("ffc23a")

const SEUILS: Array[int] = [0, 8, 20, 36, 55]
const STADES: Array[String] = ["Graine", "Pousse", "Arbrisseau", "Arbre", "En fleur"]
const PORTAGE := 10
const ORDRE: Array[String] = ["braise", "pic", "mousse", "glouk", "motte", "noisette", "nacre", "hulotte", "luce", "aman", "suie", "tisse", "sylve", "orage", "brasero", "selene",
	"clapet", "zigzag", "musette", "melie", "bricole", "vesper", "nuance", "rocaille", "argus", "kabuto", "ignis", "abysse", "fenrir"]
const RARETES := {
	"commun": {"nom": "Commun", "couleur": "7fc4a0", "prix": 0, "doublon": 5},
	"rare": {"nom": "Rare", "couleur": "4fb0ff", "prix": 80, "doublon": 15},
	"epique": {"nom": "Épique", "couleur": "b87bff", "prix": 200, "doublon": 40},
	"legendaire": {"nom": "Légendaire", "couleur": "ffb21f", "prix": 450, "doublon": 120},
	"mythique": {"nom": "Mythique", "couleur": "ff3f7f", "prix": 900, "doublon": 260}}
const RANGS: Array[String] = ["commun", "rare", "epique", "legendaire", "mythique"]

## genre du tir : eventail, rafale, onde, balayage, cloche, plume, rayon, nuage,
## ricochet, jet, dagues, aiguille, traits, arc, souffle, lunes ; ceux de la 3.0 sont dans Bestiaire
const HEROS := {
	"braise": {"rarete": "commun", "nom": "Braise", "titre": "La renarde qui souffle le chaud", "role": "Assaut", "couleur": "ff8a2b",
		"pv": 4280, "vitesse": 4.45, "genre": "eventail", "n": 7, "ouverture": 0.62, "degats": 262, "portee": 5.6, "v": 15.0, "r": 0.2, "recharge": 1.55, "delai": 0.06,
		"super": "ruee", "super_nom": "Traînée", "super_portee": 6.8, "super_degats": 700, "super_cout": 4400,
		"tir_txt": "Un éventail de sept braises. De près, tout touche.", "super_txt": "Fonce tout droit et laisse le sol en feu.",
		"histoire": "Elle a gardé le dernier feu de l'hiver dans une courge. Depuis, elle refuse de prêter sa courge."},
	"pic": {"rarete": "commun", "nom": "Pic", "titre": "Le hérisson qui n'a rien demandé", "role": "Tireur", "couleur": "b98a5a",
		"pv": 3500, "vitesse": 4.2, "genre": "rafale", "n": 5, "ouverture": 0.05, "degats": 445, "portee": 9.2, "v": 19.0, "r": 0.17, "recharge": 1.7, "delai": 0.05, "cadence": 0.075,
		"super": "boule", "super_nom": "Roule-boule", "super_portee": 9.0, "super_degats": 620, "super_cout": 4300,
		"tir_txt": "Cinq épines à la file, loin et droit.", "super_txt": "Se met en boule et rebondit sur tout ce qui dépasse.",
		"histoire": "Il voulait dormir jusqu'au printemps. Le printemps n'est pas venu. Il est très fatigué et très fâché."},
	"mousse": {"rarete": "commun", "nom": "Mousse", "titre": "L'ours qu'on prend pour une colline", "role": "Colosse", "couleur": "7fae4b",
		"pv": 6300, "vitesse": 4.05, "genre": "onde", "n": 2, "ouverture": 0.7, "degats": 440, "portee": 3.5, "v": 15.0, "r": 0.5, "recharge": 1.05, "delai": 0.08, "cadence": 0.2,
		"super": "grondement", "super_nom": "Grondement", "super_portee": 4.6, "super_degats": 500, "super_cout": 4200,
		"tir_txt": "Deux coups de poing qui font trembler l'air devant lui.", "super_txt": "Un rugissement qui assomme autour et l'enveloppe d'écorce.",
		"histoire": "Il est resté assis si longtemps que la forêt lui a poussé dessus. Il n'ose plus se laver, il y a des locataires."},
	"glouk": {"rarete": "rare", "nom": "Glouk", "titre": "Le crapaud au seau", "role": "Lanceur", "couleur": "4fc56a",
		"pv": 3900, "vitesse": 4.2, "genre": "cloche", "n": 1, "ouverture": 0.0, "degats": 1380, "portee": 7.8, "v": 10.5, "r": 1.75, "recharge": 1.6, "delai": 0.06,
		"super": "bond", "super_nom": "Grand saut", "super_portee": 8.2, "super_degats": 900, "super_cout": 4000,
		"tir_txt": "Une grosse bulle par-dessus les murs. Elle éclate là où elle tombe.", "super_txt": "Saute, écrase et ralentit tout le monde.",
		"histoire": "Sa mare a séché. Il a sauvé l'essentiel : un seau. L'eau, il l'a oubliée."},
	"motte": {"rarete": "rare", "nom": "Motte", "titre": "La taupe qui prend des raccourcis", "role": "Assassin", "couleur": "8f7bd6",
		"pv": 4900, "vitesse": 4.6, "genre": "balayage", "n": 1, "ouverture": 2.3, "degats": 1030, "portee": 2.7, "v": 0.0, "r": 0.4, "recharge": 1.0, "delai": 0.1,
		"super": "tunnel", "super_nom": "Tunnel", "super_portee": 2.8, "super_degats": 900, "super_cout": 4200,
		"tir_txt": "Un grand coup de griffes, large et brutal, au contact.", "super_txt": "Disparaît sous terre et ressort où ça dérange.",
		"histoire": "Elle a creusé jusqu'aux racines du monde et dit qu'il y a quelqu'un en bas. Personne ne l'écoute, elle est myope."},
	"noisette": {"rarete": "rare", "nom": "Noisette", "titre": "L'artificière qui compte jusqu'à deux", "role": "Artificier", "couleur": "d9793a",
		"pv": 3880, "vitesse": 4.35, "genre": "ricochet", "n": 2, "ouverture": 0.05, "degats": 820, "portee": 8.6, "v": 14.0, "r": 0.24, "recharge": 1.5, "delai": 0.07, "cadence": 0.16, "rebonds": 2,
		"super": "averse", "super_nom": "Averse", "super_portee": 8.0, "super_degats": 470, "super_cout": 4300,
		"tir_txt": "Deux noisettes à mèche qui ricochent sur les murs. Les angles sont ses amis.", "super_txt": "Vide sa sacoche vers le ciel. Huit noisettes retombent sur la zone.",
		"histoire": "Elle avait des réserves pour trois hivers. Elle a trouvé comment les faire sauter. Il lui reste deux hivers."},
	"nacre": {"rarete": "rare", "nom": "Nacre", "titre": "La loutre qui a perdu la mer", "role": "Tireur", "couleur": "4fd0d8",
		"pv": 3800, "vitesse": 4.4, "genre": "jet", "n": 6, "ouverture": 0.035, "degats": 295, "portee": 7.4, "v": 17.0, "r": 0.2, "recharge": 1.45, "delai": 0.05, "cadence": 0.05,
		"super": "deferlante", "super_nom": "Déferlante", "super_portee": 10.0, "super_degats": 780, "super_cout": 4200,
		"tir_txt": "Six jets d'eau serrés qui bousculent un peu à chaque coup.", "super_txt": "Une vague qui traverse tout, emporte les adversaires et éteint les feux.",
		"histoire": "La mer s'est retirée pendant sa sieste. Elle garde la dernière vague dans sa conque, et sa planche, au cas où."},
	"hulotte": {"rarete": "epique", "nom": "Hulotte", "titre": "La chouette qui avait raison", "role": "Précision", "couleur": "c9b8ff",
		"pv": 3200, "vitesse": 4.15, "genre": "plume", "n": 1, "ouverture": 0.0, "degats": 1020, "portee": 10.8, "v": 24.0, "r": 0.2, "recharge": 1.75, "delai": 0.08, "bonus_loin": 1.15,
		"super": "bourrasque", "super_nom": "Bourrasque", "super_portee": 9.5, "super_degats": 450, "super_cout": 4300,
		"tir_txt": "Une plume rapide. Plus la cible est loin, plus elle fait mal.", "super_txt": "Un mur de vent qui repousse et fait lâcher la sève.",
		"histoire": "Elle avait prédit la sécheresse il y a cent ans. Elle est ravie. Enfin, triste. Mais ravie."},
	"luce": {"rarete": "epique", "nom": "Luce", "titre": "La luciole de garde", "role": "Soutien", "couleur": "ffe066",
		"pv": 3600, "vitesse": 4.4, "genre": "rayon", "n": 1, "ouverture": 0.0, "degats": 870, "soin": 520, "portee": 7.8, "v": 17.0, "r": 0.32, "recharge": 1.25, "delai": 0.06,
		"super": "halo", "super_nom": "Halo", "super_portee": 3.8, "super_degats": 0, "super_cout": 3900,
		"tir_txt": "Un éclat qui blesse les adversaires et soigne les amis qu'il traverse.", "super_txt": "Un dôme de lumière qui soigne pendant quatre secondes.",
		"histoire": "Les autres lucioles sont parties chercher la lumière. Elle est restée, au cas où la lumière reviendrait."},
	"aman": {"rarete": "epique", "nom": "Aman", "titre": "Le sage qu'il ne faut pas lécher", "role": "Contrôle", "couleur": "ff5d6c",
		"pv": 4000, "vitesse": 4.1, "genre": "nuage", "n": 1, "ouverture": 0.0, "degats": 560, "portee": 7.2, "v": 12.0, "r": 1.75, "recharge": 1.7, "delai": 0.07,
		"super": "rejeton", "super_nom": "Rejeton", "super_portee": 5.0, "super_degats": 420, "super_cout": 4300,
		"tir_txt": "Un nuage de spores qui reste sur place et ronge.", "super_txt": "Plante un petit champignon très mal élevé qui tire tout seul.",
		"histoire": "Il parle aux racines. Elles répondent, mais très lentement. Leur dernière conversation dure depuis onze ans."},
	"suie": {"rarete": "epique", "nom": "Suie", "titre": "La corneille qui emprunte", "role": "Assassin", "couleur": "7c86a8",
		"pv": 3300, "vitesse": 4.65, "genre": "dagues", "n": 3, "ouverture": 0.2, "degats": 430, "portee": 6.4, "v": 20.0, "r": 0.17, "recharge": 1.35, "delai": 0.05, "dos": 0.35,
		"super": "ombre", "super_nom": "Ombre", "super_portee": 6.4, "super_degats": 0, "super_cout": 4000,
		"tir_txt": "Trois dagues-plumes. Dans le dos, elles font un tiers de dégâts en plus.", "super_txt": "Disparaît quatre secondes. Le coup suivant fait double et vole la sève.",
		"histoire": "Elle ne vole pas, elle met à l'abri. Personne ne sait où est l'abri. Elle non plus, depuis mardi."},
	"tisse": {"rarete": "epique", "nom": "Tisse", "titre": "La couturière à quatre bras de trop", "role": "Contrôle", "couleur": "d9669a",
		"pv": 3600, "vitesse": 4.15, "genre": "aiguille", "n": 1, "ouverture": 0.0, "degats": 1090, "portee": 8.8, "v": 20.0, "r": 0.22, "recharge": 1.55, "delai": 0.07, "ralentit": 0.68,
		"super": "cocon", "super_nom": "Cocon", "super_portee": 8.8, "super_degats": 600, "super_cout": 4200,
		"tir_txt": "Une longue aiguille qui coud les pieds au sol. La cible marche au ralenti.", "super_txt": "Attrape le premier touché, l'emballe et le ramène devant elle.",
		"histoire": "Elle recoud les feuilles mortes sur les branches. Ça ne marche pas, mais de loin, on y croit."},
	"sylve": {"rarete": "legendaire", "nom": "Sylve", "titre": "Le cerf dont la forêt se souvient", "role": "Gardien", "couleur": "8fe86a",
		"pv": 4200, "vitesse": 4.3, "genre": "traits", "n": 3, "ouverture": 0.34, "degats": 350, "portee": 8.6, "v": 14.0, "r": 0.24, "recharge": 1.5, "delai": 0.06, "guide": 2.6,
		"super": "racines", "super_nom": "Racines", "super_portee": 9.0, "super_degats": 760, "super_cout": 4400,
		"tir_txt": "Trois traits de lumière qui courbent leur route vers la cible.", "super_txt": "Une ligne de racines jaillit du sol et cloue les adversaires sur place.",
		"histoire": "Ses bois bourgeonnent encore. On dit que quand la dernière feuille tombera, il redeviendra une clairière."},
	"orage": {"rarete": "legendaire", "nom": "Orage", "titre": "La lynx qui arrive avant le bruit", "role": "Assassin", "couleur": "6f8cff",
		"pv": 3320, "vitesse": 4.55, "genre": "arc", "n": 1, "ouverture": 0.42, "degats": 700, "portee": 6.6, "v": 60.0, "r": 0.3, "recharge": 1.35, "delai": 0.07,
		"super": "foudre", "super_nom": "Coup de foudre", "super_portee": 8.5, "super_degats": 1100, "super_cout": 4400,
		"tir_txt": "Un éclair instantané qui saute sur deux voisins.", "super_txt": "Disparaît dans un éclair et frappe là où elle réapparaît.",
		"histoire": "Les nuages l'ont élevée. Ils n'ont pas plu depuis un an, et elle a très envie d'en parler à quelqu'un."},
	"brasero": {"rarete": "legendaire", "nom": "Brasero", "titre": "Le dragon de poche", "role": "Colosse", "couleur": "ff5a2a",
		"pv": 4900, "vitesse": 4.1, "genre": "souffle", "n": 5, "ouverture": 0.4, "degats": 204, "portee": 4.7, "v": 14.0, "r": 0.4, "recharge": 1.3, "delai": 0.06, "cadence": 0.09, "brulure": 225,
		"super": "meteore", "super_nom": "Météore", "super_portee": 9.0, "super_degats": 1150, "super_cout": 4500,
		"tir_txt": "Un souffle de feu tenu. Ceux qui en sortent brûlent encore un peu.", "super_txt": "S'envole et s'écrase en laissant un cratère de flammes.",
		"histoire": "Il devait garder le feu sous la montagne. Il s'est endormi dessus. Il jure que c'était le contraire."},
	"selene": {"rarete": "legendaire", "nom": "Séléné", "titre": "La reine qui dort le jour", "role": "Soutien", "couleur": "b9f0d0",
		"pv": 3900, "vitesse": 4.25, "genre": "lunes", "n": 2, "ouverture": 0.3, "degats": 355, "portee": 7.4, "v": 13.0, "r": 0.36, "recharge": 1.45, "delai": 0.07,
		"super": "eclipse", "super_nom": "Éclipse", "super_portee": 6.5, "super_degats": 170, "super_cout": 4300,
		"tir_txt": "Deux lunes partent, traversent et reviennent. Elles touchent à l'aller et au retour.", "super_txt": "Un dôme de nuit : dedans, l'ennemi et ses tirs avancent au ralenti.",
		"histoire": "La lune lui a prêté un croissant. Elle comptait le rendre. Puis elle a vu comme il lui allait."},
	"clapet": {"rarete": "rare", "nom": "Clapet", "titre": "Le castor qui a un devis pour tout", "role": "Bâtisseur", "couleur": "c88a4a",
		"pv": 4500, "vitesse": 4.15, "genre": "scie", "n": 1, "ouverture": 0.0, "degats": 570, "portee": 6.6, "v": 15.0, "r": 0.42, "recharge": 1.6, "delai": 0.08,
		"super": "barrage", "super_nom": "Barrage", "super_portee": 6.0, "super_degats": 520, "super_cout": 3900,
		"tir_txt": "Une lame qui file, mord sur place, puis rentre à la maison en repassant par tout le monde.", "super_txt": "Un mur de rondins sort de terre. Les tiens passent, les autres frappent à la porte.",
		"histoire": "On lui avait commandé un barrage. Il a livré trois ponts, une cabane et une facture. La rivière est partie sans payer."},
	"zigzag": {"rarete": "rare", "nom": "Zigzag", "titre": "Le lièvre qui livre avant la commande", "role": "Assassin", "couleur": "ffb24a",
		"pv": 4900, "vitesse": 4.75, "genre": "ruade", "n": 1, "ouverture": 0.8, "degats": 850, "portee": 2.9, "v": 0.0, "r": 0.4, "recharge": 0.95, "delai": 0.1,
		"super": "express", "super_nom": "Express", "super_portee": 8.5, "super_degats": 540, "super_cout": 4000,
		"tir_txt": "Un bond, un coup de pieds, et déjà le suivant. Chaque coup le fait avancer.", "super_txt": "Trois livraisons coup sur coup, chacune chez l'adversaire le plus proche.",
		"histoire": "Il a perdu une course contre une tortue. Depuis, il court. La tortue, elle, a pris sa retraite."},
	"musette": {"rarete": "rare", "nom": "Musette", "titre": "Le blaireau qui connaît la chanson", "role": "Soutien", "couleur": "e0705a",
		"pv": 4400, "vitesse": 4.2, "genre": "note", "n": 1, "ouverture": 0.0, "degats": 820, "portee": 7.2, "v": 10.5, "r": 0.4, "recharge": 1.45, "delai": 0.08,
		"super": "bal", "super_nom": "Grand bal", "super_portee": 4.2, "super_degats": 420, "super_cout": 4100,
		"tir_txt": "Une vague de musique qui grossit et traverse. Elle soigne et presse les amis au passage.", "super_txt": "Autour de lui, les amis accélèrent et cognent. Les autres dansent, qu'ils aiment ou non.",
		"histoire": "Il joue le même air depuis la dernière fête du village. Il attend que quelqu'un revienne au refrain."},
	"melie": {"rarete": "epique", "nom": "Mélie", "titre": "L'abeille qui a claqué la porte de la ruche", "role": "Contrôle", "couleur": "ffc93a",
		"pv": 3700, "vitesse": 4.3, "genre": "essaim", "n": 3, "ouverture": 0.45, "degats": 350, "portee": 7.6, "v": 8.6, "r": 0.27, "recharge": 1.55, "delai": 0.07, "cadence": 0.07,
		"super": "ruche", "super_nom": "Ruche", "super_portee": 7.5, "super_degats": 480, "super_cout": 4200,
		"tir_txt": "Trois abeilles qui cherchent leur cible toutes seules. Elles sont très susceptibles.", "super_txt": "Une ruche qui s'écrase dans une flaque de miel. On y colle, et les locataires sortent.",
		"histoire": "Quarante mille sœurs, une seule salle de bain. Elle a fondé sa propre entreprise."},
	"bricole": {"rarete": "epique", "nom": "Bricole", "titre": "Le raton qui répare ce qui marche", "role": "Artificier", "couleur": "7fb0c8",
		"pv": 3800, "vitesse": 4.25, "genre": "rivet", "n": 1, "ouverture": 0.0, "degats": 340, "boum": 800, "portee": 8.4, "v": 18.0, "r": 0.22, "recharge": 1.55, "delai": 0.08,
		"super": "aimant", "super_nom": "Aimant", "super_portee": 7.5, "super_degats": 70, "super_cout": 4300,
		"tir_txt": "Un boulon qui se plante où il touche. Une demi-seconde plus tard, il explose.", "super_txt": "Un aimant énorme qui ramène tout au centre, les gens comme la sève. Puis il saute.",
		"histoire": "Tout ce qu'il répare fonctionne, mais jamais pour ce que c'était. Son grille-pain a gagné une course."},
	"vesper": {"rarete": "epique", "nom": "Vesper", "titre": "Le comte qui n'aime que le jus de cerise", "role": "Assassin", "couleur": "a85fd0",
		"pv": 3700, "vitesse": 4.5, "genre": "cri", "n": 1, "ouverture": 0.42, "degats": 730, "boit": 0.3, "portee": 5.4, "v": 60.0, "r": 0.4, "recharge": 1.3, "delai": 0.08,
		"super": "nuee", "super_nom": "Nuée", "super_portee": 8.0, "super_degats": 300, "super_cout": 4200,
		"tir_txt": "Un cri en éventail qui traverse tout le monde et lui rend une partie de la vie prise.", "super_txt": "Il se change en vol de chauves-souris, passe les murs et boit au passage. Tu le diriges.",
		"histoire": "Il a peur du noir. C'est gênant, pour un comte de la nuit. Il dit qu'il garde la lampe allumée pour lire."},
	"nuance": {"rarete": "epique", "nom": "Nuance", "titre": "La peintre qui signe à ta place", "role": "Contrôle", "couleur": "4fd6a0",
		"pv": 3900, "vitesse": 4.3, "genre": "langue", "n": 1, "ouverture": 0.0, "degats": 1020, "portee": 7.6, "v": 60.0, "r": 0.32, "recharge": 1.4, "delai": 0.08,
		"super": "copie", "super_nom": "Copie", "super_portee": 7.5, "super_degats": 0, "super_cout": 4100,
		"tir_txt": "Un coup de langue, droit et très long. Celui qui le prend se rapproche un peu.", "super_txt": "Elle regarde l'adversaire le plus proche, et fait son super. En mieux, dit-elle.",
		"histoire": "Elle a peint son autoportrait quarante fois. Aucun ne se ressemble. Tous sont ressemblants."},
	"rocaille": {"rarete": "legendaire", "nom": "Rocaille", "titre": "La tortue qui porte son jardin", "role": "Gardien", "couleur": "8fb06a",
		"pv": 5600, "vitesse": 3.85, "genre": "galet", "n": 1, "ouverture": 0.0, "degats": 980, "portee": 7.4, "v": 13.0, "r": 0.62, "recharge": 1.7, "delai": 0.12,
		"super": "toupie", "super_nom": "Toupie", "super_portee": 1.35, "super_degats": 470, "super_cout": 4500,
		"tir_txt": "Un rocher qui roule, passe sur tout le monde et ralentit en chemin.", "super_txt": "Elle rentre dans sa carapace et tourne. Les tirs droits repartent chez ceux qui les ont envoyés.",
		"histoire": "Le bonsaï a trois cents ans. La cascade, on ne sait pas. Elle s'est assise une fois, une auberge a ouvert."},
	"argus": {"rarete": "legendaire", "nom": "Argus", "titre": "Le paon aux cent regards", "role": "Précision", "couleur": "2fc0b0",
		"pv": 3700, "vitesse": 4.2, "genre": "eventoeil", "n": 5, "ouverture": 0.9, "degats": 350, "portee": 9.0, "v": 17.0, "r": 0.26, "recharge": 1.6, "delai": 0.08,
		"super": "roue", "super_nom": "La Roue", "super_portee": 9.0, "super_degats": 520, "super_cout": 4500,
		"tir_txt": "Cinq plumes s'ouvrent, puis se rejoignent là où tu vises. Bien placées, elles touchent ensemble.", "super_txt": "La traîne s'ouvre. Ceux qui la regardent sont éblouis, et chaque œil tire un rayon.",
		"histoire": "Il voit tout, partout, tout le temps. Il aimerait bien, une fois, une surprise."},
	"kabuto": {"rarete": "legendaire", "nom": "Kabuto", "titre": "Le scarabée qui ne dégaine qu'une fois", "role": "Assassin", "couleur": "d0413a",
		"pv": 4300, "vitesse": 4.4, "genre": "iai", "n": 1, "ouverture": 0.0, "degats": 760, "pointe": 0.55, "portee": 5.3, "v": 60.0, "r": 0.34, "recharge": 1.3, "delai": 0.1,
		"super": "coupes", "super_nom": "Mille coupes", "super_portee": 8.0, "super_degats": 1300, "super_cout": 4500,
		"tir_txt": "Une coupe en ligne, si vite qu'on ne voit que le trait. Le bout de la lame fait le plus mal.", "super_txt": "Il traverse tout le monde et rengaine. Au claquement, les coupes tombent.",
		"histoire": "Vingt ans d'entraînement pour couper une feuille en deux. La feuille lui en veut encore."},
	"ignis": {"rarete": "mythique", "nom": "Ignis", "titre": "Le phénix qui en est à sa neuvième", "role": "Assaut", "couleur": "ff6a1f",
		"pv": 3900, "vitesse": 4.4, "genre": "remiges", "n": 5, "ouverture": 0.4, "degats": 280, "brulure": 200, "portee": 7.6, "v": 17.0, "r": 0.22, "recharge": 1.5, "delai": 0.08,
		"super": "renaissance", "super_nom": "Renaissance", "super_portee": 11.0, "super_degats": 960, "super_cout": 4500,
		"tir_txt": "Cinq plumes de feu en éventail serré. Elles brûlent encore après, et le sol aussi.", "super_txt": "Un oiseau de feu traverse l'arène, murs compris, et laisse une allée de flammes.",
		"passif": "Cendres", "passif_txt": "Mis KO, il laisse un œuf. Si personne ne le casse en deux secondes et demie, il revient.",
		"histoire": "Il est mort huit fois. La première, c'était héroïque. Les sept autres, il cuisinait."},
	"abysse": {"rarete": "mythique", "nom": "Abysse", "titre": "L'amiral du fond qui n'a pas de fond", "role": "Contrôle", "couleur": "3a7fe0",
		"pv": 4100, "vitesse": 4.1, "genre": "tentacule", "n": 3, "ouverture": 0.0, "degats": 490, "portee": 6.6, "v": 24.0, "r": 0.88, "recharge": 1.55, "delai": 0.1, "cadence": 0.085,
		"super": "maelstrom", "super_nom": "Maelström", "super_portee": 7.5, "super_degats": 150, "super_cout": 5000,
		"tir_txt": "Trois tentacules percent le sol l'un après l'autre et soulèvent ce qu'ils trouvent. Les murs ne les gênent pas.", "super_txt": "Un tourbillon avale tout pendant trois secondes, puis recrache le reste.",
		"passif": "Pied marin", "passif_txt": "Ralentissements et racines le lâchent en une demi-seconde.",
		"histoire": "Son navire a coulé, l'équipage a nagé. Lui, il a marché. Le voyage a pris cent ans, il en parle encore."},
	"fenrir": {"rarete": "mythique", "nom": "Fenrir", "titre": "Le loup qui a mangé sa laisse", "role": "Colosse", "couleur": "8a7bff",
		"pv": 6300, "vitesse": 4.65, "genre": "croc", "n": 1, "ouverture": 0.85, "degats": 870, "portee": 2.9, "v": 0.0, "r": 0.4, "recharge": 0.95, "delai": 0.1,
		"super": "lune", "super_nom": "Lune rouge", "super_portee": 6.0, "super_degats": 420, "super_cout": 4600,
		"tir_txt": "Deux morsures, puis une grande faux de givre qui ralentit. Garde le rythme pour l'avoir.", "super_txt": "Six secondes sous sa vraie forme : plus grand, plus vite, et chaque coup le soigne.",
		"passif": "Troisième croc", "passif_txt": "Le troisième coup d'affilée porte loin, frappe fort et gèle les jambes.",
		"histoire": "On l'avait enchaîné pour la fin du monde. Le monde a fini sans prévenir. Il a trouvé ça malpoli."},
}

const SECS := {
	"sec_rampant": {"nom": "Rampant", "pv": 1500, "vitesse": 3.3, "degats": 380, "portee": 1.5, "cadence": 1.0, "delai": 0.21, "rayon": 0.5, "gouttes": 1, "points": 1},
	"sec_cracheur": {"nom": "Cracheur", "pv": 1700, "vitesse": 2.6, "degats": 420, "portee": 7.0, "cadence": 1.9, "delai": 0.16, "rayon": 0.5, "gouttes": 1, "points": 2},
	"sec_colosse": {"nom": "Colosse", "pv": 6500, "vitesse": 2.0, "degats": 950, "portee": 2.3, "cadence": 1.9, "delai": 0.43, "rayon": 0.9, "gouttes": 3, "points": 5},
	"grand_sec": {"nom": "Grand Sec", "pv": 30000, "vitesse": 1.8, "degats": 1300, "portee": 4.2, "cadence": 2.6, "delai": 0.43, "rayon": 1.6, "gouttes": 10, "points": 25},
}

const HABILLAGES := {
	"braise": ["Rousse", "Renarde polaire", "Cendre"], "pic": ["Ronchon", "Cactus", "Hérisson des neiges"],
	"mousse": ["Forestier", "Ours des neiges", "Mousse d'automne"], "glouk": ["Mare", "Dendrobate", "Mare bleue"],
	"motte": ["Mineuse", "Rose des sables", "Charbon"], "hulotte": ["Grand bois", "Harfang", "Crépuscule"],
	"luce": ["Lanterne", "Coccinelle", "Nuit bleue"], "aman": ["Amanite", "Lactaire bleu", "Bolet"],
	"noisette": ["Casse-noisette", "Postière des neiges", "Nuit de fête"], "nacre": ["Grand large", "Abysses", "Lagon corail"],
	"suie": ["Voleuse de minuit", "Pie voleuse", "Perruche des tropiques"], "tisse": ["Haute couture", "Rosée du matin", "Veuve noire"],
	"sylve": ["Cœur de forêt", "Brocart d'automne", "Nuit des lucioles"], "orage": ["Reine des tempêtes", "Foudre rouge", "Ciel d'aurore"],
	"brasero": ["Forge", "Feu follet", "Porcelaine d'or"], "selene": ["Lune verte", "Lune de sang", "Érable rose"],
	"clapet": ["Charpentier", "Banquise", "Pantin de bois"], "zigzag": ["Facteur du matin", "Grand Prix", "Lièvre de lune"], "musette": ["Bal musette", "Jour des morts", "Boule à facettes"],
	"melie": ["Miel", "Bourdon des braises", "Lavande"], "bricole": ["Atelier", "Rouille", "Néon"], "vesper": ["Comte de minuit", "Dormeur des feuilles", "Vitrail"],
	"nuance": ["Atelier", "Estampe", "Néo-pop"], "rocaille": ["Jardin de mousse", "Cerisier zen", "Récif"], "argus": ["Paon d'azur", "Paon de givre", "Cabaret"],
	"kabuto": ["Laque de jais", "Porcelaine", "Scarabée bijou"], "ignis": ["Phénix solaire", "Cendre bleue", "Aube de jade"], "abysse": ["Amiral", "Naufrageur blanc", "Corsaire doré"],
	"fenrir": ["Chaîne brisée", "Aurore blanche", "Couronne d'ambre"]}
const PRIX_HABILLAGE := [0, 250, 600]
const PRIX_NIVEAU := [0, 0, 30, 60, 100, 160, 240, 340, 460, 600]
const NIVEAU_MAX := 9

const ARENES := {
	"clairiere": {"nom": "La Clairière", "sous": "Un matin d'été"},
	"automne": {"nom": "Le Bois Roux", "sous": "Fin d'après-midi"},
	"marais": {"nom": "Le Marais", "sous": "Là où ça brille"},
	"givre": {"nom": "Le Névé", "sous": "Première neige"},
	"verger": {"nom": "Le Verger", "sous": "Pluie de pétales"},
	"ruines": {"nom": "Les Ruines", "sous": "Un temple oublié"},
	"canyon": {"nom": "Le Canyon", "sous": "Terre d'ocre"},
	"cendres": {"nom": "Les Cendres", "sous": "Ce qui repousse"},
	"lagon": {"nom": "Le Lagon", "sous": "Marée basse"},
	"chene": {"nom": "Le Vieux Chêne", "sous": "Nuit blanche"}}
const ROTATION: Array[String] = ["clairiere", "verger", "automne", "lagon", "marais", "canyon", "givre", "ruines", "cendres"]

## Les modes. debut : mot du départ. cols : ce que montre le tableau de fin.
const MODES := {
	"floraison": {"nom": "Floraison", "icone": "arbre", "couleur": "3a9f5a", "contre": "3 contre 3", "duree": 180.0, "debut": "Ça pousse !",
		"txt": "Ramasse la sève au centre et verse-la au pied de ton arbre. Premier arbre en fleur : gagné."},
	"noix": {"nom": "La Noix d'or", "icone": "noix", "couleur": "d98a1f", "contre": "3 contre 3", "duree": 150.0, "debut": "À la noix !",
		"txt": "Attrape la noix, passe-la, lance-la dans l'arbre d'en face. Trois buts et c'est plié."},
	"escargot": {"nom": "L'Escargot", "icone": "escargot", "couleur": "8a6bd0", "contre": "3 contre 3", "duree": 150.0, "debut": "En avant, doucement !",
		"txt": "Un escargot géant a faim. Reste près de lui pour le guider jusqu'à l'arbre d'en face."},
	"cercle": {"nom": "Le Cercle de lune", "icone": "cercle", "couleur": "3f7fd0", "contre": "3 contre 3", "duree": 210.0, "debut": "Tiens le cercle !",
		"txt": "Occupe le cercle de lumière avec ton équipe. Il change de place, garde l'œil ouvert."},
	"couronnes": {"nom": "Les Couronnes", "icone": "couronne", "couleur": "d0506a", "contre": "3 contre 3", "duree": 120.0, "debut": "Bas les couronnes !",
		"txt": "Un KO fait tomber des couronnes. Ramasse celles d'en face : l'équipe qui en prend le plus gagne."},
	"brume": {"nom": "La Brume", "icone": "brume", "couleur": "4a6f8a", "contre": "Six, chacun pour soi", "duree": 150.0, "debut": "Reste debout !",
		"txt": "Une seule vie et la brume qui se referme. Casse les cosses pour devenir plus fort."},
	"nuit": {"nom": "Nuit blanche", "icone": "lune", "couleur": "4a56c9", "contre": "3 contre la nuit", "duree": 0.0, "debut": "Tiens bon !",
		"txt": "Les Secs veulent boire le vieux chêne. Tiens le plus de vagues possible."}}
const ORDRE_MODES: Array[String] = ["floraison", "noix", "escargot", "cercle", "couronnes", "brume", "nuit"]

## Chemin des saisons : paliers en pétales totaux
const NOUVEAUX := ["clapet", "zigzag", "musette", "melie", "bricole", "vesper", "nuance", "rocaille", "argus", "kabuto", "ignis", "abysse", "fenrir"]
const CHEMIN: Array = [
	[10, "graines", 60], [25, "heros", "glouk"], [45, "graines", 80], [70, "habillage", "pic:1"], [100, "heros", "motte"],
	[135, "graines", 120], [175, "habillage", "braise:1"], [220, "heros", "hulotte"], [270, "graines", 160], [300, "heros", "clapet"], [330, "habillage", "mousse:1"],
	[400, "heros", "luce"], [480, "graines", 220], [520, "heros", "zigzag"], [560, "habillage", "glouk:1"], [650, "heros", "aman"], [750, "graines", 280],
	[860, "habillage", "motte:1"], [920, "heros", "musette"], [980, "graines", 340], [1100, "habillage", "hulotte:1"], [1250, "graines", 420], [1400, "habillage", "luce:1"],
	[1600, "graines", 500], [1700, "heros", "melie"], [1800, "habillage", "aman:1"], [2050, "graines", 700], [2200, "heros", "bricole"], [2350, "habillage", "braise:2"], [2700, "graines", 1000],
	[3200, "habillage", "aman:2"], [3600, "heros", "noisette"], [4000, "cosse", 2], [4500, "heros", "nacre"], [5000, "ambre", 80], [5300, "heros", "vesper"], [5600, "heros", "suie"], [6200, "cosse", 2], [6500, "heros", "nuance"],
	[6900, "heros", "tisse"], [7700, "ambre", 150], [8600, "cosse", 2], [9600, "heros", "sylve"], [10800, "heros", "rocaille"], [12000, "cosse", 2], [14000, "heros", "fenrir"]]

const QUETES := [
	{"id": "depot", "txt": "Verse %d gouttes à ton arbre", "n": [25, 40], "gain": 60},
	{"id": "ko", "txt": "Mets %d adversaires KO", "n": [8, 14], "gain": 60},
	{"id": "victoire", "txt": "Gagne %d parties de Floraison", "n": [2, 3], "gain": 80},
	{"id": "super", "txt": "Déclenche %d supers", "n": [6, 10], "gain": 50},
	{"id": "vol", "txt": "Vole %d gouttes à l'arbre adverse", "n": [3, 6], "gain": 70},
	{"id": "vague", "txt": "Tiens %d vagues en Nuit blanche", "n": [4, 7], "gain": 70},
	{"id": "soin", "txt": "Fais grandir ton arbre de %d stades", "n": [5, 8], "gain": 60},
	{"id": "cosse", "txt": "Casse %d cosses", "n": [8, 15], "gain": 50},
	{"id": "gagne", "txt": "Gagne %d parties, tous modes", "n": [2, 4], "gain": 80},
	{"id": "modes", "txt": "Joue %d modes différents", "n": [2, 3], "gain": 70},
	{"id": "fruit", "txt": "Mange %d fruits", "n": [5, 9], "gain": 50},
	{"id": "but", "txt": "Marque %d fois à la Noix d'or", "n": [1, 3], "gain": 70},
	{"id": "couronne", "txt": "Prends %d couronnes", "n": [8, 14], "gain": 70},
	{"id": "emote", "txt": "Envoie %d bulles aux autres", "n": [4, 8], "gain": 40}]

## Héros qui rejoignent l'équipe en fin de chapitre
const RALLIEMENTS := {1: "glouk", 3: "motte", 4: "hulotte", 6: "luce", 7: "aman"}

const NOMS_BOTS: Array[String] = ["Fougère", "Tilleul", "Ronce", "Lierre", "Bruyère", "Sureau", "Aubépine", "Chardon", "Osier", "Genêt", "Houx", "Myrtille", "Prunelle", "Sauge", "Cresson", "Pissenlit", "Orme", "Bouleau", "Noisette", "Ortie", "Mélisse", "Charme", "Cornouille", "Trèfle", "Nielle", "Bardane"]

const ASTUCES: Array[String] = [
	"Un arbre adverse frappé rend ses gouttes. Le vol compte double : tu gagnes, l'autre perd.",
	"À partir de cinq gouttes tu brilles trop pour te cacher dans les hautes herbes.",
	"Un appui bref sur le bouton de tir vise tout seul. Maintiens pour viser toi-même.",
	"Ton arbre soigne dès qu'il devient une pousse. Reviens respirer.",
	"Dans la dernière minute la source déborde. Garde des munitions pour ce moment.",
	"Un stade atteint ne se perd jamais, même si on te vole.",
	"Les cosses rouges se cassent au tir : deux gouttes, sans passer par le centre.",
	"Livrer deux gouttes vaut mieux qu'en perdre dix.",
	"Les tirs en cloche passent au-dessus des murs. Le reste, non.",
	"Saute sur un champignon pour passer le mur. Regarde d'abord qui t'attend derrière.",
	"Un terrier a deux bouts. Les autres le savent aussi.",
	"Tant que tu portes la noix, tu ne tires pas. Le bouton de tir la lance.",
	"L'escargot n'avance que pour l'équipe la plus nombreuse à côté de lui.",
	"Une grosse tête couronnée se voit de loin. La tienne aussi.",
	"Dans la Brume, une cosse cassée vaut mieux qu'un duel perdu.",
	"Les noisettes ricochent. Tire dans les angles, tu verras.",
	"La Déferlante de Nacre éteint les flammes.",
	"Quand un habitué t'envoie un bonjour, tu peux lui répondre avec la bulle."]

## Aventure. avant/apres : [qui, réplique]. regle : modifie le combat.
const CHAPITRES: Array = [
	{"titre": "La source toussote", "arene": "clairiere", "mode": "floraison", "allies": ["mousse", "pic"], "adverses": ["glouk", "motte", "pic"], "regle": {"objectif": 25, "duree": 150.0, "difficulte": 0.1},
		"avant": [["braise", "Elle a toussé. La source. Une toux sèche."], ["pic", "Une source sèche, ça s'appelle un trou."], ["mousse", "Il en reste assez pour un arbre. Un seul."], ["braise", "Alors ce sera le nôtre. Désolée pour ceux d'en face."]],
		"apres": [["mousse", "Il pousse. Regardez, il pousse."], ["glouk", "Hé ! Et nous, on boit quoi ?"], ["braise", "... On verra ça plus tard."]]},
	{"titre": "Le seau de la discorde", "arene": "clairiere", "mode": "floraison", "allies": ["mousse", "pic"], "adverses": ["glouk", "glouk", "motte"], "regle": {"objectif": 35, "duree": 165.0, "difficulte": 0.2},
		"avant": [["glouk", "Vous avez volé notre eau !"], ["pic", "On n'a rien volé. On est arrivés avant."], ["glouk", "C'est exactement ce que dit un voleur bien organisé."], ["glouk", "Rends-moi mon seau, au moins."], ["mousse", "Il est sur ta tête."]],
		"apres": [["glouk", "D'accord. Vous n'avez pas volé l'eau."], ["glouk", "Mais alors, qui ?"]]},
	{"titre": "Quelque chose gratte", "arene": "chene", "mode": "nuit", "allies": ["mousse", "glouk"], "regle": {"vagues": 3, "difficulte": 0.35},
		"avant": [["mousse", "Le vieux chêne tremble. Il n'y a pas de vent."], ["glouk", "Il y a du bois mort qui marche, par contre."], ["pic", "Quoi ?"], ["glouk", "Du bois mort. Qui marche. Vers nous."]],
		"apres": [["braise", "Ils ne voulaient pas nous manger. Ils voulaient l'arbre."], ["mousse", "Ils avaient soif."]]},
	{"titre": "La myope a tout vu", "arene": "automne", "mode": "floraison", "allies": ["glouk", "mousse"], "adverses": ["motte", "pic", "motte"], "regle": {"objectif": 45, "duree": 180.0, "difficulte": 0.3},
		"avant": [["motte", "Stop. Vous plantez au mauvais endroit."], ["braise", "Et toi tu parles à un buisson."], ["motte", "Je sais. Il écoute mieux que toi."], ["motte", "Il y a quelqu'un sous les racines. Quelqu'un qui boit tout."]],
		"apres": [["motte", "Bon. Vous tapez fort. Je viens avec vous."], ["pic", "On ne t'a pas invitée."], ["motte", "J'ai déjà creusé dans ton sac."]]},
	{"titre": "Avance d'une tête", "arene": "automne", "mode": "floraison", "allies": ["motte", "pic"], "adverses": ["hulotte", "hulotte", "mousse"], "regle": {"objectif": 45, "duree": 180.0, "avance": [0, 8], "difficulte": 0.18},
		"avant": [["hulotte", "Vous êtes en retard de cent ans et de huit gouttes."], ["braise", "On rattrape vite."], ["hulotte", "C'est ce qu'ont dit les dinosaures."]],
		"apres": [["hulotte", "Statistiquement, je ne pouvais pas perdre."], ["pic", "Statistiquement, tu es par terre."], ["hulotte", "Je note. Je vous suis, pour la science."]]},
	{"titre": "Colosse aux pieds de bûche", "arene": "chene", "mode": "nuit", "allies": ["motte", "hulotte"], "regle": {"vagues": 5, "difficulte": 0.6},
		"avant": [["hulotte", "Ils reviennent plus nombreux. Et plus gros."], ["motte", "Ceux-là, je les ai entendus grandir. En bas. Ils craquent en dormant."]],
		"apres": [["hulotte", "Regardez l'écorce. Même grain, mêmes nervures."], ["hulotte", "Ce ne sont pas des monstres. Ce sont des branches."], ["braise", "Les branches de quoi ?"]]},
	{"titre": "La dernière lampe", "arene": "marais", "mode": "floraison", "allies": ["hulotte", "glouk"], "adverses": ["luce", "aman", "luce"], "regle": {"objectif": 50, "duree": 180.0, "difficulte": 0.45},
		"avant": [["luce", "Éteignez-vous. S'il vous plaît."], ["braise", "Pardon ?"], ["luce", "Votre feu. Il attire ceux qui ont soif."], ["aman", "Laisse, petite. Les renards n'écoutent qu'une fois par terre."]],
		"apres": [["luce", "Vous avez arrosé un arbre dans le noir. Personne ne fait ça."], ["luce", "Je peux tenir la lampe, si vous voulez."]]},
	{"titre": "Onze ans de conversation", "arene": "marais", "mode": "floraison", "allies": ["luce", "motte"], "adverses": ["aman", "aman", "mousse"], "regle": {"objectif": 50, "duree": 180.0, "source": 1.5, "difficulte": 0.32},
		"avant": [["aman", "Les racines m'ont dit un mot. Il leur a fallu onze ans."], ["hulotte", "Lequel ?"], ["aman", "Vous le saurez si vous restez debout. Je suis vieux, j'ai peu de distractions."]],
		"apres": [["aman", "Le mot, c'est « moi »."], ["braise", "Moi quoi ?"], ["aman", "« Moi aussi. » Il manque la fin. Elles sont lentes, je vous dis."]]},
	{"titre": "Les pas dans la neige", "arene": "givre", "mode": "floraison", "allies": ["luce", "mousse"], "adverses": ["hulotte", "motte", "braise"], "regle": {"objectif": 55, "duree": 180.0, "avance": [0, 3], "difficulte": 0.4},
		"avant": [["mousse", "Il neige en juillet."], ["pic", "Au moins je vais enfin dormir."], ["luce", "Ceux d'en face ont des têtes connues."], ["aman", "Le froid copie ce qu'il a perdu. Ne les écoutez pas."]],
		"apres": [["braise", "Celle-là avait mon foulard."], ["luce", "Elle avait surtout soif. Comme les autres."]]},
	{"titre": "Sous le névé", "arene": "givre", "mode": "floraison", "allies": ["aman", "pic"], "adverses": ["mousse", "luce", "glouk"], "regle": {"objectif": 55, "duree": 180.0, "source": 0.8, "difficulte": 0.5},
		"avant": [["motte", "C'est ici. Juste en dessous. Je l'entends respirer."], ["hulotte", "Une chose de cette taille ne respire pas, elle déménage."], ["aman", "Il nous faut un arbre fort avant qu'elle sorte."]],
		"apres": [["aman", "La phrase est complète."], ["aman", "« Moi aussi, j'étais un arbre. »"]]},
	{"titre": "Celui qui a bu la forêt", "arene": "chene", "mode": "nuit", "allies": ["mousse", "luce"], "regle": {"vagues": 5, "boss": true, "difficulte": 1.0},
		"avant": [["mousse", "Le sol se lève."], ["pic", "Le sol a une couronne."], ["hulotte", "Le premier arbre du monde. On l'a planté, on l'a admiré, et on est partis."], ["luce", "Combien de temps ?"], ["hulotte", "Assez pour qu'il apprenne à marcher."]],
		"apres": [["braise", "Il recule. On a gagné ?"], ["luce", "Non. Il a mal. Ce n'est pas pareil."], ["mousse", "On s'y prend à l'envers depuis le début."]]},
	{"titre": "À boire", "arene": "chene", "mode": "final", "allies": ["mousse", "luce"], "regle": {"objectif": 60, "duree": 270.0, "source": 0.7, "difficulte": 0.9},
		"avant": [["braise", "On ne le frappe plus. On lui donne tout."], ["pic", "Tout ? On s'est battus un an pour cette sève."], ["braise", "Et on n'a jamais demandé pour qui elle coulait."], ["mousse", "Ramasse. Approche. Verse. Et surtout, ne reste pas dessous."]],
		"apres": [["", "Il a bu longtemps. Puis il a cessé de craquer."], ["", "Au matin, il y avait des feuilles. Petites, un peu de travers."], ["pic", "Bon. Le printemps."], ["pic", "Je vais me coucher."], ["braise", "Et demain ?"], ["mousse", "Demain on l'arrose."]]}]

static func couleur(id: String) -> Color:
	if HEROS.has(id): return Color(HEROS[id].couleur)
	return Color("ff9a3c")

static func nom(id: String) -> String:
	if HEROS.has(id): return HEROS[id].nom
	if SECS.has(id): return SECS[id].nom
	return ""
