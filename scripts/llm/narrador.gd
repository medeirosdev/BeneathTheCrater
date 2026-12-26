class_name Narrador
extends Node
## Narrador local: pede a uma LLM rodando no Ollama o nome de cada andar e o
## título, a descrição e um "sussurro" de cada sala. A geração usa a seed
## (mesma seed = mesmo texto) e fica guardada em cache. Sem Ollama, o jogo
## segue com os textos prontos do GeradorAndar.
##
## A LLM só escreve texto, num JSON com formato fixo (schema): o mapa,
## os inimigos e os itens continuam vindo do gerador por seed.

signal sala_narrada(id: int)
signal andar_narrado(nome: String, intro: String)
signal estado_mudou(ativo: bool)

const URL := "http://127.0.0.1:11434"
const MODELO := "qwen2.5:3b"
const CACHE := "user://narrador_cache.json"
## Muda quando os prompts mudam (invalida o cache antigo).
const VERSAO := "v3"
const EXEMPLOS := """Exemplos do estilo certo:
{"titulo": "Cripta dos Nomes Riscados", "descricao": "O gelo guarda rostos que ainda parecem respirar.", "sussurro": "Mais um nome para a tampa."}
{"titulo": "Poço da Brasa Velha", "descricao": "Um braseiro teima em queimar onde nada mais queima.", "sussurro": "Quem acendeu isso não subiu de volta."}
{"titulo": "Ponte do Último Passo", "descricao": "Lá embaixo, o vermelho pulsa como um coração enterrado.", "sussurro": "Não olhe. Ele olha de volta."}"""
const CONTEXTO := "Você é o narrador de Beneath the Crater, um roguelike sombrio. Um meteoro matou metade do planeta e a outra metade congelou numa era glacial. Os sobreviventes vivem dentro da cratera. Os andares de baixo são selados e vigiados, e só exploradores escolhidos descem. Quem morre fica para trás com seus itens. Tom: frio, sombrio, poético, frases curtas. Escreva em português do Brasil, sem emojis e sem aspas."

const DICAS_TIPO := {
	"entrada": "o fundo da corda por onde os exploradores descem",
	"salao": "um salão de pilares com um braseiro",
	"cripta": "uma cripta congelada cheia de sarcófagos com nomes de exploradores",
	"lago": "um salão alagado com tanques de água escura e gelada",
	"cristais": "uma caverna de cristais de gelo que brilham",
	"ponte": "uma ponte estreita sobre um abismo com brilho vermelho lá no fundo",
	"acampamento": "um acampamento com fogueira onde um mercador vende coisas de mortos",
	"escada": "a câmara da porta selada, vigiada por um golem guardião",
}

## A LLM respondeu e tem o modelo.
var ativo := false
var _verificado := false
var _fila: Array[Dictionary] = []
var _ocupado := false
var _http: HTTPRequest
var _cache: Dictionary = {}


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 60.0
	add_child(_http)
	_ler_cache()
	_verificar()


## Pede os textos de um andar inteiro. O que já está em cache entra na hora.
func narrar_andar(andar: Dictionary) -> void:
	_fila.clear()
	var seed_andar: int = andar["seed"]
	var numero: int = andar["numero"]
	var tipos: Array[String] = []
	for s: Dictionary in andar["salas"]:
		tipos.append(s["tipo"])
	var chave_andar := "%s|andar|%d|%d" % [VERSAO, seed_andar, numero]
	_pedir(chave_andar, _prompt_andar(numero, tipos), hash([seed_andar, numero]), {
		"type": "object",
		"properties": {"nome": {"type": "string"}, "intro": {"type": "string"}},
		"required": ["nome", "intro"],
	}, func(d: Dictionary):
		var nome := _limpar(d.get("nome", ""), 40)
		var intro := _limpar(d.get("intro", ""), 140)
		if _bom(nome, 4) and not nome.to_lower().begins_with("andar"):
			andar["nome"] = nome
			andar["intro"] = intro
			andar_narrado.emit(nome, intro))
	# salas: da entrada para longe (a ordem em que o jogador costuma chegar)
	var salas: Array = andar["salas"].duplicate()
	for s: Dictionary in salas:
		var chave := "%s|sala|%d|%d|%d" % [VERSAO, seed_andar, numero, s["id"]]
		_pedir(chave, _prompt_sala(s, numero), s["semente"], {
			"type": "object",
			"properties": {"titulo": {"type": "string"}, "descricao": {"type": "string"}, "sussurro": {"type": "string"}},
			"required": ["titulo", "descricao", "sussurro"],
		}, func(d: Dictionary):
			var titulo := _limpar(d.get("titulo", ""), 40)
			var descricao := _limpar(d.get("descricao", ""), 130)
			var sussurro := _limpar(d.get("sussurro", ""), 110)
			if not _bom(titulo, 3):
				return
			s["titulo"] = titulo
			# descrição ruim (repete o título, fala "sala", cita o andar): fica a pronta
			if _bom(descricao, 12) and descricao.to_lower() != titulo.to_lower() and descricao.split(" ", false).size() >= 6:
				s["descricao"] = descricao
			if _bom(sussurro, 6) and sussurro.split(" ", false).size() >= 3:
				s["sussurro"] = sussurro
			s["narrada"] = true
			sala_narrada.emit(s["id"]))


## Epitáfio de um explorador morto. Devolve na hora um texto montado com o
## que aconteceu (causa, estilo, o que o Corrompido viu); se o Ollama estiver
## ativo, pede uma versão melhor e chama `ao_receber` quando chegar.
func narrar_morte(info: Dictionary, ao_receber: Callable) -> String:
	var pronto := _epitafio(info)
	if ativo:
		var prompt := "%s\n\nEscreva o epitáfio (2 frases curtas, no máximo 30 palavras) do explorador nº %d, que morreu no andar %d (%s), morto por %s. Estilo dele: %s. %s Responda em JSON com o campo texto." % [
			CONTEXTO, info["n"], info["andar"], info.get("bioma", ""), info["causa"], info["estilo_txt"],
			"Um explorador corrompido o observava e aprendeu com ele." if info.get("corrompido", false) else ""]
		_fila.push_front({"chave": "%s|morte|%d|%d" % [VERSAO, info["n"], Time.get_ticks_msec()], "prompt": prompt,
			"semente": hash([info["n"], info["andar"]]), "schema": {"type": "object", "properties": {"texto": {"type": "string"}}, "required": ["texto"]},
			"cb": func(d: Dictionary):
				var t := _limpar(d.get("texto", ""), 180)
				if _bom(t, 12):
					ao_receber.call(t)})
		_proximo()
	return pronto


func _epitafio(info: Dictionary) -> String:
	var est: Dictionary = info["estilo"]
	var frases := {
		"ataque": "Golpeava sem parar. O abismo gosta dos impacientes.",
		"aparo": "Aparou %d golpes. O último não quis ser aparado." % est.get("aparo", 0),
		"rola": "Rolou %d vezes pelo gelo. Não foi o bastante." % est.get("rola", 0),
		"frasco": "Bebeu %d frascos. A sede não salva ninguém." % est.get("frasco", 0),
		"longe": "Lutava de longe. A morte veio de perto.",
	}
	var maior := "ataque"
	var valor := -1.0
	for k in frases:
		var v: float = est.get(k, 0) * (2.0 if k in ["aparo", "frasco", "longe"] else 1.0)
		if v > valor:
			valor = v
			maior = k
	var inicio := "%s encerrou a descida do explorador nº %d." % [String(info["causa"]).capitalize() if info["causa"] != "armadilha" else "Uma armadilha", info["n"]]
	var fim: String = frases[maior]
	if info.get("corrompido", false):
		fim += " O Corrompido viu tudo. Ele vai lembrar."
	return inicio + " " + fim


## Texto aproveitável? (sem metalinguagem, sem número de andar, sem inglês óbvio)
func _bom(texto: String, minimo: int) -> bool:
	if texto.length() < minimo:
		return false
	var t := texto.to_lower()
	for ruim in ["sala do", "a sala", "andar 1", "andar 2", "andar 3", "json", "título", "titulo", "descrição", "sussurro", "explorador chega"]:
		if t.contains(ruim):
			return false
	# palavras coladas em inglês (ex.: FreezeCrypto)
	var re := RegEx.create_from_string("[a-z][A-Z]")
	return re.search(texto) == null


func _prompt_andar(numero: int, tipos: Array[String]) -> String:
	var lugares: Array[String] = []
	for t in _unicos(tipos):
		lugares.append(DICAS_TIPO.get(t, t))
	return "%s\n\nExemplos de nome de andar: Galerias do Primeiro Frio, Ossuário Submerso, A Garganta Vermelha.\n\nProfundidade: andar %d. Lugares deste andar: %s.\nDê um nome evocativo a este andar (2 a 5 palavras, sem a palavra andar) e uma frase de abertura sombria (até 18 palavras).\nResponda só com JSON: {\"nome\": \"...\", \"intro\": \"...\"}" % [
		CONTEXTO, numero, "; ".join(lugares)]


func _prompt_sala(s: Dictionary, numero: int) -> String:
	var inimigos: Array[String] = []
	for nome: String in s["inimigos"]:
		inimigos.append(CriaturasVoxel.INFO[nome]["titulo"])
	var itens: Array[String] = []
	for it: Dictionary in s["itens"]:
		itens.append(it["nome"])
	var profundidade := "perto da superfície" if numero <= 1 else ("fundo" if numero <= 3 else "muito fundo, onde poucos chegaram")
	var partes := "Lugar: %s, %s." % [DICAS_TIPO.get(s["tipo"], s["tipo"]), profundidade]
	if not inimigos.is_empty():
		partes += " Criaturas: %s." % ", ".join(_unicos(inimigos))
	if not itens.is_empty():
		partes += " No chão há: %s." % ", ".join(itens)
	if not s["baus"].is_empty():
		partes += " Há um baú."
	return "%s\n\n%s\n\n%s\n\nEscreva para este lugar: um título evocativo (2 a 5 palavras, não use a palavra sala), uma descrição sensorial (uma frase de até 14 palavras, no presente, sem repetir o título) e um sussurro estranho que se ouve quando tudo fica quieto (frase curta, como se alguém falasse).\nResponda só com JSON no mesmo formato dos exemplos." % [
		CONTEXTO, EXEMPLOS, partes]


func _unicos(lista: Array[String]) -> Array[String]:
	var r: Array[String] = []
	for x in lista:
		if not r.has(x):
			r.append(x)
	return r


## Tira aspas, quebras de linha e corta no limite.
func _limpar(texto: Variant, limite: int) -> String:
	var t := str(texto).strip_edges().replace("\n", " ").replace("\"", "").replace("“", "").replace("”", "")
	if t.length() > limite:
		t = t.substr(0, limite).strip_edges()
		var corte := t.rfind(" ")
		if corte > limite / 2:
			t = t.substr(0, corte)
	return t


# --- Fila de pedidos ----------------------------------------------------------------

func _pedir(chave: String, prompt: String, semente: int, schema: Dictionary, ao_receber: Callable) -> void:
	if _cache.has(chave):
		ao_receber.call(_cache[chave])
		return
	_fila.append({"chave": chave, "prompt": prompt, "semente": semente, "schema": schema, "cb": ao_receber})
	_proximo()


func _proximo() -> void:
	if _ocupado or _fila.is_empty() or not ativo:
		return
	_ocupado = true
	var p: Dictionary = _fila.pop_front()
	var corpo := {
		"model": MODELO,
		"prompt": p["prompt"],
		"format": p["schema"],
		"stream": false,
		"options": {"temperature": 0.7, "seed": absi(p["semente"]) % 2147483647, "num_predict": 160},
		"keep_alive": "10m",
	}
	var cb := func(resultado: int, codigo: int, _cab: PackedStringArray, dados: PackedByteArray):
		_ocupado = false
		if resultado != HTTPRequest.RESULT_SUCCESS or codigo != 200:
			_desligar()
			return
		var resposta: Variant = JSON.parse_string(dados.get_string_from_utf8())
		if resposta is Dictionary:
			var texto: Variant = JSON.parse_string(str(resposta.get("response", "")))
			if texto is Dictionary:
				_cache[p["chave"]] = texto
				_salvar_cache()
				(p["cb"] as Callable).call(texto)
		_proximo()
	_http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	var erro := _http.request(URL + "/api/generate", ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(corpo))
	if erro != OK:
		_http.request_completed.disconnect(cb)
		_ocupado = false
		_desligar()


## Vê se o Ollama está rodando e se tem o modelo.
func _verificar() -> void:
	var cb := func(resultado: int, codigo: int, _cab: PackedStringArray, dados: PackedByteArray):
		_verificado = true
		if resultado == HTTPRequest.RESULT_SUCCESS and codigo == 200:
			var r: Variant = JSON.parse_string(dados.get_string_from_utf8())
			if r is Dictionary:
				for m: Dictionary in r.get("models", []):
					if str(m.get("name", "")).begins_with(MODELO):
						ativo = true
		estado_mudou.emit(ativo)
		if ativo:
			print("Narrador: Ollama com %s ativo" % MODELO)
		else:
			print("Narrador: Ollama/%s não encontrado, usando textos prontos" % MODELO)
		_proximo()
	_http.request_completed.connect(cb, CONNECT_ONE_SHOT)
	if _http.request(URL + "/api/tags") != OK:
		_http.request_completed.disconnect(cb)
		_verificado = true
		estado_mudou.emit(false)


func _desligar() -> void:
	if ativo:
		print("Narrador: perdeu a conexão com o Ollama, usando textos prontos")
	ativo = false
	_fila.clear()
	estado_mudou.emit(false)


func _ler_cache() -> void:
	if not FileAccess.file_exists(CACHE):
		return
	var dados: Variant = JSON.parse_string(FileAccess.get_file_as_string(CACHE))
	if dados is Dictionary:
		_cache = dados


func _salvar_cache() -> void:
	var f := FileAccess.open(CACHE, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(_cache))
