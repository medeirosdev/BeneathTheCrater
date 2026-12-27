class_name PreAquecer
extends RefCounted
## Gera em segundo plano (WorkerThreadPool) os modelos voxel que o andar vai
## usar: pisos, paredes, tanques dos lagos e as criaturas. Assim entrar numa
## sala nova não trava o jogo montando malhas pela primeira vez.
## Os caches (Sala._malhas, ModelosVoxel._cache/_rigs) são protegidos por `trava`.

static var trava := Mutex.new()
static var _tarefas: Array[int] = []
## Ao sair da cena: para de gerar no próximo modelo.
static var _cancelar := false


static func iniciar(andar: Dictionary) -> void:
	_cancelar = false
	VoxelBuilder.material()
	VoxelBuilder.material_rig()
	# carregar scripts dentro da thread trava a saída do jogo: toca neles aqui
	var _s := CriaturasCamadas.S + DecorBiomas.S
	var chaves: Array[String] = ["arco"]
	for nome: String in Biomas.por_id(andar.get("bioma", "gelo")).get("decor", []):
		if not chaves.has(nome):
			chaves.append(nome)
	for pre in ["chao", "parede", "mureta", "borda"]:
		for n in range(1, 4):
			chaves.append("%s_%d" % [pre, n])
	for nome in ["pilar", "porta_selada", "bau", "tocha", "fogueira", "chama", "velas", "ossos", "corda", "cristais_gelo", "saco_moedas", "explorador_caido"]:
		chaves.append(nome)
	var tanques: Array = []
	var rigs: Array[String] = ["mercador", "mimico"]
	for def: Dictionary in andar["salas"]:
		for nome: String in def.get("inimigos", []):
			if not rigs.has(nome):
				rigs.append(nome)
		if def["tipo"] == "lago":
			var w: int = def["largura"]
			var d: int = def["profundidade"]
			var cx := w / 2
			var cz := d / 2
			for fx in [Vector2i(1, cx - 1), Vector2i(cx + 1, w - 2)]:
				for fz in [Vector2i(1, cz - 1), Vector2i(cz + 1, d - 2)]:
					if fx.y >= fx.x and fz.y >= fz.x:
						var sx: int = fx.y - fx.x + 1
						var sz: int = fz.y - fz.x + 1
						tanques.append(["tanque_%d_%d_%d" % [sx, sz, def["id"] % 3], sx, sz, def["id"] % 3])
	_tarefas.append(WorkerThreadPool.add_task(_trabalhar.bind(chaves, tanques, rigs), false, "pre_aquecer"))


static func _trabalhar(chaves: Array[String], tanques: Array, rigs: Array[String]) -> void:
	for ch in chaves:
		if _cancelar:
			return
		Sala._malha(ch)
	for t: Array in tanques:
		if Sala.malha_em_cache(t[0]) == null:
			Sala.guardar_malha(t[0], ModelosVoxel.tanque(t[1] * 20, t[2] * 20, 90 + t[3]))
	for nome in rigs:
		if _cancelar:
			return
		if CriaturasVoxel.existe(nome):
			ModelosVoxel.cena_rig(nome)


## Espera as tarefas terminarem (ao sair da cena).
## A thread pode estar esperando a fila do RenderingServer, que só anda com a
## thread principal livre: então drena a fila enquanto espera (sem travar).
static func esperar() -> void:
	_cancelar = true
	for t in _tarefas:
		var limite := Time.get_ticks_msec() + 4000
		while not WorkerThreadPool.is_task_completed(t) and Time.get_ticks_msec() < limite:
			RenderingServer.force_sync()
			OS.delay_msec(2)
		WorkerThreadPool.wait_for_task_completion(t)
	_tarefas.clear()
