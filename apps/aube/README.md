# Aube — réveil qui donne envie de se lever

Appli Android native (Kotlin), hors ligne, sans pub ni compte. Détails dans `CAHIER_DES_CHARGES.md`.

## Ce que ça fait
- **Avant l'heure** (5 à 20 min, 10 par défaut) : l'écran s'allume en lever de soleil, la luminosité monte,
  une musique générative (nappes, brise, oiseaux) arrive très doucement.
- **À l'heure pile** : ça sonne vraiment. Kalimba, volume qui monte en 90 s, vibration douce.
- **+4 min sans réaction** : volume max, cloches, vibration franche. **+20 min** : arrêt et notif « réveil manqué ».
- **Pour arrêter** : on lève le soleil (glisser vers le haut). Report désactivé par défaut (option : un seul, 5 min).
- **Après** : écran du matin avec bonjour, série de matins à l'heure, 4 gestes (eau, lumière, 3 respirations guidées, mobilité).
- Suggestion d'heure de coucher alignée sur les cycles de 90 min.

## Installer sur ton téléphone
1. Récupère `release/aube-1.0.apk` (ou recompile avec `./gradlew :app:assembleDebug`).
2. Sur le téléphone : autoriser l'installation depuis cette source, ouvrir l'APK.
3. Au premier lancement : accepter les notifications (indispensable pour l'écran plein écran verrouillé).
4. Si une bannière rouge apparaît, la toucher : elle ouvre le bon réglage.
5. **Samsung / Xiaomi / Huawei** : mettre Aube en « Non restreint » dans Batterie, par sécurité.
6. Faire un essai avec le bouton « Essayer le réveil (1 min) », puis un vrai test avec un réveil dans 15 min, écran verrouillé.

## Compiler et tester
```
./gradlew :app:testDebugUnitTest   # 34 tests : horaires, timeline, synthé, planification, captures
./gradlew :app:assembleDebug
```
Les captures d'écran rendues sont dans `app/build/shots/`, et un extrait audio accéléré de 3 min
dans `app/build/aube-reveil-accelere.wav`.

## Limites connues
- Testé en JVM et Robolectric uniquement : **pas encore essayé sur un vrai téléphone** (pas d'émulateur dans l'environnement de build).
- APK signé avec la clé de debug : pour le Play Store il faudra une vraie clé.
- Un seul réveil (avec jours de la semaine), pas de liste de réveils multiples.

## Fiabilité (après revue contradictoire)
- Replanifié même après un redémarrage nocturne **avant déverrouillage** (direct boot).
- Si l'audio du téléphone refuse le synthé : sonnerie d'alarme système à la place, jamais le silence.
- Si le système refuse le service : notification d'alarme qui sonne seule.
- Pas de double sonnerie si l'horloge réseau recule, ni si tu te lèves à la dernière seconde de l'aube.
- Volume alarme restauré même si l'appli est tuée en pleine sonnerie.
