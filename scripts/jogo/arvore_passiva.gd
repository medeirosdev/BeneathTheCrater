class_name ArvorePassiva
extends RefCounted
## Árvore de habilidades passivas do Abismo: um grafo enorme gerado por seed.
## Cada explorador tem a sua (outra seed); quando ele morre, ela se apaga.
##
## Estrutura: um nó inicial no centro, um anel interno e 8 regiões em leque.
## Cada região tem um tronco que sai do centro, "rodas" (anel de nós pequenos
## com um notável no meio), galhos que terminam em notáveis e uma CHAVE na
## ponta (efeito forte, com custo). Arestas extras ligam regiões vizinhas.
##
##   var arv := ArvorePassiva.gerar(semente)
##   arv = {"nos": [{id, pos: Vector2, tipo, regiao, nome, stats}], "arestas": [[a, b]], "viz": {id: [ids]}}
##   var total := ArvorePassiva.somar(arv, alocados)   # stats somados

const REGIOES := {
	"forca": {
		"nome": "Força", "cor": Color("#ff7a4a"),
		"pequenos": [{"dano_pct": 0.06}, {"postura_pct": 0.08}, {"dano": 0.5}],
		"notaveis": [
			["Braço de Ferro", {"dano_pct": 0.18, "postura_pct": 0.1}],
			["Golpe do Gigante", {"dano": 1.5, "postura_pct": 0.15}],
			["Quebra-Postura", {"postura_pct": 0.35}],
			["Peso da Bolsa", {"dano_pct": 0.12, "dano": 1.0}],
		],
		"chaves": [
			["Fúria da Última Brasa", {"furia_baixa": 0.6}, "Com menos de 35% de vida, +60% de dano."],
			["Colosso", {"vida": 8.0, "velocidade": -0.15, "postura_pct": 0.2}, "+8 vida e +20% postura, mas 15% mais lento."],
		],
	},
	"agilidade": {
		"nome": "Agilidade", "cor": Color("#7dff9a"),
		"pequenos": [{"ataque": 0.04}, {"velocidade": 0.03}, {"critico": 0.03}, {"rolar": 0.06}],
		"notaveis": [
			["Passos na Neve", {"velocidade": 0.08, "rolar": 0.15}],
			["Lâmina Ligeira", {"ataque": 0.12, "critico": 0.04}],
			["Olho Afiado", {"critico": 0.12}],
			["Dança do Gelo", {"rolar": 0.2, "ataque": 0.06}],
		],
		"chaves": [
			["Vento Gelado", {"velocidade": 0.2, "ataque": 0.15, "vida": -3.0}, "+20% velocidade e +15% ataque, mas -3 vida."],
			["Mil Cortes", {"ataque": 0.3, "dano_pct": -0.2}, "+30% velocidade de ataque, -20% dano."],
		],
	},
	"vigor": {
		"nome": "Vigor", "cor": Color("#ff5a6a"),
		"pequenos": [{"vida": 1.0}, {"defesa": 0.5}, {"cura_pct": 0.1}],
		"notaveis": [
			["Couro Grosso", {"defesa": 2.0, "vida": 1.0}],
			["Fôlego de Mineiro", {"vida": 3.0}],
			["Frasco Extra", {"frascos": 1.0}],
			["Sangue Quente", {"cura_pct": 0.35, "vida": 1.0}],
		],
		"chaves": [
			["Coração de Golem", {"vida": 6.0, "defesa": 2.0, "ataque": -0.12}, "+6 vida e +2 defesa, mas ataca 12% mais devagar."],
			["Vidro", {"dano_pct": 0.5, "vida": -4.0}, "+50% de dano, -4 vida."],
		],
	},
	"fogo": {
		"nome": "Brasa", "cor": Color("#ff9a2e"),
		"pequenos": [{"fogo": 0.5}, {"dano_pct": 0.04, "fogo": 0.25}],
		"notaveis": [
			["Coração de Brasa", {"fogo": 1.0, "dano_pct": 0.08}],
			["Cinzas Vivas", {"fogo": 1.0, "roubo": 0.03}],
			["Chama que Não Dorme", {"fogo": 1.5}],
		],
		"chaves": [
			["Pira", {"fogo": 3.0, "gelo": -3.0}, "Fogo +3, mas o gelo deixa de funcionar."],
			["Última Fogueira", {"fogo": 2.0, "frascos": -1.0, "cura_pct": 0.5}, "Fogo +2, frascos curam 50% mais, mas -1 frasco."],
		],
	},
	"gelo": {
		"nome": "Inverno", "cor": Color("#8fe3ff"),
		"pequenos": [{"gelo": 0.5}, {"defesa": 0.25, "gelo": 0.25}],
		"notaveis": [
			["Pele de Inverno", {"gelo": 1.0, "defesa": 1.0}],
			["Sopro Glacial", {"gelo": 1.5}],
			["Lago Congelado", {"gelo": 1.0, "aparar": 0.03}],
		],
		"chaves": [
			["Inverno Eterno", {"gelo": 3.0, "fogo": -3.0}, "Gelo +3, mas o fogo deixa de funcionar."],
			["Sangue Frio", {"aparar": 0.12, "bloqueio_custo": 1.0}, "Janela de aparar muito maior, mas bloquear gasta o dobro de postura."],
		],
	},
	"meteoro": {
		"nome": "Céu Caído", "cor": Color("#ff5a2a"),
		"pequenos": [{"meteoro": 0.5}, {"postura_pct": 0.05, "meteoro": 0.25}],
		"notaveis": [
			["Peso do Céu", {"meteoro": 1.0, "postura_pct": 0.15}],
			["Cratera Viva", {"meteoro": 1.5}],
			["Estilhaço Ardente", {"meteoro": 1.0, "dano": 1.0}],
		],
		"chaves": [
			["Impacto", {"meteoro": 2.0, "postura_pct": 0.4, "ataque": -0.15}, "Meteoro +2 e +40% postura, mas ataca 15% mais devagar."],
			["Fim do Mundo", {"meteoro": 3.0, "defesa": -2.0}, "Meteoro +3, mas -2 defesa."],
		],
	},
	"abismo": {
		"nome": "Abismo", "cor": Color("#b98cff"),
		"pequenos": [{"abismo": 0.5}, {"roubo": 0.03}, {"almas_pct": 0.1}],
		"notaveis": [
			["Fome do Abismo", {"roubo": 0.1, "abismo": 0.5}],
			["Olho que Não Dorme", {"abismo": 1.0, "critico": 0.05}],
			["Colheita de Almas", {"almas_pct": 0.4}],
		],
		"chaves": [
			["Pacto Sombrio", {"roubo": 0.25, "cura_pct": -0.6}, "Roubo de vida +25%, mas frascos curam 60% menos."],
			["Eco Faminto", {"fatal_cura": 4.0, "abismo": 1.0}, "Cada golpe fatal cura 4."],
		],
	},
	"sombra": {
		"nome": "Sombra e Caçador", "cor": Color("#c8d0e0"),
		"pequenos": [{"furtivo": 0.08}, {"tiro_pct": 0.08}, {"alcance": 0.15}, {"aparar": 0.01}],
		"notaveis": [
			["Passo Silencioso", {"furtivo": 0.25}],
			["Olho de Caçador", {"tiro_pct": 0.25, "alcance": 0.3}],
			["Sombra da Cratera", {"furtivo": 0.15, "critico": 0.06}],
			["Reflexo", {"aparar": 0.04, "rolar": 0.1}],
		],
		"chaves": [
			["Fantasma", {"furtivo": 0.6, "vida": -2.0}, "Quase invisível para quem não te viu, mas -2 vida."],
			["Flecha do Abismo", {"tiro_pct": 0.5, "perfura": 1.0}, "Flechas e magias +50% e atravessam inimigos."],
		],
	},
}

## Nome e formato de cada stat (para o tooltip).
const NOMES := {
	"dano": ["%+.1f dano", 1.0], "dano_pct": ["%+d%% dano", 100.0], "postura_pct": ["%+d%% dano na postura", 100.0],
	"vida": ["%+d vida máx.", 1.0], "defesa": ["%+.1f defesa", 1.0], "cura_pct": ["%+d%% cura dos frascos", 100.0],
	"ataque": ["%+d%% vel. de ataque", 100.0], "velocidade": ["%+d%% velocidade", 100.0], "critico": ["%+d%% crítico", 100.0],
	"rolar": ["%+d%% recarga do rolamento", 100.0], "fogo": ["%+.1f Fogo", 1.0], "gelo": ["%+.1f Gelo", 1.0],
	"meteoro": ["%+.1f Meteoro", 1.0], "abismo": ["%+.1f Abismo", 1.0], "roubo": ["%+d%% roubo de vida", 100.0],
	"almas_pct": ["%+d%% almas", 100.0], "furtivo": ["%+d%% furtividade", 100.0], "tiro_pct": ["%+d%% dano de flechas e magias", 100.0],
	"alcance": ["%+.2f alcance", 1.0], "aparar": ["%+.2fs janela de aparar", 1.0], "frascos": ["%+d frasco", 1.0],
	"furia_baixa": ["", 1.0], "bloqueio_custo": ["", 1.0], "fatal_cura": ["", 1.0], "perfura": ["", 1.0],
}

const ESCALA := 1.0


static func gerar(semente: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	var arv := {"nos": [], "arestas": [], "viz": {}, "semente": semente}
	_no(arv, Vector2.ZERO, "inicio", "", "Coração do Explorador", {})
	var nomes: Array = REGIOES.keys()
	# embaralha a ordem das regiões em volta do centro
	for i in range(nomes.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = nomes[i]
		nomes[i] = nomes[j]
		nomes[j] = tmp
	var giro := rng.randf() * TAU
	var anel: Array[int] = []
	var setor := TAU / nomes.size()
	for k in nomes.size():
		var reg: String = nomes[k]
		var ang := giro + k * setor
		# dois nós do anel interno por região
		for a in 2:
			var pa := ang - setor * 0.25 + a * setor * 0.5
			anel.append(_no(arv, Vector2.from_angle(pa) * 95.0, "pequeno", reg, "", _pequeno(rng, reg)))
		_regiao(arv, rng, reg, ang, setor, anel[anel.size() - 2])
	for i in anel.size():
		_ligar(arv, anel[i], anel[(i + 1) % anel.size()])
		if i % 2 == 0:
			_ligar(arv, 0, anel[i])
	# pontes entre regiões vizinhas (nós próximos de regiões diferentes)
	var nos: Array = arv["nos"]
	for i in nos.size():
		for j in range(i + 1, nos.size()):
			var a: Dictionary = nos[i]
			var b: Dictionary = nos[j]
			if a["regiao"] == b["regiao"] or a["tipo"] != "pequeno" or b["tipo"] != "pequeno":
				continue
			if a["pos"].distance_to(b["pos"]) < 70.0 and rng.randf() < 0.45 and not arv["viz"][i].has(j):
				_ligar(arv, i, j)
	_afastar(arv)
	return arv


## Empurra nós que ficaram uns em cima dos outros (rodas e galhos de regiões
## vizinhas se cruzam): repulsão simples até todo par ter folga.
static func _afastar(arv: Dictionary) -> void:
	const RAIO := {"pequeno": 7.0, "notavel": 15.0, "chave": 22.0, "inicio": 18.0}
	const FOLGA := 16.0
	var nos: Array = arv["nos"]
	var celula := (22.0 * 2.0 * 1.6 + FOLGA) * ESCALA
	for volta in 60:
		var mexeu := false
		var grade := {}
		for i in nos.size():
			var p: Vector2 = nos[i]["pos"]
			var c := Vector2i(floori(p.x / celula), floori(p.y / celula))
			if not grade.has(c):
				grade[c] = []
			grade[c].append(i)
		for c: Vector2i in grade:
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					var viz := c + Vector2i(dx, dy)
					if not grade.has(viz):
						continue
					for i: int in grade[c]:
						for j: int in grade[viz]:
							if j <= i:
								continue
							var a: Dictionary = nos[i]
							var b: Dictionary = nos[j]
							var minimo: float = (float(RAIO[a["tipo"]]) + float(RAIO[b["tipo"]])) * ESCALA * 1.6 + FOLGA * ESCALA
							var d: Vector2 = b["pos"] - a["pos"]
							var dist := d.length()
							if dist >= minimo:
								continue
							mexeu = true
							var dir := d / dist if dist > 0.01 else Vector2.from_angle(float(i * 7 + j))
							var empurra := (minimo - dist) * 0.5
							if i == 0:
								b["pos"] += dir * empurra * 2.0
							else:
								a["pos"] -= dir * empurra
								b["pos"] += dir * empurra
		if not mexeu:
			break


static func _regiao(arv: Dictionary, rng: RandomNumberGenerator, reg: String, ang: float, setor: float, raiz: int) -> void:
	var r := 95.0
	var anterior := raiz
	var a := ang
	var passos := rng.randi_range(9, 11)
	var rodas := 0
	for passo in passos:
		r += rng.randf_range(52.0, 64.0)
		a += rng.randf_range(-0.06, 0.06)
		a = clampf(a, ang - setor * 0.28, ang + setor * 0.28)
		var p := Vector2.from_angle(a) * r
		var id := _no(arv, p, "pequeno", reg, "", _pequeno(rng, reg))
		_ligar(arv, anterior, id)
		anterior = id
		# roda de nós com notável no meio
		if passo in [2, 6] or (passo == 4 and rng.randf() < 0.5):
			rodas += 1
			var lado := 1.0 if (passo + rodas) % 2 == 0 else -1.0
			var perp := Vector2.from_angle(a + PI * 0.5 * lado)
			var centro := p + perp * 95.0 + Vector2.from_angle(a) * 10.0
			_roda(arv, rng, reg, centro, id)
		# galho curto terminando num notável
		elif passo in [3, 5, 8] and rng.randf() < 0.75:
			var lado := -1.0 if passo % 2 == 0 else 1.0
			var dir := Vector2.from_angle(a + lado * rng.randf_range(0.9, 1.3))
			var prev := id
			var q := p
			for g in rng.randi_range(2, 3):
				q += dir * 50.0
				var n := _no(arv, q, "pequeno", reg, "", _pequeno(rng, reg))
				_ligar(arv, prev, n)
				prev = n
			q += dir * 52.0
			_ligar(arv, prev, _notavel(arv, rng, reg, q))
	# chave na ponta
	var dir_f := Vector2.from_angle(a)
	var q := Vector2.from_angle(a) * r
	var prev := anterior
	for g in 2:
		q += dir_f * 55.0
		var n := _no(arv, q, "pequeno", reg, "", _pequeno(rng, reg))
		_ligar(arv, prev, n)
		prev = n
	q += dir_f * 70.0
	var chaves: Array = REGIOES[reg]["chaves"]
	var c: Array = chaves[rng.randi() % chaves.size()]
	var idc := _no(arv, q, "chave", reg, c[0], c[1])
	arv["nos"][idc]["texto"] = c[2]
	_ligar(arv, prev, idc)


## Anel de 6–8 nós pequenos com um notável no centro.
static func _roda(arv: Dictionary, rng: RandomNumberGenerator, reg: String, centro: Vector2, entrada: int) -> void:
	var n := rng.randi_range(6, 8)
	var raio := 52.0
	var ids: Array[int] = []
	var giro: float = (arv["nos"][entrada]["pos"] - centro).angle()
	for i in n:
		var p := centro + Vector2.from_angle(giro + i * TAU / n) * raio
		ids.append(_no(arv, p, "pequeno", reg, "", _pequeno(rng, reg)))
	for i in n:
		_ligar(arv, ids[i], ids[(i + 1) % n])
	_ligar(arv, entrada, ids[0])
	var meio := _notavel(arv, rng, reg, centro)
	_ligar(arv, meio, ids[n / 2])


static func _notavel(arv: Dictionary, rng: RandomNumberGenerator, reg: String, p: Vector2) -> int:
	var lista: Array = REGIOES[reg]["notaveis"]
	var esc: Array = lista[rng.randi() % lista.size()]
	return _no(arv, p, "notavel", reg, esc[0], (esc[1] as Dictionary).duplicate())


static func _pequeno(rng: RandomNumberGenerator, reg: String) -> Dictionary:
	var lista: Array = REGIOES[reg]["pequenos"]
	return (lista[rng.randi() % lista.size()] as Dictionary).duplicate()


static func _no(arv: Dictionary, pos: Vector2, tipo: String, reg: String, nome: String, stats: Dictionary) -> int:
	var id: int = arv["nos"].size()
	arv["nos"].append({"id": id, "pos": pos * ESCALA, "tipo": tipo, "regiao": reg, "nome": nome, "stats": stats})
	arv["viz"][id] = []
	return id


static func _ligar(arv: Dictionary, a: int, b: int) -> void:
	if a == b or arv["viz"][a].has(b):
		return
	arv["arestas"].append([a, b])
	arv["viz"][a].append(b)
	arv["viz"][b].append(a)


## Um nó pode ser escolhido se for vizinho de um já escolhido.
static func disponivel(arv: Dictionary, alocados: Dictionary, id: int) -> bool:
	if alocados.has(id):
		return false
	for v: int in arv["viz"][id]:
		if alocados.has(v):
			return true
	return false


static func somar(arv: Dictionary, alocados: Dictionary) -> Dictionary:
	var total := {}
	for id: int in alocados:
		for k: String in arv["nos"][id]["stats"]:
			total[k] = total.get(k, 0.0) + arv["nos"][id]["stats"][k]
	return total


## Almas para o próximo ponto (cresce a cada ponto já gasto).
static func custo(alocados: Dictionary) -> int:
	var n := alocados.size() - 1
	return 4 + 2 * n


static func linhas(no: Dictionary) -> Array[String]:
	var lista: Array[String] = []
	for k: String in no["stats"]:
		var fmt: Array = NOMES.get(k, ["%+.1f " + k, 1.0])
		if fmt[0] == "":
			continue
		var v: float = no["stats"][k] * fmt[1]
		if "%+d" in fmt[0] or "%d" in fmt[0]:
			lista.append(fmt[0] % roundi(v))
		else:
			lista.append(fmt[0] % v)
	if no.has("texto"):
		lista.append(no["texto"])
	return lista


static func titulo(no: Dictionary) -> String:
	if no["nome"] != "":
		return no["nome"]
	var l := linhas(no)
	return l[0] if not l.is_empty() else "Passiva"
