class_name Habitues
## Les habitués de la forêt : quarante joueurs tenus par le jeu, toujours les mêmes, chacun sa tête et ses manies.

## audace, prudence, objectif, farce, patience, entraide, rancune : 0..1. seuil : gouttes avant de rentrer. role préféré.
const CARACTERES := {
	"fonceur": {"nom": "Fonceur", "audace": 0.95, "prudence": 0.1, "objectif": 0.45, "farce": 0.45, "patience": 0.1, "entraide": 0.3, "rancune": 0.7, "seuil": 6, "role": "chasse"},
	"prudent": {"nom": "Prudent", "audace": 0.3, "prudence": 0.85, "objectif": 0.6, "farce": 0.15, "patience": 0.75, "entraide": 0.5, "rancune": 0.2, "seuil": 4, "role": "objectif"},
	"voleur": {"nom": "Chapardeur", "audace": 0.65, "prudence": 0.45, "objectif": 0.7, "farce": 0.5, "patience": 0.55, "entraide": 0.2, "rancune": 0.3, "seuil": 5, "role": "sape"},
	"protecteur": {"nom": "Protecteur", "audace": 0.5, "prudence": 0.5, "objectif": 0.75, "farce": 0.2, "patience": 0.5, "entraide": 0.95, "rancune": 0.4, "seuil": 5, "role": "garde"},
	"collectionneur": {"nom": "Collectionneur", "audace": 0.35, "prudence": 0.6, "objectif": 0.95, "farce": 0.3, "patience": 0.5, "entraide": 0.35, "rancune": 0.2, "seuil": 8, "role": "objectif"},
	"chasseur": {"nom": "Chasseur", "audace": 0.75, "prudence": 0.45, "objectif": 0.35, "farce": 0.2, "patience": 0.9, "entraide": 0.4, "rancune": 0.85, "seuil": 5, "role": "chasse"},
	"farceur": {"nom": "Farceur", "audace": 0.7, "prudence": 0.3, "objectif": 0.4, "farce": 0.95, "patience": 0.4, "entraide": 0.45, "rancune": 0.35, "seuil": 6, "role": "sape"},
	"debutant": {"nom": "Débutant", "audace": 0.5, "prudence": 0.35, "objectif": 0.6, "farce": 0.4, "patience": 0.2, "entraide": 0.6, "rancune": 0.3, "seuil": 7, "role": "objectif"}}

## id : pseudo, héros favoris, caractère, force (écart d'adresse), ton, phrase de profil, pétales de départ
const TOUS := {
	"h01": ["ronce_78", ["pic", "suie", "argus"], "chasseur", 0.14, "sec", "Je parle peu, je tire juste.", 940],
	"h02": ["mamie Fougère", ["luce", "mousse", "musette"], "protecteur", -0.05, "mamie", "Mon petit-fils m'a montré. Il regrette.", 610],
	"h03": ["Tilleul.exe", ["hulotte", "orage", "nuance"], "prudent", 0.1, "ado", "ne répond plus", 830],
	"h04": ["xX_Ortie_Xx", ["braise", "suie", "zigzag"], "fonceur", 0.02, "ado", "ça pique", 560],
	"h05": ["Gland Dalf", ["aman", "sylve", "rocaille"], "protecteur", 0.08, "zen", "Vous ne passerez pas. Ou alors par la gauche.", 1020],
	"h06": ["Pomme de pin", ["noisette", "pic", "bricole"], "farceur", -0.06, "enfant", "j'ai 9 ans et demi", 270],
	"h07": ["leCapitaine", ["mousse", "brasero", "clapet"], "protecteur", 0.05, "crane", "Suivez-moi et tout ira bien.", 780],
	"h08": ["m.y.r.t.i.l.l.e", ["glouk", "nacre", "melie"], "collectionneur", 0.0, "poli", "Je ramasse tout ce qui brille.", 520],
	"h09": ["Souche44", ["mousse", "motte", "rocaille"], "prudent", -0.08, "grognon", "Le jeu était mieux avant.", 480],
	"h10": ["Zéphyrine", ["selene", "hulotte", "kabuto"], "chasseur", 0.16, "poli", "Précision et politesse.", 1180],
	"h11": ["Boubouille", ["glouk", "aman", "zigzag"], "debutant", -0.2, "enfant", "c'est quoi le bouton jaune", 90],
	"h12": ["RenardFou", ["braise", "noisette", "zigzag"], "fonceur", 0.06, "crane", "Attrape-moi d'abord.", 700],
	"h13": ["Cassandre", ["tisse", "hulotte", "vesper"], "voleur", 0.1, "sec", "Je l'avais dit.", 890],
	"h14": ["un_escargot", ["aman", "mousse", "rocaille"], "prudent", -0.1, "zen", "J'arrive.", 310],
	"h15": ["Kévin de la mare", ["glouk", "nacre", "abysse"], "fonceur", -0.04, "ado", "roi de la mare 3 ans de suite", 430],
	"h16": ["Lichen", ["luce", "aman", "musette"], "protecteur", 0.03, "zen", "Je pousse sur les autres.", 640],
	"h17": ["PiouPiou", ["hulotte", "suie", "melie"], "farceur", -0.02, "enfant", "piou", 350],
	"h18": ["Baron Marron", ["noisette", "brasero", "bricole"], "collectionneur", 0.07, "crane", "Tout ceci m'appartient.", 760],
	"h19": ["sans-feuille", ["pic", "sylve", "kabuto"], "chasseur", 0.12, "grognon", "Encore vous.", 970],
	"h20": ["Lulu la Loutre", ["nacre", "glouk", "abysse"], "farceur", 0.0, "ado", "je glisse chef", 460],
	"h21": ["Mousseline", ["mousse", "luce", "musette"], "protecteur", -0.03, "poli", "Je soigne, vous marquez ?", 540],
	"h22": ["404_racine", ["motte", "tisse", "nuance"], "voleur", 0.09, "sec", "Introuvable.", 850],
	"h23": ["Papi Bûche", ["mousse", "pic", "clapet"], "prudent", -0.12, "mamie", "Je joue sans mes lunettes.", 220],
	"h24": ["Foudroyée", ["orage", "braise", "fenrir"], "fonceur", 0.15, "crane", "Trop vite pour toi.", 1130],
	"h25": ["Petit Bois", ["pic", "braise", "clapet"], "debutant", -0.18, "poli", "Pardon d'avance.", 130],
	"h26": ["la_taupe_officielle", ["motte", "suie", "bricole"], "voleur", 0.05, "ado", "coucou derrière toi", 690],
	"h27": ["Églantine", ["selene", "luce", "argus"], "prudent", 0.06, "poli", "Belle partie à tous.", 720],
	"h28": ["Grosminou des bois", ["orage", "suie", "fenrir"], "chasseur", 0.04, "grognon", "Je chasse, je dors.", 660],
	"h29": ["Truffe", ["motte", "noisette", "melie"], "collectionneur", -0.05, "enfant", "j'ai trouvé une truffe hier", 290],
	"h30": ["Sève_qui_peut", ["nacre", "glouk", "nuance"], "collectionneur", 0.08, "ado", "gouttes > amis", 810],
	"h31": ["Brindille", ["tisse", "pic", "zigzag"], "debutant", -0.14, "enfant", "je suis nouvelle", 160],
	"h32": ["Docteur Spore", ["aman", "selene", "vesper"], "voleur", 0.11, "crane", "C'est pour la science.", 910],
	"h33": ["Hibou d'en haut", ["hulotte", "sylve", "argus"], "chasseur", 0.13, "zen", "Je vois tout. Je dis rien.", 1050],
	"h34": ["patate_douce", ["mousse", "glouk", "clapet"], "farceur", -0.08, "ado", "patate", 340],
	"h35": ["Noémousse", ["mousse", "nacre", "melie"], "protecteur", 0.02, "poli", "On y va ensemble ?", 580],
	"h36": ["Vieille Écorce", ["sylve", "aman", "rocaille"], "prudent", 0.09, "grognon", "Trois siècles que ça dure.", 870],
	"h37": ["tictac", ["noisette", "suie", "bricole"], "fonceur", 0.03, "ado", "boum dans 3 2 1", 500],
	"h38": ["Marguerite", ["luce", "tisse", "musette"], "collectionneur", -0.02, "mamie", "Un peu, beaucoup, à la folie.", 400],
	"h39": ["Dragonneau", ["brasero", "braise", "ignis"], "fonceur", 0.1, "crane", "Chaud devant.", 990],
	"h40": ["Lune rousse", ["selene", "orage", "vesper"], "chasseur", 0.17, "sec", "Bonne nuit.", 1240]}

const MOTS := {
	"poli": {"salut": ["Bonjour à tous !", "Bonne partie !"], "ko": ["Désolé !", "Rien de personnel."], "mort": ["Bien joué.", "Aïe, joli tir."], "aide": ["Un coup de main ?", "Je suis en difficulté !"], "merci": ["Merci !", "C'est gentil."],
		"viens": ["Je vous rejoins.", "J'arrive !"], "gagne": ["Belle équipe !", "Bravo à tous."], "perdu": ["Félicitations.", "On a bien tenu."], "but": ["Magnifique !"], "venge": ["À charge de revanche."], "bravo": ["Bien joué !", "Superbe !"]},
	"ado": {"salut": ["yo", "slt", "on se chauffe"], "ko": ["ez", "allez hop", "trop lent"], "mort": ["mais non", "lag", "jsuis mort de rire"], "aide": ["help", "viens viens"], "merci": ["mercii", "t le sang"],
		"viens": ["jarrive", "go go"], "gagne": ["gg", "facile", "on est chauds"], "perdu": ["gg", "bon", "revanche"], "but": ["BUUUT", "quelle action"], "venge": ["toi jte retiens"], "bravo": ["propre", "tarpin fort"]},
	"grognon": {"salut": ["Bon.", "Encore une partie."], "ko": ["Voilà.", "Fallait pas."], "mort": ["C'est ça.", "N'importe quoi."], "aide": ["Personne ? Ah bon.", "Je fais tout ici."], "merci": ["Mouais. Merci."],
		"viens": ["J'arrive, j'arrive.", "Deux minutes."], "gagne": ["Pas trop tôt."], "perdu": ["Je l'avais senti.", "Équipe de branches."], "but": ["Enfin un but."], "venge": ["Toi. Encore toi."], "bravo": ["Pas mal, tiens."]},
	"enfant": {"salut": ["coucou !!", "on joue on joue", "salut toi"], "ko": ["hihi", "touché !!", "bim"], "mort": ["ouiiin", "pas juste !"], "aide": ["au secouuurs", "y'en a plein !!"], "merci": ["merciii", "t'es gentil"],
		"viens": ["attendez moi", "je cours !"], "gagne": ["ON A GAGNÉ", "trop fort nous"], "perdu": ["encore une !", "maman dit que c'est la dernière"], "but": ["buuuuut", "wahou"], "venge": ["je vais t'avoir !"], "bravo": ["waaaah", "trop bien !"]},
	"zen": {"salut": ["La forêt respire.", "Doucement."], "ko": ["Repose-toi.", "Tout tombe un jour."], "mort": ["Je retourne à la terre.", "Hm."], "aide": ["Un peu d'ombre ?"], "merci": ["Merci, ami."],
		"viens": ["Je viens.", "Patience."], "gagne": ["L'arbre a choisi."], "perdu": ["Une saison pour tout."], "but": ["La noix sait où aller."], "venge": ["Nos chemins se croisent souvent."], "bravo": ["Beau geste."]},
	"mamie": {"salut": ["Bonjour mes petits.", "Vous avez mis un pull ?"], "ko": ["Oh pardon mon grand.", "Ça t'apprendra."], "mort": ["Oh là là, mon dos.", "Quel malpoli."], "aide": ["Un coup de main, jeunesse ?"], "merci": ["Tu es bien élevé."],
		"viens": ["J'arrive, à mon rythme."], "gagne": ["Tarte pour tout le monde !"], "perdu": ["Ce n'est pas grave, goûtez."], "but": ["Et voilà le travail."], "venge": ["Je te garde un chien."], "bravo": ["Comme il est doué."]},
	"crane": {"salut": ["Le meilleur est là.", "Regardez et apprenez."], "ko": ["Suivant !", "Trop facile."], "mort": ["J'ai glissé.", "Je le laissais gagner."], "aide": ["Couvrez-moi, j'ai un plan."], "merci": ["Normal.", "J'allais le faire."],
		"viens": ["Laissez passer.", "Je m'en occupe."], "gagne": ["Grâce à moi.", "Évidemment."], "perdu": ["Je n'étais pas échauffé."], "but": ["Signé, moi."], "venge": ["On va régler ça."], "bravo": ["Presque aussi bien que moi."]},
	"sec": {"salut": ["Salut.", "Prêt."], "ko": ["Un de moins.", "Suivant."], "mort": ["Noté."], "aide": ["Renfort."], "merci": ["Merci."],
		"viens": ["Reçu.", "J'y vais."], "gagne": ["Propre."], "perdu": ["Revanche."], "but": ["Dedans."], "venge": ["Je t'ai vu."], "bravo": ["Net."]}}

const EMOTES := {"salut": ["pouce", "coeur"], "ko": ["rire", "feu", "chut"], "mort": ["pleure", "colere", "surpris"], "aide": ["aide"], "merci": ["coeur", "pouce"], "viens": ["pouce"], "gagne": ["rire", "coeur"], "perdu": ["pleure", "pouce"], "but": ["feu", "rire"], "venge": ["colere"], "bravo": ["pouce", "feu", "coeur"], "attend": ["dodo", "question"]}

static var _toutes: Array = []
static func toutes_les_repliques() -> Array:
	if _toutes.is_empty():
		for t: String in MOTS:
			for q: String in MOTS[t]:
				for m: String in MOTS[t][q]:
					if not _toutes.has(m): _toutes.append(m)
	return _toutes

static func pseudo(h: String) -> String: return TOUS[h][0] if TOUS.has(h) else ""
static func caractere(h: String) -> Dictionary: return CARACTERES[TOUS[h][2]] if TOUS.has(h) else {}
static func ton(h: String) -> String: return TOUS[h][4] if TOUS.has(h) else "poli"
static func mot(h: String, quand: String) -> String:
	var l: Array = MOTS[ton(h)].get(quand, [])
	return l.pick_random() if l.size() else ""

## Pétales d'un habitué aujourd'hui : il joue aussi quand tu n'es pas là.
static func petales(h: String, jour: int, parties := 0) -> int:
	var b: int = TOUS[h][6]
	var r := RandomNumberGenerator.new()
	r.seed = hash(h) + 7
	var pente := 1.0 + r.randf() * 5.0 + float(TOUS[h][3]) * 10.0
	var vague := sin(jour * (0.35 + r.randf() * 0.4) + r.randf() * TAU) * 26.0
	return maxi(12, int(b + pente * jour + vague + parties * 3))
