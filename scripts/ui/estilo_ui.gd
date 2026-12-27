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
	["WASD", "andar e correr"],
	["Mouse", "mira: o personagem sempre olha para o mouse"],
	["Clique esquerdo", "golpe (gasta fôlego) · segurar = golpe forte"],
	["Arco", "segure para puxar, solte no ponto: cheio = TIRO PERFEITO; segurar demais treme"],
	["Clique direito", "guarda · no instante do golpe = APARAR"],
	["Shift", "rolar (invulnerável no meio)"],
	["Q / roda", "trocar entre a arma da mão e a bolsa"],
	["C", "agachar (furtivo: golpe fatal pelas costas)"],
	["R", "beber do frasco (deixa você aberto)"],
	["F", "arremessar a bolsa (explode com os itens)"],
	["1 a 6", "atalhos: consumíveis, armas e escudos (no inventário, número = pôr no atalho)"],
	["Rodinha", "zoom da câmera"],
	["G", "arremessar o escudo (vai e volta, interrompe)"],
	["L", "ligar/desligar o farol do capacete"],
	["T", "co-op: pegar/largar a tocha do grupo"],
	["Espaço", "pulo · clique no ar = mergulho"],
	["E", "pegar · abrir baú · revirar corpo · descansar na fogueira"],
	["K", "Árvore do Abismo (gaste almas)"],
	["M", "mapa do andar"],
	["Tab / I", "bolsa e equipamento"],
	["F1", "mostrar a ajuda"],
	["Esc", "pausa"],
]

## Seed escolhida no menu para a próxima expedição (0 = aleatória).
static var seed_escolhida := 0


## Fontes: EB Garamond (títulos, menus — clássica, gravada na pedra) e
## Inter (textos e números do HUD — limpa). Ambas OFL, em assets/fonts.
static var _fontes := {}


static func fonte(nome: String) -> Font:
	if not _fontes.has(nome):
		var arq: String = {
			"titulo": "EBGaramond12-Regular.ttf", "titulo_negrito": "EBGaramond12-Bold.ttf",
			"italico": "EBGaramond12-Italic.ttf", "ui": "Inter-SemiBold.otf",
			"ui_regular": "Inter-Regular.otf", "ui_negrito": "Inter-Bold.otf",
		}[nome]
		var base: Font = load("res://assets/fonts/" + arq)
		if nome.begins_with("titulo"):
			var v := FontVariation.new()
			v.base_font = base
			v.spacing_glyph = 2
			_fontes[nome] = v
		else:
			_fontes[nome] = base
	return _fontes[nome]


## Texto espaçado em caixa alta (rótulos pequenos tipo "VIDA", "ANDAR 1").
static func fonte_espacada() -> Font:
	if not _fontes.has("espacada"):
		var v := FontVariation.new()
		v.base_font = fonte("ui_negrito")
		v.spacing_glyph = 3
		_fontes["espacada"] = v
	return _fontes["espacada"]


static func titulo(texto: String, tamanho: int, cor := TEXTO, estilo := "titulo") -> Label:
	var l := rotulo(texto, tamanho, cor)
	l.add_theme_font_override("font", fonte(estilo))
	l.add_theme_constant_override("outline_size", maxi(6, tamanho / 6))
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	l.add_theme_constant_override("shadow_offset_y", 3)
	return l


## Linha ornamental com losango no meio (separador dos títulos).
static func ornamento(largura := 360.0, cor := LARANJA) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(largura, 18)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var y := 9.0
		var meio := 26.0
		c.draw_line(Vector2(0, y), Vector2(meio - 10, y), Color(cor.r, cor.g, cor.b, 0.0), 1.0)
		c.draw_line(Vector2(meio + 12, y), Vector2(largura, y), Color(cor.r, cor.g, cor.b, 0.55), 1.0)
		c.draw_colored_polygon(PackedVector2Array([Vector2(meio, y - 6), Vector2(meio + 6, y), Vector2(meio, y + 6), Vector2(meio - 6, y)]), cor)
		c.draw_colored_polygon(PackedVector2Array([Vector2(meio - 14, y - 3), Vector2(meio - 11, y), Vector2(meio - 14, y + 3), Vector2(meio - 17, y)]), Color(cor.r, cor.g, cor.b, 0.6))
		c.draw_line(Vector2(0, y), Vector2(meio - 20, y), Color(cor.r, cor.g, cor.b, 0.35), 1.0))
	return c


## Botão de menu: Garamond, losango laranja ao lado quando focado e um
## deslize suave do texto.
static func botao(texto: String, acao: Callable, tamanho := 30) -> Button:
	var b := Button.new()
	b.text = texto
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override("font", fonte("titulo"))
	b.add_theme_font_size_override("font_size", tamanho)
	b.pressed.connect(func():
		Som.tocar("equipar", null, -10.0, 1.4, 0.0)
		acao.call())
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(func():
		Som.tocar("passo", null, -18.0, 2.2, 0.1)
		b.queue_redraw())
	b.focus_exited.connect(b.queue_redraw)
	b.draw.connect(func():
		if b.has_focus():
			var y := b.size.y * 0.5
			b.draw_colored_polygon(PackedVector2Array([Vector2(12, y - 6), Vector2(18, y), Vector2(12, y + 6), Vector2(6, y)]), LARANJA)
			b.draw_line(Vector2(26, b.size.y - 4), Vector2(minf(b.size.x, 420), b.size.y - 4), Color(1, 0.6, 0.25, 0.25), 1.0))
	return b


static func tema() -> Theme:
	var t := Theme.new()
	t.default_font = fonte("ui")
	t.default_font_size = 20
	var vazio := StyleBoxEmpty.new()
	var foco := StyleBoxFlat.new()
	foco.bg_color = Color(0.94, 0.48, 0.13, 0.0)
	foco.content_margin_left = 34
	foco.content_margin_right = 18
	foco.content_margin_top = 6
	foco.content_margin_bottom = 6
	var normal := StyleBoxEmpty.new()
	normal.content_margin_left = 26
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
	e.bg_color = Color(0.025, 0.03, 0.045, alpha)
	e.border_color = Color(1.0, 0.75, 0.5, 0.16)
	e.set_border_width_all(1)
	e.border_width_top = 2
	e.set_corner_radius_all(6)
	e.shadow_color = Color(0, 0, 0, 0.55)
	e.shadow_size = 18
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
	caixa.add_child(titulo("Controles", 36, Color("#f1e6cc")))
	caixa.add_child(ornamento(300))
	var grade := GridContainer.new()
	grade.columns = 2
	grade.add_theme_constant_override("h_separation", 28)
	grade.add_theme_constant_override("v_separation", 8)
	caixa.add_child(grade)
	for c: Array in CONTROLES:
		var tecla := rotulo(c[0], 17, AMBAR)
		tecla.add_theme_font_override("font", fonte_espacada())
		grade.add_child(tecla)
		var desc := rotulo(c[1], 18)
		desc.add_theme_font_override("font", fonte("ui_regular"))
		grade.add_child(desc)
	var dica := rotulo("A bolsa é a sua arma: o que vai dentro dela muda o golpe.\nArmas somam dano; essências dão fogo, gelo, meteoro ou abismo.\nSem a bolsa, você luta no soco ou com a arma do bolso.\nAo morrer, seu corpo e seus itens ficam na sala.", 17, TEXTO_FRACO)
	caixa.add_child(dica)
	return p
