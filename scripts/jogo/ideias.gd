class_name Ideias
extends Node
## Sistemas extras da expedição, num lugar só (a exploração chama os ganchos):
##   bolsa viva, armas com memória, escudo arremessável, postura contra parede,
##   piso que desaba, elevador sem engrenagem, sala-espelho, rio de lava
##   congelada, câmara de eco, mapa rasgado, combustível do farol, vagalumes,
##   bichos que fogem/gostam da luz, sinalizador grudento, eclipse e outros
##   eventos, legado dos caídos, ferreiro, pactos, fraquezas do bestiário,
##   desafio do dia, narrador provocador e (no co-op) carregar o caído.

const ARQUIVO := "user://ideias.json"
const ELEMENTOS_FRAQUEZA := ["fogo", "gelo", "meteoro", "abismo"]
const NOMES_EL := {"fogo": "Fogo", "gelo": "Gelo", "meteoro": "Meteoro", "abismo": "Abismo"}
const CORES_EL := {"fogo": Color("#ff7a1f"), "gelo": Color("#7fe8ff"), "meteoro": Color("#ff3b2f"), "abismo": Color("#b45cff")}
## Abates de um tipo para descobrir do que ele tem medo.
const ESTUDO := 3
## Abates com a mesma arma para ela ganhar um título.
const ABATES_TITULO := 50
## Quanto dura o combustível do farol ligado (s).
const DURACAO_FAROL := 170.0

const PACTOS := [
	{"id": "sangue", "nome": "Pacto do Sangue", "custo": "-3 de vida máxima", "dom": "+40% de dano"},
	{"id": "sede", "nome": "Pacto da Sede", "custo": "frascos secos neste andar", "dom": "golpes roubam vida (+30%)"},
	{"id": "caca", "nome": "Pacto da Caça", "custo": "+35% de dano recebido", "dom": "almas em dobro"},
	{"id": "vidro", "nome": "Pacto do Vidro", "custo": "+60% de dano recebido", "dom": "+70% de dano"},
	{"id": "brasa", "nome": "Pacto da Brasa", "custo": "farol pela metade", "dom": "+25% de dano e +50% de almas"},
]

## Desafio do dia: data (AAAA-MM-DD) quando a expedição é o desafio.
static var desafio := ""

var m: Node
var dados: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _camada: CanvasLayer
var _hud_farol: Label
var _t := 0.0

# farol
var combustivel := 100.0
var farol_ligado := true
# bolsa viva
var _olhos_bolsa: Node3D
var _mordida_t := 2.0
# escudo arremessável
var escudo_fora := false
# sala atual
var _nos_sala: Array[Node] = []
var _desaba: Dictionary = {}
var _lava: Array = []
var _eco_cd := 0.0
# vagalumes que seguem o explorador
var _vagalumes: Node3D
var _vagalumes_t := 0.0
# pacto do andar
var pacto := ""
var _vida_pacto := 0
# modal (pactos, ferreiro, baú do grupo)
var _modal: PanelContainer
var _modal_caixa: VBoxContainer
var _modal_opcoes: Array = []
var _modal_reabrir: Callable
# co-op: caído esperando ser carregado
var caido := false
var _caido_t := 0.0
var carregado_por := 0
var carregando := 0
var _todos_t := 0.0
# narrador
var _ultima_dir := ""
var _seguidas := 0
var _provocou_andar := -1


func _ready() -> void:
	_rng.randomize()
	_carregar()
	_camada = CanvasLayer.new()
	_camada.layer = 5
	add_child(_camada)
	_hud_farol = Label.new()
	_hud_farol.position = Vector2(42, 112)
	_hud_farol.add_theme_font_size_override("font_size", 16)
	_hud_farol.add_theme_color_override("font_color", Color("#ffe6a8"))
	_hud_farol.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_hud_farol.add_theme_constant_override("outline_size", 4)
	_camada.add_child(_hud_farol)
	_criar_modal()


# --- Persistência ---------------------------------------------------------------

func _carregar() -> void:
	if FileAccess.file_exists(ARQUIVO):
		var f := FileAccess.open(ARQUIVO, FileAccess.READ)
		var d: Variant = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			dados = d
	for k in ["abates", "causas", "desafios"]:
		if not dados.has(k):
			dados[k] = {}
	if not dados.has("mortes"):
		dados["mortes"] = 0


func salvar() -> void:
	var f := FileAccess.open(ARQUIVO, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(dados))


# --- Andar e sala ---------------------------------------------------------------

## Sorteia (pela seed, igual para todos no co-op) o que cada sala do andar tem.
func preparar_andar(andar: Dictionary, semente: int, numero: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([semente, numero, "ideias"])
	var comuns: Array = []
	for s: Dictionary in andar["salas"]:
		if s["tipo"] in GeradorAndar.COMUNS and s["id"] != andar["inicio"]:
			comuns.append(s)
	# embaralha de forma determinística
	for i in range(comuns.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Dictionary = comuns[i]
		comuns[i] = comuns[j]
		comuns[j] = tmp
	var tipos := ["espelho", "eco", "mapa", "vagalumes", "desaba", "cristais", "vagalumes"]
	var k := 0
	for s: Dictionary in comuns:
		if k >= tipos.size():
			break
		if rng.randf() < 0.75:
			s["ideia"] = tipos[k]
		k += 1
	# metade dos andares com elevador tem o elevador quebrado
	var tem_elevador := false
	for s: Dictionary in andar["salas"]:
		if s.get("elevador", false):
			tem_elevador = true
	if tem_elevador and rng.randf() < 0.5 and not comuns.is_empty():
		andar["elev_quebrado"] = true
		var alvo: Dictionary = comuns[rng.randi() % comuns.size()]
		andar["engrenagem_sala"] = alvo["id"]
	fim_pacto()
	if desafio != "" and numero == 1:
		var placar := placar_do_dia()
		var txt := "Mesma seed para todos hoje (%d)." % semente
		if not placar.is_empty():
			txt += "  Recorde de hoje: andar %d." % int(placar[0]["andar"])
		get_tree().create_timer(1.0).timeout.connect(func(): m._mostrar_titulo("Desafio do dia · %s" % desafio, txt))


## A sala acabou de ser montada (depois da escuridão).
func ao_entrar_sala() -> void:
	_nos_sala.clear()
	_desaba.clear()
	_lava.clear()
	var s: Node = m.sala
	var def: Dictionary = s.def
	if m.eventos and m.eventos.atual == "eclipse":
		_escurecer_sala(true)
	match def.get("ideia", ""):
		"espelho": _montar_espelho()
		"lava": _montar_lava()
		"eco": _montar_eco()
		"mapa": _montar_mapa()
		"vagalumes": _montar_vagalumes()
		"desaba": _montar_desaba()
		"cristais": _montar_cristais(2)
	if def["tipo"] == "cristais":
		_montar_cristais(1)
	if m.andar.get("engrenagem_sala", -1) == def["id"] and not m.andar.get("engrenagem", false):
		_montar_engrenagem()
	if def["tipo"] == "acampamento":
		_montar_ferreiro()
		if m.coop:
			_montar_bau_grupo()
	if s.fogueira_pos != Vector3.INF and m.andar.get("pacto_feito", "") == "":
		_montar_pedra_pacto(s.fogueira_pos)
	if m.coop == null or m.coop.host():
		_talvez_levantar_caido()
	if m.andar.get("mapa_rasgado", false):
		_brilhar_secretas()


func _no(n: Node3D, pos: Vector3) -> Node3D:
	n.position = pos
	m.sala.add_child(n)
	_nos_sala.append(n)
	return n


func _mat(cor: Color, brilho := 0.0, rug := 0.8) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = cor
	mat.roughness = rug
	if brilho > 0.0:
		mat.emission_enabled = true
		mat.emission = Color(cor.r, cor.g, cor.b)
		mat.emission_energy_multiplier = brilho
	return mat


func _caixa(pai: Node3D, tam: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = tam
	bx.material = mat
	mi.mesh = bx
	mi.position = pos
	pai.add_child(mi)
	return mi


func _luz(pai: Node3D, cor: Color, energia: float, alcance: float, y := 1.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = cor
	l.light_energy = energia
	l.omni_range = alcance
	l.position.y = y
	pai.add_child(l)
	return l


## Um ponto livre da sala longe do centro e das portas (para objetos).
func _ponto_canto(semente: int) -> Vector3:
	var s: Node = m.sala
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	for k in 40:
		var p := Vector3(rng.randf_range(-s.w + 1.5, s.w - 1.5), 0, rng.randf_range(-s.d + 1.5, s.d - 1.5))
		if s.pode_andar(p, 0.7) and p.length() > 1.5:
			return p
	return s.ponto_livre()


# --- Laço ---------------------------------------------------------------------

func processar(delta: float) -> void:
	_t += delta
	if m.sala == null:
		return
	m.sala.fogo_apagado = fogueira_apagada()
	_eco_cd -= delta
	_processar_farol(delta)
	_processar_bolsa_viva(delta)
	_processar_vagalumes(delta)
	_processar_desaba(delta)
	_processar_luz_inimigos()
	_processar_magnetismo(delta)
	_processar_caido(delta)
	_avisar_colega_caido(delta)
	_checar_reviver()


# --- 1. Bolsa viva -------------------------------------------------------------------

func _processar_bolsa_viva(delta: float) -> void:
	var viva: bool = m.almas >= 30 and m.jogador.bolsa_na_mao and not m._morto
	var bolsa_no: Node3D = m.jogador.no_parte("bolsa")
	if viva and not is_instance_valid(_olhos_bolsa) and bolsa_no:
		_olhos_bolsa = Node3D.new()
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(3.0, 0.6, 2.4)
		for lado in [-1.0, 1.0]:
			_caixa(_olhos_bolsa, Vector3(0.07, 0.05, 0.03), Vector3(lado * 0.09, 0.08, 0.2), mat)
		_luz(_olhos_bolsa, Color("#ff7ae0"), 0.6, 1.2, 0.08)
		bolsa_no.add_child(_olhos_bolsa)
		m._avisar_item("A bolsa abriu os olhos  ·  almas demais lá dentro")
	elif not viva and is_instance_valid(_olhos_bolsa):
		_olhos_bolsa.queue_free()
		_olhos_bolsa = null
	if not viva:
		return
	_olhos_bolsa.scale.y = 0.15 if fmod(_t, 3.1) < 0.12 else 1.0
	_mordida_t -= delta
	if _mordida_t > 0.0:
		return
	var alvo: Dictionary = {}
	var menor := 2.4
	for e in m.sala.inimigos:
		var d: float = m._dist_chao((e["rig"] as RigVoxel).position)
		if d < menor and e.get("estado_ia", "") == "combate":
			menor = d
			alvo = e
	if alvo.is_empty():
		_mordida_t = 0.5
		return
	_mordida_t = 3.2
	var rig: RigVoxel = alvo["rig"]
	m.flutuante(rig.position + Vector3(0, 2.2, 0), "NHAC!", Color("#ff7ae0"))
	m._explosao(rig.position + Vector3(0, 0.9, 0), ["abismo"], 0.5)
	Som.tocar("goblin", rig.position, -6.0, 0.6)
	if bolsa_no:
		var tw := bolsa_no.create_tween()
		tw.tween_property(bolsa_no, "scale", Vector3.ONE * 1.35, 0.08)
		tw.tween_property(bolsa_no, "scale", Vector3.ONE, 0.15)
	alvo["_meu_golpe_t"] = m._tempo
	m._dano_inimigo(alvo, 2 + int(m._numero / 2.0))
	# ela tem fome: às vezes morde o dono
	if _rng.randf() < 0.2 and m.vida > 2:
		m.vida -= 1
		m._atualizar_vida()
		m.flutuante(m.jogador.position + Vector3(0, 2.0, 0), "-1  a bolsa tem fome", Color("#c060ff"))


# --- 3. Armas com memória -------------------------------------------------------------

func ao_matar(e: Dictionary, copia: bool) -> void:
	var meu: bool = m._tempo - float(e.get("_meu_golpe_t", -99.0)) < 1.5
	if meu:
		_contar_estudo(e["nome"])
		if m._usando_arma():
			_memoria_arma(e)
	if copia:
		return
	if e.get("espelho", false):
		m.sala.def["espelho_feito"] = true
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		m.sala.largar_item(Itens.gerar(rng, m._numero, 2), (e["rig"] as RigVoxel).position, 1.0)
		m._mostrar_titulo("O reflexo se parte", "Ele lutava como você. Quase.")
	if e.get("levantado", false):
		m._mostrar_titulo("O caído descansa", "Agora de verdade.")
	# lua de sangue: renascem uma vez
	if m.eventos and m.eventos.atual == "lua_sangue" and not e.get("renasceu", false) \
			and not e.get("chefe", false) and not e.get("invasor", false) and not e.get("espelho", false) and not e.get("levantado", false):
		var nome: String = e["nome"]
		var pos: Vector3 = (e["rig"] as RigVoxel).position
		var sala_agora: Node = m.sala
		get_tree().create_timer(2.2).timeout.connect(func():
			if m.sala != sala_agora or m._morto:
				return
			var r: Dictionary = m.invocar(nome, pos, true)
			r["renasceu"] = true
			m.flutuante(pos + Vector3(0, 2.4, 0), "RENASCE", Color("#ff3030"))
			m._explosao(pos + Vector3(0, 0.8, 0), ["meteoro"], 1.0))


func _memoria_arma(e: Dictionary) -> void:
	var arma: Dictionary = m._arma()
	if arma.is_empty():
		return
	arma["abates"] = int(arma.get("abates", 0)) + 1
	if not arma.has("abates_tipo"):
		arma["abates_tipo"] = {}
	var tipos: Dictionary = arma["abates_tipo"]
	tipos[e["nome"]] = int(tipos.get(e["nome"], 0)) + 1
	if arma.has("titulo") or int(arma["abates"]) < ABATES_TITULO:
		return
	var mais := ""
	var maior := -1
	for k: String in tipos:
		if int(tipos[k]) > maior:
			maior = int(tipos[k])
			mais = k
	var nome_bicho: String = CriaturasVoxel.INFO.get(mais, {}).get("titulo", "Abismo")
	arma["titulo"] = "do %s" % nome_bicho.trim_prefix("O ").trim_prefix("A ")
	arma["nome"] = "%s %s" % [arma["nome"], arma["titulo"]]
	arma["stats"]["dano"] = float(arma["stats"].get("dano", 0.0)) + 1.0
	m._mostrar_titulo(arma["nome"], "%d abates. A arma lembra de cada um (+1 de dano)." % ABATES_TITULO)
	Som.tocar("despertar", null, -4.0, 0.8, 0.0)
	m._atualizar_bolsa()


# --- 5. Escudo arremessável ----------------------------------------------------------

func arremessar_escudo() -> void:
	var esc: Dictionary = m._escudo()
	if esc.is_empty() or escudo_fora or m._morto or m._transicao or m._acao_t > 0.0 or m._duas_maos() or m._e_arco():
		if esc.is_empty():
			m._avisar_item("Sem escudo para arremessar")
		return
	escudo_fora = true
	m._guardando = false
	var alvo: Vector3 = m._alvo_lancamento(6.5)
	var dir: Vector3 = alvo - m.jogador.position
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.1 else m._frente()
	m.jogador.rotation.y = atan2(dir.x, dir.z)
	m.jogador.tocar(RigVoxel.Estado.ARREMESSO)
	m._acao_t = 0.35
	Som.tocar("arremesso", m.jogador.position, -3.0, 0.8)
	var mi := MeshInstance3D.new()
	mi.mesh = ModelosItens.malha(esc)
	m.sala.add_child(mi)
	if is_instance_valid(m._malha_escudo):
		m._malha_escudo.visible = false
	var broquel: bool = esc["base"] == "broquel"
	var dano := maxi(1, roundi(m._dano_base() * (0.8 if broquel else 0.6)))
	var atingidos: Array = []
	var inicio: Vector3 = m.jogador.position + Vector3(0, 1.0, 0)
	var longe: Vector3 = inicio + dir * 6.5
	var sala_agora: Node = m.sala
	var tw := mi.create_tween()
	tw.tween_method(func(k: float):
		if not is_instance_valid(mi) or m.sala != sala_agora:
			return
		# vai e volta: a volta mira onde o explorador está agora
		var volta: Vector3 = m.jogador.position + Vector3(0, 1.0, 0)
		var p: Vector3 = inicio.lerp(longe, k * 2.0) if k < 0.5 else longe.lerp(volta, (k - 0.5) * 2.0)
		if k >= 0.5:
			pass
		elif not m.sala.pode_andar(Vector3(p.x, 0, p.z), 0.1, true):
			longe = p
		mi.position = p
		mi.rotation.y = k * 30.0
		for e in m.sala.inimigos.duplicate():
			if atingidos.has(e):
				continue
			var rp: Vector3 = (e["rig"] as RigVoxel).position
			if Vector2(rp.x - p.x, rp.z - p.z).length() < 0.85:
				atingidos.append(e)
				m._ferir(e, dir, dano, true, 2.2, false)
				if m.sala.inimigos.has(e) and (broquel or e.get("fase", "") != ""):
					m.ia._cancelar(e)
					e["recarga"] = maxf(float(e.get("recarga", 0.0)), 1.0)
					m.flutuante(rp + Vector3(0, 2.3, 0), "INTERROMPIDO", Color("#8fe3ff"))
				Som.tocar("bloqueio", rp, -2.0, 1.3), 0.0, 1.0, 0.9)
	tw.tween_callback(func():
		if is_instance_valid(mi):
			mi.queue_free()
		escudo_fora = false
		if is_instance_valid(m._malha_escudo):
			m._malha_escudo.visible = true
		Som.tocar("equipar", m.jogador.position, -8.0, 1.4))


# --- 6. Postura contra a parede --------------------------------------------------------

## O empurrão do golpe jogou o bicho numa parede, obstáculo ou armadilha.
func contra_parede(e: Dictionary, kb: Vector3) -> void:
	if kb.length() < 1.2 or m._tempo < float(e.get("_parede_cd", 0.0)):
		return
	e["_parede_cd"] = m._tempo + 1.0
	var rig: RigVoxel = e["rig"]
	m.ia.ganhar_postura(e, 32.0)
	m.flutuante(rig.position + Vector3(0, 2.3, 0), "CONTRA A PAREDE!", Color("#ffc64a"))
	m._poeira(rig.position + kb.normalized() * 0.4, 0.8)
	Som.tocar("impacto_pesado", rig.position, -3.0, 0.8)
	m.tremer(0.35)
	m._dano_inimigo(e, 1)


# --- 7. Piso que desaba ----------------------------------------------------------------

func _montar_desaba() -> void:
	if m.coop:
		return
	var s: Node = m.sala
	var cel: Array = []
	for c: Vector2i in s.chao:
		# a cruz entre as portas nunca cai: sempre há um caminho
		if c.x == s.cx or c.y == s.cz:
			continue
		cel.append(c)
	var caidas: Array = s.def.get("desabado", [])
	for c in caidas:
		_buraco(Vector2i(c[0], c[1]))
	_desaba = {"livres": cel.filter(func(c): return not caidas.any(func(q): return q[0] == c.x and q[1] == c.y)),
		"t": 3.0, "rachando": [], "limite": int(cel.size() * 0.45)}
	m._mostrar_titulo("", "O piso range sob as botas. Não fique parado.")


func _processar_desaba(delta: float) -> void:
	if _desaba.is_empty() or m._transicao or m._morto:
		return
	var s: Node = m.sala
	_desaba["t"] -= delta
	if _desaba["t"] <= 0.0 and not (_desaba["livres"] as Array).is_empty() and (s.def.get("desabado", []) as Array).size() < _desaba["limite"]:
		_desaba["t"] = 2.0
		var livres: Array = _desaba["livres"]
		# prefere rachar perto do explorador: pressa
		var eu: Vector2i = s._celula(m.jogador.position.x, m.jogador.position.z)
		livres.sort_custom(func(a, b): return absi(a.x - eu.x) + absi(a.y - eu.y) < absi(b.x - eu.x) + absi(b.y - eu.y))
		var i := mini(_rng.randi_range(0, 3), livres.size() - 1)
		var c: Vector2i = livres[i]
		livres.remove_at(i)
		var no := Node3D.new()
		var mat := _mat(Color("#dff4ff"), 1.5)
		for k in 5:
			var risco := _caixa(no, Vector3(_rng.randf_range(0.6, 1.6), 0.02, 0.05), Vector3(_rng.randf_range(-0.4, 0.4), 0.0, _rng.randf_range(-0.7, 0.7)), mat)
			risco.rotation.y = _rng.randf_range(0, PI)
		_no(no, s.centro_celula(c.x, c.y) + Vector3(0, 0.33, 0))
		(_desaba["rachando"] as Array).append({"c": c, "t": 2.4, "no": no})
		Som.tocar("bloqueio", s.centro_celula(c.x, c.y), -8.0, 1.8)
	for r: Dictionary in (_desaba["rachando"] as Array).duplicate():
		r["t"] -= delta
		var no: Node3D = r["no"]
		if is_instance_valid(no):
			no.visible = r["t"] > 0.8 or fmod(_t, 0.16) < 0.1
		if r["t"] > 0.0:
			continue
		(_desaba["rachando"] as Array).erase(r)
		if is_instance_valid(no):
			no.queue_free()
		var c: Vector2i = r["c"]
		if not s.def.has("desabado"):
			s.def["desabado"] = []
		s.def["desabado"].append([c.x, c.y])
		_buraco(c)
		m._poeira(s.centro_celula(c.x, c.y) + Vector3(0, 0.3, 0), 1.4)
		Som.tocar("morte_desmoronar", s.centro_celula(c.x, c.y), -2.0, 1.1)
		m.tremer(0.4)
		for e in s.inimigos.duplicate():
			var rp: Vector3 = (e["rig"] as RigVoxel).position
			if (e["rig"] as RigVoxel).locomocao != RigVoxel.Locomocao.FLUTUANTE and s._celula(rp.x, rp.z) == c:
				e["hp"] = 0
				m._matar(e)
		if s._celula(m.jogador.position.x, m.jogador.position.z) == c and m._altura <= 0.0:
			m._cair_pelo_gelo()
			return


func _buraco(c: Vector2i) -> void:
	var s: Node = m.sala
	s.chao.erase(c)
	var no := Node3D.new()
	_caixa(no, Vector3(1.98, 0.04, 1.98), Vector3.ZERO, _mat(Color("#020306"), 0.0, 1.0))
	var borda := _mat(Color("#3a6f96"), 0.6)
	for lado in [-1.0, 1.0]:
		_caixa(no, Vector3(1.98, 0.06, 0.08), Vector3(0, 0.01, lado * 0.95), borda)
		_caixa(no, Vector3(0.08, 0.06, 1.98), Vector3(lado * 0.95, 0.01, 0), borda)
	_no(no, s.centro_celula(c.x, c.y) + Vector3(0, 0.33, 0))


# --- 8. Elevador sem engrenagem --------------------------------------------------------

func elevador_quebrado() -> bool:
	return m.andar.get("elev_quebrado", false) and not m.andar.get("engrenagem", false)


func _montar_engrenagem() -> void:
	var p := _ponto_canto(hash([m.sala.def["id"], "eng"]))
	var no := Node3D.new()
	var giro := Node3D.new()
	giro.position.y = 0.9
	no.add_child(giro)
	var ouro := _mat(Color("#d9a440"), 1.2, 0.3)
	ouro.metallic = 0.9
	for k in 8:
		var dente := _caixa(giro, Vector3(0.14, 0.14, 0.12), Vector3(cos(k * TAU / 8.0) * 0.32, sin(k * TAU / 8.0) * 0.32, 0), ouro)
		dente.rotation.z = k * TAU / 8.0
	var anel := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.12
	tor.outer_radius = 0.28
	tor.material = ouro
	anel.mesh = tor
	anel.rotation.x = PI * 0.5
	giro.add_child(anel)
	_luz(no, Color("#ffc860"), 1.6, 3.0, 0.9)
	no.set_meta("giro", giro)
	_no(no, p)
	no.set_meta("tipo", "engrenagem")
	var tw := giro.create_tween().set_loops()
	tw.tween_property(giro, "rotation:y", TAU, 3.0).from(0.0)


# --- 9. Sala-espelho -------------------------------------------------------------------

func _montar_espelho() -> void:
	var s: Node = m.sala
	var plano := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(s.w * 2.0 - 1.0, s.d * 2.0 - 1.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.7, 0.85, 1.0, 0.22)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.metallic = 1.0
	mat.roughness = 0.02
	pm.material = mat
	plano.mesh = pm
	_no(plano, Vector3(0, 0.335, 0))
	if s.def.get("espelho_feito", false) or not (m.coop == null or m.coop.host()):
		return
	var sala_agora: Node = s
	get_tree().create_timer(1.4).timeout.connect(func():
		if m.sala != sala_agora or m._morto:
			return
		var arma: Dictionary = m._arma().duplicate(true)
		var e := _explorador_sombrio(s.ponto_livre() + Vector3(1.5, 0, 1.5), arma, "Seu reflexo", "A SALA-ESPELHO COPIA SUA BOLSA", 10 + 4 * m._numero)
		e["espelho"] = true
		m._mostrar_titulo("O espelho se mexe", "O reflexo sai do chão com a sua bolsa."))


## Um explorador hostil (reflexo ou caído levantado) com a arma dada.
func _explorador_sombrio(pos: Vector3, arma: Dictionary, titulo: String, sub: String, hp: int) -> Dictionary:
	var s: Node = m.sala
	if not s.pode_andar(pos, 0.4):
		pos = s.ponto_livre()
	var rig := ModelosVoxel.rig("explorador_corrompido")
	rig.position = pos + Vector3(0, 0.2, 0)
	s.add_child(rig)
	if arma.is_empty() or arma.get("base", "") in ["arco", "besta"]:
		arma = Itens._montar("espada", "osso_abismo", 2, [], [], 7)
	var mi := MeshInstance3D.new()
	mi.mesh = ModelosItens.malha(arma)
	mi.position = Vector3(-0.05, -0.62, 0.05)
	mi.rotation = Vector3(PI * 0.5, 0, 0)
	rig.no_parte("braco_d").add_child(mi)
	rig.arma = "corpo"
	var e := {"rig": rig, "indice": -2, "nome": "explorador_corrompido", "hp": 1, "recarga": 1.2}
	s.inimigos.append(e)
	m.ia.iniciar(e)
	e["titulo"] = titulo
	e["subtitulo"] = sub
	e["hp_max"] = hp
	e["hp"] = hp
	e["mente"] = Corrompido.new(m.ia, m, e)
	m.ia.alertar(e, false)
	rig.rotation.y = atan2(m.jogador.position.x - pos.x, m.jogador.position.z - pos.z)
	m._explosao(rig.position + Vector3(0, 1.0, 0), ["abismo"], 1.4)
	Som.tocar("teleporte", rig.position, 0.0, 0.7)
	m.tremer(0.4)
	return e


# --- 10. Rio de lava congelada -----------------------------------------------------------

func _montar_lava() -> void:
	var s: Node = m.sala
	if not s.def.has("lava"):
		s.def["lava"] = {}
	var estados: Dictionary = s.def["lava"]
	var ao_longo_z: bool = s.w >= s.d
	var n: int = s.d if ao_longo_z else s.w
	# Nunca sobre o eixo das portas (quem entra cairia dentro do rio): desloca
	# o rio para um dos lados do centro.
	var meio: int = s.cx if ao_longo_z else s.cz
	var largura: int = s.w if ao_longo_z else s.d
	var desvio: int = maxi(2, largura / 4)
	var linha: int = clampi(meio + (desvio if hash(str(s.def.get("id", ""))) % 2 == 0 else -desvio), 1, largura - 2)
	if linha == meio:
		linha = clampi(meio + 2, 1, largura - 2)
	var pe: Vector3 = m.jogador.position
	for k in n:
		var c := Vector2i(linha, k) if ao_longo_z else Vector2i(k, linha)
		if not s.chao.has(c):
			continue
		var seg := {"c": c, "k": str(k), "pos": s.centro_celula(c.x, c.y), "z": ao_longo_z, "obst": [], "no": null, "batidas": 0}
		_lava.append(seg)
		var estado := String(estados.get(seg["k"], "muro"))
		# segurança: nunca prender alguém dentro do muro
		var sp: Vector3 = seg["pos"]
		if estado == "muro" and Vector2(sp.x - pe.x, sp.z - pe.z).length() < 1.9:
			estado = "passagem"
		_por_lava(seg, estado)
	m._mostrar_titulo("", "Um rio de lava congelada corta a sala. Fogo derrete; 3 golpes pesados quebram.")


func _por_lava(seg: Dictionary, estado: String) -> void:
	var s: Node = m.sala
	seg["estado"] = estado
	(s.def["lava"] as Dictionary)[seg["k"]] = estado
	if is_instance_valid(seg["no"]):
		(seg["no"] as Node).queue_free()
	for ob in seg["obst"]:
		s.obstaculos.erase(ob)
	seg["obst"] = []
	var no := Node3D.new()
	var pos: Vector3 = seg["pos"]
	if estado == "muro":
		var obsidiana := _mat(Color("#4a2a2a"), 0.0, 0.3)
		var brasa := _mat(Color("#ff5a14"), 4.0)
		var poca := _mat(Color("#ff3a08"), 3.0)
		# poça de lava brilhando embaixo de toda a faixa
		_caixa(no, Vector3(1.9, 0.08, 1.9), Vector3(0, 0.36, 0), poca)
		for i in 3:
			var off := (i - 1) * 0.65
			var lp := Vector3(0, 0, off) if seg["z"] else Vector3(off, 0, 0)
			var alt := 0.9 + 0.25 * sin(i * 2.1 + pos.x)
			_caixa(no, Vector3(0.8, alt, 0.8), lp + Vector3(0, 0.3 + alt * 0.5, 0), obsidiana)
			# rachaduras de lava escorrendo pelos lados do bloco
			_caixa(no, Vector3(0.84, 0.07, 0.84), lp + Vector3(0, 0.3 + alt * 0.35, 0), brasa)
			_caixa(no, Vector3(0.84, 0.05, 0.84), lp + Vector3(0, 0.3 + alt * 0.75, 0), brasa)
			_caixa(no, Vector3(0.5, 0.06, 0.5), lp + Vector3(0, 0.3 + alt, 0), brasa)
			var ob := [Vector2(pos.x + lp.x, pos.z + lp.z), 0.6]
			s.obstaculos.append(ob)
			seg["obst"].append(ob)
		_luz(no, Color("#ff5a1a"), 2.2, 3.4, 1.0)
	else:
		var frio := _mat(Color("#3a2a26"), 0.0, 0.9)
		var veio := _mat(Color("#ff6a20"), 0.9)
		_caixa(no, Vector3(1.96, 0.06, 1.96), Vector3(0, 0.34, 0), frio)
		for i in 4:
			var r := _caixa(no, Vector3(1.6, 0.02, 0.06), Vector3(0, 0.38, -0.6 + i * 0.4), veio)
			r.rotation.y = 0.3 * sin(i * 1.7)
	no.position = pos
	s.add_child(no)
	seg["no"] = no


## Golpe, explosão ou bomba com elementos perto do rio de lava.
func impacto(centro: Vector3, raio: float, elementos: Array, pesado: bool) -> void:
	for seg: Dictionary in _lava:
		var p: Vector3 = seg["pos"]
		if Vector2(p.x - centro.x, p.z - centro.z).length() > raio + 1.2:
			continue
		var novo := ""
		if seg["estado"] == "muro":
			if "fogo" in elementos:
				novo = "passagem"
			elif pesado:
				seg["batidas"] = int(seg["batidas"]) + 1
				m._poeira(p + Vector3(0, 0.8, 0), 0.6)
				Som.tocar("bloqueio", p, -4.0, 0.6)
				if int(seg["batidas"]) >= 3:
					novo = "passagem"
		elif "gelo" in elementos and m._dist_chao(p) > 1.4:
			novo = "muro"
		if novo == "":
			continue
		seg["batidas"] = 0
		_por_lava(seg, novo)
		m._explosao(p + Vector3(0, 0.6, 0), ["fogo" if novo == "passagem" else "gelo"], 1.2)
		Som.tocar("el_fogo" if novo == "passagem" else "el_gelo", p, -2.0, 0.8)
		if m.coop:
			m.coop.enviar_lava(seg["k"], novo)


## Co-op: outro jogador mudou um pedaço do rio.
func lava_remota(k: String, estado: String) -> void:
	for seg: Dictionary in _lava:
		if seg["k"] == k and seg["estado"] != estado:
			_por_lava(seg, estado)


# --- 11. Câmara de eco ----------------------------------------------------------------

func _montar_eco() -> void:
	var s: Node = m.sala
	var cristal := _mat(Color("#8fb8ff"), 0.8, 0.2)
	for k in 4:
		var p := _ponto_canto(hash([s.def["id"], "eco", k]))
		var no := Node3D.new()
		_caixa(no, Vector3(0.18, 1.4, 0.18), Vector3(0, 1.0, 0), cristal)
		_caixa(no, Vector3(0.12, 0.9, 0.12), Vector3(0.22, 0.75, 0.1), cristal)
		_no(no, p)
	m._mostrar_titulo("", "As paredes devolvem cada som. Ande agachado.")


## Um passo do explorador (sem ser agachado).
func passo(pe: Vector3) -> void:
	if m.sala.def.get("ideia", "") != "eco" or m.agachado or _eco_cd > 0.0:
		return
	_eco_cd = 0.7
	var anel := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.47
	tor.outer_radius = 0.5
	tor.rings = 32
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.6, 0.8, 1.0, 0.35)
	tor.material = mat
	anel.mesh = tor
	anel.position = Vector3(pe.x, 0.36, pe.z)
	m.sala.add_child(anel)
	var tw := anel.create_tween()
	anel.scale = Vector3(1.0, 0.3, 1.0)
	tw.tween_property(anel, "scale", Vector3(7.0, 0.3, 7.0), 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.6)
	tw.tween_callback(anel.queue_free)
	if m.coop and m.coop.cliente():
		return
	for e in m.sala.inimigos:
		if e.get("estado_ia", "") != "combate" and m._dist_chao((e["rig"] as RigVoxel).position) < 9.0:
			m.ia.alertar(e)


# --- 12. Mapa rasgado ---------------------------------------------------------------------

func _montar_mapa() -> void:
	if m.andar.get("mapa_rasgado", false):
		return
	var no := Node3D.new()
	var papel := _caixa(no, Vector3(0.5, 0.03, 0.36), Vector3(0, 0.38, 0), _mat(Color("#d8c59a"), 0.35, 1.0))
	papel.rotation.y = 0.4
	_caixa(no, Vector3(0.08, 0.08, 0.38), Vector3(-0.24, 0.4, 0.05), _mat(Color("#a8875a")))
	_luz(no, Color("#bfe0ff"), 1.0, 2.4, 0.7)
	var p := _ponto_canto(hash([m.sala.def["id"], "mapa"]))
	_no(no, p)
	no.set_meta("tipo", "mapa")


func _pegar_mapa(no: Node3D) -> void:
	m.andar["mapa_rasgado"] = true
	_nos_sala.erase(no)
	no.queue_free()
	var n := 0
	for s2: Dictionary in m.andar["salas"]:
		if s2.get("segredo", false) or not s2.get("secretas", {}).is_empty():
			s2["visitada"] = true
			n += 1
	m._minimapa.atualizar(m.andar, m.sala.def["id"])
	Som.tocar("item_pegar", m.jogador.position, -2.0, 0.7)
	m._mostrar_titulo("Um pedaço de mapa", "Rasgado, mas mostra onde as paredes mentem.")
	_brilhar_secretas()


func _brilhar_secretas() -> void:
	var s: Node = m.sala
	for ps in s.paredes_secretas:
		var p: Vector3 = s.pos_porta(ps["dir"])
		var fx: CPUParticles3D = m._fx("gelo", "aura", 1.6)
		fx.position = p + Vector3(0, 1.0, 0)
		s.add_child(fx)
		var luz := OmniLight3D.new()
		luz.light_color = Color("#9fd8ff")
		luz.light_energy = 2.0
		luz.omni_range = 3.0
		luz.position = p + Vector3(0, 1.2, 0)
		s.add_child(luz)


# --- 13. Combustível do farol e 15. ligar/desligar ------------------------------------------

func _processar_farol(delta: float) -> void:
	var farol: SpotLight3D = m._farol
	if farol == null:
		return
	var trevas: bool = m.sala.escuro and not m._buffs.has("sinal")
	farol.visible = trevas and farol_ligado and not m._morto
	if farol.visible:
		combustivel = maxf(0.0, combustivel - delta * 100.0 / DURACAO_FAROL)
	var f := 0.25 + 0.75 * combustivel / 100.0
	if pacto == "brasa":
		f *= 0.5
	f *= mult_tocha()
	var luz_extra: float = m.bolsa.stat("luz")
	var pisca := 1.0
	if combustivel < 20.0 and fmod(_t * 7.3, 1.0) < 0.12 + (20.0 - combustivel) / 60.0:
		pisca = 0.35
	farol.light_energy = (7.0 + 1.5 * luz_extra) * f * pisca
	farol.spot_range = (9.0 + 1.5 * luz_extra) * clampf(f, 0.45, 1.8)
	if trevas:
		_hud_farol.visible = true
		var cor := "ffe6a8" if combustivel > 30.0 else ("ffb060" if combustivel > 12.0 else "ff6a5a")
		_hud_farol.text = ("◐ farol %d%%" % roundi(combustivel)) + ("" if farol_ligado else "  ·  desligado [L]")
		_hud_farol.add_theme_color_override("font_color", Color(cor))
	else:
		_hud_farol.visible = combustivel < 40.0
		_hud_farol.text = "◐ farol %d%%" % roundi(combustivel)


func alternar_farol() -> void:
	farol_ligado = not farol_ligado
	Som.tocar("equipar", m.jogador.position, -10.0, 2.0 if farol_ligado else 1.5)
	m._avisar_item("Farol ligado" if farol_ligado else "Farol desligado  ·  os que gostam de luz perdem você")


func recarregar_farol(qtd: float, de_onde: String) -> void:
	combustivel = minf(100.0, combustivel + qtd)
	m._avisar_item("Farol recarregado (%s)  ·  %d%%" % [de_onde, roundi(combustivel)])


func _montar_cristais(n: int) -> void:
	var s: Node = m.sala
	var usados: Array = s.def.get("cristais_usados", [])
	for k in n:
		if usados.has(k):
			continue
		var no := Node3D.new()
		var mat := _mat(Color("#bfe8ff"), 2.4, 0.1)
		_caixa(no, Vector3(0.22, 0.8, 0.22), Vector3(0, 0.7, 0), mat).rotation.z = 0.2
		_caixa(no, Vector3(0.16, 0.55, 0.16), Vector3(0.18, 0.55, 0.05), mat).rotation.z = -0.35
		_caixa(no, Vector3(0.14, 0.45, 0.14), Vector3(-0.15, 0.5, -0.08), mat).rotation.x = 0.3
		_luz(no, Color("#a8dcff"), 1.4, 3.2, 0.8)
		_no(no, _ponto_canto(hash([s.def["id"], "cristal", k])))
		no.set_meta("tipo", "cristal")
		no.set_meta("k", k)


# --- 14. Vagalumes de gelo ----------------------------------------------------------------

func _montar_vagalumes() -> void:
	if m.sala.def.get("vagalumes_ido", false):
		return
	var no := _enxame()
	_no(no, _ponto_canto(hash([m.sala.def["id"], "vaga"])) + Vector3(0, 1.0, 0))
	no.set_meta("tipo", "vagalumes")


func _enxame() -> Node3D:
	var no := Node3D.new()
	var p := CPUParticles3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3.ONE * 0.05
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.6, 3.2, 4.0)
	bx.material = mat
	p.mesh = bx
	p.amount = 28
	p.lifetime = 2.5
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.7
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.4
	p.direction = Vector3.UP
	p.spread = 180.0
	p.local_coords = true
	no.add_child(p)
	_luz(no, Color("#9fe0ff"), 1.4, 4.5, 0.0)
	return no


func _processar_vagalumes(delta: float) -> void:
	# o enxame da sala gruda em quem chega perto
	for n in _nos_sala.duplicate():
		if is_instance_valid(n) and n.has_meta("tipo") and n.get_meta("tipo") == "vagalumes" and m._dist_chao((n as Node3D).position) < 2.2:
			_nos_sala.erase(n)
			n.queue_free()
			m.sala.def["vagalumes_ido"] = true
			if is_instance_valid(_vagalumes):
				_vagalumes.queue_free()
			_vagalumes = _enxame()
			m.add_child(_vagalumes)
			_vagalumes.position = m.jogador.position + Vector3(0, 1.6, 0)
			_vagalumes_t = 150.0
			m._avisar_item("Vagalumes de gelo te seguem  ·  um pouco de luz")
			Som.tocar("despertar", m.jogador.position, -10.0, 1.8)
	if not is_instance_valid(_vagalumes):
		return
	_vagalumes_t -= delta
	var alvo: Vector3 = m.jogador.position + Vector3(sin(_t * 1.3) * 0.7, 1.7 + sin(_t * 2.1) * 0.15, cos(_t * 1.1) * 0.7)
	_vagalumes.position = _vagalumes.position.lerp(alvo, minf(1.0, delta * 2.5))
	if _vagalumes_t <= 0.0:
		var v := _vagalumes
		_vagalumes = null
		var tw := v.create_tween()
		tw.tween_property(v, "scale", Vector3.ONE * 0.05, 1.5)
		tw.tween_callback(v.queue_free)
		m._avisar_item("Os vagalumes se dispersam")


# --- 15. Bichos e a luz ----------------------------------------------------------------------

## "foge", "atrai" ou "" (fixo por espécie).
static func relacao_luz(nome: String) -> String:
	var h := absi(hash(nome + "|luz")) % 6
	return "foge" if h == 0 else ("atrai" if h == 1 else "")


func _farol_aceso() -> bool:
	return m._farol != null and (m._farol as SpotLight3D).visible


## IA do anfitrião: devolve true quando a luz decidiu o que o bicho faz.
func luz_ia(e: Dictionary, delta: float) -> bool:
	if not m.sala.escuro or m._buffs.has("sinal") or e.get("chefe", false):
		return false
	var rel := relacao_luz(e["nome"])
	if rel == "":
		return false
	var rig: RigVoxel = e["rig"]
	var para: Vector3 = rig.position - m.jogador.position
	para.y = 0.0
	var dist := para.length()
	if rel == "foge":
		if _farol_aceso() and dist < 8.5 and m._frente().dot(para.normalized()) > 0.8:
			var nova := rig.position + para.normalized() * 2.4 * delta
			if m.sala.pode_andar(nova, 0.4):
				rig.position = nova
			rig.rotation.y = atan2(-para.x, -para.z)
			rig.tocar(RigVoxel.Estado.ANDAR)
			if not e.get("_avisou_luz", false):
				e["_avisou_luz"] = true
				m.flutuante(rig.position + Vector3(0, 2.2, 0), "foge da luz", Color("#fff0c0"))
			return true
		return false
	# atraído: sem farol ele se perde
	if not _farol_aceso() and dist > 2.5:
		m.ia._cancelar(e)
		e["estado_ia"] = "suspeito"
		e["suspeita"] = 0.25
		return true
	return false


func _processar_luz_inimigos() -> void:
	if not m.sala.escuro or not _farol_aceso() or (m.coop and m.coop.cliente()):
		return
	for e in m.sala.inimigos:
		if relacao_luz(e["nome"]) == "atrai" and e.get("estado_ia", "") != "combate" and m._dist_chao((e["rig"] as RigVoxel).position) < 13.0:
			m.ia.alertar(e, false)
			m.flutuante((e["rig"] as RigVoxel).position + Vector3(0, 2.2, 0), "atraído pela luz", Color("#ffd27a"))


# --- 16. Sinalizador grudento --------------------------------------------------------------

func colar_sinal(pos: Vector3) -> void:
	var alvo: Dictionary = {}
	for e in m.sala.inimigos:
		var rp: Vector3 = (e["rig"] as RigVoxel).position
		if Vector2(rp.x - pos.x, rp.z - pos.z).length() < 1.3:
			alvo = e
			break
	var no := Node3D.new()
	_caixa(no, Vector3(0.1, 0.1, 0.1), Vector3.ZERO, _mat(Color("#b8ff7a"), 5.0))
	var luz := _luz(no, Color("#b8ff7a"), 2.6, 6.5, 0.1)
	luz.shadow_enabled = false
	if not alvo.is_empty():
		var rig: RigVoxel = alvo["rig"]
		var tronco: Node3D = rig.no_parte("tronco")
		(tronco if tronco else rig).add_child(no)
		no.position = Vector3(0, 0.4, 0.25)
		alvo["_sinal"] = true
		m.flutuante(rig.position + Vector3(0, 2.2, 0), "MARCADO", Color("#b8ff7a"))
	else:
		no.position = Vector3(pos.x, 0.45, pos.z)
		m.sala.add_child(no)
	Som.tocar("el_fogo", pos, -6.0, 1.7)
	var tw := no.create_tween()
	tw.tween_interval(45.0)
	tw.tween_property(luz, "light_energy", 0.0, 2.0)
	tw.tween_callback(no.queue_free)


# --- 17-20. Eventos novos ---------------------------------------------------------------------

func _escurecer_sala(escuro: bool) -> void:
	var s: Node = m.sala
	if escuro:
		s.escuro = true
	else:
		s.escuro = s.def.get("escuro", false)
		if not s.escuro:
			for luz in s.find_children("*", "Light3D", true, false):
				(luz as Light3D).visible = true
	m._aplicar_escuridao()


func eclipse(ativo: bool) -> void:
	if m.sala:
		_escurecer_sala(ativo)


func mult_olhos() -> float:
	return 2.6 if m.eventos and m.eventos.atual == "eclipse" else 1.0


## Tempestade magnética: projéteis curvam (os seus para os bichos, os deles para você).
func curvar(vel: Vector3, pos: Vector3, do_jogador: bool, delta: float) -> Vector3:
	if m.eventos == null or m.eventos.atual != "magnetica":
		return vel
	var alvo := Vector3.INF
	if do_jogador:
		var menor := 7.0
		for e in m.sala.inimigos:
			var rp: Vector3 = (e["rig"] as RigVoxel).position
			var d := Vector2(rp.x - pos.x, rp.z - pos.z).length()
			if d < menor:
				menor = d
				alvo = rp
	else:
		alvo = m.jogador.position
	if alvo == Vector3.INF:
		return vel
	var para := Vector3(alvo.x - pos.x, 0, alvo.z - pos.z).normalized()
	var plano := Vector3(vel.x, 0, vel.z)
	var novo := plano.slerp(para * plano.length(), minf(1.0, delta * 1.6))
	return Vector3(novo.x, vel.y, novo.z)


func _processar_magnetismo(delta: float) -> void:
	if m.eventos == null or m.eventos.atual != "magnetica":
		return
	# itens de metal no chão escorregam até o explorador
	for entrada in m.sala.itens_chao:
		var no: Node3D = entrada.get("no")
		if not is_instance_valid(no) or Itens.categoria(entrada["item"]) not in ["arma", "escudo", "capacete"]:
			continue
		var d: float = m._dist_chao(no.position)
		if d < 7.0 and d > 0.8:
			var alvo := Vector3(m.jogador.position.x, no.position.y, m.jogador.position.z)
			no.position = no.position.move_toward(alvo, delta * 0.9)
			entrada["pos"] = Vector3(no.position.x, 0, no.position.z)


func fogueira_apagada() -> bool:
	return m.eventos != null and m.eventos.atual in ["cinzas", "chuva"]


## Sala limpa durante a chuva de cinzas: às vezes sobra uma bandagem.
func sala_limpa(onde: Vector3) -> void:
	if fogueira_apagada() and _rng.randf() < 0.5:
		m.sala.largar_item(Itens.consumivel("bandagem"), onde, 0.6)


# --- 21. Legado dos caídos ----------------------------------------------------------------------

func _talvez_levantar_caido() -> void:
	var s: Node = m.sala
	for c in s.def["corpos"]:
		if not c is Dictionary:
			continue
		var info: Dictionary = c
		if info.get("levantou", false) or not info.has("arma_morto"):
			continue
		info["levantou"] = true
		if _rng.randf() > 0.4:
			continue
		var pos: Vector3 = info["pos"]
		var sala_agora: Node = s
		get_tree().create_timer(1.0).timeout.connect(func():
			if m.sala != sala_agora or m._morto:
				return
			var e := _explorador_sombrio(pos + Vector3(0.8, 0, 0.8), info["arma_morto"], "Explorador nº %d, Levantado" % int(info.get("n", 0)),
				"SEU CAÍDO SE ERGUE COM A SUA BUILD", 14 + 5 * m._numero)
			e["levantado"] = true
			e["mult_dano"] = float(e.get("mult_dano", 1.0)) * 1.2
			m._mostrar_titulo("O corpo se mexe", "O explorador nº %d se levanta. Ele lembra de como você lutava." % int(info.get("n", 0))))
		return


# --- 22. Ferreiro ---------------------------------------------------------------------------

func _montar_ferreiro() -> void:
	var s: Node = m.sala
	var base: Vector3 = s.mercador_pos if s.mercador_pos != Vector3.INF else s.ponto_livre()
	var p := base + Vector3(-2.4, 0, 0)
	for tentativa in [Vector3(-2.4, 0, 0), Vector3(2.4, 0, 0), Vector3(0, 0, 2.4), Vector3(0, 0, -2.4)]:
		if s.pode_andar(base + tentativa, 0.8):
			p = base + tentativa
			break
	var no := Node3D.new()
	var ferro := _mat(Color("#3c3f46"), 0.0, 0.35)
	ferro.metallic = 0.8
	_caixa(no, Vector3(0.5, 0.45, 0.4), Vector3(0, 0.55, 0), _mat(Color("#4a3628")))
	_caixa(no, Vector3(0.9, 0.18, 0.4), Vector3(0, 0.86, 0), ferro)
	_caixa(no, Vector3(0.3, 0.12, 0.3), Vector3(0.5, 0.86, 0), ferro)
	var brasa := _caixa(no, Vector3(0.5, 0.2, 0.5), Vector3(0, 0.42, 0.75), _mat(Color("#ff5a1a"), 2.5))
	brasa.rotation.y = 0.4
	_luz(no, Color("#ff8a3a"), 2.2, 4.5, 0.9)
	# o ferreiro: um explorador velho de avental
	var rig := ModelosVoxel.rig("explorador")
	rig.position = Vector3(0, 0, -0.75)
	rig.rotation.y = 0.0
	rig.definir_tinta(Color(0.55, 0.35, 0.2, 0.7), ["tronco"])
	no.add_child(rig)
	_no(no, p)
	no.set_meta("tipo", "ferreiro")
	var fx: CPUParticles3D = m._fx("fogo", "aura", 0.8)
	fx.position = Vector3(0, 0.6, 0.75)
	no.add_child(fx)


func _abrir_ferreiro() -> void:
	var opcoes: Array = []
	var nomes := {"bolso": "Mão", "escudo": "Escudo", "capacete": "Cabeça", "amuleto": "Pescoço", "bolsa": "Bolsa"}
	for slot: String in nomes:
		var it: Dictionary = m.bolsa.equipado[slot]
		if it.is_empty() or it.get("unico", false) or (slot == "bolsa" and it["base"] == "saco_lona" and it["raridade"] == 0):
			continue
		var r: int = it["raridade"]
		if r < Itens.RARIDADES.size() - 1:
			var custo := 20 + 25 * r
			opcoes.append({"texto": "Reforjar %s  →  %s   (%d almas)" % [it["nome"], Itens.RARIDADES[r + 1]["nome"], custo],
				"ativo": m.almas >= custo, "acao": _reforjar.bind(slot, r + 1, custo)})
		var custo2 := 10 + 6 * r
		opcoes.append({"texto": "Trocar atributos de %s   (%d almas)" % [it["nome"], custo2],
			"ativo": m.almas >= custo2, "acao": _reforjar.bind(slot, r, custo2)})
	if opcoes.is_empty():
		opcoes.append({"texto": "Nada equipado que dê para reforjar", "ativo": false, "acao": Callable()})
	abrir_modal("Ferreiro", "\"Almas derretem bem no aço.\"   Você tem %d almas." % m.almas, opcoes, _abrir_ferreiro)


func _reforjar(slot: String, raridade: int, custo: int) -> void:
	var it: Dictionary = m.bolsa.equipado[slot]
	if it.is_empty() or m.almas < custo:
		return
	var novo := Itens.refazer(it, _rng, raridade)
	if novo.is_empty():
		return
	m.almas -= custo
	m.bolsa.equipado[slot] = novo
	m._atualizar_almas()
	m._atualizar_bolsa()
	Som.tocar("bloqueio", m.jogador.position, 0.0, 0.7)
	Som.tocar("despertar", m.jogador.position, -6.0, 1.3)
	m.tremer(0.3)
	m._avisar_item("O ferreiro devolve: %s" % novo["nome"])


# --- 23. Pactos na fogueira -----------------------------------------------------------------

func _montar_pedra_pacto(fog: Vector3) -> void:
	var s: Node = m.sala
	var p := fog + Vector3(1.6, 0, -0.6)
	for t in [Vector3(1.6, 0, -0.6), Vector3(-1.6, 0, -0.6), Vector3(0, 0, -1.7), Vector3(0, 0, 1.7)]:
		if s.pode_andar(fog + t, 0.5):
			p = fog + t
			break
	var no := Node3D.new()
	_caixa(no, Vector3(0.55, 0.9, 0.35), Vector3(0, 0.75, 0), _mat(Color("#2c2530"), 0.0, 0.95))
	_caixa(no, Vector3(0.3, 0.06, 0.02), Vector3(0, 0.95, 0.18), _mat(Color("#ff3048"), 2.4))
	_caixa(no, Vector3(0.06, 0.3, 0.02), Vector3(0, 0.85, 0.18), _mat(Color("#ff3048"), 2.4))
	_luz(no, Color("#ff3048"), 0.8, 2.2, 1.0)
	_no(no, p)
	no.set_meta("tipo", "pacto")


func _abrir_pacto() -> void:
	if m.andar.get("pacto_feito", "") != "":
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([m._seed, m._numero, "pacto"])
	var lista := PACTOS.duplicate()
	for i in range(lista.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Dictionary = lista[i]
		lista[i] = lista[j]
		lista[j] = tmp
	var opcoes: Array = []
	for i in 3:
		var p: Dictionary = lista[i]
		opcoes.append({"texto": "%s  ·  %s  /  %s" % [p["nome"], p["custo"], p["dom"]], "ativo": true, "acao": _aceitar_pacto.bind(p)})
	opcoes.append({"texto": "Recusar", "ativo": true, "acao": fechar_modal})
	abrir_modal("Pedra do pacto", "Uma voz no fogo oferece. Vale só até o fim deste andar.", opcoes)


func _aceitar_pacto(p: Dictionary) -> void:
	fechar_modal()
	pacto = p["id"]
	m.andar["pacto_feito"] = pacto
	match pacto:
		"sangue":
			_vida_pacto = 3
			m._vida_sacrificada += 3
			m.vida = mini(m.vida, m._vida_max())
			m._atualizar_vida()
		"sede":
			m.frascos = 0
	for n in _nos_sala.duplicate():
		if is_instance_valid(n) and n.get_meta("tipo", "") == "pacto":
			_nos_sala.erase(n)
			m._explosao((n as Node3D).position + Vector3(0, 0.8, 0), ["meteoro"], 1.2)
			n.queue_free()
	Som.tocar("perigo", null, -4.0, 0.6)
	m.tremer(0.5)
	m._mostrar_titulo(p["nome"], "%s. Em troca: %s." % [p["custo"].capitalize(), p["dom"]])


func fim_pacto() -> void:
	if pacto == "sangue" and m.get("_vida_sacrificada") != null:
		m._vida_sacrificada = maxi(0, m._vida_sacrificada - _vida_pacto)
	_vida_pacto = 0
	pacto = ""


func mult_dano() -> float:
	var x := 1.0
	match pacto:
		"sangue": x = 1.4
		"vidro": x = 1.7
		"brasa": x = 1.25
	return x * mult_papel()


func mult_recebido() -> float:
	match pacto:
		"caca": return 1.35
		"vidro": return 1.6
	return 1.0


func mult_almas() -> float:
	match pacto:
		"caca": return 2.0
		"brasa": return 1.5
	return 1.0


func roubo_extra() -> float:
	return 0.3 if pacto == "sede" else 0.0


func sem_frascos() -> bool:
	return pacto == "sede"


# --- 24. Fraquezas do bestiário ----------------------------------------------------------------

static func fraqueza(nome: String) -> String:
	return ELEMENTOS_FRAQUEZA[absi(hash(nome + "|medo")) % ELEMENTOS_FRAQUEZA.size()]


func fraqueza_revelada(nome: String) -> String:
	if int(dados["abates"].get(nome, 0)) >= ESTUDO:
		return NOMES_EL[fraqueza(nome)]
	return ""


func cor_fraqueza(nome: String) -> Color:
	return CORES_EL[fraqueza(nome)]


func _contar_estudo(nome: String) -> void:
	var antes := int(dados["abates"].get(nome, 0))
	dados["abates"][nome] = antes + 1
	if antes + 1 == ESTUDO:
		var titulo: String = CriaturasVoxel.INFO.get(nome, {}).get("titulo", nome)
		m._mostrar_titulo("Bestiário: %s" % titulo, "Depois de %d, você entendeu: ele teme %s." % [ESTUDO, NOMES_EL[fraqueza(nome)]])
	salvar()


## Golpe com o elemento que o bicho teme: +50%.
func aplicar_fraqueza(e: Dictionary, dano: int, elementos: Array) -> int:
	var f := fraqueza(e["nome"])
	if not f in elementos:
		return dano
	var rig: RigVoxel = e["rig"]
	m.flutuante(rig.position + Vector3(0.3, 2.5, 0), "FRACO A %s" % NOMES_EL[f].to_upper(), CORES_EL[f])
	return ceili(dano * 1.5)


# --- 25. Desafio do dia --------------------------------------------------------------------------

static func data_hoje() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]


static func semente_do_dia() -> int:
	return absi(hash("cratera|" + data_hoje())) % 1000000


func registrar_desafio(andar_n: int, explorador: int) -> void:
	if desafio == "":
		return
	var dia: Array = dados["desafios"].get(desafio, [])
	var chave := str(int(Time.get_unix_time_from_system() / 3600.0))
	var achou := false
	for r: Dictionary in dia:
		if r.get("sessao", "") == _sessao():
			r["andar"] = maxi(int(r["andar"]), andar_n)
			r["explorador"] = explorador
			achou = true
	if not achou:
		dia.append({"sessao": _sessao(), "andar": andar_n, "explorador": explorador, "hora": chave})
	dia.sort_custom(func(a, b): return int(a["andar"]) > int(b["andar"]))
	dados["desafios"][desafio] = dia.slice(0, 10)
	salvar()


var _sessao_id := ""
func _sessao() -> String:
	if _sessao_id == "":
		_sessao_id = str(Time.get_ticks_usec()) + str(_rng.randi())
	return _sessao_id


static func placar_do_dia() -> Array:
	if not FileAccess.file_exists(ARQUIVO):
		return []
	var f := FileAccess.open(ARQUIVO, FileAccess.READ)
	var d: Variant = JSON.parse_string(f.get_as_text())
	if not d is Dictionary:
		return []
	return (d as Dictionary).get("desafios", {}).get(data_hoje(), [])


# --- 26. Co-op: caído, carregado até a fogueira ---------------------------------------------------

## Pode cair em vez de morrer? (co-op, alguém de pé na sala)
func pode_cair() -> bool:
	if m.coop == null or caido:
		return false
	for a in m.coop.alvos():
		if a["id"] != 0 and not a["morto"]:
			return true
	return false


func cair() -> void:
	caido = true
	_caido_t = 0.0
	carregado_por = 0
	m._morto = true
	m._guardando = false
	m.jogador.tocar(RigVoxel.Estado.MORRER)
	Som.tocar("jogador_morte", null, 0.0, 1.0, 0.0)
	m._mostrar_titulo("Caído", "Um companheiro pode te carregar até uma fogueira [E].   [R] desistir")


func desistir() -> void:
	if not caido or _caido_t < 1.5:
		return
	caido = false
	carregado_por = 0
	m._morto = false
	m.jogador.reviver()
	m._morrer_de_vez()


## Quem está de pé fica sabendo que um companheiro caiu e como salvá-lo.
var _aviso_colega_t := 0.0


func _avisar_colega_caido(delta: float) -> void:
	if m.coop == null or caido or carregando != 0 or m._morto:
		return
	_aviso_colega_t -= delta
	if _aviso_colega_t > 0.0:
		return
	_aviso_colega_t = 3.0
	for a in m.coop.alvos():
		if a["id"] != 0 and a["morto"]:
			m._avisar_item("%s caiu!  Chegue perto e aperte [E] para carregar até uma fogueira" % Rede.jogadores.get(a["id"], {}).get("nome", "Um companheiro"))
			return


## Segundos caído sem ninguém carregar até renascer sozinho.
const ESPERA_CAIDO := 40.0
var _lembrete_caido_t := 0.0


func _processar_caido(delta: float) -> void:
	if not caido:
		return
	_caido_t += delta
	if carregado_por != 0 and m.coop.avatares.has(carregado_por):
		var a: Dictionary = m.coop.avatares[carregado_por]
		var rig: RigVoxel = a["rig"]
		m.jogador.position = rig.position + Vector3(0, 1.05, 0) - Vector3(sin(rig.rotation.y), 0, cos(rig.rotation.y)) * 0.2
		m.jogador.rotation.y = rig.rotation.y + PI * 0.5
	if m.coop.todos_mortos():
		_todos_t += delta
		if _todos_t > 2.0:
			_todos_t = 0.0
			_caido_t = 99.0
			desistir()
			return
	else:
		_todos_t = 0.0
	# ninguém veio buscar: renasce sozinho pela corda
	if carregado_por == 0 and _caido_t >= ESPERA_CAIDO:
		desistir()
		return
	# lembrete fixo (o título some): o que fazer enquanto está caído
	_lembrete_caido_t -= delta
	if _lembrete_caido_t <= 0.0:
		_lembrete_caido_t = 1.0
		if carregado_por != 0:
			m._avisar_item("Caído · sendo carregado até a fogueira")
		else:
			m._avisar_item("CAÍDO · o companheiro te carrega com [E] até uma fogueira  ·  [R] renascer agora  ·  renasce sozinho em %ds" % ceili(ESPERA_CAIDO - _caido_t))


func ser_carregado(por: int) -> void:
	if not caido:
		return
	carregado_por = por
	m._avisar_item("%s te carrega" % Rede.jogadores.get(por, {}).get("nome", "Alguém") if por != 0 else "")


func ser_largado() -> void:
	carregado_por = 0
	m.jogador.position.y = 0.2


func ser_revivido() -> void:
	if not caido:
		return
	caido = false
	carregado_por = 0
	m._morto = false
	m.jogador.reviver()
	m.jogador.position.y = 0.2
	m.vida = maxi(1, ceili(m._vida_max() * 0.5))
	m._invulneravel = 2.0
	m._atualizar_vida()
	m._explosao(m.jogador.position + Vector3(0, 0.9, 0), ["fogo"], 1.0)
	Som.tocar("cura", null, -2.0, 0.9, 0.0)
	m._mostrar_titulo("O fogo te trouxe de volta", "Com tudo que você carregava.")


## Carregador: o caído vem junto; perto da fogueira ele volta.
func _checar_reviver() -> void:
	if carregando == 0 or m.coop == null:
		return
	if not m.coop.avatares.has(carregando) or not m.coop.avatares[carregando]["morto"]:
		carregando = 0
		return
	for fog: Vector3 in m.sala.fogueiras:
		if m._dist_chao(fog) < 2.4 and not fogueira_apagada():
			m.coop.reviver(carregando)
			m._avisar_item("O fogo trouxe %s de volta" % Rede.jogadores.get(carregando, {}).get("nome", "o companheiro"))
			carregando = 0
			return


func mult_velocidade() -> float:
	return 0.6 if carregando != 0 else 1.0


# --- 28. Co-op: a tocha do grupo ------------------------------------------------------------------

func mult_tocha() -> float:
	if m.coop == null or m.coop.tocha_id == -1:
		return 1.0
	return 1.7 if m.coop.tocha_id == m.coop.meu_id() else 0.55


func tocha_mudou(minha: bool) -> void:
	if minha:
		m._explosao(m.jogador.position + Vector3(0, 1.8, 0), ["fogo"], 0.6)


func mult_papel() -> float:
	if m.coop == null or m.coop.tocha_id == -1:
		return 1.0
	return 0.7 if m.coop.tocha_id == m.coop.meu_id() else 1.15


# --- 30. Narrador provocador ----------------------------------------------------------------------

func provocar_morte(causa: String) -> String:
	dados["mortes"] = int(dados["mortes"]) + 1
	var n := int(dados["causas"].get(causa, 0)) + 1
	dados["causas"][causa] = n
	salvar()
	if n >= 5:
		return "%d vezes %s. Ele já sabe o seu nome." % [n, "pelas mãos de " + causa if causa != "" else "do mesmo jeito"]
	if n == 3:
		return "Terceira vez: %s. Talvez mudar algo?" % causa
	if n == 2:
		return "De novo %s. Ele lembra de você." % causa
	if int(dados["mortes"]) % 10 == 0:
		return "%dª morte nesta cratera. O gelo já tem o seu formato." % int(dados["mortes"])
	return ""


func ao_atravessar(dir: String) -> void:
	if dir == _ultima_dir:
		_seguidas += 1
	else:
		_ultima_dir = dir
		_seguidas = 1
	if _seguidas >= 4 and _provocou_andar != m._numero and _rng.randf() < 0.6:
		_provocou_andar = m._numero
		var nome: String = {"n": "pelo norte", "s": "pelo sul", "o": "pela esquerda", "l": "pela direita"}.get(dir, "pelo mesmo lado")
		var sala_agora: Node = m.sala
		get_tree().create_timer(1.2).timeout.connect(func():
			if m.sala == sala_agora:
				m._mostrar_titulo("", "“De novo %s? O abismo já sabe por onde você vem.”" % nome))


# --- Interações (pegar, ferreiro, pacto, carregar) -------------------------------------------------

## A interação mais perto que estes sistemas oferecem: {texto, acao, dist}.
func interacao_perto(limite: float) -> Dictionary:
	var melhor: Dictionary = {}
	var menor := limite
	for n in _nos_sala:
		if not is_instance_valid(n) or not n.has_meta("tipo"):
			continue
		var d: float = m._dist_chao((n as Node3D).position)
		var tipo: String = n.get_meta("tipo")
		var raio := 1.7 if tipo in ["ferreiro", "bau_grupo"] else 1.3
		if d > minf(menor, raio):
			continue
		var op := {}
		match tipo:
			"engrenagem": op = {"texto": "[E] pegar a engrenagem do elevador", "acao": _pegar_engrenagem.bind(n)}
			"mapa": op = {"texto": "[E] pegar o pedaço de mapa", "acao": _pegar_mapa.bind(n)}
			"cristal": op = {"texto": "[E] quebrar o cristal no farol (+40%)", "acao": _pegar_cristal.bind(n)}
			"ferreiro": op = {"texto": "[E] ferreiro  ·  reforjar com almas", "acao": _abrir_ferreiro}
			"pacto": op = {"texto": "[E] pedra do pacto  ·  maldição por bênção", "acao": _abrir_pacto}
			"bau_grupo": op = {"texto": "[E] baú do grupo  ·  passar itens", "acao": abrir_bau_grupo}
		if op.is_empty():
			continue
		op["pos"] = (n as Node3D).position
		menor = d
		melhor = op
	# co-op: carregar um caído (ou largar)
	if m.coop:
		if carregando != 0:
			melhor = {"texto": "[E] largar %s  ·  leve até uma fogueira" % Rede.jogadores.get(carregando, {}).get("nome", ""), "acao": _largar_caido}
		else:
			for id in m.coop.avatares:
				var a: Dictionary = m.coop.avatares[id]
				if a["morto"] and a["sala"] == m.sala.def["id"] and m._dist_chao((a["rig"] as Node3D).position) < 1.6:
					melhor = {"texto": "[E] carregar %s" % Rede.jogadores.get(id, {}).get("nome", "o companheiro"), "acao": _carregar_caido.bind(id), "pos": (a["rig"] as Node3D).position}
	return melhor


func _carregar_caido(id: int) -> void:
	carregando = id
	m.coop.carregar(id, true)
	m._avisar_item("Carregando  ·  leve até uma fogueira")


func _largar_caido() -> void:
	m.coop.carregar(carregando, false)
	carregando = 0


func _pegar_engrenagem(no: Node3D) -> void:
	m.andar["engrenagem"] = true
	_nos_sala.erase(no)
	m._explosao(no.position + Vector3(0, 0.9, 0), ["fogo"], 0.8)
	no.queue_free()
	Som.tocar("equipar", m.jogador.position, 0.0, 0.8)
	m._mostrar_titulo("Engrenagem", "Agora o elevador do fundo do andar pode subir.")


func _pegar_cristal(no: Node3D) -> void:
	var s: Node = m.sala
	if not s.def.has("cristais_usados"):
		s.def["cristais_usados"] = []
	s.def["cristais_usados"].append(no.get_meta("k"))
	_nos_sala.erase(no)
	m._explosao(no.position + Vector3(0, 0.8, 0), ["gelo"], 0.9)
	Som.tocar("morte_estilhacar", no.position, -6.0, 1.6)
	no.queue_free()
	recarregar_farol(40.0, "cristal")


# --- 27. Co-op: baú do grupo ----------------------------------------------------------------------

func _montar_bau_grupo() -> void:
	var s: Node = m.sala
	var p := _ponto_canto(hash([s.def["id"], "bau_grupo"]))
	var no := Node3D.new()
	var madeira := _mat(Color("#6a4a2c"))
	var ferro := _mat(Color("#8a8f99"), 0.0, 0.4)
	_caixa(no, Vector3(0.9, 0.5, 0.6), Vector3(0, 0.55, 0), madeira)
	_caixa(no, Vector3(0.92, 0.18, 0.62), Vector3(0, 0.88, 0), madeira.duplicate())
	_caixa(no, Vector3(0.94, 0.06, 0.64), Vector3(0, 0.8, 0), ferro)
	_caixa(no, Vector3(0.12, 0.14, 0.04), Vector3(0, 0.72, 0.32), _mat(Color("#ffd27a"), 1.5))
	_luz(no, Color("#ffd27a"), 1.0, 2.6, 1.2)
	_no(no, p)
	no.set_meta("tipo", "bau_grupo")


func abrir_bau_grupo() -> void:
	var opcoes: Array = []
	var bau: Array = m.coop.bau
	for i in bau.size():
		var it: Dictionary = bau[i]
		opcoes.append({"texto": "Pegar  ·  %s" % it["nome"], "ativo": true, "acao": _tirar_do_bau.bind(i, it["nome"])})
	for it: Dictionary in m.bolsa.estoque:
		opcoes.append({"texto": "Guardar  ·  %s" % it["nome"], "ativo": true, "acao": _por_no_bau.bind(it)})
	if opcoes.is_empty():
		opcoes.append({"texto": "O baú e a sua mochila estão vazios", "ativo": false, "acao": Callable()})
	abrir_modal("Baú do grupo", "O que um guarda, qualquer um pega.  (%d no baú)" % bau.size(), opcoes, abrir_bau_grupo)


func _por_no_bau(it: Dictionary) -> void:
	m.bolsa.estoque.erase(it)
	m._atualizar_bolsa()
	m.coop.bau_por(it)


func _tirar_do_bau(i: int, nome: String) -> void:
	m.coop.bau_tirar(i, nome)


func receber_item(it: Dictionary) -> void:
	if m.bolsa.guardar_estoque(it) or m.bolsa.guardar_cinto(it):
		m._avisar_item("Do baú: %s" % it["nome"])
	else:
		m.sala.largar_item(it, m.jogador.position, 0.8)
		m._avisar_item("Mochila cheia: %s ficou no chão" % it["nome"])
	m._atualizar_bolsa()


func bau_mudou() -> void:
	if modal_aberto() and _modal_reabrir == abrir_bau_grupo:
		abrir_bau_grupo()


# --- Janela de escolhas -----------------------------------------------------------------------------

func _criar_modal() -> void:
	_modal = PanelContainer.new()
	_modal.add_theme_stylebox_override("panel", EstiloUI.painel(0.95))
	_modal.set_anchors_preset(Control.PRESET_CENTER)
	_modal.offset_left = -360
	_modal.offset_right = 360
	_modal.offset_top = -260
	_modal.offset_bottom = 260
	_modal.visible = false
	_camada.add_child(_modal)
	var rolagem := ScrollContainer.new()
	rolagem.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_modal.add_child(rolagem)
	_modal_caixa = VBoxContainer.new()
	_modal_caixa.add_theme_constant_override("separation", 8)
	_modal_caixa.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rolagem.add_child(_modal_caixa)


func abrir_modal(titulo: String, sub: String, opcoes: Array, reabrir := Callable()) -> void:
	_modal_reabrir = reabrir
	for f in _modal_caixa.get_children():
		f.queue_free()
	_modal_caixa.add_child(EstiloUI.titulo(titulo, 32, Color("#f1e6cc")))
	var l := EstiloUI.rotulo(sub, 16, EstiloUI.TEXTO_FRACO)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	_modal_caixa.add_child(l)
	_modal_opcoes = opcoes
	for i in opcoes.size():
		var op: Dictionary = opcoes[i]
		var b := Button.new()
		b.text = ("%d  ·  " % (i + 1) if i < 9 else "") + String(op["texto"])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = not op["ativo"]
		b.add_theme_font_size_override("font_size", 17)
		b.custom_minimum_size.y = 38
		var acao: Callable = op["acao"]
		b.pressed.connect(func(): _escolher(acao))
		_modal_caixa.add_child(b)
	var rod := EstiloUI.rotulo("Números ou clique escolhem  ·  Esc fecha", 13, EstiloUI.TEXTO_FRACO)
	_modal_caixa.add_child(rod)
	_modal.visible = true
	Som.ui("abrir")


func _escolher(acao: Callable) -> void:
	if not acao.is_valid():
		return
	acao.call()
	if modal_aberto() and _modal_reabrir.is_valid():
		_modal_reabrir.call()


func fechar_modal() -> void:
	if _modal.visible:
		_modal.visible = false
		_modal_reabrir = Callable()
		Som.ui("fechar")


func modal_aberto() -> bool:
	return _modal != null and _modal.visible


func tecla_modal(tecla: int) -> void:
	if tecla == KEY_ESCAPE or tecla == KEY_E or tecla == KEY_TAB:
		fechar_modal()
		return
	var i := -1
	if tecla >= KEY_1 and tecla <= KEY_9:
		i = tecla - KEY_1
	elif tecla >= KEY_KP_1 and tecla <= KEY_KP_9:
		i = tecla - KEY_KP_1
	if i >= 0 and i < _modal_opcoes.size() and _modal_opcoes[i]["ativo"]:
		_escolher(_modal_opcoes[i]["acao"])
