class_name Minimapa
extends Control
## Minimapa do andar: mostra as salas visitadas e as vizinhas já vistas.
## Gira junto com a câmera (45°), então "para cima" no mapa é "para cima" na
## tela. Mostra você (seta na direção que olha) e a rota sugerida (dourada).

const CELULA := 30.0
const COR_FUNDO := Color(0.03, 0.04, 0.06, 0.75)
const COR_VISITADA := Color("#5a6577")
const COR_VISTA := Color("#2a303a")
const COR_ATUAL := Color("#7a4a26")
const COR_LIGACAO := Color("#7a8494")
const COR_ROTA := Color("#ffc64a")
const ICONES := {"escada": Color("#59e1ff"), "acampamento": Color("#ffd36b"), "entrada": Color("#e9dfc8")}
const GIRO := PI * 0.25

var andar: Dictionary
var atual := 0
## Rota sugerida (definida pela exploração): sala destino, -1 = nenhuma.
var rota_destino := -1
var rota_salas: Array = []

## Mostrar o andar inteiro (poder do Capacete do Vigia Selado).
var revelar := false

var _pos_jogador := Vector2.ZERO
var _ang_jogador := 0.0
var _t := 0.0


func _ready() -> void:
	clip_contents = true


func atualizar(novo_andar: Dictionary, sala_atual: int) -> void:
	andar = novo_andar
	atual = sala_atual
	queue_redraw()


## Posição do jogador na sala atual (-1..1 em x e z) e para onde olha.
func jogador_em(pos: Vector2, ang: float) -> void:
	_pos_jogador = pos
	_ang_jogador = ang
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta


func _draw() -> void:
	var fundo := StyleBoxFlat.new()
	fundo.bg_color = Color(0.02, 0.025, 0.04, 0.62)
	fundo.border_color = Color(1.0, 0.8, 0.55, 0.18)
	fundo.set_border_width_all(1)
	fundo.set_corner_radius_all(10)
	draw_style_box(fundo, Rect2(Vector2.ZERO, size))
	if andar.is_empty():
		return
	var salas: Array = andar["salas"]
	var conhecidas := {}
	for s in salas:
		if revelar and not s.get("segredo", false):
			conhecidas[s["id"]] = true
		if s["visitada"]:
			conhecidas[s["id"]] = true
			for dir in s["portas"]:
				var fechada: bool = s.get("secretas", {}).get(dir, false) and not s.get("secretas_abertas", {}).get(dir, false)
				if s["portas"][dir] != -1 and not fechada:
					conhecidas[s["portas"][dir]] = true
	# tudo desenhado num quadro girado como a câmera, com a sala atual no centro
	draw_set_transform(size * 0.5, GIRO, Vector2.ONE)
	var base := Vector2(salas[atual]["grade"])
	var pos := func(s: Dictionary) -> Vector2:
		return (Vector2(s["grade"]) - base) * CELULA

	var pulso := 0.55 + 0.45 * sin(_t * 4.0)
	for id in conhecidas:
		var s: Dictionary = salas[id]
		if not s["visitada"] and not revelar:
			continue
		for dir in s["portas"]:
			var viz: int = s["portas"][dir]
			if viz == -1 or not conhecidas.has(viz) or (dir in ["n", "o"] and salas[viz]["visitada"]):
				continue
			var na_rota: bool = id in rota_salas and viz in rota_salas
			draw_line(pos.call(s), pos.call(salas[viz]), COR_ROTA * Color(1, 1, 1, pulso) if na_rota else COR_LIGACAO, 3.0 if na_rota else 2.0)

	for id in conhecidas:
		var s: Dictionary = salas[id]
		var p: Vector2 = pos.call(s)
		var tam := Vector2(s["largura"], s["profundidade"]) * 2.6
		var cor := COR_ATUAL if id == atual else (COR_VISITADA if s["visitada"] else COR_VISTA)
		draw_rect(Rect2(p - tam * 0.5, tam), cor)
		if id == rota_destino:
			draw_rect(Rect2(p - tam * 0.5, tam).grow(2), COR_ROTA * Color(1, 1, 1, pulso), false, 2.0)
		if (s["visitada"] or revelar) and ICONES.has(s["tipo"]):
			draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), ICONES[s["tipo"]])
		elif not s["visitada"]:
			draw_set_transform(size * 0.5 + p.rotated(GIRO), 0.0, Vector2.ONE)
			draw_string(ThemeDB.fallback_font, Vector2(-3, 4), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.7, 0.75, 0.85, 0.8))
			draw_set_transform(size * 0.5, GIRO, Vector2.ONE)

	# você: seta na posição dentro da sala atual
	var s_at: Dictionary = salas[atual]
	var meio := Vector2(s_at["largura"], s_at["profundidade"]) * 2.6 * 0.5
	var eu := Vector2(clampf(_pos_jogador.x, -1, 1), clampf(_pos_jogador.y, -1, 1)) * meio
	var frente := Vector2(sin(_ang_jogador), cos(_ang_jogador))
	var lado := Vector2(-frente.y, frente.x)
	var ponta := eu + frente * 6.0
	var pts := PackedVector2Array([ponta, eu - frente * 3.5 + lado * 4.0, eu - frente * 1.5, eu - frente * 3.5 - lado * 4.0])
	draw_colored_polygon(pts, Color("#fff3dc"))
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0, 0, 0, 0.8), 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
