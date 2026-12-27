class_name MarcaPorta
extends Node3D
## Sinal de porta SEM texto, feito com o próprio mundo:
##   inexplorada  névoa fria escorrendo pelo vão + brilho azulado lá dentro
##   rota         luz quente de tocha vindo do outro lado, brasas saindo e as
##                runas do batente acendendo devagar (é por aqui)
##   selo         brilho ciano pulsando (a câmara do guardião)
##   fogueira     luz amarela e quente, fraca
##   visitada     nada: vão escuro

const COR_NEVOA := Color(0.62, 0.78, 1.0)
const COR_ROTA := Color(1.0, 0.62, 0.28)
const COR_SELO := Color(0.35, 0.88, 1.0)
const COR_FOGUEIRA := Color(1.0, 0.78, 0.4)

var _luz: OmniLight3D
var _energia := 0.0
var _runas: StandardMaterial3D
var _estado := ""
var _t := 0.0


static func criar(sala: Sala, dir: String, estado: String) -> MarcaPorta:
	var m := MarcaPorta.new()
	m._estado = estado
	m._t = randf() * 5.0
	var n := sala._normal_porta(dir)
	m.position = sala.pos_porta(dir)
	m.rotation.y = atan2(n.x, n.z)
	sala.add_child(m)
	# toda porta tem a parede de névoa no vão (a do guardião é dourada)
	m._parede_nevoa(Color(1.0, 0.9, 0.62) if estado == "selo" else Color(0.86, 0.9, 1.0), 0.8 if estado == "selo" else 0.6)
	match estado:
		"inexplorada":
			m._por_luz(COR_NEVOA, 0.7, 2.6)
			m._nevoa(COR_NEVOA)
		"rota":
			m._por_luz(COR_ROTA, 1.6, 3.6)
			m._nevoa(COR_NEVOA * Color(1, 1, 1, 0.6))
			m._brasas()
			m._batente()
		"selo":
			m._por_luz(COR_SELO, 1.2, 3.2)
		"fogueira":
			m._por_luz(COR_FOGUEIRA, 0.7, 2.6)
	return m


static var _shader_nevoa: Shader


## Cortina de névoa branca preenchendo o vão (como nas portas de chefe).
func _parede_nevoa(cor: Color, forca: float) -> void:
	if _shader_nevoa == null:
		_shader_nevoa = load("res://assets/shaders/nevoa_porta.gdshader")
	# três véus em profundidades diferentes: parallax dá volume à cortina
	var semente := randf() * 50.0
	for k in 3:
		var mat := ShaderMaterial.new()
		mat.shader = _shader_nevoa
		mat.set_shader_parameter("cor", cor)
		mat.set_shader_parameter("forca", forca * [1.0, 0.85, 0.7][k])
		mat.set_shader_parameter("semente", semente + k * 7.3)
		mat.set_shader_parameter("camada", k / 2.0)
		var q := QuadMesh.new()
		q.size = Vector2(1.4 - k * 0.06, 2.4)
		var mi := MeshInstance3D.new()
		mi.mesh = q
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0, 1.2, -0.08 + k * 0.16)
		add_child(mi)
	var luz := OmniLight3D.new()
	luz.light_color = cor
	luz.light_energy = 0.5
	luz.omni_range = 2.0
	luz.position = Vector3(0, 1.0, 0.5)
	add_child(luz)


## Luz do outro lado do vão: ilumina o chão na frente da porta.
func _por_luz(cor: Color, energia: float, alcance: float) -> void:
	_luz = OmniLight3D.new()
	_luz.light_color = cor
	_luz.light_energy = energia
	_luz.omni_range = alcance
	_luz.omni_attenuation = 1.4
	_luz.shadow_enabled = false
	_luz.position = Vector3(0, 1.0, 0.7)
	_energia = energia
	add_child(_luz)


func _material_suave(cor: Color) -> StandardMaterial3D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 64
	tex.height = 64
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = tex
	mat.albedo_color = cor
	return mat


## Névoa rasteira saindo do vão para dentro da sala.
func _nevoa(cor: Color) -> void:
	var p := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.9, 0.9)
	quad.material = _material_suave(Color(cor.r, cor.g, cor.b, 0.16 * cor.a))
	p.mesh = quad
	p.amount = 14
	p.lifetime = 3.6
	p.preprocess = 3.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.45, 0.05, 0.15)
	p.direction = Vector3(0, 0.05, -1)
	p.spread = 25.0
	p.initial_velocity_min = 0.25
	p.initial_velocity_max = 0.5
	p.gravity = Vector3.ZERO
	p.damping_min = 0.05
	p.damping_max = 0.1
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.5
	var curva := Curve.new()
	curva.add_point(Vector2(0, 0.4))
	curva.add_point(Vector2(0.5, 1.0))
	curva.add_point(Vector2(1, 1.3))
	p.scale_amount_curve = curva
	var cor_vida := Gradient.new()
	cor_vida.set_color(0, Color(1, 1, 1, 0))
	cor_vida.add_point(0.25, Color(1, 1, 1, 1))
	cor_vida.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = cor_vida
	p.position = Vector3(0, 0.25, 0.25)
	add_child(p)


## Brasas quentes vindo do outro lado (só na porta da rota).
func _brasas() -> void:
	var p := CPUParticles3D.new()
	var cubo := BoxMesh.new()
	cubo.size = Vector3.ONE * 0.035
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.6, 0.25)
	cubo.material = mat
	p.mesh = cubo
	p.amount = 10
	p.lifetime = 2.4
	p.preprocess = 2.4
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.5, 0.6, 0.1)
	p.direction = Vector3(0, 0.6, -1)
	p.spread = 30.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.7
	p.gravity = Vector3(0, 0.15, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var cor_vida := Gradient.new()
	cor_vida.set_color(0, Color(1, 0.7, 0.3, 0))
	cor_vida.add_point(0.15, Color(1, 0.7, 0.3, 1))
	cor_vida.set_color(1, Color(1, 0.3, 0.1, 0))
	p.color_ramp = cor_vida
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p.position = Vector3(0, 0.9, 0.35)
	add_child(p)


## Runas no batente do arco que acendem e apagam devagar.
func _batente() -> void:
	_runas = StandardMaterial3D.new()
	_runas.albedo_color = Color(0.25, 0.12, 0.05)
	_runas.emission_enabled = true
	_runas.emission = COR_ROTA
	_runas.emission_energy_multiplier = 1.0
	for lado: float in [-1.0, 1.0]:
		for k in 4:
			var r := MeshInstance3D.new()
			var b := BoxMesh.new()
			b.size = Vector3(0.05, 0.14, 0.03)
			b.material = _runas
			r.mesh = b
			r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			r.position = Vector3(0.66 * lado, 0.35 + k * 0.48, -0.02)
			add_child(r)


func _process(delta: float) -> void:
	_t += delta
	if _luz:
		var tremula := 1.0
		match _estado:
			"rota", "fogueira":
				tremula = 0.85 + 0.1 * sin(_t * 11.0) + 0.05 * sin(_t * 23.0 + 1.0)
			"selo":
				tremula = 0.7 + 0.3 * sin(_t * 2.2)
			_:
				tremula = 0.85 + 0.15 * sin(_t * 1.3)
		_luz.light_energy = _energia * tremula
	if _runas:
		_runas.emission_energy_multiplier = 0.6 + 2.2 * pow(0.5 + 0.5 * sin(_t * 1.8), 2.0)
