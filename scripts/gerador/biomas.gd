class_name Biomas
extends RefCounted
## A cratera desce em camadas; cada andar sorteia (pela seed) um dos biomas da
## sua camada. Depois da última camada pronta, volta à primeira (mais fundo =
## inimigos mais fortes, ver IAInimigos.iniciar).
## Referência: ideias/biomas_inimigos_bosses.md
##
## "decor": enfeites espalhados pelas salas (ModelosVoxel.obter).
## "zonas": dinâmica do andar dentro das salas (ver Sala._zonas):
##   esporos   nuvens que drenam fôlego
##   rasa      água rasa que deixa lento e faz barulho
##   holofote  feixe que varre a sala e acorda todo mundo se te achar
##   goteira   estalactites que caem onde o gelo pinga

const LISTA := [
	# --- Camada 1 · Anéis Superiores ------------------------------------------
	{
		"id": "gelo", "camada": 1, "nome": "Anel da Escarcha", "chefe": "carcereiro",
		"sub": "Galerias dos primeiros vigias. O frio guardou os mortos.",
		"tinta": Color(0.6, 0.75, 0.95, 0.0), "tocha": Color("#ff9a45"),
		"ambiente": Color("#4a6080"), "nevoa": Color("#7a8ca8"), "fundo": Color("#04070b"),
		"armadilhas": ["espinhos", "espinhos", "jato"],
		"inimigos": ["vigia_congelado", "cao_geada", "cao_geada", "carregador_corrente", "goblin_catador", "goblin_xama"],
		"salas": ["salao", "salao", "cripta", "lago", "cristais", "ponte", "corredor", "arena", "tesouro"],
		"decor": ["lanterna_apagada", "viga", "ossos"],
		"zonas": ["goteira"],
	},
	{
		"id": "ossuario", "camada": 1, "nome": "Ossuário Submerso", "chefe": "leviata_cisterna",
		"sub": "Cisternas negras. Alguma coisa nada entre os ossos.",
		"tinta": Color(0.25, 0.7, 0.65, 0.34), "tocha": Color("#5ae8c8"),
		"ambiente": Color("#2a5a5a"), "nevoa": Color("#3a7a74"), "fundo": Color("#020607"),
		"armadilhas": ["espinhos", "jato"],
		"inimigos": ["afogado_escafandro", "sanguessuga_lanterna", "sanguessuga_lanterna", "sacerdote_mare", "eco_perdido"],
		"salas": ["lago", "lago", "lago", "cripta", "cripta", "salao", "corredor", "arena", "tesouro"],
		"decor": ["musgo", "musgo", "ossos", "lanterna_apagada"],
		"zonas": ["rasa"],
	},
	# --- Camada 2 · Cavernas Médias --------------------------------------------
	{
		"id": "floresta", "camada": 2, "nome": "Floresta Pálida", "chefe": "mae_palida",
		"sub": "Micélio do subsolo. Tudo aqui cresceu no escuro.",
		"tinta": Color(0.75, 0.7, 0.9, 0.3), "tocha": Color("#c9a8ff"),
		"ambiente": Color("#4a4a62"), "nevoa": Color("#6a6488"), "fundo": Color("#050408"),
		"armadilhas": ["espinhos"],
		"inimigos": ["hospedeiro_esporulado", "louva_deus_raiz", "bolha_mae", "besouro_cova"],
		"salas": ["salao", "salao", "cripta", "arena", "corredor", "lago", "tesouro", "cristais"],
		"decor": ["cogumelo_gigante", "cogumelos", "cogumelos", "raizes"],
		"zonas": ["esporos"],
	},
	{
		"id": "brasa", "camada": 2, "nome": "Minas de Brasa", "chefe": "forjador_brasa",
		"sub": "Veios do impacto. O meteoro ainda queima embaixo da pedra.",
		"tinta": Color(1.0, 0.5, 0.3, 0.38), "tocha": Color("#ff6a2a"),
		"ambiente": Color("#7a4636"), "nevoa": Color("#a0624a"), "fundo": Color("#0a0503"),
		"armadilhas": ["jato", "jato", "espinhos"],
		"inimigos": ["fundidor_cego", "rato_escoria", "rato_escoria", "automato_britadeira", "goblin_xama"],
		"salas": ["salao", "forja", "forja", "ponte", "corredor", "arena", "tesouro", "cripta"],
		"decor": ["barril", "trilho", "viga"],
		"zonas": [],
	},
	{
		"id": "maquinas", "camada": 2, "nome": "Poço das Máquinas", "chefe": "protocolo_selo_zero",
		"sub": "Estação de monitoramento. Os holofotes ainda giram sozinhos.",
		"tinta": Color(0.6, 0.65, 0.6, 0.28), "tocha": Color("#ffd27a"),
		"ambiente": Color("#3e4a44"), "nevoa": Color("#5a6660"), "fundo": Color("#040605"),
		"armadilhas": ["jato", "espinhos", "jato"],
		"inimigos": ["drone_holofote", "soldador_corrompido", "torreta_aranha", "operario_sombra"],
		"salas": ["corredor", "corredor", "salao", "salao", "arena", "tesouro", "cripta"],
		"decor": ["console", "canos", "barril"],
		"zonas": ["holofote"],
	},
	# --- Camada 3 · Profundezas Antigas -----------------------------------------
	{
		"id": "cristal", "camada": 3, "nome": "Jardim de Sal e Cristal", "chefe": "rainha_cristal",
		"sub": "Cavernas prismáticas. O gelo aqui cresce como se pensasse.",
		"tinta": Color(0.45, 0.8, 1.0, 0.42), "tocha": Color("#7fd8ff"),
		"ambiente": Color("#45679e"), "nevoa": Color("#7aa8d8"), "fundo": Color("#03060b"),
		"armadilhas": ["espinhos", "jato"],
		"inimigos": ["mago_gelo", "aranha_cristal", "golem_gelo", "rastejador_gelo"],
		"salas": ["cristais", "cristais", "lago", "lago", "salao", "corredor", "arena", "tesouro"],
		"decor": [],
		"zonas": [],
	},
	{
		"id": "abismo", "camada": 3, "nome": "Abismo de Cinza", "chefe": "coisa_abismo",
		"sub": "Pontes suspensas. Lá embaixo, algo respira.",
		"tinta": Color(0.62, 0.35, 1.0, 0.42), "tocha": Color("#b06aff"),
		"ambiente": Color("#4a3a6c"), "nevoa": Color("#6a4a92"), "fundo": Color("#060309"),
		"armadilhas": ["jato", "espinhos"],
		"inimigos": ["olho_abismo", "eco_perdido", "explorador_caido", "acolito_meteoro"],
		"salas": ["ponte", "ponte", "cripta", "cripta", "arena", "corredor", "forja", "tesouro"],
		"decor": [],
		"zonas": [],
	},
]

const CAMADAS := 3
## Testes: força um bioma em todos os andares (--bioma=id).
static var forcado := ""


static func camada_do_andar(numero: int) -> int:
	return (maxi(1, numero) - 1) % CAMADAS + 1


## Bioma do andar: sorteado entre os da camada, estável para a mesma seed.
static func de_andar(numero: int, seed := 0) -> Dictionary:
	if forcado != "":
		return por_id(forcado)
	var camada := camada_do_andar(numero)
	var opcoes := LISTA.filter(func(b): return b["camada"] == camada)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("bioma:%d:%d" % [seed, numero])
	rng.randi()
	return opcoes[rng.randi_range(0, opcoes.size() - 1)]


static func por_id(id: String) -> Dictionary:
	for b: Dictionary in LISTA:
		if b["id"] == id:
			return b
	return LISTA[0]
