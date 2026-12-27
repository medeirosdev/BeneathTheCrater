class_name Itens
extends RefCounted
## Catálogo e gerador de itens. Um item é um Dictionary (JSON-friendly, para a
## LLM poder criar itens únicos mais tarde):
##   base, categoria, material, raridade (0..4), nome, afixos, stats{}, preco, texto
##
## Categorias:
##   arma     -> na MÃO (golpe próprio: corte, estocada, flecha...) ou dentro da
##               bolsa, somando dano ao golpe de bolsa
##   essencia -> vai dentro da bolsa e dá elemento ao golpe
##   bolsa    -> equipada: capacidade e peso do golpe
##   capacete -> equipado: luz, defesa, vida
##   amuleto  -> equipado: efeitos variados
##   consumivel -> vai no CINTO (teclas 1, 2, 3); tem cargas e some ao acabar
##
## Combinações: 25 bases x 8 materiais x 12 prefixos x 12 sufixos x 5 raridades,
## mais os lendários únicos.

const RARIDADES := [
	{"nome": "Comum", "cor": Color("#b8bcc4"), "afixos": 0, "mult": 1.0, "peso": 60.0, "preco": Vector2i(4, 18)},
	{"nome": "Incomum", "cor": Color("#5fe35f"), "afixos": 1, "mult": 1.25, "peso": 26.0, "preco": Vector2i(18, 60)},
	{"nome": "Raro", "cor": Color("#4aa8ff"), "afixos": 2, "mult": 1.55, "peso": 10.0, "preco": Vector2i(60, 180)},
	{"nome": "Épico", "cor": Color("#c060ff"), "afixos": 3, "mult": 1.9, "peso": 3.2, "preco": Vector2i(180, 450)},
	{"nome": "Lendário", "cor": Color("#ff9a1f"), "afixos": 3, "mult": 2.4, "peso": 0.8, "preco": Vector2i(450, 950)},
]

const STATS_NOMES := {
	"dano": "dano", "fogo": "Fogo", "gelo": "Gelo", "meteoro": "Meteoro", "abismo": "Abismo",
	"vida": "vida máx.", "defesa": "defesa", "luz": "luz", "capacidade": "espaços na bolsa",
	"velocidade": "velocidade", "ataque": "vel. de ataque", "alcance": "alcance",
	"critico": "crítico", "roubo": "roubo de vida",
	"bloqueio": "postura poupada na guarda", "aparo": "janela de aparo",
}
## Stats em fração (mostrados como %).
const PERCENTUAIS := ["velocidade", "ataque", "critico", "roubo", "bloqueio", "aparo"]

## g = gênero (m/f) para concordar os adjetivos.
const BASES := {
	# Armas
	"espada": {"nome": "Espada", "g": "f", "cat": "arma", "stats": {"dano": 2.0}},
	"adaga": {"nome": "Adaga", "g": "f", "cat": "arma", "stats": {"dano": 1.0, "critico": 0.1, "ataque": 0.1}},
	"machado": {"nome": "Machado", "g": "m", "cat": "arma", "stats": {"dano": 3.0, "ataque": -0.08}},
	"martelo": {"nome": "Martelo", "g": "m", "cat": "arma", "stats": {"dano": 3.0, "ataque": -0.12, "meteoro": 0.5}},
	"lanca": {"nome": "Lança", "g": "f", "cat": "arma", "stats": {"dano": 2.0, "alcance": 0.5}},
	"foice": {"nome": "Foice", "g": "f", "cat": "arma", "stats": {"dano": 2.0, "alcance": 0.3, "roubo": 0.06}},
	"picareta": {"nome": "Picareta", "g": "f", "cat": "arma", "stats": {"dano": 2.0, "critico": 0.05}},
	"cajado": {"nome": "Cajado", "g": "m", "cat": "arma", "stats": {"dano": 1.0, "fogo": 0.5, "gelo": 0.5}},
	"maca": {"nome": "Maça", "g": "f", "cat": "arma", "stats": {"dano": 2.0, "critico": 0.08}},
	"arco": {"nome": "Arco", "g": "m", "cat": "arma", "stats": {"dano": 1.5, "alcance": 1.0}},
	"montante": {"nome": "Montante", "g": "m", "cat": "arma", "duas_maos": true, "stats": {"dano": 4.0, "alcance": 0.5, "ataque": -0.15}, "texto": "Duas mãos: golpes largos e lentos. Não dá para beber no meio do combo."},
	"marreta": {"nome": "Marreta", "g": "f", "cat": "arma", "duas_maos": true, "stats": {"dano": 5.0, "ataque": -0.25, "meteoro": 0.5}, "texto": "Duas mãos: esmaga a postura. Não dá para beber no meio do combo."},
	"cimitarra": {"nome": "Cimitarra", "g": "f", "cat": "arma", "stats": {"dano": 2.0, "critico": 0.08, "ataque": 0.06}, "texto": "Curva e rápida: cortes largos que encadeiam."},
	"tridente": {"nome": "Tridente", "g": "m", "cat": "arma", "stats": {"dano": 2.0, "alcance": 0.7}, "texto": "Três pontas, três estocadas seguidas, de longe."},
	"mangual": {"nome": "Mangual", "g": "m", "cat": "arma", "stats": {"dano": 3.0, "ataque": -0.1}, "texto": "A bola gira na corrente e acerta tudo em volta."},
	"garras": {"nome": "Garras", "g": "f", "cat": "arma", "stats": {"dano": 1.0, "ataque": 0.22, "roubo": 0.04}, "texto": "Golpes curtos e muito rápidos. Fazem sangrar vida de volta."},
	"besta": {"nome": "Besta", "g": "f", "cat": "arma", "stats": {"dano": 3.0, "alcance": 1.0, "ataque": -0.1}, "texto": "Lenta para recarregar. O virote atravessa todo mundo."},
	# Escudos (outra mão: só com arma de uma mão ou com a bolsa)
	"broquel": {"nome": "Broquel", "g": "m", "cat": "escudo", "stats": {"bloqueio": 0.3, "aparo": 0.35}, "texto": "Pequeno e rápido: alarga muito a janela de aparo."},
	"escudo_redondo": {"nome": "Escudo Redondo", "g": "m", "cat": "escudo", "stats": {"bloqueio": 0.45, "aparo": 0.12, "defesa": 1.0}, "texto": "Madeira com aro de metal. Segura quase tudo."},
	"pavese": {"nome": "Pavês", "g": "m", "cat": "escudo", "stats": {"bloqueio": 0.6, "defesa": 2.0, "velocidade": -0.06}, "bloqueia_perigo": true, "texto": "Um muro portátil: na guarda, segura até golpes vermelhos (metade do dano passa)."},
	# Essências (elemento puro)
	"brasa_viva": {"nome": "Brasa Viva", "g": "f", "cat": "essencia", "stats": {"fogo": 1.0}, "texto": "Ainda quente depois de séculos no gelo."},
	"cristal_gelo": {"nome": "Cristal de Gelo", "g": "m", "cat": "essencia", "stats": {"gelo": 1.0}, "texto": "Frio que morde através da luva."},
	"fragmento_meteoro": {"nome": "Fragmento de Meteoro", "g": "m", "cat": "essencia", "stats": {"meteoro": 1.0}, "texto": "Um pedaço do que matou metade do mundo."},
	"lagrima_abismo": {"nome": "Lágrima do Abismo", "g": "f", "cat": "essencia", "stats": {"abismo": 1.0}, "texto": "Pulsa. Parece estar com fome."},
	# Gemas elementais (fundidas na arma da mão, sentado numa fogueira)
	"gema_fogo": {"nome": "Gema de Fogo", "g": "f", "cat": "gema", "stats": {}, "elemento": "fogo"},
	"gema_agua": {"nome": "Gema de Água", "g": "f", "cat": "gema", "stats": {}, "elemento": "agua"},
	"gema_raio": {"nome": "Gema de Raio", "g": "f", "cat": "gema", "stats": {}, "elemento": "raio"},
	"gema_antivida": {"nome": "Gema Antivida", "g": "f", "cat": "gema", "stats": {}, "elemento": "antivida"},
	"gema_arcano": {"nome": "Gema Arcana", "g": "f", "cat": "gema", "stats": {}, "elemento": "arcano"},
	# Bolsas
	"saco_lona": {"nome": "Saco de Lona", "g": "m", "cat": "bolsa", "stats": {"capacidade": 4.0}},
	"bolsa_couro": {"nome": "Bolsa de Couro", "g": "f", "cat": "bolsa", "stats": {"capacidade": 5.0, "dano": 0.5}},
	"mochila": {"nome": "Mochila Reforçada", "g": "f", "cat": "bolsa", "stats": {"capacidade": 6.0, "dano": 1.0, "velocidade": -0.05}},
	"alforje": {"nome": "Alforje", "g": "m", "cat": "bolsa", "stats": {"capacidade": 7.0, "dano": 1.0, "ataque": -0.08}},
	"bandoleira": {"nome": "Bandoleira", "g": "f", "cat": "bolsa", "stats": {"capacidade": 5.0, "velocidade": 0.06}},
	# Capacetes
	"capacete_minerador": {"nome": "Capacete de Minerador", "g": "m", "cat": "capacete", "stats": {"luz": 2.0, "defesa": 1.0}},
	"elmo": {"nome": "Elmo", "g": "m", "cat": "capacete", "stats": {"defesa": 2.0}},
	"capuz_peles": {"nome": "Capuz de Peles", "g": "m", "cat": "capacete", "stats": {"vida": 2.0, "gelo": 0.5}},
	"mascara_visor": {"nome": "Máscara de Visor", "g": "f", "cat": "capacete", "stats": {"critico": 0.08, "luz": 1.0}},
	"elmo_chifres": {"nome": "Elmo de Chifres", "g": "m", "cat": "capacete", "stats": {"dano": 1.0, "defesa": 1.0}},
	"capuz_sombrio": {"nome": "Capuz Sombrio", "g": "m", "cat": "capacete", "stats": {"critico": 0.06, "velocidade": 0.05}, "texto": "Abafa os passos de quem o veste."},
	# Amuletos
	"amuleto": {"nome": "Amuleto", "g": "m", "cat": "amuleto", "stats": {"vida": 1.0}},
	"talisma": {"nome": "Talismã", "g": "m", "cat": "amuleto", "stats": {"defesa": 1.0}},
	"medalhao": {"nome": "Medalhão", "g": "m", "cat": "amuleto", "stats": {"critico": 0.05}},
	"anel": {"nome": "Anel", "g": "m", "cat": "amuleto", "stats": {"ataque": 0.06}},
	"presa": {"nome": "Presa", "g": "f", "cat": "amuleto", "stats": {"roubo": 0.06}},
	"bussola": {"nome": "Bússola", "g": "f", "cat": "amuleto", "stats": {"luz": 1.0, "alcance": 0.2}, "texto": "A agulha treme perto de paredes ocas."},
	# Consumíveis (cinto): "cargas" = quantos usos; "uso" = o que faz no jogo
	"bomba_gelo": {"nome": "Bomba de Gelo", "g": "f", "cat": "consumivel", "cargas": 2, "preco": 26, "uso": "arremesso", "stats": {}, "texto": "Arremesse no mouse: congela tudo num raio de 2 m."},
	"bomba_brasa": {"nome": "Bomba de Brasa", "g": "f", "cat": "consumivel", "cargas": 2, "preco": 26, "uso": "arremesso", "stats": {}, "texto": "Arremesse no mouse: explode em chamas que queimam."},
	"facas": {"nome": "Facas de Arremesso", "g": "f", "cat": "consumivel", "cargas": 6, "preco": 18, "uso": "tiro", "stats": {}, "texto": "Rápidas: interrompem magos e atiradores de longe."},
	"oleo_brasa": {"nome": "Óleo de Brasa", "g": "m", "cat": "consumivel", "cargas": 1, "preco": 30, "uso": "buff", "stats": {}, "texto": "Unta a arma e a bolsa: golpes queimam por 25 s."},
	"pedra_amolar": {"nome": "Pedra de Amolar", "g": "f", "cat": "consumivel", "cargas": 1, "preco": 28, "uso": "buff", "stats": {}, "texto": "+50% de dano e de postura por 20 s."},
	"tonico_ferro": {"nome": "Tônico de Ferro", "g": "m", "cat": "consumivel", "cargas": 1, "preco": 34, "uso": "buff", "stats": {}, "texto": "Metade do dano recebido por 15 s."},
	"po_eco": {"nome": "Pó de Eco", "g": "m", "cat": "consumivel", "cargas": 1, "preco": 24, "uso": "buff", "stats": {}, "texto": "Uma nuvem: os inimigos perdem você de vista."},
	"sinalizador": {"nome": "Sinalizador", "g": "m", "cat": "consumivel", "cargas": 1, "preco": 16, "uso": "buff", "stats": {}, "texto": "Ilumina a sala inteira por 60 s (escuro e nevasca)."},
	"bandagem": {"nome": "Bandagem", "g": "f", "cat": "consumivel", "cargas": 2, "preco": 20, "uso": "buff", "stats": {}, "texto": "Cura 3 de vida aos poucos, sem gastar frasco."},
	"sinal_grudento": {"nome": "Sinalizador Grudento", "g": "m", "cat": "consumivel", "cargas": 2, "preco": 18, "uso": "arremesso", "stats": {}, "texto": "Arremesse: gruda na parede ou num bicho e brilha por 45 s."},
	"cristal_luz": {"nome": "Cristal de Luz", "g": "m", "cat": "consumivel", "cargas": 1, "preco": 15, "uso": "buff", "stats": {}, "texto": "Quebre no capacete: enche o combustível do farol."},
	"isca": {"nome": "Isca de Carne", "g": "f", "cat": "consumivel", "cargas": 1, "preco": 14, "uso": "arremesso", "stats": {}, "texto": "Arremesse: os bichos correm até ela por 6 s."},
}

## Gemas: o que cada elemento faz na arma (por nível, até III).
const GEMAS := {
	"fogo": {"nome": "Fogo", "cor": Color("#ff7a1f"), "efeito": "golpes queimam"},
	"agua": {"nome": "Água", "cor": Color("#3ad8e8"), "efeito": "encharca: deixa lento e quebra mais postura"},
	"raio": {"nome": "Raio", "cor": Color("#9fd8ff"), "efeito": "o golpe salta para um inimigo perto"},
	"antivida": {"nome": "Antivida", "cor": Color("#7aff9a"), "efeito": "rouba vida a cada golpe"},
	"arcano": {"nome": "Arcano", "cor": Color("#c070ff"), "efeito": "chance de golpe crítico (dano dobrado)"},
}
const NIVEL_MAX_GEMA := 3

## Materiais de armas, capacetes e amuletos (tier pela profundidade).
const MATERIAIS := {
	"ferro_velho": {"nome": "Ferro Velho", "cor": Color("#7a5e4e"), "mult": 0.8, "tier": 0, "stats": {}},
	"ferro": {"nome": "Ferro", "cor": Color("#8a9099"), "mult": 1.0, "tier": 0, "stats": {}},
	"aco": {"nome": "Aço", "cor": Color("#c3ccd6"), "mult": 1.2, "tier": 1, "stats": {}},
	"prata": {"nome": "Prata", "cor": Color("#eef3ff"), "mult": 1.35, "tier": 1, "stats": {"critico": 0.03}},
	"gelo_eterno": {"nome": "Gelo Eterno", "cor": Color("#8fe3ff"), "mult": 1.45, "tier": 2, "stats": {"gelo": 1.0}, "brilho": 0.8},
	"obsidiana": {"nome": "Obsidiana", "cor": Color("#2a2433"), "mult": 1.55, "tier": 2, "stats": {"critico": 0.06}},
	"meteorito": {"nome": "Meteorito", "cor": Color("#3a2424"), "mult": 1.75, "tier": 3, "stats": {"meteoro": 1.0}, "brilho": 0.6},
	"osso_abismo": {"nome": "Osso do Abismo", "cor": Color("#d8cde8"), "mult": 1.9, "tier": 3, "stats": {"abismo": 1.0}, "brilho": 0.5},
}
## Materiais de bolsas.
const TECIDOS := {
	"lona": {"nome": "Lona", "cor": Color("#34444f"), "mult": 0.9, "tier": 0, "stats": {}},
	"couro": {"nome": "Couro", "cor": Color("#6b4429"), "mult": 1.0, "tier": 0, "stats": {}},
	"peles": {"nome": "Peles", "cor": Color("#d8d0bd"), "mult": 1.2, "tier": 1, "stats": {"vida": 1.0}},
	"seda_aranha": {"nome": "Seda de Aranha", "cor": Color("#c9d6e8"), "mult": 1.4, "tier": 2, "stats": {"velocidade": 0.05}},
	"escamas": {"nome": "Escamas de Rastejador", "cor": Color("#3d6f78"), "mult": 1.6, "tier": 3, "stats": {"defesa": 1.0}},
}

## Adjetivos: [masculino, feminino, stats].
const PREFIXOS := {
	"flamejante": ["Flamejante", "Flamejante", {"fogo": 1.0}],
	"glacial": ["Glacial", "Glacial", {"gelo": 1.0}],
	"incandescente": ["Incandescente", "Incandescente", {"meteoro": 1.0}],
	"sombrio": ["Sombrio", "Sombria", {"abismo": 1.0}],
	"faminto": ["Faminto", "Faminta", {"roubo": 0.08}],
	"pesado": ["Pesado", "Pesada", {"dano": 1.0, "ataque": -0.05}],
	"ligeiro": ["Ligeiro", "Ligeira", {"ataque": 0.1}],
	"afiado": ["Afiado", "Afiada", {"critico": 0.07}],
	"reforcado": ["Reforçado", "Reforçada", {"defesa": 1.0}],
	"ancestral": ["Ancestral", "Ancestral", {"vida": 2.0}],
	"luminoso": ["Luminoso", "Luminosa", {"luz": 1.5}],
	"veloz": ["Veloz", "Veloz", {"velocidade": 0.08}],
}
const SUFIXOS := {
	"explorador": ["do Explorador", {"vida": 2.0}],
	"cratera": ["da Cratera", {"meteoro": 1.0}],
	"inverno": ["do Inverno Eterno", {"gelo": 1.0}],
	"brasa": ["da Última Brasa", {"fogo": 1.0}],
	"abismo": ["do Abismo", {"abismo": 1.0}],
	"lanterna": ["da Lanterna", {"luz": 2.0}],
	"vento": ["do Vento Gelado", {"velocidade": 0.1}],
	"gigante": ["do Gigante", {"dano": 1.5}],
	"sorte": ["da Sorte", {"critico": 0.08}],
	"guardiao": ["do Guardião", {"defesa": 1.5}],
	"selados": ["dos Selados", {"alcance": 0.35}],
	"sanguessuga": ["da Sanguessuga", {"roubo": 0.1}],
}

## Lendários únicos (nome e poder próprios). "poder" é tratado no jogo.
const UNICOS := [
	{"base": "saco_lona", "material": "lona", "nome": "Bolsa do Primeiro Explorador", "stats": {"capacidade": 10.0, "dano": 2.0, "fogo": 1.0, "gelo": 1.0}, "texto": "Remendada mil vezes. Ainda cheira a fogueira."},
	{"base": "espada", "material": "meteorito", "nome": "Lâmina do Meteoro Caído", "stats": {"dano": 5.0, "meteoro": 3.0}, "texto": "Forjada com o próprio fim do mundo."},
	{"base": "amuleto", "material": "obsidiana", "nome": "Coração de Golem", "stats": {"vida": 6.0, "defesa": 3.0}, "texto": "Ainda bate. Devagar."},
	{"base": "capacete_minerador", "material": "aco", "nome": "Capacete do Vigia Selado", "stats": {"luz": 5.0, "defesa": 2.0}, "poder": "revela_mapa", "texto": "Quem o usa enxerga o andar inteiro."},
	{"base": "foice", "material": "osso_abismo", "nome": "Foice do Eco Perdido", "stats": {"dano": 3.0, "roubo": 0.35, "abismo": 2.0}, "texto": "Sussurra o nome de quem ceifou."},
	{"base": "martelo", "material": "gelo_eterno", "nome": "Martelo do Inverno Sem Fim", "stats": {"dano": 4.0, "gelo": 3.0, "meteoro": 1.0}, "texto": "Cada golpe esfria o mundo um pouco mais."},
	{"base": "adaga", "material": "prata", "nome": "Adaga da Última Brasa", "stats": {"dano": 2.0, "fogo": 3.0, "critico": 0.25}, "texto": "Acesa na noite em que o céu caiu."},
	{"base": "mascara_visor", "material": "prata", "nome": "Lanterna Viva", "stats": {"luz": 6.0, "fogo": 1.0, "critico": 0.1}, "texto": "A chama dentro do visor olha de volta."},
	{"base": "medalhao", "material": "prata", "nome": "Medalhão da Segunda Chance", "stats": {"vida": 2.0}, "poder": "segunda_chance", "texto": "Uma vez, e só uma vez, ele recusa a morte."},
	{"base": "alforje", "material": "escamas", "nome": "Alforje Sem Fundo", "stats": {"capacidade": 10.0, "velocidade": 0.05}, "texto": "Ninguém sabe onde termina."},
	{"base": "anel", "material": "osso_abismo", "nome": "Olho Arrancado do Abismo", "stats": {"abismo": 3.0, "critico": 0.15, "roubo": 0.1}, "texto": "Pisca quando você não está olhando."},
	{"base": "picareta", "material": "meteorito", "nome": "Picareta dos Primeiros Mineiros", "stats": {"dano": 4.0, "meteoro": 2.0, "luz": 1.0}, "texto": "Cavou a primeira galeria da cratera."},
	{"base": "arco", "material": "osso_abismo", "nome": "Arco do Vigia Caído", "stats": {"dano": 3.0, "abismo": 2.0, "critico": 0.15}, "texto": "A corda é feita de algo que ainda respira."},
	{"base": "besta", "material": "meteorito", "nome": "Besta do Último Vigia", "stats": {"dano": 6.0, "meteoro": 2.0, "alcance": 1.5}, "texto": "Cada virote cai como um pedaço do céu."},
	{"base": "garras", "material": "osso_abismo", "nome": "Garras da Coisa", "stats": {"dano": 2.0, "abismo": 2.0, "roubo": 0.2, "ataque": 0.3}, "texto": "Arrancadas de algo que ainda procura por elas."},
	{"base": "mangual", "material": "gelo_eterno", "nome": "Mangual da Geada Viva", "stats": {"dano": 5.0, "gelo": 3.0}, "texto": "A bola nunca derrete."},
	{"base": "bussola", "material": "prata", "nome": "Bússola do Cartógrafo", "stats": {"luz": 2.0, "critico": 0.08}, "poder": "revela_segredos", "texto": "Aponta para o que foi escondido."},
	{"base": "cajado", "material": "gelo_eterno", "nome": "Cajado da Aurora Congelada", "stats": {"dano": 2.0, "gelo": 2.0, "fogo": 2.0}, "texto": "Fogo e gelo presos no mesmo cristal."},
]


static func cor_raridade(r: int) -> Color:
	return RARIDADES[clampi(r, 0, 4)]["cor"]


static func categoria(item: Dictionary) -> String:
	return BASES[item["base"]]["cat"]


## O item inicial de todo explorador.
static func saco_inicial() -> Dictionary:
	return _montar("saco_lona", "lona", 0, [], [], 0)


## Arma escolhida no menu para começar (espada, arco ou besta).
static var base_inicial := "arco"


## A arma que todo explorador leva na mão ao descer.
static func arma_inicial() -> Dictionary:
	return _montar(base_inicial, "ferro_velho", 0, [], [], 0)


## Sorteia um item. `andar` aumenta material e raridade; `bonus` puxa a
## raridade para cima (baús, chefes). `so_base` força uma base.
static func gerar(rng: RandomNumberGenerator, andar := 1, bonus := 0, so_base := "") -> Dictionary:
	var raridade := _sortear_raridade(rng, andar, bonus)
	if raridade == 4 and so_base == "" and rng.randf() < 0.45:
		return _unico(UNICOS[rng.randi() % UNICOS.size()])
	var base := so_base
	if base == "":
		base = _sortear_base(rng)
	var cat: String = BASES[base]["cat"]
	if cat == "consumivel":
		return consumivel(base)
	if cat == "gema":
		return gema(BASES[base]["elemento"], 1 + (1 if raridade >= 2 else 0) + (1 if raridade >= 4 else 0))
	var material := ""
	if cat == "bolsa":
		material = _sortear_material(rng, TECIDOS, andar)
	elif cat != "essencia":
		material = _sortear_material(rng, MATERIAIS, andar)
	var prefixos: Array = []
	var sufixos: Array = []
	var n_afixos: int = RARIDADES[raridade]["afixos"]
	if cat == "essencia":
		n_afixos = 0
	for i in n_afixos:
		# alterna: prefixo, sufixo, prefixo...
		if i % 2 == 0 and prefixos.is_empty():
			prefixos.append(PREFIXOS.keys()[rng.randi() % PREFIXOS.size()])
		elif sufixos.is_empty():
			sufixos.append(SUFIXOS.keys()[rng.randi() % SUFIXOS.size()])
		else:
			# 3º afixo: reforça um stat aleatório (fica no nome como "+")
			sufixos.append("+")
	return _montar(base, material, raridade, prefixos, sufixos, rng.randi())


## Ferreiro: refaz o item com a raridade dada (mesma base e material). Os
## afixos são sorteados de novo; gemas, abates e título continuam.
static func refazer(item: Dictionary, rng: RandomNumberGenerator, raridade: int) -> Dictionary:
	var cat := categoria(item)
	if cat in ["consumivel", "gema"] or item.get("unico", false):
		return {}
	raridade = clampi(raridade, 0, RARIDADES.size() - 1)
	var prefixos: Array = []
	var sufixos: Array = []
	var n_afixos: int = 0 if cat == "essencia" else RARIDADES[raridade]["afixos"]
	for i in n_afixos:
		if i % 2 == 0 and prefixos.is_empty():
			prefixos.append(PREFIXOS.keys()[rng.randi() % PREFIXOS.size()])
		elif sufixos.is_empty():
			sufixos.append(SUFIXOS.keys()[rng.randi() % SUFIXOS.size()])
		else:
			sufixos.append("+")
	var novo := _montar(item["base"], item["material"], raridade, prefixos, sufixos, rng.randi())
	for k in ["gemas", "abates", "abates_tipo", "titulo"]:
		if item.has(k):
			novo[k] = item[k].duplicate(true) if item[k] is Array or item[k] is Dictionary else item[k]
	if item.has("titulo"):
		novo["nome"] = "%s %s" % [novo["nome"], item["titulo"]]
		novo["stats"]["dano"] = novo["stats"].get("dano", 0.0) + 1.0
	return novo


## Uma gema de um elemento e nível (I a III).
static func gema(elemento: String, nivel := 1) -> Dictionary:
	var base := "gema_" + elemento
	var n := clampi(nivel, 1, NIVEL_MAX_GEMA)
	return {
		"base": base, "categoria": "gema", "material": "", "raridade": [1, 2, 4][n - 1],
		"nome": "%s %s" % [BASES[base]["nome"], Bolsa._romano(n)], "afixos": [], "stats": {},
		"elemento": elemento, "nivel": n, "preco": 40 * n * n,
		"texto": "Funda numa arma sentado à fogueira: %s." % GEMAS[elemento]["efeito"], "poder": "",
	}


static func gema_aleatoria(rng: RandomNumberGenerator, andar := 1) -> Dictionary:
	var el: String = GEMAS.keys()[rng.randi() % GEMAS.size()]
	var nivel := 1 + (1 if rng.randf() < 0.12 * andar else 0) + (1 if rng.randf() < 0.03 * andar else 0)
	return gema(el, nivel)


## Uma base qualquer da categoria (ex.: só armas para o relicário).
static func base_aleatoria(rng: RandomNumberGenerator, cat: String) -> String:
	var opcoes: Array = []
	for b: String in BASES:
		if BASES[b]["cat"] == cat and b != "saco_lona":
			opcoes.append(b)
	return opcoes[rng.randi() % opcoes.size()]


## Quantas gemas a arma aceita (1 a 3, cresce com a raridade).
static func engastes(arma: Dictionary) -> int:
	return clampi(1 + int(arma.get("raridade", 0)) / 2, 1, 3)


## Nível de uma gema já fundida na arma (0 se não tem).
static func nivel_gema(arma: Dictionary, elemento: String) -> int:
	for g: Dictionary in arma.get("gemas", []):
		if g["el"] == elemento:
			return g["nivel"]
	return 0


## Funde a gema na arma. Elemento repetido sobe de nível (até III);
## elemento novo ocupa um engaste livre. Devolve "" ou o motivo da recusa.
static func fundir(arma: Dictionary, g: Dictionary) -> String:
	if arma.is_empty() or categoria(arma) != "arma":
		return "Segure uma arma na mão para fundir"
	if not arma.has("gemas"):
		arma["gemas"] = []
	for atual: Dictionary in arma["gemas"]:
		if atual["el"] == g["elemento"]:
			if atual["nivel"] >= NIVEL_MAX_GEMA:
				return "Essa gema já está no nível máximo"
			atual["nivel"] = mini(NIVEL_MAX_GEMA, atual["nivel"] + g["nivel"])
			return ""
	if arma["gemas"].size() >= engastes(arma):
		return "Sem engaste livre (raridade maior = mais engastes)"
	arma["gemas"].append({"el": g["elemento"], "nivel": g["nivel"]})
	return ""


## Um consumível novo (cheio de cargas).
static func consumivel(base: String) -> Dictionary:
	var b: Dictionary = BASES[base]
	return {
		"base": base, "categoria": "consumivel", "material": "", "raridade": 0,
		"nome": b["nome"], "afixos": [], "stats": {}, "cargas": b["cargas"],
		"preco": b["preco"], "texto": b.get("texto", ""), "poder": "",
	}


static func _sortear_raridade(rng: RandomNumberGenerator, andar: int, bonus: int) -> int:
	var pesos: Array[float] = []
	var total := 0.0
	for i in RARIDADES.size():
		var p: float = RARIDADES[i]["peso"] * pow(1.0 + 0.35 * (andar - 1) + 0.6 * bonus, i * 0.8)
		pesos.append(p)
		total += p
	var x := rng.randf() * total
	for i in pesos.size():
		x -= pesos[i]
		if x <= 0.0:
			return i
	return 0


static func _sortear_base(rng: RandomNumberGenerator) -> String:
	# armas e essências são mais comuns que equipamentos
	var x := rng.randf()
	var cat := "arma" if x < 0.30 else ("essencia" if x < 0.45 else ("consumivel" if x < 0.62 else ("gema" if x < 0.68 else ("escudo" if x < 0.75 else ("capacete" if x < 0.84 else ("amuleto" if x < 0.93 else "bolsa"))))))
	var opcoes: Array = []
	for b: String in BASES:
		if BASES[b]["cat"] == cat and b != "saco_lona":
			opcoes.append(b)
	return opcoes[rng.randi() % opcoes.size()]


static func _sortear_material(rng: RandomNumberGenerator, tabela: Dictionary, andar: int) -> String:
	var max_tier := clampi(int((andar - 1) / 2.0) + 1 + (1 if rng.randf() < 0.2 else 0), 0, 3)
	var opcoes: Array = []
	for m: String in tabela:
		if tabela[m]["tier"] <= max_tier:
			opcoes.append(m)
	# materiais mais altos são mais raros
	opcoes.sort_custom(func(a, b): return tabela[a]["tier"] < tabela[b]["tier"])
	var i := int(pow(rng.randf(), 1.6) * opcoes.size())
	return opcoes[clampi(i, 0, opcoes.size() - 1)]


static func _montar(base: String, material: String, raridade: int, prefixos: Array, sufixos: Array, semente: int) -> Dictionary:
	var b: Dictionary = BASES[base]
	var cat: String = b["cat"]
	var mult: float = RARIDADES[raridade]["mult"]
	var mat: Dictionary = {}
	if MATERIAIS.has(material):
		mat = MATERIAIS[material]
	elif TECIDOS.has(material):
		mat = TECIDOS[material]
	if not mat.is_empty():
		mult += mat["mult"] - 1.0  # soma (não multiplica) para não explodir
	var stats := {}
	for k: String in b["stats"]:
		var v: float = b["stats"][k]
		# capacidade da bolsa: soma, não multiplica
		if k == "capacidade":
			stats[k] = v + raridade * 0.75
		elif k in ["fogo", "gelo", "meteoro", "abismo"] and cat == "essencia":
			stats[k] = v + (1.0 if raridade >= 2 else 0.0) + (1.0 if raridade >= 4 else 0.0)
		elif v < 0.0:
			stats[k] = v
		else:
			stats[k] = v * mult
	if not mat.is_empty():
		_somar(stats, mat["stats"], 1.0)
	var g: int = 0 if b["g"] == "m" else 1
	var nome: String = b["nome"]
	if not mat.is_empty() and cat != "bolsa":
		nome += " de " + mat["nome"]
	elif cat == "bolsa" and material != "lona" and base != "saco_lona":
		nome += " de " + mat["nome"]
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	var mult_afixo := 0.8 + 0.25 * raridade
	for p: String in prefixos:
		nome += " " + PREFIXOS[p][g]
		_somar(stats, PREFIXOS[p][2], mult_afixo)
	for s: String in sufixos:
		if s == "+":
			if stats.is_empty():
				continue
			var k: String = stats.keys()[rng.randi() % stats.size()]
			if stats[k] > 0.0:
				stats[k] *= 1.4
			continue
		nome += " " + SUFIXOS[s][0]
		_somar(stats, SUFIXOS[s][1], mult_afixo)
	_arredondar(stats)
	var faixa: Vector2i = RARIDADES[raridade]["preco"]
	var preco := int(lerpf(faixa.x, faixa.y, clampf(poder_stats(stats) / (12.0 + 10.0 * raridade), 0.0, 1.0)))
	return {
		"base": base, "categoria": cat, "material": material, "raridade": raridade,
		"nome": nome, "afixos": prefixos + sufixos, "stats": stats,
		"preco": clampi(preco, 1, 950), "texto": b.get("texto", ""), "poder": "",
	}


static func _unico(u: Dictionary) -> Dictionary:
	var item := _montar(u["base"], u["material"], 4, [], [], 0)
	item["nome"] = u["nome"]
	item["stats"] = (u["stats"] as Dictionary).duplicate()
	item["texto"] = u["texto"]
	item["poder"] = u.get("poder", "")
	item["unico"] = true
	item["preco"] = clampi(500 + int(poder_stats(item["stats"]) * 12.0), 500, 950)
	return item


static func _somar(stats: Dictionary, extra: Dictionary, mult: float) -> void:
	for k: String in extra:
		stats[k] = stats.get(k, 0.0) + extra[k] * mult


static func _arredondar(stats: Dictionary) -> void:
	for k: String in stats.keys():
		var v: float = stats[k]
		if k in PERCENTUAIS:
			stats[k] = snappedf(v, 0.01)
		elif k in ["fogo", "gelo", "meteoro", "abismo", "capacidade"]:
			stats[k] = floorf(v + 0.25)
		else:
			stats[k] = snappedf(v, 0.5)
		if is_zero_approx(stats[k]):
			stats.erase(k)


## "Força" aproximada de um conjunto de stats (comparar itens, preço, bot).
static func poder_stats(s: Dictionary) -> float:
	var p := 0.0
	p += s.get("dano", 0.0) * 3.0
	for el in ["fogo", "gelo", "meteoro", "abismo"]:
		p += s.get(el, 0.0) * 3.0
	p += s.get("vida", 0.0) * 1.5 + s.get("defesa", 0.0) * 2.0 + s.get("luz", 0.0)
	p += s.get("capacidade", 0.0) * 4.0 + s.get("alcance", 0.0) * 4.0
	p += (s.get("velocidade", 0.0) + s.get("ataque", 0.0) + s.get("critico", 0.0) + s.get("roubo", 0.0)) * 20.0
	return p


static func poder(item: Dictionary) -> float:
	return poder_stats(item["stats"])


## Linhas de stats para o cartão do item: ["+2 dano", "+8% crítico", ...]
static func linhas(item: Dictionary) -> Array[String]:
	var lista: Array[String] = []
	if categoria(item) == "consumivel":
		lista.append("%d carga%s" % [item.get("cargas", 1), "" if item.get("cargas", 1) == 1 else "s"])
		return lista
	if categoria(item) == "gema":
		lista.append("%s %s · %s" % [GEMAS[item["elemento"]]["nome"], Bolsa._romano(item["nivel"]), GEMAS[item["elemento"]]["efeito"]])
		return lista
	for k: String in STATS_NOMES:
		if not item["stats"].has(k):
			continue
		var v: float = item["stats"][k]
		var txt: String
		if k in PERCENTUAIS:
			txt = "%+d%% %s" % [roundi(v * 100.0), STATS_NOMES[k]]
		elif k == "capacidade":
			txt = "%d %s" % [int(v), STATS_NOMES[k]]
		elif k in ["fogo", "gelo", "meteoro", "abismo"]:
			txt = "%s +%d" % [STATS_NOMES[k], int(v)]
		else:
			txt = ("%+d %s" if is_equal_approx(v, roundf(v)) else "%+.1f %s") % [v, STATS_NOMES[k]]
		lista.append(txt)
	if categoria(item) == "arma" and int(item.get("abates", 0)) > 0:
		lista.append("%d abates%s" % [int(item["abates"]), "" if item.has("titulo") else "  ·  aos 50 ela ganha um nome"])
	if categoria(item) == "arma":
		var gemas: Array = item.get("gemas", [])
		for g: Dictionary in gemas:
			lista.append("◆ %s %s" % [GEMAS[g["el"]]["nome"], Bolsa._romano(g["nivel"])])
		if gemas.size() < engastes(item):
			lista.append("◇ %d engaste%s livre%s" % [engastes(item) - gemas.size(), "" if engastes(item) - gemas.size() == 1 else "s", "" if engastes(item) - gemas.size() == 1 else "s"])
	match item.get("poder", ""):
		"revela_mapa": lista.append("Revela o mapa do andar")
		"segunda_chance": lista.append("Recusa a morte uma vez")
		"revela_segredos": lista.append("Mostra passagens secretas no mapa")
	return lista


static func nome_categoria(item: Dictionary) -> String:
	match categoria(item):
		"arma": return "Arma · na mão ou na bolsa"
		"essencia": return "Essência · vai na bolsa"
		"bolsa": return "Bolsa · equipar"
		"capacete": return "Capacete · equipar"
		"consumivel": return "Consumível · cinto [1] [2] [3]"
		"gema": return "Gema · fundir na arma (fogueira)"
		"escudo": return "Escudo · outra mão (arma de uma mão ou bolsa)"
		_: return "Amuleto · equipar"
