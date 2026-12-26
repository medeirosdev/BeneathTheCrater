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
		"ataques": [
			{"nome": "pancada", "tipo": "corpo_area", "aviso": 1.1, "raio": 1.8, "frente": 1.3, "dano": 5, "perigo": true, "elemento": "meteoro", "recarga": 2.8, "peso": 2},
			{"nome": "varrida", "tipo": "corpo", "aviso": 0.75, "alcance": 2.2, "arco": 0.0, "dano": 3, "recarga": 1.9, "peso": 3},
			{"nome": "chuva de rochas", "tipo": "area_alvo", "n": 3, "aviso": 1.5, "raio": 1.2, "dano": 3, "perigo": true, "elemento": "meteoro", "recarga": 6.0, "peso": 1, "so_chefe": true},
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
}


static func de(nome: String) -> Dictionary:
	return PERFIS.get(nome, PERFIS["goblin_catador"])
