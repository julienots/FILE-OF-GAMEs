extends RefCounted
## Direction « Cyanotype » (voir DIRECTION.md) : deux encres tirées sur papier, trame d'impression,
## Archivo Black (titres, boutons) + IBM Plex Mono (texte). Polices OFL embarquées dans studio/fonts/.
const PRUSSE := Color(0.118, 0.247, 0.4)     # 1E3F66 encre principale
const PAPIER := Color(0.933, 0.914, 0.867)   # EEE9DD papier
const CIEL := Color(0.624, 0.722, 0.831)     # 9FB8D4 demi-teinte
const NUIT := Color(0.063, 0.129, 0.227)     # 10213A encre profonde
const SABLE := Color(0.788, 0.749, 0.659)    # C9BFA8 papier vieilli
const TITLE_FONT := "res://studio/fonts/ArchivoBlack.woff2"
const TEXT_FONT := "res://studio/fonts/IBMPlexMono-Regular.woff2"
const BOLD_FONT := "res://studio/fonts/IBMPlexMono-Bold.woff2"
const TRAME := """shader_type canvas_item;
uniform vec4 ink : source_color = vec4(1.0, 1.0, 1.0, 0.13);
uniform float pitch = 6.0;
uniform float radius = 1.05;
void fragment(){
	vec2 p = mod(FRAGCOORD.xy, pitch) - pitch * 0.5;
	COLOR = vec4(ink.rgb, ink.a * (1.0 - smoothstep(radius, radius + 0.8, length(p))));
}"""

static var _fonts := {}
static var _theme: Theme
static var _trame: Shader

static func font(path: String) -> Font:
	if not _fonts.has(path):
		var f: FontFile = load(path)
		# Symboles du plan (◇ ○ □) absents du sous-ensemble latin : police par défaut de Godot en secours.
		f.fallbacks = [ThemeDB.fallback_font]
		_fonts[path] = f
	return _fonts[path]

static func theme() -> Theme:
	if _theme == null:
		_theme = Theme.new()
		_theme.default_font = font(TEXT_FONT)
		_theme.default_font_size = 15
		_theme.set_font("font", "Button", font(TITLE_FONT))
	return _theme

static func trame(ink := Color(PAPIER, 0.13), pitch := 6.0) -> ShaderMaterial:
	if _trame == null:
		_trame = Shader.new()
		_trame.code = TRAME
	var m := ShaderMaterial.new()
	m.shader = _trame
	m.set_shader_parameter("ink", ink)
	m.set_shader_parameter("pitch", pitch)
	return m

static func plate(fill: Color, shadow := true) -> StyleBoxFlat:
	## Aplat d'encre sans arrondi ; l'ombre décalée imite le défaut de repérage de la risographie.
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.set_corner_radius_all(0)
	if shadow:
		sb.shadow_color = NUIT
		sb.shadow_size = 0
		sb.shadow_offset = Vector2(3, 3)
	return sb
