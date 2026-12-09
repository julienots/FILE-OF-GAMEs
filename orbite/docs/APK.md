# APK Android

## Installer

1. Copier `orbite-debug.apk` sur le téléphone et l'ouvrir (autoriser l'installation depuis cette source).
2. Si une ancienne version (1.0) est installée et affiche encore l'écran serveur : la désinstaller puis installer celle-ci (la version 0.2.0+ purge aussi l'ancien cache d'elle-même au lancement).
3. Lancer ORBITE : **aucun serveur ni compte n'est nécessaire**. Le terminal s'ouvre directement en **mode autonome**.

APK de **débogage** (signé avec le certificat de débogage Android) : il convient au test, pas à Google Play.

## Mode autonome (par défaut)

Le moteur ORBITE (le même code que le serveur : catalogue, hub de marché, alertes, simulation, journal, replay, backtest) tourne **dans l'application**, avec une base PostgreSQL embarquée (PGlite, WebAssembly) enregistrée dans l'appareil.

- Les cours viennent **directement** des fournisseurs : WebSocket public Coinbase, API Twelve Data (clé de démonstration publique), flux RSS BCE/Fed. Les requêtes HTTP passent par la couche native (CapacitorHttp), sans proxy.
- Aucune clé secrète n'est embarquée. En conséquence, **l'assistant IA et le courtier bac à sable sont indisponibles** dans ce mode (ils exigent des clés gardées côté serveur), et Twelve Data reste limité aux symboles de la clé démo.
- Les alertes ne sont évaluées que **pendant que l'application est ouverte** (bandeau dans l'application, pas de notification système).
- Un seul profil local, pas de synchronisation entre appareils. Désinstaller l'application efface les données.
- Taille : environ 11 Mo (dont 16 Mo de base embarquée avant compression).

## Mode serveur (facultatif)

Réglages › « Adresse d'un serveur ORBITE » › « Utiliser ce serveur » : l'application se connecte alors à un serveur hébergé (compte, synchronisation multi-appareils, notifications push, assistant IA). Le bouton « Utiliser sans serveur (mode autonome) » de l'écran de connexion ramène au mode autonome. Hébergement : voir la section Render plus bas.

## Construire

Prérequis : JDK 21, Android SDK (plateforme 37, build-tools), Node 24 pour la CLI Capacitor 9.

```bash
export ANDROID_HOME=/chemin/android-sdk
npm run apk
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
4. Dans l'APK : Réglages › « Adresse d'un serveur ORBITE » › « Utiliser ce serveur » (facultatif : l'APK fonctionne sans).

Offre gratuite : le service s'endort après 15 min sans visite et met environ 1 min à se réveiller. La base gratuite est supprimée 30 jours après sa création, sauf passage à une offre payante.
