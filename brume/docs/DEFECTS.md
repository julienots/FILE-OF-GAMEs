# Défauts connus BRUME

| # | Gravité | État | Description |
|---|---------|------|-------------|
| 1 | Moyenne | Ouvert | Jamais testé sur un vrai téléphone (pas d'appareil ni d'émulateur dans l'environnement). Rendu vérifié sur Vulkan logiciel avec le renderer Mobile. Performance réelle à mesurer. |
| 2 | Faible | Ouvert | APK arm64 uniquement : téléphones 32 bits non pris en charge. |
| 3 | Faible | Ouvert | Les sons n'ont été vérifiés que numériquement (pas d'écoute humaine). |
| 4 | Faible | Partiel | Bateau et marin désormais modélisés (Blender/MakeHuman) ; îles, phares et arbres restent procéduraux. Les génératrices 3D payantes (Tripo, fal) n'ont pas été utilisées. |
| 5 | Faible | Ouvert | Messages « resources still in use at exit » à la fermeture en test automatisé (sans effet en jeu). |
| 6 | Moyenne | Corrigé | Trou pâle dans l'eau sous l'étrave levée (masque de coque trop large). |
| 7 | Moyenne | Corrigé | smoothstep à bornes inversées dans terrain/common/hull/water : rendu indéfini selon GPU. |
| 8 | Faible | Corrigé | Texture du sillage qui sautait quand un point expirait. |
| 9 | Faible | Ouvert | L'autoplay ne détecte pas les erreurs de compilation shader : vérifier « SHADER ERROR » dans le log (fait à chaque passe). |
| 10 | Moyenne | Corrigé | Marin rendu en silhouette bleue unie : l'export glTF de Blender 5 perdait les textures ; matériaux reconstruits dans Godot. |
| 11 | Faible | Corrigé | Yeux bleus luisants (coque de cornée MakeHuman opaque) ; mains grises chromées (canal métal de l'ORM compressé). |
| 12 | Faible | Ouvert | Plis de manche : sous certains angles de coude, une fine trace sombre (face interne du ciré) apparaît sur le bras. |
| 13 | Faible | Ouvert | Nouvelle eau : +5 % de temps de rendu mesuré sur Vulkan logiciel (compensé par le régulateur ; à confirmer sur téléphone). |
