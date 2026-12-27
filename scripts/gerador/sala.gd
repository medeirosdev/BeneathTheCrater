class_name Sala
extends Node3D
## Monta UMA sala a partir da sua descrição (Dictionary do GeradorAndar).
## Só a sala atual existe na cena; ao passar por uma porta, outra é montada.
##
## Coordenadas: a sala é centrada na origem. Ela tem `w` x `d` peças de 2 m,
## então vai de x = -w..w e z = -d..d. Norte = -Z, Sul = +Z, Leste = +X, Oeste = -X.
## As paredes Norte e Oeste são altas; Sul e Leste são muretas (a câmera olha de SE).

const DIRS := ["n", "s", "l", "o"]

var def: Dictionary
var w: int
var d: int
var cx: int
var cz: int
## Células andáveis: Vector2i(i, j) -> true
var chao: Dictionary = {}
## Obstáculos circulares: [Vector2(x, z), raio]
var obstaculos: Array = []
## Dinâmicas do bioma nesta sala: {tipo, pos, raio, no}. Ver Biomas "zonas".
var zonas: Array[Dictionary] = []
## Inimigos vivos: {rig, indice, nome, hp, recarga}
var inimigos: Array[Dictionary] = []
## Itens no chão: {item (o dicionário salvo em def), no, pos}
var itens_chao: Array[Dictionary] = []
## Corpos de exploradores com itens: {def (o dicionário salvo), no, pos}
var corpos_com_bolsa: Array[Dictionary] = []
## Baús: {def, indice, no, luz, pos}
var baus: Array[Dictionary] = []
## Montes de moedas no chão: {def ({pos, qtd} salvo em def["moedas"]), no}
var moedas_chao: Array[Dictionary] = []
## Onde está o mercador (acampamento); Vector3.INF se não houver.
var mercador_pos := Vector3.INF
## Fogueira do acampamento (descanso); Vector3.INF se não houver.
var fogueira_pos := Vector3.INF
## Todas as fogueiras da sala (dá para sentar em qualquer uma).
var fogueiras: Array[Vector3] = []
## Caixotes de madeira que quebram com um golpe: {no, pos, ob, k}
var caixotes: Array[Dictionary] = []
## Armadilhas: {tipo, pos, dir, fase} (a lógica fica em Armadilhas).
var armadilhas: Array[Dictionary] = []
var bioma: Dictionary
var _tinta := Color(0, 0, 0, 0)
var _lava: Array[Vector2i] = []
## Paredes rachadas que escondem passagens: {dir, nos: [Node3D]}
var paredes_secretas: Array[Dictionary] = []
## Evento da sala (altar/fonte/prisioneiro), onde fica e seus nós.
var evento_tipo := ""
var evento_pos := Vector3.INF
var evento_nos: Array[Node] = []
var escuro := false
## Placas de gelo fino: {c, pos, no, rachas}
var gelo_fino: Array[Dictionary] = []
var elevador_pos := Vector3.INF

var _rng := RandomNumberGenerator.new()
var _ocupadas: Dictionary = {}
var _luzes_fogo: Array[OmniLight3D] = []
var _chamas: Array[Node3D] = []
## Chuva ou cinzas: as fogueiras apagam (e reacendem quando passa).
var fogo_apagado := false
var _fogo_k := 1.0
var _fogo_luzes: Array[OmniLight3D] = []
var _fogo_bases: Array[MeshInstance3D] = []
static var _mat_fogo_molhado: StandardMaterial3D
var _fogo_faiscas: Array[CPUParticles3D] = []
var _fogo_fumaca: Array[CPUParticles3D] = []
var _t := 0.0

static var _malhas: Dictionary = {}
static var _material_agua: ShaderMaterial


func montar(definicao: Dictionary) -> void:
	def = definicao
	w = def["largura"]
	d = def["profundidade"]
	cx = w / 2
	cz = d / 2
	_rng.seed = def["semente"]
	name = "Sala_%d" % def["id"]
	bioma = Biomas.por_id(def.get("bioma", "gelo"))
	_tinta = bioma["tinta"]

	for i in w:
		for j in d:
			chao[Vector2i(i, j)] = true
	var pocas: Array[Rect2i] = []
	if def["tipo"] == "lago":
		pocas = _quadrantes()
		for r in pocas:
			for i in range(r.position.x, r.end.x):
				for j in range(r.position.y, r.end.y):
					chao.erase(Vector2i(i, j))
	escuro = def.get("escuro", false)
	for c: Vector2i in def.get("gelo_quebrado", []):
		chao.erase(c)
	var abismo: bool = def["tipo"] == "ponte"
	if abismo:
		_ponte()
	if def["tipo"] == "forja":
		_canais_lava()

	_piso(abismo)
	_paredes(abismo)
	match def["tipo"]:
		"entrada": _entrada()
		"salao": _salao()
		"cripta": _cripta()
		"lago": _lago(pocas)
		"cristais": _cristais()
		"ponte": _abismo()
		"acampamento": _acampamento()
		"escada": _escada()
		"corredor": _corredor()
		"arena": _arena()
		"tesouro": _tesouro()
		"forja": _forja()
		"relicario": _relicario()
	if def["tipo"] in ["salao", "cripta", "cristais", "arena", "forja"] and w * d >= 40:
		_variacao()
	_decor()
	_criar_zonas()
	_tinta = Color(0, 0, 0, 0)
	_evento()
	_gelo_fino()
	_elevador()
	_armadilhas()
	_corpos()
	_criar_inimigos()
	_itens()


# --- Consultas ----------------------------------------------------------------

func centro_celula(i: int, j: int) -> Vector3:
	return Vector3(-w + 1 + 2 * i, 0, -d + 1 + 2 * j)


func tem_porta(dir: String) -> bool:
	return def["portas"][dir] != -1 and not secreta_fechada(dir)


func secreta_fechada(dir: String) -> bool:
	return def.get("secretas", {}).get(dir, false) and not def.get("secretas_abertas", {}).get(dir, false)


func pos_porta(dir: String) -> Vector3:
	match dir:
		"n": return Vector3(centro_celula(cx, 0).x, 0, -d)
		"s": return Vector3(centro_celula(cx, 0).x, 0, d)
		"o": return Vector3(-w, 0, centro_celula(0, cz).z)
		_: return Vector3(w, 0, centro_celula(0, cz).z)


## Onde o jogador aparece ao entrar pela porta `dir`.
func pos_entrada(dir: String) -> Vector3:
	var p := pos_porta(dir)
	return p - _normal_porta(dir) * 1.4


## Um ponto livre perto do centro (para nascer/reaparecer).
func ponto_livre() -> Vector3:
	for raio: float in [0.0, 0.9, 1.6, 2.4, 3.2]:
		for k in 8:
			var p := centro_celula(cx, cz) + Vector3(cos(k * TAU / 8.0), 0, sin(k * TAU / 8.0)) * raio
			if pode_andar(p, 0.4):
				return p
	return centro_celula(cx, cz)


## Obstáculos baixos (caixote, barril...): pulando ou atirando, passa por cima.
const BAIXOS := ["caixote", "barril", "canos", "viga", "console"]


## `por_cima`: no ar (pulo) ou flecha voando: ignora os obstáculos baixos.
func pode_andar(p: Vector3, raio: float, flutua := false, por_cima := false) -> bool:
	for dir: String in DIRS:
		if tem_porta(dir) and _no_vao(p, dir):
			return true
	if absf(p.x) > w - raio or absf(p.z) > d - raio:
		return false
	if not flutua:
		# pé quadrado: os 4 cantos precisam estar sobre chão (evita ficar
		# "colado" na linha entre uma célula de chão e uma de água/abismo)
		for o in [Vector2(raio, raio), Vector2(-raio, raio), Vector2(raio, -raio), Vector2(-raio, -raio)]:
			if not chao.has(_celula(p.x + o.x, p.z + o.y)):
				return false
	var q := Vector2(p.x, p.z)
	for ob in obstaculos:
		if por_cima and ob.size() > 2 and ob[2]:
			continue
		if q.distance_to(ob[0]) < ob[1] + raio:
			return false
	return true


## Empurra um ponto para fora dos obstáculos redondos (para deslizar em volta).
func desviar_obstaculos(p: Vector3, raio: float, por_cima := false) -> Vector3:
	var q := Vector2(p.x, p.z)
	for ob in obstaculos:
		if por_cima and ob.size() > 2 and ob[2]:
			continue
		var dq: Vector2 = q - ob[0]
		var minimo: float = ob[1] + raio + 0.01
		var dist := dq.length()
		if dist < minimo:
			q = ob[0] + (dq / dist if dist > 0.001 else Vector2.RIGHT) * minimo
	return Vector3(q.x, p.y, q.y)


## Caminho (lista de pontos) de `de` até `ate` numa grade de 0.5 m, por BFS.
## Usado pelo bot de teste e pode servir à IA dos inimigos.
func caminho(de: Vector3, ate: Vector3, raio := 0.35) -> PackedVector3Array:
	var passo := 0.5
	var origem := Vector2i(roundi(de.x / passo), roundi(de.z / passo))
	var alvo := Vector2i(roundi(ate.x / passo), roundi(ate.z / passo))
	var veio := {origem: origem}
	var fila: Array[Vector2i] = [origem]
	var achou := false
	var limite := 6000
	while not fila.is_empty() and limite > 0:
		limite -= 1
		var c: Vector2i = fila.pop_front()
		if c.distance_squared_to(alvo) <= 1:
			alvo = c
			achou = true
			break
		for v: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + v
			if veio.has(n):
				continue
			if not pode_andar(Vector3(n.x * passo, 0, n.y * passo), raio):
				continue
			var meio := (Vector2(c) + Vector2(n)) * 0.5 * passo
			if not pode_andar(Vector3(meio.x, 0, meio.y), raio):
				continue
			veio[n] = c
			fila.append(n)
	var pontos := PackedVector3Array()
	if not achou:
		return pontos
	var c := alvo
	while c != origem:
		pontos.append(Vector3(c.x * passo, 0, c.y * passo))
		c = veio[c]
	pontos.reverse()
	return pontos


## Se o ponto já passou por uma porta, devolve a direção ("n", "s"...). Senão "".
func saida(p: Vector3) -> String:
	for dir: String in DIRS:
		if not tem_porta(dir):
			continue
		var porta := pos_porta(dir)
		var n := _normal_porta(dir)
		var lateral := absf((p - porta).dot(Vector3(n.z, 0, n.x)))
		if (p - porta).dot(n) > 0.15 and lateral < 0.8:
			return dir
	return ""


func _normal_porta(dir: String) -> Vector3:
	match dir:
		"n": return Vector3(0, 0, -1)
		"s": return Vector3(0, 0, 1)
		"o": return Vector3(-1, 0, 0)
		_: return Vector3(1, 0, 0)


func _no_vao(p: Vector3, dir: String) -> bool:
	var porta := pos_porta(dir)
	var n := _normal_porta(dir)
	var fora := (p - porta).dot(n)
	var lateral := absf((p - porta).dot(Vector3(n.z, 0, n.x)))
	return lateral < 0.5 and fora > -0.7 and fora < 1.2


func _celula(x: float, z: float) -> Vector2i:
	return Vector2i(floori((x + w) / 2.0), floori((z + d) / 2.0))


# --- Estrutura ----------------------------------------------------------------

func _quadrantes() -> Array[Rect2i]:
	var lista: Array[Rect2i] = []
	for faixa_x in [Vector2i(1, cx - 1), Vector2i(cx + 1, w - 2)]:
		for faixa_z in [Vector2i(1, cz - 1), Vector2i(cz + 1, d - 2)]:
			if faixa_x.y >= faixa_x.x and faixa_z.y >= faixa_z.x:
				lista.append(Rect2i(faixa_x.x, faixa_z.x, faixa_x.y - faixa_x.x + 1, faixa_z.y - faixa_z.x + 1))
	return lista


## Ponte: só existe chão numa cruz entre as portas e numa plataforma central.
func _ponte() -> void:
	chao.clear()
	var i0 := 0 if tem_porta("o") else cx
	var i1 := w - 1 if tem_porta("l") else cx
	var j0 := 0 if tem_porta("n") else cz
	var j1 := d - 1 if tem_porta("s") else cz
	for i in range(i0, i1 + 1):
		chao[Vector2i(i, cz)] = true
	for j in range(j0, j1 + 1):
		chao[Vector2i(cx, j)] = true
	for i in range(cx - 1, cx + 2):
		for j in range(cz - 1, cz + 2):
			if i >= 0 and i < w and j >= 0 and j < d:
				chao[Vector2i(i, j)] = true


func _piso(abismo: bool) -> void:
	for c: Vector2i in chao:
		var variante: int = 1 + (c.x * 7 + c.y * 3 + int(def["id"])) % 3
		var malha := _malha("borda_%d" % variante if abismo else "chao_%d" % variante)
		var mi := _por(malha, centro_celula(c.x, c.y) + Vector3(0, -1.0 if abismo else 0.0, 0), 90.0 * ((c.x + c.y * 2) % 4))
		mi.name = "Piso"
	if not abismo:
		var rocha := Color("#26272d")
		_bloco(Vector3(0, -0.65, d + 0.25), Vector3(w * 2 + 0.8, 1.3, 0.5), rocha)
		_bloco(Vector3(w + 0.25, -0.65, 0), Vector3(0.5, 1.3, d * 2 + 0.8), rocha)
		_bloco(Vector3(0, -1.35, 0), Vector3(w * 2 + 0.8, 0.1, d * 2 + 0.8), rocha)


func _paredes(abismo: bool) -> void:
	var selada := ""
	if def["tipo"] == "escada":
		selada = "n" if not tem_porta("n") else "o"
	for i in w:
		var x := centro_celula(i, 0).x
		# Norte (alta)
		if i == cx and tem_porta("n"):
			_por(_malha("arco"), Vector3(x, 0, -d - 0.25), 0.0)
		elif i == cx and selada == "n":
			_por(ModelosVoxel.obter("porta_selada"), Vector3(x, 0, -d - 0.25), 0.0)
		else:
			var parede := _por(_malha("parede_%d" % (1 + i % 3)), Vector3(x, 0, -d - 0.15), 0.0)
			if i == cx and secreta_fechada("n"):
				_marcar_secreta("n", parede, Vector3(x, 0, -d + 0.05), 0.0)
		# Sul (mureta)
		if not (i == cx and tem_porta("s")):
			_por(_malha("mureta_%d" % (1 + i % 3)), Vector3(x, 0, d + 0.15), 180.0)
	for j in d:
		var z := centro_celula(0, j).z
		if j == cz and tem_porta("o"):
			_por(_malha("arco"), Vector3(-w - 0.25, 0, z), 90.0)
		elif j == cz and selada == "o":
			_por(ModelosVoxel.obter("porta_selada"), Vector3(-w - 0.25, 0, z), 90.0)
		else:
			var parede := _por(_malha("parede_%d" % (1 + (j + 1) % 3)), Vector3(-w - 0.15, 0, z), 90.0)
			if j == cz and secreta_fechada("o"):
				_marcar_secreta("o", parede, Vector3(-w + 0.05, 0, z), 90.0)
		if not (j == cz and tem_porta("l")):
			_por(_malha("mureta_%d" % (1 + (j + 2) % 3)), Vector3(w + 0.15, 0, z), -90.0)
	_por(ModelosVoxel.obter("pilar"), Vector3(-w - 0.2, 0, -d - 0.2), 0.0)
	_por(ModelosVoxel.obter("pilar"), Vector3(w + 0.2, 0, -d - 0.2), 0.0)
	if abismo:
		# Paredes apoiadas em rocha que desce para o escuro
		_bloco(Vector3(0, -4.0, -d - 0.3), Vector3(w * 2 + 1.0, 8.0, 0.6), Color("#1e1f24"))
		_bloco(Vector3(-w - 0.3, -4.0, 0), Vector3(0.6, 8.0, d * 2 + 1.0), Color("#1e1f24"))
		_bloco(Vector3(0, -4.0, d + 0.25), Vector3(w * 2 + 1.0, 8.0, 0.5), Color("#1e1f24"))
		_bloco(Vector3(w + 0.25, -4.0, 0), Vector3(0.5, 8.0, d * 2 + 1.0), Color("#1e1f24"))
	if selada != "":
		var luz := OmniLight3D.new()
		luz.light_color = Color("#59e1ff")
		luz.light_energy = 1.5
		luz.omni_range = 4.0
		luz.position = pos_porta(selada) - _normal_porta(selada) * 0.8 + Vector3(0, 1.3, 0)
		add_child(luz)

	# Tochas nas paredes altas
	var opcoes: Array = []
	for i in w:
		if i != cx:
			opcoes.append(["n", i])
	for j in d:
		if j != cz:
			opcoes.append(["o", j])
	_embaralhar(opcoes)
	for k in mini(opcoes.size(), 0 if escuro else 2 + w / 3):
		var o: Array = opcoes[k]
		if o[0] == "n":
			_tocha(Vector3(centro_celula(o[1], 0).x, 1.6, -d + 0.18), 0.0)
		else:
			_tocha(Vector3(-w + 0.18, 1.6, centro_celula(0, o[1]).z), 90.0)


# --- Decoração por tipo -------------------------------------------------------

## Células livres para props: fora da cruz de passagem entre as portas.
func _livres() -> Array:
	var lista: Array = []
	for c: Vector2i in chao:
		if c.x != cx and c.y != cz and not _ocupadas.has(c):
			lista.append(c)
	_embaralhar(lista)
	return lista


func _entrada() -> void:
	var ponto := centro_celula(cx, cz) + Vector3(0.9, 0, -0.9)
	_por(ModelosVoxel.obter("corda"), ponto, 0.0)
	obstaculos.append([Vector2(ponto.x, ponto.z), 0.3])
	var feixe := SpotLight3D.new()
	feixe.position = ponto + Vector3(0, 9, 0)
	feixe.rotation_degrees = Vector3(-90, 0, 0)
	feixe.spot_angle = 14.0
	feixe.spot_range = 14.0
	feixe.light_color = Color("#a9cfff")
	feixe.light_energy = 8.0
	feixe.light_volumetric_fog_energy = 2.5
	# sem sombra: aponta reto para baixo, a sombra quase não aparecia e pesava
	feixe.shadow_enabled = false
	add_child(feixe)
	var livres := _livres()
	if not livres.is_empty():
		_fogueira(centro_celula(livres[0].x, livres[0].y))
	for k in range(1, mini(livres.size(), 4)):
		_prop(["caixote", "ossos", "caixote"][k % 3], livres[k], 0.45)


func _salao() -> void:
	for c in [Vector2i(1, 1), Vector2i(w - 2, 1), Vector2i(1, d - 2), Vector2i(w - 2, d - 2)]:
		if chao.has(c) and c.x != cx and c.y != cz and not _ocupadas.has(c):
			_ocupadas[c] = true
			var p := centro_celula(c.x, c.y)
			_por(ModelosVoxel.obter("pilar"), p, 0.0)
			obstaculos.append([Vector2(p.x, p.z), 0.5])
	_fogueira(centro_celula(cx, cz))
	var livres := _livres()
	for k in mini(livres.size(), 3):
		_prop(["velas", "ossos", "caixote"][k % 3], livres[k], 0.35)


func _cripta() -> void:
	var livres := _livres()
	for k in livres.size():
		var c: Vector2i = livres[k]
		var p := centro_celula(c.x, c.y)
		if k % 4 == 3:
			_prop("velas", c, 0.2)
			continue
		_ocupadas[c] = true
		_por(ModelosVoxel.obter("sarcofago_aberto" if _rng.randf() < 0.35 else "sarcofago"), p, 0.0)
		obstaculos.append([Vector2(p.x, p.z - 0.5), 0.55])
		obstaculos.append([Vector2(p.x, p.z + 0.5), 0.55])
		var vela := _por(ModelosVoxel.obter("velas"), p + Vector3(0.75, 0, 0.8), 0.0)
		vela.name = "Velas"
	var luz := OmniLight3D.new()
	luz.light_color = Color("#ffcf8a")
	luz.light_energy = 1.2
	luz.omni_range = 6.0
	luz.position = centro_celula(cx, cz) + Vector3(0, 1.5, 0)
	add_child(luz)


func _lago(pocas: Array[Rect2i]) -> void:
	for r in pocas:
		var centro := (centro_celula(r.position.x, r.position.y) + centro_celula(r.end.x - 1, r.end.y - 1)) * 0.5
		var tam := Vector2(r.size.x * 2.0, r.size.y * 2.0)
		var chave := "tanque_%d_%d_%d" % [r.size.x, r.size.y, def["id"] % 3]
		var tanque := malha_em_cache(chave)
		if tanque == null:
			tanque = guardar_malha(chave, ModelosVoxel.tanque(r.size.x * 20, r.size.y * 20, 90 + def["id"] % 3))
		_por(tanque, centro + Vector3(0, -1.0, 0), 0.0)
		var agua := _agua(tam - Vector2(0.4, 0.4))
		agua.position = centro + Vector3(0, 0.1, 0)
		add_child(agua)
		var luz := OmniLight3D.new()
		luz.light_color = Color("#8fe3ff")
		luz.light_energy = 1.0
		luz.omni_range = maxf(tam.x, tam.y)
		luz.position = centro + Vector3(0, -0.4, 0)
		add_child(luz)
	_prop("ossos", Vector2i(cx, cz), 0.0)


func _cristais() -> void:
	var livres := _livres()
	for k in livres.size():
		if _rng.randf() < 0.75:
			_prop("cristais_gelo", livres[k], 0.55)
			if k % 2 == 0:
				var luz := OmniLight3D.new()
				luz.light_color = Color("#8fe3ff")
				luz.light_energy = 0.9
				luz.omni_range = 3.0
				luz.position = centro_celula(livres[k].x, livres[k].y) + Vector3(0, 0.8, 0)
				add_child(luz)


func _abismo() -> void:
	var fundo := MeshInstance3D.new()
	var plano := PlaneMesh.new()
	plano.size = Vector2(w * 2 + 20, d * 2 + 20)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#120608")
	mat.emission_enabled = true
	mat.emission = Color("#3a0a08")
	mat.emission_energy_multiplier = 0.6
	plano.material = mat
	fundo.mesh = plano
	fundo.position = Vector3(0, -14, 0)
	add_child(fundo)
	var brilho := OmniLight3D.new()
	brilho.light_color = Color("#ff4a2a")
	brilho.light_energy = 4.0
	brilho.omni_range = 22.0
	brilho.position = Vector3(0, -7, 0)
	add_child(brilho)
	_luzes_fogo.append(brilho)
	var brasas := CPUParticles3D.new()
	brasas.amount = 80
	brasas.lifetime = 7.0
	brasas.preprocess = 7.0
	brasas.position = Vector3(0, -8, 0)
	brasas.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	brasas.emission_box_extents = Vector3(w, 1, d)
	brasas.direction = Vector3.UP
	brasas.spread = 10.0
	brasas.initial_velocity_min = 1.0
	brasas.initial_velocity_max = 2.0
	brasas.gravity = Vector3.ZERO
	brasas.mesh = _cubo_brilhante(Color("#ff7a3a"), 0.04, 5.0)
	add_child(brasas)


## Relicário: sala de recompensa sem inimigos. Velas, ossos de oferenda,
## colunas nos cantos e um braseiro para sentar.
func _relicario() -> void:
	for c in [Vector2i(0, 0), Vector2i(w - 1, 0), Vector2i(0, d - 1), Vector2i(w - 1, d - 1)]:
		if chao.has(c):
			_ocupadas[c] = true
			var p := centro_celula(c.x, c.y)
			_por(ModelosVoxel.obter("pilar"), p, 0.0)
			obstaculos.append([Vector2(p.x, p.z), 0.5])
	_fogueira(centro_celula(cx, cz) + Vector3(0, 0, 0.9))
	var livres := _livres()
	for k in mini(livres.size(), 6):
		_prop(["velas", "ossos", "velas"][k % 3], livres[k], 0.0)
	var luz := OmniLight3D.new()
	luz.light_color = Color("#c9a0ff")
	luz.light_energy = 1.4
	luz.omni_range = 9.0
	luz.position = centro_celula(cx, cz) + Vector3(0, 2.6, 0)
	add_child(luz)


func _acampamento() -> void:
	var fogo := centro_celula(cx, cz) + Vector3(-0.9, 0, -0.9)
	_fogueira(fogo)
	fogueira_pos = fogo
	var merc := ModelosVoxel.rig("mercador")
	merc.position = fogo + Vector3(-1.2, 0.2, -0.6)
	add_child(merc)
	merc.look_at(fogo + Vector3(0, 0.2, 0), Vector3.UP, true)
	obstaculos.append([Vector2(merc.position.x, merc.position.z), 0.5])
	mercador_pos = merc.position
	var livres := _livres()
	var props := ["caixote", "bau", "saco_moedas", "caixote"]
	for k in mini(livres.size(), props.size()):
		_prop(props[k], livres[k], 0.45)


func _escada() -> void:
	var livres := _livres()
	for k in mini(livres.size(), 3):
		_prop(["velas", "ossos", "velas"][k], livres[k], 0.2)


## Galeria comprida: colunas numa parede, tochas, armadilhas no caminho.
func _corredor() -> void:
	for i in range(1, w - 1, 3):
		if i == cx:
			continue
		var c := Vector2i(i, 0)
		if chao.has(c) and not _ocupadas.has(c):
			_ocupadas[c] = true
			var p := centro_celula(i, 0) + Vector3(0, 0, -0.3)
			_por(ModelosVoxel.obter("pilar"), p, 0.0)
			obstaculos.append([Vector2(p.x, p.z), 0.5])
	var livres := _livres()
	for k in mini(livres.size(), 3):
		_prop(["ossos", "velas", "ossos"][k], livres[k], 0.0)


## Arena: anel de colunas (cobertura contra projéteis) e dois braseiros.
func _arena() -> void:
	var centro := centro_celula(cx, cz)
	var raio := minf(w, d) * 0.95
	for k in 8:
		var ang := k * TAU / 8.0 + PI / 8.0
		var p := centro + Vector3(cos(ang) * raio * 1.15, 0, sin(ang) * raio * 0.85)
		var c := _celula(p.x, p.z)
		if chao.has(c) and c.x != cx and c.y != cz and not _ocupadas.has(c):
			_ocupadas[c] = true
			_por(ModelosVoxel.obter("pilar"), p, 0.0)
			obstaculos.append([Vector2(p.x, p.z), 0.5])
	for lado in [-1, 1]:
		var c := Vector2i(cx + lado * maxi(2, w / 4), cz + lado * maxi(2, d / 4))
		if chao.has(c) and not _ocupadas.has(c):
			_fogueira(centro_celula(c.x, c.y))
	var livres := _livres()
	for k in mini(livres.size(), 4):
		_prop(["ossos", "caixote", "ossos", "velas"][k], livres[k], 0.3)


## Cofre: colunas nos cantos, ouro espalhado, muitas placas no chão.
func _tesouro() -> void:
	for c in [Vector2i(0, 0), Vector2i(w - 1, 0), Vector2i(0, d - 1), Vector2i(w - 1, d - 1)]:
		if chao.has(c) and not _ocupadas.has(c):
			_ocupadas[c] = true
			var p := centro_celula(c.x, c.y)
			_por(ModelosVoxel.obter("pilar"), p, 0.0)
			obstaculos.append([Vector2(p.x, p.z), 0.5])
	var livres := _livres()
	for k in mini(livres.size(), 3):
		_prop(["saco_moedas", "velas", "saco_moedas"][k], livres[k], 0.3)
	var luz := OmniLight3D.new()
	luz.light_color = Color("#ffcf6a")
	luz.light_energy = 1.6
	luz.omni_range = 7.0
	luz.position = centro_celula(cx, cz) + Vector3(0, 2.0, 0)
	add_child(luz)


## Canais de lava: faixas de chão viram rocha derretida (com ponte no meio).
func _canais_lava() -> void:
	var linhas: Array = []
	for j in range(1, d - 1):
		if absi(j - cz) >= 2 and j % 3 == (cz + 2) % 3:
			linhas.append(j)
	for j: int in linhas:
		for i in w:
			if absi(i - cx) <= 0 or i == 0 or i == w - 1:
				continue
			var c := Vector2i(i, j)
			if chao.erase(c):
				_lava.append(c)


func _forja() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("#ff5a1a")
	mat.emission_enabled = true
	mat.emission = Color("#ff4a0a")
	mat.emission_energy_multiplier = 3.0
	for c in _lava:
		var lava := MeshInstance3D.new()
		var plano := PlaneMesh.new()
		plano.size = Vector2(2.0, 2.0)
		plano.material = mat
		lava.mesh = plano
		lava.position = centro_celula(c.x, c.y) + Vector3(0, -0.35, 0)
		lava.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lava)
	var vistas := {}
	for c in _lava:
		if vistas.has(c.y):
			continue
		vistas[c.y] = true
		var luz := OmniLight3D.new()
		luz.light_color = Color("#ff6a2a")
		luz.light_energy = 2.5
		luz.omni_range = w * 1.2
		luz.position = Vector3(0, 0.6, centro_celula(0, c.y).z)
		add_child(luz)
		_luzes_fogo.append(luz)
		var brasas := CPUParticles3D.new()
		brasas.amount = 30
		brasas.lifetime = 2.5
		brasas.position = luz.position + Vector3(0, -0.6, 0)
		brasas.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		brasas.emission_box_extents = Vector3(w, 0.1, 0.8)
		brasas.direction = Vector3.UP
		brasas.spread = 15.0
		brasas.initial_velocity_min = 0.4
		brasas.initial_velocity_max = 1.2
		brasas.gravity = Vector3(0, 0.4, 0)
		brasas.mesh = _cubo_brilhante(Color("#ff8a3a"), 0.04, 6.0)
		add_child(brasas)
	var livres := _livres()
	for k in mini(livres.size(), 3):
		_prop(["caixote", "ossos", "caixote"][k], livres[k], 0.45)


## Salas grandes ganham ilhas de entulho/colunas (bloqueiam projéteis: use de cobertura).
func _variacao() -> void:
	var livres := _livres()
	var n := 1 + (w * d) / 30
	var postos := 0
	for c: Vector2i in livres:
		if postos >= n:
			break
		if c.x <= 0 or c.y <= 0 or c.x >= w - 1 or c.y >= d - 1:
			continue
		var p := centro_celula(c.x, c.y)
		if not _longe_das_chegadas(p, 2.5):
			continue
		_ocupadas[c] = true
		postos += 1
		match bioma["id"]:
			"cristal":
				_por(ModelosVoxel.obter("cristais_gelo"), p, _rng.randf_range(0, 360))
				obstaculos.append([Vector2(p.x, p.z), 0.6])
			_:
				_por(ModelosVoxel.obter("pilar"), p, 0.0)
				obstaculos.append([Vector2(p.x, p.z), 0.5])
				var lado := Vector3(_rng.randf_range(-0.7, 0.7), 0.2, _rng.randf_range(-0.7, 0.7))
				_por(ModelosVoxel.obter("ossos" if _rng.randf() < 0.5 else "caixote"), p + lado, _rng.randf_range(0, 360))


## Enfeites do bioma: os grandes travam (cobertura), os pequenos dá para pisar.
const DECOR_SOLIDO := {"cogumelo_gigante": 0.55, "barril": 0.38, "console": 0.55, "canos": 0.4, "viga": 0.25}


func _decor() -> void:
	var lista: Array = bioma.get("decor", [])
	if lista.is_empty() or def["tipo"] == "entrada":
		return
	var livres := _livres()
	_embaralhar(livres)
	var n := 2 + (w * d) / 22
	var postos := 0
	for c: Vector2i in livres:
		if postos >= n:
			break
		var p := centro_celula(c.x, c.y) + Vector3(_rng.randf_range(-0.5, 0.5), 0, _rng.randf_range(-0.5, 0.5))
		if not _longe_das_chegadas(p, 2.4):
			continue
		var nome: String = lista[_rng.randi() % lista.size()]
		var raio: float = DECOR_SOLIDO.get(nome, 0.0)
		if raio > 0.0:
			# sólidos só onde sobra espaço em volta (nunca fecham passagem)
			var vizinhos := 0
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if chao.has(c + o) and not _ocupadas.has(c + o):
					vizinhos += 1
			if vizinhos < 4:
				continue
			_ocupadas[c] = true
			obstaculos.append([Vector2(p.x, p.z), raio, nome in BAIXOS])
		var mi := _por(ModelosVoxel.obter(nome), p + Vector3(0, 0.2, 0), _rng.randf_range(0, 360))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if raio == 0.0 else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		postos += 1


func _criar_zonas() -> void:
	var tipos: Array = bioma.get("zonas", [])
	if tipos.is_empty() or def["tipo"] in ["entrada", "acampamento"]:
		return
	var livres := _livres()
	_embaralhar(livres)
	for tipo: String in tipos:
		var n := 1
		match tipo:
			"esporos": n = 1 + (w * d) / 45
			"rasa": n = 2 + (w * d) / 40
			"goteira": n = 1 + (w * d) / 50
			"holofote": n = 1 if def["inimigos"].size() > 0 else 0
		for i in n:
			if livres.is_empty():
				break
			var c: Vector2i = livres.pop_back()
			var p := centro_celula(c.x, c.y)
			if not _longe_das_chegadas(p, 2.2) and tipo != "holofote":
				continue
			var z := {"tipo": tipo, "pos": p, "raio": 1.5, "t": _rng.randf() * 6.0}
			match tipo:
				"esporos": z["no"] = _nuvem_esporos(p)
				"rasa":
					z["raio"] = 1.3
					var agua := _agua(Vector2(2.6, 2.6))
					agua.position = p + Vector3(0, 0.22, 0)
					add_child(agua)
					z["no"] = agua
				"goteira": z["no"] = _goteira(p)
				"holofote":
					z["raio"] = 1.2
					z["centro"] = centro_celula(cx, cz)
					z["giro"] = minf(w, d) * 0.6
					z["no"] = _holofote()
			zonas.append(z)


func _nuvem_esporos(p: Vector3) -> Node3D:
	var nuvem := CPUParticles3D.new()
	nuvem.amount = 40
	nuvem.lifetime = 4.0
	nuvem.preprocess = 4.0
	nuvem.position = p + Vector3(0, 0.8, 0)
	nuvem.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	nuvem.emission_sphere_radius = 1.4
	nuvem.direction = Vector3.UP
	nuvem.spread = 180.0
	nuvem.gravity = Vector3(0, 0.05, 0)
	nuvem.initial_velocity_min = 0.05
	nuvem.initial_velocity_max = 0.2
	nuvem.scale_amount_min = 0.6
	nuvem.scale_amount_max = 1.6
	nuvem.mesh = _cubo_brilhante(Color("#c9a8ff"), 0.07, 2.0)
	add_child(nuvem)
	var luz := OmniLight3D.new()
	luz.light_color = Color("#b08aff")
	luz.light_energy = 0.7
	luz.omni_range = 2.6
	luz.position = p + Vector3(0, 1.0, 0)
	luz.shadow_enabled = false
	add_child(luz)
	return nuvem


func _goteira(p: Vector3) -> Node3D:
	var pingo := CPUParticles3D.new()
	pingo.amount = 6
	pingo.lifetime = 1.0
	pingo.position = p + Vector3(0, 3.0, 0)
	pingo.direction = Vector3.DOWN
	pingo.spread = 4.0
	pingo.gravity = Vector3(0, -9.0, 0)
	pingo.initial_velocity_min = 0.2
	pingo.initial_velocity_max = 0.4
	pingo.mesh = _cubo_brilhante(Color("#bfe6f7"), 0.03, 1.5)
	add_child(pingo)
	return pingo


func _holofote() -> Node3D:
	var luz := SpotLight3D.new()
	luz.light_color = Color("#fff4c0")
	luz.light_energy = 9.0
	luz.spot_range = 9.0
	luz.spot_angle = 11.0
	luz.light_volumetric_fog_energy = 2.5
	luz.shadow_enabled = false
	luz.position = Vector3(0, 6.0, 0)
	add_child(luz)
	return luz


## Ponto no chão iluminado agora pelo holofote (a luz gira em volta do centro).
func ponto_holofote(z: Dictionary) -> Vector3:
	var ang: float = z["t"] * 0.55
	var c: Vector3 = z["centro"]
	return c + Vector3(cos(ang) * z["giro"], 0, sin(ang * 1.3) * z["giro"] * 0.8)


func _armadilhas() -> void:
	var n: int = def.get("armadilhas_n", 0)
	if n <= 0:
		return
	var tipos: Array = bioma["armadilhas"]
	var cand: Array = []
	for c: Vector2i in chao:
		if _ocupadas.has(c):
			continue
		var p := centro_celula(c.x, c.y)
		if not _longe_das_chegadas(p, 2.4):
			continue
		# galerias: armadilhas no caminho; nos outros, mais fora da cruz
		var no_caminho := c.x == cx or c.y == cz
		if def["tipo"] == "corredor" or not no_caminho or _rng.randf() < 0.3:
			cand.append(c)
	_embaralhar(cand)
	var postas: Array[Vector2i] = []
	for c: Vector2i in cand:
		if armadilhas.size() >= n:
			break
		var perto := false
		for o in postas:
			if absi(o.x - c.x) + absi(o.y - c.y) < 2:
				perto = true
		if perto:
			continue
		var tipo: String = tipos[_rng.randi() % tipos.size()]
		var p := centro_celula(c.x, c.y)
		var dir := Vector3.ZERO
		if tipo == "jato":
			# o fogo sai para o lado mais comprido da sala
			dir = Vector3(1, 0, 0) if w >= d else Vector3(0, 0, 1)
			if (p.x > 0 and dir.x > 0) or (p.z > 0 and dir.z > 0):
				dir = -dir
		postas.append(c)
		_ocupadas[c] = true
		armadilhas.append({"tipo": tipo, "pos": p, "dir": dir, "fase": _rng.randf() * 4.0})
		if tipo == "jato":
			# o totem de fogo é sólido
			obstaculos.append([Vector2(p.x, p.z), 0.45])


# --- Segredos, eventos, gelo fino, elevador -----------------------------------------

## Rachaduras brilhantes e um sopro de neve: dá para desconfiar da parede.
func _marcar_secreta(dir: String, parede: Node3D, pos: Vector3, rot: float) -> void:
	var nos: Array[Node] = [parede]
	var rachas := Node3D.new()
	rachas.position = pos
	rachas.rotation_degrees.y = rot
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.55, 0.85, 1.0, 0.9)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var pontos := [Vector2(0, 0.2), Vector2(0.25, 0.7), Vector2(-0.1, 1.2), Vector2(0.3, 1.7), Vector2(0.0, 2.2), Vector2(-0.35, 0.9), Vector2(-0.6, 1.4)]
	for k in pontos.size() - 1:
		var a: Vector2 = pontos[k]
		var b: Vector2 = pontos[k + 1] if k != 4 else pontos[1]
		var seg := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(0.05, a.distance_to(b) + 0.05, 0.02)
		bx.material = mat
		seg.mesh = bx
		seg.position = Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, 0)
		seg.rotation.z = -atan2(b.x - a.x, b.y - a.y)
		rachas.add_child(seg)
	var sopro := CPUParticles3D.new()
	sopro.amount = 10
	sopro.lifetime = 2.0
	sopro.position = Vector3(0, 1.0, 0.1)
	sopro.direction = Vector3(0, 0.2, 1)
	sopro.spread = 25.0
	sopro.initial_velocity_min = 0.3
	sopro.initial_velocity_max = 0.6
	sopro.gravity = Vector3.ZERO
	sopro.mesh = _cubo_brilhante(Color("#dbe8ff"), 0.03, 1.0)
	rachas.add_child(sopro)
	add_child(rachas)
	nos.append(rachas)
	paredes_secretas.append({"dir": dir, "nos": nos})


## Abre a passagem secreta (a Exploracao marca o outro lado).
func abrir_secreta(dir: String) -> void:
	if not def.has("secretas_abertas"):
		def["secretas_abertas"] = {}
	def["secretas_abertas"][dir] = true
	for ps in paredes_secretas.duplicate():
		if ps["dir"] != dir:
			continue
		for n: Node in ps["nos"]:
			if is_instance_valid(n):
				n.queue_free()
		paredes_secretas.erase(ps)
	if dir == "n":
		_por(_malha("arco"), Vector3(centro_celula(cx, 0).x, 0, -d - 0.25), 0.0)
	else:
		_por(_malha("arco"), Vector3(-w - 0.25, 0, centro_celula(0, cz).z), 90.0)


func _evento() -> void:
	var tipo: String = def.get("evento", "")
	if tipo == "":
		return
	var livres := _livres()
	var c := Vector2i(-1, -1)
	for l: Vector2i in livres:
		if l.x > 0 and l.y > 0 and l.x < w - 1 and l.y < d - 1 and _longe_das_chegadas(centro_celula(l.x, l.y), 2.5):
			c = l
			break
	if c.x < 0:
		return
	_ocupadas[c] = true
	evento_pos = centro_celula(c.x, c.y)
	var usado: bool = def.get("evento_usado", false)
	evento_tipo = "" if usado else tipo
	var luz := OmniLight3D.new()
	luz.omni_range = 4.0
	luz.position = evento_pos + Vector3(0, 1.4, 0)
	match tipo:
		"altar":
			_bloco(evento_pos + Vector3(0, 0.45, 0), Vector3(1.3, 0.7, 0.8), Color("#3a3036"))
			_bloco(evento_pos + Vector3(0, 0.85, 0), Vector3(1.5, 0.12, 1.0), Color("#5a2a2e"))
			_por(ModelosVoxel.obter("velas"), evento_pos + Vector3(0.5, 0.9, 0.2), 0.0)
			_por(ModelosVoxel.obter("ossos"), evento_pos + Vector3(-0.6, 0.2, 0.6), 30.0)
			luz.light_color = Color("#ff3a2a")
			luz.light_energy = 0.4 if usado else 2.0
			obstaculos.append([Vector2(evento_pos.x, evento_pos.z), 0.75])
		"fonte":
			var bacia := MeshInstance3D.new()
			var cil := CylinderMesh.new()
			cil.top_radius = 0.75
			cil.bottom_radius = 0.85
			cil.height = 0.6
			var mp := StandardMaterial3D.new()
			mp.albedo_color = Color("#4a4652")
			cil.material = mp
			bacia.mesh = cil
			bacia.position = evento_pos + Vector3(0, 0.5, 0)
			add_child(bacia)
			if not usado:
				var agua := MeshInstance3D.new()
				var disco := CylinderMesh.new()
				disco.top_radius = 0.62
				disco.bottom_radius = 0.62
				disco.height = 0.02
				var ma := StandardMaterial3D.new()
				ma.albedo_color = Color("#9a4aff")
				ma.emission_enabled = true
				ma.emission = Color("#9a4aff")
				ma.emission_energy_multiplier = 2.5
				disco.material = ma
				agua.mesh = disco
				agua.position = evento_pos + Vector3(0, 0.81, 0)
				add_child(agua)
				evento_nos.append(agua)
			luz.light_color = Color("#a65cff")
			luz.light_energy = 0.3 if usado else 1.8
			obstaculos.append([Vector2(evento_pos.x, evento_pos.z), 0.85])
		"prisioneiro":
			for x in [-0.5, 0.5]:
				_bloco(evento_pos + Vector3(x, 1.2, -0.6), Vector3(0.12, 2.4, 0.12), Color("#2a2a30"))
			if not usado:
				var preso := ModelosVoxel.rig("explorador")
				preso.position = evento_pos + Vector3(0, 0.2, 0)
				preso.rotation.y = PI
				preso.agachado = true
				preso.definir_tinta(Color("#8a8a90"), ["cabeca", "tronco"])
				add_child(preso)
				evento_nos.append(preso)
			luz.light_color = Color("#ffcf8a")
			luz.light_energy = 0.3 if usado else 1.2
			obstaculos.append([Vector2(evento_pos.x, evento_pos.z), 0.5])
	add_child(luz)
	evento_nos.append(luz)


func _gelo_fino() -> void:
	var n: int = def.get("gelo_fino", 0)
	if n <= 0:
		return
	var livres := _livres()
	for c: Vector2i in livres:
		if gelo_fino.size() >= n:
			break
		var p := centro_celula(c.x, c.y)
		if not _longe_das_chegadas(p, 2.2):
			continue
		_ocupadas[c] = true
		var semente := gelo_fino.size() % 4
		var placa := MeshInstance3D.new()
		placa.mesh = placa_gelo(semente, 0)
		placa.position = p + Vector3(0, 0.17, 0)
		add_child(placa)
		gelo_fino.append({"c": c, "pos": p, "no": placa, "rachas": placa, "semente": semente, "t": 0.0})


## Placa de gelo fino em voxels: azul profundo no meio (a água escura lá
## embaixo aparece), clareando para as bordas, com geada na borda, bolhas
## presas e veios. nivel 1-2 = rachaduras brancas que se espalham do centro.
static func placa_gelo(semente: int, nivel: int) -> ArrayMesh:
	var chave := "gelo_fino_%d_%d" % [semente, nivel]
	var pronta := malha_em_cache(chave)
	if pronta:
		return pronta
	var v := VoxelBuilder.new(0.1)
	var fundo := Color("#123049")
	var meio := Color("#2f6f96")
	var claro := Color("#86c9e6")
	var geada := Color("#e4f6ff")
	var rachas := {}
	if nivel > 0:
		var rng := RandomNumberGenerator.new()
		rng.seed = 900 + semente
		var ramos := 5 if nivel == 1 else 9
		for r in ramos:
			var ang := TAU * r / ramos + rng.randf_range(-0.3, 0.3)
			var pos := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0))
			var passos := rng.randi_range(5, 8) if nivel == 1 else rng.randi_range(8, 11)
			for k in passos:
				ang += rng.randf_range(-0.55, 0.55)
				pos += Vector2(cos(ang), sin(ang))
				var cel := Vector2i(roundi(pos.x), roundi(pos.y))
				if absi(cel.x) <= 9 and absi(cel.y) <= 9:
					rachas[cel] = 1.0 - float(k) / passos
				# galho curto
				if nivel == 2 and k > 2 and rng.randf() < 0.25:
					var g := pos + Vector2(cos(ang + 1.4), sin(ang + 1.4)) * 1.5
					rachas[Vector2i(roundi(g.x), roundi(g.y))] = 0.4
	for x in range(-10, 10):
		for z in range(-10, 10):
			var borda := maxf(absf(x + 0.5), absf(z + 0.5)) / 10.0
			var ruido := VoxelBuilder.aleatorio(Vector3i(x, semente, z), 41)
			var manchas := VoxelBuilder.aleatorio(Vector3i(x / 3, semente, z / 3), 77)
			var cor := meio.lerp(claro, clampf(pow(borda, 1.6) + (manchas - 0.5) * 0.35, 0.0, 1.0))
			cor = cor.lerp(fundo, clampf(0.35 - borda, 0.0, 0.35) * manchas)
			var brilho := 0.05
			var rug := 0.06
			if borda > 0.86 and ruido < 0.75 or borda > 0.95:
				cor = geada.lerp(claro, ruido * 0.4)
				rug = 0.5
			elif ruido > 0.96:
				cor = Color("#d8f3ff")  # bolha presa
				brilho = 0.25
			var c2 := Vector2i(x, z)
			if rachas.has(c2):
				cor = Color("#f2fbff").lerp(Color("#9fe6ff"), 1.0 - rachas[c2])
				brilho = 0.35 + 0.3 * rachas[c2]
				rug = 0.4
			v.por(Vector3i(x, 1, z), cor, brilho, rug)
			v.por(Vector3i(x, 0, z), fundo.lerp(meio, 0.3 * ruido), 0.0, 0.1)
	return guardar_malha(chave, v.construir(false))


func _elevador() -> void:
	if not def.get("elevador", false):
		return
	var c := Vector2i(1, 1)
	for l: Vector2i in [Vector2i(1, 1), Vector2i(w - 2, 1), Vector2i(1, d - 2), Vector2i(2, 1)]:
		if chao.has(l) and not _ocupadas.has(l) and l.x != cx and l.y != cz:
			c = l
			break
	_ocupadas[c] = true
	elevador_pos = centro_celula(c.x, c.y)
	_bloco(elevador_pos + Vector3(0, 0.32, 0), Vector3(1.6, 0.14, 1.6), Color("#3a3c44"))
	_bloco(elevador_pos + Vector3(0, 0.4, 0), Vector3(1.4, 0.03, 1.4), Color("#6a5a3a"))
	for o in [Vector3(-0.75, 0, -0.75), Vector3(0.75, 0, -0.75), Vector3(-0.75, 0, 0.75), Vector3(0.75, 0, 0.75)]:
		_bloco(elevador_pos + o + Vector3(0, 4.0, 0), Vector3(0.05, 7.5, 0.05), Color("#22242a"))
	_bloco(elevador_pos + Vector3(0.9, 0.8, 0), Vector3(0.1, 0.9, 0.1), Color("#5a4a3a"))
	var luz := OmniLight3D.new()
	luz.light_color = Color("#ffd36b")
	luz.light_energy = 1.0
	luz.omni_range = 3.0
	luz.position = elevador_pos + Vector3(0, 1.6, 0)
	add_child(luz)
	obstaculos.append([Vector2(elevador_pos.x + 0.9, elevador_pos.z), 0.2])


## Corpos de exploradores que morreram nesta sala (eles ficam).
func _corpos() -> void:
	for c in def["corpos"]:
		# formato antigo: só a posição
		var info: Dictionary = c if c is Dictionary else {"pos": c, "itens": []}
		novo_corpo(info)


## Põe um corpo na sala montada (também no meio do jogo, quando alguém cai no co-op).
func novo_corpo(info: Dictionary) -> void:
		var p: Vector3 = info["pos"]
		var corpo := _por(ModelosVoxel.obter("explorador_caido"), p + Vector3(0, 0.55, 0), 0.0)
		corpo.rotation_degrees = Vector3(-90, _rng.randf_range(0, 360), 0)
		if not (info["itens"] as Array).is_empty() or info.get("moedas", 0) > 0 or info.get("almas", 0) > 0:
			var melhor := 0
			for it: Dictionary in info["itens"]:
				melhor = maxi(melhor, it["raridade"])
			var luz := OmniLight3D.new()
			luz.light_color = Itens.cor_raridade(melhor)
			luz.light_energy = 1.5
			luz.omni_range = 2.5
			luz.position = p + Vector3(0, 0.6, 0)
			add_child(luz)
			corpos_com_bolsa.append({"def": info, "no": luz, "pos": p})


## Itens no chão (girando sobre um brilho da cor da raridade) e baús.
func _itens() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([def["semente"], "itens"])
	var livres: Array = []
	for c: Vector2i in chao:
		if c.x != cx and c.y != cz and not _ocupadas.has(c):
			livres.append(c)
	var tirar_livre := func() -> Vector3:
		while not livres.is_empty():
			var c: Vector2i = livres.pop_at(rng.randi() % livres.size())
			var p := centro_celula(c.x, c.y)
			if pode_andar(p, 0.45) and _longe_das_chegadas(p, 1.6):
				_ocupadas[c] = true
				return p
		return centro_celula(cx, cz) + Vector3(1.0, 0, 1.0)
	for i in def["baus"].size():
		var b: Dictionary = def["baus"][i]
		var p: Vector3 = tirar_livre.call()
		var no := _por(ModelosVoxel.obter("bau_aberto" if b["aberto"] else "bau"), p, rng.randf_range(-30, 30))
		obstaculos.append([Vector2(p.x, p.z), 0.45])
		if b["aberto"]:
			# já aberto (nesta ou noutra visita): fica aberto e não abre de novo
			continue
		var luz: OmniLight3D = null
		if not b["aberto"]:
			luz = OmniLight3D.new()
			# o mímico brilha num tom um pouco mais quente (dá para desconfiar)
			luz.light_color = Color("#ffa04a") if b.get("mimico", false) else Color("#ffc65a")
			luz.light_energy = 1.4
			luz.omni_range = 2.2
			luz.position = p + Vector3(0, 0.9, 0)
			add_child(luz)
		baus.append({"def": b, "indice": i, "no": no, "luz": luz, "pos": p})
	for item: Dictionary in def["itens"]:
		if not item.has("pos"):
			item["pos"] = tirar_livre.call()
		_mostrar_item(item)
	if not def.has("moedas"):
		def["moedas"] = []
	for m: Dictionary in def["moedas"]:
		_mostrar_moedas(m)


## Larga moedas no chão (perto de `perto`).
func largar_moedas(qtd: int, perto: Vector3) -> void:
	if qtd <= 0:
		return
	if not def.has("moedas"):
		def["moedas"] = []
	var a := randf() * TAU
	var p := perto + Vector3(cos(a), 0, sin(a)) * randf_range(0.2, 0.6)
	if not pode_andar(p, 0.2):
		p = perto
	var m := {"pos": Vector3(p.x, 0, p.z), "qtd": qtd}
	def["moedas"].append(m)
	_mostrar_moedas(m)


func _mostrar_moedas(m: Dictionary) -> void:
	var no := Node3D.new()
	no.position = m["pos"]
	add_child(no)
	var mi := MeshInstance3D.new()
	mi.mesh = ModelosVoxel.obter("saco_moedas")
	mi.scale = Vector3.ONE * clampf(0.45 + m["qtd"] * 0.04, 0.45, 1.0)
	mi.name = "Malha"
	no.add_child(mi)
	var luz := OmniLight3D.new()
	luz.light_color = Color("#ffd36b")
	luz.light_energy = 0.9
	luz.omni_range = 1.4
	luz.position = Vector3(0, 0.4, 0)
	no.add_child(luz)
	moedas_chao.append({"def": m, "no": no})


func pegar_moedas(entrada: Dictionary) -> int:
	def["moedas"].erase(entrada["def"])
	moedas_chao.erase(entrada)
	(entrada["no"] as Node3D).queue_free()
	return entrada["def"]["qtd"]


## Estoque do mercador (gerado uma vez por sala, pela seed).
func loja() -> Array:
	if not def.has("loja"):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([def["semente"], "loja"])
		var lista := []
		var andar: int = def.get("andar", 1)
		for base in ["brasa_viva", "cristal_gelo", "fragmento_meteoro", "lagrima_abismo"]:
			if rng.randf() < 0.5:
				lista.append(Itens.gerar(rng, andar, 0, base))
		for i in 4:
			lista.append(Itens.gerar(rng, andar, 1))
		var consumiveis := ["bomba_gelo", "bomba_brasa", "facas", "oleo_brasa", "pedra_amolar", "tonico_ferro", "po_eco", "sinalizador", "bandagem", "isca"]
		for i in 3:
			lista.append(Itens.consumivel(consumiveis[rng.randi() % consumiveis.size()]))
		def["loja"] = lista
	return def["loja"]


func _mostrar_item(item: Dictionary) -> void:
	var pos: Vector3 = item["pos"]
	var r: int = item["raridade"]
	var cor := Itens.cor_raridade(r)
	if Itens.categoria(item) == "essencia":
		cor = Bolsa.ELEMENTOS[item["stats"].keys()[0]]["cor"]
	elif Itens.categoria(item) == "gema":
		cor = Itens.GEMAS[item["elemento"]]["cor"]
	var no := Node3D.new()
	no.position = pos
	add_child(no)
	var malha := MeshInstance3D.new()
	malha.mesh = ModelosItens.malha(item)
	malha.scale = Vector3.ONE * ModelosItens.escala_chao(item)
	malha.name = "Malha"
	no.add_child(malha)
	var luz := OmniLight3D.new()
	luz.light_color = Itens.cor_raridade(r).lerp(cor, 0.5)
	luz.light_energy = 1.2 + r * 0.6
	luz.omni_range = 2.4 + r * 0.3
	luz.position = Vector3(0, 0.6, 0)
	no.add_child(luz)
	var brilho := CPUParticles3D.new()
	brilho.amount = 10 + r * 6
	brilho.lifetime = 1.6
	brilho.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	brilho.emission_ring_axis = Vector3.UP
	brilho.emission_ring_radius = 0.35
	brilho.emission_ring_inner_radius = 0.25
	brilho.emission_ring_height = 0.0
	brilho.direction = Vector3.UP
	brilho.spread = 5.0
	brilho.gravity = Vector3.ZERO
	brilho.initial_velocity_min = 0.3
	brilho.initial_velocity_max = 0.6 + r * 0.3
	var cubo := BoxMesh.new()
	cubo.size = Vector3.ONE * 0.04
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Itens.cor_raridade(r) * (1.0 + r * 0.6)
	cubo.material = mat
	brilho.mesh = cubo
	brilho.position = Vector3(0, 0.1, 0)
	no.add_child(brilho)
	# Anel aceso no chão em TODO item (até o comum): dá para achar de longe
	var anel := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.42
	tor.outer_radius = 0.52
	tor.rings = 24
	tor.ring_segments = 6
	var mat_anel := StandardMaterial3D.new()
	mat_anel.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_anel.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var cor_anel := Color("#f4efe2") if r <= 0 else cor
	mat_anel.albedo_color = Color(cor_anel.r, cor_anel.g, cor_anel.b, 0.85)
	tor.material = mat_anel
	anel.mesh = tor
	anel.scale = Vector3(1.0, 0.15, 1.0)
	anel.position = Vector3(0, 0.36, 0)
	anel.name = "Anel"
	no.add_child(anel)
	# coluninha de luz curta (os raros ganham o feixe alto abaixo)
	if r < 3:
		var col := MeshInstance3D.new()
		var cc := CylinderMesh.new()
		cc.top_radius = 0.02
		cc.bottom_radius = 0.1
		cc.height = 1.4
		var mat_col := StandardMaterial3D.new()
		mat_col.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat_col.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat_col.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat_col.albedo_color = Color(cor_anel.r, cor_anel.g, cor_anel.b, 0.35)
		cc.material = mat_col
		col.mesh = cc
		col.position = Vector3(0, 1.05, 0)
		no.add_child(col)
	# Épico e lendário: feixe de luz subindo do chão.
	if r >= 3:
		var feixe := MeshInstance3D.new()
		var cil := CylinderMesh.new()
		cil.top_radius = 0.05 + 0.05 * (r - 3)
		cil.bottom_radius = 0.18 + 0.08 * (r - 3)
		cil.height = 5.0
		cil.radial_segments = 12
		cil.cap_top = false
		cil.cap_bottom = false
		var fm := StandardMaterial3D.new()
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		fm.cull_mode = BaseMaterial3D.CULL_DISABLED
		var c := Itens.cor_raridade(r)
		fm.albedo_color = Color(c.r * 1.6, c.g * 1.6, c.b * 1.6, 0.35)
		cil.material = fm
		feixe.mesh = cil
		feixe.position = Vector3(0, 2.5, 0)
		feixe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		feixe.name = "Feixe"
		no.add_child(feixe)
	itens_chao.append({"item": item, "no": no, "pos": pos})


func pegar_item(entrada: Dictionary) -> void:
	def["itens"].erase(entrada["item"])
	entrada["item"].erase("pos")
	itens_chao.erase(entrada)
	(entrada["no"] as Node3D).queue_free()


## Larga um item no chão (perto de `perto`, num lugar livre).
func largar_item(item: Dictionary, perto: Vector3, raio := 0.8) -> void:
	var pos := perto
	for tentativa in 12:
		var a := randf() * TAU
		var p := perto + Vector3(cos(a), 0, sin(a)) * raio * (0.6 + randf() * 0.6)
		if pode_andar(p, 0.3):
			pos = p
			break
	item["pos"] = Vector3(pos.x, 0, pos.z)
	def["itens"].append(item)
	_mostrar_item(item)


func abrir_bau(bau: Dictionary) -> Array[Dictionary]:
	bau["def"]["aberto"] = true
	baus.erase(bau)
	if bau["luz"]:
		(bau["luz"] as Node3D).queue_free()
	mostrar_bau_aberto(bau)
	var rng := RandomNumberGenerator.new()
	rng.randomize()  # baús sorteiam na hora (RNG), não pela seed
	var lista: Array[Dictionary] = []
	var andar_n: int = def.get("andar", 1)
	if bau["def"].get("so_armas", false):
		for i in 2:
			lista.append(Itens.gerar(rng, andar_n, bau["def"]["bonus"] + 1, Itens.base_aleatoria(rng, "arma")))
	else:
		for i in 1 + (1 if rng.randf() < 0.45 else 0) + (1 if bau["def"]["bonus"] >= 2 else 0):
			lista.append(Itens.gerar(rng, andar_n, bau["def"]["bonus"]))
	if bau["def"].get("gema", false):
		lista.append(Itens.gema_aleatoria(rng, andar_n))
	return lista


## Troca o modelo pelo do baú aberto (com um pulinho da tampa).
func mostrar_bau_aberto(bau: Dictionary) -> void:
	var no: MeshInstance3D = bau.get("no")
	if not is_instance_valid(no):
		return
	no.mesh = ModelosVoxel.obter("bau_aberto")
	var tw := no.create_tween()
	no.scale = Vector3(1.1, 0.85, 1.1)
	tw.tween_property(no, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func esvaziar_corpo(corpo: Dictionary) -> Array:
	var itens: Array = (corpo["def"]["itens"] as Array).duplicate()
	corpo["def"]["itens"] = []
	corpos_com_bolsa.erase(corpo)
	(corpo["no"] as Node3D).queue_free()
	return itens


func _criar_inimigos() -> void:
	var candidatas: Array = chao.keys()
	_embaralhar(candidatas)
	var k := 0
	for indice in def["inimigos"].size():
		if indice in def["mortos"]:
			continue
		var nome: String = def["inimigos"][indice]
		var rig := ModelosVoxel.rig(nome)
		var flutua := rig.locomocao == RigVoxel.Locomocao.FLUTUANTE
		var pos := centro_celula(cx, cz)
		for tentativa in candidatas.size():
			var c: Vector2i = candidatas[(k + tentativa) % candidatas.size()]
			var p := centro_celula(c.x, c.y) + Vector3(_rng.randf_range(-0.5, 0.5), 0, _rng.randf_range(-0.5, 0.5))
			if pode_andar(p, 0.4, flutua) and _longe_das_chegadas(p, 3.2 if tentativa < candidatas.size() / 2 else 2.0):
				pos = p
				k += tentativa + 1
				break
		if indice == 0 and def["tipo"] == "escada":
			var lado := "n" if not tem_porta("n") else "o"
			pos = pos_porta(lado) - _normal_porta(lado) * 2.2
		rig.position = pos + Vector3(0, 0.2, 0)
		rig.rotation.y = _rng.randf_range(0, TAU)
		add_child(rig)
		var grupo: String = CriaturasVoxel.INFO[nome]["grupo"]
		inimigos.append({
			"rig": rig, "indice": indice, "nome": nome,
			"hp": roundi((6 if grupo == "Golens" else (4 if nome == "olho_abismo" else 3)) * (1.0 + 0.45 * (def.get("andar", 1) - 1))),
			"recarga": _rng.randf_range(0.5, 1.5),
		})


# --- Ajudantes ----------------------------------------------------------------

## Inimigos não nascem em cima de quem chega (portas e centro).
func _longe_das_chegadas(p: Vector3, minimo: float) -> bool:
	if p.distance_to(centro_celula(cx, cz)) < minimo:
		return false
	for dir: String in DIRS:
		if tem_porta(dir) and p.distance_to(pos_entrada(dir)) < minimo:
			return false
	return true


## Restos pequenos (ossos, velas, moedas) não travam ninguém: dá para passar por cima.
const PROPS_ANDAVEIS := ["ossos", "velas", "saco_moedas"]


func _prop(nome: String, c: Vector2i, raio: float) -> void:
	if nome in PROPS_ANDAVEIS:
		raio = 0.0
	elif nome == "caixote":
		raio = minf(raio, 0.38)
	_ocupadas[c] = true
	var p := centro_celula(c.x, c.y) + Vector3(_rng.randf_range(-0.4, 0.4), 0.2, _rng.randf_range(-0.4, 0.4))
	var rot := _rng.randf_range(0, 360)
	if nome == "caixote":
		var k := _n_caixotes
		_n_caixotes += 1
		if (def.get("caixotes_quebrados", []) as Array).has(k):
			return
		var ob := [Vector2(p.x, p.z), raio, true]
		obstaculos.append(ob)
		caixotes.append({"no": _por(ModelosVoxel.obter(nome), p, rot), "pos": Vector3(p.x, 0, p.z), "ob": ob, "k": k})
		return
	_por(ModelosVoxel.obter(nome), p, rot)
	if raio > 0.0:
		obstaculos.append([Vector2(p.x, p.z), raio, nome in BAIXOS])


var _n_caixotes := 0


## Quebra um caixote (fica quebrado se voltar à sala).
func quebrar_caixote(cx: Dictionary) -> void:
	caixotes.erase(cx)
	obstaculos.erase(cx["ob"])
	if is_instance_valid(cx["no"]):
		(cx["no"] as Node).queue_free()
	if not def.has("caixotes_quebrados"):
		def["caixotes_quebrados"] = []
	(def["caixotes_quebrados"] as Array).append(cx["k"])


func _fogueira(p: Vector3) -> void:
	fogueiras.append(p)
	_ocupadas[_celula(p.x, p.z)] = true
	_fogo_bases.append(_por(ModelosVoxel.obter("fogueira"), p + Vector3(0, 0.2, 0), 0.0))
	_chamas.append(_por(ModelosVoxel.obter("chama"), p + Vector3(0, 0.3, 0), 0.0))
	obstaculos.append([Vector2(p.x, p.z), 0.65])
	var luz := OmniLight3D.new()
	luz.light_color = Color("#ff9a45")
	luz.light_energy = 3.0
	luz.omni_range = 8.0
	luz.shadow_enabled = true
	luz.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
	luz.position = p + Vector3(0, 0.9, 0)
	add_child(luz)
	_luzes_fogo.append(luz)
	_fogo_luzes.append(luz)
	var fumaca := CPUParticles3D.new()
	fumaca.position = p + Vector3(0, 0.5, 0)
	fumaca.amount = 14
	fumaca.lifetime = 2.2
	fumaca.mesh = _cubo_brilhante(Color("#4a4a50"), 0.12, 0.0)
	fumaca.direction = Vector3.UP
	fumaca.spread = 12.0
	fumaca.initial_velocity_min = 0.4
	fumaca.initial_velocity_max = 0.8
	fumaca.gravity = Vector3(0, 0.25, 0)
	fumaca.scale_amount_min = 0.6
	fumaca.scale_amount_max = 1.6
	fumaca.emitting = false
	add_child(fumaca)
	_fogo_fumaca.append(fumaca)
	var faisca := CPUParticles3D.new()
	_fogo_faiscas.append(faisca)
	faisca.position = p + Vector3(0, 0.7, 0)
	faisca.amount = 20
	faisca.lifetime = 1.8
	faisca.mesh = _cubo_brilhante(Color("#ffa040"), 0.035, 5.0)
	faisca.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	faisca.emission_sphere_radius = 0.25
	faisca.direction = Vector3.UP
	faisca.spread = 20.0
	faisca.initial_velocity_min = 0.5
	faisca.initial_velocity_max = 1.2
	faisca.gravity = Vector3(0, 0.3, 0)
	add_child(faisca)


func _tocha(p: Vector3, rot_y: float) -> void:
	_por(ModelosVoxel.obter("tocha"), p, rot_y)
	var luz := OmniLight3D.new()
	luz.light_color = bioma.get("tocha", Color("#ff9a45"))
	luz.light_energy = 1.4
	luz.omni_range = 4.5
	luz.position = p + Vector3(0, 0.5, 0) + Vector3(0, 0, 0.25).rotated(Vector3.UP, deg_to_rad(rot_y))
	add_child(luz)
	_luzes_fogo.append(luz)


func _por(malha: Mesh, pos: Vector3, rot_y: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = malha
	if _tinta.a > 0.0:
		mi.set_instance_shader_parameter("tinta", _tinta)
	mi.position = pos
	mi.rotation_degrees.y = rot_y
	add_child(mi)
	return mi


func _bloco(pos: Vector3, tamanho: Vector3, cor: Color) -> void:
	var caixa := BoxMesh.new()
	caixa.size = tamanho
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cor
	mat.roughness = 1.0
	caixa.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = caixa
	mi.position = pos
	add_child(mi)


func _embaralhar(lista: Array) -> void:
	for i in range(lista.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var tmp = lista[i]
		lista[i] = lista[j]
		lista[j] = tmp


func _cubo_brilhante(cor: Color, tamanho: float, energia: float) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3.ONE * tamanho
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cor
	mat.emission_enabled = true
	mat.emission = cor
	mat.emission_energy_multiplier = energia
	m.material = mat
	return m


## Malhas compartilhadas entre salas (geradas uma vez só).
static func _malha(chave: String) -> ArrayMesh:
	var m := malha_em_cache(chave)
	if m != null:
		return m
	var partes := chave.split("_")
	var n := partes[-1].to_int() if partes.size() > 1 else 1
	match partes[0]:
		"chao": m = ModelosVoxel.chao_pedra(n)
		"borda": m = ModelosVoxel.chao_borda(n)
		"parede": m = ModelosVoxel.parede_pedra(n)
		"mureta": m = ModelosVoxel.parede_baixa(n)
		_: m = ModelosVoxel.obter(chave)
	return guardar_malha(chave, m)


## Cache de malhas compartilhado com o pré-aquecimento (thread).
static func malha_em_cache(chave: String) -> ArrayMesh:
	PreAquecer.trava.lock()
	var m: ArrayMesh = _malhas.get(chave)
	PreAquecer.trava.unlock()
	return m


## Guarda (se ninguém guardou antes) e devolve a malha do cache.
static func guardar_malha(chave: String, m: ArrayMesh) -> ArrayMesh:
	PreAquecer.trava.lock()
	if _malhas.has(chave):
		m = _malhas[chave]
	else:
		_malhas[chave] = m
	PreAquecer.trava.unlock()
	return m


static func _agua(tamanho: Vector2) -> MeshInstance3D:
	if _material_agua == null:
		var normal_a := NoiseTexture2D.new()
		normal_a.seamless = true
		normal_a.as_normal_map = true
		normal_a.bump_strength = 6.0
		normal_a.noise = FastNoiseLite.new()
		(normal_a.noise as FastNoiseLite).frequency = 0.012
		var normal_b := normal_a.duplicate() as NoiseTexture2D
		normal_b.noise = FastNoiseLite.new()
		(normal_b.noise as FastNoiseLite).seed = 7
		(normal_b.noise as FastNoiseLite).frequency = 0.02
		var ruido := NoiseTexture2D.new()
		ruido.seamless = true
		ruido.noise = FastNoiseLite.new()
		(ruido.noise as FastNoiseLite).frequency = 0.03
		_material_agua = ShaderMaterial.new()
		_material_agua.shader = load("res://assets/shaders/agua.gdshader")
		_material_agua.set_shader_parameter("normal_a", normal_a)
		_material_agua.set_shader_parameter("normal_b", normal_b)
		_material_agua.set_shader_parameter("ruido_espuma", ruido)
	var plano := PlaneMesh.new()
	plano.size = tamanho
	plano.subdivide_width = int(tamanho.x * 12)
	plano.subdivide_depth = int(tamanho.y * 12)
	plano.material = _material_agua
	var mi := MeshInstance3D.new()
	mi.mesh = plano
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _atualizar_holofotes(delta: float) -> void:
	for z in zonas:
		if z["tipo"] != "holofote":
			continue
		z["t"] += delta
		var luz: SpotLight3D = z["no"]
		var alvo := ponto_holofote(z)
		luz.position = Vector3(z["centro"].x, 6.0, z["centro"].z)
		luz.look_at(alvo, Vector3.FORWARD)


func _process(delta: float) -> void:
	_atualizar_holofotes(delta)
	_t += delta
	for i in _luzes_fogo.size():
		var luz := _luzes_fogo[i]
		if not luz.has_meta("base"):
			luz.set_meta("base", luz.light_energy)
		var n := sin(_t * (11.0 + i * 2.3) + i) * 0.5 + sin(_t * 7.3 + i * 1.7) * 0.3
		luz.light_energy = luz.get_meta("base") * (1.0 + n * 0.15)
	for i in itens_chao.size():
		var no: Node3D = itens_chao[i]["no"]
		var malha: Node3D = no.get_node("Malha")
		malha.position.y = 0.3 + sin(_t * 2.2 + i) * 0.08
		malha.rotation.y = _t * 1.4
		var anel := no.get_node_or_null("Anel") as Node3D
		if anel:
			var k := 1.0 + sin(_t * 3.0 + i) * 0.08
			anel.scale = Vector3(k, 0.15, k)
	var antes := _fogo_k
	_fogo_k = move_toward(_fogo_k, 0.0 if fogo_apagado else 1.0, delta * 0.8)
	for c in _chamas:
		var n := sin(_t * 13.0) * 0.5 + sin(_t * 23.0) * 0.2
		c.scale = Vector3(1.0 + n * 0.04, 1.0 + n * 0.1, 1.0 + n * 0.04) * maxf(0.001, _fogo_k)
		c.visible = _fogo_k > 0.02
	for luz in _fogo_luzes:
		luz.light_energy *= _fogo_k
	if (antes > 0.5) != (_fogo_k > 0.5) or (antes == 1.0 and fogo_apagado) or (antes == 0.0 and not fogo_apagado):
		for f in _fogo_faiscas:
			f.emitting = not fogo_apagado
		for f in _fogo_fumaca:
			f.emitting = fogo_apagado
		# brasas molhadas: sem brilho, madeira escura
		if _mat_fogo_molhado == null:
			_mat_fogo_molhado = StandardMaterial3D.new()
			_mat_fogo_molhado.vertex_color_use_as_albedo = true
			_mat_fogo_molhado.albedo_color = Color(0.45, 0.45, 0.5)
			_mat_fogo_molhado.roughness = 0.35
		for b in _fogo_bases:
			b.material_override = _mat_fogo_molhado if _fogo_k < 0.5 else null
