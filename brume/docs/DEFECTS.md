# Défauts connus BRUME

| # | Gravité | État | Description |
|---|---------|------|-------------|
| 1 | Moyenne | Ouvert | Jamais testé sur un vrai téléphone (pas d'appareil ni d'émulateur dans l'environnement). Rendu vérifié sur Vulkan logiciel avec le renderer Mobile. Performance réelle à mesurer. |
| 2 | Faible | Ouvert | APK arm64 uniquement : téléphones 32 bits non pris en charge. |
| 3 | Faible | Ouvert | Les sons n'ont été vérifiés que numériquement (pas d'écoute humaine). |
| 4 | Faible | Ouvert | Personnage et décors procéduraux (pas de modèles sculptés) : style épuré plutôt que photoréaliste. |
| 5 | Faible | Ouvert | Messages « resources still in use at exit » à la fermeture en test automatisé (sans effet en jeu). |
| 6 | Moyenne | Corrigé | Trou pâle dans l'eau sous l'étrave levée (masque de coque trop large). |
| 7 | Moyenne | Corrigé | smoothstep à bornes inversées dans terrain/common/hull/water : rendu indéfini selon GPU. |
| 8 | Faible | Corrigé | Texture du sillage qui sautait quand un point expirait. |
| 9 | Faible | Ouvert | L'autoplay ne détecte pas les erreurs de compilation shader : vérifier « SHADER ERROR » dans le log (fait à chaque passe). |
