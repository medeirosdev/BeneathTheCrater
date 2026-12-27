class_name MapaAndar
extends CanvasLayer
## Mapa completo do andar (M). Pausa o jogo. Mostra as salas conhecidas e o
## que você sabe delas: corpos com itens, baús fechados, fogueira, selo,
## elevadores, eventos e patrulhas vistas. Salas secretas só depois de abertas.

const CELULA := 128.0
const COR_FUNDO := Color(0.02, 0.025, 0.04, 0.96)

var m: Node
var _tela: Control
var _fonte: Font
var _t := 0.0


func _init(mundo: Node) -> void:
	m = mundo


func _ready() -> void:
	layer = 14
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fonte = ThemeDB.fallback_font
	_tela = Control.new()
	_tela.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tela.mouse_filter = Control.MOUSE_FILTER_STOP
	_tela.draw.connect(_desenhar)
	add_child(_tela)
	visible = false


func abrir() -> void:
	visible = true
	get_tree().paused = not Rede.ativo
	Som.ui("abrir")


func fechar() -> void:
	visible = false
	get_tree().paused = false
	Som.ui("fechar")


var _capturou := false


func _process(delta: float) -> void:
	if visible:
		_t += delta
		_tela.queue_redraw()
		if not _capturou and m._acao_teste == "mapa" and not m._captura.is_empty() and _t > 1.0:
			_capturou = true
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(m._captura)
			print("Captura salva em ", m._captura)
			get_tree().quit()


func _unhandled_input(ev: InputEvent) -> void:
	if not visible:
		return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if (ev as InputEventKey).keycode in [KEY_M, KEY_ESCAPE, KEY_TAB]:
			get_viewport().set_input_as_handled()
			fechar()


func _secreta_fechada(s: Dictionary, dir: String) -> bool:
	return s.get("secretas", {}).get(dir, false) and not s.get("secretas_abertas", {}).get(dir, false)


func _conhecidas() -> Dictionary:
	var salas: Array = m.andar["salas"]
	var revelar: bool = m.andar.get("revelado", false) or m._minimapa.revelar
	var conhecidas := {}
	for s: Dictionary in salas:
		if revelar and not s.get("segredo", false):
			conhecidas[s["id"]] = true
		if s["visitada"]:
			conhecidas[s["id"]] = true
			for d: String in s["portas"]:
				var viz: int = s["portas"][d]
				if viz != -1 and not _secreta_fechada(s, d):
					conhecidas[viz] = true
	return conhecidas


func _desenhar() -> void:
	var tam := _tela.size
	_tela.draw_rect(Rect2(Vector2.ZERO, tam), COR_FUNDO)
	if m.andar.is_empty():
		return
	var salas: Array = m.andar["salas"]
	var atual: int = m.sala.def["id"]
	var conhecidas := _conhecidas()
	# enquadra as salas conhecidas
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	# girado 45° como a câmera: "para cima" no mapa = "para cima" na tela
	for id: int in conhecidas:
		var g := Vector2(salas[id]["grade"]).rotated(Minimapa.GIRO)
		mn = mn.min(g)
		mx = mx.max(g)
	var meio := (mn + mx) * 0.5
	var esc := minf(CELULA, minf((tam.x - 520) / maxf(1.0, mx.x - mn.x + 1.0), (tam.y - 260) / maxf(1.0, mx.y - mn.y + 1.0)))
	var centro := Vector2(tam.x * 0.5 - 120, tam.y * 0.5 + 20)
	var pos := func(s: Dictionary) -> Vector2:
		return centro + (Vector2(s["grade"]).rotated(Minimapa.GIRO) - meio) * esc

	# ligações
	for id: int in conhecidas:
		var s: Dictionary = salas[id]
		for d: String in ["l", "s", "n", "o"]:
			var viz: int = s["portas"][d]
			if viz == -1 or not conhecidas.has(viz) or _secreta_fechada(s, d):
				continue
			var secreta: bool = s.get("secretas", {}).get(d, false)
			var na_rota: bool = id in m._minimapa.rota_salas and viz in m._minimapa.rota_salas
			var cor_l := Color(0.6, 0.85, 1.0, 0.8) if secreta else Color(0.55, 0.6, 0.7, 0.7)
			if na_rota:
				cor_l = Color(1.0, 0.78, 0.29, 0.6 + 0.4 * sin(_t * 4.0))
			_tela.draw_line(pos.call(s), pos.call(salas[viz]), cor_l, 6.0 if na_rota else 4.0)
	# salas
	for id: int in conhecidas:
		var s: Dictionary = salas[id]
		var p: Vector2 = pos.call(s)
		var r := Vector2(s["largura"], s["profundidade"]) * esc * 0.04
		var visitada: bool = s["visitada"]
		var cor := Color("#3c4452") if visitada else Color("#1c2028")
		if s.get("escuro", false) and visitada:
			cor = Color("#20222a")
		if id == atual:
			cor = Color("#7a4a26")
		_tela.draw_set_transform(p, Minimapa.GIRO, Vector2.ONE)
		var ret := Rect2(-r, r * 2.0)
		_tela.draw_rect(ret, cor)
		_tela.draw_rect(ret, Color(1, 1, 1, 0.25) if visitada else Color(1, 1, 1, 0.1), false, 1.5)
		if id == atual:
			_tela.draw_rect(ret.grow(4), Color(1, 0.6, 0.2, 0.6 + 0.4 * sin(_t * 5.0)), false, 2.0)
			_seta_jogador(r)
		if id == m._minimapa.rota_destino:
			_tela.draw_rect(ret.grow(7), Color(1.0, 0.78, 0.29, 0.5 + 0.5 * sin(_t * 4.0)), false, 2.5)
		_tela.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		var titulo: String = s["titulo"] if visitada else "?"
		_texto_centro(titulo, p + Vector2(0, -(r.x + r.y) * 0.71 - 8), 14, Color("#e9dfc8") if visitada else Color("#6f7888"))
		_icones(s, p, r, visitada)

	# cabeçalho + legenda
	_texto("MAPA DO ANDAR %d  ·  %s" % [m._numero, m.andar.get("nome", "")], Vector2(40, 56), 32, Color("#e9dfc8"))
	_texto("M ou Esc fecha", Vector2(40, 88), 16, Color("#6f7888"))
	var itens := [
		[Color("#f07a22"), "você está aqui (seta = para onde olha)"], [Color("#ffc64a"), "rota sugerida (siga as portas douradas)"], [Color("#ffd36b"), "fogueira / acampamento"],
		[Color("#59e1ff"), "selo (guardião do andar)"], [Color("#e9dfc8"), "corda (entrada)"],
		[Color("#ff5a3a"), "seu corpo (com itens)"], [Color("#ffc65a"), "baú fechado"],
		[Color("#b98cff"), "evento (altar, fonte, prisioneiro)"], [Color("#9aa3b2"), "elevador"],
		[Color("#ffb060"), "patrulha vista"], [Color("#8fe3ff"), "passagem secreta"],
	]
	var x := tam.x - 330.0
	var y := 150.0
	_tela.draw_rect(Rect2(Vector2(x - 20, y - 34), Vector2(320, itens.size() * 30 + 40)), Color(0, 0, 0, 0.4))
	for i in itens.size():
		_tela.draw_rect(Rect2(Vector2(x, y + i * 30 - 12), Vector2(14, 14)), itens[i][0])
		_texto(itens[i][1], Vector2(x + 26, y + i * 30), 16, Color("#c8c0d8"))


## Seta do jogador dentro da sala atual (no quadro já girado da sala).
func _seta_jogador(r: Vector2) -> void:
	var eu: Vector2 = m._minimapa._pos_jogador.clamp(Vector2(-1, -1), Vector2(1, 1)) * r
	var ang: float = m._minimapa._ang_jogador
	var frente := Vector2(sin(ang), cos(ang))
	var lado := Vector2(-frente.y, frente.x)
	var pts := PackedVector2Array([eu + frente * 13.0, eu - frente * 7.0 + lado * 8.0, eu - frente * 3.0, eu - frente * 7.0 - lado * 8.0])
	_tela.draw_colored_polygon(pts, Color("#fff3dc"))
	_tela.draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0, 0, 0, 0.9), 1.5)


func _icones(s: Dictionary, p: Vector2, r: Vector2, visitada: bool) -> void:
	var marcas: Array = []
	match s["tipo"]:
		"acampamento": marcas.append(Color("#ffd36b"))
		"escada": marcas.append(Color("#59e1ff"))
		"entrada": marcas.append(Color("#e9dfc8"))
	if visitada:
		for c: Dictionary in s.get("corpos", []):
			if not (c.get("itens", []) as Array).is_empty() or c.get("almas", 0) > 0:
				marcas.append(Color("#ff5a3a"))
		for b: Dictionary in s.get("baus", []):
			if not b.get("aberto", false):
				marcas.append(Color("#ffc65a"))
		if s.get("evento", "") != "" and not s.get("evento_usado", false):
			marcas.append(Color("#b98cff"))
		if s.get("elevador", false):
			marcas.append(Color("#9aa3b2"))
	for pat: Dictionary in m.andar.get("patrulhas", []):
		if pat["sala"] == s["id"] and visitada and not (pat["nomes"] as Array).is_empty():
			marcas.append(Color("#ffb060"))
	for i in marcas.size():
		var por_linha := mini(marcas.size(), 4)
		var q := p + Vector2(-por_linha * 7.0 + (i % 4) * 14 + 2, -5 + (i / 4) * 14)
		_tela.draw_rect(Rect2(q, Vector2(10, 10)), marcas[i])


func _texto(t: String, p: Vector2, tam: int, cor: Color) -> void:
	_tela.draw_string_outline(_fonte, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 5, Color(0, 0, 0, 0.9))
	_tela.draw_string(_fonte, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cor)


func _texto_centro(t: String, p: Vector2, tam: int, cor: Color) -> void:
	var w := _fonte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	_texto(t, p - Vector2(w * 0.5, 0), tam, cor)
