extends Node3D
## Pose de teste: explorador com arma/escudo em guarda ou parado.
## godot --path . res://tools/vitrine_pose.tscn -- --arma=espada --escudo=escudo_redondo --guarda=1 --captura=x.png

var _captura := ""
var _t := 0.0
var _carga := -1.0
var _cam := ""
var _ang := INF


func _ready() -> void:
	var arma := "espada"
	var escudo := ""
	var guarda := false
	for arg in OS.get_cmdline_user_args():
		var p := arg.trim_prefix("--").split("=", true, 1)
		if p.size() == 2:
			match p[0]:
				"captura": _captura = p[1]
				"arma": arma = p[1]
				"escudo": escudo = p[1]
				"guarda": guarda = p[1] == "1"
				"carga": _carga = float(p[1])
				"cam": _cam = p[1]
				"ang": _ang = deg_to_rad(float(p[1]))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#1a2030")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b0c0e0")
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-45, 30, 0)
	add_child(sol)
	var angulos := [0.0, PI * 0.5, PI, -PI * 0.5]
	if _ang != INF:
		angulos = [_ang]
	for i in angulos.size():
		var rig := ModelosVoxel.rig("explorador")
		add_child(rig)
		rig.position = Vector3(i * 2.4, 0, 0)
		rig.rotation.y = angulos[i]
		if arma != "":
			rig.arma = arma if arma in ["arco", "besta"] else "corpo"
			ModelosItens.prender(rig, Itens._montar(arma, "ferro", 2, [], [], 3), true)
		if escudo != "":
			ModelosItens.prender_escudo(rig, Itens._montar(escudo, "ferro", 2, [], [], 3), true)
		rig.guarda = guarda
		if _carga >= 0.0:
			rig.carga = _carga
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 5.0
	cam.position = Vector3(3.6, 4.0, 6.0)
	add_child(cam)
	cam.look_at(Vector3(3.6, 0.9, 0))
	if _ang != INF:
		cam.size = 2.6
		var dir := Vector3(0.0, sin(1.25), cos(1.25)) if _cam != "lado" else Vector3(0, 0.15, 1).normalized()
		cam.position = Vector3(0, 0.9, 0) + dir * 10.0
		cam.look_at(Vector3(0, 0.9, 0))
		get_window().size = Vector2i(700, 700)
	elif _cam == "jogo":
		cam.size = 3.2
		cam.position = Vector3(3.6, 0.9, 0) + Vector3(0.0, sin(0.9), cos(0.9)) * 10.0
		cam.look_at(Vector3(3.6, 0.9, 0))
	elif _cam == "perto":
		cam.size = 2.2
		cam.position = Vector3(2.4, 1.2, 6.0)
		cam.look_at(Vector3(2.4, 1.0, 0))
	if _ang == INF:
		get_window().size = Vector2i(1400, 500)


func _process(delta: float) -> void:
	_t += delta
	if _captura != "" and _t > 1.0:
		get_viewport().get_texture().get_image().save_png(_captura)
		get_tree().quit()
