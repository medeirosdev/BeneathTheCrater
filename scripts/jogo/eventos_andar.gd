class_name EventosAndar
extends Node
## Eventos aleatórios do andar: nevasca, chuva (alaga a sala), tremor, névoa,
## chuva de brasas, aurora e maré de almas. Cada um mexe no mundo e na tela.

const EVENTOS := {
	"nevasca": {"nome": "Nevasca", "modo": 1, "aviso": "Uma nevasca desce pela cratera  ·  inimigos enxergam menos", "fim": "A nevasca passa",
		"pesos": {"gelo": 3, "cristal": 3, "abismo": 1, "ossuario": 1}},
	"chuva": {"nome": "Chuva", "modo": 2, "aviso": "Chove dentro da cratera  ·  as fogueiras se apagam e as salas alagam", "fim": "A chuva para  ·  as fogueiras voltam a acender",
		"pesos": {"floresta": 3, "ossuario": 2, "maquinas": 2, "gelo": 1, "cristal": 1, "abismo": 1}},
	"tremor": {"nome": "Tremor", "modo": 7, "aviso": "A cratera treme  ·  pedras despencam do teto", "fim": "O chão se acalma",
		"pesos": {"gelo": 1, "ossuario": 1, "floresta": 1, "brasa": 2, "maquinas": 2, "cristal": 2, "abismo": 1}},
	"nevoa": {"nome": "Névoa", "modo": 3, "aviso": "Uma névoa densa sobe do fundo  ·  ninguém enxerga longe", "fim": "A névoa se dissipa",
		"pesos": {"ossuario": 3, "floresta": 2, "abismo": 3, "gelo": 1, "cristal": 1, "maquinas": 1}},
	"brasas": {"nome": "Chuva de brasas", "modo": 4, "aviso": "Brasas caem das fendas  ·  fuja das marcas no chão", "fim": "As brasas apagam",
		"pesos": {"brasa": 4, "maquinas": 2}},
	"aurora": {"nome": "Aurora", "modo": 5, "aviso": "Uma aurora atravessa a cratera  ·  a vida volta devagar", "fim": "A aurora some",
		"pesos": {"gelo": 2, "cristal": 2, "ossuario": 1, "floresta": 1, "brasa": 1, "maquinas": 1, "abismo": 1}},
	"almas": {"nome": "Maré de almas", "modo": 6, "aviso": "Uma maré de almas sobe  ·  cada morte rende o dobro", "fim": "A maré de almas baixa",
		"pesos": {"gelo": 1, "ossuario": 1, "floresta": 1, "brasa": 1, "maquinas": 1, "cristal": 1, "abismo": 2}},
	"eclipse": {"nome": "Eclipse", "modo": 8, "aviso": "Algo cobre a luz da cratera  ·  todas as salas no breu", "fim": "A luz volta pela cratera",
		"pesos": {"gelo": 1, "ossuario": 2, "floresta": 1, "brasa": 1, "maquinas": 1, "cristal": 1, "abismo": 2}},
	"magnetica": {"nome": "Tempestade magnética", "modo": 9, "aviso": "O ar estala  ·  metal puxa metal, flechas fazem curva", "fim": "A tempestade magnética passa",
		"pesos": {"maquinas": 3, "cristal": 2, "gelo": 1, "brasa": 1}},
	"cinzas": {"nome": "Chuva de cinzas", "modo": 10, "aviso": "Cinzas caem do alto  ·  as fogueiras se apagam", "fim": "As cinzas assentam; as fogueiras reacendem",
		"pesos": {"brasa": 3, "ossuario": 1, "maquinas": 1, "floresta": 1}},
	"lua_sangue": {"nome": "Lua de sangue", "modo": 11, "aviso": "Uma lua vermelha sobe  ·  almas em dobro, mas os mortos levantam uma vez", "fim": "A lua de sangue se põe",
		"pesos": {"gelo": 1, "ossuario": 2, "floresta": 1, "brasa": 1, "maquinas": 1, "cristal": 1, "abismo": 2}},
}

## Para testes: --evento=chuva começa logo com esse evento.
static var forcado := ""
var m: Node  # exploracao
var atual := ""
var _t := 25.0
var _intens := 0.0
var _andar_ref: Dictionary = {}
var _queda_t := 0.0
var _cura_t := 0.0
## Alagamento: 0 seco, 1 cheio.
var nivel_agua := 0.0
var _agua: MeshInstance3D
var _sala_agua: Node
var _tela: ColorRect
var _mat: ShaderMaterial
var _chuva: CPUParticles3D
var _brasas: CPUParticles3D
var _almas: CPUParticles3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	var camada := CanvasLayer.new()
	camada.layer = -1
	add_child(camada)
	_tela = ColorRect.new()
	_tela.set_anchors_preset(Control.PRESET_FULL_RECT)
	_tela.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/shaders/clima_tela.gdshader")
	_tela.material = _mat
	_tela.visible = false
	camada.add_child(_tela)
	_chuva = _particulas(Vector3(0.025, 0.55, 0.025), Color(0.7, 0.85, 1.0, 0.55), 1400, 0.7)
	_chuva.gravity = Vector3(1.0, -30.0, 0.0)
	_chuva.direction = Vector3(0, -1, 0)
	_chuva.initial_velocity_min = 9.0
	_chuva.initial_velocity_max = 12.0
	_brasas = _particulas(Vector3.ONE * 0.06, Color(4.0, 1.6, 0.3), 260, 4.0)
	_brasas.gravity = Vector3(0.4, -0.9, 0.2)
	_brasas.initial_velocity_min = 0.2
	_brasas.initial_velocity_max = 0.8
	_almas = _particulas(Vector3.ONE * 0.07, Color(2.2, 1.2, 4.0), 180, 3.5)
	_almas.gravity = Vector3(0, 0.6, 0)
	_almas.emission_box_extents = Vector3(9, 0.2, 8)


func _particulas(tam: Vector3, cor: Color, qtd: int, vida: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var caixa := BoxMesh.new()
	caixa.size = tam
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = cor
	caixa.material = mat
	p.mesh = caixa
	p.amount = qtd
	p.lifetime = vida
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(12, 0.5, 10)
	p.emitting = false
	p.local_coords = false
	add_child(p)
	return p


func mult_visao() -> float:
	match atual:
		"nevoa": return lerpf(1.0, 0.8, _intens)
		"aurora": return lerpf(1.0, 0.9, _intens)
	return 1.0


func mult_almas() -> int:
	return 2 if atual in ["almas", "lua_sangue"] else 1


func processar(delta: float) -> void:
	if not is_same(m.andar, _andar_ref):
		_andar_ref = m.andar
		_encerrar(false)
		_t = 1.0 if forcado != "" else 25.0
		nivel_agua = 0.0
	# co-op: quem sorteia o evento é o anfitrião (ele avisa os outros)
	var manda: bool = m.coop == null or m.coop.host()
	_t -= delta
	if _t <= 0.0 and manda:
		if atual == "":
			_comecar()
		else:
			_encerrar(true)
			if m.coop:
				m.coop.enviar_evento("")
	_intens = move_toward(_intens, 1.0 if atual != "" else 0.0, delta / (4.0 if atual != "" else 5.0))
	_tela.visible = _intens > 0.01
	_mat.set_shader_parameter("intensidade", _intens)
	var vp := get_viewport().get_visible_rect().size
	_mat.set_shader_parameter("proporcao", Vector2(vp.x / maxf(vp.y, 1.0), 1.0))
	var pj: Vector3 = m.jogador.position
	_chuva.position = pj + Vector3(-1.5, 7.0, 0)
	_brasas.position = pj + Vector3(0, 6.0, 0)
	_almas.position = Vector3(pj.x, 0.2, pj.z)
	_processar_atual(delta)
	_alagar(delta)


## Cliente do co-op: o anfitrião mandou começar (ou acabar, com "").
func forcar(nome: String) -> void:
	if nome == "":
		_encerrar(true)
	elif EVENTOS.has(nome):
		if atual != "":
			_encerrar(false)
		_comecar(nome)
	_t = 999.0


func _comecar(escolhido := "") -> void:
	if escolhido != "":
		atual = escolhido
		_iniciar_atual()
		return
	var b: String = m.andar.get("bioma", "gelo")
	var total := 0
	for k: String in EVENTOS:
		total += EVENTOS[k]["pesos"].get(b, 0)
	var sorte := _rng.randi_range(1, maxi(total, 1))
	for k: String in EVENTOS:
		sorte -= EVENTOS[k]["pesos"].get(b, 0)
		if sorte <= 0:
			atual = k
			break
	if forcado != "":
		atual = forcado
	if atual == "":
		return
	if m.coop:
		m.coop.enviar_evento(atual)
	_iniciar_atual()


func _iniciar_atual() -> void:
	_t = _rng.randf_range(30.0, 45.0)
	_mat.set_shader_parameter("modo", EVENTOS[atual]["modo"])
	m._avisar_item(EVENTOS[atual]["aviso"])
	Som.tocar("perigo" if atual in ["tremor", "brasas"] else "despertar", null, -10.0, 0.6)
	match atual:
		"nevasca":
			m.nevasca = true
			m._nevasca_fx.emitting = true
		"chuva": _chuva.emitting = true
		"brasas": _brasas.emitting = true
		"almas": _almas.emitting = true
		"tremor": m.tremer(0.6)
		"eclipse": m.ideias.eclipse(true)
		"cinzas", "chuva":
			if m._sentado:
				m._levantar()


func _encerrar(avisar: bool) -> void:
	if atual != "" and avisar:
		m._avisar_item(EVENTOS[atual]["fim"])
	if atual == "eclipse":
		atual = ""
		m.ideias.eclipse(false)
	if atual == "nevasca" or m.nevasca:
		m.nevasca = false
		if m._nevasca_fx:
			m._nevasca_fx.emitting = false
	_chuva.emitting = false
	_brasas.emitting = false
	_almas.emitting = false
	atual = ""
	_t = _rng.randf_range(45.0, 80.0)


func _seguro() -> bool:
	return m.sala.def.get("tipo", "") in ["acampamento", "relicario"] or m._transicao


func _processar_atual(delta: float) -> void:
	# névoa comum por distância (a volumétrica saiu: pesava demais)
	var alvo_dens: float = 0.02 if m.sala.escuro else 0.012
	match atual:
		"nevasca": alvo_dens = 0.024
		"nevoa": alvo_dens = 0.032
		"chuva": alvo_dens = 0.017
	if m._env:
		m._env.fog_density = move_toward(m._env.fog_density, alvo_dens, delta * 0.01)
	Som.vento_extra = move_toward(Som.vento_extra, 1.0 if atual in ["nevasca", "chuva"] else 0.0, delta * 0.3)
	if m._nevasca_fx:
		m._nevasca_fx.position = m.jogador.position + Vector3(-4, 5, 0)
	match atual:
		"tremor":
			_queda_t -= delta
			if _queda_t <= 0.0 and not _seguro():
				_queda_t = _rng.randf_range(2.5, 5.0)
				m.tremer(0.45)
				Som.tocar("golem_passo", m.jogador.position, -4.0, 0.5)
				_queda(_perto_do_jogador(2.2), "poeira", 3)
		"brasas":
			_queda_t -= delta
			if _queda_t <= 0.0 and not _seguro():
				_queda_t = _rng.randf_range(3.0, 5.5)
				# metade das brasas cai perto de inimigos: dá para usar a seu favor
				var onde := _perto_do_jogador(2.5)
				if not m.sala.inimigos.is_empty() and _rng.randf() < 0.5:
					var e: Dictionary = m.sala.inimigos[_rng.randi() % m.sala.inimigos.size()]
					onde = (e["rig"] as Node3D).position
					onde.y = 0.0
				_queda(onde, "fogo", 1)
		"aurora":
			_cura_t += delta
			if _cura_t >= 9.0:
				_cura_t = 0.0
				if m.vida < m._vida_max():
					m._curar(1)
					m.flutuante(m.jogador.position + Vector3(0, 2.0, 0), "+1", Color("#7aff9a"))


func _perto_do_jogador(raio: float) -> Vector3:
	var p: Vector3 = m.jogador.position
	var a := _rng.randf() * TAU
	var r := _rng.randf_range(0.0, raio)
	var alvo := Vector3(p.x + cos(a) * r, 0, p.z + sin(a) * r)
	alvo.x = clampf(alvo.x, -m.sala.w + 1.0, m.sala.w - 1.0)
	alvo.z = clampf(alvo.z, -m.sala.d + 1.0, m.sala.d - 1.0)
	return alvo


## Pedra ou brasa caindo: sombra no chão primeiro, depois o impacto.
func _queda(onde: Vector3, elemento: String, dano_base: int) -> void:
	var raio := 0.9
	var marca_ref: WeakRef = weakref(m.ia._marca_chao(onde, raio, 1.1, true))
	var sala_id: int = m.sala.def["id"]
	var pedra := _estalactite(elemento)
	m.sala.add_child(pedra)
	pedra.position = onde + Vector3(0, 11.0, 0)
	pedra.rotation.y = _rng.randf() * TAU
	var tw := pedra.create_tween()
	tw.tween_interval(0.35)
	tw.tween_property(pedra, "position:y", 1.0, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(pedra.queue_free)
	get_tree().create_timer(1.1).timeout.connect(func():
		var marca := marca_ref.get_ref() as Node3D
		if marca:
			marca.queue_free()
		if m.sala == null or m.sala.def["id"] != sala_id or m._morto:
			return
		m._explosao_leve(onde + Vector3(0, 0.3, 0), elemento, 1.2)
		Som.tocar("impacto_pesado" if elemento == "poeira" else "projetil_fogo", onde, -2.0, 0.8)
		var pj: Vector3 = m.jogador.position
		if Vector2(pj.x - onde.x, pj.z - onde.z).length() < raio and m._altura <= 0.05:
			m.receber_golpe({"dano": dano_base + m._numero / 3, "perigo": true, "origem": onde,
				"dono": {"titulo": "uma pedra do teto" if elemento == "poeira" else "uma brasa"}, "tipo": "area_alvo"})
		for e in m.sala.inimigos.duplicate():
			var r: Node3D = e["rig"]
			if Vector2(r.position.x - onde.x, r.position.z - onde.z).length() < raio + 0.3:
				if elemento == "fogo":
					e["queima"] = 3.0
					e["queima_dps"] = 0.8
				else:
					e["hp"] = maxi(1, e["hp"] - 3))


## Estalactite que despenca: um cone grande de pedra (ou brasa), ponta para baixo.
func _estalactite(elemento: String) -> Node3D:
	var no := Node3D.new()
	var mat := StandardMaterial3D.new()
	if elemento == "fogo":
		mat.albedo_color = Color("#5a2a1a")
		mat.emission_enabled = true
		mat.emission = Color("#ff6a20")
		mat.emission_energy_multiplier = 2.5
	else:
		mat.albedo_color = Color("#6a5c58")
		mat.roughness = 0.95
	for i in 3:
		var cone := CylinderMesh.new()
		cone.top_radius = [0.75, 0.4, 0.3][i]
		cone.bottom_radius = 0.0
		cone.height = [2.2, 1.3, 1.0][i]
		cone.radial_segments = 6
		cone.rings = 1
		cone.material = mat
		var mi := MeshInstance3D.new()
		mi.mesh = cone
		mi.position = [Vector3(0, 1.1, 0), Vector3(0.45, 1.5, 0.2), Vector3(-0.35, 1.6, -0.3)][i]
		no.add_child(mi)
	# rastro de poeira caindo junto, para enxergar de longe
	var rastro := CPUParticles3D.new()
	rastro.amount = 24
	rastro.lifetime = 0.5
	rastro.mesh = BoxMesh.new()
	(rastro.mesh as BoxMesh).size = Vector3.ONE * 0.12
	var mp := StandardMaterial3D.new()
	mp.albedo_color = Color("#ff9a40") if elemento == "fogo" else Color("#a89890")
	if elemento == "fogo":
		mp.emission_enabled = true
		mp.emission = mp.albedo_color
		mp.emission_energy_multiplier = 3.0
	(rastro.mesh as BoxMesh).material = mp
	rastro.position.y = 2.2
	rastro.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	rastro.emission_sphere_radius = 0.6
	rastro.gravity = Vector3(0, 6.0, 0)
	no.add_child(rastro)
	return no


## Chuva enche a sala de água; parou, a água escorre.
func _alagar(delta: float) -> void:
	var chovendo := atual == "chuva"
	nivel_agua = move_toward(nivel_agua, 1.0 if chovendo else 0.0, delta / (10.0 if chovendo else 8.0))
	RenderingServer.global_shader_parameter_set("molhado", clampf(nivel_agua * 2.5, 0.0, 1.0))
	if m.sala == null:
		return
	if nivel_agua <= 0.001:
		if is_instance_valid(_agua):
			_agua.queue_free()
		_agua = null
		return
	if not is_instance_valid(_agua) or _sala_agua != m.sala:
		if is_instance_valid(_agua):
			_agua.queue_free()
		_agua = Sala._agua(Vector2(m.sala.w * 2.0 - 0.3, m.sala.d * 2.0 - 0.3))
		m.sala.add_child(_agua)
		_sala_agua = m.sala
	_agua.position = Vector3(0, 0.06 + 0.24 * nivel_agua, 0)
	if nivel_agua > 0.45 and m._altura <= 0.05:
		m._na_agua = true
