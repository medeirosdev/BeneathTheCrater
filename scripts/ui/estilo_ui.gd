class_name EstiloUI
extends RefCounted
## Visual compartilhado dos menus: botões de texto com marcador laranja,
## painéis escuros e cores do jogo.

const LARANJA := Color("#f07a22")
const AMBAR := Color("#ffb347")
const TEXTO := Color("#e9dfc8")
const TEXTO_FRACO := Color("#7d8696")
const GELO := Color("#8fe3ff")

const CONTROLES := [
	["WASD", "andar (devagar: cada passo conta)"],
	["Clique esquerdo", "golpe da arma (ou da bolsa) · segurar = golpe forte"],
	["Clique direito", "guarda · no instante do golpe = APARAR"],
	["Shift", "rolar (invulnerável no meio)"],
	["Q / roda", "trocar entre a arma da mão e a bolsa"],
	["C", "agachar (furtivo: golpe fatal pelas costas)"],
	["R", "beber do frasco (deixa você aberto)"],
	["F", "arremessar a bolsa (explode com os itens)"],
	["Espaço", "pulo · clique no ar = mergulho"],
	["E", "pegar · abrir baú · revirar corpo · descansar na fogueira"],
	["K", "Árvore do Abismo (gaste almas)"],
	["Tab / I", "bolsa e equipamento"],
	["F1", "mostrar a ajuda"],
	["Esc", "pausa"],
]

## Seed escolhida no menu para a próxima expedição (0 = aleatória).
static var seed_escolhida := 0


static func tema() -> Theme:
	var t := Theme.new()
	t.default_font_size = 20
	var vazio := StyleBoxEmpty.new()
	var foco := StyleBoxFlat.new()
	foco.bg_color = Color(0.94, 0.48, 0.13, 0.14)
	foco.border_color = LARANJA
	foco.border_width_left = 4
	foco.content_margin_left = 18
	foco.content_margin_right = 18
	foco.content_margin_top = 6
	foco.content_margin_bottom = 6
	var normal := StyleBoxEmpty.new()
	normal.content_margin_left = 22
	normal.content_margin_right = 18
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", foco)
	t.set_stylebox("focus", "Button", foco)
	t.set_stylebox("pressed", "Button", foco)
	t.set_stylebox("disabled", "Button", normal)
	t.set_color("font_color", "Button", TEXTO)
	t.set_color("font_hover_color", "Button", AMBAR)
	t.set_color("font_focus_color", "Button", AMBAR)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_outline_color", "Button", Color(0, 0, 0, 0.8))
	t.set_constant("outline_size", "Button", 6)
	t.set_font_size("font_size", "Button", 26)
	var campo := StyleBoxFlat.new()
	campo.bg_color = Color(0, 0, 0, 0.6)
	campo.border_color = LARANJA
	campo.set_border_width_all(2)
	campo.set_content_margin_all(10)
	t.set_stylebox("normal", "LineEdit", campo)
	t.set_stylebox("focus", "LineEdit", campo)
	t.set_font_size("font_size", "LineEdit", 24)
	t.set_color("font_color", "LineEdit", TEXTO)
	t.set_stylebox("focus", "Control", vazio)
	return t


static func painel(alpha := 0.88) -> StyleBoxFlat:
	var e := StyleBoxFlat.new()
	e.bg_color = Color(0.03, 0.04, 0.06, alpha)
	e.border_color = Color(1, 1, 1, 0.14)
	e.set_border_width_all(1)
	e.set_corner_radius_all(4)
	e.set_content_margin_all(28)
	return e


static func rotulo(texto: String, tamanho: int, cor := TEXTO) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 8)
	return l


## Painel com a lista de controles (usado no menu e na pausa).
static func painel_controles() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", painel())
	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 10)
	p.add_child(caixa)
	caixa.add_child(rotulo("CONTROLES", 30, AMBAR))
	var grade := GridContainer.new()
	grade.columns = 2
	grade.add_theme_constant_override("h_separation", 28)
	grade.add_theme_constant_override("v_separation", 8)
	caixa.add_child(grade)
	for c: Array in CONTROLES:
		grade.add_child(rotulo(c[0], 20, AMBAR))
		grade.add_child(rotulo(c[1], 20))
	var dica := rotulo("A bolsa é a sua arma: o que vai dentro dela muda o golpe.\nArmas somam dano; essências dão fogo, gelo, meteoro ou abismo.\nSem a bolsa, você luta no soco ou com a arma do bolso.\nAo morrer, seu corpo e seus itens ficam na sala.", 17, TEXTO_FRACO)
	caixa.add_child(dica)
	return p
