class_name GeradorAndar
extends RefCounted
## Gera um andar da cratera a partir de uma seed: um grafo de salas numa grade.
##
## Cada sala é um Dictionary simples (pode virar JSON). É exatamente esse
## formato que a LLM local vai preencher/enriquecer depois:
##   id, grade (Vector2i), tipo, titulo, descricao, largura, profundidade (em
##   peças de 2 m), portas {"n","s","l","o" -> id ou -1}, semente,
##   inimigos [nomes], mortos [índices], corpos [{pos, itens}], visitada,
##   itens [itens de Itens.gerar(), com "pos" depois de postos], baus [{aberto, bonus}], andar

const DIRECOES := {"n": Vector2i(0, -1), "s": Vector2i(0, 1), "l": Vector2i(1, 0), "o": Vector2i(-1, 0)}
const OPOSTA := {"n": "s", "s": "n", "l": "o", "o": "l"}

## Tipos de sala: tamanho (min/max em peças de 2 m), inimigos possíveis e textos.
const TIPOS := {
	"entrada": {
		"titulo": "Poço de Descida", "larg": [6, 8], "prof": [6, 6], "inimigos": [],
		"textos": [
			"A corda balança lá em cima. A luz do céu mal chega até aqui.",
			"Marcas de botas antigas no gelo. Outros desceram antes de você.",
			"O frio aqui embaixo tem cheiro de pedra queimada.",
		],
	},
	"salao": {
		"titulo": "Salão dos Pilares", "larg": [9, 13], "prof": [8, 10],
		"inimigos": ["goblin_catador", "goblin_xama", "goblin_catador", "sentinela_selada", "mago_gelo"],
		"textos": [
			"Pilares sustentam um teto que você não consegue ver.",
			"Alguém acendeu esse braseiro há pouco tempo.",
			"Os ecos dos seus passos voltam diferentes.",
		],
	},
	"cripta": {
		"titulo": "Cripta Congelada", "larg": [8, 10], "prof": [8, 10],
		"inimigos": ["eco_perdido", "explorador_caido", "eco_perdido"],
		"textos": [
			"Sarcófagos com o selo dos vigias. Alguns estão abertos por dentro.",
			"As velas ainda queimam. Ninguém deveria estar aqui para acendê-las.",
			"Nomes riscados nas tampas. Nomes de exploradores.",
		],
	},
	"lago": {
		"titulo": "Salão Alagado", "larg": [9, 12], "prof": [8, 10],
		"inimigos": ["aranha_cristal", "rastejador_gelo", "rastejador_gelo"],
		"textos": [
			"A água aqui não congela. Algo lá embaixo mantém ela morna.",
			"Uma luz azul pisca no fundo dos tanques.",
			"Você ouve patas arranhando a pedra do outro lado da água.",
		],
	},
	"cristais": {
		"titulo": "Caverna de Cristal", "larg": [8, 12], "prof": [8, 10],
		"inimigos": ["aranha_cristal", "golem_gelo", "rastejador_gelo"],
		"textos": [
			"Os cristais zumbem baixinho quando você se aproxima.",
			"O gelo aqui cresce em formas que parecem querer alguma coisa.",
			"A luz dos cristais pulsa no ritmo do seu coração.",
		],
	},
	"ponte": {
		"titulo": "Ponte sobre o Abismo", "larg": [9, 12], "prof": [8, 10],
		"inimigos": ["olho_abismo", "acolito_meteoro"],
		"textos": [
			"Lá embaixo, uma luz vermelha respira devagar.",
			"O vento sobe do abismo. Ele é quente.",
			"Pedras caem no escuro e você nunca ouve o fim.",
		],
	},
	"corredor": {
		"titulo": "Galeria das Lâminas", "larg": [13, 17], "prof": [5, 6],
		"inimigos": ["goblin_catador", "sentinela_selada", "rastejador_gelo", "goblin_xama"],
		"textos": [
			"Um corredor comprido. O chão tem frestas demais para ser só chão.",
			"Manchas escuras nas placas. Alguém aprendeu do jeito difícil.",
			"Cada passo ecoa. Cada eco parece um clique.",
		],
	},
	"arena": {
		"titulo": "Arena dos Vigias", "larg": [12, 14], "prof": [10, 12],
		"inimigos": ["goblin_catador", "explorador_caido", "sentinela_selada", "goblin_xama", "mago_gelo", "aranha_cristal"],
		"textos": [
			"Arquibancadas de pedra em volta. Ninguém assiste. Ainda.",
			"O chão da arena está riscado por mil lutas.",
			"Os vigias treinavam aqui. Os que sobraram ainda treinam.",
		],
	},
	"tesouro": {
		"titulo": "Cofre Selado", "larg": [6, 8], "prof": [6, 8],
		"inimigos": ["sentinela_selada", "eco_perdido"],
		"textos": [
			"Baús. Muitos baús. E nenhum guarda à vista. Isso é pior.",
			"O cofre dos vigias. As placas do chão parecem novas demais.",
		],
	},
	"forja": {
		"titulo": "Forja Soterrada", "larg": [9, 12], "prof": [8, 10],
		"inimigos": ["golem_meteorito", "goblin_catador", "acolito_meteoro", "goblin_xama"],
		"textos": [
			"Canais de rocha derretida cortam o chão. O ar treme de calor.",
			"Bigornas abandonadas. O meteoro ainda alimenta as fornalhas.",
			"O gelo não chega aqui. Nada de bom chega aqui.",
		],
	},
	"secreta": {
		"titulo": "Câmara Esquecida", "larg": [5, 6], "prof": [5, 5], "inimigos": [],
		"textos": [
			"Ninguém entra aqui há séculos. O ar tem gosto de poeira e ouro.",
			"Uma sala murada por dentro. Alguém escondeu algo e nunca voltou.",
		],
	},
	"relicario": {
		"titulo": "Relicário", "larg": [6, 8], "prof": [6, 7], "inimigos": [],
		"textos": [
			"Velas acesas por ninguém. Baús que ninguém veio buscar.",
			"Um ossuário de oferendas. As almas aqui não brigam.",
			"Os vigias guardavam aqui o que tiravam dos mortos.",
		],
	},
	"acampamento": {
		"titulo": "Acampamento", "larg": [6, 8], "prof": [6, 6], "inimigos": [],
		"textos": [
			"Uma fogueira. Um rosto conhecido. Por um momento, o mundo pode esperar.",
			"O mercador conta moedas sem olhar para você.",
		],
	},
	"escada": {
		"titulo": "Câmara do Selo", "larg": [9, 10], "prof": [8, 9],
		"inimigos": ["golem_meteorito"],
		"textos": [
			"A porta selada pulsa. O próximo andar está do outro lado.",
			"Algo enorme vigia o selo. Ele não dorme.",
		],
	},
}

const SORTEAVEIS := ["salao", "salao", "cripta", "lago", "cristais", "ponte"]


static func gerar(seed: int, numero: int = 1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, numero])
	var total := rng.randi_range(12, 16) + mini(numero - 1, 4)
	var bioma := Biomas.de_andar(numero, seed)

	# 1. Crescimento aleatório numa grade (cada sala ocupa uma célula).
	var por_celula := {}
	var salas: Array[Dictionary] = []
	salas.append(_nova_sala(0, Vector2i.ZERO))
	por_celula[Vector2i.ZERO] = 0
	var tentativas := 0
	while salas.size() < total and tentativas < 500:
		tentativas += 1
		var base: Dictionary = salas[rng.randi() % salas.size()]
		var dir: String = DIRECOES.keys()[rng.randi() % 4]
		var cel: Vector2i = base["grade"] + DIRECOES[dir]
		if por_celula.has(cel):
			continue
		var nova := _nova_sala(salas.size(), cel)
		salas.append(nova)
		por_celula[cel] = nova["id"]
		_ligar(base, nova, dir)

	# 2. Alguns atalhos (laços) entre salas vizinhas.
	for i in rng.randi_range(1, 2):
		var a: Dictionary = salas[rng.randi() % salas.size()]
		for dir: String in DIRECOES:
			var cel: Vector2i = a["grade"] + DIRECOES[dir]
			if por_celula.has(cel) and a["portas"][dir] == -1:
				_ligar(a, salas[por_celula[cel]], dir)
				break

	# 3. Tipos: entrada na origem, escada na sala mais distante, um acampamento.
	var dist := _distancias(salas, 0)
	var escada := 0
	for s in salas:
		if dist[s["id"]] > dist[escada] and (s["portas"]["n"] == -1 or s["portas"]["o"] == -1):
			escada = s["id"]
	var meio := salas.filter(func(s): return s["id"] != 0 and s["id"] != escada and dist[s["id"]] >= 1)
	var acampamento: int = meio[rng.randi() % meio.size()]["id"] if not meio.is_empty() else -1

	for s in salas:
		var tipo := "entrada"
		if s["id"] == escada:
			tipo = "escada"
		elif s["id"] == acampamento:
			tipo = "acampamento"
		elif s["id"] != 0:
			var tipos: Array = bioma["salas"]
			tipo = tipos[rng.randi() % tipos.size()]
		_preencher(s, tipo, rng, seed, numero)
	_relicarios(salas, rng, seed, numero)
	_extras(salas, por_celula, rng, seed, numero, bioma)
	_espalhar_itens(salas, seed, numero)
	var patrulhas := _patrulhas(salas, rng, numero, bioma)

	return {"patrulhas": patrulhas, "elevadores": [],"seed": seed, "numero": numero, "salas": salas, "inicio": 0, "escada": escada,
		"bioma": bioma["id"], "nome": bioma["nome"]}


## Salas de recompensa sem inimigos: becos sem saída viram relicários
## (baús de almas e armas). 1 a 2 por andar.
static func _relicarios(salas: Array[Dictionary], rng: RandomNumberGenerator, seed: int, numero: int) -> void:
	var candidatas: Array = []
	for s in salas:
		if s["tipo"] in ["entrada", "escada", "acampamento"]:
			continue
		var portas := 0
		for d: String in DIRECOES:
			if s["portas"][d] != -1:
				portas += 1
		candidatas.append([portas, rng.randf(), s])
	candidatas.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var n := 1 + (1 if rng.randf() < 0.6 else 0)
	for i in mini(n, candidatas.size()):
		var s: Dictionary = candidatas[i][2]
		s["inimigos"] = []
		_preencher(s, "relicario", rng, seed, numero)
		s["baus"] = [
			{"aberto": false, "bonus": 2, "almas": 8 + 4 * numero},
			{"aberto": false, "bonus": 1, "so_armas": true},
		]
		if rng.randf() < 0.5:
			s["baus"].append({"aberto": false, "bonus": 1, "almas": 5 + 3 * numero, "gema": true})


## Essências que cada tipo de sala costuma ter.
const ESSENCIAS_POR_TIPO := {
	"salao": ["brasa_viva", "cristal_gelo", "fragmento_meteoro"],
	"cripta": ["lagrima_abismo", "lagrima_abismo", "brasa_viva"],
	"lago": ["cristal_gelo", "cristal_gelo", "lagrima_abismo"],
	"cristais": ["cristal_gelo", "cristal_gelo", "fragmento_meteoro"],
	"ponte": ["fragmento_meteoro", "brasa_viva", "brasa_viva"],
	"escada": ["fragmento_meteoro", "lagrima_abismo"],
	"corredor": ["brasa_viva", "fragmento_meteoro"],
	"arena": ["fragmento_meteoro", "lagrima_abismo", "brasa_viva"],
	"tesouro": ["lagrima_abismo", "cristal_gelo", "brasa_viva"],
	"forja": ["brasa_viva", "brasa_viva", "fragmento_meteoro"],
	"secreta": ["lagrima_abismo", "fragmento_meteoro", "brasa_viva", "cristal_gelo"],
	"relicario": ["lagrima_abismo", "fragmento_meteoro", "brasa_viva", "cristal_gelo"],
}


const COMUNS := ["salao", "cripta", "lago", "cristais", "ponte", "arena", "forja", "corredor"]


## Salas secretas, eventos, escuridão, gelo fino e elevador.
static func _extras(salas: Array[Dictionary], por_celula: Dictionary, rng: RandomNumberGenerator, seed: int, numero: int, bioma: Dictionary) -> void:
	# salas secretas atrás de paredes rachadas (só nas paredes altas: norte/oeste)
	var n_secretas := 1 + (1 if numero >= 3 else 0)
	var tentativas := 0
	while n_secretas > 0 and tentativas < 60:
		tentativas += 1
		var a: Dictionary = salas[rng.randi() % salas.size()]
		if a["tipo"] in ["entrada", "escada", "acampamento", "secreta"]:
			continue
		var dir: String = ["n", "o"][rng.randi() % 2]
		if a["portas"][dir] != -1:
			continue
		var cel: Vector2i = a["grade"] + DIRECOES[dir]
		if por_celula.has(cel):
			continue
		var b := _nova_sala(salas.size(), cel)
		salas.append(b)
		por_celula[cel] = b["id"]
		_ligar(a, b, dir)
		_preencher(b, "secreta", rng, seed, numero)
		a["secretas"] = {dir: true}
		b["secretas"] = {OPOSTA[dir]: true}
		b["segredo"] = true
		b["baus"].append({"aberto": false, "bonus": 3})
		n_secretas -= 1
	# eventos (no máximo 2 por andar)
	var eventos := 0
	for s in salas:
		if s["tipo"] in COMUNS and eventos < 2 and rng.randf() < 0.22:
			s["evento"] = ["altar", "fonte", "prisioneiro"][rng.randi() % 3]
			eventos += 1
	# escuridão (mais comum quanto mais fundo)
	for s in salas:
		if s["tipo"] in COMUNS and rng.randf() < minf(0.45, 0.16 + 0.07 * (numero - 1)):
			s["escuro"] = true
	# gelo fino: só onde há gelo
	if bioma["id"] in ["gelo", "cristal"]:
		for s in salas:
			if s["tipo"] in ["salao", "cripta", "cristais", "arena", "corredor", "lago"] and rng.randf() < 0.28:
				s["gelo_fino"] = rng.randi_range(2, 5)
	# elevador: na sala comum mais longe do acampamento
	var camp := -1
	for s in salas:
		if s["tipo"] == "acampamento":
			camp = s["id"]
	if camp >= 0:
		var dist := _distancias(salas, camp)
		var longe := -1
		for s in salas:
			if s["tipo"] in COMUNS and dist.has(s["id"]) and (longe == -1 or dist[s["id"]] > dist[longe]):
				longe = s["id"]
		if longe >= 0:
			salas[longe]["elevador"] = true
			salas[camp]["elevador"] = true


## Patrulhas: grupos que andam de sala em sala (com lanternas).
static func _patrulhas(salas: Array[Dictionary], rng: RandomNumberGenerator, numero: int, bioma: Dictionary) -> Array:
	var lista: Array = []
	var pool: Array = bioma["inimigos"].duplicate()
	if pool.is_empty():
		pool = ["goblin_catador", "sentinela_selada", "goblin_catador", "explorador_caido"]
	var possiveis := salas.filter(func(s): return s["tipo"] in COMUNS)
	for i in 1 + (1 if numero >= 3 else 0):
		if possiveis.is_empty():
			break
		var s: Dictionary = possiveis[rng.randi() % possiveis.size()]
		var nomes: Array = []
		for k in rng.randi_range(2, 3):
			nomes.append(pool[rng.randi() % pool.size()])
		lista.append({"sala": s["id"], "nomes": nomes, "t": rng.randf_range(18.0, 30.0)})
	return lista


## Itens no chão e baús (RNG próprio: não mexe no resto do layout).
## Mínimo de 3 itens por andar; a sala do guardião sempre tem um baú.
static func _espalhar_itens(salas: Array[Dictionary], seed: int, numero: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, numero, "itens"])
	var candidatas: Array[Dictionary] = []
	for s in salas:
		if not ESSENCIAS_POR_TIPO.has(s["tipo"]):
			continue
		candidatas.append(s)
		var qtd := (1 if rng.randf() < 0.6 else 0) + (1 if rng.randf() < 0.25 else 0)
		for i in qtd:
			s["itens"].append(_item_da_sala(rng, s, numero))
		if s["tipo"] == "escada" or s["tipo"] == "arena":
			s["baus"].append({"aberto": false, "bonus": 2})
		elif s["tipo"] == "tesouro":
			s["baus"].append({"aberto": false, "bonus": 2})
			s["baus"].append({"aberto": false, "bonus": 1})
			if rng.randf() < 0.5:
				s["baus"].append({"aberto": false, "bonus": 1})
		elif rng.randf() < 0.3:
			s["baus"].append({"aberto": false, "bonus": 1})
	# mímicos: baús que mordem (mais comuns no cofre; nunca na câmara do selo)
	for s in salas:
		if s["tipo"] in ["escada", "relicario"]:
			continue
		for b: Dictionary in s["baus"]:
			if rng.randf() < (0.35 if s["tipo"] == "tesouro" else 0.1):
				b["mimico"] = true
	var total := 0
	for s in salas:
		total += s["itens"].size()
	while total < 3 and not candidatas.is_empty():
		var s: Dictionary = candidatas[rng.randi() % candidatas.size()]
		s["itens"].append(_item_da_sala(rng, s, numero))
		total += 1


static func _item_da_sala(rng: RandomNumberGenerator, s: Dictionary, numero: int) -> Dictionary:
	if rng.randf() < 0.35:
		var opcoes: Array = ESSENCIAS_POR_TIPO[s["tipo"]]
		return Itens.gerar(rng, numero, 0, opcoes[rng.randi() % opcoes.size()])
	return Itens.gerar(rng, numero)


static func _nova_sala(id: int, grade: Vector2i) -> Dictionary:
	return {
		"id": id, "grade": grade, "tipo": "", "titulo": "", "descricao": "",
		"largura": 4, "profundidade": 4,
		"portas": {"n": -1, "s": -1, "l": -1, "o": -1},
		"semente": 0, "inimigos": [], "mortos": [], "corpos": [], "itens": [], "baus": [], "andar": 1, "visitada": false,
	}


static func _ligar(a: Dictionary, b: Dictionary, dir: String) -> void:
	a["portas"][dir] = b["id"]
	b["portas"][OPOSTA[dir]] = a["id"]


static func _distancias(salas: Array[Dictionary], origem: int) -> Dictionary:
	var dist := {origem: 0}
	var fila := [origem]
	while not fila.is_empty():
		var atual: int = fila.pop_front()
		for dir: String in DIRECOES:
			var viz: int = salas[atual]["portas"][dir]
			if viz != -1 and not dist.has(viz):
				dist[viz] = dist[atual] + 1
				fila.append(viz)
	return dist


static func _preencher(s: Dictionary, tipo: String, rng: RandomNumberGenerator, seed: int, numero: int) -> void:
	var t: Dictionary = TIPOS[tipo]
	s["tipo"] = tipo
	s["titulo"] = t["titulo"]
	s["descricao"] = t["textos"][rng.randi() % t["textos"].size()]
	s["largura"] = rng.randi_range(t["larg"][0], t["larg"][1])
	s["profundidade"] = rng.randi_range(t["prof"][0], t["prof"][1])
	s["semente"] = hash([seed, numero, s["id"]])
	s["andar"] = numero
	var bioma := Biomas.de_andar(numero, seed)
	s["bioma"] = bioma["id"]
	var possiveis: Array = t["inimigos"].duplicate()
	if not possiveis.is_empty() and tipo != "escada":
		# o bioma manda: só os bichos dele (os genéricos da sala ficam de reserva)
		if not bioma["inimigos"].is_empty():
			possiveis = bioma["inimigos"].duplicate()
	if not possiveis.is_empty():
		var area: int = s["largura"] * s["profundidade"]
		var qtd := rng.randi_range(1, 3) + int(area / 30.0) + (numero - 1) / 2
		match tipo:
			"escada": qtd = 1 + (1 if numero >= 3 else 0)
			"arena": qtd += 2
			"tesouro": qtd = mini(qtd, 2)
		qtd = clampi(qtd, 1, 7)
		for i in qtd:
			if tipo == "escada":
				# o chefe do bioma guarda o selo (índice 0); a partir do 3º andar, com um guarda
				var guardas: Array = bioma["inimigos"] if not bioma["inimigos"].is_empty() else possiveis
				s["inimigos"].append(bioma["chefe"] if i == 0 else guardas[rng.randi() % guardas.size()])
			else:
				s["inimigos"].append(possiveis[rng.randi() % possiveis.size()])
	s["elite"] = tipo == "arena"
	# armadilhas: muitas em galerias e cofres, algumas no resto
	var n_arm := 0
	match tipo:
		"corredor": n_arm = rng.randi_range(4, 7)
		"tesouro": n_arm = rng.randi_range(3, 5)
		"forja": n_arm = rng.randi_range(2, 4)
		"entrada", "acampamento", "escada", "relicario": n_arm = 0
		_: n_arm = rng.randi_range(0, 2) + (1 if numero >= 2 and rng.randf() < 0.5 else 0)
	s["armadilhas_n"] = n_arm
