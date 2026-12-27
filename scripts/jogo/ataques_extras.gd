class_name AtaquesExtras
extends RefCounted
## 100 golpes novos, somados aos de PerfisInimigos (2 por criatura comum, 5 por
## chefe), e a forma nova dos projéteis antigos. Os tipos e campos estão
## descritos em AtaquesVariados.

const T := TAU

## Forma dos projéteis que já existiam (não são mais bolinhas iguais).
const FORMAS := {
	"goblin_xama": {"bola de fogo": {"forma": "cometa"}, "tríade": {"forma": "cometa"}},
	"mago_gelo": {"estilhaços": {"forma": "cristal"}},
	"acolito_meteoro": {"faísca": {"forma": "cometa"}},
	"rastejador_gelo": {"cuspe": {"forma": "cristal", "tamanho": 0.8}},
	"olho_abismo": {"rajada": {"forma": "runa"}, "olhar": {"forma": "cranio"}},
	"forjador_brasa": {"jorro de brasas": {"forma": "lingote"}},
	"rainha_cristal": {"estilhaços": {"forma": "cristal"}, "tempestade": {"forma": "agulha"}},
	"coisa_abismo": {"rajada": {"forma": "runa"}, "olhar": {"forma": "cranio"}},
	"explorador_corrompido": {"flecha": {"forma": "agulha"}, "rajada": {"forma": "lamina"}},
	"carregador_corrente": {"gancho": {"forma": "lanca"}},
	"carcereiro": {"gancho de elevador": {"forma": "lanca"}},
	"afogado_escafandro": {"jato de pressão": {"forma": "onda", "tamanho": 1.6}},
	"sacerdote_mare": {"onda": {"forma": "onda"}},
	"leviata_cisterna": {"jato gelado": {"forma": "agulha"}},
	"bolha_mae": {"cuspe de esporos": {"forma": "gigante", "tamanho": 1.3}},
	"mae_palida": {"nuvem inflamável": {"forma": "gigante", "tamanho": 1.1}},
	"drone_holofote": {"feixe marcador": {"forma": "agulha"}},
	"soldador_corrompido": {"maçarico": {"forma": "cometa", "tamanho": 0.8}},
	"torreta_aranha": {"rajada precisa": {"forma": "agulha"}},
	"protocolo_selo_zero": {"holofote cegante": {"forma": "runa"}, "jato criogênico": {"forma": "cristal"}, "mísseis de contenção": {"forma": "lanca"}},
}

const EXTRAS := {
	# --- Escarcha ---------------------------------------------------------------------
	"goblin_catador": [
		{"nome": "faca giratória", "tipo": "projetil", "forma": "serra", "aviso": 0.6, "dano": 2, "vel": 7.5, "quica": 1, "recarga": 3.0, "peso": 2},
		{"nome": "rodopio", "tipo": "giro", "aviso": 0.6, "dano": 1, "raio": 1.4, "dur": 1.2, "tick": 0.35, "vel_mov": 2.0, "recarga": 4.5, "peso": 1},
	],
	"goblin_xama": [
		{"nome": "pilar de fogo", "tipo": "area_alvo", "queda": "pilar", "aviso": 1.0, "raio": 1.0, "dano": 3, "perigo": true, "elemento": "fogo", "poca": 3.0, "recarga": 3.5, "peso": 2},
		{"nome": "anel de brasas", "tipo": "projetil", "padrao": "anel", "n": 8, "forma": "cometa", "aviso": 0.9, "dano": 1, "vel": 5.0, "elemento": "fogo", "recarga": 5.0, "peso": 1},
	],
	"mago_gelo": [
		{"nome": "raio congelante", "tipo": "raio", "aviso": 0.9, "alcance": 8.0, "largura": 0.45, "dur": 0.35, "dano": 2, "elemento": "gelo", "lento": 1.5, "recarga": 3.5, "peso": 2},
		{"nome": "trilha de cristais", "tipo": "fissura", "aviso": 0.8, "alcance": 6.0, "passo": 0.9, "intervalo": 0.07, "raio": 0.65, "dano": 3, "perigo": true, "elemento": "gelo", "recarga": 4.0, "peso": 2},
	],
	"acolito_meteoro": [
		{"nome": "cometa errante", "tipo": "projetil", "forma": "gigante", "tamanho": 2.6, "aviso": 1.1, "dano": 3, "vel": 3.5, "quica": 2, "perigo": true, "elemento": "meteoro", "recarga": 6.0, "peso": 1},
		{"nome": "chuva em linha", "tipo": "chuva_seq", "padrao": "linha", "n": 6, "aviso": 0.6, "raio": 0.9, "intervalo": 0.15, "dano": 3, "perigo": true, "elemento": "meteoro", "queda": "rocha", "recarga": 5.0, "peso": 2},
	],
	"golem_meteorito": [
		{"nome": "salto sísmico", "tipo": "salto", "aviso": 0.9, "alcance": 7.0, "dist_min": 2.5, "raio": 2.2, "dano": 5, "perigo": true, "elemento": "meteoro", "onda_pouso": true, "recarga": 5.0, "peso": 2},
		{"nome": "fissura de magma", "tipo": "fissura", "ramos": 3, "espalha": 0.5, "aviso": 1.0, "alcance": 7.0, "passo": 1.0, "raio": 0.8, "dano": 4, "perigo": true, "elemento": "fogo", "poca": 2.5, "recarga": 5.0, "peso": 2},
		{"nome": "onda de choque", "tipo": "anel", "n": 2, "intervalo": 0.5, "aviso": 1.0, "vel": 6.0, "raio": 7.0, "espessura": 0.7, "dano": 3, "perigo": true, "elemento": "meteoro", "recarga": 5.0, "peso": 2},
		{"nome": "rocha rolante", "tipo": "projetil", "forma": "gigante", "tamanho": 4.5, "aviso": 1.2, "dano": 5, "vel": 4.0, "quica": 3, "perigo": true, "recarga": 7.0, "peso": 1, "so_chefe": true},
		{"nome": "punhos em cruz", "tipo": "chuva_seq", "padrao": "cruz", "n": 9, "aviso": 0.8, "raio": 1.0, "intervalo": 0.08, "dano": 4, "perigo": true, "elemento": "meteoro", "queda": "espinho", "recarga": 6.0, "peso": 2, "so_chefe": true, "fase_min": 2},
	],
	"golem_gelo": [
		{"nome": "pisão glacial", "tipo": "anel", "aviso": 1.0, "vel": 5.0, "raio": 5.0, "espessura": 0.8, "dano": 3, "perigo": true, "elemento": "gelo", "lento": 1.5, "recarga": 5.0, "peso": 2},
		{"nome": "estalagmites", "tipo": "fissura", "ramos": 5, "estrela": true, "aviso": 1.1, "alcance": 4.5, "passo": 0.9, "raio": 0.6, "dano": 3, "perigo": true, "elemento": "gelo", "recarga": 6.0, "peso": 1},
	],
	"sentinela_selada": [
		{"nome": "corte em X", "tipo": "corpo", "forma_corte": "x", "golpes": 2, "intervalo": 0.25, "aviso": 0.6, "alcance": 2.0, "dano": 3, "recarga": 2.5, "peso": 2},
		{"nome": "lâmina selada", "tipo": "corpo", "lamina": true, "dano_lamina": 2, "aviso": 0.7, "alcance": 1.9, "dano": 2, "recarga": 3.5, "peso": 2},
	],
	"aranha_cristal": [
		{"nome": "agulhas", "tipo": "projetil", "forma": "agulha", "n": 3, "espalha": 0.2, "aviso": 0.5, "dano": 1, "vel": 12.0, "elemento": "gelo", "recarga": 3.0, "peso": 2},
		{"nome": "teia de cristal", "tipo": "minas", "n": 3, "aviso": 0.6, "raio": 1.0, "pavio": 6.0, "dano": 2, "elemento": "gelo", "lento": 2.0, "recarga": 7.0, "peso": 1},
	],
	"rastejador_gelo": [
		{"nome": "rajada de geada", "tipo": "cone", "aviso": 0.7, "angulo": 0.45, "alcance": 3.2, "dur": 0.9, "tick": 0.3, "dano": 1, "elemento": "gelo", "lento": 1.0, "recarga": 4.0, "peso": 2},
		{"nome": "bola de neve", "tipo": "projetil", "forma": "gigante", "tamanho": 2.0, "aviso": 0.7, "dano": 2, "vel": 5.0, "elemento": "gelo", "lento": 1.5, "recarga": 4.0, "peso": 1},
	],
	"eco_perdido": [
		{"nome": "eco cortante", "tipo": "projetil", "forma": "lamina", "aviso": 0.6, "dano": 2, "vel": 8.0, "volta": 0.7, "elemento": "abismo", "recarga": 3.0, "peso": 2},
		{"nome": "grito", "tipo": "anel", "aviso": 0.6, "vel": 7.0, "raio": 4.0, "espessura": 0.6, "dano": 2, "elemento": "abismo", "efeitos": {"empurra": 1.5}, "recarga": 5.0, "peso": 1},
	],
	"olho_abismo": [
		{"nome": "raio do olho", "tipo": "raio", "aviso": 1.2, "alcance": 9.0, "largura": 0.5, "dur": 0.7, "varre": 1.2, "dano": 3, "perigo": true, "elemento": "abismo", "recarga": 5.0, "peso": 2},
		{"nome": "orbes suspensos", "tipo": "projetil", "padrao": "anel", "n": 4, "forma": "runa", "espera": 0.9, "aviso": 0.8, "dano": 2, "vel": 7.0, "elemento": "abismo", "recarga": 5.0, "peso": 2},
	],
	"forjador_brasa": [
		{"nome": "sopro da forja", "tipo": "cone", "aviso": 0.9, "angulo": 0.55, "alcance": 4.5, "dur": 1.4, "tick": 0.3, "gira": 0.8, "dano": 2, "elemento": "fogo", "recarga": 5.0, "peso": 3},
		{"nome": "martelo saltador", "tipo": "salto", "aviso": 0.9, "alcance": 8.0, "dist_min": 2.0, "raio": 2.4, "dano": 5, "perigo": true, "elemento": "fogo", "poca": 3.0, "recarga": 5.0, "peso": 2},
		{"nome": "ferro derretido", "tipo": "fissura", "ramos": 3, "espalha": 0.6, "segue": true, "aviso": 1.0, "alcance": 8.0, "passo": 0.9, "raio": 0.7, "dano": 3, "perigo": true, "elemento": "fogo", "poca": 3.0, "recarga": 5.0, "peso": 2, "fase_min": 2},
		{"nome": "bigorna caindo", "tipo": "area_alvo", "aviso": 1.6, "raio": 2.0, "tam_queda": 2.4, "dano": 6, "perigo": true, "elemento": "meteoro", "recarga": 7.0, "peso": 1, "fase_min": 2},
		{"nome": "espiral de brasas", "tipo": "projetil", "padrao": "espiral", "n": 16, "seq": 0.08, "por_vez": 2, "giro_seq": 0.45, "forma": "cometa", "aviso": 0.8, "dano": 2, "vel": 6.0, "elemento": "fogo", "recarga": 6.0, "peso": 2, "fase_min": 3},
	],
	"rainha_cristal": [
		{"nome": "prisma", "tipo": "raio", "n": 3, "espalha": 0.5, "aviso": 1.0, "alcance": 9.0, "largura": 0.4, "dur": 0.4, "dano": 3, "elemento": "gelo", "recarga": 4.0, "peso": 3},
		{"nome": "anel de cristais", "tipo": "chuva_seq", "padrao": "anel_alvo", "n": 8, "aviso": 0.7, "raio": 1.0, "intervalo": 0.05, "dano": 4, "perigo": true, "elemento": "gelo", "queda": "lanca_gelo", "recarga": 5.0, "peso": 2},
		{"nome": "serra de gelo", "tipo": "projetil", "forma": "serra", "tamanho": 2.0, "aviso": 0.8, "dano": 3, "vel": 6.0, "quica": 3, "elemento": "gelo", "recarga": 5.0, "peso": 2, "fase_min": 2},
		{"nome": "nova estelar", "tipo": "fissura", "ramos": 8, "estrela": true, "aviso": 1.1, "alcance": 6.0, "passo": 0.8, "raio": 0.6, "dano": 3, "perigo": true, "elemento": "gelo", "recarga": 6.0, "peso": 2, "fase_min": 2},
		{"nome": "chuva de agulhas", "tipo": "projetil", "padrao": "espiral", "n": 20, "seq": 0.05, "por_vez": 3, "giro_seq": 0.3, "forma": "agulha", "aviso": 0.9, "dano": 1, "vel": 10.0, "elemento": "gelo", "recarga": 6.0, "peso": 2, "fase_min": 3},
	],
	"coisa_abismo": [
		{"nome": "olhar giratório", "tipo": "raio", "n": 2, "espalha": PI, "varre": PI, "aviso": 1.3, "alcance": 9.0, "largura": 0.5, "dur": 2.0, "dano": 3, "perigo": true, "elemento": "abismo", "recarga": 7.0, "peso": 2},
		{"nome": "vórtice", "tipo": "vortice", "aviso": 0.8, "raio": 4.5, "forca": 3.0, "dur": 2.2, "raio_explosao": 2.0, "dano": 5, "perigo": true, "elemento": "abismo", "recarga": 7.0, "peso": 2, "fase_min": 2},
		{"nome": "crânios", "tipo": "projetil", "forma": "cranio", "n": 3, "seq": 0.3, "teleguiado": 1.5, "aviso": 0.9, "dano": 3, "vel": 5.0, "elemento": "abismo", "recarga": 5.0, "peso": 2},
		{"nome": "fendas em espiral", "tipo": "chuva_seq", "padrao": "espiral", "n": 12, "aviso": 0.7, "raio": 0.9, "intervalo": 0.07, "dano": 4, "perigo": true, "elemento": "abismo", "queda": "espinho", "recarga": 6.0, "peso": 2, "fase_min": 2},
		{"nome": "anéis do vazio", "tipo": "anel", "n": 3, "intervalo": 0.6, "aviso": 1.0, "vel": 5.0, "raio": 8.0, "espessura": 0.7, "dano": 4, "perigo": true, "elemento": "abismo", "recarga": 7.0, "peso": 2, "fase_min": 3},
	],
	"mimico": [
		{"nome": "língua", "tipo": "raio", "aviso": 0.6, "alcance": 5.0, "largura": 0.6, "dur": 0.2, "dano": 3, "efeitos": {"puxa": 3.0}, "recarga": 4.0, "peso": 2},
		{"nome": "chuva de moedas", "tipo": "projetil", "forma": "moeda", "n": 7, "espalha": 0.18, "aviso": 0.6, "dano": 1, "vel": 8.0, "recarga": 4.0, "peso": 1},
	],
	"explorador_caido": [
		{"nome": "golpe crescente", "tipo": "corpo", "lamina": true, "dano_lamina": 2, "aviso": 0.65, "alcance": 2.0, "dano": 3, "recarga": 3.0, "peso": 2},
		{"nome": "salto do caído", "tipo": "salto", "aviso": 0.8, "alcance": 6.0, "dist_min": 2.2, "raio": 1.6, "dano": 4, "perigo": true, "recarga": 5.0, "peso": 1},
	],
	"vigia_congelado": [
		{"nome": "alabarda giratória", "tipo": "giro", "aviso": 0.8, "dano": 2, "raio": 2.0, "dur": 1.4, "tick": 0.4, "vel_mov": 1.2, "elemento": "gelo", "recarga": 5.0, "peso": 1},
		{"nome": "arremesso de alabarda", "tipo": "projetil", "forma": "lanca", "tamanho": 1.5, "aviso": 0.9, "dano": 3, "vel": 13.0, "volta": 0.6, "perigo": true, "recarga": 5.0, "peso": 1},
	],
	"cao_geada": [
		{"nome": "uivo gelado", "tipo": "anel", "aviso": 0.6, "vel": 6.0, "raio": 3.5, "espessura": 0.6, "dano": 1, "elemento": "gelo", "lento": 2.0, "recarga": 6.0, "peso": 1},
		{"nome": "trinca de mordidas", "tipo": "corpo", "forma_corte": "garra", "golpes": 3, "intervalo": 0.18, "aviso": 0.35, "alcance": 1.4, "dano": 1, "recarga": 2.5, "peso": 2},
	],
	"carregador_corrente": [
		{"nome": "corrente giratória", "tipo": "giro", "aviso": 0.9, "dano": 2, "raio": 2.6, "dur": 1.6, "tick": 0.4, "vel_mov": 1.0, "recarga": 5.0, "peso": 2},
		{"nome": "âncora arremessada", "tipo": "projetil", "forma": "gigante", "tamanho": 1.8, "aviso": 0.9, "dano": 3, "vel": 9.0, "volta": 0.5, "perigo": true, "recarga": 5.0, "peso": 1},
	],
	"carcereiro": [
		{"nome": "correntes em estrela", "tipo": "raio", "n": 6, "estrela": true, "varre": 0.6, "aviso": 1.2, "alcance": 7.0, "largura": 0.45, "dur": 0.6, "dano": 3, "perigo": true, "recarga": 6.0, "peso": 2},
		{"nome": "salto do carcereiro", "tipo": "salto", "aviso": 1.0, "alcance": 8.0, "dist_min": 2.5, "raio": 2.5, "dano": 5, "perigo": true, "onda_pouso": true, "recarga": 6.0, "peso": 2},
		{"nome": "gaiola de gelo", "tipo": "chuva_seq", "padrao": "anel_alvo", "n": 10, "raio_anel": 2.2, "aviso": 1.0, "raio": 0.8, "intervalo": 0.0, "dano": 4, "perigo": true, "elemento": "gelo", "queda": "lanca_gelo", "recarga": 6.0, "peso": 2, "fase_min": 2},
		{"nome": "britadeira em linha", "tipo": "fissura", "segue": true, "aviso": 0.9, "alcance": 9.0, "passo": 1.0, "raio": 0.9, "dano": 4, "perigo": true, "recarga": 5.0, "peso": 2},
		{"nome": "minas de algema", "tipo": "minas", "n": 5, "aviso": 0.7, "raio": 1.2, "pavio": 5.0, "dano": 3, "perigo": true, "recarga": 7.0, "peso": 1, "fase_min": 2},
	],
	# --- Ossuário ---------------------------------------------------------------------
	"afogado_escafandro": [
		{"nome": "redemoinho", "tipo": "vortice", "aviso": 0.8, "raio": 3.5, "forca": 2.2, "dur": 1.8, "dano": 3, "elemento": "agua", "recarga": 7.0, "peso": 1},
		{"nome": "bolha de pressão", "tipo": "projetil", "forma": "gigante", "tamanho": 2.2, "aviso": 0.9, "dano": 3, "vel": 3.0, "acelera": 1.2, "elemento": "agua", "efeitos": {"empurra": 2.5}, "recarga": 5.0, "peso": 2},
	],
	"sanguessuga_lanterna": [
		{"nome": "lampejo", "tipo": "anel", "aviso": 0.5, "vel": 8.0, "raio": 3.0, "espessura": 0.8, "dano": 1, "elemento": "eletrico", "recarga": 5.0, "peso": 1},
		{"nome": "dentes", "tipo": "projetil", "forma": "agulha", "n": 2, "espalha": 0.15, "aviso": 0.4, "dano": 1, "vel": 10.0, "efeitos": {"folego": 10}, "recarga": 3.0, "peso": 2},
	],
	"sacerdote_mare": [
		{"nome": "tridente d'água", "tipo": "raio", "n": 3, "espalha": 0.35, "aviso": 0.9, "alcance": 7.0, "largura": 0.4, "dur": 0.3, "dano": 2, "elemento": "agua", "efeitos": {"empurra": 1.2}, "recarga": 4.0, "peso": 2},
		{"nome": "parede de água", "tipo": "projetil", "forma": "onda", "tamanho": 4.0, "aviso": 1.0, "dano": 2, "vel": 4.0, "perigo": true, "elemento": "agua", "efeitos": {"empurra": 3.0}, "recarga": 6.0, "peso": 2},
	],
	"leviata_cisterna": [
		{"nome": "jato varredor", "tipo": "raio", "aviso": 1.1, "alcance": 9.0, "largura": 0.6, "dur": 1.2, "varre": 1.6, "dano": 3, "elemento": "agua", "efeitos": {"empurra": 2.0}, "recarga": 5.0, "peso": 3},
		{"nome": "maremoto", "tipo": "projetil", "forma": "onda", "tamanho": 3.5, "n": 3, "espalha": 0.6, "aviso": 1.1, "dano": 3, "vel": 4.5, "perigo": true, "elemento": "agua", "recarga": 6.0, "peso": 2},
		{"nome": "gêiseres", "tipo": "chuva_seq", "padrao": "aleatorio", "n": 8, "aviso": 0.8, "raio": 1.0, "intervalo": 0.15, "dano": 3, "perigo": true, "elemento": "agua", "queda": "pilar", "recarga": 6.0, "peso": 2, "fase_min": 2},
		{"nome": "redemoinho abissal", "tipo": "vortice", "aviso": 1.0, "raio": 5.0, "forca": 3.0, "dur": 2.5, "dano": 5, "perigo": true, "elemento": "agua", "recarga": 8.0, "peso": 2, "fase_min": 2},
		{"nome": "bolhas teleguiadas", "tipo": "projetil", "forma": "bola", "tamanho": 1.6, "n": 5, "seq": 0.25, "teleguiado": 2.0, "aviso": 0.8, "dano": 2, "vel": 4.0, "elemento": "agua", "recarga": 5.0, "peso": 2},
	],
	# --- Floresta Pálida ------------------------------------------------------------------
	"hospedeiro_esporulado": [
		{"nome": "nuvem de esporos", "tipo": "cone", "aviso": 0.8, "angulo": 0.6, "alcance": 2.5, "dur": 1.2, "tick": 0.4, "dano": 1, "elemento": "esporo", "efeitos": {"folego": 15}, "recarga": 5.0, "peso": 2},
		{"nome": "esporos que estouram", "tipo": "minas", "n": 3, "aviso": 0.7, "raio": 1.3, "pavio": 4.0, "dano": 2, "elemento": "esporo", "efeitos": {"folego": 30}, "recarga": 6.0, "peso": 1},
	],
	"louva_deus_raiz": [
		{"nome": "foices cruzadas", "tipo": "corpo", "forma_corte": "x", "golpes": 2, "intervalo": 0.15, "aviso": 0.4, "alcance": 1.9, "dano": 2, "recarga": 2.4, "peso": 2},
		{"nome": "lâmina de vento", "tipo": "projetil", "forma": "lamina", "n": 2, "espalha": 0.3, "aviso": 0.5, "dano": 2, "vel": 10.0, "recarga": 3.5, "peso": 2},
	],
	"bolha_mae": [
		{"nome": "chuva gosmenta", "tipo": "chuva_seq", "padrao": "aleatorio", "n": 5, "aviso": 0.9, "raio": 0.9, "intervalo": 0.2, "dano": 2, "elemento": "esporo", "queda": "rocha", "poca": 3.0, "recarga": 6.0, "peso": 2},
		{"nome": "bolha quicante", "tipo": "projetil", "forma": "gigante", "tamanho": 1.8, "aviso": 0.8, "dano": 2, "vel": 5.0, "quica": 4, "elemento": "esporo", "recarga": 5.0, "peso": 1},
	],
	"bolha_cria": [
		{"nome": "salto gosmento", "tipo": "salto", "aviso": 0.5, "alcance": 4.0, "dist_min": 1.2, "raio": 1.0, "altura": 1.4, "dano": 1, "elemento": "esporo", "efeitos": {"folego": 10}, "recarga": 3.0, "peso": 2},
		{"nome": "estouro", "tipo": "anel", "aviso": 0.5, "vel": 5.0, "raio": 1.8, "espessura": 0.6, "dano": 1, "elemento": "esporo", "recarga": 4.0, "peso": 1},
	],
	"besouro_cova": [
		{"nome": "escavar e surgir", "tipo": "salto", "enterra": true, "aviso": 0.8, "alcance": 6.0, "dist_min": 2.0, "raio": 1.6, "dur": 0.9, "dano": 4, "perigo": true, "recarga": 5.0, "peso": 2},
		{"nome": "tremor da carapaça", "tipo": "anel", "aviso": 0.9, "vel": 5.0, "raio": 3.5, "espessura": 0.7, "dano": 3, "perigo": true, "recarga": 5.0, "peso": 1},
	],
	"mae_palida": [
		{"nome": "raízes perseguidoras", "tipo": "fissura", "ramos": 3, "espalha": 0.5, "segue": true, "aviso": 1.0, "alcance": 9.0, "passo": 0.9, "raio": 0.7, "dano": 3, "perigo": true, "recarga": 5.0, "peso": 3},
		{"nome": "floração", "tipo": "chuva_seq", "padrao": "espiral", "n": 14, "aviso": 0.8, "raio": 0.8, "intervalo": 0.06, "dano": 3, "perigo": true, "elemento": "esporo", "queda": "espinho", "recarga": 6.0, "peso": 2},
		{"nome": "sopro de pólen", "tipo": "cone", "aviso": 0.9, "angulo": 0.7, "alcance": 5.0, "dur": 1.6, "tick": 0.35, "gira": 0.6, "dano": 1, "elemento": "esporo", "efeitos": {"folego": 12}, "recarga": 6.0, "peso": 2},
		{"nome": "sementes explosivas", "tipo": "minas", "n": 6, "aviso": 0.8, "raio": 1.3, "pavio": 5.0, "dano": 3, "perigo": true, "elemento": "esporo", "recarga": 7.0, "peso": 2, "fase_min": 2},
		{"nome": "espinheiro", "tipo": "fissura", "ramos": 10, "estrela": true, "aviso": 1.2, "alcance": 6.0, "passo": 0.8, "raio": 0.55, "dano": 3, "perigo": true, "recarga": 7.0, "peso": 2, "fase_min": 2},
	],
	# --- Minas de Brasa ---------------------------------------------------------------------
	"fundidor_cego": [
		{"nome": "jorro de metal", "tipo": "cone", "aviso": 0.8, "angulo": 0.35, "alcance": 3.5, "dur": 1.0, "tick": 0.3, "dano": 2, "elemento": "fogo", "recarga": 5.0, "peso": 2},
		{"nome": "lingotes", "tipo": "projetil", "forma": "lingote", "n": 3, "espalha": 0.25, "aviso": 0.7, "dano": 2, "vel": 9.0, "quica": 1, "elemento": "fogo", "recarga": 4.0, "peso": 2},
	],
	"rato_escoria": [
		{"nome": "faísca saltitante", "tipo": "projetil", "forma": "bola", "tamanho": 0.8, "aviso": 0.4, "dano": 1, "vel": 8.0, "quica": 3, "elemento": "fogo", "recarga": 3.0, "peso": 1},
		{"nome": "chamuscar", "tipo": "anel", "aviso": 0.4, "vel": 6.0, "raio": 1.6, "espessura": 0.6, "dano": 2, "elemento": "fogo", "recarga": 4.0, "peso": 1},
	],
	"automato_britadeira": [
		{"nome": "broca sísmica", "tipo": "fissura", "aviso": 0.9, "alcance": 8.0, "passo": 1.0, "raio": 0.8, "dano": 4, "perigo": true, "recarga": 5.0, "peso": 2},
		{"nome": "pistões", "tipo": "chuva_seq", "padrao": "grade", "n": 9, "aviso": 1.0, "raio": 0.8, "intervalo": 0.0, "dano": 3, "perigo": true, "queda": "pilar", "recarga": 6.0, "peso": 1},
	],
	# --- Poço das Máquinas -------------------------------------------------------------------
	"drone_holofote": [
		{"nome": "laser", "tipo": "raio", "aviso": 0.9, "alcance": 9.0, "largura": 0.3, "dur": 0.25, "dano": 2, "elemento": "eletrico", "recarga": 3.5, "peso": 2},
		{"nome": "mina voadora", "tipo": "minas", "n": 2, "aviso": 0.6, "raio": 1.0, "pavio": 5.0, "dano": 2, "elemento": "eletrico", "recarga": 6.0, "peso": 1},
	],
	"soldador_corrompido": [
		{"nome": "arco voltaico", "tipo": "area_alvo", "queda": "raio", "n": 2, "aviso": 1.0, "raio": 1.0, "dano": 3, "perigo": true, "elemento": "eletrico", "recarga": 4.0, "peso": 2},
		{"nome": "maçarico contínuo", "tipo": "cone", "aviso": 0.7, "angulo": 0.3, "alcance": 3.0, "dur": 1.2, "tick": 0.25, "dano": 1, "elemento": "fogo", "recarga": 4.0, "peso": 2},
	],
	"torreta_aranha": [
		{"nome": "barragem", "tipo": "projetil", "padrao": "espiral", "n": 12, "seq": 0.07, "por_vez": 1, "giro_seq": 0.0, "forma": "agulha", "aviso": 0.9, "dano": 1, "vel": 13.0, "elemento": "eletrico", "recarga": 5.0, "peso": 2},
		{"nome": "morteiro", "tipo": "chuva_seq", "padrao": "aleatorio", "n": 4, "aviso": 1.0, "raio": 1.1, "intervalo": 0.3, "dano": 3, "perigo": true, "elemento": "meteoro", "queda": "rocha", "recarga": 6.0, "peso": 2},
	],
	"operario_sombra": [
		{"nome": "chave inglesa", "tipo": "projetil", "forma": "serra", "aviso": 0.5, "dano": 2, "vel": 9.0, "volta": 0.6, "recarga": 3.5, "peso": 2},
		{"nome": "bomba de pregos", "tipo": "minas", "n": 1, "aviso": 0.6, "raio": 2.0, "pavio": 1.6, "dano": 3, "perigo": true, "recarga": 5.0, "peso": 1},
	],
	"protocolo_selo_zero": [
		{"nome": "grade laser", "tipo": "raio", "n": 4, "estrela": true, "varre": 1.57, "aviso": 1.3, "alcance": 9.0, "largura": 0.45, "dur": 2.2, "dano": 3, "perigo": true, "elemento": "eletrico", "recarga": 7.0, "peso": 2},
		{"nome": "tempestade elétrica", "tipo": "chuva_seq", "padrao": "aleatorio", "n": 10, "aviso": 0.8, "raio": 0.9, "intervalo": 0.12, "dano": 3, "perigo": true, "elemento": "eletrico", "queda": "raio", "recarga": 6.0, "peso": 2},
		{"nome": "pulso EMP", "tipo": "anel", "n": 3, "intervalo": 0.4, "aviso": 0.9, "vel": 7.0, "raio": 7.0, "espessura": 0.6, "dano": 3, "elemento": "eletrico", "efeitos": {"marca": 3.0}, "recarga": 6.0, "peso": 2},
		{"nome": "salto hidráulico", "tipo": "salto", "aviso": 1.0, "alcance": 8.0, "dist_min": 2.5, "raio": 2.3, "dano": 5, "perigo": true, "onda_pouso": true, "recarga": 6.0, "peso": 2, "fase_min": 2},
		{"nome": "serras orbitais", "tipo": "projetil", "padrao": "anel", "n": 6, "forma": "serra", "espera": 1.2, "aviso": 0.9, "dano": 3, "vel": 8.0, "perigo": true, "recarga": 7.0, "peso": 2, "fase_min": 2},
	],
}


## Golpes da criatura com os extras e as formas novas aplicados.
static func aplicar(nome: String, perfil: Dictionary) -> Dictionary:
	var p := perfil.duplicate(true)
	var formas: Dictionary = FORMAS.get(nome, {})
	for at: Dictionary in p.get("ataques", []):
		if formas.has(at.get("nome", "")):
			at.merge(formas[at["nome"]], true)
	if EXTRAS.has(nome):
		var lista: Array = p.get("ataques", [])
		for at: Dictionary in EXTRAS[nome]:
			lista.append(at.duplicate(true))
		p["ataques"] = lista
	return p


static func total() -> int:
	var n := 0
	for k: String in EXTRAS:
		n += (EXTRAS[k] as Array).size()
	return n
