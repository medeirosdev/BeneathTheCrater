class_name PainelItens
extends PanelContainer
## Painel com grades de itens (ícone 3D renderizado + borda da raridade).
## Usado na bolsa (Tab) e na loja do mercador. Funciona com mouse
## (passar = destacar, clicar = escolher) e teclado (setas/WASD + E).
##
##   painel.montar("BOLSA", "subtítulo", [
##       {"titulo": "EQUIPADO", "itens": [...], "rotulos": ["Bolsa", ...], "colunas": 4},
##       {"titulo": "DENTRO", "itens": [...], "precos": [...], "vagas": 8},
##   ], "rodapé")

signal destacado(secao: int, indice: int)
signal escolhido(secao: int, indice: int)
## Arrastou um item de um espaço para outro com o mouse.
signal arrastado(de_secao: int, de_indice: int, para_secao: int, para_indice: int)
## Soltou o item arrastado fora do painel.
signal arrastado_fora(secao: int, indice: int)
## Botão direito (ou clique duplo) num item: usar/equipar.
signal usar(secao: int, indice: int)
## Deixa arrastar itens entre os espaços (inventário sim, loja não).
var arrastavel := false
var _arrasto: Dictionary = {}

const TAM_SLOT := 88
## Tamanho do espaço (o inventário usa menor para caber a mochila).
var tam_slot := TAM_SLOT
## Opcional: item -> texto de uma etiqueta no canto (ex.: número do atalho).
var marca_de: Callable

var secoes: Array = []
var sel_secao := 0
var sel := 0
var _grades: Array[GridContainer] = []
var _slots: Array = []   # [secao] -> [Control]
var _titulo: Label
var _sub: RichTextLabel
var _caixa: VBoxContainer
var _rodape: RichTextLabel


func _ready() -> void:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.025, 0.03, 0.045, 0.94)
	estilo.border_color = Color(1, 1, 1, 0.16)
	estilo.set_border_width_all(1)
	estilo.border_width_top = 3
	estilo.border_color = Color(1, 1, 1, 0.16)
	estilo.set_corner_radius_all(6)
	estilo.set_content_margin_all(22)
	estilo.shadow_color = Color(0, 0, 0, 0.5)
	estilo.shadow_size = 14
	add_theme_stylebox_override("panel", estilo)
	_caixa = VBoxContainer.new()
	_caixa.add_theme_constant_override("separation", 8)
	add_child(_caixa)
	_titulo = EstiloUI.titulo("", 34, Color("#f3e9d2"))
	_caixa.add_child(_titulo)
	_sub = _rich(16)
	_caixa.add_child(_sub)
	_rodape = _rich(15)


func _rich(tam: int) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.custom_minimum_size = Vector2(420, 0)
	r.add_theme_font_size_override("normal_font_size", tam)
	r.add_theme_font_size_override("italics_font_size", tam)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


func montar(titulo: String, sub: String, novas: Array, rodape: String) -> void:
	secoes = novas
	_titulo.text = titulo
	_sub.text = sub
	_sub.visible = sub != ""
	for g in _grades:
		g.get_parent().queue_free()
	_grades.clear()
	_slots.clear()
	if _rodape.get_parent():
		_caixa.remove_child(_rodape)
	for si in secoes.size():
		var sec: Dictionary = secoes[si]
		var bloco := VBoxContainer.new()
		bloco.add_theme_constant_override("separation", 6)
		_caixa.add_child(bloco)
		var cab := EstiloUI.rotulo(sec.get("titulo", ""), 12, EstiloUI.TEXTO_FRACO)
		cab.add_theme_font_override("font", EstiloUI.fonte_espacada())
		bloco.add_child(cab)
		var grade := GridContainer.new()
		grade.columns = sec.get("colunas", 6)
		grade.add_theme_constant_override("h_separation", 8)
		grade.add_theme_constant_override("v_separation", 8)
		bloco.add_child(grade)
		_grades.append(grade)
		var lista: Array = []
		var itens: Array = sec.get("itens", [])
		var vagas: int = maxi(itens.size(), sec.get("vagas", itens.size()))
		for i in vagas:
			var it: Dictionary = itens[i] if i < itens.size() else {}
			var slot := _slot(si, i, it, sec)
			grade.add_child(slot)
			lista.append(slot)
		_slots.append(lista)
	_rodape.text = rodape
	_caixa.add_child(_rodape)
	_limitar()
	_pintar()


## Retângulo (na tela) do espaço escolhido; vazio se não houver.
func rect_selecionado() -> Rect2:
	if sel_secao >= _slots.size() or sel >= (_slots[sel_secao] as Array).size():
		return Rect2()
	var slot: Control = _slots[sel_secao][sel]
	if not is_instance_valid(slot) or not slot.is_inside_tree():
		return Rect2()
	return slot.get_global_rect()


func item_selecionado() -> Dictionary:
	if sel_secao >= secoes.size():
		return {}
	var itens: Array = secoes[sel_secao].get("itens", [])
	return itens[sel] if sel < itens.size() else {}


## Move a seleção (teclado). Entre seções pelas bordas de cima/baixo.
func mover(dx: int, dy: int) -> void:
	if secoes.is_empty():
		return
	var cols: int = secoes[sel_secao].get("colunas", 6)
	var n: int = _slots[sel_secao].size()
	if dx != 0:
		sel = clampi(sel + dx, 0, maxi(0, n - 1))
	if dy != 0:
		var novo := sel + dy * cols
		if novo < 0:
			if sel_secao > 0:
				sel_secao -= 1
				sel = clampi(sel % cols + (_slots[sel_secao].size() - 1) / cols * secoes[sel_secao].get("colunas", 6), 0, _slots[sel_secao].size() - 1)
		elif novo >= n:
			if sel_secao < secoes.size() - 1 and _slots[sel_secao + 1].size() > 0:
				sel_secao += 1
				sel = clampi(sel % cols, 0, _slots[sel_secao].size() - 1)
			else:
				sel = n - 1
		else:
			sel = novo
	Som.ui("mover")
	_pintar()
	destacado.emit(sel_secao, sel)


func selecionar(secao: int, indice: int) -> void:
	sel_secao = secao
	sel = indice
	_limitar()
	_pintar()


func _limitar() -> void:
	sel_secao = clampi(sel_secao, 0, maxi(0, secoes.size() - 1))
	if _slots.is_empty():
		sel = 0
		return
	# pula seções vazias
	if _slots[sel_secao].is_empty():
		for si in _slots.size():
			if not _slots[si].is_empty():
				sel_secao = si
				break
	sel = clampi(sel, 0, maxi(0, _slots[sel_secao].size() - 1))


func _slot(si: int, i: int, it: Dictionary, sec: Dictionary) -> Control:
	var slot := PanelContainer.new()
	slot.custom_minimum_size = Vector2(tam_slot, tam_slot + (18 if sec.has("precos") else 0))
	slot.mouse_filter = Control.MOUSE_FILTER_STOP
	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 0)
	caixa.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(caixa)
	var fundo := Control.new()
	fundo.custom_minimum_size = Vector2(tam_slot - 8, tam_slot - 8)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa.add_child(fundo)
	if not it.is_empty():
		var icone := TextureRect.new()
		icone.texture = Icones.de(it)
		icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icone.set_anchors_preset(Control.PRESET_FULL_RECT)
		icone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fundo.add_child(icone)
	var rotulos: Array = sec.get("rotulos", [])
	if i < rotulos.size() and rotulos[i] != "":
		var r := EstiloUI.rotulo(rotulos[i], 12, Color(0.75, 0.78, 0.85, 0.9 if it.is_empty() else 0.6))
		r.position = Vector2(2, -2)
		fundo.add_child(r)
	if not it.is_empty() and marca_de.is_valid():
		var marca: String = marca_de.call(it)
		if marca != "":
			var selo := PanelContainer.new()
			var es := StyleBoxFlat.new()
			es.bg_color = Color("#f07a22")
			es.set_corner_radius_all(3)
			es.content_margin_left = 5
			es.content_margin_right = 5
			selo.add_theme_stylebox_override("panel", es)
			selo.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var lm := EstiloUI.rotulo(marca, 13, Color("#1a0f05"))
			selo.add_child(lm)
			selo.position = Vector2(tam_slot - 30, -2)
			fundo.add_child(selo)
	if it.has("_tag"):
		var tag := EstiloUI.rotulo(it["_tag"], 12, EstiloUI.AMBAR)
		tag.position = Vector2(2, tam_slot - 28)
		fundo.add_child(tag)
	var precos: Array = sec.get("precos", [])
	if sec.has("precos"):
		var txt := ""
		var cor := Color("#d4a94a")
		if i < precos.size():
			var pr: Array = precos[i] if precos[i] is Array else [precos[i], true]
			txt = "◆ %d" % pr[0]
			if not pr[1]:
				cor = Color("#ff6a5a")
		var lp := EstiloUI.rotulo(txt, 15, cor)
		lp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lp.custom_minimum_size = Vector2(tam_slot - 8, 18)
		caixa.add_child(lp)
	slot.set_meta("item", it)
	slot.mouse_entered.connect(func():
		if sel_secao != si or sel != i:
			sel_secao = si
			sel = i
			Som.ui("mover")
			_pintar()
			destacado.emit(si, i))
	slot.gui_input.connect(func(ev: InputEvent):
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			sel_secao = si
			sel = i
			_pintar()
			if (ev as InputEventMouseButton).double_click and not it.is_empty():
				usar.emit(si, i)
			else:
				escolhido.emit(si, i)
		elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT and not it.is_empty():
			sel_secao = si
			sel = i
			_pintar()
			usar.emit(si, i))
	if arrastavel:
		slot.set_drag_forwarding(
			func(_pos: Vector2) -> Variant:
				if it.is_empty():
					return null
				var previa := TextureRect.new()
				previa.texture = Icones.de(it)
				previa.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				previa.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				previa.size = Vector2(tam_slot, tam_slot)
				previa.position = -Vector2(tam_slot, tam_slot) * 0.5
				previa.modulate = Color(1, 1, 1, 0.85)
				var raiz := Control.new()
				raiz.add_child(previa)
				slot.set_drag_preview(raiz)
				_arrasto = {"secao": si, "indice": i}
				Som.ui("mover")
				return {"painel_item": true, "secao": si, "indice": i},
			func(_pos: Vector2, dados: Variant) -> bool:
				return dados is Dictionary and (dados as Dictionary).has("painel_item"),
			func(_pos: Vector2, dados: Variant) -> void:
				var d: Dictionary = dados
				_arrasto = {}
				if d["secao"] != si or d["indice"] != i:
					arrastado.emit(d["secao"], d["indice"], si, i))
	return slot


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and not _arrasto.is_empty():
		var a := _arrasto
		_arrasto = {}
		# soltou fora do painel: larga no chão
		if not get_viewport().gui_is_drag_successful() and not get_global_rect().has_point(get_global_mouse_position()):
			arrastado_fora.emit(a["secao"], a["indice"])


func _pintar() -> void:
	for si in _slots.size():
		for i in _slots[si].size():
			var slot: PanelContainer = _slots[si][i]
			var it: Dictionary = slot.get_meta("item")
			var marcado: bool = si == sel_secao and i == sel
			var e := StyleBoxFlat.new()
			e.set_corner_radius_all(5)
			e.set_content_margin_all(4)
			if it.is_empty():
				e.bg_color = Color(1, 1, 1, 0.03)
				e.border_color = Color(1, 1, 1, 0.12 if not marcado else 0.5)
				e.set_border_width_all(1 if not marcado else 2)
			else:
				var cor := Itens.cor_raridade(it["raridade"])
				e.bg_color = Color(cor.r * 0.16, cor.g * 0.16, cor.b * 0.16, 0.92)
				e.border_color = cor if marcado else Color(cor.r, cor.g, cor.b, 0.55)
				e.set_border_width_all(3 if marcado else 1)
				if marcado:
					e.shadow_color = Color(cor.r, cor.g, cor.b, 0.45)
					e.shadow_size = 8
			slot.add_theme_stylebox_override("panel", e)
