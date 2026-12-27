class_name Graficos
extends RefCounted
## Qualidade gráfica (Alta / Média / Baixa), salva em user://config.cfg.
## Alta: tudo ligado (SMAA). Média: sem névoa volumétrica, FXAA.
## Baixa: sem névoa, sem SSAO, sem sombras dinâmicas e resolução 3D a 80%.
## Sombras de luzes pontuais (fogueira, farol) só na Alta.

const NOMES := ["Baixa", "Média", "Alta"]
const CONFIG := "user://config.cfg"

static var qualidade := -1


static func atual() -> int:
	if qualidade < 0:
		var cfg := ConfigFile.new()
		cfg.load(CONFIG)
		qualidade = clampi(int(cfg.get_value("graficos", "qualidade", 2)), 0, 2)
	return qualidade


static func trocar() -> int:
	qualidade = (atual() + 2) % 3
	var cfg := ConfigFile.new()
	cfg.load(CONFIG)
	cfg.set_value("graficos", "qualidade", qualidade)
	cfg.save(CONFIG)
	return qualidade


## Aplica no ambiente, no viewport e em todas as luzes abaixo de `raiz`.
static func aplicar(raiz: Node, env: Environment) -> void:
	var q := atual()
	var vp := raiz.get_viewport()
	if env:
		env.volumetric_fog_enabled = q >= 2
		env.ssao_enabled = q >= 1
	# SMAA: borda limpa nos voxels sem o custo do MSAA (que pesava ~5 ms)
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_SMAA if q >= 2 else Viewport.SCREEN_SPACE_AA_FXAA
	vp.scaling_3d_scale = 1.0 if q >= 1 else 0.8
	for luz: Light3D in raiz.find_children("*", "Light3D", true, false):
		if not luz.has_meta("sombra"):
			luz.set_meta("sombra", luz.shadow_enabled)
		# sombras de tocha/fogueira/farol (caras) só na Alta; a da lua na Média
		var minimo := 1 if luz is DirectionalLight3D else 2
		luz.shadow_enabled = luz.get_meta("sombra") and q >= minimo
