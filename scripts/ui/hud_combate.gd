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
var _fonte_rotulo: Font
var _sombra_canto: GradientTexture2D
var _t := 0.0


func _init(mundo: Node) -> void:
	m = mundo


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fonte = EstiloUI.fonte("ui")
	_fonte_rotulo = EstiloUI.fonte_espacada()
	_sombra_canto = _gradiente_canto()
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
	_folego()
	_mira_arco()
	_postura_jogador()
	_frascos()
	_cinto()
	_buffs()
	_chefe()


# --- Jogador ----------------------------------------------------------------------

## Fundos suaves que agrupam a informação (canto de cima e canto de baixo).
func _paineis() -> void:
	# escurece suave os cantos onde fica a informação (sem caixas duras)
	draw_texture_rect(_sombra_canto, Rect2(Vector2(-260, -220), Vector2(900, 520)), false)
	draw_texture_rect(_sombra_canto, Rect2(Vector2(-300, size.y - 420), Vector2(1100, 720)), false)


func _gradiente_canto() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([Color(0.01, 0.012, 0.02, 0.62), Color(0.01, 0.012, 0.02, 0.3), Color(0.01, 0.012, 0.02, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 128
	tex.height = 128
	return tex


## Barra com moldura arredondada, preenchimento com brilho no topo e rastro.
func _barra(r: Rect2, frac: float, cor: Color, rastro := -1.0, cor_rastro := Color(1, 1, 1, 0.5)) -> void:
	var moldura := StyleBoxFlat.new()
	moldura.bg_color = Color(0.02, 0.02, 0.03, 0.8)
	moldura.border_color = Color(1.0, 0.85, 0.65, 0.22)
	moldura.set_border_width_all(1)
	moldura.set_corner_radius_all(int(r.size.y * 0.5) + 2)
	moldura.shadow_color = Color(0, 0, 0, 0.5)
	moldura.shadow_size = 4
	draw_style_box(moldura, r.grow(3))
	if rastro > frac:
		_preencher(Rect2(r.position, Vector2(r.size.x * rastro, r.size.y)), cor_rastro)
	if frac > 0.0:
		_preencher(Rect2(r.position, Vector2(r.size.x * frac, r.size.y)), cor)
		draw_rect(Rect2(r.position + Vector2(2, 1), Vector2(maxf(0.0, r.size.x * frac - 4), r.size.y * 0.32)), Color(1, 1, 1, 0.16))


func _preencher(r: Rect2, cor: Color) -> void:
	var s := StyleBoxFlat.new()
	s.bg_color = cor
	s.set_corner_radius_all(int(r.size.y * 0.5))
	draw_style_box(s, r)


func _rotulo_pequeno(t: String, pos: Vector2, cor := Color("#a9b0bd")) -> void:
	draw_string_outline(_fonte_rotulo, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 5, Color(0, 0, 0, 0.8))
	draw_string(_fonte_rotulo, pos, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, cor)


func _painel(r: Rect2) -> void:
	draw_rect(r, Color(0.015, 0.02, 0.035, 0.42))
	draw_line(r.position, r.position + Vector2(0, r.size.y), Color(1.0, 0.55, 0.2, 0.55), 3.0)
	draw_line(r.position + Vector2(0, r.size.y), r.end, Color(1, 1, 1, 0.06), 1.0)


func _barra_vida() -> void:
	var vmax: int = m._vida_max()
	var largura := clampf(30.0 * vmax, 260.0, 620.0)
	var pos := Vector2(44, size.y - 112)
	var alt := 16.0
	var frac := float(m.vida) / maxf(1.0, vmax)
	var cor := COR_VIDA
	if frac < 0.3:
		cor = cor.lerp(Color(1, 0.85, 0.75), 0.2 + 0.2 * sin(_t * 8.0))
	_barra(Rect2(pos, Vector2(largura, alt)), frac, cor, _rastro_vida, COR_VIDA_RASTRO * Color(1, 1, 1, 0.55))
	# marcas de cada ponto de vida
	for i in range(1, vmax):
		var x := pos.x + largura * float(i) / vmax
		draw_line(Vector2(x, pos.y + 3), Vector2(x, pos.y + alt - 3), Color(0, 0, 0, 0.35), 1.0)
	_rotulo_pequeno("VIDA", pos + Vector2(2, -9))
	_texto("%d" % m.vida, pos + Vector2(largura + 14, alt), 22, Color("#f6ecd6"))
	_texto("/ %d" % vmax, pos + Vector2(largura + 14 + _fonte.get_string_size("%d" % m.vida, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 6, alt), 15, Color("#8d95a3"))


## Fôlego: barra fina embaixo da vida. Pisca vermelho ao tentar agir sem.
func _folego() -> void:
	var f: float = m.folego / m.FOLEGO_MAX
	var pos := Vector2(44, size.y - 84)
	var largura := 220.0
	var alt := 6.0
	var cor := Color("#a6dd74").lerp(Color("#e8d27a"), clampf((0.5 - f) / 0.5, 0.0, 1.0))
	if f <= 0.01 or m.folego_falta_t > 0.0:
		cor = Color("#ff5a3c").lerp(Color("#ffb08a"), 0.5 + 0.5 * sin(_t * 22.0))
	_barra(Rect2(pos, Vector2(largura, alt)), f, cor)
	if m.folego_falta_t > 0.0:
		_texto("SEM FÔLEGO", pos + Vector2(largura + 12, alt), 14, Color("#ff8a6a"))


## Mira do arco no cursor: o arco enche com a puxada; o círculo é o tamanho
## do balanço (quanto menor, mais certeiro). Vermelho = braço cansado.
func _mira_arco() -> void:
	if not m.puxando:
		return
	var c := get_viewport().get_mouse_position()
	var p: float = m.puxada
	var cansa: float = m.fadiga_arco
	var raio := 10.0 + 60.0 * absf(m.desvio_mira) + 26.0 * pow(1.0 - p, 1.5)
	var cor := Color(0.95, 0.9, 0.75).lerp(Color("#ffc64a"), p).lerp(Color("#ff4a30"), cansa)
	var perfeito: bool = p >= 1.0 and cansa <= 0.0 and m._segurando_max < 0.7
	if perfeito:
		cor = Color(1.0, 0.97, 0.7).lerp(Color.WHITE, 0.5 + 0.5 * sin(_t * 30.0))
	draw_arc(c, raio, 0.0, TAU, 40, Color(cor.r, cor.g, cor.b, 0.35), 1.5)
	draw_arc(c, raio + 6.0, -PI * 0.5, -PI * 0.5 + TAU * p, 40, cor, 3.0)
	draw_line(c - Vector2(4, 0), c + Vector2(4, 0), cor, 1.5)
	draw_line(c - Vector2(0, 4), c + Vector2(0, 4), cor, 1.5)
	if perfeito:
		_texto_centro("SOLTE!", c + Vector2(0, -raio - 16), 16, cor)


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
	var pos := Vector2(44, size.y - 66)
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


const NOMES_BUFF := {
	"oleo": ["Óleo de brasa", Color("#ff8a2a")], "amolar": ["Afiada", Color("#8fc8ff")],
	"ferro": ["Pele de ferro", Color("#c3ccd6")], "eco": ["Eco", Color("#d7a6ff")],
	"sinal": ["Sinalizador", Color("#ffd27a")], "bandagem": ["Bandagem", Color("#ff9a8a")],
}


## Barra de atalhos: 6 espaços (teclas 1..6) com consumíveis, armas e escudos.
func _cinto() -> void:
	var lado := 46.0
	var pos := Vector2(300, size.y - 86)
	var mao: Dictionary = m.bolsa.equipado["bolso"]
	var escudo: Dictionary = m.bolsa.equipado["escudo"]
	for i in Bolsa.ATALHOS:
		var r := Rect2(pos + Vector2(i * (lado + 6), 0), Vector2(lado, lado))
		var it: Dictionary = m.bolsa.atalhos[i] if i < m.bolsa.atalhos.size() else {}
		draw_rect(r, Color(0, 0, 0, 0.55))
		if it.is_empty():
			draw_rect(r, Color(1, 1, 1, 0.13), false, 1.5)
		else:
			var cor := Itens.cor_raridade(it["raridade"])
			var em_uso: bool = (is_same(it, mao) and m._usando_arma()) or is_same(it, escudo)
			draw_rect(r, Color(cor.r * 0.18, cor.g * 0.18, cor.b * 0.18, 0.85))
			var tex := Icones.de(it)
			if tex:
				draw_texture_rect(tex, r.grow(-3), false)
			if em_uso:
				draw_rect(r.grow(2), Color(1, 0.62, 0.2, 0.95), false, 2.5)
			else:
				draw_rect(r, Color(cor.r, cor.g, cor.b, 0.75), false, 1.5)
			if Itens.categoria(it) == "consumivel":
				_texto("%d" % it["cargas"], r.position + Vector2(lado - 14, lado - 4), 15, Color("#fff1d6"))
		_texto(str(i + 1), r.position + Vector2(4, 14), 13, Color(1, 0.8, 0.5, 0.95))


## Efeitos ativos (consumíveis) com o tempo que falta.
func _buffs() -> void:
	var x := 92.0
	var y: float = size.y - 124
	for k: String in m._buffs:
		if not NOMES_BUFF.has(k):
			continue
		var info: Array = NOMES_BUFF[k]
		var t := "%s %ds" % [info[0], ceili(m._buffs[k])]
		var w := _fonte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 12
		var cor: Color = info[1]
		draw_rect(Rect2(Vector2(x, y - 16), Vector2(w, 20)), Color(cor.r * 0.2, cor.g * 0.2, cor.b * 0.2, 0.75))
		draw_rect(Rect2(Vector2(x, y - 16), Vector2(3, 20)), cor)
		_texto(t, Vector2(x + 7, y), 14, cor.lightened(0.3))
		x += w + 6


# --- Inimigos ---------------------------------------------------------------------

func _marcadores() -> void:
	var cam: Camera3D = m._camera
	for e in m.sala.inimigos:
		if not e.has("perfil"):
			continue
		var rig: RigVoxel = e["rig"]
		if not rig.visible or not m.inimigo_visivel(e):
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
		# só o afixo: nome de criatura comum fica para o bestiário
		_texto_centro("★ " + String(IAInimigos.AFIXOS[e["afixo"]]["nome"]), p + Vector2(0, -8), 15, ca.lerp(Color.WHITE, 0.3))
	if e.get("furia", false):
		_texto_centro("FÚRIA", p + Vector2(0, 30), 12, Color(1, 0.35, 0.2, 0.6 + 0.4 * sin(_t * 9.0)))
	var teme: String = m.ideias.fraqueza_revelada(e["nome"])
	if teme != "":
		_texto_centro("teme " + teme, p + Vector2(0, 20), 12, m.ideias.cor_fraqueza(e["nome"]))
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
	for limiar: float in e["perfil"].get("fases", []):
		var x := x0 + largura * limiar
		draw_line(Vector2(x, y0 - 4), Vector2(x, y0 + 18), Color(1, 0.85, 0.5, 0.9), 2.0)
	if e.get("fase_chefe", 1) > 1:
		_texto("FASE %d" % e["fase_chefe"], Vector2(x0 + largura - 70, y0 - 10), 16, Color(1, 0.45, 0.3))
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
