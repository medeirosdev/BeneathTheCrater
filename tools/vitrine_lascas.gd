extends SceneTree
## Fotografa criaturas com pedaços arrancados (buracos dos golpes).
## Uso: DISPLAY=:1 godot --path . --script tools/vitrine_lascas.gd -- --saida=/tmp/l.png

const TAM := 360
const BICHOS := ["goblin_catador", "golem_meteorito", "aranha_cristal", "acolito_meteoro"]

var _saida := "/tmp/lascas.png"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=")
		if p.size() == 2 and p[0] == "saida":
			_saida = p[1]
	_rodar.call_deferred()


func _rodar() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(TAM, TAM)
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
	var cam := Camera3D.new()
	mundo.add_child(cam)
	var grade := Image.create(TAM * BICHOS.size(), TAM * 2, false, Image.FORMAT_RGBA8)
	for i in BICHOS.size():
		var rig := ModelosVoxel.rig(BICHOS[i])
		mundo.add_child(rig)
		await process_frame
		var alto := 1.6 if BICHOS[i].begins_with("golem") else 1.0
		cam.position = Vector3(1.4, 1.2, 1.8) * alto * 1.2
		cam.look_at(Vector3(0, 0.7 * alto, 0))
		for linha in 2:
			if linha == 1:
				rig.definir_miolo(Color(0.4, 0.04, 0.04))
				for k in 4:
					var ponto := Vector3(randf_range(-0.3, 0.3), randf_range(0.4, 1.2) * alto, 0) + Vector3(1.4, 0, 1.8).normalized() * 1.2
					rig.abrir_buraco(ponto, 2.2 + k * 0.5)
			await process_frame
			await RenderingServer.frame_post_draw
			var img := vp.get_texture().get_image()
			img.convert(Image.FORMAT_RGBA8)
			grade.blit_rect(img, Rect2i(0, 0, TAM, TAM), Vector2i(i * TAM, linha * TAM))
		rig.queue_free()
		await process_frame
	grade.save_png(_saida)
	print("vitrine salva em ", _saida)
	quit()
