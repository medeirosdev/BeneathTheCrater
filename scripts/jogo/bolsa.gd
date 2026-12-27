class_name Bolsa
extends RefCounted
## A bolsa do explorador é a arma dele. Tudo que vai dentro dela (armas e
## essências) muda o golpe; o equipamento (bolsa, capacete, amuleto) soma
## stats. Elementos iguais sobem de nível e elementos diferentes se combinam.
## Quando o explorador morre, tudo fica com o corpo.

const MAX_ESPACOS := 12
## Espaços do cinto (consumíveis). Eles aparecem na barra de atalhos.
const CINTO := 6
## Barra de atalhos (teclas 1..6): consumíveis, armas e escudos.
const ATALHOS := 6

const ELEMENTOS := {
	"fogo": {"nome": "Fogo", "cor": Color("#ff7a1f"), "efeito": "queimam"},
	"gelo": {"nome": "Gelo", "cor": Color("#7fe8ff"), "efeito": "congelam"},
	"meteoro": {"nome": "Meteoro", "cor": Color("#ff3b2f"), "efeito": "explodem em área"},
	"abismo": {"nome": "Abismo", "cor": Color("#b45cff"), "efeito": "roubam vida"},
}

## Combinações de dois elementos e o bônus que dão.
const COMBOS := {
	"fogo+gelo": {"nome": "Choque Térmico", "texto": "+1 de dano"},
	"fogo+meteoro": {"nome": "Erupção", "texto": "a explosão também queima"},
	"gelo+meteoro": {"nome": "Granizo", "texto": "a explosão também congela"},
	"abismo+fogo": {"nome": "Chama Faminta", "texto": "queimar também cura"},
}

## Armas e essências dentro da bolsa.
var itens: Array[Dictionary] = []
## Mochila de reserva: guarda o que não está em uso (gemas, armas e
## equipamentos extras). Não soma stats nem entra no golpe.
const ESTOQUE := 18
var estoque: Array[Dictionary] = []
## Consumíveis no cinto (iguais se empilham somando as cargas).
var cinto: Array[Dictionary] = []
## Atalhos 1..6: referências a itens que o explorador carrega ({} = vazio).
var atalhos: Array = []
## Equipamento: "bolsa", "capacete", "amuleto" e "bolso" (uma arma de reserva
## para quando a bolsa é arremessada). Dictionary vazio = nada.
## Stats somados da árvore passiva do explorador (entram em stat()).
var passivas: Dictionary = {}
## "bolso" é a arma na MÃO (nome antigo mantido nos dados).
var equipado := {"bolsa": Itens.saco_inicial(), "capacete": {}, "amuleto": {}, "bolso": Itens.arma_inicial(), "escudo": {}}


func _init() -> void:
	arrumar_atalhos()


func capacidade() -> int:
	return clampi(int(equipado["bolsa"]["stats"].get("capacidade", 4.0)), 1, MAX_ESPACOS)


func cheia() -> bool:
	return itens.size() >= capacidade()


## Vai para dentro da bolsa (armas e essências)?
static func vai_dentro(item: Dictionary) -> bool:
	return Itens.categoria(item) in ["arma", "essencia"]


func adicionar(item: Dictionary) -> bool:
	if cheia() or not vai_dentro(item):
		return false
	itens.append(item)
	return true


## Equipa e devolve o que estava no lugar (vazio se nada). Se a nova bolsa
## for menor, o que não couber também é devolvido (em "sobra").
func equipar(item: Dictionary) -> Dictionary:
	var slot := Itens.categoria(item)
	var antigo: Dictionary = equipado[slot]
	equipado[slot] = item
	var sobra: Array[Dictionary] = []
	while itens.size() > capacidade():
		sobra.append(itens.pop_back())
	return {"antigo": antigo, "sobra": sobra}


## Guarda um consumível no cinto (empilha se já houver um igual).
func guardar_cinto(item: Dictionary) -> bool:
	for c in cinto:
		if c["base"] == item["base"]:
			c["cargas"] = int(c["cargas"]) + int(item.get("cargas", 1))
			return true
	if cinto.size() >= CINTO:
		return false
	cinto.append(item)
	return true


## Gasta uma carga do espaço `i`; devolve o item (vazio se não havia).
func gastar_cinto(i: int) -> Dictionary:
	if i < 0 or i >= cinto.size():
		return {}
	var it: Dictionary = cinto[i]
	it["cargas"] = int(it["cargas"]) - 1
	if it["cargas"] <= 0:
		cinto.remove_at(i)
	return it


func remover(item: Dictionary) -> void:
	itens.erase(item)
	estoque.erase(item)


func estoque_cheio() -> bool:
	return estoque.size() >= ESTOQUE


func guardar_estoque(item: Dictionary) -> bool:
	if estoque_cheio() or Itens.categoria(item) == "consumivel":
		return false
	estoque.append(item)
	return true


## Move um item entre a bolsa e a mochila. Devolve "" ou o motivo.
func transferir(item: Dictionary) -> String:
	if itens.has(item):
		if estoque_cheio():
			return "A mochila está cheia"
		itens.erase(item)
		estoque.append(item)
		return ""
	if estoque.has(item):
		if Itens.categoria(item) == "consumivel":
			return "Consumíveis vão no cinto"
		if cheia():
			return "A bolsa está cheia"
		estoque.erase(item)
		itens.append(item)
		return ""
	return "Escolha um item da bolsa ou da mochila"


## Organiza bolsa e mochila: por categoria, depois raridade e força.
func organizar() -> void:
	var ordem := {"arma": 0, "escudo": 1, "essencia": 2, "gema": 3, "bolsa": 4, "capacete": 5, "amuleto": 6}
	var cmp := func(a: Dictionary, b: Dictionary) -> bool:
		var ca: int = ordem.get(Itens.categoria(a), 9)
		var cb: int = ordem.get(Itens.categoria(b), 9)
		if ca != cb:
			return ca < cb
		if a["raridade"] != b["raridade"]:
			return a["raridade"] > b["raridade"]
		return Itens.poder(a) + a.get("nivel", 0) > Itens.poder(b) + b.get("nivel", 0)
	itens.sort_custom(cmp)
	estoque.sort_custom(cmp)


## Gemas guardadas (bolsa não aceita gemas; ficam na mochila).
func gemas() -> Array[Dictionary]:
	var lista: Array[Dictionary] = []
	for it in estoque:
		if Itens.categoria(it) == "gema":
			lista.append(it)
	return lista


## Tira tudo (ao morrer) e devolve o que havia; o novo explorador começa com
## um saco de lona.
func esvaziar() -> Array[Dictionary]:
	var tudo: Array[Dictionary] = itens.duplicate()
	tudo.append_array(cinto)
	tudo.append_array(estoque)
	cinto.clear()
	estoque.clear()
	for slot: String in equipado:
		var it: Dictionary = equipado[slot]
		if not it.is_empty() and not (slot == "bolsa" and it["base"] == "saco_lona" and it["raridade"] == 0) \
				and not (slot == "bolso" and it["material"] == "ferro_velho" and it["raridade"] == 0 and it["base"] == Itens.base_inicial):
			tudo.append(it)
	itens.clear()
	equipado = {"bolsa": Itens.saco_inicial(), "capacete": {}, "amuleto": {}, "bolso": Itens.arma_inicial(), "escudo": {}}
	return tudo


## Põe uma arma da bolsa no bolso; a que estava no bolso volta para a bolsa.
func por_no_bolso(item: Dictionary) -> void:
	if not itens.has(item) or Itens.categoria(item) != "arma":
		return
	itens.erase(item)
	var antiga: Dictionary = equipado["bolso"]
	equipado["bolso"] = item
	if not antiga.is_empty():
		itens.append(antiga)


func tirar_do_bolso() -> bool:
	if equipado["bolso"].is_empty() or cheia():
		return false
	itens.append(equipado["bolso"])
	equipado["bolso"] = {}
	return true


## Soma de um stat em tudo que conta (bolsa + equipamento; o bolso não conta,
## ele só vale quando a bolsa foi arremessada).
func stat(nome: String) -> float:
	var total: float = passivas.get(nome, 0.0)
	for it in itens:
		# equipamento guardado na bolsa (para vender) não soma
		if vai_dentro(it):
			total += it["stats"].get(nome, 0.0)
	for slot: String in equipado:
		var it: Dictionary = equipado[slot]
		if slot != "bolso" and not it.is_empty():
			total += it["stats"].get(nome, 0.0)
	return total


func tem_poder(poder: String) -> bool:
	for slot: String in equipado:
		if equipado[slot].get("poder", "") == poder:
			return true
	for it in itens:
		if vai_dentro(it) and it.get("poder", "") == poder:
			return true
	return false


func nivel(elemento: String) -> int:
	return int(stat(elemento))


## Elementos presentes, do mais forte ao mais fraco.
func elementos() -> Array[String]:
	var lista: Array[String] = []
	for el: String in ELEMENTOS:
		if nivel(el) > 0:
			lista.append(el)
	lista.sort_custom(func(a, b): return nivel(a) > nivel(b))
	return lista


func tem_combo(a: String, b: String) -> bool:
	return nivel(a) > 0 and nivel(b) > 0


func combos() -> Array[String]:
	var lista: Array[String] = []
	for chave: String in COMBOS:
		var par := chave.split("+")
		if tem_combo(par[0], par[1]):
			lista.append(COMBOS[chave]["nome"])
	return lista


## Dano do golpe de bolsa: 1 + a melhor arma inteira + 35% das outras +
## peso da bolsa e do equipamento (+1 do Choque Térmico).
func dano() -> int:
	var danos: Array[float] = []
	for it in itens:
		if vai_dentro(it):
			danos.append(it["stats"].get("dano", 0.0))
	danos.sort()
	danos.reverse()
	var total := 1.0
	for i in danos.size():
		total += danos[i] if i == 0 else danos[i] * 0.35
	for slot: String in equipado:
		if slot != "bolso" and not equipado[slot].is_empty():
			total += equipado[slot]["stats"].get("dano", 0.0)
	if tem_combo("fogo", "gelo"):
		total += 1.0
	total += passivas.get("dano", 0.0)
	return maxi(1, roundi(total))


## Cor média dos elementos (pesada pelo nível); alpha = força da aura.
func cor_aura() -> Color:
	var soma := Color(0, 0, 0, 0)
	var total := 0
	for el in elementos():
		var n := nivel(el)
		var c: Color = ELEMENTOS[el]["cor"]
		soma += Color(c.r * n, c.g * n, c.b * n, 0)
		total += n
	if total == 0:
		return Color(0, 0, 0, 0)
	return Color(soma.r / total, soma.g / total, soma.b / total, minf(1.6, 0.45 + 0.18 * total))


## "Dano 4 · Fogo II · Gelo I  —  Choque Térmico"
func descricao_golpe() -> String:
	var partes: Array[String] = ["Dano %d" % dano()]
	for el in elementos():
		partes.append("%s %s" % [ELEMENTOS[el]["nome"], _romano(nivel(el))])
	var texto := " · ".join(partes)
	var c := combos()
	if not c.is_empty():
		texto += "   —   " + " · ".join(c)
	return texto


static func _romano(n: int) -> String:
	var r := ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]
	return r[n] if n < r.size() else str(n)


# --- Barra de atalhos ---------------------------------------------------------------

## Pode ir num atalho? (consumível, arma ou escudo)
static func cabe_no_atalho(item: Dictionary) -> bool:
	return Itens.categoria(item) in ["consumivel", "arma", "escudo"]


## O explorador ainda carrega este item (mesma instância)?
func carrega(item: Dictionary) -> bool:
	if item.is_empty():
		return false
	for lista: Array in [cinto, itens, estoque]:
		for it in lista:
			if is_same(it, item):
				return true
	for slot: String in equipado:
		if is_same(equipado[slot], item):
			return true
	return false


func indice_atalho(item: Dictionary) -> int:
	for i in atalhos.size():
		if is_same(atalhos[i], item):
			return i
	return -1


## Põe o item num atalho livre (se couber e ainda não estiver na barra).
func auto_atalho(item: Dictionary) -> void:
	if item.is_empty() or not cabe_no_atalho(item) or indice_atalho(item) >= 0:
		return
	for i in atalhos.size():
		if (atalhos[i] as Dictionary).is_empty():
			atalhos[i] = item
			return


## Coloca (ou tira, se já estava ali) o item no atalho `i`.
func definir_atalho(i: int, item: Dictionary) -> void:
	if i < 0 or i >= ATALHOS:
		return
	if is_same(atalhos[i], item):
		atalhos[i] = {}
		return
	var antes := indice_atalho(item)
	if antes >= 0:
		# troca de lugar com o que estava no destino
		atalhos[antes] = atalhos[i]
	atalhos[i] = item


## Tira o que não está mais com o explorador e garante consumíveis e a arma da mão.
func arrumar_atalhos() -> void:
	while atalhos.size() < ATALHOS:
		atalhos.append({})
	for i in atalhos.size():
		if not carrega(atalhos[i]):
			atalhos[i] = {}
	for c in cinto:
		auto_atalho(c)
	auto_atalho(equipado["bolso"])

