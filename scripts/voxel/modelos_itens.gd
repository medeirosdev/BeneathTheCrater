class_name ModelosItens
extends RefCounted
## Modelos voxel dos itens: cada base tem uma forma; o material pinta o metal
## (ou o tecido) e a raridade acende gemas, runas e bordas.
## Armas e amuletos: 1 voxel = 0,045 m, em pé (lâmina para cima).
## Capacetes: 1 voxel = 0,1 m, na escala da cabeça do explorador.

const MADEIRA := Color("#6b4429")
const MADEIRA_ESC := Color("#4a2d1a")
const COURO := Color("#3e281b")
const CORRENTE := Color("#9a8f80")

static var _cache: Dictionary = {}


static func malha(item: Dictionary) -> ArrayMesh:
	var chave := "%s|%s|%d|%s|%d|%s" % [item["base"], item["material"], item["raridade"], item.get("unico", false), item.get("nivel", 0), item.get("sem_corda", false)]
	if not _cache.has(chave):
		_cache[chave] = _criar(item)
	return _cache[chave]


## Centro da mão do explorador em relação ao ombro (pivô do braço).
const MAO := Vector3(0.0, -0.7, 0.05)
## Onde cada arma é segurada (m a partir da base do cabo).
const EMPUNHADURA := {
	"espada": 0.12, "adaga": 0.08, "machado": 0.18, "martelo": 0.16, "lanca": 0.45,
	"foice": 0.22, "picareta": 0.16, "cajado": 0.4, "maca": 0.14, "montante": 0.22,
	"marreta": 0.3, "besta": 0.12, "garras": 0.04, "mangual": 0.1, "tridente": 0.45,
	"cimitarra": 0.12,
}


## Prende a arma no explorador: na mão (direita; arco na esquerda) ou
## pendurada na cintura. A empunhadura cai exatamente no centro da luva.
static func prender(rig: RigVoxel, item: Dictionary, na_mao: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var base: String = item["base"]
	if base == "arco" and na_mao:
		# na mão a corda é de verdade (o rig puxa só ela até a outra mão)
		var sem := item.duplicate()
		sem["sem_corda"] = true
		mi.mesh = malha(sem)
	else:
		mi.mesh = malha(item)
	if not na_mao:
		# pendurada na cintura, inclinada para trás
		mi.rotation = Vector3(-0.35, 0, PI * 0.82)
		mi.scale = Vector3.ONE * 0.75
		mi.position = Vector3(0.44, 0.02, -0.05) - mi.basis * Vector3(0, EMPUNHADURA.get(base, 0.12), 0)
		rig.no_parte("tronco").add_child(mi)
		return mi
	var parte := "braco_d"
	if base == "arco":
		# arco em pé na mão esquerda, segurado pelo meio
		parte = "braco_e"
		# perpendicular ao braço: com o braço esticado para mirar o arco fica
		# em pé, a barriga curva para a frente e a corda voltada para o rosto
		mi.basis = Basis(Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(-1, 0, 0)).scaled(Vector3.ONE * 0.5)
		var aabb := mi.mesh.get_aabb()
		var meio := aabb.position + aabb.size * 0.5
		mi.position = MAO - mi.basis * Vector3(0, meio.y, 0)
		_montar_corda(rig, mi, aabb)
	elif base == "besta":
		# coronha na direção do ombro, arco para a frente (aponta para onde o braço aponta)
		mi.rotation = Vector3(PI, 0, 0)
		mi.scale = Vector3.ONE * 0.8
		mi.position = MAO - mi.basis * Vector3(0, EMPUNHADURA[base], 0)
	else:
		# na mão direita, lâmina para a frente e um pouco para cima; presa num
		# "punho" no centro da luva, que o rig gira nos golpes de cada arma
		mi.rotation = Vector3(PI * 0.44, 0, 0)
		mi.position = -(mi.basis * Vector3(0, EMPUNHADURA.get(base, 0.12), 0))
		var punho := Node3D.new()
		punho.position = MAO
		punho.add_child(mi)
		rig.no_parte(parte).add_child(punho)
		rig.punho = punho
		rig.tipo_arma = base
		mi.tree_exiting.connect(func():
			if mi.is_queued_for_deletion() and is_instance_valid(punho):
				punho.queue_free())
		return mi
	rig.no_parte(parte).add_child(mi)
	return mi


## Corda do arco: dois segmentos das pontas até o ponto de puxar (o rig move).
static func _montar_corda(rig: RigVoxel, arco: MeshInstance3D, aabb: AABB) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#e8e0c8")
	mat.emission_enabled = true
	mat.emission = Color("#e8e0c8")
	mat.emission_energy_multiplier = 0.4
	var caixa := BoxMesh.new()
	caixa.size = Vector3(0.03, 1.0, 0.03)
	caixa.material = mat
	var segs: Array[MeshInstance3D] = []
	for i in 2:
		var s := MeshInstance3D.new()
		s.mesh = caixa
		arco.add_child(s)
		segs.append(s)
	var x := aabb.position.x - 0.0225
	rig.corda = {
		"arco": arco, "segs": segs,
		"a": Vector3(x, aabb.position.y + 0.03, 0.0),
		"b": Vector3(x, aabb.end.y - 0.03, 0.0),
		"repouso": Vector3(x, aabb.position.y + aabb.size.y * 0.5, 0.0),
	}
	rig.atualizar_corda()


## Escudo no braço esquerdo (de lado, pronto para erguer) ou nas costas
## quando a outra mão está ocupada (arco, besta, duas mãos).
static func prender_escudo(rig: RigVoxel, item: Dictionary, no_braco: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = malha(item)
	rig.escudo_braco = no_braco and rig.no_parte("braco_e") != null
	if no_braco and rig.no_parte("braco_e"):
		mi.rotation = Vector3(0, PI * 0.5, 0)
		mi.position = Vector3(0.13, -0.6, 0.05)
		mi.scale = Vector3.ONE * 0.9
		rig.no_parte("braco_e").add_child(mi)
	else:
		mi.rotation = Vector3(0, PI, 0.12)
		mi.position = Vector3(0.0, 0.15, -0.34)
		mi.scale = Vector3.ONE * 0.8
		rig.no_parte("tronco").add_child(mi)
	return mi


static var _frasco: ArrayMesh


## O frasco de cura (aparece na mão ao beber).
static func frasco_cura() -> ArrayMesh:
	if _frasco == null:
		var v := VoxelBuilder.new(0.045)
		v.elipsoide(Vector3(-0.5, 4.5, -0.5), Vector3(4.0, 4.5, 4.0), Color("#c8d8e8"), 0.0, 0.05)
		for p: Vector3i in v.voxels.keys():
			if p.y <= 6:
				v.pintar(p, Color("#ff9a3a"), 3.0, 0.05)
		v.caixa(Vector3i(-1, 9, -1), Vector3i(0, 11, 0), Color("#c8d8e8"), 0.0, 0.05)
		v.caixa(Vector3i(-1, 12, -1), Vector3i(0, 12, 0), Color("#8a6a48"))
		_frasco = v.construir()
	return _frasco


## Escala para mostrar o item no chão (capacetes são modelados no tamanho real).
static func escala_chao(item: Dictionary) -> float:
	match Itens.categoria(item):
		"consumivel": return 1.3
		"capacete": return 0.55
		"essencia": return 0.7
	return 1.0


## Gema lapidada: octaedro de voxels com faces claras e núcleo brilhante.
static func _gema_item(cor: Color, nivel: int) -> ArrayMesh:
	var v := VoxelBuilder.new(0.045)
	var r := 3 + nivel
	for x in range(-r, r + 1):
		for y in range(-r - 2, r + 3):
			for z in range(-r, r + 1):
				var d := absf(x) + absf(z) + absf(y) * 0.75
				if d <= r:
					var face := d > r - 1.2
					var c := cor.lightened(0.35) if face and y > 0 else (cor.darkened(0.2) if face else cor)
					v.por(Vector3i(x, y + r + 3, z), c, 2.2 if not face else 0.6, 0.05)
	return v.construir()


static func _criar(item: Dictionary) -> ArrayMesh:
	var base: String = item["base"]
	var r: int = item["raridade"]
	var rar := Itens.cor_raridade(r)
	var cor := Color("#8a9099")
	var brilho_mat := 0.0
	if Itens.MATERIAIS.has(item["material"]):
		cor = Itens.MATERIAIS[item["material"]]["cor"]
		brilho_mat = Itens.MATERIAIS[item["material"]].get("brilho", 0.0)
	elif Itens.TECIDOS.has(item["material"]):
		cor = Itens.TECIDOS[item["material"]]["cor"]
	var cat := Itens.categoria(item)
	if cat == "essencia":
		return ModelosVoxel.obter("item_" + base)
	if cat == "gema":
		return _gema_item(Itens.GEMAS[Itens.BASES[base]["elemento"]]["cor"], int(item.get("nivel", 1)))
	var v := VoxelBuilder.new(0.1 if cat == "capacete" else 0.045)
	if cat == "consumivel":
		_consumivel(v, base)
		return v.construir()
	match base:
		"espada": _espada(v, cor, brilho_mat, rar, r, 22, 2)
		"adaga": _espada(v, cor, brilho_mat, rar, r, 11, 1)
		"machado": _machado(v, cor, brilho_mat, rar, r)
		"martelo": _martelo(v, cor, brilho_mat, rar, r)
		"lanca": _lanca(v, cor, brilho_mat, rar, r)
		"foice": _foice(v, cor, brilho_mat, rar, r)
		"picareta": _picareta(v, cor, brilho_mat, rar, r)
		"cajado": _cajado(v, cor, brilho_mat, rar, r)
		"maca": _maca(v, cor, brilho_mat, rar, r)
		"arco": _arco(v, cor, brilho_mat, rar, r, not item.get("sem_corda", false))
		"montante": _montante(v, cor, brilho_mat, rar, r)
		"marreta": _marreta(v, cor, brilho_mat, rar, r)
		"cimitarra": _cimitarra(v, cor, brilho_mat, rar, r)
		"tridente": _tridente(v, cor, brilho_mat, rar, r)
		"mangual": _mangual(v, cor, brilho_mat, rar, r)
		"garras": _garras(v, cor, brilho_mat, rar, r)
		"besta": _besta(v, cor, brilho_mat, rar, r)
		"amuleto", "talisma", "medalhao", "anel", "presa", "bussola": _amuleto(v, base, cor, brilho_mat, rar, r)
		"saco_lona", "bolsa_couro", "mochila", "alforje", "bandoleira": _bolsa(v, base, cor, rar, r)
		"broquel", "escudo_redondo", "pavese": _escudo(v, base, cor, brilho_mat, rar, r)
		_: _capacete(v, base, cor, brilho_mat, rar, r)
	if r >= 3 and cat == "arma":
		v.veias(rar, 2.5 + r, 17 + r, 0.09, 0.3)
	return v.construir()


## Escudo de frente para +Z, centrado na origem (a alça fica atrás, em -Z).
static func _escudo(v: VoxelBuilder, base: String, cor: Color, bm: float, rar: Color, r: int) -> void:
	var madeira := MADEIRA if base != "broquel" else cor.darkened(0.1)
	match base:
		"broquel", "escudo_redondo":
			var raio := 6.5 if base == "broquel" else 8.5
			for x in range(-9, 10):
				for y in range(-9, 10):
					var d := Vector2(x, y).length()
					if d > raio:
						continue
					var aro := d > raio - 1.3
					var c := cor.darkened(0.15) if aro else (madeira if (x + 20) / 3 % 2 == 0 else madeira.darkened(0.18))
					v.por(Vector3i(x, y, 0), c, bm if aro else 0.0, 0.5 if aro else 0.85)
					if not aro and base == "escudo_redondo" and absi(x) <= 0 and d > 2.5:
						v.por(Vector3i(x, y, 1), cor.darkened(0.25), bm)
			# umbo (o miolo de metal) e alça
			v.elipsoide(Vector3(0, 0, 1), Vector3(2.2, 2.2, 1.6), cor, bm, 0.35)
			v.caixa(Vector3i(-2, -1, -2), Vector3i(1, 0, -1), COURO)
		_:
			# pavês: retângulo alto, topo arredondado, faixa central
			for x in range(-6, 7):
				for y in range(-10, 11):
					if y > 7 and absi(x) > 6 - (y - 7) * 2:
						continue
					var aro := absi(x) >= 6 or y <= -10 or (y > 7 and absi(x) >= 5 - (y - 8) * 2)
					var faixa := absi(x) <= 1
					var c := cor.darkened(0.15) if aro else (cor if faixa else (madeira if (y + 20) / 4 % 2 == 0 else madeira.darkened(0.15)))
					v.por(Vector3i(x, y, 0), c, bm if aro or faixa else 0.0, 0.5 if aro or faixa else 0.85)
			v.caixa(Vector3i(-1, -3, 1), Vector3i(0, 3, 1), cor.darkened(0.1), bm)
			v.caixa(Vector3i(-2, -1, -2), Vector3i(1, 0, -1), COURO)
	if r >= 1:
		v.por(Vector3i(0, 0, 3 if base != "pavese" else 2), rar, 1.0 + r * 0.9, 0.1)
	if r >= 3:
		for a in 4:
			var ang := a * PI * 0.5 + PI * 0.25
			v.por(Vector3i(roundi(cos(ang) * 4.0), roundi(sin(ang) * 4.0), 1), rar, 0.8 + r * 0.5, 0.1)


static func _gema(v: VoxelBuilder, p: Vector3i, rar: Color, r: int) -> void:
	v.por(p, rar, 1.0 + r * 0.9, 0.1)


static func _cabo(v: VoxelBuilder, y0: int, y1: int, cor := COURO) -> void:
	for y in range(y0, y1 + 1):
		var c := cor if y % 2 == 0 else cor.darkened(0.25)
		v.caixa(Vector3i(-1, y, -1), Vector3i(0, y, 0), c)


static func _espada(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int, comp: int, larg: int) -> void:
	_cabo(v, 1, 4)
	_gema(v, Vector3i(-1, 0, -1), rar, r)
	v.caixa(Vector3i(-1, 0, 0), Vector3i(0, 0, 0), cor.darkened(0.3))
	v.caixa(Vector3i(-3 - larg, 5, -1), Vector3i(2 + larg, 5, 0), cor.darkened(0.2), bm)
	if r >= 2:
		_gema(v, Vector3i(-1, 5, 1), rar, r)
	for y in range(6, 6 + comp):
		var w := larg if y < 6 + comp - 2 else 0
		v.caixa(Vector3i(-1 - w + 1, y, 0), Vector3i(w, y, 0), cor, bm, 0.2)
		v.caixa(Vector3i(-1, y, -1), Vector3i(0, y, -1), cor.darkened(0.15), bm, 0.2)
	if larg >= 2:
		for y in range(7, 6 + comp - 3):
			v.pintar(Vector3i(0, y, 0), cor.darkened(0.35))
	if r >= 4:
		for y in range(6, 6 + comp, 2):
			v.pintar(Vector3i(larg, y, 0), rar.lerp(Color.WHITE, 0.3), 2.5)


## Montante: espada enorme de duas mãos, cabo longo e guarda larga.
static func _montante(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int) -> void:
	_cabo(v, 1, 8)
	_gema(v, Vector3i(-1, 0, -1), rar, r)
	v.caixa(Vector3i(-1, 0, 0), Vector3i(0, 0, 0), cor.darkened(0.3))
	v.caixa(Vector3i(-7, 9, -1), Vector3i(6, 10, 0), cor.darkened(0.25), bm)
	for x in [-7, 6]:
		v.caixa(Vector3i(x, 11, -1), Vector3i(x, 12, 0), cor.darkened(0.25), bm)
	_gema(v, Vector3i(-1, 10, 1), rar, r)
	for y in range(11, 37):
		var w := 3 if y < 34 else (2 if y < 36 else 0)
		v.caixa(Vector3i(-w, y, 0), Vector3i(w - 1, y, 0), cor, bm, 0.2)
		v.caixa(Vector3i(-1, y, -1), Vector3i(0, y, -1), cor.darkened(0.15), bm, 0.2)
		if y < 33:
			v.pintar(Vector3i(-1, y, 0), cor.darkened(0.35))
	if r >= 3:
		for y in range(12, 34, 3):
			v.pintar(Vector3i(2, y, 0), rar.lerp(Color.WHITE, 0.3), 2.5)


## Cimitarra: lâmina larga que curva para trás na ponta.
static func _cimitarra(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int) -> void:
	_cabo(v, 1, 4)
	v.caixa(Vector3i(-3, 5, -1), Vector3i(2, 5, 0), cor.darkened(0.3), bm)
	_gema(v, Vector3i(-1, 0, -1), rar, r)
	for y in range(6, 24):
		var t := (y - 6) / 17.0
		var desvio := int(round(t * t * 4.0))
		var w := 2 if y < 20 else 1
		v.caixa(Vector3i(-1 + desvio, y, 0), Vector3i(-1 + desvio + w, y, 0), cor, bm, 0.2)
		v.por(Vector3i(-1 + desvio, y, -1), cor.darkened(0.2), bm)
		v.por(Vector3i(desvio + w, y, 0), cor.lightened(0.35), bm + (1.5 if r >= 4 else 0.0), 0.1)
	_gema(v, Vector3i(-1, 5, 1), rar, r)


## Tridente: haste comprida e três pontas.
static func _tridente(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int) -> void:
	_cabo(v, 0, 26, MADEIRA_ESC)
	v.caixa(Vector3i(-4, 27, -1), Vector3i(3, 28, 0), cor, bm, 0.25)
	for x in [-4, -1, 2]:
		for y in range(29, 35 if x == -1 else 33):
			v.caixa(Vector3i(x, y, -1), Vector3i(x + 1, y, 0), cor, bm, 0.2)
		v.por(Vector3i(x, 35 if x == -1 else 33, -1), cor.lightened(0.3), bm, 0.15)
	_gema(v, Vector3i(-1, 27, 1), rar, r)


## Mangual: cabo curto, corrente e uma bola cheia de espinhos.
static func _mangual(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int) -> void:
	_cabo(v, 0, 9)
	for y in range(10, 17):
		v.por(Vector3i(-1 if y % 2 == 0 else 0, y, -1), CORRENTE, 0.0, 0.3)
	v.esfera(Vector3(-0.5, 20.5, -0.5), 3.6, cor, bm, 0.35)
	for d: Vector3i in [Vector3i(4, 0, 0), Vector3i(-5, 0, 0), Vector3i(0, 0, 4), Vector3i(0, 0, -5), Vector3i(0, 4, 0), Vector3i(3, 3, 0), Vector3i(-4, 3, 0)]:
		v.por(Vector3i(-1, 20, -1) + d, cor.lightened(0.35), bm + (1.0 if r >= 3 else 0.0), 0.15)
	_gema(v, Vector3i(-1, 8, 1), rar, r)


## Garras: três lâminas curvas presas numa luva.
static func _garras(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int) -> void:
	v.caixa(Vector3i(-3, 0, -2), Vector3i(2, 3, 1), COURO)
	v.caixa(Vector3i(-3, 4, -2), Vector3i(2, 4, 1), cor.darkened(0.3), bm)
	for x in [-3, -1, 1]:
		for y in range(5, 14):
			var curva := int((y - 5) / 4)
			v.caixa(Vector3i(x, y, curva - 1), Vector3i(x + 1, y, curva - 1), cor, bm, 0.2)
		v.por(Vector3i(x, 14, 1), cor.lightened(0.4), bm + (1.5 if r >= 4 else 0.0), 0.1)
	_gema(v, Vector3i(-1, 2, 2), rar, r)


## Besta: coronha de madeira, arco de metal atravessado e o virote armado.
static func _besta(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int) -> void:
	v.caixa(Vector3i(-1, 0, -1), Vector3i(0, 18, 0), MADEIRA)
	v.caixa(Vector3i(-1, 0, -2), Vector3i(0, 5, -2), MADEIRA_ESC)
	for x in range(-8, 8):
		var y := 15 - int(pow(absf(x + 0.5) / 8.0, 2.0) * 3.0)
		v.caixa(Vector3i(x, y, -1), Vector3i(x, y, 0), cor, bm, 0.25)
	for x in range(-7, 7):
		v.por(Vector3i(x, 12, 0), Color("#e8e0c8"), 0.0, 0.6)
	v.caixa(Vector3i(-1, 8, 1), Vector3i(0, 21, 1), Color("#8a6a48"))
	v.por(Vector3i(-1, 22, 1), cor.lightened(0.3), bm + 0.5)
	v.por(Vector3i(0, 22, 1), cor.lightened(0.3), bm + 0.5)
	_gema(v, Vector3i(-1, 4, 1), rar, r)


## Consumíveis (1 voxel = 0,045 m): formas pequenas e legíveis no chão.
static func _consumivel(v: VoxelBuilder, base: String) -> void:
	match base:
		"bomba_gelo", "bomba_brasa":
			var c := Color("#7fe8ff") if base == "bomba_gelo" else Color("#ff7a1f")
			v.esfera(Vector3(-0.5, 5.5, -0.5), 5.0, Color("#30343c"), 0.0, 0.4)
			for p: Vector3i in v.voxels.keys():
				if VoxelBuilder.aleatorio(p, 5) > 0.82:
					v.pintar(p, c, 2.5)
			v.caixa(Vector3i(-1, 10, -1), Vector3i(0, 11, 0), Color("#5a4a3a"))
			v.por(Vector3i(0, 12, -1), Color("#d9b26a"))
			v.por(Vector3i(0, 13, -1), c, 4.0, 0.1)
		"facas":
			for i in 3:
				var x := -3 + i * 3
				v.caixa(Vector3i(x, 0, -1), Vector3i(x, 3, -1), COURO)
				v.caixa(Vector3i(x, 4, -1), Vector3i(x, 11, -1), Color("#c3ccd6"), 0.1, 0.2)
				v.por(Vector3i(x, 12, -1), Color("#eef3ff"), 0.4, 0.1)
		"oleo_brasa", "tonico_ferro":
			var liquido := Color("#ff8a2a") if base == "oleo_brasa" else Color("#9aa6b8")
			var brilho := 2.5 if base == "oleo_brasa" else 0.6
			v.elipsoide(Vector3(-0.5, 4.5, -0.5), Vector3(4.2, 4.5, 4.2), Color("#c8d8e8"), 0.0, 0.05)
			for p: Vector3i in v.voxels.keys():
				if p.y <= 5:
					v.pintar(p, liquido, brilho, 0.05)
			v.caixa(Vector3i(-1, 9, -1), Vector3i(0, 11, 0), Color("#c8d8e8"), 0.0, 0.05)
			v.caixa(Vector3i(-1, 12, -1), Vector3i(0, 12, 0), Color("#8a6a48"))
		"pedra_amolar":
			v.caixa(Vector3i(-6, 0, -2), Vector3i(5, 2, 1), Color("#6f7680"), 0.0, 0.8)
			v.caixa(Vector3i(-5, 3, -2), Vector3i(4, 3, 1), Color("#8a9099"), 0.0, 0.7)
			v.caixa(Vector3i(-4, 3, 2), Vector3i(3, 3, 2), Color("#4aa8ff"), 1.2, 0.2)
		"po_eco":
			v.elipsoide(Vector3(-0.5, 4.0, -0.5), Vector3(4.5, 4.0, 4.0), Color("#5b4a72"), 0.0, 0.9)
			v.caixa(Vector3i(-2, 7, -2), Vector3i(1, 8, 1), Color("#3e281b"))
			v.por(Vector3i(0, 9, 0), Color("#d7a6ff"), 2.5)
		"sinalizador":
			v.caixa(Vector3i(-1, 0, -1), Vector3i(0, 10, 0), Color("#c43a2a"))
			v.caixa(Vector3i(-1, 4, -1), Vector3i(0, 4, 0), Color("#e8e0c8"))
			v.caixa(Vector3i(-1, 11, -1), Vector3i(0, 12, 0), Color("#ffe08a"), 4.0, 0.1)
		"sinal_grudento":
			v.caixa(Vector3i(-1, 0, -1), Vector3i(0, 8, 0), Color("#2f8a3a"))
			v.caixa(Vector3i(-2, 0, -2), Vector3i(1, 1, 1), Color("#7ad05a"), 1.0, 0.6)
			v.caixa(Vector3i(-1, 9, -1), Vector3i(0, 10, 0), Color("#b8ff7a"), 4.0, 0.1)
		"cristal_luz":
			for y in range(0, 12):
				var r := 3 - absi(y - 5) / 2
				v.caixa(Vector3i(-r, y, -r), Vector3i(r - 1, y, r - 1), Color("#bfe8ff"), 2.8, 0.05)
		"bandagem":
			v.elipsoide(Vector3(-0.5, 3.0, -0.5), Vector3(4.0, 3.0, 4.0), Color("#e8e0d0"), 0.0, 0.9)
			v.caixa(Vector3i(-4, 2, -1), Vector3i(3, 3, 0), Color("#c43a2a"))
		"isca":
			v.elipsoide(Vector3(-0.5, 3.5, -0.5), Vector3(5.0, 3.5, 3.5), Color("#a8453a"), 0.0, 0.5)
			v.caixa(Vector3i(4, 2, -1), Vector3i(7, 3, 0), Color("#e8e0c8"))
			for p: Vector3i in v.voxels.keys():
				if VoxelBuilder.aleatorio(p, 9) > 0.8:
					v.pintar(p, Color("#d8c0a0"))


## Marreta: cabo comprido de madeira e uma cabeça de pedra/ferro enorme.
static func _marreta(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int) -> void:
	_cabo(v, 0, 24, MADEIRA)
	_cabo(v, 0, 6)
	v.caixa(Vector3i(-7, 23, -4), Vector3i(6, 31, 3), cor, bm, 0.4)
	v.caixa(Vector3i(-8, 24, -3), Vector3i(7, 30, 2), cor.darkened(0.2), bm)
	for x in [-8, 7]:
		v.caixa(Vector3i(x, 25, -2), Vector3i(x, 29, 1), cor.lightened(0.15), bm + (1.5 if r >= 4 else 0.0))
	v.caixa(Vector3i(-2, 22, -2), Vector3i(1, 22, 1), Color("#3a3a40"))
	_gema(v, Vector3i(-1, 27, 4), rar, r)


static func _machado(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int) -> void:
	_cabo(v, 0, 20, MADEIRA)
	for y in range(13, 22):
		var alcance := 3 + int(4.0 * sin((y - 13) / 8.0 * PI))
		v.caixa(Vector3i(1, y, -1), Vector3i(alcance, y, 0), cor, bm, 0.25)
		v.por(Vector3i(alcance, y, -1), cor.lightened(0.3), bm + (1.5 if r >= 4 else 0.0), 0.15)
	v.caixa(Vector3i(-4, 16, -1), Vector3i(-2, 18, 0), cor.darkened(0.25), bm)
	_gema(v, Vector3i(-1, 17, 1), rar, r)


static func _martelo(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int) -> void:
	_cabo(v, 0, 15, MADEIRA)
	v.caixa(Vector3i(-5, 15, -2), Vector3i(4, 20, 1), cor, bm, 0.35)
	v.caixa(Vector3i(-6, 16, -1), Vector3i(5, 19, 0), cor.darkened(0.2), bm)
	_gema(v, Vector3i(-1, 17, 2), rar, r)
	_gema(v, Vector3i(0, 18, 2), rar, r)


static func _lanca(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int) -> void:
	_cabo(v, 0, 28, MADEIRA)
	v.caixa(Vector3i(-2, 28, -1), Vector3i(1, 28, 0), rar, 0.5 + r * 0.6)
	for y in range(29, 37):
		var w := 2 - absi(y - 31) / 2
		v.caixa(Vector3i(-1 - maxi(w, 0), y, 0), Vector3i(maxi(w, 0), y, 0), cor, bm, 0.2)
		v.caixa(Vector3i(-1, y, -1), Vector3i(0, y, -1), cor.darkened(0.2), bm)


static func _foice(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int) -> void:
	_cabo(v, 0, 24, MADEIRA_ESC)
	for i in 15:
		var t := i / 14.0
		var x := int(t * 11.0)
		var y := 24 - int(t * t * 9.0)
		v.caixa(Vector3i(x, y, -1), Vector3i(x, y + 2 - int(t * 2.0), 0), cor, bm, 0.2)
	_gema(v, Vector3i(-1, 23, 1), rar, r)


static func _picareta(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int) -> void:
	_cabo(v, 0, 18, MADEIRA)
	for x in range(-8, 8):
		var y := 19 - int(pow(absf(x + 0.5) / 8.0, 2.0) * 4.0)
		v.caixa(Vector3i(x, y, -1), Vector3i(x, y + 1, 0), cor, bm, 0.3)
	_gema(v, Vector3i(-1, 19, 1), rar, r)


static func _cajado(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int) -> void:
	_cabo(v, 0, 22, MADEIRA)
	for a in 4:
		var ang := a * PI * 0.5
		v.linha(Vector3(0, 22, 0), Vector3(cos(ang) * 2.5, 27, sin(ang) * 2.5), cor, bm)
	v.cristal(Vector3(-0.5, 23, -0.5), Vector3(0, 1, 0), 6.0, 1.6, rar.lerp(Color("#8fe3ff"), 0.3), 1.5 + r * 0.6)


static func _maca(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int) -> void:
	_cabo(v, 0, 12)
	v.esfera(Vector3(-0.5, 15.5, -0.5), 3.4, cor, bm)
	for d: Vector3i in [Vector3i(4, 0, 0), Vector3i(-5, 0, 0), Vector3i(0, 0, 3), Vector3i(0, 0, -4), Vector3i(0, 4, 0)]:
		v.por(Vector3i(-1, 15, -1) + d, cor.lightened(0.3), bm + (1.0 if r >= 3 else 0.0), 0.2)
	_gema(v, Vector3i(-1, 16, 2), rar, r)


## Arco em pé: duas hastes curvas de madeira, punho de couro e a corda.
static func _arco(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int, com_corda := true) -> void:
	for y in range(0, 31):
		var t := (y - 15.0) / 15.0
		var x := int(round(4.0 * (1.0 - t * t)))
		var c := MADEIRA if absf(t) > 0.15 else COURO
		v.caixa(Vector3i(x, y, -1), Vector3i(x + 1, y, 0), c)
		if absf(t) > 0.85:
			v.por(Vector3i(x, y, 0), cor, bm, 0.2)
		if com_corda:
			v.por(Vector3i(-1, y, 0), Color("#e8e0c8"), 0.0, 0.6)
	_gema(v, Vector3i(4, 15, 1), rar, r)
	if r >= 3:
		for y in [5, 25]:
			v.por(Vector3i(3, y, 1), rar, 1.5 + r * 0.5, 0.1)


static func _amuleto(v: VoxelBuilder, base: String, cor: Color, bm: float, rar: Color, r: int) -> void:
	if base == "anel":
		for i in 16:
			var a := i / 16.0 * TAU
			v.por(Vector3i(roundi(cos(a) * 4.0), roundi(sin(a) * 4.0) + 5, 0), cor, bm, 0.2)
		v.esfera(Vector3(0, 10, 0), 1.6, rar, 1.0 + r * 0.8, 0.1)
		return
	for i in 28:
		var a := i / 28.0 * TAU
		v.por(Vector3i(roundi(cos(a) * 6.0), roundi(sin(a) * 7.0) + 14, 0), CORRENTE, 0.0, 0.3)
	match base:
		"presa":
			for y in range(0, 9):
				var w := int(2.0 * (1.0 - y / 9.0) + 0.6)
				v.caixa(Vector3i(-w, 9 - y, -1), Vector3i(w - 1, 9 - y, 0), Color("#efe6d2"), 0.0, 0.4)
			v.caixa(Vector3i(-2, 10, -1), Vector3i(1, 10, 0), cor, bm)
			v.por(Vector3i(0, 8, 1), rar, 1.0 + r * 0.8)
		"bussola":
			for x in range(-4, 5):
				for y in range(-4, 5):
					if Vector2(x, y).length() <= 4.4:
						v.caixa(Vector3i(x, y + 5, -1), Vector3i(x, y + 5, 0), cor, bm, 0.25)
						if Vector2(x, y).length() <= 3.2:
							v.pintar(Vector3i(x, y + 5, 0), Color("#e8e0c8"))
			for k in 3:
				v.por(Vector3i(0, 6 + k, 1), Color("#c43a2a"), 1.0)
				v.por(Vector3i(0, 4 - k, 1), Color("#30343c"))
			v.por(Vector3i(0, 5, 1), rar, 1.0 + r * 0.8)
		"amuleto":
			for y in range(0, 7):
				var w := int(3.0 * sin(y / 6.0 * PI) + 0.5)
				v.caixa(Vector3i(-w, y, -1), Vector3i(w, y, 0), rar, 0.8 + r * 0.7, 0.1)
			v.caixa(Vector3i(-1, 7, -1), Vector3i(1, 7, 0), cor, bm)
		"talisma":
			v.caixa(Vector3i(-3, 0, -1), Vector3i(3, 6, 0), cor, bm, 0.4)
			v.caixa(Vector3i(-1, 2, 1), Vector3i(1, 4, 1), rar, 1.0 + r * 0.8)
			v.por(Vector3i(0, 5, 1), rar, 1.0 + r * 0.8)
			v.por(Vector3i(0, 1, 1), rar, 1.0 + r * 0.8)
		_:
			for x in range(-4, 5):
				for y in range(-4, 5):
					if Vector2(x, y).length() <= 4.2:
						v.caixa(Vector3i(x, y + 4, -1), Vector3i(x, y + 4, 0), cor, bm, 0.25)
			v.esfera(Vector3(0, 4, 1), 1.8, rar, 1.0 + r * 0.8, 0.1)


static func _bolsa(v: VoxelBuilder, base: String, cor: Color, rar: Color, r: int) -> void:
	match base:
		"mochila":
			v.caixa(Vector3i(-6, 0, -3), Vector3i(5, 14, 3), cor)
			v.caixa(Vector3i(-6, 10, 4), Vector3i(5, 14, 4), cor.darkened(0.25))
			v.caixa(Vector3i(-4, 2, 4), Vector3i(3, 7, 5), cor.darkened(0.15))
			v.caixa_espelho(Vector3i(-5, 0, -4), Vector3i(-4, 14, -4), COURO)
		"alforje":
			for lado in [-1, 1]:
				v.elipsoide(Vector3(lado * 5.5, 6, 0), Vector3(4.2, 6, 3.5), cor)
			v.caixa(Vector3i(-3, 9, -2), Vector3i(2, 11, 1), COURO)
		"bandoleira":
			v.elipsoide(Vector3(0, 6, 0), Vector3(5.5, 5.5, 3.0), cor)
			for i in 14:
				v.por(Vector3i(-7 + i, 13 - i / 2, 3), COURO)
			for x in [-4, -1, 2]:
				v.caixa(Vector3i(x, 4, 3), Vector3i(x + 1, 7, 3), cor.darkened(0.3))
		"bolsa_couro":
			v.elipsoide(Vector3(0, 6, 0), Vector3(7, 6, 3.5), cor)
			v.caixa(Vector3i(-7, 8, 2), Vector3i(6, 11, 3), cor.darkened(0.25))
			v.caixa(Vector3i(-1, 7, 4), Vector3i(0, 8, 4), CORRENTE, 0.0, 0.3)
		_:
			v.elipsoide(Vector3(0, 7, 0), Vector3(6.5, 7, 5.5), cor)
			v.caixa(Vector3i(-1, 14, -1), Vector3i(0, 16, 0), cor.darkened(0.3))
			v.caixa(Vector3i(-2, 13, -2), Vector3i(1, 13, 1), COURO)
	if r >= 1:
		v.veias(rar, 0.6 + r * 0.7, 5 + r, 0.05, 0.25)


## Capacetes na escala do explorador (0,1 m), base em y = 0.
static func _capacete(v: VoxelBuilder, base: String, cor: Color, bm: float, rar: Color, r: int) -> void:
	match base:
		"capacete_minerador":
			v.elipsoide(Vector3(-0.5, 0, -0.5), Vector3(6.6, 5.2, 6.2), cor, bm, 0.35)
			v.esvaziar(Vector3i(-8, -6, -8), Vector3i(8, -1, 8))
			v.caixa(Vector3i(-7, 0, -7), Vector3i(6, 0, 7), cor.darkened(0.3))
			v.esvaziar(Vector3i(-6, 0, -6), Vector3i(5, 0, 6))
			v.caixa(Vector3i(-2, 1, 5), Vector3i(1, 4, 7), Color("#2a2a2a"))
			v.caixa(Vector3i(-1, 2, 8), Vector3i(0, 3, 8), Color("#fff4c8"), 6.0, 0.05)
			v.caixa(Vector3i(-8, 1, -1), Vector3i(7, 1, 0), rar, 0.4 + r * 0.6)
		"elmo":
			v.elipsoide(Vector3(-0.5, 0, -0.5), Vector3(6.4, 6.0, 6.2), cor, bm, 0.3)
			v.esvaziar(Vector3i(-8, -7, -8), Vector3i(8, -1, 8))
			v.caixa(Vector3i(-1, -2, 5), Vector3i(0, 2, 6), cor.darkened(0.2), bm)
			v.caixa(Vector3i(-7, -2, -2), Vector3i(-6, 1, 3), cor.darkened(0.2), bm)
			v.caixa(Vector3i(5, -2, -2), Vector3i(6, 1, 3), cor.darkened(0.2), bm)
			v.caixa(Vector3i(-1, 5, -6), Vector3i(0, 7, 4), rar, 0.4 + r * 0.6)
		"elmo_chifres":
			v.elipsoide(Vector3(-0.5, 0, -0.5), Vector3(6.4, 5.8, 6.2), cor, bm, 0.3)
			v.esvaziar(Vector3i(-8, -7, -8), Vector3i(8, -1, 8))
			for lado in [-1, 1]:
				for k in 7:
					var x: int = lado * (6 + k / 2) - (1 if lado < 0 else 0)
					v.caixa(Vector3i(x, 2 + k, -1), Vector3i(x, 2 + k, 0), Color("#e8dcc0").darkened(k * 0.04), 0.0, 0.5)
			v.caixa(Vector3i(-1, -2, 5), Vector3i(0, 2, 6), cor.darkened(0.2), bm)
			v.caixa(Vector3i(-7, 0, -1), Vector3i(6, 0, 0), rar, 0.4 + r * 0.6)
		"capuz_sombrio":
			v.elipsoide(Vector3(-0.5, 0.5, -1.0), Vector3(7.0, 6.2, 6.8), Color("#22202c"), 0.0, 0.9)
			v.esvaziar(Vector3i(-8, -7, -9), Vector3i(8, -1, 8))
			v.esvaziar(Vector3i(-4, -1, 4), Vector3i(3, 3, 8))
			v.caixa(Vector3i(-1, 5, -8), Vector3i(0, 6, -7), Color("#22202c"))
			if r >= 1:
				v.caixa(Vector3i(-5, 4, 4), Vector3i(4, 4, 5), rar, 0.3 + r * 0.5)
		"capuz_peles":
			v.elipsoide(Vector3(-0.5, 0, -0.5), Vector3(6.8, 5.5, 6.4), Color("#d8d0bd"), 0.0, 0.9)
			v.esvaziar(Vector3i(-8, -7, -8), Vector3i(8, -1, 8))
			for p: Vector3i in v.voxels.keys():
				if VoxelBuilder.aleatorio(p, 3) > 0.6:
					v.pintar(p, Color("#b9ae98"))
			v.caixa(Vector3i(-7, 0, -7), Vector3i(6, 1, 6), cor)
			v.esvaziar(Vector3i(-5, 0, -5), Vector3i(4, 1, 4))
			if r >= 2:
				v.veias(rar, 0.5 + r * 0.6, 9, 0.05, 0.25)
		_:
			# máscara com visor grande
			for x in range(-6, 6):
				for y in range(-5, 6):
					if Vector2(x + 0.5, y + 0.5).length() <= 6.2:
						v.por(Vector3i(x, y, 6), cor, bm, 0.3)
						if Vector2(x + 0.5, y + 0.5).length() <= 3.6:
							v.pintar(Vector3i(x, y, 6), rar.lerp(Color("#a59cf0"), 0.4), 0.8 + r * 0.6)
			v.caixa(Vector3i(-7, -1, -6), Vector3i(-7, 1, 5), COURO)
			v.caixa(Vector3i(6, -1, -6), Vector3i(6, 1, 5), COURO)
