class_name AtaquesVariados
extends Node
## Golpes variados dos inimigos (além de corpo/investida/projétil/área):
##
##   raio       feixe de luz em linha reta ("n" feixes, "varre" = gira enquanto dura)
##   fissura    erupções que correm pelo chão até você ("ramos", "estrela", "segue")
##   cone       sopro contínuo à frente (fogo, gelo, esporos...)
##   anel       onda em anel que cresce a partir do inimigo ("n" anéis): role por cima
##   minas      orbes que armam no chão e explodem quando você chega perto
##   vortice    redemoinho que puxa e depois explode
##   salto      pula e cai em cima de você ("onda_pouso" solta um anel ao cair)
##   giro       pião com a arma esticada, andando atrás de você
##   chuva_seq  círculos que caem um depois do outro num padrão (linha, cruz,
##              espiral, anel em volta de você, grade, aleatório)
##
## Projéteis ganham "forma" (lamina, serra, agulha, lanca, cristal, gigante,
## onda, runa, cranio, cometa, moeda, lingote) e comportamento ("quica",
## "volta", "espera", "acelera", "padrao": anel/espiral).
## Golpes de corpo deixam um corte visível ("forma_corte": arco, x, garra).
## "queda" muda o que cai nos círculos (rocha, raio, espinho, pilar, lanca_gelo)
## e "poca" deixa o chão queimando/congelado por alguns segundos.
##
## Tudo que é visual passa por fx(): roda aqui e é repetido nos colegas do co-op.

const TIPOS := ["raio", "fissura", "cone", "anel", "minas", "vortice", "salto", "giro", "chuva_seq"]
## Contam como golpe de perto (no máximo dois inimigos assim ao mesmo tempo).
const PERTO := ["salto", "giro", "cone", "vortice"]

var ia: Node
var m: Node
var efeitos: Array[Dictionary] = []
var _minas: Dictionary = {}
var _prox_id := 1


func _init(dono_ia: Node, mundo: Node) -> void:
	ia = dono_ia
	m = mundo


func cuida(tipo: String) -> bool:
	return tipo in TIPOS


func limpar() -> void:
	for ef in efeitos:
		_soltar_no(ef)
	efeitos.clear()
	_minas.clear()


# --- Escolha e preparo --------------------------------------------------------------------

func pode(e: Dictionary, at: Dictionary, dist: float) -> bool:
	match at["tipo"]:
		"raio": return dist <= at.get("alcance", 8.0) and ia._ve_jogador(e)
		"fissura": return dist <= at.get("alcance", 7.0) and dist >= 1.2
		"cone": return dist <= at.get("alcance", 3.5)
		"anel": return dist <= at.get("raio", 4.0) * 0.85
		"minas": return dist <= 8.5
		"vortice": return dist <= at.get("raio", 4.0)
		"salto": return dist >= at.get("dist_min", 2.0) and dist <= at.get("alcance", 6.0)
		"giro": return dist <= 2.8
		"chuva_seq": return dist <= 9.0
	return false


func anim(at: Dictionary) -> int:
	return RigVoxel.Estado.ATACAR if at["tipo"] in ["salto", "giro", "cone"] else RigVoxel.Estado.MAGIA


func _frente(rig: Node3D) -> Vector3:
	return Vector3(sin(rig.rotation.y), 0, cos(rig.rotation.y))


func _dirs(base: Vector3, at: Dictionary, chave_n := "n") -> Array:
	var n: int = at.get(chave_n, 1)
	var espalha: float = at.get("espalha", 0.4)
	if at.get("estrela", false):
		espalha = TAU / maxf(1.0, n)
	var lista: Array = []
	for i in n:
		var ang := (i - (n - 1) * 0.5) * espalha if not at.get("estrela", false) else i * espalha
		lista.append(base.rotated(Vector3.UP, ang))
	return lista


## Começo do aviso: marcas no chão.
func comecar(e: Dictionary, at: Dictionary) -> void:
	var rig: Node3D = e["rig"]
	var para: Vector3 = ia._pos_alvo() - rig.position
	para.y = 0.0
	var dir := para.normalized() if para.length() > 0.05 else _frente(rig)
	e["dir"] = dir
	var t: float = e["t_fase"]
	var pos := Vector3(rig.position.x, 0, rig.position.z)
	var marcas: Array = []
	match at["tipo"]:
		"raio":
			for d: Vector3 in _dirs(dir, at):
				marcas.append(ia._marca_linha(pos, d, _comprimento(pos, d, at.get("alcance", 8.0)), t, at.get("perigo", false)))
		"fissura":
			for d: Vector3 in _dirs(dir, at, "ramos"):
				marcas.append(ia._marca_linha(pos, d, at.get("alcance", 7.0), t, at.get("perigo", false)))
		"cone":
			fx("marca_cone", {"pos": pos, "dir": dir, "ang": at.get("angulo", 0.5), "alc": at.get("alcance", 3.5), "t": t, "perigo": at.get("perigo", false)})
		"anel", "giro", "vortice":
			marcas.append(ia._marca_chao(pos, at.get("raio", 3.0) if at["tipo"] != "giro" else at.get("raio", 1.6), t, true))
		"salto":
			var alvo: Vector3 = ia._pos_alvo()
			e["alvo_salto"] = Vector3(alvo.x, 0, alvo.z)
			marcas.append(ia._marca_chao(e["alvo_salto"], at.get("raio", 2.0), t, true))
	e["marcas"] = marcas


## Durante o aviso: vira para o alvo e as marcas acompanham.
func aviso(e: Dictionary, at: Dictionary, delta: float) -> void:
	var rig: Node3D = e["rig"]
	var para: Vector3 = ia._pos_alvo() - rig.position
	para.y = 0.0
	var trava: bool = e["t_fase"] < 0.3
	if para.length() > 0.05 and not trava:
		ia._virar(e, para.normalized(), e["perfil"].get("giro", 4.0) * 0.7, delta)
		e["dir"] = _frente(rig)
	var marcas: Array = e.get("marcas", [])
	var pos := Vector3(rig.position.x, 0.06, rig.position.z)
	match at["tipo"]:
		"raio", "fissura":
			var dirs := _dirs(e["dir"], at, "n" if at["tipo"] == "raio" else "ramos")
			for i in mini(marcas.size(), dirs.size()):
				var mk := marcas[i] as Node3D
				if is_instance_valid(mk):
					mk.position = pos
					var d: Vector3 = dirs[i]
					mk.rotation.y = atan2(d.x, d.z)
		"anel", "giro", "vortice":
			if not marcas.is_empty() and is_instance_valid(marcas[0]):
				(marcas[0] as Node3D).position = pos
		"salto":
			if e["t_fase"] > e["aviso_total"] * 0.4:
				var alvo: Vector3 = ia._pos_alvo()
				var lim: float = at.get("alcance", 6.0)
				var off := Vector3(alvo.x - rig.position.x, 0, alvo.z - rig.position.z)
				if off.length() > lim:
					off = off.normalized() * lim
				e["alvo_salto"] = Vector3(rig.position.x, 0, rig.position.z) + off
				if not marcas.is_empty() and is_instance_valid(marcas[0]):
					(marcas[0] as Node3D).position = Vector3(e["alvo_salto"].x, 0.06, e["alvo_salto"].z)


## Solta o golpe: cria o efeito que vive alguns instantes.
func impacto(e: Dictionary, at: Dictionary) -> void:
	var rig: Node3D = e["rig"]
	var pos := Vector3(rig.position.x, 0, rig.position.z)
	var dir: Vector3 = e.get("dir", _frente(rig))
	var ef := {"tipo": at["tipo"], "e": e, "at": at, "t": 0.0, "acertados": {}}
	match at["tipo"]:
		"raio":
			var dirs := _dirs(dir, at)
			ef["origem"] = pos
			ef["dirs"] = dirs
			ef["dur"] = at.get("dur", 0.35)
			var id := _novo_id()
			ef["id"] = id
			var comps: Array = []
			for d: Vector3 in dirs:
				comps.append(_comprimento(pos, d, at.get("alcance", 8.0)))
			ef["comps"] = comps
			fx("raio", {"id": id, "pos": pos, "dirs": dirs, "comps": comps, "larg": at.get("largura", 0.45), "dur": ef["dur"], "varre": at.get("varre", 0.0), "el": at.get("elemento", "")})
			var el_som: String = at.get("elemento", "")
			Som.tocar("el_" + el_som if el_som in ["fogo", "gelo", "abismo", "meteoro"] else "teleporte", pos, -2.0, 1.4)
		"fissura":
			ef["pontos"] = []
			for d: Vector3 in _dirs(dir, at, "ramos"):
				ef["pontos"].append({"p": pos + d * 0.9, "d": d, "vivo": true})
			ef["passo_t"] = 0.0
			ef["i"] = 0
		"cone":
			ef["dir"] = dir
			ef["dur"] = at.get("dur", 1.0)
			ef["tick"] = 0.0
			ef["id"] = _novo_id()
			fx("cone", {"id": ef["id"], "pos": pos, "dir": dir, "ang": at.get("angulo", 0.5), "alc": at.get("alcance", 3.5), "dur": ef["dur"], "el": at.get("elemento", "")})
		"anel":
			ef["centro"] = pos
			ef["aneis"] = []
			for i in at.get("n", 1):
				ef["aneis"].append({"r": 0.4, "ini": i * at.get("intervalo", 0.5), "acertados": {}})
				fx("anel", {"pos": pos, "atraso": i * at.get("intervalo", 0.5), "raio": at.get("raio", 4.0), "vel": at.get("vel", 6.0), "esp": at.get("espessura", 0.7), "el": at.get("elemento", "")})
			ia._onda(pos, {"raio": 1.0, "dano": at["dano"], "elemento": at.get("elemento", "")})
		"minas":
			var alvo: Vector3 = ia._pos_alvo()
			for i in at.get("n", 1):
				var off := Vector3.ZERO if i == 0 and at.get("n", 1) == 1 else Vector3(randf_range(-2.4, 2.4), 0, randf_range(-2.4, 2.4))
				var p := Vector3(alvo.x, 0, alvo.z) + off
				if not m.sala.pode_andar(p, 0.3, true):
					p = Vector3(alvo.x, 0, alvo.z)
				var id := _novo_id()
				var mina := {"tipo": "mina", "e": e, "at": at, "t": 0.0, "pos": p, "id": id, "acertados": {}, "de": pos}
				efeitos.append(mina)
				fx("mina", {"id": id, "de": pos + Vector3(0, 1.0, 0), "pos": p, "raio": at.get("raio", 1.2), "pavio": at.get("pavio", 5.0), "el": at.get("elemento", "")})
			return
		"vortice":
			ef["centro"] = pos
			ef["dur"] = at.get("dur", 2.0)
			fx("vortice", {"pos": pos, "raio": at.get("raio", 4.0), "dur": ef["dur"], "el": at.get("elemento", "")})
			e["travado"] = ef["dur"]
		"salto":
			ef["de"] = rig.position
			ef["ate"] = e.get("alvo_salto", ia._pos_alvo())
			ef["dur"] = at.get("dur", 0.6)
			e["travado"] = ef["dur"] + 0.2
			m._poeira(pos, 1.0)
			Som.tocar("golpe_pesado", pos, -2.0, 0.7)
			if at.get("enterra", false):
				fx("poeira", {"pos": pos})
		"giro":
			ef["dur"] = at.get("dur", 1.3)
			ef["tick"] = 0.0
			e["travado"] = ef["dur"]
			_laminas_giro(rig, at, ef["dur"])
		"chuva_seq":
			var alvos := _padrao_alvos(e, at)
			ef["alvos"] = []
			for i in alvos.size():
				var tempo: float = at.get("aviso_queda", 0.7) + i * at.get("intervalo", 0.12)
				ef["alvos"].append({"pos": alvos[i], "t": tempo, "feito": false})
				ia._marca_chao(alvos[i], at.get("raio", 1.0), tempo, true)
				if at.get("queda", "rocha") in ["rocha", "lanca_gelo"]:
					fx("queda", {"pos": alvos[i], "t": tempo, "queda": at.get("queda", "rocha"), "el": at.get("elemento", "meteoro"), "tam": at.get("tam_queda", 1.0)})
	efeitos.append(ef)


# --- Efeitos em andamento -----------------------------------------------------------------

func processar(delta: float) -> void:
	for ef in efeitos.duplicate():
		ef["t"] += delta
		var fim := false
		match ef["tipo"]:
			"raio": fim = _proc_raio(ef, delta)
			"fissura": fim = _proc_fissura(ef, delta)
			"cone": fim = _proc_cone(ef, delta)
			"anel": fim = _proc_anel(ef, delta)
			"mina": fim = _proc_mina(ef, delta)
			"vortice": fim = _proc_vortice(ef, delta)
			"salto": fim = _proc_salto(ef, delta)
			"giro": fim = _proc_giro(ef, delta)
			"chuva_seq": fim = _proc_chuva(ef)
			"poca": fim = _proc_poca(ef, delta)
		if fim:
			_soltar_no(ef)
			efeitos.erase(ef)


func _soltar_no(ef: Dictionary) -> void:
	if ef["tipo"] == "salto":
		var e: Dictionary = ef["e"]
		var rig: Node3D = e.get("rig")
		if is_instance_valid(rig):
			rig.position.y = 0.0
			rig.visible = true


func _vivo(e: Dictionary) -> bool:
	return m.sala != null and m.sala.inimigos.has(e) and is_instance_valid(e.get("rig"))


func _alvos() -> Array:
	var lista: Array = []
	if m.coop:
		for a in m.coop.alvos():
			if not a["morto"]:
				lista.append({"id": a["id"], "pos": (a["no"] as Node3D).position})
	elif not m._morto:
		lista.append({"id": 0, "pos": m.jogador.position})
	return lista


## Fere um explorador com o golpe `at` do inimigo `e`. Devolve o resultado.
func _ferir(e: Dictionary, at: Dictionary, id: int, origem: Vector3) -> String:
	var g := {
		"dano": maxi(1, ceili(at["dano"] * float(e.get("mult_dano", 1.0)))),
		"perigo": at.get("perigo", false),
		"origem": origem,
		"dono": e,
		"tipo": "area",
		"elemento": at.get("elemento", ""),
		"lento": at.get("lento", 0.0),
		"efeitos": at.get("efeitos", {}),
	}
	var r: String = ia._golpe_id(id, g)
	if r == "aparado" and _vivo(e):
		ia.foi_aparado(e, g["dano"])
	return r


## Acerta quem estiver dentro do círculo (uma vez por efeito, guardado em `acertados`).
func _ferir_area(ef: Dictionary, centro: Vector3, raio: float, acertados: Dictionary) -> void:
	for a in _alvos():
		if acertados.has(a["id"]):
			continue
		var p: Vector3 = a["pos"]
		if Vector2(p.x - centro.x, p.z - centro.z).length() <= raio:
			if _ferir(ef["e"], ef["at"], a["id"], centro) != "esquivou":
				acertados[a["id"]] = true


func _proc_raio(ef: Dictionary, _delta: float) -> bool:
	var at: Dictionary = ef["at"]
	var dur: float = ef["dur"]
	var giro: float = at.get("varre", 0.0) * minf(1.0, ef["t"] / dur)
	var o: Vector3 = ef["origem"]
	var larg: float = at.get("largura", 0.45)
	for i in ef["dirs"].size():
		var d: Vector3 = (ef["dirs"][i] as Vector3).rotated(Vector3.UP, giro)
		var comp: float = ef["comps"][i]
		for a in _alvos():
			if ef["acertados"].has(a["id"]):
				continue
			var p: Vector3 = a["pos"]
			var rel := Vector3(p.x - o.x, 0, p.z - o.z)
			var ao_longo := clampf(rel.dot(d), 0.0, comp)
			if (rel - d * ao_longo).length() <= larg * 0.5 + 0.35:
				if _ferir(ef["e"], at, a["id"], o) != "esquivou":
					ef["acertados"][a["id"]] = true
	return ef["t"] >= dur


func _proc_fissura(ef: Dictionary, delta: float) -> bool:
	var at: Dictionary = ef["at"]
	ef["passo_t"] -= delta
	if ef["passo_t"] > 0.0:
		return false
	ef["passo_t"] = at.get("intervalo", 0.08)
	var passo: float = at.get("passo", 0.9)
	var n_max: int = int(at.get("alcance", 7.0) / passo)
	var algum := false
	for pt: Dictionary in ef["pontos"]:
		if not pt["vivo"]:
			continue
		var p: Vector3 = pt["p"]
		if not m.sala.pode_andar(p, 0.2, true) or ef["i"] >= n_max:
			pt["vivo"] = false
			continue
		algum = true
		_ferir_area(ef, p, at.get("raio", 0.7), ef["acertados"])
		fx("erupcao", {"pos": p, "raio": at.get("raio", 0.7), "el": at.get("elemento", ""), "queda": at.get("queda", "espinho")})
		if at.has("poca") and ef["i"] % 2 == 0:
			poca(ef["e"], at, p, at.get("raio", 0.7) * 1.2)
		var d: Vector3 = pt["d"]
		if at.get("segue", false):
			var para: Vector3 = ia._pos_alvo() - p
			para.y = 0.0
			if para.length() > 0.3:
				var ang := d.signed_angle_to(para.normalized(), Vector3.UP)
				d = d.rotated(Vector3.UP, clampf(ang, -0.35, 0.35))
				pt["d"] = d
		pt["p"] = p + d * passo
	if ef["i"] % 3 == 0 and algum:
		Som.tocar("impacto", ef["pontos"][0]["p"], -6.0, 1.2)
	ef["i"] += 1
	return not algum


func _proc_cone(ef: Dictionary, delta: float) -> bool:
	var at: Dictionary = ef["at"]
	var e: Dictionary = ef["e"]
	if not _vivo(e):
		return true
	var rig: Node3D = e["rig"]
	var gira: float = at.get("gira", 0.0)
	if gira > 0.0:
		var para: Vector3 = ia._pos_alvo() - rig.position
		para.y = 0.0
		if para.length() > 0.1:
			var ang: float = (ef["dir"] as Vector3).signed_angle_to(para.normalized(), Vector3.UP)
			ef["dir"] = (ef["dir"] as Vector3).rotated(Vector3.UP, clampf(ang, -gira * delta, gira * delta))
			rig.rotation.y = atan2(ef["dir"].x, ef["dir"].z)
			fx("cone_dir", {"id": ef["id"], "dir": ef["dir"]})
	ef["tick"] -= delta
	if ef["tick"] <= 0.0:
		ef["tick"] = at.get("tick", 0.3)
		var o := Vector3(rig.position.x, 0, rig.position.z)
		var d: Vector3 = ef["dir"]
		var cosang := cos(at.get("angulo", 0.5))
		for a in _alvos():
			var p: Vector3 = a["pos"]
			var rel := Vector3(p.x - o.x, 0, p.z - o.z)
			if rel.length() <= at.get("alcance", 3.5) and (rel.length() < 0.5 or rel.normalized().dot(d) >= cosang):
				_ferir(e, at, a["id"], o)
	return ef["t"] >= ef["dur"]


func _proc_anel(ef: Dictionary, delta: float) -> bool:
	var at: Dictionary = ef["at"]
	var vel: float = at.get("vel", 6.0)
	var rmax: float = at.get("raio", 4.0)
	var esp: float = at.get("espessura", 0.7)
	var c: Vector3 = ef["centro"]
	var vivos := false
	for an: Dictionary in ef["aneis"]:
		if ef["t"] < an["ini"]:
			vivos = true
			continue
		if an["r"] >= rmax:
			continue
		vivos = true
		an["r"] += vel * delta
		for a in _alvos():
			if an["acertados"].has(a["id"]):
				continue
			var p: Vector3 = a["pos"]
			var d := Vector2(p.x - c.x, p.z - c.z).length()
			if absf(d - an["r"]) <= esp * 0.5 + 0.3:
				if _ferir(ef["e"], at, a["id"], c) != "esquivou":
					an["acertados"][a["id"]] = true
	return not vivos


func _proc_mina(ef: Dictionary, _delta: float) -> bool:
	var at: Dictionary = ef["at"]
	var armada: bool = ef["t"] > 0.8
	var estoura: bool = ef["t"] >= at.get("pavio", 5.0)
	if armada and not estoura:
		for a in _alvos():
			var p: Vector3 = a["pos"]
			if Vector2(p.x - ef["pos"].x, p.z - ef["pos"].z).length() < at.get("raio", 1.2) * 0.75:
				estoura = true
	if estoura:
		var r: float = at.get("raio", 1.2)
		ef["t"] = 99.0
		get_tree().create_timer(0.25, false).timeout.connect(func():
			_ferir_area(ef, ef["pos"], r, ef["acertados"])
			ia._onda(ef["pos"], {"raio": r, "dano": at["dano"], "elemento": at.get("elemento", "")})
			fx("mina_fim", {"id": ef["id"]})
			if at.has("poca"):
				poca(ef["e"], at, ef["pos"], r))
		fx("mina_pisca", {"id": ef["id"]})
		return true
	return false


func _proc_vortice(ef: Dictionary, delta: float) -> bool:
	var at: Dictionary = ef["at"]
	var c: Vector3 = ef["centro"]
	var raio: float = at.get("raio", 4.0)
	# puxa só o explorador local (os outros puxam no próprio jogo)
	if not m._morto and m._rolando <= 0.0:
		var rel: Vector3 = c - m.jogador.position
		rel.y = 0.0
		if rel.length() < raio * 1.5 and rel.length() > 0.3:
			m._andar(rel.normalized() * at.get("forca", 2.5) * delta)
	if ef["t"] >= ef["dur"]:
		var r: float = at.get("raio_explosao", raio * 0.45)
		_ferir_area(ef, c, r, ef["acertados"])
		ia._onda(c, {"raio": r, "dano": at["dano"], "elemento": at.get("elemento", "")})
		return true
	return false


func _proc_salto(ef: Dictionary, _delta: float) -> bool:
	var at: Dictionary = ef["at"]
	var e: Dictionary = ef["e"]
	if not _vivo(e):
		return true
	var rig: Node3D = e["rig"]
	var k := clampf(ef["t"] / ef["dur"], 0.0, 1.0)
	var de: Vector3 = ef["de"]
	var ate: Vector3 = ef["ate"]
	var p := de.lerp(ate, k)
	if m.sala.pode_andar(Vector3(p.x, 0, p.z), 0.38, true):
		rig.position.x = p.x
		rig.position.z = p.z
	var alto: float = at.get("altura", 2.4)
	if at.get("enterra", false):
		rig.visible = k < 0.1 or k > 0.85
		rig.position.y = -0.6 * sin(k * PI)
		if randf() < 0.5:
			m._poeira(Vector3(rig.position.x, 0, rig.position.z), 0.4)
	else:
		rig.position.y = sin(k * PI) * alto
	if k >= 1.0:
		rig.position.y = 0.0
		rig.visible = true
		var c := Vector3(rig.position.x, 0, rig.position.z)
		_ferir_area(ef, c, at.get("raio", 2.0), ef["acertados"])
		ia._onda(c, {"raio": at.get("raio", 2.0), "dano": at["dano"] + 1, "elemento": at.get("elemento", "")})
		fx("erupcao_anel", {"pos": c, "raio": at.get("raio", 2.0), "el": at.get("elemento", "")})
		if at.get("onda_pouso", false):
			var onda := {"tipo": "anel", "e": e, "t": 0.0, "acertados": {}, "centro": c,
				"at": {"tipo": "anel", "dano": maxi(1, int(at["dano"]) - 2), "raio": at.get("raio", 2.0) * 2.6, "vel": 7.0, "espessura": 0.6, "elemento": at.get("elemento", ""), "perigo": true},
				"aneis": [{"r": at.get("raio", 2.0), "ini": 0.0, "acertados": ef["acertados"].duplicate()}]}
			efeitos.append(onda)
			fx("anel", {"pos": c, "atraso": 0.0, "raio": onda["at"]["raio"], "vel": 7.0, "esp": 0.6, "el": at.get("elemento", ""), "r0": at.get("raio", 2.0)})
		if at.has("poca"):
			poca(e, at, c, at.get("raio", 2.0))
		return true
	return false


func _proc_giro(ef: Dictionary, delta: float) -> bool:
	var at: Dictionary = ef["at"]
	var e: Dictionary = ef["e"]
	if not _vivo(e):
		return true
	var rig: Node3D = e["rig"]
	rig.rotation.y += 14.0 * delta
	var para: Vector3 = ia._pos_alvo() - rig.position
	para.y = 0.0
	if para.length() > 0.6:
		var nova: Vector3 = rig.position + para.normalized() * at.get("vel_mov", 1.6) * delta
		if m.sala.pode_andar(Vector3(nova.x, 0, nova.z), 0.38, false):
			rig.position = nova
	ef["tick"] -= delta
	if ef["tick"] <= 0.0:
		ef["tick"] = at.get("tick", 0.35)
		var c := Vector3(rig.position.x, 0, rig.position.z)
		var acert := {}
		_ferir_area(ef, c, at.get("raio", 1.6), acert)
		Som.tocar("golpe", c, -6.0, 1.3)
	return ef["t"] >= ef["dur"]


func _proc_chuva(ef: Dictionary) -> bool:
	var at: Dictionary = ef["at"]
	var restam := false
	for al: Dictionary in ef["alvos"]:
		if al["feito"]:
			continue
		if ef["t"] < al["t"]:
			restam = true
			continue
		al["feito"] = true
		var p: Vector3 = al["pos"]
		var r: float = at.get("raio", 1.0)
		var acert := {}
		_ferir_area(ef, p, r, acert)
		ia._onda(p, {"raio": r, "dano": at["dano"], "elemento": at.get("elemento", "")})
		queda_impacto(p, at)
		if at.has("poca"):
			poca(ef["e"], at, p, r)
	return not restam


## Poça que fere quem pisa (fogo, gelo, esporos...).
func poca(e: Dictionary, at: Dictionary, pos: Vector3, raio: float) -> void:
	var dur: float = at.get("poca", 3.0)
	var sub := {"dano": maxi(1, int(at.get("dano", 2)) / 2), "elemento": at.get("elemento", "fogo"), "lento": at.get("lento", 0.0), "perigo": false, "efeitos": {}}
	efeitos.append({"tipo": "poca", "e": e, "at": sub, "t": 0.0, "pos": pos, "raio": raio, "dur": dur, "tick": 0.4, "acertados": {}})
	fx("poca", {"pos": pos, "raio": raio, "dur": dur, "el": sub["elemento"]})


func _proc_poca(ef: Dictionary, delta: float) -> bool:
	ef["tick"] -= delta
	if ef["tick"] <= 0.0:
		ef["tick"] = 0.7
		_ferir_area(ef, ef["pos"], ef["raio"], {})
	return ef["t"] >= ef["dur"]


# --- Padrões ---------------------------------------------------------------------------

func _padrao_alvos(e: Dictionary, at: Dictionary) -> Array:
	var rig: Node3D = e["rig"]
	var alvo: Vector3 = ia._pos_alvo()
	alvo.y = 0.0
	var de := Vector3(rig.position.x, 0, rig.position.z)
	var n: int = at.get("n", 6)
	var lista: Array = []
	match at.get("padrao", "aleatorio"):
		"linha":
			var d := (alvo - de).normalized()
			for i in n:
				lista.append(de + d * (1.4 + i * 1.3))
		"cruz":
			lista.append(alvo)
			var braco := (n - 1) / 4
			for k in range(1, braco + 1):
				for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
					lista.append(alvo + d * 1.5 * k)
		"espiral":
			for i in n:
				var ang := i * 0.75
				lista.append(alvo + Vector3(cos(ang), 0, sin(ang)) * (0.4 + i * 0.32))
		"anel_alvo":
			for i in n:
				var ang := i * TAU / n
				lista.append(alvo + Vector3(cos(ang), 0, sin(ang)) * at.get("raio_anel", 2.4))
		"grade":
			var lado := int(ceil(sqrt(n)))
			for i in lado:
				for j in lado:
					if (i + j) % 2 == 0:
						lista.append(alvo + Vector3((i - (lado - 1) * 0.5) * 1.8, 0, (j - (lado - 1) * 0.5) * 1.8))
		_:
			lista.append(alvo)
			for i in n - 1:
				lista.append(alvo + Vector3(randf_range(-3.0, 3.0), 0, randf_range(-3.0, 3.0)))
	var ok: Array = []
	for p: Vector3 in lista:
		if m.sala.pode_andar(p, 0.2, true):
			ok.append(p)
	return ok


## Onde o feixe bate na parede.
func _comprimento(o: Vector3, d: Vector3, maximo: float) -> float:
	var t := 0.6
	while t < maximo:
		if not m.sala.pode_andar(o + d * t, 0.05, true):
			return t
		t += 0.3
	return maximo


func _novo_id() -> int:
	_prox_id += 1
	return _prox_id


# --- Projéteis ----------------------------------------------------------------------------

## Direções dos tiros de um disparo (padrões anel/espiral); vazio = padrão normal.
func desvios(e: Dictionary, at: Dictionary) -> Array:
	match at.get("padrao", ""):
		"anel":
			var n: int = at.get("n", 8)
			var lista: Array = []
			for i in n:
				lista.append(i * TAU / n)
			return lista
		"espiral":
			var k: int = int(at.get("n", 1)) - int(e.get("golpes", 1))
			var por: int = at.get("por_vez", 1)
			var lista: Array = []
			for j in por:
				lista.append(k * float(at.get("giro_seq", 0.4)) + j * TAU / por)
			return lista
	return []


## Campos extras do projétil (comportamento da forma).
func extras_projetil(p: Dictionary, at: Dictionary, desvio: float) -> void:
	p["forma"] = at.get("forma", "bola")
	p["quica"] = at.get("quica", 0)
	p["volta"] = at.get("volta", 0.0)
	p["acelera"] = at.get("acelera", 0.0)
	p["espera"] = at.get("espera", 0.0)
	p["ang"] = desvio
	p["vel_base"] = at.get("vel", 6.0)
	match p["forma"]:
		"serra", "moeda": p["gira"] = 18.0
		"cristal", "runa": p["gira"] = 6.0
		"lamina", "agulha", "lanca", "cometa", "cranio", "onda", "lingote": p["orienta"] = true
		"gigante": p["rola"] = true
	if p["forma"] == "onda":
		p["raio"] = 0.45 * float(at.get("tamanho", 1.0))
	if p["volta"] > 0.0:
		p["vida"] = maxf(p["vida"], p["volta"] * 2.0 + 1.5)


## Antes de mover: comportamentos. Devolve true se já posicionou o projétil.
func atualizar_projetil(p: Dictionary, delta: float) -> bool:
	var no: Node3D = p["no"]
	if p.get("espera", 0.0) > 0.0:
		p["espera"] -= delta
		p["ang"] = float(p["ang"]) + 3.0 * delta
		var dono: Dictionary = p["dono"]
		var c: Vector3 = no.global_position
		if _vivo(dono):
			c = (dono["rig"] as Node3D).position + Vector3(0, 1.3, 0)
			no.global_position = c + Vector3(cos(p["ang"]), 0, sin(p["ang"])) * 1.2
		if p["espera"] <= 0.0:
			var para: Vector3 = ia._pos_alvo() + Vector3(0, 0.8, 0) - no.global_position
			para.y = 0.0
			p["vel"] = para.normalized() * float(p["vel_base"])
			_sync(p)
		_visual_proj(p, delta)
		return true
	if p.get("acelera", 0.0) > 0.0:
		p["vel"] = (p["vel"] as Vector3) * (1.0 + float(p["acelera"]) * delta)
	if p.get("volta", 0.0) > 0.0:
		p["volta"] -= delta
		if p["volta"] <= 0.0:
			p["volta"] = 0.0
			p["voltando"] = true
	if p.get("voltando", false):
		var dono: Dictionary = p["dono"]
		if _vivo(dono):
			var para: Vector3 = (dono["rig"] as Node3D).position + Vector3(0, 1.0, 0) - no.global_position
			para.y = 0.0
			if para.length() < 0.6:
				p["vida"] = 0.0
			else:
				var v: Vector3 = p["vel"]
				p["vel"] = v.slerp(para.normalized() * v.length(), minf(1.0, delta * 6.0))
	_visual_proj(p, delta)
	return false


## Bateu na parede: quica se puder. true = continua vivo.
func quicar(p: Dictionary, pos: Vector3) -> bool:
	if int(p.get("quica", 0)) <= 0:
		return false
	var no: Node3D = p["no"]
	var v: Vector3 = p["vel"]
	var antes: Vector3 = no.global_position - v * 0.02
	var nx := Vector3(pos.x, 0, antes.z)
	var nz := Vector3(antes.x, 0, pos.z)
	if not m.sala.pode_andar(nx, 0.05, true):
		v.x = -v.x
	if not m.sala.pode_andar(nz, 0.05, true):
		v.z = -v.z
	if v == p["vel"]:
		v = -v
	p["vel"] = v
	p["quica"] = int(p["quica"]) - 1
	no.global_position = antes
	m._poeira(Vector3(pos.x, 0, pos.z), 0.4)
	Som.tocar("bloqueio", pos, -8.0, 1.4)
	_sync(p)
	return true


func _sync(p: Dictionary) -> void:
	if p.has("rid") and m.coop and m.coop.host():
		m.coop.projetil_vel(p["rid"], (p["no"] as Node3D).global_position, p["vel"])


func _visual_proj(p: Dictionary, delta: float) -> void:
	var no: Node3D = p["no"]
	var v: Vector3 = p["vel"]
	var corpo := no.get_child(0) as Node3D
	if corpo == null:
		return
	if p.get("orienta", false) and v.length() > 0.1:
		no.rotation.y = atan2(v.x, v.z)
	if p.has("gira"):
		corpo.rotate_y(float(p["gira"]) * delta)
	if p.get("rola", false) and v.length() > 0.1:
		var eixo := Vector3(v.z, 0, -v.x).normalized()
		corpo.global_rotate(eixo, v.length() * delta / maxf(0.2, float(p["raio"])))


# --- Visuais (fx) ---------------------------------------------------------------------------

## Roda o visual aqui e, no anfitrião do co-op, nos colegas.
func fx(nome: String, d: Dictionary) -> void:
	fx_local(nome, d)
	if m.coop and m.coop.host():
		m.coop.enviar_fx_var(nome, d)


var _nos_fx: Dictionary = {}


func fx_local(nome: String, d: Dictionary) -> void:
	if m.sala == null:
		return
	match nome:
		"raio": _fx_raio(d)
		"marca_cone": _fx_marca_cone(d)
		"cone": _fx_cone(d)
		"cone_dir":
			var no: Node3D = _nos_fx.get(d["id"])
			if is_instance_valid(no):
				no.rotation.y = atan2(d["dir"].x, d["dir"].z)
		"anel": _fx_anel(d)
		"erupcao": _fx_erupcao(d["pos"], d["raio"], d["el"], d.get("queda", "espinho"))
		"erupcao_anel":
			var n := 10
			for i in n:
				var ang := i * TAU / n
				_fx_erupcao(d["pos"] + Vector3(cos(ang), 0, sin(ang)) * d["raio"] * 0.85, 0.45, d["el"], "espinho")
		"mina": _fx_mina(d)
		"mina_pisca":
			var no: Node3D = _nos_fx.get(d["id"])
			if is_instance_valid(no):
				var tw := no.create_tween()
				tw.tween_property(no, "scale", Vector3.ONE * 1.6, 0.25)
		"mina_fim":
			var no: Node3D = _nos_fx.get(d["id"])
			if is_instance_valid(no):
				no.queue_free()
			_nos_fx.erase(d["id"])
		"vortice": _fx_vortice(d)
		"poca": _fx_poca(d)
		"queda": _fx_queda(d)
		"impacto_queda": queda_visual(d["pos"], d["queda"], d["el"], d.get("raio", 1.0))
		"corte": _fx_corte(d)
		"poeira": m._poeira(d["pos"], 1.2)


func _cor(el: String) -> Color:
	return IAInimigos.COR_ELEM.get(el, IAInimigos.COR_ELEM[""])


func _mat(cor: Color, energia: float, alfa := 1.0, sem_luz := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(cor.r, cor.g, cor.b, alfa)
	mat.emission_enabled = true
	mat.emission = cor
	mat.emission_energy_multiplier = energia
	if alfa < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if sem_luz:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(cor.r * energia * 0.4, cor.g * energia * 0.4, cor.b * energia * 0.4, alfa)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _caixa(pai: Node3D, tam: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = tam
	b.material = mat
	mi.mesh = b
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pai.add_child(mi)
	return mi


func _luz(pai: Node3D, cor: Color, energia: float, alcance: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = cor
	l.light_energy = energia
	l.omni_range = alcance
	pai.add_child(l)
	return l


func _sumir_depois(no: Node, t: float) -> void:
	get_tree().create_timer(t, false).timeout.connect(func():
		if is_instance_valid(no):
			no.queue_free())


func _fx_raio(d: Dictionary) -> void:
	var cor := _cor(d["el"])
	var pos: Vector3 = d["pos"]
	var dur: float = d["dur"]
	var larg: float = d["larg"]
	for i in d["dirs"].size():
		var dir: Vector3 = d["dirs"][i]
		var comp: float = d["comps"][i]
		var no := Node3D.new()
		m.sala.add_child(no)
		no.position = Vector3(pos.x, 0.9, pos.z)
		no.rotation.y = atan2(dir.x, dir.z)
		_caixa(no, Vector3(larg, larg * 0.6, comp), Vector3(0, 0, comp * 0.5), _mat(cor, 6.0, 0.55, true))
		_caixa(no, Vector3(larg * 0.35, larg * 0.25, comp), Vector3(0, 0, comp * 0.5), _mat(Color.WHITE, 8.0, 1.0, true))
		for k in 3:
			_luz(no, cor, 3.0, 3.5).position = Vector3(0, 0, comp * (0.2 + 0.35 * k))
		# clarão onde o feixe bate
		var ponta := _caixa(no, Vector3.ONE * larg * 1.6, Vector3(0, 0, comp), _mat(cor, 8.0, 0.8, true))
		ponta.rotation = Vector3(0.7, 0.7, 0)
		no.scale = Vector3(0.2, 0.2, 1)
		var tw := no.create_tween()
		tw.tween_property(no, "scale", Vector3.ONE, 0.06)
		var varre: float = d.get("varre", 0.0)
		if varre != 0.0:
			tw.parallel().tween_property(no, "rotation:y", no.rotation.y + varre, dur)
		else:
			tw.tween_interval(maxf(0.0, dur - 0.06))
		tw.tween_property(no, "scale", Vector3(0, 0, 1), 0.12)
		tw.tween_callback(no.queue_free)
	m.tremer(0.25)


func _fx_marca_cone(d: Dictionary) -> void:
	var cor := IAInimigos.COR_PERIGO if d["perigo"] else IAInimigos.COR_AVISO
	var no := MeshInstance3D.new()
	var im := ImmediateMesh.new()
	var ang: float = d["ang"]
	var alc: float = d["alc"]
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, ia._mat_marca(cor, 0.3))
	var passos := 16
	for k in passos:
		var a0 := -ang + 2.0 * ang * k / passos
		var a1 := -ang + 2.0 * ang * (k + 1) / passos
		im.surface_add_vertex(Vector3.ZERO)
		im.surface_add_vertex(Vector3(sin(a0), 0, cos(a0)) * alc)
		im.surface_add_vertex(Vector3(sin(a1), 0, cos(a1)) * alc)
	im.surface_end()
	no.mesh = im
	m.sala.add_child(no)
	var pos: Vector3 = d["pos"]
	no.position = Vector3(pos.x, 0.07, pos.z)
	no.rotation.y = atan2(d["dir"].x, d["dir"].z)
	no.scale = Vector3(0.1, 1, 0.1)
	var tw := no.create_tween()
	tw.tween_property(no, "scale", Vector3.ONE, maxf(0.05, d["t"]))
	tw.tween_callback(no.queue_free)


func _fx_cone(d: Dictionary) -> void:
	var cor := _cor(d["el"])
	var no := Node3D.new()
	m.sala.add_child(no)
	var pos: Vector3 = d["pos"]
	no.position = Vector3(pos.x, 0.8, pos.z)
	no.rotation.y = atan2(d["dir"].x, d["dir"].z)
	_nos_fx[d["id"]] = no
	var alc: float = d["alc"]
	var p := CPUParticles3D.new()
	var cubo := BoxMesh.new()
	cubo.size = Vector3.ONE * 0.18
	cubo.material = _mat(cor, 5.0)
	p.mesh = cubo
	p.amount = 90
	p.lifetime = 0.5
	p.direction = Vector3(0, 0, 1)
	p.spread = rad_to_deg(d["ang"])
	p.flatness = 0.85
	p.initial_velocity_min = alc / 0.55
	p.initial_velocity_max = alc / 0.4
	p.gravity = Vector3.ZERO
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.8
	p.local_coords = true
	no.add_child(p)
	_luz(no, cor, 3.0, alc).position = Vector3(0, 0, alc * 0.5)
	_sumir_depois(no, d["dur"] + 0.1)
	var tw := p.create_tween()
	tw.tween_interval(maxf(0.0, d["dur"] - 0.5))
	tw.tween_callback(func(): p.emitting = false)


func _fx_anel(d: Dictionary) -> void:
	var cor := _cor(d["el"])
	var no := Node3D.new()
	m.sala.add_child(no)
	var pos: Vector3 = d["pos"]
	no.position = Vector3(pos.x, 0.05, pos.z)
	var esp: float = d["esp"]
	var parede := MeshInstance3D.new()
	var cil := CylinderMesh.new()
	cil.top_radius = 1.0
	cil.bottom_radius = 1.0
	cil.height = 0.7
	cil.cap_top = false
	cil.cap_bottom = false
	cil.radial_segments = 48
	cil.material = _mat(cor, 4.0, 0.55, true)
	parede.mesh = cil
	parede.position.y = 0.35
	no.add_child(parede)
	var chao := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 1.0 - esp * 0.25
	tor.outer_radius = 1.0
	tor.rings = 48
	tor.material = _mat(Color.WHITE.lerp(cor, 0.4), 6.0, 0.9, true)
	chao.mesh = tor
	chao.scale = Vector3(1, 0.05, 1)
	no.add_child(chao)
	var r0: float = d.get("r0", 0.4)
	var raio: float = d["raio"]
	no.scale = Vector3(r0, 1, r0)
	no.visible = false
	var tw := no.create_tween()
	tw.tween_interval(d["atraso"])
	tw.tween_callback(func():
		no.visible = true
		m.tremer(0.3))
	tw.tween_property(no, "scale", Vector3(raio, 1, raio), (raio - r0) / maxf(0.5, d["vel"]))
	tw.parallel().tween_property(parede, "scale", Vector3(1, 0.2, 1), (raio - r0) / maxf(0.5, d["vel"]))
	tw.tween_callback(no.queue_free)


## Espinhos/pilar/cristais saindo do chão (cor pelo elemento).
func _fx_erupcao(pos: Vector3, raio: float, el: String, queda: String) -> void:
	var cor := _cor(el)
	var no := Node3D.new()
	m.sala.add_child(no)
	no.position = Vector3(pos.x, 0, pos.z)
	var pedra := _mat(cor.darkened(0.55), 1.2)
	var brilho := _mat(cor, 4.0)
	if queda == "pilar" or el in ["fogo", "agua"]:
		var col := _caixa(no, Vector3(raio * 0.9, 2.4, raio * 0.9), Vector3(0, 1.2, 0), _mat(cor, 5.0, 0.7, true))
		col.scale = Vector3(1, 0.05, 1)
		var tw := col.create_tween()
		tw.tween_property(col, "scale", Vector3.ONE, 0.08)
		tw.tween_property(col, "scale", Vector3(0.2, 1.2, 0.2), 0.35)
	else:
		for k in 4:
			var ang := k * TAU / 4 + randf() * 0.6
			var off := Vector3(cos(ang), 0, sin(ang)) * raio * 0.35
			var alt := randf_range(0.7, 1.3) * (0.8 + raio)
			var esp := _caixa(no, Vector3(0.22, alt, 0.22), off + Vector3(0, alt * 0.5, 0), pedra if k % 2 else brilho)
			esp.rotation = Vector3(randf_range(-0.35, 0.35), randf() * PI, randf_range(-0.35, 0.35))
			esp.scale = Vector3(1, 0.05, 1)
			var tw := esp.create_tween()
			tw.tween_property(esp, "scale", Vector3.ONE, 0.07)
	_luz(no, cor, 2.0, 2.0).position.y = 0.6
	if el in Bolsa.ELEMENTOS:
		m._explosao(pos + Vector3(0, 0.3, 0), [el], 0.35)
	m._poeira(pos, 0.4)
	var tw2 := no.create_tween()
	tw2.tween_interval(0.55)
	tw2.tween_property(no, "position:y", -1.6, 0.35)
	tw2.tween_callback(no.queue_free)


func _fx_mina(d: Dictionary) -> void:
	var cor := _cor(d["el"])
	var no := Node3D.new()
	m.sala.add_child(no)
	_nos_fx[d["id"]] = no
	var corpo := MeshInstance3D.new()
	var esf := SphereMesh.new()
	esf.radius = 0.22
	esf.height = 0.44
	esf.material = _mat(cor, 3.0)
	corpo.mesh = esf
	no.add_child(corpo)
	for k in 6:
		var dir := Vector3(cos(k * TAU / 6), 0.3 * (k % 2), sin(k * TAU / 6))
		var esp := _caixa(no, Vector3(0.07, 0.07, 0.25), dir * 0.22, _mat(cor.darkened(0.4), 1.0))
		esp.look_at_from_position(dir * 0.22, dir * 2.0)
	var luz := _luz(no, cor, 1.5, 2.2)
	# anel do alcance no chão
	var anel := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = d["raio"] - 0.05
	tor.outer_radius = d["raio"]
	tor.rings = 32
	tor.material = ia._mat_marca(cor, 0.5)
	anel.mesh = tor
	anel.scale = Vector3(1, 0.05, 1)
	anel.position.y = -0.24
	no.add_child(anel)
	var de: Vector3 = d["de"]
	var ate: Vector3 = d["pos"] + Vector3(0, 0.3, 0)
	no.position = de
	var tw := no.create_tween()
	tw.tween_method(func(k: float):
		if is_instance_valid(no):
			no.position = de.lerp(ate, k) + Vector3(0, sin(k * PI) * 2.0, 0), 0.0, 1.0, 0.6)
	var pisca := luz.create_tween().set_loops()
	pisca.tween_property(luz, "light_energy", 4.0, 0.25)
	pisca.tween_property(luz, "light_energy", 0.6, 0.25)
	_sumir_depois(no, d["pavio"] + 0.5)


func _fx_vortice(d: Dictionary) -> void:
	var cor := _cor(d["el"])
	var no := Node3D.new()
	m.sala.add_child(no)
	var pos: Vector3 = d["pos"]
	no.position = Vector3(pos.x, 0.1, pos.z)
	var raio: float = d["raio"]
	for k in 3:
		var anel := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = raio * (0.3 + 0.3 * k) - 0.08
		tor.outer_radius = raio * (0.3 + 0.3 * k)
		tor.rings = 32
		tor.material = _mat(cor, 3.0, 0.6, true)
		anel.mesh = tor
		anel.scale = Vector3(1, 0.1, 1)
		anel.position.y = 0.05 + 0.25 * k
		no.add_child(anel)
	var p := CPUParticles3D.new()
	var cubo := BoxMesh.new()
	cubo.size = Vector3.ONE * 0.12
	cubo.material = _mat(cor, 4.0)
	p.mesh = cubo
	p.amount = 70
	p.lifetime = 0.9
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_radius = raio
	p.emission_ring_inner_radius = raio * 0.8
	p.emission_ring_height = 0.2
	p.emission_ring_axis = Vector3.UP
	p.radial_accel_min = -raio * 4.0
	p.radial_accel_max = -raio * 3.0
	p.tangential_accel_min = 6.0
	p.tangential_accel_max = 9.0
	p.gravity = Vector3(0, 1.5, 0)
	no.add_child(p)
	_luz(no, cor, 2.5, raio)
	var tw := no.create_tween()
	tw.tween_property(no, "rotation:y", TAU * d["dur"], d["dur"])
	tw.tween_callback(no.queue_free)


func _fx_poca(d: Dictionary) -> void:
	var cor := _cor(d["el"])
	var no := Node3D.new()
	m.sala.add_child(no)
	var pos: Vector3 = d["pos"]
	no.position = Vector3(pos.x, 0.04, pos.z)
	var disco := MeshInstance3D.new()
	var cil := CylinderMesh.new()
	cil.top_radius = d["raio"]
	cil.bottom_radius = d["raio"]
	cil.height = 0.02
	cil.radial_segments = 24
	var mat := _mat(cor, 2.5, 0.55, true)
	cil.material = mat
	disco.mesh = cil
	no.add_child(disco)
	var p := CPUParticles3D.new()
	var cubo := BoxMesh.new()
	cubo.size = Vector3.ONE * 0.08
	cubo.material = _mat(cor, 4.0)
	p.mesh = cubo
	p.amount = 16
	p.lifetime = 0.8
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = d["raio"] * 0.8
	p.gravity = Vector3(0, 1.2, 0)
	no.add_child(p)
	var tw := no.create_tween()
	tw.tween_interval(maxf(0.0, d["dur"] - 0.5))
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.5)
	tw.tween_callback(no.queue_free)


## Pedra/estalactite caindo do teto até o círculo.
func _fx_queda(d: Dictionary) -> void:
	var cor := _cor(d["el"])
	var no := Node3D.new()
	m.sala.add_child(no)
	var pos: Vector3 = d["pos"]
	var tam: float = d.get("tam", 1.0)
	if d["queda"] == "lanca_gelo":
		var gelo := _mat(Color(0.6, 0.9, 1.0), 2.5, 0.85)
		_caixa(no, Vector3(0.25, 1.3, 0.25) * tam, Vector3(0, 0.65, 0) * tam, gelo)
		_caixa(no, Vector3(0.14, 0.5, 0.14) * tam, Vector3(0, -0.1, 0) * tam, gelo)
	else:
		var q := _caixa(no, Vector3.ONE * 0.5 * tam, Vector3.ZERO, _mat(cor.darkened(0.3), 4.0))
		q.rotation = Vector3(0.5, 0.3, 0.2)
		var fogo: CPUParticles3D = m._fx(d["el"] if d["el"] in Bolsa.ELEMENTOS else "meteoro", "aura")
		no.add_child(fogo)
	_luz(no, cor, 2.0, 2.5)
	no.position = Vector3(pos.x, 10.0, pos.z)
	no.visible = false
	var t: float = d["t"]
	var tw := no.create_tween()
	tw.tween_interval(maxf(0.0, t - 0.45))
	tw.tween_callback(func(): no.visible = true)
	tw.tween_property(no, "position:y", 0.3, minf(0.45, t)).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(no.queue_free)


## O que acontece quando o círculo é atingido (área do alto ou chuva_seq).
func queda_impacto(pos: Vector3, at: Dictionary) -> void:
	var q: String = at.get("queda", "rocha")
	if q in ["raio", "espinho", "pilar", "lanca_gelo"]:
		fx("impacto_queda", {"pos": pos, "queda": q, "el": at.get("elemento", ""), "raio": at.get("raio", 1.0)})


func queda_visual(pos: Vector3, q: String, el: String, raio: float) -> void:
	match q:
		"raio":
			var cor := _cor(el if el != "" else "eletrico").lerp(Color(0.7, 0.85, 1.0), 0.5)
			var no := Node3D.new()
			m.sala.add_child(no)
			no.position = Vector3(pos.x, 0, pos.z)
			var y := 11.0
			var x := 0.0
			var z := 0.0
			var mat := _mat(cor, 9.0, 1.0, true)
			while y > 0.0:
				var ny := maxf(0.0, y - randf_range(1.0, 2.0))
				var nx := randf_range(-0.6, 0.6) if ny > 0.0 else 0.0
				var nz := randf_range(-0.6, 0.6) if ny > 0.0 else 0.0
				var a := Vector3(x, y, z)
				var b := Vector3(nx, ny, nz)
				var seg := _caixa(no, Vector3(0.12, 0.12, a.distance_to(b)), (a + b) * 0.5, mat)
				seg.look_at_from_position((a + b) * 0.5, b, Vector3.RIGHT)
				y = ny
				x = nx
				z = nz
			var luz := _luz(no, cor, 10.0, 7.0)
			luz.position.y = 1.5
			var tw := no.create_tween()
			tw.tween_property(luz, "light_energy", 0.0, 0.3)
			tw.tween_callback(no.queue_free)
			_fx_erupcao(pos, raio * 0.6, "eletrico", "espinho")
			Som.tocar("impacto_pesado", pos, 0.0, 1.5)
			Som.tocar("teleporte", pos, -2.0, 0.6)
		"espinho", "lanca_gelo":
			_fx_erupcao(pos, raio, el if q == "espinho" else "gelo", "espinho")
		"pilar":
			_fx_erupcao(pos, raio, el, "pilar")


## Corte visível dos golpes de corpo (arco, x ou garra).
func corte(rig: Node3D, at: Dictionary) -> void:
	var dir := _frente(rig)
	fx("corte", {"pos": Vector3(rig.position.x, 0, rig.position.z), "dir": dir, "alc": at.get("alcance", 1.7), "arco": at.get("arco", 0.35), "forma": at.get("forma_corte", "arco"), "el": at.get("elemento", "")})


func _fx_corte(d: Dictionary) -> void:
	var cor: Color = _cor(d["el"]) if d["el"] != "" else Color(1.0, 0.92, 0.8)
	var forma: String = d["forma"]
	var inclinacoes: Array = [0.0]
	match forma:
		"x": inclinacoes = [0.6, -0.6]
		"garra": inclinacoes = [0.35, 0.0, -0.35]
	for incl: float in inclinacoes:
		var no := MeshInstance3D.new()
		var im := ImmediateMesh.new()
		var meio := acos(clampf(d["arco"], -0.95, 0.95))
		var alc: float = d["alc"]
		var passos := 14
		var mat := _mat(cor, 5.0, 0.85, true)
		mat.vertex_color_use_as_albedo = true
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, mat)
		var r0 := alc * (0.82 if forma == "garra" else (0.12 if forma == "estocada" else 0.55))
		for k in passos:
			var a0 := -meio + 2.0 * meio * k / passos
			var a1 := -meio + 2.0 * meio * (k + 1) / passos
			var f0 := sin(PI * float(k) / passos)
			var f1 := sin(PI * float(k + 1) / passos)
			var c0 := Color(cor.r, cor.g, cor.b, f0)
			var c1 := Color(cor.r, cor.g, cor.b, f1)
			var i0 := Vector3(sin(a0), 0, cos(a0)) * lerpf(alc, r0, f0)
			var o0 := Vector3(sin(a0), 0, cos(a0)) * alc
			var i1 := Vector3(sin(a1), 0, cos(a1)) * lerpf(alc, r0, f1)
			var o1 := Vector3(sin(a1), 0, cos(a1)) * alc
			im.surface_set_color(c0); im.surface_add_vertex(i0)
			im.surface_set_color(c0); im.surface_add_vertex(o0)
			im.surface_set_color(c1); im.surface_add_vertex(o1)
			im.surface_set_color(c0); im.surface_add_vertex(i0)
			im.surface_set_color(c1); im.surface_add_vertex(o1)
			im.surface_set_color(c1); im.surface_add_vertex(i1)
		im.surface_end()
		no.mesh = im
		no.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.sala.add_child(no)
		var pos: Vector3 = d["pos"]
		no.position = Vector3(pos.x, 1.0, pos.z)
		no.rotation = Vector3(0, atan2(d["dir"].x, d["dir"].z), 0)
		no.rotate_object_local(Vector3.FORWARD, incl)
		var tw := no.create_tween()
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.22)
		tw.parallel().tween_property(no, "scale", Vector3.ONE * 1.12, 0.22)
		tw.tween_callback(no.queue_free)


## Lâminas visíveis enquanto o inimigo gira.
func _laminas_giro(rig: Node3D, at: Dictionary, dur: float) -> void:
	var cor: Color = _cor(at.get("elemento", "")) if at.get("elemento", "") != "" else Color(0.85, 0.9, 1.0)
	var no := Node3D.new()
	rig.add_child(no)
	var r: float = at.get("raio", 1.6)
	for k in 2:
		var lam := _caixa(no, Vector3(0.12, 0.08, r), Vector3(0, 1.0, r * 0.5), _mat(cor, 4.0))
		lam.rotation.y = k * PI
		lam.position = Vector3(sin(k * PI), 0, cos(k * PI)) * r * 0.5 + Vector3(0, 1.0, 0)
	_luz(no, cor, 1.5, r * 1.5).position.y = 1.0
	_sumir_depois(no, dur)


# --- Formas de projétil -----------------------------------------------------------------------

## Visual do projétil (o primeiro filho é o "corpo" que gira/rola).
func visual_projetil(forma: String, el: String, tam: float, perigo: bool) -> Node3D:
	var cor := _cor(el)
	var no := Node3D.new()
	var corpo := Node3D.new()
	no.add_child(corpo)
	var brilho := _mat(cor, 7.0)
	match forma:
		"lamina":
			var mat := _mat(cor, 6.0, 0.9, true)
			for k in 7:
				var a := -1.1 + k * 2.2 / 6.0
				var r := 0.42 * tam
				var c := _caixa(corpo, Vector3(0.16 * tam, 0.05, 0.1 * tam * (1.0 - absf(a) * 0.5)), Vector3(sin(a) * r, 0, cos(a) * r - r * 0.6), mat)
				c.rotation.y = a
		"serra":
			var disco := MeshInstance3D.new()
			var cil := CylinderMesh.new()
			cil.top_radius = 0.26 * tam
			cil.bottom_radius = 0.26 * tam
			cil.height = 0.05
			cil.material = _mat(Color(0.75, 0.78, 0.85), 1.5)
			disco.mesh = cil
			corpo.add_child(disco)
			for k in 8:
				var a := k * TAU / 8
				var dente := _caixa(corpo, Vector3(0.1, 0.04, 0.12) * tam, Vector3(sin(a), 0, cos(a)) * 0.3 * tam, brilho)
				dente.rotation.y = a + 0.4
		"agulha":
			_caixa(corpo, Vector3(0.05, 0.05, 0.6) * tam, Vector3.ZERO, brilho)
		"lanca":
			_caixa(corpo, Vector3(0.06, 0.06, 1.1) * tam, Vector3(0, 0, -0.2) * tam, _mat(Color(0.45, 0.32, 0.2), 0.5))
			var ponta := _caixa(corpo, Vector3(0.16, 0.05, 0.3) * tam, Vector3(0, 0, 0.4) * tam, brilho)
			ponta.rotation.y = 0.0
		"cristal":
			var c := _caixa(corpo, Vector3.ONE * 0.22 * tam, Vector3.ZERO, _mat(cor.lerp(Color.WHITE, 0.3), 5.0, 0.9))
			c.rotation = Vector3(PI * 0.25, 0, PI * 0.25)
		"moeda":
			var disco := MeshInstance3D.new()
			var cil := CylinderMesh.new()
			cil.top_radius = 0.15 * tam
			cil.bottom_radius = 0.15 * tam
			cil.height = 0.04
			cil.material = _mat(Color(1.0, 0.8, 0.25), 4.0)
			disco.mesh = cil
			disco.rotation.x = PI * 0.5
			corpo.add_child(disco)
		"lingote":
			_caixa(corpo, Vector3(0.18, 0.1, 0.36) * tam, Vector3.ZERO, _mat(Color(1.0, 0.55, 0.15), 5.0))
		"gigante":
			var esf := MeshInstance3D.new()
			var s := SphereMesh.new()
			s.radius = 0.17 * tam
			s.height = 0.34 * tam
			s.material = _mat(cor.darkened(0.5), 1.5)
			esf.mesh = s
			corpo.add_child(esf)
			for k in 6:
				var a := k * TAU / 6
				var veio := _caixa(corpo, Vector3(0.05, 0.05, 0.2) * tam, Vector3(sin(a), 0.4 * ((k % 3) - 1), cos(a)) * 0.165 * tam, brilho)
				veio.rotation.y = a
		"onda":
			var mat := _mat(cor, 4.0, 0.6, true)
			for k in 5:
				var a := -0.5 + k * 0.25
				var c := _caixa(corpo, Vector3(0.24 * tam, 0.55, 0.1), Vector3(sin(a) * 0.5 * tam, 0.0, cos(a) * 0.5 * tam - 0.5 * tam), mat)
				c.rotation.y = a
		"runa":
			var anel := MeshInstance3D.new()
			var tor := TorusMesh.new()
			tor.inner_radius = 0.15 * tam
			tor.outer_radius = 0.22 * tam
			tor.material = _mat(cor, 6.0, 0.9, true)
			anel.mesh = tor
			corpo.add_child(anel)
			_caixa(corpo, Vector3(0.28, 0.03, 0.05) * tam, Vector3.ZERO, brilho)
			_caixa(corpo, Vector3(0.05, 0.03, 0.28) * tam, Vector3.ZERO, brilho)
		"cranio":
			var osso := _mat(Color(0.9, 0.88, 0.8), 1.2)
			_caixa(corpo, Vector3(0.3, 0.28, 0.3) * tam, Vector3.ZERO, osso)
			_caixa(corpo, Vector3(0.22, 0.1, 0.12) * tam, Vector3(0, -0.15, 0.08) * tam, osso)
			_caixa(corpo, Vector3(0.07, 0.07, 0.04) * tam, Vector3(0.07, 0.03, 0.15) * tam, brilho)
			_caixa(corpo, Vector3(0.07, 0.07, 0.04) * tam, Vector3(-0.07, 0.03, 0.15) * tam, brilho)
		"cometa":
			var esf := MeshInstance3D.new()
			var s := SphereMesh.new()
			s.radius = 0.15 * tam
			s.height = 0.3 * tam
			s.material = brilho
			esf.mesh = s
			corpo.add_child(esf)
			_caixa(corpo, Vector3(0.14, 0.14, 0.7) * tam, Vector3(0, 0, -0.4) * tam, _mat(cor, 4.0, 0.45, true))
		_:
			var esf := MeshInstance3D.new()
			var s := SphereMesh.new()
			s.radius = 0.13 * tam
			s.height = 0.26 * tam
			s.radial_segments = 12
			s.rings = 6
			s.material = brilho
			esf.mesh = s
			corpo.add_child(esf)
	var luz := _luz(no, cor, 2.2, 2.6)
	luz.shadow_enabled = false
	if forma in ["bola", "cometa", "gigante", "runa"]:
		var rastro: CPUParticles3D = m._fx(el if el != "" else "fogo", "aura")
		rastro.amount = 24
		rastro.emission_sphere_radius = 0.1 * tam
		no.add_child(rastro)
	if perigo:
		var anel := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = 0.22 * tam + (0.15 * tam if forma == "gigante" else 0.0)
		tor.outer_radius = tor.inner_radius + 0.06 * tam
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.albedo_color = IAInimigos.COR_PERIGO * 3.0
		tor.material = mt
		anel.mesh = tor
		no.add_child(anel)
	return no
