# APK Android

## Installer

1. Copier `orbite-debug.apk` sur le téléphone et l'ouvrir (autoriser l'installation depuis cette source).
2. Lancer un serveur ORBITE joignable depuis le téléphone (`npm start` sur un ordinateur du même réseau, ou un hébergement HTTPS).
3. Au premier lancement, saisir l'adresse du serveur, par exemple `http://192.168.1.20:8787` (Wi-Fi local) ou `https://orbite.mondomaine.fr`.
4. Créer un compte, puis « Ouvrir le terminal ».

APK de **débogage** (signé avec le certificat de débogage Android) : il convient au test, pas à Google Play.

## Construire

Prérequis : JDK 21, Android SDK (plateforme 37, build-tools), Node 24 pour la CLI Capacitor 9.

```bash
export ANDROID_HOME=/chemin/android-sdk
VITE_DEFAULT_SERVER=https://orbite.mondomaine.fr npm run apk   # adresse préremplie (facultatif)
# → release/orbite-debug.apk
```

Le script compile l'interface, la copie dans le projet Android (`npx cap sync android`), puis lance `./gradlew assembleDebug`.

## À tester sur le téléphone (Galaxy A26 5G)

- Lancement à froid, mise en arrière-plan puis retour : le flux doit se suspendre puis afficher « resynchronisé ».
- Rotation de l'écran sur l'onglet Graphiques.
- Mode avion puis retour : bandeau « Hors ligne », puis reconnexion.
- Recherche, graphique, ordre simulé, portefeuille, journal, alerte (bandeau dans l'application).
- Bouton retour système depuis chaque onglet.
- Lisibilité en plein soleil et économie de données (Réglages).

## Limites

- Pas de notification push hors application (Firebase Cloud Messaging non intégré).
- L'application ne fonctionne pas sans serveur : elle l'explique au lancement plutôt que d'afficher des chiffres inventés.

## Héberger le serveur (Render, gratuit)

1. Créer un compte sur render.com et y connecter GitHub (accès au dépôt `file-of-games`).
2. New > Blueprint, choisir le dépôt, branche `ccr-e33e4b64-n69726`, **Blueprint Path : `orbite/render.yaml`**, puis Apply.
3. Attendre la fin du déploiement (quelques minutes), puis copier l'adresse du service, de la forme `https://orbite-xxxx.onrender.com`.
4. Saisir cette adresse dans l'APK au premier lancement.

Offre gratuite : le service s'endort après 15 min sans visite et met environ 1 min à se réveiller. La base gratuite est supprimée 30 jours après sa création, sauf passage à une offre payante.
