class_name CreatureMats
extends RefCounted
## Builds the creatures' PBR materials from the texture files next to their glb
## (the Blender 5 glTF exporter of the build venv may leave the glb without images).

const DIR := "res://models/creatures/"

static func _tex(kind: String, suffix: String) -> Texture2D:
	for ext in ["webp", "png", "jpg"]:
		var p := "%s%s_%s.%s" % [DIR, kind, suffix, ext]
		if ResourceLoader.exists(p):
			return load(p) as Texture2D
	return null

static func apply(model: Node, kind: String) -> void:
	var alb := _tex(kind, "albedo")
	if alb == null:
		return # the glb carries its own materials
	var m := StandardMaterial3D.new()
	m.albedo_texture = alb
	var nrm := _tex(kind, "normal")
	if nrm:
		m.normal_enabled = true
		m.normal_texture = nrm
	var orm := _tex(kind, "orm")
	if orm:
		m.roughness_texture = orm
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.ao_enabled = true
		m.ao_texture = orm
		m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness = 1.0
	m.metallic = 0.0
	m.metallic_specular = 0.55
	# wet skin: a soft sheen and a little subsurface-like rim
	m.rim_enabled = true
	m.rim = 0.12
	m.rim_tint = 0.6
	for n in model.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).material_override = m
