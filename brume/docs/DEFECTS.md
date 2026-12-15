# Défauts connus BRUME

| # | Gravité | État | Description |
|---|---------|------|-------------|
| 1 | Moyenne | Ouvert | Jamais testé sur un vrai téléphone (pas d'appareil ni d'émulateur dans l'environnement). Rendu vérifié sur Vulkan logiciel avec le renderer Mobile. Performance réelle à mesurer. |
| 2 | Faible | Ouvert | APK arm64 uniquement : téléphones 32 bits non pris en charge. |
| 3 | Faible | Ouvert | Les sons n'ont été vérifiés que numériquement (pas d'écoute humaine). |
| 4 | Faible | Ouvert | Personnage et décors procéduraux (pas de modèles sculptés) : style épuré plutôt que photoréaliste. |
| 5 | Faible | Ouvert | Messages « resources still in use at exit » à la fermeture en test automatisé (sans effet en jeu). |
