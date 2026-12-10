# Fenêtres Flottantes

Des mini-outils qui restent par-dessus toutes les applis Android.
- 0.1.0 : **bloc-notes** et **calculatrice** flottants.
- 0.2.0 : **minuteur / chrono**, **convertisseur**, **lecteur vidéo** et **lanceur d'applis** flottants.
Appli Android native (Kotlin, Compose pour l'accueil, vues système pour les fenêtres). Projet séparé du jeu Godot : le dossier contient un `.gdignore`.

## Compiler
```
export ANDROID_HOME=/chemin/vers/android-sdk   # plateforme 35 + build-tools 35
./gradlew testDebugUnitTest lintDebug assembleRelease
```
APK : `app/build/outputs/apk/release/app-release.apk`. Pour l'instant elle est signée avec la clé de debug de la machine qui compile.

## Fonctionnement
- Le `FloatingService`, un service de premier plan (type `specialUse`), affiche les fenêtres avec `TYPE_APPLICATION_OVERLAY`. Il faut l'autorisation « Superposition sur d'autres applis ».
- Chaque fenêtre : on la déplace par sa barre de titre, le bouton « – » la réduit en bulle, « × » la ferme, la poignée en bas à droite la redimensionne. Position et taille sont enregistrées.
- La fenêtre reste non focalisable par défaut, donc l'appli du dessous garde le clavier et les touchers. Quand on touche le bloc-notes, elle devient focalisable. Un toucher en dehors ou la touche retour rend le clavier.
- Le bloc-notes s'enregistre tout seul (400 ms après la frappe et à la fermeture). « Effacer » demande une confirmation.
- La calculatrice affiche le résultat pendant la saisie et gère les priorités, les parenthèses, le moins unaire et la division par zéro. Toucher l'écran copie le résultat.
- **Minuteur** : ajout rapide (+30 s à +1 h), pause/reprise, alarme sonore et vibration à la fin (la fenêtre revient au premier plan ; toucher l'écran l'arrête). Mode **chrono** avec tours. Le décompte continue quand on change d'appli, mais s'arrête si on ferme la fenêtre ou si le système tue le service.
- **Convertisseur** : 8 catégories (longueur, masse, température, volume, vitesse, surface, données, durée), bouton « Inverser », dernier réglage mémorisé, toucher le résultat pour copier.
- **Lecteur vidéo** : vidéo choisie dans le téléphone (sélecteur système, accès conservé), lecture/pause, ±10 s, barre de progression. La position est reprise à la réouverture. La vidéo se met en pause quand la fenêtre est en bulle.
- **Applis** : liste de toutes les applis installées, avec recherche (sans accents). Si le téléphone gère les fenêtres libres (« freeform »), l'appli s'ouvre dans une fenêtre, sinon en plein écran et les outils flottants restent par-dessus. Android ne permet pas à une appli normale d'afficher une autre appli à l'intérieur de sa propre fenêtre : le mode fenêtre dépend du système (tablettes, Samsung DeX, option développeur « Forcer les activités à être redimensionnables » / « fenêtres de forme libre »).
- Toucher la barre de titre d'une fenêtre la fait passer devant les autres.
- La notification permanente propose « Tout fermer ».
- Au démarrage : écran système noir, puis l'intro Super Essence Studio (logo officiel repris de `studio/` sans retouche, environ 2,4 s), l'écran de chargement du projet et l'accueil.

## Fiche concept
- **Pitch** : des outils de poche qui flottent au-dessus de n'importe quelle appli, sans quitter ce qu'on fait.
- **Usage** : en 30 s, on ouvre la calculatrice au-dessus d'un site marchand et on fait le calcul. En 5 min, on prend des notes pendant une vidéo ou un appel. Sur une semaine, le bloc-notes sert de mémo permanent qu'on garde en bulle.
- **Public / plateforme** : Android 8.0 et plus (API 26), hors ligne, aucune donnée envoyée.
- **Différence** : deux outils pensés pour flotter (bulle, coin de redimensionnement, clavier rendu automatiquement), avec une vraie identité visuelle au lieu d'un style système neutre.
- **Palette** : Encre #1B2B34, Papier #F3E9D2, Corail #F06B4F, Menthe #7FC8A9, Ardoise #3B4A55. Formes rondes, contours épais à deux tons, ombres décalées, boutons en relief.
- **Emblème** : « la Lucarne », deux fenêtres arrondies superposées (menthe et papier, barre corail).
- **Lore** : Au-dessus de Pignon-Haut, les lucarnes ne restent jamais fermées. Chaque lucarne qui s'échappe d'un toit devient une petite fenêtre volante. Les Lucarniers les apprivoisent : l'une retient les mots, l'autre compte tout. Elles flottent par-dessus le reste sans jamais cacher ce qui compte. Rangées d'un geste, elles attendent en bulle au bord de l'écran.
- **Risques mobiles** : l'autorisation de superposition est sensible (Google Play la contrôle), le service de premier plan peut être tué par certains fabricants (économie d'énergie), et les fenêtres flottantes ne gèrent pas toujours bien le clavier et la sélection de texte selon les surcouches constructeur.

## Comparatif (de mémoire, sources non revérifiées pendant cette session)
| Référence | Ce qu'on étudie | Ce qu'on garde | Ce qu'on évite |
|---|---|---|---|
| Bulles de discussion Android (API Bubbles) | Réduction en bulle | Bulle déplaçable, toucher pour rouvrir | Bulle collée de force au bord |
| Applis « Floating Apps » du Play Store | Catalogue de mini-outils flottants | Barre de titre + coin de redimensionnement | Publicités, interface chargée, dizaines d'outils moyens |
| Vue pop-up des surcouches constructeur | Fenêtre redimensionnable au-dessus d'une appli | Taille et position mémorisées | Dépendre d'un fabricant précis |

## Grille qualité (skill qualite-jeu-mobile), état au 2026-12-10
| Ligne | État | Détail / reste à faire |
|---|---|---|
| 1. Stabilité | Partiel | Relu dans le code : service sans fenêtre arrêté, autorisation retirée gérée (toast, pas de plantage), rotation gérée par le service (recadrage) et l'activité (`rememberSaveable`). **Pas testé sur appareil.** |
| 2. Graphismes | Non vérifié | Pas de téléphone ni d'émulateur ici (pas de KVM). Fenêtres limitées à la zone utile (barres système + encoche). |
| 3. Mécaniques | Partiel | Logique calculatrice couverte par les tests unitaires (35 tests, 0 échec). Pas de partie réelle de 10 min. |
| 4. Contrôles | OK (relu) | Cibles ≥ 48 dp (barre, boutons, poignée 56×48, bulle 64 dp), aucun geste caché : chaque action a un bouton visible. |
| 5. Performance | Non mesuré | Vues simples, pas de rendu continu. À mesurer sur un téléphone d'entrée de gamme. |
| 6. Données | OK (relu) | SharedPreferences (écriture atomique), clé `version_sauvegarde` = 1, sauvegarde immédiate (`commit`) à la fermeture de la fenêtre. |
| 7. Son | OK (relu) | Clic discret + vibration, interrupteur « Sons des touches » sur l'accueil. |
| 8. Finitions | Partiel | Écran de chargement, messages d'erreur lisibles (« Division par zéro »…), « Bientôt » non cliquable. |
| 9. Identité | OK | Intro Super Essence (logo officiel), palette et emblème propres au projet, pas d'emoji. |
| 10. Publication | Non fait | Pas de clé de publication, ni de captures, ni de politique de confidentialité. Google Play exige un `targetSdk` récent : vérifier la règle actuelle et passer à l'API 36 si nécessaire. L'autorisation de superposition doit être justifiée auprès de Play. |

Version 0.2.0 : 46 tests unitaires (dont convertisseur, minuteur, chrono), 0 échec. Lint Android : 0 erreur, 26 avertissements mineurs (textes non externalisés en ressources, l'appli n'est qu'en français), dont, déjà en 0.1.0 : (versions de dépendances plus récentes, couleurs XML inutilisées, ressource interne `status_bar_height` utilisée seulement sous Android 10 et versions antérieures).

## À tester sur téléphone (gestes exacts)
1. Installer l'APK, lancer l'appli : écran noir, intro avec le point qui tombe, « STUDIO », chargement, bouton « Toucher pour commencer ».
2. Relancer l'appli : toucher l'intro doit la passer.
3. Toucher « Bloc-notes » : les réglages s'ouvrent. Activer la superposition, revenir : la fenêtre s'ouvre seule.
4. Ouvrir une autre appli (navigateur) : la fenêtre reste au-dessus, le navigateur défile quand on touche à côté.
5. Toucher le texte du bloc-notes : le clavier apparaît. Écrire, toucher le navigateur : le clavier disparaît et le navigateur reprend la main.
6. Appui long dans le texte (sélection, copier/coller) : **point à risque**, vérifier qu'il n'y a pas de plantage.
7. Déplacer la fenêtre par la barre, l'agrandir par le coin, la réduire en bulle, déplacer la bulle, la toucher pour rouvrir.
8. Ouvrir la calculatrice : `2 + 3 × ( 4` doit afficher « = 14 ». `5 ÷ 0` doit afficher « Division par zéro ». Toucher l'écran copie le résultat.
9. Tourner le téléphone avec les deux fenêtres ouvertes : elles doivent rester entièrement visibles.
10. Notification : « Tout fermer » ferme les deux fenêtres et la notification.
11. Forcer l'arrêt de l'appli pendant la frappe, puis rouvrir le bloc-notes : le texte doit être là (moins les 400 dernières ms au pire).
12. Retirer l'autorisation de superposition fenêtres ouvertes : pas de plantage attendu.
13. Tester sur un Samsung ou un Xiaomi si possible (économie d'énergie agressive).
14. Minuteur : +30 s, Démarrer, aller dans une autre appli, attendre : alarme + vibration, la fenêtre revient devant. Toucher l'écran du minuteur arrête l'alarme.
15. Convertisseur : 100 °C → °F = 212. Toucher le champ ouvre le clavier numérique.
16. Lecteur vidéo : choisir une vidéo, lecture, réduire en bulle, rouvrir : elle reprend au même endroit. Toucher la barre de titre pendant la lecture ne doit pas la relancer depuis le début.
17. Applis : chercher « chrome », l'ouvrir. Noter si elle s'ouvre en fenêtre ou en plein écran (dépend du téléphone).
