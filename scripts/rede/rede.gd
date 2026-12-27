extends Node
## Autoload "Rede": co-op em rede local (LAN). Um jogador hospeda, os outros
## entram pelo IP. Todos descem a mesma seed; o anfitrião decide inimigos,
## salas e eventos, e cada um controla o próprio explorador.

signal lista_mudou
signal conectado
signal falhou(motivo: String)
signal desconectado(motivo: String)

const PORTA := 24680
const MAX_JOGADORES := 4
## Cor do capuz de cada jogador (o anfitrião é laranja, o capuz original).
const CORES := [Color("#ff8a2a"), Color("#3aa8ff"), Color("#5fe35f"), Color("#c070ff")]

## Em partida co-op (o jogo usa isso para sincronizar).
var ativo := false
## id -> {"nome", "arma", "cor"}
var jogadores: Dictionary = {}
var nome_local := "Explorador"
var arma_local := "arco"


func _ready() -> void:
	multiplayer.peer_connected.connect(_ao_conectar_peer)
	multiplayer.peer_disconnected.connect(_ao_desconectar_peer)
	multiplayer.connected_to_server.connect(_ao_entrar)
	multiplayer.connection_failed.connect(func():
		_fechar()
		falhou.emit("Não foi possível conectar"))
	multiplayer.server_disconnected.connect(func():
		_fechar()
		desconectado.emit("O anfitrião saiu da partida"))


func em_rede() -> bool:
	return multiplayer.has_multiplayer_peer() and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer


func anfitriao() -> bool:
	return em_rede() and multiplayer.is_server()


func meu_id() -> int:
	return multiplayer.get_unique_id() if em_rede() else 1


func hospedar() -> String:
	_fechar()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(PORTA, MAX_JOGADORES - 1)
	if err != OK:
		return "Não deu para abrir a porta %d (já está em uso?)" % PORTA
	multiplayer.multiplayer_peer = peer
	jogadores = {1: {"nome": nome_local, "arma": arma_local, "cor": 0}}
	lista_mudou.emit()
	return ""


func entrar(ip: String) -> String:
	_fechar()
	ip = ip.strip_edges()
	if ip.is_empty():
		ip = "127.0.0.1"
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, PORTA)
	if err != OK:
		return "Endereço inválido"
	multiplayer.multiplayer_peer = peer
	return ""


func sair() -> void:
	_fechar()
	lista_mudou.emit()


func _fechar() -> void:
	ativo = false
	jogadores.clear()
	if multiplayer.has_multiplayer_peer():
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


## IPs desta máquina na rede local (para mostrar a quem vai hospedar).
func meus_ips() -> Array[String]:
	# rede de casa primeiro; pontes virtuais (Docker, 172.16-31) só se não houver outra
	var casa: Array[String] = []
	var virtuais: Array[String] = []
	for ip in IP.get_local_addresses():
		if ip.count(".") != 3 or ip.begins_with("127.") or ip.begins_with("169.254"):
			continue
		var p := ip.split(".")
		if p[0] == "172" and int(p[1]) >= 16 and int(p[1]) <= 31:
			virtuais.append(ip)
		elif ip.begins_with("192.168.") or ip.begins_with("10."):
			casa.push_front(ip)
		else:
			casa.append(ip)
	return casa if not casa.is_empty() else virtuais


func cor_de(id: int) -> Color:
	return CORES[int(jogadores.get(id, {}).get("cor", 0)) % CORES.size()]


func definir_arma(base: String) -> void:
	arma_local = base
	_reenviar_meus_dados()


func definir_nome(nome: String) -> void:
	nome = nome.strip_edges()
	nome_local = nome if nome != "" else "Explorador"
	_reenviar_meus_dados()


## Nome/arma mudaram na sala de espera: todos precisam ver.
func _reenviar_meus_dados() -> void:
	if not em_rede() or ativo:
		return
	if anfitriao():
		if jogadores.has(1):
			jogadores[1]["nome"] = nome_local
			jogadores[1]["arma"] = arma_local
		_lista.rpc(jogadores)
		lista_mudou.emit()
	else:
		_registrar.rpc_id(1, nome_local, arma_local)


# --- Conexão ---------------------------------------------------------------------

func _ao_entrar() -> void:
	_registrar.rpc_id(1, nome_local, arma_local)
	conectado.emit()


func _ao_conectar_peer(_id: int) -> void:
	pass


func _ao_desconectar_peer(id: int) -> void:
	if jogadores.erase(id) and anfitriao():
		_lista.rpc(jogadores)
	lista_mudou.emit()


@rpc("any_peer", "reliable")
func _registrar(nome: String, arma: String) -> void:
	if not anfitriao():
		return
	var id := multiplayer.get_remote_sender_id()
	if ativo:
		# partida já começou: não dá para entrar no meio
		_recusar.rpc_id(id, "A expedição já começou")
		return
	var cor := 1
	var usadas: Array = jogadores.values().map(func(j): return j["cor"])
	while cor in usadas:
		cor += 1
	if jogadores.has(id):
		cor = jogadores[id]["cor"]
	jogadores[id] = {"nome": nome, "arma": arma, "cor": cor}
	_lista.rpc(jogadores)
	lista_mudou.emit()


@rpc("authority", "reliable")
func _lista(lista: Dictionary) -> void:
	jogadores = lista
	lista_mudou.emit()


@rpc("authority", "reliable")
func _recusar(motivo: String) -> void:
	_fechar()
	falhou.emit(motivo)


# --- Começar ---------------------------------------------------------------------

## Só o anfitrião: todos descem juntos com a mesma seed.
func comecar(semente: int) -> void:
	if not anfitriao():
		return
	if semente == 0:
		randomize()
		semente = randi() % 1000000
	_comecar.rpc(semente)


@rpc("authority", "call_local", "reliable")
func _comecar(semente: int) -> void:
	ativo = true
	EstiloUI.seed_escolhida = semente
	Itens.base_inicial = arma_local
	get_tree().change_scene_to_file("res://scenes/mundo/exploracao.tscn")
