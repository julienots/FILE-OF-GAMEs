# Aube — réveil qui donne envie de se lever

## Objectif
Se réveiller **à l'heure** et **de bonne humeur**. Pas de sonnerie agressive qui arrache du sommeil :
le réveil commence avant l'heure, monte doucement, et à l'heure prévue il sonne vraiment.

## Exigences non négociables
1. **Fiabilité de l'horaire** : `AlarmManager.setAlarmClock` (exact, résiste au mode Doze), replanifié au
   redémarrage, au changement d'heure / de fuseau et à la mise à jour de l'appli. Le son passe sur le flux
   ALARME (sonne même en mode silencieux / Ne pas déranger avec alarmes autorisées).
2. **À l'heure pile, ça sonne pour de vrai.** Le réveil doux est un bonus *avant* l'heure, jamais un retard.
3. **Escalade** si on ne se lève pas : +4 min → volume max, vibration franche, cloches. 20 min → arrêt + notif « réveil manqué ».
4. **Écran verrouillé** : écran plein (full-screen intent), allume l'écran.
5. Hors ligne, aucune pub, aucun compte, aucun paiement.

## Le réveil doux (phase « aube »)
- Démarre N minutes avant (0 / 5 / 10 / 15 / 20, 10 par défaut).
- **Lumière** : l'écran simule un lever de soleil (ciel nuit → aube), luminosité qui monte de 2 % à 85 %.
- **Son génératif**, synthétisé en temps réel (jamais la même boucle) :
  nappes en ré majeur (Dmaj9 → Bm9 → Gmaj9 → Aadd9), brise, oiseaux qui arrivent avec l'intensité,
  kalimba en arpège à l'heure du réveil, cloches en phase d'insistance, réverbération.
- Intensité 0 → 1 lissée : avant l'heure 0,04 → 0,54 ; à l'heure 0,55 → 0,95 en 90 s ; insistance 1,0.

## Se lever
- Geste : **lever le soleil** (glisser vers le haut). Action positive, pas un bouton « stop » qu'on écrase dans le noir.
- Report : désactivé par défaut. Option « 1 seul report de 5 min ».
- Si on se réveille pendant l'aube, on peut se lever direct : le réveil du jour est annulé et compte comme « à l'heure ».

## Le matin (après le réveil)
- Salutation avec prénom, date, une phrase courte et sobre (pas de formule creuse).
- Série « matins à l'heure d'affilée » (tolère le week-end).
- Routine de 4 gestes à cocher : eau, lumière, 3 respirations guidées (4 s / 6 s), 60 s de mobilité.

## Réglages
Heure (tap sur l'horloge), jours (L M M J V S D, aucun = une seule fois), activation, durée de l'aube,
prénom, vibration, report. Suggestion d'heure de coucher alignée sur les cycles de 90 min (+15 min d'endormissement).
Bouton « Essayer » : aperçu accéléré d'une minute.

## Design
Ciel dégradé vivant (étoiles, halo d'horizon, collines en silhouette, soleil). Formes arrondies, typo fine.
Pas de blocs carrés, pas d'emojis plaqués.

## Tests
- Unitaires JVM : calcul de la prochaine alarme (jours, DST, une seule fois), heures de coucher, série, timeline d'intensité.
- Synthé : rendu 3 min hors appareil → pas de NaN, pas d'écrêtage, volume croissant, export WAV.
- Rendu des écrans via Robolectric (captures) pour relecture visuelle.
