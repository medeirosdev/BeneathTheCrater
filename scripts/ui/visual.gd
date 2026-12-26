class_name Visual
extends RefCounted
## Brilho geral do jogo, num lugar só. Para experimentar:
##   - no jogo: Esc > "Visual" (setas para ajustar, salva sozinho);
##   - no código: mude os PADROES abaixo (valem quando não há config salva).
##
## brilho   = multiplica a emissão de TODOS os voxels (shader global brilho_emissao)
## exposicao = exposição do tonemap (claridade geral da cena)
## glow     = força do bloom/halo em volta das coisas que brilham

const CONFIG := "user://config.cfg"
const PADROES := {"brilho": 0.7, "exposicao": 1.0, "glow": 0.6}
const LIMITES := {"brilho": [0.0, 2.0], "exposicao": [0.5, 2.0], "glow": [0.0, 2.0]}
const PASSO := 0.1
const NOMES := {"brilho": "Brilho dos objetos", "exposicao": "Exposição", "glow": "Halo (glow)"}

static var _valores: Dictionary = {}


static func valor(chave: String) -> float:
	if _valores.is_empty():
		var cfg := ConfigFile.new()
		cfg.load(CONFIG)
		for k: String in PADROES:
			_valores[k] = float(cfg.get_value("visual", k, PADROES[k]))
	return _valores[chave]


static func ajustar(chave: String, passos: int) -> float:
	var lim: Array = LIMITES[chave]
	_valores[chave] = clampf(snappedf(valor(chave) + PASSO * passos, 0.05), lim[0], lim[1])
	var cfg := ConfigFile.new()
	cfg.load(CONFIG)
	for k: String in PADROES:
		cfg.set_value("visual", k, valor(k))
	cfg.save(CONFIG)
	return _valores[chave]


static func restaurar() -> void:
	for k: String in PADROES:
		_valores[k] = PADROES[k]
	ajustar("brilho", 0)


static func texto(chave: String) -> String:
	return "%s: %d%%" % [NOMES[chave], roundi(valor(chave) * 100.0)]


static func aplicar(env: Environment) -> void:
	RenderingServer.global_shader_parameter_set("brilho_emissao", valor("brilho"))
	if env:
		env.tonemap_exposure = valor("exposicao")
		env.glow_intensity = valor("glow")
