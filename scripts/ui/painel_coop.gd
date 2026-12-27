class_name PainelCoop
extends PanelContainer
## Saguão do co-op em rede local: hospedar, entrar pelo IP, escolher a arma
## e (o anfitrião) começar a expedição para todos.

var _nome: LineEdit
var _ip: LineEdit
var _seed: LineEdit
var _status: Label
var _lista: RichTextLabel
var _meu_ip: Label
var _btn_hospedar: Button
var _btn_entrar: Button
var _btn_comecar: Button
var _btn_arco: Button
var _btn_espada: Button


func _ready() -> void:
	add_theme_stylebox_override("panel", EstiloUI.painel())
	set_anchors_preset(Control.PRESET_CENTER)
	offset_left = -380
	offset_right = 380
	offset_top = -330
	offset_bottom = 330
	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 10)
	add_child(caixa)
	caixa.add_child(EstiloUI.titulo("Co-op em rede local", 36, Color("#f1e6cc")))
	caixa.add_child(EstiloUI.ornamento(320))
	caixa.add_child(_rotulo_fraco("Até 4 exploradores na mesma rede. Um hospeda; os outros entram pelo IP dele."))

	var linha_nome := HBoxContainer.new()
	linha_nome.add_child(EstiloUI.rotulo("Nome", 18))
	_nome = LineEdit.new()
	_nome.text = Rede.nome_local
	_nome.custom_minimum_size.x = 260
	_nome.max_length = 16
	_nome.text_changed.connect(func(t: String): Rede.nome_local = t.strip_edges() if t.strip_edges() != "" else "Explorador")
	linha_nome.add_child(_nome)
	linha_nome.add_child(EstiloUI.rotulo("   Arma", 18))
	_btn_arco = _alternar("Arco", "arco")
	_btn_espada = _alternar("Espada", "espada")
	linha_nome.add_child(_btn_arco)
	linha_nome.add_child(_btn_espada)
	caixa.add_child(linha_nome)

	var linha_host := HBoxContainer.new()
	_btn_hospedar = EstiloUI.botao("Hospedar", _hospedar, 24)
	linha_host.add_child(_btn_hospedar)
	_meu_ip = EstiloUI.rotulo("", 16, EstiloUI.TEXTO_FRACO)
	linha_host.add_child(_meu_ip)
	caixa.add_child(linha_host)

	var linha_ip := HBoxContainer.new()
	_ip = LineEdit.new()
	_ip.placeholder_text = "IP do anfitrião (ex.: 192.168.0.12)"
	_ip.custom_minimum_size.x = 380
	_ip.text_submitted.connect(func(_t): _entrar())
	linha_ip.add_child(_ip)
	_btn_entrar = EstiloUI.botao("Entrar", _entrar, 24)
	linha_ip.add_child(_btn_entrar)
	caixa.add_child(linha_ip)

	caixa.add_child(EstiloUI.rotulo("Na expedição", 18))
	_lista = RichTextLabel.new()
	_lista.bbcode_enabled = true
	_lista.fit_content = true
	_lista.custom_minimum_size.y = 120
	_lista.add_theme_font_size_override("normal_font_size", 18)
	caixa.add_child(_lista)

	var linha_go := HBoxContainer.new()
	_seed = LineEdit.new()
	_seed.placeholder_text = "seed (vazio = aleatória)"
	_seed.custom_minimum_size.x = 260
	linha_go.add_child(_seed)
	_btn_comecar = EstiloUI.botao("Começar expedição", _comecar, 26)
	linha_go.add_child(_btn_comecar)
	caixa.add_child(linha_go)

	_status = EstiloUI.rotulo("", 16, Color("#ffb38a"))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD
	caixa.add_child(_status)
	caixa.add_child(_rotulo_fraco("Esc volta (e sai da sala de espera)"))

	Rede.lista_mudou.connect(_atualizar)
	Rede.conectado.connect(func(): _status.text = "Conectado. Esperando o anfitrião começar...")
	Rede.falhou.connect(func(motivo: String):
		_status.text = motivo
		_atualizar())
	Rede.desconectado.connect(func(motivo: String):
		_status.text = motivo
		_atualizar())
	_atualizar()


func _rotulo_fraco(texto: String) -> Label:
	var l := EstiloUI.rotulo(texto, 15, EstiloUI.TEXTO_FRACO)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	return l


func _alternar(texto: String, base: String) -> Button:
	var b := Button.new()
	b.text = texto
	b.toggle_mode = true
	b.button_pressed = Rede.arma_local == base
	b.pressed.connect(func():
		Rede.definir_arma(base)
		_btn_arco.button_pressed = base == "arco"
		_btn_espada.button_pressed = base == "espada")
	return b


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
	var err := Rede.hospedar()
	_status.text = err if err != "" else "Sala aberta. Passe seu IP para os outros."
	_atualizar()


func _entrar() -> void:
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
	_btn_comecar.disabled = not host
	_seed.editable = host
	_btn_comecar.text = "Começar expedição" if host or not em_rede else "Esperando o anfitrião"
	var ips := Rede.meus_ips()
	_meu_ip.text = ("   seu IP: %s  ·  porta %d" % [", ".join(ips) if not ips.is_empty() else "?", Rede.PORTA]) if host else ""
	var t := ""
	var ids: Array = Rede.jogadores.keys()
	ids.sort()
	for id in ids:
		var j: Dictionary = Rede.jogadores[id]
		var cor := Rede.cor_de(id)
		t += "[color=#%s]■[/color] %s  [color=#7d8696]· %s%s[/color]\n" % [cor.to_html(false), j["nome"], "arco" if j["arma"] == "arco" else "espada", "  · anfitrião" if id == 1 else ""]
	if t == "":
		t = "[color=#7d8696]Ninguém ainda. Hospede ou entre numa sala.[/color]"
	_lista.text = t
