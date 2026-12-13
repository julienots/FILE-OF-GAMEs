# Contrats entre modules (CASSE-COU)

Imports : `import * as THREE from 'three'` et `import RAPIER from '../vendor/rapier/rapier.mjs'` (déjà initialisé par main.js via `await RAPIER.init()`). Les addons Three se chargent par `three/addons/...` (import map dans index.html).

Unités : mètres, secondes, Y vers le haut. Gravité du monde physique : -9.81 × 1.6 (valeur dans `physics.gravity`).

## Groupes de collision Rapier (`src/groups.js`)

```js
export const G_WORLD = 0x0001, G_PROP = 0x0002, G_CHAR = 0x0004, G_RAGDOLL = 0x0008;
export const groups = (member, filter) => (member << 16) | filter;
// statique : groups(G_WORLD, 0xffff)  objets : groups(G_PROP, 0xffff)
// capsule personnage : groups(G_CHAR, G_WORLD | G_PROP)   ragdoll : groups(G_RAGDOLL, G_WORLD | G_PROP | G_RAGDOLL)
```

## world.js

```js
export async function createWorld({ scene, renderer, camera, RAPIER, physics, quality })
// renvoie :
{
  heightAt(x, z) -> number,                 // hauteur exacte du terrain rendu (même maillage que le collider)
  normalAt(x, z, out) -> THREE.Vector3,
  waterLevel: number, waterAt(x, z) -> bool,
  spawn: THREE.Vector3, playground: THREE.Vector3, cliffTop: THREE.Vector3,
  npcSpawns: THREE.Vector3[],               // 10 points au sol
  bounds: number,                           // demi-taille jouable
  sun: THREE.DirectionalLight,
  props: Prop[],
  colliderInfo: Map<colliderHandle, { kind, hardness, prop? }>,
  update(dt, t, focus /* Vector3 */),       // vent, eau, nuages, oiseaux, synchro des objets, ombre qui suit focus
  setQuality(q /* 'low'|'medium'|'high' */),
}
// Prop = { body, mesh, kind: 'crate'|'barrel'|'explosive'|'log'|'pin'|'boulder', mass, radius, alive: true }
```

`kind` des colliders : `terrain | rock | tree | structure | prop | water`. `hardness` de 0 (mou) à 1 (roche).

## audio.js

```js
export function createAudio()
{ unlock(), setMuted(b), setVolume(v), setTimeScale(s), update(dt, { speed, flying, altitude, grounded, inWater }),
  impact(strength01, material /* ground|rock|wood|water|body|metal */), ouch(voice01, strength01),
  whoosh(s01), boom(), jump(), land(s01), footstep(surface), punch(hit), shockwave(), beamStart(), beamStop(),
  grab(), throwSfx(), explosion(), splash(s01), uiClick(), slowmoIn(), slowmoOut(), startMusic(), stopMusic() }
```
Toutes les fonctions doivent être sans effet (et sans erreur) tant que `unlock()` n'a pas été appelé.
