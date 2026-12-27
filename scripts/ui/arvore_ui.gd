class_name ArvoreUI
extends CanvasLayer
## Tela da árvore passiva (K). Pausa o jogo. Arrastar move, roda dá zoom,
## clique num nó disponível gasta almas e o desperta.

signal fechou

const COR_FUNDO := Color("#06050a")
const COR_OURO := Color("#ffcf6a")
const COR_TRAVADO := Color("#3a3644")

var m: Node
var _tela: Control
var _pan := Vector2.ZERO
var _zoom := 0.8
var _arrastando := false
var _moveu := 0.0
var _hover := -1
var _estrelas: PackedVector2Array
var _t := 0.0
var _fonte: Font
var _negado_t := 0.0
var _rotulos_regiao: Dictionary = {}
## Caminho (ids não despertos, em ordem) até o nó sob o mouse.
var _caminho: Array[int] = []
var _custo_caminho := 0
## Nós despertos nesta abertura (Backspace desfaz o último).
var _sessao: Array[int] = []
var _zoom_alvo := 0.8
var _pan_alvo := Vector2.ZERO
var _aberta_t := 0.0
var _capturou := false
var _chaves_tecla := {}


func _init(mundo: Node) -> void:
	m = mundo


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fonte = ThemeDB.fallback_font
	_tela = Control.new()
	_tela.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tela.mouse_filter = Control.MOUSE_FILTER_STOP
	_tela.draw.connect(_desenhar)
	_tela.gui_input.connect(_entrada)
	add_child(_tela)
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 260:
		_estrelas.append(Vector2(rng.randf(), rng.randf()))
	visible = false


func abrir() -> void:
	visible = true
	get_tree().paused = not Rede.ativo
	_sessao.clear()
	_caminho.clear()
	_aberta_t = 0.0
	_capturou = false
	_centralizar(true)
	_calcular_rotulos()
	Som.tocar("titulo", null, -10.0, 1.4, 0.0)
	Som.ui("abrir")


func fechar() -> void:
	visible = false
	get_tree().paused = false
	Som.ui("fechar")
	fechou.emit()


func _calcular_rotulos() -> void:
	_rotulos_regiao.clear()
	var somas := {}
	for no: Dictionary in m.arvore["nos"]:
		if no["regiao"] == "" or no["tipo"] != "chave":
			continue
		somas[no["regiao"]] = no["pos"]
	for reg: String in somas:
		_rotulos_regiao[reg] = somas[reg] * 1.12


## Centraliza na fronteira dos nós despertos.
func _centralizar(instantaneo := false) -> void:
	var soma := Vector2.ZERO
	var n := 0
	for id: int in m.alocados:
		soma += m.arvore["nos"][id]["pos"]
		n += 1
	_pan_alvo = -soma / maxf(1.0, n)
	_zoom_alvo = 0.75
	if instantaneo:
		_pan = _pan_alvo
		_zoom = _zoom_alvo


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	_aberta_t += delta
	# teclado: WASD / setas movem
	var mov := Vector2.ZERO
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): mov.x += 1
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): mov.x -= 1
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): mov.y += 1
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): mov.y -= 1
	if mov != Vector2.ZERO:
		_pan_alvo += mov * delta * 700.0 / _zoom
	_pan = _pan.lerp(_pan_alvo, minf(1.0, delta * 12.0))
	_zoom = lerpf(_zoom, _zoom_alvo, minf(1.0, delta * 12.0))
	# captura de teste (o jogo está pausado, então quem salva é a árvore)
	if not _capturou and m._acao_teste == "arvore" and not m._captura.is_empty() and _aberta_t > 1.2:
		_capturou = true
		if _caminho.is_empty():
			_hover = _alvo_demo()
			_atualizar_caminho()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(m._captura)
		print("Captura salva em ", m._captura)
		get_tree().quit()
	_negado_t = maxf(0.0, _negado_t - delta)
	_tela.queue_redraw()


func _unhandled_input(evento: InputEvent) -> void:
	if not visible:
		return
	if evento is InputEventKey and evento.pressed and not evento.echo:
		var k := (evento as InputEventKey).keycode
		if k in [KEY_ESCAPE, KEY_K, KEY_P, KEY_TAB]:
			get_viewport().set_input_as_handled()
			fechar()
		elif k == KEY_H or k == KEY_SPACE:
			_centralizar()
		elif k == KEY_BACKSPACE or (k == KEY_Z and (evento as InputEventKey).ctrl_pressed):
			_desfazer()
		elif k in [KEY_EQUAL, KEY_PLUS, KEY_KP_ADD]:
			_zoom_alvo = clampf(_zoom_alvo * 1.2, 0.3, 2.2)
		elif k in [KEY_MINUS, KEY_KP_SUBTRACT]:
			_zoom_alvo = clampf(_zoom_alvo / 1.2, 0.3, 2.2)


func _para_tela(p: Vector2) -> Vector2:
	return _tela.size * 0.5 + (p + _pan) * _zoom


func _raio(no: Dictionary) -> float:
	var base: float = {"pequeno": 7.0, "notavel": 15.0, "chave": 22.0, "inicio": 18.0}[no["tipo"]]
	return base * clampf(_zoom, 0.55, 1.6)


func _entrada(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom_em(mb.position, 1.12)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom_em(mb.position, 1.0 / 1.12)
		elif mb.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if mb.pressed:
				_arrastando = true
				_moveu = 0.0
			else:
				_arrastando = false
				if mb.button_index == MOUSE_BUTTON_LEFT and _moveu < 6.0 and _hover >= 0:
					_clicar(_hover)
	elif ev is InputEventMouseMotion:
		var mm := ev as InputEventMouseMotion
		if _arrastando:
			_pan += mm.relative / _zoom
			_pan_alvo = _pan
			_moveu += mm.relative.length()
		var antes := _hover
		_hover = _no_em(mm.position)
		if _hover != antes:
			_atualizar_caminho()
			if _hover >= 0:
				Som.ui("mover")


func _zoom_em(ponto: Vector2, fator: float) -> void:
	var antes := (ponto - _tela.size * 0.5) / _zoom - _pan
	_zoom = clampf(_zoom * fator, 0.3, 2.2)
	_zoom_alvo = _zoom
	_pan = (ponto - _tela.size * 0.5) / _zoom - antes
	_pan_alvo = _pan


func _no_em(p: Vector2) -> int:
	var melhor := -1
	var menor := INF
	for no: Dictionary in m.arvore["nos"]:
		var d := _para_tela(no["pos"]).distance_to(p)
		if d < _raio(no) + 5.0 and d < menor:
			menor = d
			melhor = no["id"]
	return melhor


func _clicar(id: int) -> void:
	_atualizar_caminho()
	if _caminho.is_empty() or m.almas < _custo_caminho:
		_negado_t = 0.6
		Som.ui("nao")
		return
	for passo: int in _caminho:
		if m.despertar_passiva(passo) != "ok":
			break
		_sessao.append(passo)
	_atualizar_caminho()


func _desfazer() -> void:
	if _sessao.is_empty():
		Som.ui("nao")
		return
	m.desfazer_passiva(_sessao.pop_back())
	Som.ui("fechar")
	_atualizar_caminho()


## Menor caminho (BFS) dos nós despertos até `_hover`, só por nós não despertos.
func _atualizar_caminho() -> void:
	_caminho.clear()
	_custo_caminho = 0
	if _hover < 0 or m.alocados.has(_hover):
		return
	var viz: Dictionary = m.arvore["viz"]
	var veio := {}
	var fila: Array[int] = []
	for id: int in m.alocados:
		veio[id] = -1
		fila.append(id)
	var achou := false
	while not fila.is_empty() and not achou:
		var a: int = fila.pop_front()
		for b: int in viz[a]:
			if veio.has(b):
				continue
			veio[b] = a
			if b == _hover:
				achou = true
				break
			fila.append(b)
	if not achou:
		return
	var atual := _hover
	while not m.alocados.has(atual):
		_caminho.push_front(atual)
		atual = veio[atual]
	var n: int = m.alocados.size() - 1
	for i in _caminho.size():
		_custo_caminho += 4 + 2 * (n + i)


## Para a captura de teste: um notável perto do centro.
func _alvo_demo() -> int:
	var melhor := -1
	var menor := INF
	for no: Dictionary in m.arvore["nos"]:
		if no["tipo"] == "notavel" and not m.alocados.has(no["id"]):
			var d: float = (no["pos"] as Vector2).length()
			if d < menor:
				menor = d
				melhor = no["id"]
	return melhor


# --- Desenho ----------------------------------------------------------------------

func _desenhar() -> void:
	var tam := _tela.size
	_tela.draw_rect(Rect2(Vector2.ZERO, tam), COR_FUNDO)
	for e in _estrelas:
		var p := Vector2(e.x * tam.x, e.y * tam.y) + _pan * 0.05
		p = Vector2(fposmod(p.x, tam.x), fposmod(p.y, tam.y))
		_tela.draw_circle(p, 1.0 + fposmod(e.x * 97.0, 1.2), Color(0.6, 0.65, 0.9, 0.25 + 0.2 * sin(_t * 1.5 + e.y * 30.0)))
	# halo no centro da árvore
	var centro := _para_tela(Vector2.ZERO)
	for i in 6:
		_tela.draw_circle(centro, (260 - i * 40) * _zoom, Color(0.45, 0.25, 0.7, 0.025))
	var arv: Dictionary = m.arvore
	var aloc: Dictionary = m.alocados
	var nos: Array = arv["nos"]
	# rótulos das regiões
	for reg: String in _rotulos_regiao:
		var info: Dictionary = ArvorePassiva.REGIOES[reg]
		var c: Color = info["cor"]
		_texto_centro(String(info["nome"]).to_upper(), _para_tela(_rotulos_regiao[reg]), int(clampf(22 * _zoom, 12, 30)), Color(c.r, c.g, c.b, 0.55))
	# arestas
	for ar: Array in arv["arestas"]:
		var a: Dictionary = nos[ar[0]]
		var b: Dictionary = nos[ar[1]]
		var pa := _para_tela(a["pos"])
		var pb := _para_tela(b["pos"])
		if not Rect2(Vector2(-50, -50), tam + Vector2(100, 100)).has_point(pa) and not Rect2(Vector2(-50, -50), tam + Vector2(100, 100)).has_point(pb):
			continue
		var ta := aloc.has(a["id"])
		var tb := aloc.has(b["id"])
		if ta and tb:
			_tela.draw_line(pa, pb, COR_OURO, 3.5 * clampf(_zoom, 0.6, 1.4), true)
		elif ta or tb:
			var reg: String = b["regiao"] if ta else a["regiao"]
			var c: Color = ArvorePassiva.REGIOES[reg]["cor"] if reg != "" else COR_OURO
			_tela.draw_line(pa, pb, Color(c.r, c.g, c.b, 0.55 + 0.2 * sin(_t * 4.0)), 2.5, true)
		else:
			_tela.draw_line(pa, pb, COR_TRAVADO, 1.6, true)
	# caminho previsto até o nó sob o mouse
	if not _caminho.is_empty():
		var pode: bool = m.almas >= _custo_caminho
		var cor_c := Color(0.85, 0.65, 1.0) if pode else Color(1.0, 0.4, 0.35)
		var anterior := -1
		for id: int in _caminho:
			if anterior == -1:
				for v: int in arv["viz"][id]:
					if aloc.has(v):
						anterior = v
						break
			if anterior >= 0:
				_tela.draw_line(_para_tela(nos[anterior]["pos"]), _para_tela(nos[id]["pos"]), Color(cor_c.r, cor_c.g, cor_c.b, 0.6 + 0.3 * sin(_t * 6.0)), 4.0, true)
			anterior = id
	# nós
	var custo := ArvorePassiva.custo(aloc)
	for no: Dictionary in nos:
		var p := _para_tela(no["pos"])
		if not Rect2(Vector2(-40, -40), tam + Vector2(80, 80)).has_point(p):
			continue
		var r := _raio(no)
		var cor: Color = ArvorePassiva.REGIOES[no["regiao"]]["cor"] if no["regiao"] != "" else COR_OURO
		var desperto := aloc.has(no["id"])
		var livre := ArvorePassiva.disponivel(arv, aloc, no["id"])
		var hover: bool = no["id"] == _hover
		if no["tipo"] in ["notavel", "chave", "inicio"]:
			_tela.draw_circle(p, r * 1.7, Color(cor.r, cor.g, cor.b, 0.12 if desperto else 0.05))
		if desperto:
			_tela.draw_circle(p, r, cor.lerp(Color.WHITE, 0.25))
			_tela.draw_arc(p, r + 2.0, 0, TAU, 32, COR_OURO, 3.0, true)
		elif livre:
			var pulso := 0.6 + 0.4 * sin(_t * 5.0)
			_tela.draw_circle(p, r, Color(0.08, 0.07, 0.11))
			var pode: bool = m.almas >= custo
			_tela.draw_arc(p, r + 1.5, 0, TAU, 32, Color(cor.r, cor.g, cor.b, pulso if pode else 0.45), 3.0, true)
		else:
			_tela.draw_circle(p, r, Color(0.09, 0.085, 0.12))
			_tela.draw_arc(p, r, 0, TAU, 24, Color(cor.r, cor.g, cor.b, 0.28), 1.5, true)
		if no["tipo"] == "chave":
			_tela.draw_arc(p, r + 6.0, 0, TAU, 8, Color(cor.r, cor.g, cor.b, 0.8 if desperto else 0.4), 2.0, true)
		if no["tipo"] == "inicio":
			_tela.draw_arc(p, r + 6.0, 0, TAU, 32, COR_OURO, 2.0, true)
		if hover:
			_tela.draw_arc(p, r + 5.0, 0, TAU, 32, Color.WHITE, 2.0, true)
		elif _caminho.has(no["id"]):
			_tela.draw_arc(p, r + 4.0, 0, TAU, 24, Color(0.85, 0.65, 1.0, 0.8), 2.0, true)
	_cabecalho(custo)
	_painel_bonus()
	_legenda()
	_minimapa()
	if _hover >= 0:
		_tooltip(nos[_hover], custo)


func _cabecalho(custo: int) -> void:
	var tam := _tela.size
	_tela.draw_rect(Rect2(Vector2.ZERO, Vector2(tam.x, 108)), Color(0.02, 0.015, 0.03, 0.88))
	_tela.draw_line(Vector2(0, 108), Vector2(tam.x, 108), Color(0.72, 0.55, 0.95, 0.35), 2.0)
	_texto("ÁRVORE DO ABISMO", Vector2(40, 52), 36, Color("#d9c2ff"))
	_texto("Explorador nº %d  ·  esta árvore é só dele  ·  morrer apaga tudo" % m.explorador_n, Vector2(40, 86), 18, Color("#8f86a8"))
	var cor_almas := Color("#c99bff") if _negado_t <= 0.0 else Color("#ff6a5a")
	_texto_dir("✦ %d almas do abismo" % m.almas, Vector2(tam.x - 40, 52), 30, cor_almas)
	_texto_dir("próximo nó: %d almas  ·  %d nós despertos" % [custo, m.alocados.size() - 1], Vector2(tam.x - 40, 86), 18, Color("#8f86a8"))
	_texto_centro("Arraste ou WASD move  ·  roda = zoom  ·  clique desperta (o caminho todo)  ·  Backspace desfaz  ·  H centraliza  ·  K/Esc fecha", Vector2(tam.x * 0.5, tam.y - 24), 16, Color("#6f6888"))


func _painel_bonus() -> void:
	var total: Dictionary = m.bolsa.passivas
	var linhas: Array[String] = ArvorePassiva.linhas({"stats": total})
	var chaves: Array[String] = []
	for id: int in m.alocados:
		var no: Dictionary = m.arvore["nos"][id]
		if no["tipo"] == "chave":
			chaves.append(no["nome"])
	var x := _tela.size.x - 330.0
	var y := 132.0
	var alt := 64.0 + maxi(1, linhas.size()) * 22.0 + chaves.size() * 22.0 + (20.0 if not chaves.is_empty() else 0.0)
	var r := Rect2(Vector2(x, y), Vector2(300, alt))
	_tela.draw_rect(r, Color(0.03, 0.025, 0.05, 0.85))
	_tela.draw_rect(r, Color(0.72, 0.55, 0.95, 0.35), false, 1.5)
	_texto("BÔNUS DESPERTOS", Vector2(x + 16, y + 28), 15, Color("#b9a4e0"))
	var yy := y + 56
	if linhas.is_empty():
		_texto("nenhum ainda", Vector2(x + 16, yy), 16, Color("#6f6888"))
	for l in linhas:
		_texto(l, Vector2(x + 16, yy), 16, Color("#e9dfc8"))
		yy += 22
	if not chaves.is_empty():
		yy += 8
		for c in chaves:
			_texto("◆ " + c, Vector2(x + 16, yy), 16, COR_OURO)
			yy += 22


func _legenda() -> void:
	var x := 28.0
	var y := _tela.size.y - 170.0
	_tela.draw_rect(Rect2(Vector2(x - 12, y - 26), Vector2(250, 132)), Color(0.03, 0.025, 0.05, 0.8))
	var itens := [
		["Desperto", 0], ["Pode despertar", 1], ["Travado", 2], ["Notável: bônus forte", 3], ["Chave: muda as regras", 4],
	]
	for i in itens.size():
		var p := Vector2(x + 8, y + i * 24)
		match itens[i][1]:
			0:
				_tela.draw_circle(p, 7, Color("#ffcf6a"))
			1:
				_tela.draw_circle(p, 7, Color(0.08, 0.07, 0.11))
				_tela.draw_arc(p, 8, 0, TAU, 20, Color("#c99bff"), 2.5, true)
			2:
				_tela.draw_circle(p, 7, Color(0.09, 0.085, 0.12))
				_tela.draw_arc(p, 7, 0, TAU, 20, Color(0.6, 0.6, 0.7, 0.4), 1.5, true)
			3:
				_tela.draw_circle(p, 9, Color(0.09, 0.085, 0.12))
				_tela.draw_arc(p, 9, 0, TAU, 20, Color("#e9dfc8"), 2.0, true)
			4:
				_tela.draw_circle(p, 9, Color(0.09, 0.085, 0.12))
				_tela.draw_arc(p, 12, 0, TAU, 8, Color("#e9dfc8"), 2.0, true)
		_texto(itens[i][0], p + Vector2(20, 6), 15, Color("#b8b0cc"))


func _minimapa() -> void:
	var tam := Vector2(220, 220)
	var o := Vector2(_tela.size.x - tam.x - 24, _tela.size.y - tam.y - 52)
	_tela.draw_rect(Rect2(o, tam), Color(0.02, 0.015, 0.03, 0.85))
	_tela.draw_rect(Rect2(o, tam), Color(0.72, 0.55, 0.95, 0.3), false, 1.5)
	var raio := 10.0
	for no: Dictionary in m.arvore["nos"]:
		raio = maxf(raio, (no["pos"] as Vector2).length())
	var esc := (tam.x * 0.5 - 10.0) / raio
	var c := o + tam * 0.5
	for no: Dictionary in m.arvore["nos"]:
		var cor: Color = ArvorePassiva.REGIOES[no["regiao"]]["cor"] if no["regiao"] != "" else COR_OURO
		var desperto: bool = m.alocados.has(no["id"])
		_tela.draw_rect(Rect2(c + no["pos"] * esc - Vector2.ONE, Vector2(2, 2) * (2.0 if desperto else 1.0)), COR_OURO if desperto else Color(cor.r, cor.g, cor.b, 0.45))
	# retângulo da vista atual
	var meia := _tela.size * 0.5 / _zoom
	var vista := Rect2(c + (-_pan - meia) * esc, meia * 2.0 * esc)
	_tela.draw_rect(vista.intersection(Rect2(o, tam)), Color(1, 1, 1, 0.6), false, 1.0)


func _tooltip(no: Dictionary, custo: int) -> void:
	var cor: Color = ArvorePassiva.REGIOES[no["regiao"]]["cor"] if no["regiao"] != "" else COR_OURO
	var linhas := ArvorePassiva.linhas(no)
	var titulo := ArvorePassiva.titulo(no)
	if no["nome"] == "" and not linhas.is_empty():
		linhas.remove_at(0)
	var status := ""
	var cor_status := Color("#9aa3b2")
	if m.alocados.has(no["id"]):
		status = "Desperto"
		cor_status = COR_OURO
	elif not _caminho.is_empty():
		var passos := "" if _caminho.size() == 1 else "  (%d nós no caminho)" % _caminho.size()
		if m.almas >= _custo_caminho:
			status = "Clique para despertar  ·  ✦ %d%s" % [_custo_caminho, passos]
			cor_status = Color("#c99bff")
		else:
			status = "Faltam %d almas  ·  ✦ %d%s" % [_custo_caminho - m.almas, _custo_caminho, passos]
			cor_status = Color("#ff6a5a")
	else:
		status = "Sem caminho"
	var tipo: String = {"pequeno": "", "notavel": "NOTÁVEL", "chave": "CHAVE", "inicio": ""}[no["tipo"]]
	var reg_nome: String = ArvorePassiva.REGIOES[no["regiao"]]["nome"] if no["regiao"] != "" else ""
	var largura := 380.0
	var altura := 70.0 + linhas.size() * 24.0 + (22.0 if tipo != "" else 0.0)
	var pos := _para_tela(no["pos"]) + Vector2(24, -altura * 0.5)
	if pos.x + largura > _tela.size.x - 10:
		pos.x -= largura + 48
	pos.y = clampf(pos.y, 120, _tela.size.y - altura - 10)
	var r := Rect2(pos, Vector2(largura, altura))
	_tela.draw_rect(r, Color(0.03, 0.025, 0.05, 0.96))
	_tela.draw_rect(r, Color(cor.r, cor.g, cor.b, 0.7), false, 2.0)
	var y := pos.y + 30
	if tipo != "":
		_texto(tipo + "  ·  " + reg_nome.to_upper(), Vector2(pos.x + 16, y - 6), 13, Color(cor.r, cor.g, cor.b, 0.8))
		y += 20
	_texto(titulo, Vector2(pos.x + 16, y), 21, cor.lerp(Color.WHITE, 0.3))
	y += 26
	for l in linhas:
		_texto(l, Vector2(pos.x + 16, y), 17, Color("#e9dfc8"))
		y += 24
	_texto(status, Vector2(pos.x + 16, y + 2), 15, cor_status)


func _texto(t: String, p: Vector2, tam: int, cor: Color) -> void:
	_tela.draw_string_outline(_fonte, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, 6, Color(0, 0, 0, 0.9))
	_tela.draw_string(_fonte, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cor)


func _texto_centro(t: String, p: Vector2, tam: int, cor: Color) -> void:
	var w := _fonte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	_texto(t, p - Vector2(w * 0.5, 0), tam, cor)


func _texto_dir(t: String, p: Vector2, tam: int, cor: Color) -> void:
	var w := _fonte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x
	_texto(t, p - Vector2(w, 0), tam, cor)
