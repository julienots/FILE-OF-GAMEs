extends RefCounted
## La boucle du rond-point.
## Les deux couloirs de haies (sortie à l'est, entrée à l'ouest) sont construits par la même
## fonction, décalés de LOOP_OFFSET sur X. Le raccord se fait au creux du virage, là où les haies
## masquent la vue dans les deux sens. Une simple translation : la caméra, la marche et le son
## ne voient aucune coupure, et l'on peut faire demi-tour au milieu autant de fois qu'on veut.
const Tuning = preload("res://ciel/core/tuning.gd")

const EXIT_PLANE := Tuning.LOOP_EXIT_PLANE                    # x = 80
const ENTRY_PLANE := Tuning.LOOP_EXIT_PLANE - Tuning.LOOP_OFFSET  # x = -90

## Renvoie le déplacement à appliquer (Vector3.ZERO si aucun).
static func wrap_offset(p: Vector3) -> Vector3:
	if p.x > EXIT_PLANE:
		return Vector3(-Tuning.LOOP_OFFSET, 0, 0)
	if p.x < ENTRY_PLANE:
		return Vector3(Tuning.LOOP_OFFSET, 0, 0)
	return Vector3.ZERO

## Sens de la traversée : +1 sortie → entrée (on « revient » au rond-point), -1 l'inverse.
static func direction(offset: Vector3) -> int:
	if offset.x < 0.0:
		return 1
	if offset.x > 0.0:
		return -1
	return 0
