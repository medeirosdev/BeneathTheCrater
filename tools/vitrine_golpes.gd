extends Node3D
## Vitrine dos golpes de cada arma: uma linha por passo do combo, colunas são
## quadros do golpe (o 4º é o contato).
## Captura: godot --path . res://tools/vitrine_golpes.tscn -- --arma=lanca --captura=x.png [--vista=lado|cima]

const QUADROS := [0.0, 0.2, 0.32, -1.0, 0.6, 0.75, 0.9]
var _captura := ""
var _arma := "lanca"
var _vista := "lado"
var _t := 0.0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var p := arg.trim_prefix("--").split("=", true, 1)
		if p.size() == 2:
			match p[0]:
				"captura": _captura = p[1]
				"arma": _arma = p[1]
				"vista": _vista = p[1]
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#1a2030")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#b0c0e0")
	env.ambient_light_energy = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-45, 30, 0)
	add_child(sol)
	var golpes: Array = GolpesArmas.GOLPES[_arma]
	var anims: Array = _anims()
	for i in golpes.size():
		for j in QUADROS.size():
			var rig := ModelosVoxel.rig("explorador")
			add_child(rig)
			rig.position = Vector3(j * 2.6, 0, -i * 3.2)
			rig.rotation.y = PI * 0.5 if _vista == "lado" else PI * 0.75
			var item := Itens._montar(_arma, "ferro", 2, [], [], 3)
			rig.arma = "corpo"
			rig.duas_maos = Itens.BASES[_arma].get("duas_maos", false)
			ModelosItens.prender(rig, item, true)
			rig.velocidade = 0.0
			var est: int = anims[i % anims.size()]
			var q: float = QUADROS[j]
			if q == 0.0:
				continue
			rig.tocar(est)
			rig.passo_golpe = i
			rig._p = RigVoxel.CONTATO_ARMA[est] if q < 0.0 else q
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = maxf(golpes.size() * 3.4, 7.0)
	var cx := (QUADROS.size() - 1) * 2.6 * 0.5
	var cz := -(golpes.size() - 1) * 3.2 * 0.5
	cam.position = Vector3(cx, 9.0, cz + 9.0)
	add_child(cam)
	cam.look_at(Vector3(cx, 0.9, cz))
	get_window().size = Vector2i(1700, maxi(500, golpes.size() * 300))


func _anims() -> Array:
	var tabela: Dictionary = load("res://scenes/mundo/exploracao.gd").GOLPES_ARMA
	var g: Dictionary = tabela[_arma]
	if g.has("passos"):
		return (g["passos"] as Array).map(func(p: Dictionary): return p["anim"])
	return g["anims"]


func _process(delta: float) -> void:
	_t += delta
	if _captura != "" and _t > 1.0:
		get_viewport().get_texture().get_image().save_png(_captura)
		get_tree().quit()
