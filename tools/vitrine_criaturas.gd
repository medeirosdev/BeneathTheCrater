extends SceneTree
## Fotografa criaturas de perto, numa grade (frente 3/4).
## Uso: DISPLAY=:1 godot --path . --script tools/vitrine_criaturas.gd -- --nomes=a,b,c --saida=/tmp/c.png

const TAM := 320
const COLUNAS := 6

var _saida := "/tmp/criaturas.png"
var _nomes: PackedStringArray = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=")
		if p.size() == 2 and p[0] == "saida":
			_saida = p[1]
		elif p.size() == 2 and p[0] == "nomes":
			_nomes = p[1].split(",")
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
	amb.environment.glow_enabled = true
	mundo.add_child(amb)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50, 30, 0)
	mundo.add_child(sol)
	var cam := Camera3D.new()
	mundo.add_child(cam)
	var linhas := ceili(_nomes.size() / float(COLUNAS))
	var grade := Image.create(TAM * mini(COLUNAS, _nomes.size()), TAM * linhas, false, Image.FORMAT_RGBA8)
	for i in _nomes.size():
		var rig := ModelosVoxel.rig(_nomes[i])
		mundo.add_child(rig)
		await process_frame
		var caixa := AABB()
		var primeiro := true
		for mi in rig.find_children("*", "MeshInstance3D", true, false):
			var b: AABB = (mi as MeshInstance3D).global_transform * (mi as MeshInstance3D).get_aabb()
			caixa = b if primeiro else caixa.merge(b)
			primeiro = false
		var alto := clampf(caixa.end.y, 0.6, 4.0)
		var centro := Vector3(0, alto * 0.5, 0)
		cam.position = centro + Vector3(1.1, 0.7, 1.5).normalized() * alto * 1.5
		cam.look_at(centro)
		await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		grade.blit_rect(img, Rect2i(0, 0, TAM, TAM), Vector2i((i % COLUNAS) * TAM, (i / COLUNAS) * TAM))
		rig.queue_free()
		await process_frame
	grade.save_png(_saida)
	print("vitrine salva em ", _saida)
	quit()
