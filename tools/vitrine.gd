extends SceneTree
## Vitrine: fotografa o explorador com uma arma em vários quadros de cada
## animação e junta tudo numa grade (para achar arma solta da mão, poses ruins).
## Uso: DISPLAY=:1 godot --path . --script tools/vitrine.gd -- --arma=espada --saida=/tmp/v.png [--na_mao=1]

const TAM := 300
const QUADROS := [0.1, 0.25, 0.3, 0.55, 0.7, 0.9]

var _arma := "espada"
var _saida := "/tmp/vitrine.png"
var _estados: Array = []
var _na_mao := true


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=")
		if p.size() == 2:
			match p[0]:
				"arma": _arma = p[1]
				"saida": _saida = p[1]
				"estados": _estados = Array(p[1].split(","))
				"na_mao": _na_mao = p[1] == "1"
	_rodar.call_deferred()


func _rodar() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(TAM, TAM)
	vp.transparent_bg = false
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var mundo := Node3D.new()
	vp.add_child(mundo)
	var amb := WorldEnvironment.new()
	amb.environment = Environment.new()
	amb.environment.background_mode = Environment.BG_COLOR
	amb.environment.background_color = Color("#20242c")
	amb.environment.ambient_light_color = Color(0.7, 0.7, 0.8)
	amb.environment.ambient_light_energy = 0.8
	mundo.add_child(amb)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50, 30, 0)
	mundo.add_child(sol)
	var chao := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(4, 4)
	chao.mesh = pm
	mundo.add_child(chao)
	var cam := Camera3D.new()
	cam.position = Vector3(1.55, 1.45, 1.75)
	mundo.add_child(cam)
	cam.look_at(Vector3(0, 0.8, 0.15))

	var rig := ModelosVoxel.rig("explorador")
	mundo.add_child(rig)
	await process_frame
	var item := Itens._montar(_arma, "aco", 2, [], [], 1)
	var cat := Itens.categoria(item)
	if cat == "arma":
		ModelosItens.prender(rig, item, _na_mao)
	var dados: Dictionary = Itens.BASES[_arma]
	if _na_mao:
		rig.arma = _arma if _arma in ["arco", "besta"] else "corpo"
		rig.duas_maos = dados.get("duas_maos", false)
	if _estados.is_empty():
		_estados = ["PARADO", "CORTE", "VARRER", "ESTOCADA", "PANCADA", "DISPARO", "FORTE", "ROLAR", "BEBER", "APARAR"]
	var grade := Image.create(TAM * QUADROS.size(), TAM * _estados.size(), false, Image.FORMAT_RGBA8)
	rig.velocidade = 0.0
	for li in _estados.size():
		var est: int = RigVoxel.Estado[_estados[li]]
		for ci in QUADROS.size():
			rig.parar_acao()
			if est > RigVoxel.Estado.ANDAR:
				rig.tocar(est)
				rig._p = QUADROS[ci]
			rig.andando = false
			await process_frame
			await RenderingServer.frame_post_draw
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			grade.blit_rect(img, Rect2i(0, 0, TAM, TAM), Vector2i(ci * TAM, li * TAM))
	grade.save_png(_saida)
	print("vitrine salva em ", _saida)
	quit()
