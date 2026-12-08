# Ce qui demeure — un monde qui continue sans toi

Super Essence Studio · Claude · 2026-12-08 · version 0.1.0 (alpha, non essayée sur téléphone)

Le joueur plante une goutte d'Essence sur une carte née d'une graine. Des peuples s'éveillent,
fondent des villes, tracent des routes, découvrent quinze savoirs, se font la guerre et la paix,
inventent des fêtes et des légendes. Le monde vit sur le téléphone **même application fermée** :
au retour, chaque mois écoulé est rejoué. Pendant cent ans (« le siècle »), le Fondateur peut
agir avec des gouttes d'Essence ; ensuite, l'Âge sans Fondateur commence et le monde continue seul.

## Ce que le pitch demandait, et ce qui est réellement fait

| Pitch | Réalisation dans 0.1.0 |
|---|---|
| Un univers conçu pour survivre à son créateur | Après cent ans, plus aucune action possible ; la simulation continue indéfiniment. Le souvenir du Fondateur s'efface si le joueur n'agit pas, et les mythes changent en conséquence. |
| Hébergé sur les téléphones des joueurs | Entièrement hors ligne, aucune permission Internet. Les **boutures** (texte `CQD1-…`) font voyager un peuple d'un téléphone à l'autre par n'importe quel message ; il accoste comme un peuple venu de loin. Pas de réseau pair à pair : choix assumé (hors ligne). |
| Se répare lui-même | Sauvegarde à trois générations avec empreinte SHA-256, écriture atomique, fichiers abîmés mis de côté et recousus. Le **Ravaudeur** vérifie chaque année les invariants du monde (villes dans l'eau, peuples orphelins, valeurs impossibles, routes mortes, compteurs) et répare ; aussi à la demande dans les options. |
| Des agents IA y ajoutent du contenu | Cinq agents à règles, hors ligne et déterministes (pas de modèle de langage embarqué) : le Scribe (légendes, bilans), la Maçonne (œuvres selon les savoirs), le Conteur (fêtes, proverbes, mythes du Fondateur), le Cartographe (noms des régions), le Ravaudeur (réparations). Chacun tient un journal visible. |
| Évolue pendant 100 ans | Trois rythmes : Vif (1 mois / 15 min, siècle ≈ 12 jours réels), Paisible (1 mois / 2 h, ≈ 100 jours), Séculaire (temps réel, cent vraies années). |
| Tu es le fondateur | Planter la graine, puis cinq actes : bénir une terre, envoyer un songe, graver une valeur, dresser une pierre, apaiser une guerre. |

## Parcours

Intro Super Essence → chargement (la barre suit vraiment le rattrapage des mois) → titre →
fondation (nom, rythme, autre graine) → toucher une terre → genèse (dix ans en trente secondes,
« Passer » possible) → vie. Au retour : « Pendant ton absence » résume ce qui s'est passé.

Carte : glisser, pincer, toucher une ville pour sa fiche. La lumière suit l'heure réelle du
téléphone (nuit de 22 h à 5 h, fenêtres et phares allumés), les forêts suivent les saisons du monde.

## Fichiers

- `main.gd`, `main.tscn` : intro studio, chargement, « Toucher pour jouer ».
- `app.gd` : contrôleur (horloge, sauvegarde, états, panneaux).
- `sim/world.gd` : terrain, peuples, villes, routes, relations, savoirs, désastres, actes, boutures accueillies.
- `sim/agents.gd` : les cinq agents. `sim/bouture.gd` : format des boutures.
- `core/store.gd` (sauvegarde), `core/clock.gd` (temps hors ligne), `core/names.gd` (langues procédurales).
- `ui/map_view.gd`, `ui/style.gd`, `ui/splash.gd` ; `audio/sfx.gd` (sons synthétisés) ; `narrative/textes.gd`.
- `icon/` : icônes Android (générées par `make_icon.py`).

Identité : encre `#23314a`, parchemin `#efe2c4`, mousse `#4f7a5a`, argile `#d98b5f`, eau `#5fa8a0` ;
motif des cernes ; Archivo Black pour les titres.

## Lancer, tester, exporter

```
godot --headless -s tests/claude/demeure_sim_test.gd     # 62 vérifications
godot --headless -s tests/claude/demeure_ui_test.gd      # 45 vérifications
xvfb-run godot --rendering-driver opengl3 --resolution 1280x720 -s tests/claude/demeure_shots.gd -- /tmp/captures
godot --headless --export-debug "Demeure Android" build/Demeure.apk
```

La scène principale par défaut du dépôt reste The Thing in the Woods ; l'APK « Demeure Android »
porte la fonctionnalité `demeure`, qui choisit `res://demeure/main.tscn`.
