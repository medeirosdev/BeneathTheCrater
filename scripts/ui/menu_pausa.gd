class_name MenuPausa
extends CanvasLayer
## Pausa (Esc): continuar, controles, nova expedição, voltar ao menu, sair.
## Funciona com o jogo pausado (process_mode = ALWAYS).

signal nova_expedicao

const MENU := "res://scenes/menu/menu.tscn"

var _raiz: Control
var _botoes: VBoxContainer
var _controles: PanelContainer


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_raiz = Control.new()
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.theme = EstiloUI.tema()
	add_child(_raiz)
	var fundo := ColorRect.new()
	fundo.color = Color(0.01, 0.015, 0.03, 0.72)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.add_child(fundo)
	var coluna := VBoxContainer.new()
	coluna.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	coluna.offset_left = 120
	coluna.offset_right = 620
	coluna.offset_top = -220
	coluna.offset_bottom = 260
	coluna.add_theme_constant_override("separation", 6)
	_raiz.add_child(coluna)
	coluna.add_child(EstiloUI.rotulo("PAUSA", 64, Color("#f1e6cc")))
	coluna.add_child(EstiloUI.rotulo("O frio espera.", 20, EstiloUI.TEXTO_FRACO))
	var espaco := Control.new()
	espaco.custom_minimum_size = Vector2(0, 24)
	coluna.add_child(espaco)
	_botoes = VBoxContainer.new()
	coluna.add_child(_botoes)
	_botao("Continuar", fechar)
	_botao("Controles", func(): _controles.visible = not _controles.visible)
	_botao("Nova expedição", func():
		fechar()
		nova_expedicao.emit())
	_botao("Voltar ao menu", func():
		get_tree().paused = false
		get_tree().change_scene_to_file(MENU))
	_botao("Sair do jogo", get_tree().quit)
	_controles = EstiloUI.painel_controles()
	_controles.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_controles.offset_left = -820
	_controles.offset_right = -80
	_controles.offset_top = -230
	_controles.offset_bottom = 230
	_controles.visible = false
	_raiz.add_child(_controles)
	visible = false


func _botao(texto: String, acao: Callable) -> void:
	var b := Button.new()
	b.text = texto
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(acao)
	b.mouse_entered.connect(b.grab_focus)
	_botoes.add_child(b)


func abrir() -> void:
	visible = true
	_controles.visible = false
	get_tree().paused = true
	(_botoes.get_child(0) as Button).grab_focus()


func fechar() -> void:
	visible = false
	get_tree().paused = false


func _unhandled_input(e: InputEvent) -> void:
	if visible and e.is_action_pressed("ui_cancel"):
		if _controles.visible:
			_controles.visible = false
		else:
			fechar()
		get_viewport().set_input_as_handled()
