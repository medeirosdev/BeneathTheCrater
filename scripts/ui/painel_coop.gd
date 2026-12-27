class_name PainelCoop
extends PanelContainer
## Saguão do co-op em rede local: hospedar, entrar pelo IP, escolher a arma
## e (o anfitrião) começar a expedição para todos.

const LARGURA := 760

var _nome: LineEdit
var _ip: LineEdit
var _seed: LineEdit
var _status: Label
var _lista: VBoxContainer
var _titulo_lista: Label
var _ip_grande: Label
var _ip_outros: Label
var _dica_host: Label
var _btn_hospedar: Button
var _btn_entrar: Button
var _btn_comecar: Button
var _btn_arco: Button
var _btn_espada: Button
var _card_host: PanelContainer
var _card_entrar: PanelContainer


func _ready() -> void:
	add_theme_stylebox_override("panel", EstiloUI.painel(0.94))
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -LARGURA * 0.5
	offset_right = LARGURA * 0.5
	offset_top = -320
	offset_bottom = 320
	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 14)
	add_child(caixa)
	caixa.add_child(EstiloUI.titulo("Co-op em rede local", 36, Color("#f1e6cc")))
	caixa.add_child(EstiloUI.ornamento(320))
	caixa.add_child(_fraco("Até 4 exploradores na mesma rede. Um hospeda; os outros entram pelo IP dele.", 15))

	# --- quem é você ---
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 12)
	linha.add_child(_campo_rotulo("NOME"))
	_nome = _edit("Seu nome", 230)
	_nome.text = Rede.nome_local
	_nome.max_length = 16
	_nome.text_changed.connect(func(t: String):
		Rede.definir_nome(t))
	linha.add_child(_nome)
	var esp := Control.new()
	esp.custom_minimum_size.x = 18
	linha.add_child(esp)
	linha.add_child(_campo_rotulo("ARMA"))
	_btn_arco = _alternar("Arco", "arco")
	_btn_espada = _alternar("Espada", "espada")
	linha.add_child(_btn_arco)
	linha.add_child(_btn_espada)
	caixa.add_child(linha)

	# --- hospedar | entrar ---
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 14)
	caixa.add_child(cards)

	_card_host = _card()
	cards.add_child(_card_host)
	var ch := VBoxContainer.new()
	ch.add_theme_constant_override("separation", 8)
	_card_host.add_child(ch)
	ch.add_child(_campo_rotulo("HOSPEDAR"))
	_dica_host = _fraco("Abre uma sala nesta máquina.", 14)
	ch.add_child(_dica_host)
	_ip_grande = EstiloUI.rotulo("", 28, EstiloUI.AMBAR)
	_ip_grande.visible = false
	ch.add_child(_ip_grande)
	_ip_outros = _fraco("", 13)
	_ip_outros.visible = false
	ch.add_child(_ip_outros)
	_btn_hospedar = _botao("Hospedar sala", _hospedar, true)
	ch.add_child(_btn_hospedar)

	_card_entrar = _card()
	cards.add_child(_card_entrar)
	var ce := VBoxContainer.new()
	ce.add_theme_constant_override("separation", 8)
	_card_entrar.add_child(ce)
	ce.add_child(_campo_rotulo("ENTRAR"))
	ce.add_child(_fraco("Digite o IP que o anfitrião passou.", 14))
	_ip = _edit("ex.: 192.168.0.12", 0)
	_ip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ip.text_submitted.connect(func(_t): _entrar())
	ce.add_child(_ip)
	_btn_entrar = _botao("Entrar", _entrar, true)
	ce.add_child(_btn_entrar)

	# --- quem está na expedição ---
	_titulo_lista = _campo_rotulo("NA EXPEDIÇÃO")
	caixa.add_child(_titulo_lista)
	_lista = VBoxContainer.new()
	_lista.add_theme_constant_override("separation", 4)
	_lista.custom_minimum_size.y = 96
	caixa.add_child(_lista)

	# --- começar ---
	var linha_go := HBoxContainer.new()
	linha_go.add_theme_constant_override("separation", 12)
	_seed = _edit("seed (vazio = aleatória)", 240)
	linha_go.add_child(_seed)
	_btn_comecar = _botao("Começar expedição", _comecar, true)
	_btn_comecar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha_go.add_child(_btn_comecar)
	caixa.add_child(linha_go)

	_status = EstiloUI.rotulo("", 16, Color("#ffb38a"))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	caixa.add_child(_status)
	caixa.add_child(_fraco("Esc volta (e sai da sala de espera)", 13))

	Rede.lista_mudou.connect(_atualizar)
	Rede.conectado.connect(func(): _status.text = "Conectado! Esperando o anfitrião começar...")
	Rede.falhou.connect(func(motivo: String):
		_status.text = motivo
		_atualizar())
	Rede.desconectado.connect(func(motivo: String):
		_status.text = motivo
		_atualizar())
	_atualizar()


# --- Peças visuais ---------------------------------------------------------------

func _fraco(texto: String, tam: int) -> Label:
	var l := EstiloUI.rotulo(texto, tam, EstiloUI.TEXTO_FRACO)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	return l


func _campo_rotulo(texto: String) -> Label:
	var l := EstiloUI.rotulo(texto, 13, Color("#c9b48a"))
	l.add_theme_font_override("font", EstiloUI.fonte_espacada())
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l


func _caixa_estilo(fundo: Color, borda: Color, largura := 1) -> StyleBoxFlat:
	var e := StyleBoxFlat.new()
	e.bg_color = fundo
	e.border_color = borda
	e.set_border_width_all(largura)
	e.set_corner_radius_all(5)
	e.content_margin_left = 14
	e.content_margin_right = 14
	e.content_margin_top = 8
	e.content_margin_bottom = 8
	return e


func _card() -> PanelContainer:
	var c := PanelContainer.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var e := _caixa_estilo(Color(1, 1, 1, 0.035), Color(1, 1, 1, 0.1))
	e.set_content_margin_all(16)
	c.add_theme_stylebox_override("panel", e)
	return c


func _edit(dica: String, largura: int) -> LineEdit:
	var l := LineEdit.new()
	l.placeholder_text = dica
	l.custom_minimum_size = Vector2(largura, 40)
	l.add_theme_font_size_override("font_size", 18)
	l.add_theme_stylebox_override("normal", _caixa_estilo(Color(0, 0, 0, 0.45), Color(1, 1, 1, 0.18)))
	l.add_theme_stylebox_override("focus", _caixa_estilo(Color(0, 0, 0, 0.0), EstiloUI.LARANJA, 2))
	l.add_theme_stylebox_override("read_only", _caixa_estilo(Color(0, 0, 0, 0.25), Color(1, 1, 1, 0.06)))
	l.add_theme_color_override("font_placeholder_color", Color(1, 1, 1, 0.3))
	return l


## Botão de verdade (fundo, borda, hover e desabilitado bem visíveis).
func _botao(texto: String, acao: Callable, destaque := false) -> Button:
	var b := Button.new()
	b.text = texto
	b.custom_minimum_size.y = 42
	b.add_theme_font_override("font", EstiloUI.fonte("titulo"))
	b.add_theme_font_size_override("font_size", 22)
	var cor := EstiloUI.LARANJA if destaque else Color(0.8, 0.82, 0.88)
	b.add_theme_stylebox_override("normal", _caixa_estilo(Color(cor.r * 0.22, cor.g * 0.22, cor.b * 0.22, 0.9), Color(cor.r, cor.g, cor.b, 0.7)))
	b.add_theme_stylebox_override("hover", _caixa_estilo(Color(cor.r * 0.4, cor.g * 0.4, cor.b * 0.4, 0.95), cor, 2))
	b.add_theme_stylebox_override("focus", _caixa_estilo(Color(0, 0, 0, 0), cor, 2))
	b.add_theme_stylebox_override("pressed", _caixa_estilo(Color(cor.r * 0.55, cor.g * 0.55, cor.b * 0.55, 1.0), cor, 2))
	b.add_theme_stylebox_override("disabled", _caixa_estilo(Color(1, 1, 1, 0.03), Color(1, 1, 1, 0.08)))
	b.add_theme_color_override("font_color", Color("#f6ead2"))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.28))
	b.pressed.connect(func():
		Som.tocar("equipar", null, -10.0, 1.4, 0.0)
		acao.call())
	return b


func _alternar(texto: String, base: String) -> Button:
	var b := _botao(texto, func():
		Rede.definir_arma(base)
		_pintar_arma())
	b.custom_minimum_size.x = 104
	var l := EstiloUI.LARANJA
	b.add_theme_stylebox_override("pressed", _caixa_estilo(Color(l.r * 0.5, l.g * 0.5, l.b * 0.5, 1.0), l, 2))
	b.add_theme_stylebox_override("hover_pressed", _caixa_estilo(Color(l.r * 0.6, l.g * 0.6, l.b * 0.6, 1.0), l, 2))
	b.toggle_mode = true
	b.button_pressed = Rede.arma_local == base
	return b


func _pintar_arma() -> void:
	_btn_arco.set_pressed_no_signal(Rede.arma_local == "arco")
	_btn_espada.set_pressed_no_signal(Rede.arma_local == "espada")


# --- Ações ------------------------------------------------------------------------

func abrir() -> void:
	visible = true
	_atualizar()
	_nome.grab_focus()


func fechar() -> void:
	visible = false
	if not Rede.ativo:
		Rede.sair()
	_status.text = ""


func _hospedar() -> void:
	Rede.definir_nome(_nome.text)
	var err := Rede.hospedar()
	_status.text = err if err != "" else "Sala aberta. Passe seu IP para quem vai entrar."
	_atualizar()


func _entrar() -> void:
	Rede.definir_nome(_nome.text)
	var err := Rede.entrar(_ip.text)
	_status.text = err if err != "" else "Conectando..."
	_atualizar()


func _comecar() -> void:
	var texto := _seed.text.strip_edges()
	var semente := 0
	if texto.is_valid_int():
		semente = absi(texto.to_int()) % 1000000000
	elif texto != "":
		semente = absi(hash(texto)) % 1000000
	Rede.comecar(semente)


func _atualizar() -> void:
	if _lista == null:
		return
	var em_rede := Rede.em_rede()
	var host := Rede.anfitriao()
	_btn_hospedar.disabled = em_rede
	_btn_entrar.disabled = em_rede
	_ip.editable = not em_rede
	_seed.editable = host
	_btn_comecar.disabled = not host
	_btn_comecar.text = "Começar expedição" if host or not em_rede else "Esperando o anfitrião..."
	_card_entrar.modulate.a = 0.45 if host else 1.0
	_card_host.modulate.a = 0.45 if em_rede and not host else 1.0
	_pintar_arma()

	var ips := Rede.meus_ips()
	_ip_grande.visible = host
	_ip_outros.visible = host
	_dica_host.visible = not host
	if host:
		_ip_grande.text = ips[0] if not ips.is_empty() else "?"
		var resto := ips.slice(1)
		_ip_outros.text = "porta %d%s" % [Rede.PORTA, ("  ·  outros: " + ", ".join(resto)) if not resto.is_empty() else ""]
		_btn_hospedar.text = "Sala aberta"
	else:
		_btn_hospedar.text = "Hospedar sala"

	for f in _lista.get_children():
		f.queue_free()
	var ids: Array = Rede.jogadores.keys()
	ids.sort()
	_titulo_lista.text = "NA EXPEDIÇÃO  %d/%d" % [ids.size(), Rede.MAX_JOGADORES]
	for id in ids:
		var j: Dictionary = Rede.jogadores[id]
		var l := HBoxContainer.new()
		l.add_theme_constant_override("separation", 10)
		var cor_q := ColorRect.new()
		cor_q.color = Rede.cor_de(id)
		cor_q.custom_minimum_size = Vector2(14, 14)
		cor_q.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.add_child(cor_q)
		l.add_child(EstiloUI.rotulo(str(j["nome"]), 19))
		var info := "%s%s%s" % ["arco" if j["arma"] == "arco" else "espada", "  ·  anfitrião" if id == 1 else "", "  ·  você" if id == Rede.meu_id() else ""]
		l.add_child(EstiloUI.rotulo(info, 15, EstiloUI.TEXTO_FRACO))
		_lista.add_child(l)
	if ids.is_empty():
		_lista.add_child(_fraco("Ninguém ainda. Hospede uma sala ou entre numa.", 15))
