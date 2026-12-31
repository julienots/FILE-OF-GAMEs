# BRUME — Cahier des charges « Réalisme » (dans la 1.1)

Référence donnée par Julien : capture d'une démo temps réel de mer d'orage (navire vu de dos, nappe de lumière,
falaises dans la brume, pluie). On vise ce **niveau de rendu**, avec nos bateaux, notre archipel et notre histoire.
Rien n'est repris de la démo (ni modèle, ni décor, ni interface).

| # | Écart constaté (rendu 1.1 WIP) | Exigence | Preuve |
|---|---|---|---|
| 1 | Mer lissée, traînées floues | Vagues nettes à toutes les échelles, du clapot à l'horizon | vues LOOK chase / rasante |
| 2 | Reflet faible, uniforme | Nappe scintillante sous une trouée de nuages, qui dérive | vue LOOK contre-jour |
| 3 | Ciel plat | Plafond nuageux d'orage, trouée lumineuse, reflété par l'eau | idem |
| 4 | Pas de profondeur | Brume étagée, bancs de brume, silhouettes de falaises | vue LOOK falaises |
| 5 | Îles en dômes | Vraies falaises (Corbeaux, Dents, Phoque, Guet, Récif), quais accessibles | tests + vue falaises |
| 6 | Écume en toile d'araignée | Écume organique trouée, à bords doux | sillage, moutons |
| 7 | Bateau posé sur l'eau | Reflet et ombre de la coque dans l'eau, pont mouillé | vue flotte |
| 8 | Lumière trop claire et bleue | Étalonnage sombre et froid tant que la Brume règne ; elle s'éclaircit phare après phare | vues brume 1 / 0 |
| 9 | Pluie peu lisible | Pluie visible, gouttes sur la mer | vue tempête |
| 10 | — | Perf : pas plus chère que l'ancienne eau à ±15 % en qualité moyenne ; 0 erreur, tous les tests verts | --bench, tests |
