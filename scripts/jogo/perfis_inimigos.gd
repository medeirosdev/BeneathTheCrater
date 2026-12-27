class_name PerfisInimigos
extends RefCounted
## Como cada criatura luta: vida, postura, distância preferida e os golpes.
##
## Tipos de golpe:
##   corpo        golpe à frente (alcance, arco); "golpes" > 1 = sequência
##   corpo_area   pancada que atinge um círculo à frente (marcado no chão)
##   investida    avança em linha reta até "alcance" (bote, estocada)
##   projetil     dispara "n" projéteis (espalhados ou em sequência "seq")
##   area_alvo    círculo no chão embaixo do jogador; cai algo do alto
##   area_proprio onda em volta do próprio inimigo
##   teleporte    some e reaparece atrás do jogador, depois golpeia
## perigo = não dá para aparar nem bloquear: esquive (Shift) ou saia da área.
## Valores do andar 1; Exploracao escala com o andar.

const PERFIS := {
	"goblin_catador": {
		"hp": 7, "postura": 45, "vel": 1.7, "dist": 1.4, "leve": true, "guarda": 0.25, "visao": 6.5,
		"ataques": [
			{"nome": "estocada", "tipo": "corpo", "aviso": 0.5, "alcance": 1.7, "dano": 2, "recarga": 1.5, "peso": 3},
			{"nome": "dupla", "tipo": "corpo", "aviso": 0.45, "alcance": 1.7, "dano": 2, "golpes": 2, "intervalo": 0.38, "recarga": 2.2, "peso": 2},
			{"nome": "salto", "tipo": "investida", "aviso": 0.65, "alcance": 3.6, "dist_min": 2.2, "dano": 3, "perigo": true, "recarga": 4.0, "peso": 1},
		],
	},
	"goblin_xama": {
		"hp": 6, "postura": 35, "vel": 1.4, "dist": 5.0, "fugir": 2.6, "leve": true, "visao": 7.0,
		"ataques": [
			{"nome": "bola de fogo", "tipo": "projetil", "aviso": 0.75, "dano": 2, "vel": 6.5, "elemento": "fogo", "recarga": 2.4, "peso": 3},
			{"nome": "tríade", "tipo": "projetil", "aviso": 1.0, "n": 3, "espalha": 0.35, "dano": 2, "vel": 5.5, "elemento": "fogo", "recarga": 4.0, "peso": 1},
		],
	},
	"mago_gelo": {
		"hp": 8, "postura": 45, "vel": 1.2, "dist": 4.5, "fugir": 2.2, "leve": true, "visao": 7.0,
		"ataques": [
			{"nome": "estilhaços", "tipo": "projetil", "aviso": 0.8, "n": 3, "espalha": 0.22, "dano": 2, "vel": 8.0, "elemento": "gelo", "lento": 1.5, "recarga": 2.6, "peso": 3},
			{"nome": "nova de gelo", "tipo": "area_proprio", "aviso": 1.0, "raio": 2.4, "dano": 3, "perigo": true, "dist_max": 2.3, "elemento": "gelo", "lento": 2.0, "recarga": 4.5, "peso": 4},
		],
	},
	"acolito_meteoro": {
		"hp": 8, "postura": 40, "vel": 1.1, "dist": 5.5, "fugir": 2.6, "leve": true, "visao": 7.5,
		"ataques": [
			{"nome": "meteoro", "tipo": "area_alvo", "aviso": 1.4, "raio": 1.35, "dano": 4, "perigo": true, "elemento": "meteoro", "recarga": 3.2, "peso": 3},
			{"nome": "faísca", "tipo": "projetil", "aviso": 0.6, "dano": 2, "vel": 7.0, "elemento": "meteoro", "recarga": 1.9, "peso": 2},
		],
	},
	"golem_meteorito": {
		"hp": 26, "postura": 140, "vel": 0.85, "dist": 1.7, "leve": false, "visao": 6.0, "giro": 1.6,
		"fases": [0.5], "invoca": ["goblin_catador"],
		"ataques": [
			{"nome": "pancada", "tipo": "corpo_area", "aviso": 1.1, "raio": 1.8, "frente": 1.3, "dano": 5, "perigo": true, "elemento": "meteoro", "recarga": 2.8, "peso": 2},
			{"nome": "varrida", "tipo": "corpo", "aviso": 0.75, "alcance": 2.2, "arco": 0.0, "dano": 3, "recarga": 1.9, "peso": 3},
			{"nome": "chuva de rochas", "tipo": "area_alvo", "n": 3, "aviso": 1.5, "raio": 1.2, "dano": 3, "perigo": true, "elemento": "meteoro", "recarga": 6.0, "peso": 1, "so_chefe": true},
			{"nome": "terremoto", "tipo": "area_proprio", "aviso": 1.2, "raio": 3.0, "dano": 4, "perigo": true, "dist_max": 2.9, "elemento": "meteoro", "recarga": 5.0, "peso": 2, "so_chefe": true, "fase_min": 2},
		],
	},
	"golem_gelo": {
		"hp": 22, "postura": 120, "vel": 0.8, "dist": 1.7, "leve": false, "visao": 6.0, "giro": 1.6,
		"ataques": [
			{"nome": "pancada", "tipo": "corpo_area", "aviso": 1.05, "raio": 1.7, "frente": 1.3, "dano": 5, "perigo": true, "elemento": "gelo", "lento": 1.5, "recarga": 2.8, "peso": 2},
			{"nome": "varrida", "tipo": "corpo", "aviso": 0.75, "alcance": 2.1, "arco": 0.0, "dano": 3, "recarga": 1.9, "peso": 3},
		],
	},
	"sentinela_selada": {
		"hp": 16, "postura": 90, "vel": 1.2, "dist": 1.7, "leve": false, "guarda": 0.55, "visao": 7.0,
		"ataques": [
			{"nome": "corte", "tipo": "corpo", "aviso": 0.6, "alcance": 1.9, "dano": 3, "recarga": 1.6, "peso": 3},
			{"nome": "estocada selada", "tipo": "investida", "aviso": 0.9, "alcance": 4.2, "dist_min": 1.6, "dano": 4, "perigo": true, "recarga": 3.6, "peso": 2},
		],
	},
	"aranha_cristal": {
		"hp": 7, "postura": 30, "vel": 2.3, "dist": 2.8, "leve": true, "visao": 5.5, "recua": true,
		"ataques": [
			{"nome": "bote", "tipo": "investida", "aviso": 0.5, "alcance": 3.4, "dist_min": 0.9, "dano": 3, "recarga": 1.9, "peso": 3},
		],
	},
	"rastejador_gelo": {
		"hp": 6, "postura": 25, "vel": 2.0, "dist": 3.4, "leve": true, "visao": 5.5,
		"ataques": [
			{"nome": "cuspe", "tipo": "projetil", "aviso": 0.6, "dano": 2, "vel": 6.0, "elemento": "gelo", "lento": 2.0, "recarga": 2.3, "peso": 2},
			{"nome": "mordida", "tipo": "corpo", "aviso": 0.42, "alcance": 1.4, "dano": 2, "recarga": 1.3, "peso": 3},
		],
	},
	"eco_perdido": {
		"hp": 6, "postura": 30, "vel": 1.3, "dist": 1.4, "leve": true, "visao": 6.0,
		"ataques": [
			{"nome": "surgir", "tipo": "teleporte", "aviso": 0.5, "alcance": 1.7, "dano": 3, "recarga": 4.0, "peso": 2, "dist_min": 2.5},
			{"nome": "arranhão", "tipo": "corpo", "aviso": 0.5, "alcance": 1.6, "dano": 2, "recarga": 1.5, "peso": 3},
		],
	},
	"olho_abismo": {
		"hp": 12, "postura": 55, "vel": 0.9, "dist": 5.0, "fugir": 2.4, "leve": false, "visao": 8.0,
		"ataques": [
			{"nome": "rajada", "tipo": "projetil", "aviso": 0.9, "n": 3, "seq": 0.28, "dano": 2, "vel": 7.5, "elemento": "abismo", "recarga": 2.9, "peso": 3},
			{"nome": "olhar", "tipo": "projetil", "aviso": 1.2, "dano": 4, "vel": 3.4, "teleguiado": 1.8, "tamanho": 1.8, "elemento": "abismo", "perigo": true, "recarga": 5.0, "peso": 1},
		],
	},
	# --- Chefes de bioma ("fases": golpes com fase_min só depois da troca) ---
	"forjador_brasa": {
		"hp": 34, "postura": 170, "vel": 0.95, "dist": 1.8, "leve": false, "guarda": 0.3, "visao": 8.0, "giro": 1.8,
		"fases": [0.66, 0.33], "invoca": ["goblin_catador", "goblin_xama"],
		"ataques": [
			{"nome": "martelada", "tipo": "corpo_area", "aviso": 1.0, "raio": 1.9, "frente": 1.3, "dano": 5, "perigo": true, "elemento": "fogo", "recarga": 2.4, "peso": 2},
			{"nome": "varrida", "tipo": "corpo", "aviso": 0.75, "alcance": 2.3, "arco": 0.0, "dano": 4, "golpes": 2, "intervalo": 0.5, "recarga": 2.0, "peso": 3},
			{"nome": "jorro de brasas", "tipo": "projetil", "aviso": 0.8, "n": 5, "espalha": 0.25, "dano": 2, "vel": 7.5, "elemento": "fogo", "recarga": 3.0, "peso": 2, "fase_min": 2},
			{"nome": "chuva de brasas", "tipo": "area_alvo", "n": 4, "aviso": 1.3, "raio": 1.2, "dano": 3, "perigo": true, "elemento": "fogo", "recarga": 4.0, "peso": 2, "fase_min": 2},
			{"nome": "erupção", "tipo": "area_proprio", "aviso": 1.2, "raio": 3.3, "dano": 5, "perigo": true, "dist_max": 3.2, "elemento": "fogo", "recarga": 5.0, "peso": 3, "fase_min": 3},
			{"nome": "carga", "tipo": "investida", "aviso": 0.8, "alcance": 6.0, "dist_min": 2.5, "dano": 5, "perigo": true, "recarga": 3.5, "peso": 2, "fase_min": 3},
		],
	},
	"rainha_cristal": {
		"hp": 26, "postura": 120, "vel": 1.3, "dist": 4.2, "fugir": 2.4, "leve": false, "guarda": 0.2, "visao": 9.0, "giro": 3.0,
		"fases": [0.66, 0.33], "invoca": ["aranha_cristal", "aranha_cristal"],
		"ataques": [
			{"nome": "estilhaços", "tipo": "projetil", "aviso": 0.75, "n": 5, "espalha": 0.2, "dano": 2, "vel": 8.5, "elemento": "gelo", "lento": 1.2, "recarga": 2.2, "peso": 3},
			{"nome": "nova", "tipo": "area_proprio", "aviso": 0.95, "raio": 2.7, "dano": 4, "perigo": true, "dist_max": 2.6, "elemento": "gelo", "lento": 2.0, "recarga": 3.5, "peso": 4},
			{"nome": "lanças de gelo", "tipo": "area_alvo", "n": 3, "aviso": 1.2, "raio": 1.1, "dano": 4, "perigo": true, "elemento": "gelo", "recarga": 3.5, "peso": 3, "fase_min": 2},
			{"nome": "reflexo", "tipo": "teleporte", "aviso": 0.5, "dist_min": 2.5, "dano": 3, "alcance": 1.7, "recarga": 3.0, "peso": 2, "fase_min": 2},
			{"nome": "tempestade", "tipo": "projetil", "aviso": 1.0, "n": 8, "seq": 0.12, "dano": 2, "vel": 9.0, "teleguiado": 0.6, "elemento": "gelo", "recarga": 4.5, "peso": 3, "fase_min": 3},
		],
	},
	"coisa_abismo": {
		"hp": 32, "postura": 150, "vel": 1.0, "dist": 4.5, "leve": false, "visao": 10.0, "giro": 2.4,
		"fases": [0.66, 0.33], "invoca": ["eco_perdido", "olho_abismo"],
		"ataques": [
			{"nome": "rajada", "tipo": "projetil", "aviso": 0.8, "n": 5, "seq": 0.2, "dano": 2, "vel": 8.0, "elemento": "abismo", "recarga": 2.4, "peso": 3},
			{"nome": "olhar", "tipo": "projetil", "aviso": 1.1, "dano": 5, "vel": 3.6, "teleguiado": 2.2, "tamanho": 2.2, "elemento": "abismo", "perigo": true, "recarga": 4.5, "peso": 2},
			{"nome": "fendas", "tipo": "area_alvo", "n": 3, "aviso": 1.2, "raio": 1.3, "dano": 4, "perigo": true, "elemento": "abismo", "recarga": 3.5, "peso": 3, "fase_min": 2},
			{"nome": "passo do vazio", "tipo": "teleporte", "aviso": 0.5, "dist_min": 2.5, "dano": 4, "alcance": 1.9, "recarga": 3.0, "peso": 2, "fase_min": 2},
			{"nome": "colapso", "tipo": "area_proprio", "aviso": 1.3, "raio": 3.6, "dano": 6, "perigo": true, "dist_max": 3.5, "elemento": "abismo", "recarga": 5.0, "peso": 3, "fase_min": 3},
			{"nome": "chuva do vazio", "tipo": "area_alvo", "n": 6, "aviso": 1.4, "raio": 1.0, "dano": 3, "perigo": true, "elemento": "abismo", "recarga": 5.0, "peso": 2, "fase_min": 3},
		],
	},
	"mimico": {
		"hp": 16, "postura": 90, "vel": 1.7, "dist": 1.2, "leve": false, "guarda": 0.0, "visao": 99.0, "giro": 5.0,
		"ataques": [
			{"nome": "mordida", "tipo": "corpo", "aviso": 0.45, "alcance": 1.6, "dano": 4, "golpes": 2, "intervalo": 0.4, "recarga": 1.4, "peso": 3},
			{"nome": "bote", "tipo": "investida", "aviso": 0.6, "alcance": 4.0, "dist_min": 1.8, "dano": 5, "perigo": true, "recarga": 3.0, "peso": 2},
		],
	},
	# controlado pela classe Corrompido (escolhe os golpes pelo nome)
	"explorador_corrompido": {
		"hp": 30, "postura": 150, "vel": 2.1, "dist": 2.2, "leve": false, "guarda": 0.0, "apara": 0.5, "visao": 99.0, "giro": 7.0,
		"ataques": [
			{"nome": "corte", "tipo": "corpo", "aviso": 0.4, "alcance": 2.0, "dano": 3, "golpes": 2, "intervalo": 0.34, "recarga": 0.9},
			{"nome": "combo", "tipo": "corpo", "aviso": 0.48, "alcance": 2.0, "dano": 2, "golpes": 4, "intervalo": 0.32, "recarga": 1.4},
			{"nome": "varrida", "tipo": "corpo", "aviso": 0.62, "alcance": 2.4, "arco": -0.2, "dano": 3, "recarga": 1.2},
			{"nome": "pancada", "tipo": "corpo_area", "aviso": 0.8, "raio": 1.7, "frente": 1.2, "dano": 5, "perigo": true, "elemento": "abismo", "recarga": 1.6},
			{"nome": "estocada", "tipo": "investida", "aviso": 0.55, "alcance": 5.0, "dist_min": 1.8, "dano": 4, "perigo": true, "recarga": 1.4},
			{"nome": "flecha", "tipo": "projetil", "aviso": 0.5, "dano": 3, "vel": 11.0, "elemento": "abismo", "recarga": 1.0},
			{"nome": "rajada", "tipo": "projetil", "aviso": 0.7, "n": 3, "seq": 0.2, "dano": 2, "vel": 10.0, "elemento": "abismo", "recarga": 1.6},
			{"nome": "passo", "tipo": "teleporte", "aviso": 0.4, "dist_min": 3.0, "dano": 3, "alcance": 1.8, "recarga": 1.2},
		],
	},
	"explorador_caido": {
		"hp": 14, "postura": 80, "vel": 1.5, "dist": 1.6, "leve": false, "guarda": 0.45, "apara": 0.35, "visao": 6.5,
		"ataques": [
			{"nome": "combo", "tipo": "corpo", "aviso": 0.55, "alcance": 2.0, "dano": 2, "golpes": 3, "intervalo": 0.45, "recarga": 2.3, "peso": 3},
			{"nome": "pancada", "tipo": "corpo_area", "aviso": 0.9, "raio": 1.6, "frente": 1.2, "dano": 4, "perigo": true, "recarga": 3.5, "peso": 1},
		],
	},
	# =====================================================================
	# CAMADA 1 · ANEL DA ESCARCHA
	"vigia_congelado": {
		"hp": 18, "postura": 115, "vel": 1.0, "dist": 2.0, "leve": false, "guarda": 0.75, "apara": 0.2, "visao": 7.0, "giro": 2.0,
		"ataques": [
			{"nome": "estocada lenta", "tipo": "investida", "aviso": 0.95, "alcance": 3.4, "dist_min": 1.4, "dano": 4, "recarga": 2.6, "peso": 3},
			{"nome": "varrida de alabarda", "tipo": "corpo", "aviso": 0.8, "alcance": 2.6, "arco": 0.0, "dano": 3, "recarga": 2.0, "peso": 2},
			{"nome": "escudada", "tipo": "corpo", "aviso": 0.45, "alcance": 1.4, "dano": 2, "recarga": 1.8, "peso": 1, "efeitos": {"empurra": 1.6}},
		],
	},
	"cao_geada": {
		"hp": 7, "postura": 30, "vel": 2.4, "dist": 1.3, "leve": true, "visao": 7.5, "recua": true,
		"ataques": [
			{"nome": "mordida", "tipo": "corpo", "aviso": 0.4, "alcance": 1.4, "dano": 2, "golpes": 2, "intervalo": 0.3, "recarga": 1.5, "peso": 3, "elemento": "gelo", "lento": 1.0},
			{"nome": "bote", "tipo": "investida", "aviso": 0.55, "alcance": 4.0, "dist_min": 1.8, "dano": 3, "recarga": 2.6, "peso": 2},
		],
	},
	"carregador_corrente": {
		"hp": 11, "postura": 60, "vel": 1.1, "dist": 3.6, "leve": false, "visao": 7.0,
		"ataques": [
			{"nome": "gancho", "tipo": "projetil", "aviso": 0.85, "dano": 2, "vel": 10.0, "tamanho": 1.3, "recarga": 3.2, "peso": 3, "efeitos": {"puxa": 3.0}},
			{"nome": "corrente", "tipo": "corpo", "aviso": 0.6, "alcance": 2.6, "arco": 0.1, "dano": 3, "recarga": 1.8, "peso": 2},
		],
	},
	"carcereiro": {
		"hp": 36, "postura": 180, "vel": 0.9, "dist": 2.0, "leve": false, "guarda": 0.25, "visao": 9.0, "giro": 1.6,
		"fases": [0.5], "invoca": ["cao_geada", "cao_geada"],
		"ataques": [
			{"nome": "britadeira", "tipo": "corpo_area", "aviso": 1.1, "raio": 2.0, "frente": 1.4, "dano": 5, "perigo": true, "recarga": 2.6, "peso": 3},
			{"nome": "varrida de corrente", "tipo": "corpo", "aviso": 0.8, "alcance": 3.0, "arco": -0.2, "dano": 4, "recarga": 2.0, "peso": 3},
			{"nome": "gancho de elevador", "tipo": "projetil", "aviso": 0.9, "dano": 3, "vel": 11.0, "tamanho": 1.6, "recarga": 3.5, "peso": 2, "efeitos": {"puxa": 4.0}},
			{"nome": "gancho giratório", "tipo": "area_proprio", "aviso": 1.1, "raio": 3.4, "dano": 5, "perigo": true, "dist_max": 3.3, "recarga": 4.0, "peso": 3, "fase_min": 2},
			{"nome": "estalactites", "tipo": "area_alvo", "n": 4, "aviso": 1.3, "raio": 1.1, "dano": 4, "perigo": true, "elemento": "gelo", "recarga": 3.5, "peso": 3, "fase_min": 2},
		],
	},
	# CAMADA 1 · OSSUÁRIO SUBMERSO
	"afogado_escafandro": {
		"hp": 20, "postura": 160, "vel": 0.75, "dist": 1.8, "leve": false, "guarda": 0.3, "visao": 6.0, "giro": 1.5,
		"ataques": [
			{"nome": "âncora", "tipo": "corpo_area", "aviso": 1.05, "raio": 1.7, "frente": 1.3, "dano": 5, "perigo": true, "recarga": 2.8, "peso": 3},
			{"nome": "jato de pressão", "tipo": "projetil", "aviso": 0.8, "dano": 2, "vel": 11.0, "elemento": "agua", "recarga": 2.6, "peso": 2, "efeitos": {"empurra": 2.2}},
		],
	},
	"sanguessuga_lanterna": {
		"hp": 6, "postura": 25, "vel": 1.6, "dist": 1.4, "leve": true, "visao": 4.5,
		"ataques": [
			{"nome": "bote", "tipo": "investida", "aviso": 0.45, "alcance": 3.6, "dist_min": 1.2, "dano": 3, "recarga": 2.2, "peso": 3},
			{"nome": "sugar", "tipo": "corpo", "aviso": 0.4, "alcance": 1.3, "dano": 2, "recarga": 1.4, "peso": 2, "efeitos": {"folego": 25}},
		],
	},
	"sacerdote_mare": {
		"hp": 9, "postura": 45, "vel": 1.2, "dist": 5.0, "fugir": 2.4, "leve": true, "visao": 7.0,
		"ataques": [
			{"nome": "onda", "tipo": "projetil", "aviso": 0.85, "n": 3, "espalha": 0.3, "dano": 2, "vel": 6.5, "elemento": "agua", "tamanho": 1.5, "recarga": 2.8, "peso": 3, "efeitos": {"empurra": 1.8}},
			{"nome": "maré", "tipo": "area_proprio", "aviso": 1.0, "raio": 2.5, "dano": 3, "perigo": true, "dist_max": 2.4, "elemento": "agua", "recarga": 4.5, "peso": 3, "efeitos": {"empurra": 3.0}},
		],
	},
	"leviata_cisterna": {
		"hp": 34, "postura": 160, "vel": 1.1, "dist": 3.0, "leve": false, "visao": 10.0, "giro": 2.6,
		"fases": [0.5], "invoca": ["sanguessuga_lanterna", "sanguessuga_lanterna"],
		"ataques": [
			{"nome": "mordida", "tipo": "investida", "aviso": 0.8, "alcance": 5.0, "dist_min": 1.5, "dano": 5, "perigo": true, "recarga": 2.6, "peso": 3},
			{"nome": "jato gelado", "tipo": "projetil", "aviso": 0.8, "n": 4, "seq": 0.18, "dano": 2, "vel": 10.0, "elemento": "agua", "lento": 1.2, "recarga": 2.6, "peso": 3},
			{"nome": "onda circular", "tipo": "area_proprio", "aviso": 1.1, "raio": 3.6, "dano": 4, "perigo": true, "dist_max": 3.5, "elemento": "agua", "recarga": 4.0, "peso": 3, "fase_min": 2, "efeitos": {"empurra": 3.2}},
			{"nome": "chuva da cisterna", "tipo": "area_alvo", "n": 4, "aviso": 1.3, "raio": 1.2, "dano": 3, "perigo": true, "elemento": "agua", "recarga": 4.0, "peso": 2, "fase_min": 2},
		],
	},
	# CAMADA 2 · FLORESTA PÁLIDA
	"hospedeiro_esporulado": {
		"hp": 10, "postura": 50, "vel": 0.8, "dist": 1.4, "leve": false, "visao": 5.0,
		"ao_morrer": {"explode": 2.2, "dano": 3, "elemento": "esporo", "efeitos": {"folego": 40}},
		"ataques": [
			{"nome": "agarrão", "tipo": "corpo", "aviso": 0.7, "alcance": 1.5, "dano": 3, "recarga": 2.0, "peso": 3},
			{"nome": "tosse de esporos", "tipo": "area_proprio", "aviso": 0.9, "raio": 1.9, "dano": 1, "dist_max": 1.8, "elemento": "esporo", "recarga": 4.0, "peso": 2, "efeitos": {"folego": 35}},
		],
	},
	"louva_deus_raiz": {
		"hp": 9, "postura": 45, "vel": 1.9, "dist": 1.6, "leve": true, "visao": 6.5, "recua": true,
		"ataques": [
			{"nome": "golpe duplo", "tipo": "corpo", "aviso": 0.35, "alcance": 1.9, "dano": 2, "golpes": 2, "intervalo": 0.2, "recarga": 1.6, "peso": 3},
			{"nome": "emboscada", "tipo": "teleporte", "aviso": 0.45, "dist_min": 2.8, "alcance": 1.8, "dano": 3, "recarga": 4.0, "peso": 2},
		],
	},
	"bolha_mae": {
		"hp": 10, "postura": 40, "vel": 0.8, "dist": 5.0, "fugir": 2.6, "leve": true, "visao": 7.0,
		"ao_morrer": {"divide": "bolha_cria", "n": 2},
		"ataques": [
			{"nome": "cuspe de esporos", "tipo": "projetil", "aviso": 0.8, "n": 2, "espalha": 0.3, "dano": 2, "vel": 4.5, "teleguiado": 0.8, "elemento": "esporo", "recarga": 2.8, "peso": 3, "efeitos": {"folego": 20}},
		],
	},
	"bolha_cria": {
		"hp": 3, "postura": 10, "vel": 1.8, "dist": 1.2, "leve": true, "visao": 7.0,
		"ataques": [
			{"nome": "trombada", "tipo": "investida", "aviso": 0.45, "alcance": 2.6, "dist_min": 0.8, "dano": 1, "recarga": 1.8, "peso": 3, "efeitos": {"folego": 15}},
		],
	},
	"besouro_cova": {
		"hp": 16, "postura": 150, "vel": 1.2, "dist": 1.6, "leve": false, "guarda": 0.85, "visao": 5.5, "giro": 1.3,
		"ataques": [
			{"nome": "chifrada", "tipo": "investida", "aviso": 0.75, "alcance": 4.2, "dist_min": 1.6, "dano": 4, "perigo": true, "recarga": 3.0, "peso": 2},
			{"nome": "mandíbula", "tipo": "corpo", "aviso": 0.55, "alcance": 1.6, "dano": 3, "recarga": 1.7, "peso": 3},
		],
	},
	"mae_palida": {
		"hp": 38, "postura": 170, "vel": 0.7, "dist": 3.5, "leve": false, "visao": 10.0, "giro": 1.8,
		"fases": [0.5], "invoca": ["hospedeiro_esporulado", "bolha_cria"],
		"ataques": [
			{"nome": "chicotes de raiz", "tipo": "area_alvo", "n": 3, "aviso": 1.1, "raio": 1.1, "dano": 4, "perigo": true, "recarga": 3.0, "peso": 3},
			{"nome": "onda de esporos", "tipo": "area_proprio", "aviso": 1.0, "raio": 3.2, "dano": 2, "dist_max": 3.1, "elemento": "esporo", "recarga": 4.0, "peso": 3, "efeitos": {"folego": 45}},
			{"nome": "galhada", "tipo": "corpo", "aviso": 0.75, "alcance": 2.8, "arco": -0.1, "dano": 4, "recarga": 2.2, "peso": 2},
			{"nome": "nuvem inflamável", "tipo": "projetil", "aviso": 0.9, "n": 6, "espalha": 0.5, "dano": 2, "vel": 5.0, "teleguiado": 0.5, "elemento": "esporo", "recarga": 3.8, "peso": 3, "fase_min": 2},
			{"nome": "floresta de raízes", "tipo": "area_alvo", "n": 6, "aviso": 1.2, "raio": 1.0, "dano": 4, "perigo": true, "recarga": 4.5, "peso": 2, "fase_min": 2},
		],
	},
	# CAMADA 2 · MINAS DE BRASA
	"fundidor_cego": {
		"hp": 14, "postura": 80, "vel": 0.9, "dist": 3.0, "leve": false, "visao": 4.5,
		"ataques": [
			{"nome": "despejar metal", "tipo": "area_alvo", "aviso": 1.2, "raio": 1.3, "dano": 3, "perigo": true, "elemento": "fogo", "recarga": 3.8, "peso": 3},
			{"nome": "cadinhada", "tipo": "corpo", "aviso": 0.7, "alcance": 1.8, "dano": 3, "elemento": "fogo", "recarga": 2.0, "peso": 2},
		],
	},
	"rato_escoria": {
		"hp": 3, "postura": 10, "vel": 2.8, "dist": 0.9, "leve": true, "visao": 7.0,
		"ao_morrer": {"explode": 1.8, "dano": 3, "elemento": "fogo"},
		"ataques": [
			{"nome": "corrida explosiva", "tipo": "investida", "aviso": 0.5, "alcance": 3.4, "dist_min": 0.6, "dano": 3, "elemento": "fogo", "recarga": 1.8, "peso": 3},
		],
	},
	"automato_britadeira": {
		"hp": 22, "postura": 140, "vel": 0.9, "dist": 2.2, "leve": false, "visao": 7.0, "giro": 1.4,
		"ataques": [
			{"nome": "investida imparável", "tipo": "investida", "aviso": 1.0, "alcance": 7.5, "dist_min": 2.5, "dano": 5, "perigo": true, "recarga": 3.6, "peso": 3},
			{"nome": "brocas", "tipo": "corpo", "aviso": 0.7, "alcance": 1.9, "dano": 3, "golpes": 2, "intervalo": 0.4, "recarga": 2.2, "peso": 2},
		],
	},
	# CAMADA 2 · POÇO DAS MÁQUINAS
	"drone_holofote": {
		"hp": 6, "postura": 25, "vel": 1.3, "dist": 5.5, "fugir": 3.0, "leve": true, "visao": 9.0,
		"ataques": [
			{"nome": "feixe marcador", "tipo": "projetil", "aviso": 0.9, "dano": 1, "vel": 14.0, "elemento": "eletrico", "recarga": 4.0, "peso": 3, "efeitos": {"marca": 5.0}},
		],
	},
	"soldador_corrompido": {
		"hp": 14, "postura": 70, "vel": 1.0, "dist": 2.4, "leve": false, "visao": 6.5,
		"ao_morrer": {"explode": 2.4, "dano": 4, "elemento": "fogo"},
		"ataques": [
			{"nome": "maçarico", "tipo": "projetil", "aviso": 0.7, "n": 5, "espalha": 0.32, "dano": 1, "vel": 6.0, "elemento": "fogo", "recarga": 2.2, "peso": 3},
			{"nome": "chave", "tipo": "corpo", "aviso": 0.55, "alcance": 1.7, "dano": 3, "recarga": 1.7, "peso": 2},
		],
	},
	"torreta_aranha": {
		"hp": 12, "postura": 90, "vel": 1.1, "dist": 6.0, "leve": false, "guarda": 0.6, "visao": 9.0, "giro": 1.6,
		"ataques": [
			{"nome": "rajada precisa", "tipo": "projetil", "aviso": 0.8, "n": 4, "seq": 0.15, "dano": 2, "vel": 12.0, "elemento": "eletrico", "recarga": 2.8, "peso": 3},
		],
	},
	"operario_sombra": {
		"hp": 10, "postura": 50, "vel": 1.9, "dist": 1.6, "leve": true, "guarda": 0.2, "apara": 0.25, "visao": 7.0,
		"ataques": [
			{"nome": "pé-de-cabra", "tipo": "corpo", "aviso": 0.45, "alcance": 1.8, "dano": 2, "golpes": 2, "intervalo": 0.35, "recarga": 1.7, "peso": 3},
			{"nome": "granada de fumaça", "tipo": "teleporte", "aviso": 0.5, "dist_min": 2.5, "alcance": 1.8, "dano": 3, "recarga": 4.5, "peso": 2},
		],
	},
	"protocolo_selo_zero": {
		"hp": 36, "postura": 180, "vel": 0.95, "dist": 3.5, "leve": false, "guarda": 0.3, "visao": 12.0, "giro": 1.8,
		"fases": [0.5], "invoca": ["drone_holofote", "torreta_aranha"],
		"ataques": [
			{"nome": "holofote cegante", "tipo": "projetil", "aviso": 1.0, "dano": 2, "vel": 14.0, "tamanho": 1.6, "elemento": "eletrico", "recarga": 3.5, "peso": 2, "efeitos": {"marca": 4.0}},
			{"nome": "braço-serra", "tipo": "corpo", "aviso": 0.75, "alcance": 2.8, "arco": -0.2, "dano": 4, "golpes": 2, "intervalo": 0.45, "recarga": 2.2, "peso": 3},
			{"nome": "jato criogênico", "tipo": "projetil", "aviso": 0.8, "n": 5, "espalha": 0.25, "dano": 2, "vel": 9.0, "elemento": "gelo", "lento": 1.5, "recarga": 3.0, "peso": 3},
			{"nome": "cabos eletrificados", "tipo": "area_alvo", "n": 5, "aviso": 1.2, "raio": 1.1, "dano": 4, "perigo": true, "elemento": "eletrico", "recarga": 4.0, "peso": 3, "fase_min": 2},
			{"nome": "mísseis de contenção", "tipo": "projetil", "aviso": 1.0, "n": 4, "seq": 0.22, "dano": 3, "vel": 6.0, "teleguiado": 1.4, "elemento": "eletrico", "recarga": 4.5, "peso": 2, "fase_min": 2},
		],
	},
}


static var _cache: Dictionary = {}


## Perfil com os golpes extras (AtaquesExtras) já somados.
static func de(nome: String) -> Dictionary:
	if not _cache.has(nome):
		var chave := nome if PERFIS.has(nome) else "goblin_catador"
		_cache[nome] = _armas(AtaquesExtras.aplicar(chave, PERFIS[chave]))
	return _cache[nome]


## Golpe de perto com a cara da arma de quem ataca:
##   lâmina (espada, serra, foice)  corte largo em volta do corpo
##   haste (lança, alabarda, corrente)  estocada fina e comprida à frente
##   peso (martelo, clava, cadinho)  pancada redonda no chão à frente
## Quem só atira ganha um empurrão de perto (não fica só nos projéteis).
const LAMINA := ["corte", "combo", "varrida", "dupla", "braço-serra", "golpe duplo", "corte duplo", "talho"]
const HASTE := ["estocada", "alabarda", "corrente", "galhada", "brocas", "lança", "ferrão"]
const PESO := ["pancada", "cadinhada", "chave", "pé-de-cabra", "martelo", "marretada", "clava"]


static func _armas(perfil: Dictionary) -> Dictionary:
	var p := perfil.duplicate(true)
	var tem_perto := false
	for at: Dictionary in p["ataques"]:
		if at["tipo"] in ["corpo", "corpo_area", "investida"] or at["tipo"] in AtaquesVariados.PERTO:
			tem_perto = true
		if at["tipo"] != "corpo":
			continue
		var nome: String = String(at["nome"]).to_lower()
		if _tem(nome, PESO):
			at["tipo"] = "corpo_area"
			at["raio"] = 1.25 + 0.15 * float(at.get("dano", 2))
			at["frente"] = maxf(0.9, float(at.get("alcance", 1.7)) * 0.6)
			at["aviso"] = float(at.get("aviso", 0.6)) + 0.15
		elif _tem(nome, HASTE):
			at["alcance"] = float(at.get("alcance", 1.7)) + 1.1
			at["arco"] = 0.93
			at["forma_corte"] = "estocada"
		elif _tem(nome, LAMINA):
			at["arco"] = minf(float(at.get("arco", 0.35)), -0.75)
			at["alcance"] = float(at.get("alcance", 1.7)) + 0.2
			at["forma_corte"] = "giro"
	if not tem_perto:
		p["ataques"].append({"nome": "empurrão", "tipo": "corpo_area", "aviso": 0.55, "raio": 1.2, "frente": 0.6,
			"dano": 2, "recarga": 2.4, "peso": 4, "efeitos": {"empurra": 1.6}})
	return p


static func _tem(nome: String, lista: Array) -> bool:
	for k: String in lista:
		if nome.contains(k):
			return true
	return false
