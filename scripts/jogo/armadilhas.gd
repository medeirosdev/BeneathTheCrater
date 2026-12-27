class_name Armadilhas
extends Node
## Armadilhas da sala: ferem o explorador E os inimigos. Atraia inimigos para
## elas. Todas avisam antes (brilho + som); nenhuma dá para aparar.
##   espinhos  placa no chão: brilha, os espinhos sobem, descem (ciclo fixo)
##   jato      totem de pedra: os olhos acendem, depois ele cospe fogo em linha
##   placa     runa de pressão: quem pisa faz cair uma rocha do teto

const COR_PERIGO := Color(1.0, 0.15, 0.08)

var m: Node
var lista: Array[Dictionary] = []


func _init(mundo: Node) -> void:
	m = mundo


func preparar(sala: Sala) -> void:
	lista.clear()
	for a: Dictionary in sala.armadilhas:
		var arm := a.duplicate()
		arm["t"] = fposmod(arm.get("fase", 0.0), _ciclo(arm))
		arm["atingidos"] = []
		match arm["tipo"]:
			"espinhos": _criar_espinhos(sala, arm)
			"jato": _criar_jato(sala, arm)
			"placa": _criar_placa(sala, arm)
		lista.append(arm)


func _ciclo(a: Dictionary) -> float:
	match a["tipo"]:
		"espinhos": return 3.4
		"jato": return 4.2
	return 1.0


# --- Laço -------------------------------------------------------------------------

func processar(delta: float) -> void:
	for a in lista:
		if not is_instance_valid(a.get("no")):
			continue
		match a["tipo"]:
			"espinhos": _espinhos(a, delta)
			"jato": _jato(a, delta)
			"placa": _placa(a, delta)


func _espinhos(a: Dictionary, delta: float) -> void:
	var antes: float = a["t"]
	a["t"] = fmod(a["t"] + delta, 3.4)
	var t: float = a["t"]
	var pontas: Node3D = a["pontas"]
	var mat: StandardMaterial3D = a["mat"]
	# 0-1.7 quieto · 1.7-2.4 aviso · 2.4-3.0 erguido · 3.0-3.4 descendo
	if t < 1.7:
		pontas.scale.y = 0.05
		mat.emission_energy_multiplier = 0.2
		a["atingidos"] = []
	elif t < 2.4:
		pontas.scale.y = 0.05 + 0.06 * absf(sin(t * 40.0))
		mat.emission_energy_multiplier = 1.0 + 3.0 * (t - 1.7) / 0.7
		if antes < 1.7 and _perto_do_jogador(a["pos"], 7.0):
			Som.tocar("perigo", a["pos"], -14.0, 1.6)
	elif t < 3.0:
		if antes < 2.4:
			Som.tocar("bloqueio", a["pos"], -6.0, 0.7)
		pontas.scale.y = minf(1.0, pontas.scale.y + delta * 14.0)
		mat.emission_energy_multiplier = 3.0
		_ferir_area(a, a["pos"], 0.95, 3, "")
	else:
		pontas.scale.y = maxf(0.05, 1.0 - (t - 3.0) / 0.4)
		mat.emission_energy_multiplier = 0.4


func _jato(a: Dictionary, delta: float) -> void:
	var antes: float = a["t"]
	a["t"] = fmod(a["t"] + delta, 4.2)
	var t: float = a["t"]
	var fogo: CPUParticles3D = a["fogo"]
	var faisca: CPUParticles3D = a["faisca"]
	var luz: OmniLight3D = a["luz"]
	var faixa: MeshInstance3D = a["faixa"]
	var olhos: StandardMaterial3D = a["olhos"]
	var brasa: StandardMaterial3D = a["brasa"]
	# 0-2.0 quieto · 2.0-2.9 aviso · 2.9-4.2 fogo
	if t < 2.0:
		fogo.emitting = false
		faisca.emitting = false
		luz.light_energy = 0.3
		faixa.visible = false
		olhos.emission_energy_multiplier = 0.5
		brasa.emission_energy_multiplier = 0.4 + 0.15 * sin(t * 2.0)
		a["atingidos"] = []
	elif t < 2.9:
		var k := (t - 2.0) / 0.9
		olhos.emission_energy_multiplier = 1.0 + 7.0 * k + absf(sin(t * 25.0)) * 2.0
		brasa.emission_energy_multiplier = 0.6 + 3.0 * k
		faisca.emitting = true
		faixa.visible = true
		(faixa.material_override as StandardMaterial3D).albedo_color.a = 0.12 + 0.12 * absf(sin(t * 12.0))
		luz.light_energy = 0.6 + (t - 2.0) * 2.0
		if antes < 2.0 and _perto_do_jogador(a["pos"], 8.0):
			Som.tocar("perigo", a["pos"], -12.0, 1.3)
	else:
		if antes < 2.9:
			Som.tocar("el_fogo", a["pos"], -2.0, 0.8)
		faisca.emitting = false
		fogo.emitting = true
		faixa.visible = false
		olhos.emission_energy_multiplier = 8.0
		brasa.emission_energy_multiplier = 4.0 + sin(t * 30.0)
		luz.light_energy = 4.0 + sin(t * 30.0) * 0.8
		# fere quem está na linha (uma vez a cada 0,6 s)
		a["tick"] = a.get("tick", 0.0) - delta
		if a["tick"] <= 0.0:
			a["tick"] = 0.6
			a["atingidos"] = []
		var dir: Vector3 = a["dir"]
		for k in 5:
			_ferir_area(a, a["pos"] + dir * (0.75 + k * 0.7), 0.5, 2, "fogo")


func _placa(a: Dictionary, delta: float) -> void:
	var mat: StandardMaterial3D = a["mat"]
	a["recarga"] = maxf(0.0, a.get("recarga", 0.0) - delta)
	if a.get("armada", -1.0) >= 0.0:
		a["armada"] -= delta
		mat.emission_energy_multiplier = 2.0 + 2.0 * absf(sin(a["armada"] * 20.0))
		if a["armada"] <= 0.0:
			a["armada"] = -1.0
			a["recarga"] = 4.0
			a["atingidos"] = []
			_ferir_area(a, a["pos"], 1.6, 4, "meteoro")
			m._explosao(a["pos"] + Vector3(0, 0.4, 0), ["meteoro"], 1.4)
			m._poeira(a["pos"], 1.4)
			m.tremer(0.4)
			Som.tocar("explosao_bolsa", a["pos"], -2.0, 0.8)
			if is_instance_valid(a.get("marca")):
				(a["marca"] as Node).queue_free()
			if is_instance_valid(a.get("rocha")):
				(a["rocha"] as Node).queue_free()
		return
	mat.emission_energy_multiplier = 0.25 if a["recarga"] > 0.0 else 1.0 + 0.5 * sin(m._tempo * 3.0)
	if a["recarga"] > 0.0:
		return
	var pisou: bool = m._dist_chao(a["pos"]) < 0.6 and not m._morto
	if not pisou:
		for e in m.sala.inimigos:
			var rig: RigVoxel = e["rig"]
			if rig.locomocao != RigVoxel.Locomocao.FLUTUANTE and Vector2(rig.position.x - a["pos"].x, rig.position.z - a["pos"].z).length() < 0.6:
				pisou = true
				break
	if pisou:
		a["armada"] = 1.0
		Som.tocar("ui_mover", a["pos"], -2.0, 0.5)
		Som.tocar("meteoro_cai", a["pos"], -2.0)
		a["marca"] = m.ia._marca_chao(a["pos"], 1.6, 1.0, true)
		var rocha := MeshInstance3D.new()
		rocha.mesh = ModelosVoxel.obter("cristais_gelo") if m.sala.def.get("bioma", "") == "cristal" else _rocha()
		m.sala.add_child(rocha)
		rocha.position = a["pos"] + Vector3(0, 7.0, 0)
		var tw := rocha.create_tween()
		tw.tween_property(rocha, "position:y", 0.3, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		a["rocha"] = rocha


# --- Dano -------------------------------------------------------------------------

func _ferir_area(a: Dictionary, centro: Vector3, raio: float, dano: int, elemento: String) -> void:
	var atingidos: Array = a["atingidos"]
	var esc: float = 1.0 + 0.2 * (m.sala.def.get("andar", 1) - 1)
	if not atingidos.has("jogador") and m._dist_chao(centro) < raio and not m._morto:
		atingidos.append("jogador")
		m.receber_golpe({
			"dano": maxi(1, roundi(dano * esc)), "perigo": true, "origem": centro, "dono": {"nome": "armadilha"},
			"tipo": "armadilha", "elemento": elemento, "lento": 0.0,
		})
	for e in m.sala.inimigos.duplicate():
		if atingidos.has(e):
			continue
		var rig: RigVoxel = e["rig"]
		if rig.locomocao == RigVoxel.Locomocao.FLUTUANTE and a["tipo"] == "espinhos":
			continue
		if Vector2(rig.position.x - centro.x, rig.position.z - centro.z).length() < raio:
			atingidos.append(e)
			m.ia.iniciar(e)
			m.ia.ganhar_postura(e, 30.0)
			m._dano_inimigo(e, maxi(1, roundi(dano * 1.5 * esc)))


## Placa pronta com o jogador em cima/perto: a IA corre para pisar nela.
func placa_para(jogador: Vector3, inimigo: Vector3) -> Vector3:
	for a in lista:
		if a["tipo"] != "placa" or a.get("recarga", 0.0) > 0.0 or a.get("armada", -1.0) >= 0.0:
			continue
		var p: Vector3 = a["pos"]
		if Vector2(jogador.x - p.x, jogador.z - p.z).length() < 1.5 and Vector2(inimigo.x - p.x, inimigo.z - p.z).length() < 4.5:
			return p
	return Vector3.INF


## Espinhos/jato perigosos perto de `p` (para empurrar o jogador para dentro).
func perigosa_perto(p: Vector3, raio: float) -> Vector3:
	var melhor := Vector3.INF
	var menor := raio
	for a in lista:
		if a["tipo"] == "placa":
			continue
		var q: Vector3 = a["pos"]
		var d := Vector2(p.x - q.x, p.z - q.z).length()
		if d < menor and d > 0.4:
			menor = d
			melhor = q
	return melhor


func _perto_do_jogador(p: Vector3, d: float) -> bool:
	return m._dist_chao(p) < d


# --- Visual -------------------------------------------------------------------------

func _mat(cor: Color, brilho: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cor
	mat.emission_enabled = true
	mat.emission = cor
	mat.emission_energy_multiplier = brilho
	mat.roughness = 0.6
	return mat


func _caixa(tam: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = tam
	bx.material = mat
	mi.mesh = bx
	return mi


func _criar_espinhos(sala: Sala, a: Dictionary) -> void:
	var no := Node3D.new()
	no.position = a["pos"]
	var base := _caixa(Vector3(1.7, 0.08, 1.7), _mat(Color("#2a2a30"), 0.0))
	base.position.y = 0.3
	no.add_child(base)
	var mat := _mat(COR_PERIGO, 0.2)
	a["mat"] = mat
	# sem brilho vermelho: o aviso é a ponta dos espinhos tremendo na placa
	for i in 4:
		for j in 4:
			var furo := _caixa(Vector3(0.14, 0.02, 0.14), _mat(Color("#121216"), 0.0))
			furo.position = Vector3(-0.6 + i * 0.4, 0.345, -0.6 + j * 0.4)
			no.add_child(furo)
	var pontas := Node3D.new()
	pontas.position.y = 0.34
	var mat_ponta := _mat(Color("#c8d4e0"), 0.0)
	mat_ponta.metallic = 0.8
	for i in 4:
		for j in 4:
			var p := MeshInstance3D.new()
			var cone := CylinderMesh.new()
			cone.top_radius = 0.0
			cone.bottom_radius = 0.1
			cone.height = 1.25
			cone.radial_segments = 4
			cone.material = mat_ponta
			p.mesh = cone
			p.position = Vector3(-0.6 + i * 0.4, 0.62, -0.6 + j * 0.4)
			pontas.add_child(p)
	pontas.scale.y = 0.05
	no.add_child(pontas)
	a["pontas"] = pontas
	sala.add_child(no)
	a["no"] = no


func _criar_jato(sala: Sala, a: Dictionary) -> void:
	var no := Node3D.new()
	no.position = a["pos"]
	var dir: Vector3 = a["dir"]
	# o totem: pedestal, coluna com rachas de brasa e cabeça de olhos acesos
	var corpo := Node3D.new()
	corpo.rotation.y = atan2(dir.x, dir.z)
	no.add_child(corpo)
	var pedra := _mat(Color("#4b4240"), 0.0)
	pedra.roughness = 0.95
	var escura := _mat(Color("#2e2726"), 0.0)
	escura.roughness = 0.95
	var brasa := _mat(Color("#ff5a1a"), 0.4)
	var olhos := _mat(Color("#ffb03a"), 0.5)
	a["brasa"] = brasa
	a["olhos"] = olhos
	var partes := [
		[Vector3(0.95, 0.2, 0.95), Vector3(0, 0.38, 0), escura],
		[Vector3(0.7, 0.12, 0.7), Vector3(0, 0.54, 0), pedra],
		[Vector3(0.58, 0.62, 0.58), Vector3(0, 0.9, 0), pedra],
		[Vector3(0.62, 0.06, 0.62), Vector3(0, 0.78, 0), brasa],
		[Vector3(0.62, 0.05, 0.62), Vector3(0, 1.02, 0), brasa],
		[Vector3(0.82, 0.52, 0.74), Vector3(0, 1.46, 0), escura],
		[Vector3(0.9, 0.1, 0.8), Vector3(0, 1.75, 0), pedra],
		# chifres
		[Vector3(0.12, 0.3, 0.12), Vector3(0.38, 1.9, -0.05), pedra],
		[Vector3(0.12, 0.3, 0.12), Vector3(-0.38, 1.9, -0.05), pedra],
		# olhos e boca (na frente, +Z local)
		[Vector3(0.16, 0.08, 0.04), Vector3(0.18, 1.56, 0.38), olhos],
		[Vector3(0.16, 0.08, 0.04), Vector3(-0.18, 1.56, 0.38), olhos],
		[Vector3(0.4, 0.16, 0.06), Vector3(0, 1.34, 0.38), brasa],
		[Vector3(0.5, 0.05, 0.08), Vector3(0, 1.25, 0.4), escura],
	]
	for pt: Array in partes:
		var c := _caixa(pt[0], pt[2])
		c.position = pt[1]
		corpo.add_child(c)
	var faixa := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(0.9, 0.01, 3.6)
	faixa.mesh = bx
	var mf := StandardMaterial3D.new()
	mf.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mf.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mf.albedo_color = Color(COR_PERIGO.r, COR_PERIGO.g, COR_PERIGO.b, 0.2)
	faixa.material_override = mf
	faixa.position = dir * 2.3 + Vector3(0, 0.36, 0)
	faixa.rotation.y = atan2(dir.x, dir.z)
	faixa.visible = false
	no.add_child(faixa)
	a["faixa"] = faixa
	var fogo: CPUParticles3D = m._fx("fogo", "aura", 2.0)
	fogo.amount = 90
	fogo.lifetime = 0.55
	fogo.emitting = false
	fogo.direction = dir + Vector3(0, -0.2, 0)
	fogo.spread = 8.0
	fogo.gravity = Vector3(0, 2.2, 0)
	fogo.initial_velocity_min = 5.5
	fogo.initial_velocity_max = 7.0
	fogo.scale_amount_min = 2.0
	fogo.scale_amount_max = 4.0
	fogo.position = dir * 0.45 + Vector3(0, 1.34, 0)
	no.add_child(fogo)
	a["fogo"] = fogo
	var faisca: CPUParticles3D = m._fx("fogo", "aura", 1.0)
	faisca.amount = 16
	faisca.emitting = false
	faisca.position = dir * 0.42 + Vector3(0, 1.34, 0)
	no.add_child(faisca)
	a["faisca"] = faisca
	var luz := OmniLight3D.new()
	luz.light_color = Color("#ff6a2a")
	luz.omni_range = 4.0
	luz.light_energy = 0.3
	luz.position = Vector3(0, 1.2, 0) + dir * 1.4
	no.add_child(luz)
	a["luz"] = luz
	sala.add_child(no)
	a["no"] = no


func _criar_placa(sala: Sala, a: Dictionary) -> void:
	var no := Node3D.new()
	no.position = a["pos"]
	var base := _caixa(Vector3(1.1, 0.06, 1.1), _mat(Color("#2c2a33"), 0.0))
	base.position.y = 0.3
	no.add_child(base)
	var mat := _mat(Color("#ff7a2a"), 1.0)
	a["mat"] = mat
	# runa: um losango e uma cruz
	for k in 4:
		var barra := _caixa(Vector3(0.62, 0.02, 0.06), mat)
		barra.position = Vector3(0, 0.34, 0) + Vector3(cos(k * PI * 0.5 + PI * 0.25), 0, sin(k * PI * 0.5 + PI * 0.25)) * 0.22
		barra.rotation.y = -k * PI * 0.5 + PI * 0.25 + PI * 0.5
		no.add_child(barra)
	var centro := _caixa(Vector3(0.14, 0.03, 0.14), mat)
	centro.position.y = 0.34
	no.add_child(centro)
	sala.add_child(no)
	a["no"] = no


static var _malha_rocha: ArrayMesh


func _rocha() -> ArrayMesh:
	if _malha_rocha == null:
		var v := VoxelBuilder.new(0.1)
		for x in range(-6, 7):
			for y in range(-5, 6):
				for z in range(-6, 7):
					var r := Vector3(x, y * 1.2, z).length()
					if r < 5.8 + VoxelBuilder.aleatorio(Vector3i(x, y, z), 5) * 1.2:
						var brasa := VoxelBuilder.aleatorio(Vector3i(x, y, z), 9) > 0.9
						v.por(Vector3i(x, y, z), Color("#ff6a2a") if brasa else Color("#3a3238").lerp(Color("#5a4c50"), VoxelBuilder.aleatorio(Vector3i(x / 2, y / 2, z / 2), 3)), 1.0 if brasa else 0.0)
		_malha_rocha = v.construir()
	return _malha_rocha
