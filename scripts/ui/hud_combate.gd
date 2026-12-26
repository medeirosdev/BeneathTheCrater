class_name HudCombate
extends Control
## HUD do combate desenhado à mão: vida (com rastro), postura do jogador,
## frascos, marcadores sobre os inimigos (?, !, perigo, golpe fatal, barras)
## e a barra do chefe. Lê tudo da cena de exploração (`m`) a cada quadro.

const COR_VIDA := Color("#e2502c")
const COR_VIDA_RASTRO := Color("#f6e7c8")
const COR_POSTURA := Color("#ffc64a")
const COR_POSTURA_ALTA := Color("#ff4a1f")
const COR_FUNDO := Color(0.02, 0.025, 0.04, 0.78)
const COR_BORDA := Color(1, 1, 1, 0.22)
const COR_FATAL := Color(1.0, 0.1, 0.08)
const COR_FRASCO := Color("#ff9a3c")

var m: Node
var _rastro_vida := 1.0
var _rastro_chefe := 1.0
var _vinheta: TextureRect
var _fonte: Font
var _t := 0.0


func _init(mundo: Node) -> void:
	m = mundo


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fonte = ThemeDB.fallback_font
	_vinheta = TextureRect.new()
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	grad.colors = PackedColorArray([Color(0.6, 0, 0, 0), Color(0.6, 0, 0, 0.0), Color(0.75, 0.02, 0.0, 0.85)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.05, 1.05)
	tex.width = 256
	tex.height = 256
	_vinheta.texture = tex
	_vinheta.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_vinheta.stretch_mode = TextureRect.STRETCH_SCALE
	_vinheta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vinheta.modulate.a = 0.0
	add_child(_vinheta)


func _process(delta: float) -> void:
	_t += delta
	var frac := float(m.vida) / maxf(1.0, m._vida_max())
	_rastro_vida = move_toward(_rastro_vida, frac, delta * (0.35 if _rastro_vida > frac else 3.0))
	# vinheta: clarão ao apanhar + pulso com pouca vida
	var pouca := clampf((0.35 - frac) / 0.35, 0.0, 1.0)
	var pulso := pouca * (0.35 + 0.25 * sin(_t * 5.0))
	_vinheta.modulate.a = clampf(maxf(m.vinheta, pulso), 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	if m.sala == null or m.jogador == null:
		return
	_marcadores()
	_paineis()
	_barra_vida()
	_postura_jogador()
	_frascos()
	_chefe()


# --- Jogador ----------------------------------------------------------------------

## Fundos suaves que agrupam a informação (canto de cima e canto de baixo).
func _paineis() -> void:
	var cima := Rect2(Vector2(22, 14), Vector2(380, 92))
	_painel(cima)
	var baixo := Rect2(Vector2(22, size.y - 324), Vector2(470, 286))
	_painel(baixo)


func _painel(r: Rect2) -> void:
	draw_rect(r, Color(0.015, 0.02, 0.035, 0.42))
	draw_line(r.position, r.position + Vector2(0, r.size.y), Color(1.0, 0.55, 0.2, 0.55), 3.0)
	draw_line(r.position + Vector2(0, r.size.y), r.end, Color(1, 1, 1, 0.06), 1.0)


func _barra_vida() -> void:
	var vmax: int = m._vida_max()
	var largura := clampf(34.0 * vmax, 240.0, 640.0)
	var pos := Vector2(40, size.y - 112)
	var alt := 18.0
	var frac := float(m.vida) / maxf(1.0, vmax)
	_caixa(Rect2(pos - Vector2(3, 3), Vector2(largura + 6, alt + 6)))
	draw_rect(Rect2(pos, Vector2(largura * _rastro_vida, alt)), COR_VIDA_RASTRO * Color(1, 1, 1, 0.75))
	var cor := COR_VIDA
	if frac < 0.3:
		cor = cor.lerp(Color(1, 0.9, 0.8), 0.25 + 0.25 * sin(_t * 8.0))
	draw_rect(Rect2(pos, Vector2(largura * frac, alt)), cor)
	draw_rect(Rect2(pos, Vector2(largura * frac, alt * 0.35)), Color(1, 1, 1, 0.18))
	# marcas de cada ponto de vida
	for i in range(1, vmax):
		var x := pos.x + largura * float(i) / vmax
		draw_line(Vector2(x, pos.y + alt * 0.55), Vector2(x, pos.y + alt), Color(0, 0, 0, 0.45), 1.0)
	_texto("VIDA", pos + Vector2(0, -8), 14, Color("#b9c0cc"))
	_texto("%d / %d" % [m.vida, vmax], pos + Vector2(largura + 14, alt - 2), 17, Color("#f1e6cc"))


func _postura_jogador() -> void:
	var p: float = m.postura / 100.0
	if p <= 0.01 and m.cambaleio <= 0.0:
		return
	var largura := 460.0
	var centro := Vector2(size.x * 0.5, size.y - 150)
	var alt := 10.0
	_caixa(Rect2(centro - Vector2(largura * 0.5 + 3, 3), Vector2(largura + 6, alt + 6)))
	var cor := COR_POSTURA.lerp(COR_POSTURA_ALTA, clampf((p - 0.5) / 0.5, 0.0, 1.0))
	if p > 0.8:
		cor = cor.lerp(Color.WHITE, 0.3 + 0.3 * sin(_t * 18.0))
	var meia := largura * 0.5 * p
	draw_rect(Rect2(Vector2(centro.x - meia, centro.y), Vector2(meia * 2.0, alt)), cor)
	draw_rect(Rect2(Vector2(centro.x - 2, centro.y - 4), Vector2(4, alt + 8)), Color(1, 1, 1, 0.5))
	if m.cambaleio > 0.0:
		_texto_centro("GUARDA QUEBRADA", Vector2(centro.x, centro.y - 14), 20, COR_POSTURA_ALTA)


func _frascos() -> void:
	var pos := Vector2(40, size.y - 76)
	for i in m.frascos_max():
		var cheio: bool = i < m.frascos
		var base := pos + Vector2(i * 30, 0)
		var corpo := Rect2(base + Vector2(0, 10), Vector2(22, 24))
		var gargalo := Rect2(base + Vector2(7, 2), Vector2(8, 9))
		if cheio:
			draw_rect(corpo, COR_FRASCO)
			draw_rect(Rect2(corpo.position, Vector2(corpo.size.x, 7)), Color(1, 0.85, 0.5, 0.6))
			draw_rect(gargalo, Color("#c9a77a"))
		draw_rect(corpo, Color(1, 1, 1, 0.55 if cheio else 0.25), false, 2.0)
		draw_rect(gargalo, Color(1, 1, 1, 0.55 if cheio else 0.25), false, 2.0)
	_texto("[R] frasco  %d/%d" % [m.frascos, m.frascos_max()], pos + Vector2(m.frascos_max() * 30 + 10, 28), 16, Color("#b9c0cc"))


# --- Inimigos ---------------------------------------------------------------------

func _marcadores() -> void:
	var cam: Camera3D = m._camera
	for e in m.sala.inimigos:
		if not e.has("perfil"):
			continue
		var rig: RigVoxel = e["rig"]
		if not rig.visible:
			continue
		var alt := 2.5 if e["grupo"] == "Golens" else 1.8
		var topo := rig.global_position + Vector3(0, alt, 0)
		if cam.is_position_behind(topo):
			continue
		var p := cam.unproject_position(topo)
		var peito := cam.unproject_position(rig.global_position + Vector3(0, alt * 0.55, 0))
		var dist: float = m._dist_chao(rig.position)
		# golpe fatal possível (furtivo ou postura quebrada)
		if m.ia.pode_fatal(e) and dist < 2.4:
			var pulso := 0.7 + 0.3 * sin(_t * 10.0)
			draw_circle(peito, 15.0 * pulso, Color(COR_FATAL.r, COR_FATAL.g, COR_FATAL.b, 0.35))
			draw_circle(peito, 8.0, COR_FATAL)
			draw_arc(peito, 20.0, 0, TAU, 32, Color(1, 0.4, 0.3, 0.8), 2.0)
		elif e["atordoado_t"] > 0.0:
			draw_circle(peito, 7.0, Color(COR_FATAL.r, COR_FATAL.g, COR_FATAL.b, 0.6))
		# perigo: símbolo vermelho grande
		if e["perigo_vis"]:
			var c := p + Vector2(0, -34)
			var r := 17.0 + 3.0 * sin(_t * 20.0)
			var losango := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
			draw_colored_polygon(losango, Color(0.75, 0.02, 0.0, 0.9))
			draw_polyline(losango + PackedVector2Array([c + Vector2(0, -r)]), Color(1, 0.6, 0.4), 2.0)
			_texto_centro("!", c + Vector2(0, 8), 24, Color.WHITE)
		match e["estado_ia"]:
			"suspeito":
				var s: float = e["suspeita"]
				draw_arc(p + Vector2(0, -16), 13.0, -PI * 0.5, -PI * 0.5 + TAU * s, 24, Color(1, 0.82, 0.3, 0.9), 3.0)
				_texto_centro("?", p + Vector2(0, -8), 20, Color(1, 0.85, 0.4, 0.5 + 0.5 * s))
			"dormindo":
				pass
			"combate":
				if e["alerta_t"] > 0.0 and not e["perigo_vis"]:
					_texto_centro("!", p + Vector2(0, -12), 30, Color(1, 0.25, 0.15))
				if not e["chefe"]:
					_barras_inimigo(e, p)


func _barras_inimigo(e: Dictionary, p: Vector2) -> void:
	var largura := 80.0
	if e.get("afixo", "") != "":
		largura = 110.0
		var ca: Color = m.ia.cor_afixo(e)
		_texto_centro("★ " + String(e["titulo"]), p + Vector2(0, -8), 15, ca.lerp(Color.WHITE, 0.3))
	if e.get("furia", false):
		_texto_centro("FÚRIA", p + Vector2(0, 30), 12, Color(1, 0.35, 0.2, 0.6 + 0.4 * sin(_t * 9.0)))
	var hp := float(e["hp"]) / maxf(1.0, e["hp_max"])
	var r := Rect2(p + Vector2(-largura * 0.5, 0), Vector2(largura, 6))
	draw_rect(r.grow(2), COR_FUNDO)
	draw_rect(Rect2(r.position, Vector2(largura * hp, 6)), Color("#d23a2a"))
	var post := float(e["postura"]) / maxf(1.0, e["postura_max"])
	if post > 0.01 or e["atordoado_t"] > 0.0:
		var cor := COR_POSTURA.lerp(COR_POSTURA_ALTA, clampf((post - 0.5) / 0.5, 0.0, 1.0))
		if e["atordoado_t"] > 0.0:
			cor = COR_FATAL
			post = 1.0
		var meia := largura * 0.5 * post
		var y := p.y + 10
		draw_rect(Rect2(Vector2(p.x - largura * 0.5 - 2, y - 2), Vector2(largura + 4, 8)), COR_FUNDO)
		draw_rect(Rect2(Vector2(p.x - meia, y), Vector2(meia * 2.0, 4)), cor)


func _chefe() -> void:
	var e: Dictionary = m.ia.chefe_ativo()
	if e.is_empty():
		return
	var largura := minf(760.0, size.x * 0.5)
	var x0 := (size.x - largura) * 0.5
	var y0 := size.y - 210.0
	var hp := float(e["hp"]) / maxf(1.0, e["hp_max"])
	_rastro_chefe = move_toward(_rastro_chefe, hp, get_process_delta_time() * 0.3)
	_texto(String(e["titulo"]).to_upper() + "  ·  " + String(e.get("subtitulo", "GUARDIÃO DO SELO")), Vector2(x0, y0 - 10), 20, Color("#f1e6cc"))
	_caixa(Rect2(Vector2(x0 - 3, y0 - 3), Vector2(largura + 6, 20)))
	draw_rect(Rect2(Vector2(x0, y0), Vector2(largura * _rastro_chefe, 14)), COR_VIDA_RASTRO * Color(1, 1, 1, 0.7))
	draw_rect(Rect2(Vector2(x0, y0), Vector2(largura * hp, 14)), Color("#c2281c"))
	var post := float(e["postura"]) / maxf(1.0, e["postura_max"])
	if e["atordoado_t"] > 0.0:
		post = 1.0
	if post > 0.01:
		var meia := largura * 0.35 * post
		var cx := size.x * 0.5
		var cor := COR_POSTURA.lerp(COR_POSTURA_ALTA, clampf((post - 0.5) / 0.5, 0.0, 1.0))
		draw_rect(Rect2(Vector2(cx - largura * 0.35 - 3, y0 + 22), Vector2(largura * 0.7 + 6, 12)), COR_FUNDO)
		draw_rect(Rect2(Vector2(cx - meia, y0 + 25), Vector2(meia * 2.0, 6)), cor)


# --- Ajudantes --------------------------------------------------------------------

func _caixa(r: Rect2) -> void:
	draw_rect(r, COR_FUNDO)
	draw_rect(r, COR_BORDA, false, 1.0)


func _texto(t: String, pos: Vector2, tam: int, cor: Color) -> void:
	draw_string_outline(_fonte, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 6, Color(0, 0, 0, 0.85))
	draw_string(_fonte, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cor)


func _texto_centro(t: String, pos: Vector2, tam: int, cor: Color) -> void:
	var w := _fonte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	_texto(t, pos - Vector2(w * 0.5, 0), tam, cor)
