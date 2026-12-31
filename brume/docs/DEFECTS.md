# Défauts connus BRUME

| # | Gravité | État | Description |
|---|---------|------|-------------|
| 1 | Moyenne | Ouvert | Jamais testé sur un vrai téléphone (pas d'appareil ni d'émulateur dans l'environnement). Rendu vérifié sur Vulkan logiciel avec le renderer Mobile. Performance réelle à mesurer. |
| 2 | Faible | Ouvert | APK arm64 uniquement : téléphones 32 bits non pris en charge. |
| 3 | Faible | Ouvert | Les sons n'ont été vérifiés que numériquement (pas d'écoute humaine). |
| 4 | Faible | Partiel | Bateau et marin désormais modélisés (Blender/MakeHuman) ; arbres remplacés par des épicéas à frondes (1.0.3) ; îles et phares restent procéduraux. Les génératrices 3D payantes (Tripo, fal) n'ont pas été utilisées. |
| 5 | Faible | Ouvert | Messages « resources still in use at exit » à la fermeture en test automatisé (sans effet en jeu). |
| 6 | Moyenne | Corrigé | Trou pâle dans l'eau sous l'étrave levée (masque de coque trop large). |
| 7 | Moyenne | Corrigé | smoothstep à bornes inversées dans terrain/common/hull/water : rendu indéfini selon GPU. |
| 8 | Faible | Corrigé | Texture du sillage qui sautait quand un point expirait. |
| 9 | Faible | Ouvert | L'autoplay ne détecte pas les erreurs de compilation shader : vérifier « SHADER ERROR » dans le log (fait à chaque passe). |
| 10 | Moyenne | Corrigé | Marin rendu en silhouette bleue unie : l'export glTF de Blender 5 perdait les textures ; matériaux reconstruits dans Godot. |
| 11 | Faible | Corrigé | Yeux bleus luisants (coque de cornée MakeHuman opaque) ; mains grises chromées (canal métal de l'ORM compressé). |
| 12 | Faible | Corrigé (1.0.3) | Plis de manche : la couche interne du ciré (solidify) avait des poids différents de la couche externe et ressortait au coude. Poids recopiés couche externe → interne + lissage ; vérifié en rendu (faces arrière en magenta : plus rien). |
| 13 | Faible | Ouvert | Nouvelle eau : +5 % de temps de rendu mesuré sur Vulkan logiciel (compensé par le régulateur ; à confirmer sur téléphone). |
| 14 | Moyenne | Corrigé (1.1.0) | Aiguilles des sapins noires (NaN) selon les lampes à portée. Cause isolée par variantes de shader : ALPHA_SCISSOR_THRESHOLD ; contrôle automatique BRUME_NAN=1. |
| 15 | Moyenne | Corrigé (1.1.0) | Carrés blancs à la première utilisation d'une particule (matériau pas encore compilé) ; préchargement dans main.gd `_warm_up_effects`. |
| 16 | Faible | Ouvert | Face à une falaise plein écran : +8 % de temps de rendu par rapport à la 1.0.3+ (−4 % en mer), mesuré sur Vulkan logiciel avec textures non compressées. À confirmer sur téléphone. |
| 17 | Faible | Ouvert | Textures compressées ETC2/ASTC de la 1.1 jamais vues sur un vrai GPU de téléphone. |
