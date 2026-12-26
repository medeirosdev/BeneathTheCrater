extends SceneTree
## Mede o ponto mais baixo do corpo em cada animação (procura poses que
## atravessam o chão). Uso: godot --headless --path . --script tools/teste_chao.gd

func _initialize() -> void:
	_rodar.call_deferred()


func _rodar() -> void:
	await process_frame
	for nome in ["explorador", "explorador_corrompido", "goblin_catador", "golem_meteorito"]:
		var rig := ModelosVoxel.rig(nome)
		root.add_child(rig)
		await process_frame
		for estado in RigVoxel.Estado.values():
			var nome_estado: String = RigVoxel.Estado.keys()[estado]
			if nome_estado in ["MORRER"]:
				continue
			rig.tocar(RigVoxel.Estado.PARADO)
			rig._process(0.05)
			rig.tocar(estado)
			var menor := INF
			for i in 60:
				rig._process(0.02)
				menor = minf(menor, _fundo(rig))
			if menor < -0.12:
				print("%-22s %-14s desce até %.2f m" % [nome, nome_estado, menor])
		rig.queue_free()
	quit()


func _fundo(rig: Node3D) -> float:
	var menor := INF
	for mi: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree():
			continue
		var aabb := mi.get_aabb()
		for k in 8:
			var p := mi.global_transform * aabb.get_endpoint(k)
			menor = minf(menor, p.y - rig.global_position.y)
	return menor
