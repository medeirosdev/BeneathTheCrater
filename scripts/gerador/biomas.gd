class_name Biomas
extends RefCounted
## Cada andar da cratera é um bioma: cor da pedra, luz, névoa, armadilhas,
## inimigos que aparecem mais e tipos de sala. Depois do último, volta ao
## primeiro (mais fundo = inimigos mais fortes, ver IAInimigos.iniciar).

const LISTA := [
	{
		"id": "gelo", "nome": "Gelo Raso", "chefe": "golem_meteorito", "sub": "Onde o frio guardou os primeiros mortos.",
		"tinta": Color(0.6, 0.75, 0.95, 0.0), "tocha": Color("#ff9a45"),
		"ambiente": Color("#5a6f8f"), "nevoa": Color("#8899b0"), "fundo": Color("#05070a"),
		"armadilhas": ["espinhos", "espinhos", "jato"],
		"inimigos": [],
		"salas": ["salao", "salao", "cripta", "lago", "cristais", "ponte", "corredor", "arena", "tesouro"],
	},
	{
		"id": "brasa", "nome": "Minas de Brasa", "chefe": "forjador_brasa", "sub": "O meteoro ainda queima embaixo da pedra.",
		"tinta": Color(1.0, 0.5, 0.3, 0.38), "tocha": Color("#ff6a2a"),
		"ambiente": Color("#7a4636"), "nevoa": Color("#a0624a"), "fundo": Color("#0a0503"),
		"armadilhas": ["jato", "jato", "espinhos"],
		"inimigos": ["goblin_xama", "acolito_meteoro", "golem_meteorito", "goblin_catador"],
		"salas": ["salao", "forja", "forja", "ponte", "corredor", "arena", "tesouro", "cripta"],
	},
	{
		"id": "cristal", "nome": "Jardim de Cristal", "chefe": "rainha_cristal", "sub": "O gelo aqui cresce como se pensasse.",
		"tinta": Color(0.45, 0.8, 1.0, 0.42), "tocha": Color("#7fd8ff"),
		"ambiente": Color("#45679e"), "nevoa": Color("#7aa8d8"), "fundo": Color("#03060b"),
		"armadilhas": ["espinhos", "jato"],
		"inimigos": ["mago_gelo", "aranha_cristal", "golem_gelo", "rastejador_gelo"],
		"salas": ["cristais", "cristais", "lago", "lago", "salao", "corredor", "arena", "tesouro"],
	},
	{
		"id": "abismo", "nome": "Garganta do Abismo", "chefe": "coisa_abismo", "sub": "Lá embaixo, algo respira.",
		"tinta": Color(0.62, 0.35, 1.0, 0.42), "tocha": Color("#b06aff"),
		"ambiente": Color("#4a3a6c"), "nevoa": Color("#6a4a92"), "fundo": Color("#060309"),
		"armadilhas": ["jato", "espinhos"],
		"inimigos": ["olho_abismo", "eco_perdido", "explorador_caido", "acolito_meteoro"],
		"salas": ["ponte", "ponte", "cripta", "cripta", "arena", "corredor", "forja", "tesouro"],
	},
]


static func de_andar(numero: int) -> Dictionary:
	return LISTA[(maxi(1, numero) - 1) % LISTA.size()]


static func por_id(id: String) -> Dictionary:
	for b: Dictionary in LISTA:
		if b["id"] == id:
			return b
	return LISTA[0]
