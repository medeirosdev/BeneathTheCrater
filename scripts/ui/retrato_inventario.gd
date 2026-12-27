class_name RetratoInventario
extends PanelContainer
## O explorador em 3D, à esquerda do inventário, vestindo o que está equipado.
## Gira devagar sozinho; arraste com o mouse para girar.

var _vp: SubViewport
var _rig: RigVoxel
var _base: Node3D
var _giro := -1.0
var _arrastando := false
var _nome: Label
var _stats: RichTextLabel


func _ready() -> void:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.025, 0.03, 0.045, 0.94)
	estilo.border_color = Color(1, 1, 1, 0.16)
	estilo.set_border_width_all(1)
	estilo.border_width_top = 3
	estilo.set_corner_radius_all(6)
	estilo.set_content_margin_all(18)
	estilo.shadow_color = Color(0, 0, 0, 0.5)
	estilo.shadow_size = 14
	add_theme_stylebox_override("panel", estilo)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var caixa := VBoxContainer.new()
	caixa.add_theme_constant_override("separation", 6)
	add_child(caixa)
	_nome = EstiloUI.titulo("Explorador", 30, Color("#f3e9d2"))
	caixa.add_child(_nome)
	caixa.add_child(EstiloUI.ornamento())

	var moldura := SubViewportContainer.new()
	moldura.stretch = true
	moldura.size_flags_vertical = Control.SIZE_EXPAND_FILL
	moldura.custom_minimum_size = Vector2(400, 440)
	moldura.mouse_filter = Control.MOUSE_FILTER_PASS
	caixa.add_child(moldura)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.transparent_bg = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	moldura.add_child(_vp)

	var amb := WorldEnvironment.new()
	amb.environment = Environment.new()
	amb.environment.background_mode = Environment.BG_CLEAR_COLOR
	amb.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	amb.environment.ambient_light_color = Color("#8a90a8")
	amb.environment.ambient_light_energy = 0.7
	amb.environment.glow_enabled = true
	amb.environment.glow_intensity = 0.5
	amb.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_vp.add_child(amb)
	var chave := DirectionalLight3D.new()
	chave.rotation_degrees = Vector3(-35, 35, 0)
	chave.light_energy = 1.3
	chave.light_color = Color("#ffe6c8")
	_vp.add_child(chave)
	var recorte := DirectionalLight3D.new()
	recorte.rotation_degrees = Vector3(-15, -150, 0)
	recorte.light_energy = 1.6
	recorte.light_color = Color("#7ab8ff")
	_vp.add_child(recorte)
	var fogo := OmniLight3D.new()
	fogo.position = Vector3(0.8, 0.4, 1.0)
	fogo.light_color = Color("#ff9a45")
	fogo.light_energy = 1.2
	fogo.omni_range = 3.0
	_vp.add_child(fogo)
	# pedestal de pedra
	var pedestal := MeshInstance3D.new()
	var cil := CylinderMesh.new()
	cil.top_radius = 0.7
	cil.bottom_radius = 0.78
	cil.height = 0.16
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#2a2d35")
	mat.roughness = 0.9
	cil.material = mat
	pedestal.mesh = cil
	pedestal.position = Vector3(0, -0.08, 0)
	_vp.add_child(pedestal)
	var cam := Camera3D.new()
	cam.fov = 30.0
	cam.position = Vector3(0, 1.25, 5.8)
	_vp.add_child(cam)
	cam.look_at(Vector3(0, 0.9, 0))
	_base = Node3D.new()
	_vp.add_child(_base)

	_stats = RichTextLabel.new()
	_stats.bbcode_enabled = true
	_stats.fit_content = true
	_stats.scroll_active = false
	_stats.add_theme_font_size_override("normal_font_size", 15)
	_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caixa.add_child(_stats)


## Veste o explorador com o equipamento atual.
func atualizar(bolsa: Bolsa, titulo: String, linhas_stats: String) -> void:
	_nome.text = titulo
	_stats.text = linhas_stats
	if _rig:
		_rig.queue_free()
	_rig = ModelosVoxel.rig("explorador")
	_base.add_child(_rig)
	var arma: Dictionary = bolsa.equipado["bolso"]
	if not arma.is_empty():
		_rig.arma = arma["base"] if arma["base"] in ["arco", "besta"] else "corpo"
		ModelosItens.prender(_rig, arma, true)
	var esc: Dictionary = bolsa.equipado.get("escudo", {})
	if not esc.is_empty():
		var livre: bool = arma.is_empty() or (arma["base"] not in ["arco", "besta"] and not Itens.BASES[arma["base"]].get("duas_maos", false))
		ModelosItens.prender_escudo(_rig, esc, livre)
	var cap: Dictionary = bolsa.equipado["capacete"]
	if not cap.is_empty() and _rig.no_parte("cabeca"):
		var mi := MeshInstance3D.new()
		mi.mesh = ModelosItens.malha(cap)
		mi.scale = Vector3.ONE * 0.78
		mi.position = Vector3(0, -0.06, 0.48) if cap["base"] == "mascara_visor" else Vector3(0, 0.3, 0.0)
		_rig.no_parte("cabeca").add_child(mi)
	var amu: Dictionary = bolsa.equipado["amuleto"]
	if not amu.is_empty() and _rig.no_parte("tronco"):
		var mi := MeshInstance3D.new()
		mi.mesh = ModelosItens.malha(amu)
		mi.scale = Vector3.ONE * 0.3
		mi.position = Vector3(0, 0.05, 0.24)
		_rig.no_parte("tronco").add_child(mi)
	var b: Dictionary = bolsa.equipado["bolsa"]
	_rig.escala_partes["bolsa"] = 0.8 + 0.05 * bolsa.capacidade()
	if b["material"] != "lona" and Itens.TECIDOS.has(b["material"]):
		var c: Color = Itens.TECIDOS[b["material"]]["cor"]
		_rig.definir_tinta(Color(c.r, c.g, c.b, 0.75), ["bolsa"])
	var aura := bolsa.cor_aura()
	if aura.a > 0.0:
		_rig.definir_aura(Color(aura.r, aura.g, aura.b, aura.a * 0.4), ["bolsa"])
	# gemas brilham na arma
	if not arma.is_empty() and not arma.get("gemas", []).is_empty():
		var g: Dictionary = arma["gemas"][0]
		var luz := OmniLight3D.new()
		luz.light_color = Itens.GEMAS[g["el"]]["cor"]
		luz.light_energy = 0.8 + 0.5 * g["nivel"]
		luz.omni_range = 1.4
		luz.position = Vector3(-0.45, 0.6, 0.3)
		_base.add_child(luz)
		_rig.tree_exiting.connect(luz.queue_free)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if not _arrastando:
		_giro += delta * 0.35
	_base.rotation.y = _giro


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_arrastando = ev.pressed
	elif ev is InputEventMouseMotion and _arrastando:
		_giro += ev.relative.x * 0.012
