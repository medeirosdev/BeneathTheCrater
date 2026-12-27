class_name MenuPausa
extends CanvasLayer
## Pausa (Esc): continuar, controles, nova expedição, voltar ao menu, sair.
## Funciona com o jogo pausado (process_mode = ALWAYS).

signal nova_expedicao

const MENU := "res://scenes/menu/menu.tscn"

var _raiz: Control
var _botoes: VBoxContainer
var _controles: PanelContainer
var _visual: VBoxContainer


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
	coluna.add_child(EstiloUI.titulo("Pausa", 76, Color("#f1e6cc")))
	coluna.add_child(EstiloUI.ornamento(320))
	coluna.add_child(EstiloUI.titulo("O frio espera.", 22, EstiloUI.TEXTO_FRACO, "italico"))
	var espaco := Control.new()
	espaco.custom_minimum_size = Vector2(0, 24)
	coluna.add_child(espaco)
	_botoes = VBoxContainer.new()
	coluna.add_child(_botoes)
	_botao("Continuar", fechar)
	_botao("Controles", func():
		_controles.visible = not _controles.visible
		_visual.visible = false)
	_botao("Gráficos: " + Graficos.NOMES[Graficos.atual()], func(): pass)
	var b_graf: Button = _botoes.get_child(_botoes.get_child_count() - 1)
	b_graf.pressed.connect(func():
		Graficos.trocar()
		b_graf.text = "Gráficos: " + Graficos.NOMES[Graficos.atual()]
		var cena := get_tree().current_scene
		if cena.has_method("aplicar_graficos"):
			cena.aplicar_graficos())
	_botao("Visual (brilho)", func():
		_visual.visible = not _visual.visible
		_controles.visible = false)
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
	_controles.offset_top = -300
	_controles.offset_bottom = 300
	_controles.visible = false
	_raiz.add_child(_controles)
	_criar_visual()
	visible = false


## Ajuste fino do brilho geral (Visual): ← → em cada linha, salva sozinho.
func _criar_visual() -> void:
	_visual = VBoxContainer.new()
	_visual.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_visual.offset_left = -640
	_visual.offset_right = -120
	_visual.offset_top = -120
	_visual.offset_bottom = 160
	_visual.add_theme_constant_override("separation", 8)
	_visual.visible = false
	_raiz.add_child(_visual)
	_visual.add_child(EstiloUI.titulo("Visual", 38, Color("#f1e6cc")))
	_visual.add_child(EstiloUI.rotulo("Clique em − / + (muda na hora, fica salvo).", 16, EstiloUI.TEXTO_FRACO))
	for chave: String in Visual.PADROES:
		var linha := HBoxContainer.new()
		var rot := EstiloUI.rotulo(Visual.texto(chave), 20, Color("#e9dfc8"))
		rot.custom_minimum_size = Vector2(330, 0)
		var menos := Button.new()
		menos.text = "  −  "
		var mais := Button.new()
		mais.text = "  +  "
		menos.pressed.connect(func(): _ajustar_visual(chave, -1, rot))
		mais.pressed.connect(func(): _ajustar_visual(chave, 1, rot))
		linha.add_child(rot)
		linha.add_child(menos)
		linha.add_child(mais)
		_visual.add_child(linha)
	var padrao := Button.new()
	padrao.text = "Restaurar padrão"
	padrao.pressed.connect(func():
		Visual.restaurar()
		for i in Visual.PADROES.size():
			var r: Label = _visual.get_child(2 + i).get_child(0)
			r.text = Visual.texto(Visual.PADROES.keys()[i])
		_aplicar_visual())
	_visual.add_child(padrao)


func _ajustar_visual(chave: String, passos: int, rot: Label) -> void:
	Visual.ajustar(chave, passos)
	rot.text = Visual.texto(chave)
	_aplicar_visual()


func _aplicar_visual() -> void:
	var cena := get_tree().current_scene
	if cena.has_method("aplicar_graficos"):
		cena.aplicar_graficos()
	else:
		Visual.aplicar(null)


func _botao(texto: String, acao: Callable) -> void:
	_botoes.add_child(EstiloUI.botao(texto, acao, 28))


func abrir() -> void:
	visible = true
	_controles.visible = false
	_visual.visible = false
	get_tree().paused = not Rede.ativo
	(_botoes.get_child(0) as Button).grab_focus()


func fechar() -> void:
	visible = false
	get_tree().paused = false


func _unhandled_input(e: InputEvent) -> void:
	if visible and e.is_action_pressed("ui_cancel"):
		if _controles.visible or _visual.visible:
			_controles.visible = false
			_visual.visible = false
		else:
			fechar()
		get_viewport().set_input_as_handled()
