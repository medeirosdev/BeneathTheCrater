extends Node
## Autoload "Icones": desenha a malha voxel de cada item num SubViewport e
## guarda a imagem para a interface (loja, bolsa, cartões).
##
##   var tex := Icones.de(item)   # ImageTexture (preenchida assim que renderizar)
##
## A textura volta na hora (vazia) e é preenchida alguns quadros depois, então
## TextureRect que a usa se atualiza sozinho.

const TAM := 160

var _cache: Dictionary = {}   # chave -> ImageTexture
var _fila: Array = []         # [chave, item]
var _vp: SubViewport
var _no: Node3D
var _mi: MeshInstance3D
var _cam: Camera3D
var _luz_gema: OmniLight3D
var _renderizando := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_vp = SubViewport.new()
	_vp.size = Vector2i(TAM, TAM)
	_vp.transparent_bg = true
	_vp.own_world_3d = true
	_vp.msaa_3d = Viewport.MSAA_4X
	_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8da2c4")
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.25
	var we := WorldEnvironment.new()
	we.environment = env
	_vp.add_child(we)
	var chave := DirectionalLight3D.new()
	chave.rotation_degrees = Vector3(-40, 35, 0)
	chave.light_energy = 1.6
	chave.light_color = Color("#fff1dc")
	_vp.add_child(chave)
	var recorte := DirectionalLight3D.new()
	recorte.rotation_degrees = Vector3(-20, 200, 0)
	recorte.light_energy = 1.1
	recorte.light_color = Color("#8fe3ff")
	_vp.add_child(recorte)
	_no = Node3D.new()
	_vp.add_child(_no)
	_mi = MeshInstance3D.new()
	_no.add_child(_mi)
	_luz_gema = OmniLight3D.new()
	_luz_gema.omni_range = 3.0
	_vp.add_child(_luz_gema)
	_cam = Camera3D.new()
	_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	_cam.position = Vector3(0, 0, 6)
	_vp.add_child(_cam)


func _chave(item: Dictionary) -> String:
	return "%s|%s|%d|%s" % [item.get("base", ""), item.get("material", ""), item.get("raridade", 0), item.get("unico", false)]


## Textura do ícone do item (cache por base, material e raridade).
func de(item: Dictionary) -> ImageTexture:
	if item.is_empty():
		return null
	var k := _chave(item)
	if not _cache.has(k):
		var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		_cache[k] = ImageTexture.create_from_image(img)
		_fila.append([k, item])
	return _cache[k]


func _process(_delta: float) -> void:
	if _renderizando != "" or _fila.is_empty():
		return
	var par: Array = _fila.pop_front()
	_renderizando = par[0]
	_preparar(par[1])
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	# o primeiro quadro às vezes sai antes dos shaders compilarem: espera mais um
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var img := _vp.get_texture().get_image()
	if img and not img.is_empty():
		(_cache[_renderizando] as ImageTexture).set_image(img)
	_renderizando = ""


func _preparar(item: Dictionary) -> void:
	_mi.mesh = ModelosItens.malha(item)
	var cat := Itens.categoria(item)
	_no.transform = Transform3D.IDENTITY
	match cat:
		"arma":
			# em diagonal, como num inventário
			_no.rotation = Vector3(0.0, 0.55, deg_to_rad(-42))
		"capacete":
			_no.rotation = Vector3(deg_to_rad(18), deg_to_rad(-35), 0)
		"bolsa":
			_no.rotation = Vector3(deg_to_rad(14), deg_to_rad(-30), 0)
		"amuleto":
			_no.rotation = Vector3(deg_to_rad(8), deg_to_rad(-20), 0)
		_:
			_no.rotation = Vector3(deg_to_rad(20), deg_to_rad(30), 0)
	# enquadra pela caixa da malha já girada
	var caixa := _no.transform * _mi.mesh.get_aabb()
	var centro := caixa.get_center()
	_mi.position = -(_no.basis.inverse() * centro)
	caixa = _no.transform * (_mi.transform * _mi.mesh.get_aabb())
	_cam.size = maxf(caixa.size.x, caixa.size.y) * 1.18
	_cam.position = Vector3(0, 0, maxf(4.0, caixa.size.z * 3.0))
	_cam.near = 0.05
	_cam.far = 50.0
	var cor := Itens.cor_raridade(item.get("raridade", 0))
	_luz_gema.light_color = cor
	_luz_gema.light_energy = 0.4 * item.get("raridade", 0)
	_luz_gema.position = Vector3(0.5, 0.5, 1.5) * _cam.size
