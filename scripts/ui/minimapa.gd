class_name Minimapa
extends Control
## Minimapa do andar: mostra as salas visitadas e as vizinhas já vistas.

const CELULA := 30.0
const COR_FUNDO := Color(0.03, 0.04, 0.06, 0.75)
const COR_VISITADA := Color("#5a6577")
const COR_VISTA := Color("#2a303a")
const COR_ATUAL := Color("#f07a22")
const COR_LIGACAO := Color("#7a8494")
const ICONES := {"escada": Color("#59e1ff"), "acampamento": Color("#ffd36b"), "entrada": Color("#e9dfc8")}

var andar: Dictionary
var atual := 0


## Mostrar o andar inteiro (poder do Capacete do Vigia Selado).
var revelar := false


func atualizar(novo_andar: Dictionary, sala_atual: int) -> void:
	andar = novo_andar
	atual = sala_atual
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), COR_FUNDO)
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.08), false, 1.0)
	if andar.is_empty():
		return
	var salas: Array = andar["salas"]
	var conhecidas := {}
	for s in salas:
		if revelar:
			conhecidas[s["id"]] = true
		if s["visitada"]:
			conhecidas[s["id"]] = true
			for dir in s["portas"]:
				if s["portas"][dir] != -1:
					conhecidas[s["portas"][dir]] = true
	var centro: Vector2 = size * 0.5 - Vector2(salas[atual]["grade"]) * CELULA

	for id in conhecidas:
		var s: Dictionary = salas[id]
		if not s["visitada"] and not revelar:
			continue
		var a := centro + Vector2(s["grade"]) * CELULA
		for dir in ["l", "s"]:
			var viz: int = s["portas"][dir]
			if viz != -1 and conhecidas.has(viz):
				draw_line(a, centro + Vector2(salas[viz]["grade"]) * CELULA, COR_LIGACAO, 2.0)
		for dir in ["n", "o"]:
			var viz: int = s["portas"][dir]
			if viz != -1 and conhecidas.has(viz) and not salas[viz]["visitada"]:
				draw_line(a, centro + Vector2(salas[viz]["grade"]) * CELULA, COR_LIGACAO, 2.0)

	for id in conhecidas:
		var s: Dictionary = salas[id]
		var p := centro + Vector2(s["grade"]) * CELULA
		var tam := Vector2(s["largura"], s["profundidade"]) * 3.4
		var cor := COR_ATUAL if id == atual else (COR_VISITADA if s["visitada"] else COR_VISTA)
		draw_rect(Rect2(p - tam * 0.5, tam), cor)
		if (s["visitada"] or revelar) and ICONES.has(s["tipo"]):
			draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), ICONES[s["tipo"]])
