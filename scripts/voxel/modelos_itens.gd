class_name ModelosItens
extends RefCounted
## Modelos voxel dos itens: cada base tem uma forma; o material pinta o metal
## (ou o tecido) e a raridade acende gemas, runas e bordas.
## Armas e amuletos: 1 voxel = 0,045 m, em pé (lâmina para cima).
## Capacetes: 1 voxel = 0,1 m, na escala da cabeça do explorador.

const MADEIRA := Color("#6b4429")
const MADEIRA_ESC := Color("#4a2d1a")
const COURO := Color("#3e281b")
const CORRENTE := Color("#9a8f80")

static var _cache: Dictionary = {}


static func malha(item: Dictionary) -> ArrayMesh:
	var chave := "%s|%s|%d|%s" % [item["base"], item["material"], item["raridade"], item.get("unico", false)]
	if not _cache.has(chave):
		_cache[chave] = _criar(item)
	return _cache[chave]


## Escala para mostrar o item no chão (capacetes são modelados no tamanho real).
static func escala_chao(item: Dictionary) -> float:
	match Itens.categoria(item):
		"capacete": return 0.55
		"essencia": return 0.7
	return 1.0


static func _criar(item: Dictionary) -> ArrayMesh:
	var base: String = item["base"]
	var r: int = item["raridade"]
	var rar := Itens.cor_raridade(r)
	var cor := Color("#8a9099")
	var brilho_mat := 0.0
	if Itens.MATERIAIS.has(item["material"]):
		cor = Itens.MATERIAIS[item["material"]]["cor"]
		brilho_mat = Itens.MATERIAIS[item["material"]].get("brilho", 0.0)
	elif Itens.TECIDOS.has(item["material"]):
		cor = Itens.TECIDOS[item["material"]]["cor"]
	var cat := Itens.categoria(item)
	if cat == "essencia":
		return ModelosVoxel.obter("item_" + base)
	var v := VoxelBuilder.new(0.1 if cat == "capacete" else 0.045)
	match base:
		"espada": _espada(v, cor, brilho_mat, rar, r, 22, 2)
		"adaga": _espada(v, cor, brilho_mat, rar, r, 11, 1)
		"machado": _machado(v, cor, brilho_mat, rar, r)
		"martelo": _martelo(v, cor, brilho_mat, rar, r)
		"lanca": _lanca(v, cor, brilho_mat, rar, r)
		"foice": _foice(v, cor, brilho_mat, rar, r)
		"picareta": _picareta(v, cor, brilho_mat, rar, r)
		"cajado": _cajado(v, cor, brilho_mat, rar, r)
		"maca": _maca(v, cor, brilho_mat, rar, r)
		"arco": _arco(v, cor, brilho_mat, rar, r)
		"amuleto", "talisma", "medalhao", "anel": _amuleto(v, base, cor, brilho_mat, rar, r)
		"saco_lona", "bolsa_couro", "mochila", "alforje": _bolsa(v, base, cor, rar, r)
		_: _capacete(v, base, cor, brilho_mat, rar, r)
	if r >= 3 and cat == "arma":
		v.veias(rar, 2.5 + r, 17 + r, 0.09, 0.3)
	return v.construir()


static func _gema(v: VoxelBuilder, p: Vector3i, rar: Color, r: int) -> void:
	v.por(p, rar, 1.0 + r * 0.9, 0.1)


static func _cabo(v: VoxelBuilder, y0: int, y1: int, cor := COURO) -> void:
	for y in range(y0, y1 + 1):
		var c := cor if y % 2 == 0 else cor.darkened(0.25)
		v.caixa(Vector3i(-1, y, -1), Vector3i(0, y, 0), c)


static func _espada(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int, comp: int, larg: int) -> void:
	_cabo(v, 1, 4)
	_gema(v, Vector3i(-1, 0, -1), rar, r)
	v.caixa(Vector3i(-1, 0, 0), Vector3i(0, 0, 0), cor.darkened(0.3))
	v.caixa(Vector3i(-3 - larg, 5, -1), Vector3i(2 + larg, 5, 0), cor.darkened(0.2), bm)
	if r >= 2:
		_gema(v, Vector3i(-1, 5, 1), rar, r)
	for y in range(6, 6 + comp):
		var w := larg if y < 6 + comp - 2 else 0
		v.caixa(Vector3i(-1 - w + 1, y, 0), Vector3i(w, y, 0), cor, bm, 0.2)
		v.caixa(Vector3i(-1, y, -1), Vector3i(0, y, -1), cor.darkened(0.15), bm, 0.2)
	if larg >= 2:
		for y in range(7, 6 + comp - 3):
			v.pintar(Vector3i(0, y, 0), cor.darkened(0.35))
	if r >= 4:
		for y in range(6, 6 + comp, 2):
			v.pintar(Vector3i(larg, y, 0), rar.lerp(Color.WHITE, 0.3), 2.5)


static func _machado(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int) -> void:
	_cabo(v, 0, 20, MADEIRA)
	for y in range(13, 22):
		var alcance := 3 + int(4.0 * sin((y - 13) / 8.0 * PI))
		v.caixa(Vector3i(1, y, -1), Vector3i(alcance, y, 0), cor, bm, 0.25)
		v.por(Vector3i(alcance, y, -1), cor.lightened(0.3), bm + (1.5 if r >= 4 else 0.0), 0.15)
	v.caixa(Vector3i(-4, 16, -1), Vector3i(-2, 18, 0), cor.darkened(0.25), bm)
	_gema(v, Vector3i(-1, 17, 1), rar, r)


static func _martelo(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int) -> void:
	_cabo(v, 0, 15, MADEIRA)
	v.caixa(Vector3i(-5, 15, -2), Vector3i(4, 20, 1), cor, bm, 0.35)
	v.caixa(Vector3i(-6, 16, -1), Vector3i(5, 19, 0), cor.darkened(0.2), bm)
	_gema(v, Vector3i(-1, 17, 2), rar, r)
	_gema(v, Vector3i(0, 18, 2), rar, r)


static func _lanca(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int) -> void:
	_cabo(v, 0, 28, MADEIRA)
	v.caixa(Vector3i(-2, 28, -1), Vector3i(1, 28, 0), rar, 0.5 + r * 0.6)
	for y in range(29, 37):
		var w := 2 - absi(y - 31) / 2
		v.caixa(Vector3i(-1 - maxi(w, 0), y, 0), Vector3i(maxi(w, 0), y, 0), cor, bm, 0.2)
		v.caixa(Vector3i(-1, y, -1), Vector3i(0, y, -1), cor.darkened(0.2), bm)


static func _foice(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int) -> void:
	_cabo(v, 0, 24, MADEIRA_ESC)
	for i in 15:
		var t := i / 14.0
		var x := int(t * 11.0)
		var y := 24 - int(t * t * 9.0)
		v.caixa(Vector3i(x, y, -1), Vector3i(x, y + 2 - int(t * 2.0), 0), cor, bm, 0.2)
	_gema(v, Vector3i(-1, 23, 1), rar, r)


static func _picareta(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int) -> void:
	_cabo(v, 0, 18, MADEIRA)
	for x in range(-8, 8):
		var y := 19 - int(pow(absf(x + 0.5) / 8.0, 2.0) * 4.0)
		v.caixa(Vector3i(x, y, -1), Vector3i(x, y + 1, 0), cor, bm, 0.3)
	_gema(v, Vector3i(-1, 19, 1), rar, r)


static func _cajado(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int) -> void:
	_cabo(v, 0, 22, MADEIRA)
	for a in 4:
		var ang := a * PI * 0.5
		v.linha(Vector3(0, 22, 0), Vector3(cos(ang) * 2.5, 27, sin(ang) * 2.5), cor, bm)
	v.cristal(Vector3(-0.5, 23, -0.5), Vector3(0, 1, 0), 6.0, 1.6, rar.lerp(Color("#8fe3ff"), 0.3), 1.5 + r * 0.6)


static func _maca(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int) -> void:
	_cabo(v, 0, 12)
	v.esfera(Vector3(-0.5, 15.5, -0.5), 3.4, cor, bm)
	for d: Vector3i in [Vector3i(4, 0, 0), Vector3i(-5, 0, 0), Vector3i(0, 0, 3), Vector3i(0, 0, -4), Vector3i(0, 4, 0)]:
		v.por(Vector3i(-1, 15, -1) + d, cor.lightened(0.3), bm + (1.0 if r >= 3 else 0.0), 0.2)
	_gema(v, Vector3i(-1, 16, 2), rar, r)


## Arco em pé: duas hastes curvas de madeira, punho de couro e a corda.
static func _arco(v: VoxelBuilder, cor: Color, bm: float, rar: Color, r: int) -> void:
	for y in range(0, 31):
		var t := (y - 15.0) / 15.0
		var x := int(round(4.0 * (1.0 - t * t)))
		var c := MADEIRA if absf(t) > 0.15 else COURO
		v.caixa(Vector3i(x, y, -1), Vector3i(x + 1, y, 0), c)
		if absf(t) > 0.85:
			v.por(Vector3i(x, y, 0), cor, bm, 0.2)
		v.por(Vector3i(-1, y, 0), Color("#e8e0c8"), 0.0, 0.6)
	_gema(v, Vector3i(4, 15, 1), rar, r)
	if r >= 3:
		for y in [5, 25]:
			v.por(Vector3i(3, y, 1), rar, 1.5 + r * 0.5, 0.1)


static func _amuleto(v: VoxelBuilder, base: String, cor: Color, bm: float, rar: Color, r: int) -> void:
	if base == "anel":
		for i in 16:
			var a := i / 16.0 * TAU
			v.por(Vector3i(roundi(cos(a) * 4.0), roundi(sin(a) * 4.0) + 5, 0), cor, bm, 0.2)
		v.esfera(Vector3(0, 10, 0), 1.6, rar, 1.0 + r * 0.8, 0.1)
		return
	for i in 28:
		var a := i / 28.0 * TAU
		v.por(Vector3i(roundi(cos(a) * 6.0), roundi(sin(a) * 7.0) + 14, 0), CORRENTE, 0.0, 0.3)
	match base:
		"amuleto":
			for y in range(0, 7):
				var w := int(3.0 * sin(y / 6.0 * PI) + 0.5)
				v.caixa(Vector3i(-w, y, -1), Vector3i(w, y, 0), rar, 0.8 + r * 0.7, 0.1)
			v.caixa(Vector3i(-1, 7, -1), Vector3i(1, 7, 0), cor, bm)
		"talisma":
			v.caixa(Vector3i(-3, 0, -1), Vector3i(3, 6, 0), cor, bm, 0.4)
			v.caixa(Vector3i(-1, 2, 1), Vector3i(1, 4, 1), rar, 1.0 + r * 0.8)
			v.por(Vector3i(0, 5, 1), rar, 1.0 + r * 0.8)
			v.por(Vector3i(0, 1, 1), rar, 1.0 + r * 0.8)
		_:
			for x in range(-4, 5):
				for y in range(-4, 5):
					if Vector2(x, y).length() <= 4.2:
						v.caixa(Vector3i(x, y + 4, -1), Vector3i(x, y + 4, 0), cor, bm, 0.25)
			v.esfera(Vector3(0, 4, 1), 1.8, rar, 1.0 + r * 0.8, 0.1)


static func _bolsa(v: VoxelBuilder, base: String, cor: Color, rar: Color, r: int) -> void:
	match base:
		"mochila":
			v.caixa(Vector3i(-6, 0, -3), Vector3i(5, 14, 3), cor)
			v.caixa(Vector3i(-6, 10, 4), Vector3i(5, 14, 4), cor.darkened(0.25))
			v.caixa(Vector3i(-4, 2, 4), Vector3i(3, 7, 5), cor.darkened(0.15))
			v.caixa_espelho(Vector3i(-5, 0, -4), Vector3i(-4, 14, -4), COURO)
		"alforje":
			for lado in [-1, 1]:
				v.elipsoide(Vector3(lado * 5.5, 6, 0), Vector3(4.2, 6, 3.5), cor)
			v.caixa(Vector3i(-3, 9, -2), Vector3i(2, 11, 1), COURO)
		"bolsa_couro":
			v.elipsoide(Vector3(0, 6, 0), Vector3(7, 6, 3.5), cor)
			v.caixa(Vector3i(-7, 8, 2), Vector3i(6, 11, 3), cor.darkened(0.25))
			v.caixa(Vector3i(-1, 7, 4), Vector3i(0, 8, 4), CORRENTE, 0.0, 0.3)
		_:
			v.elipsoide(Vector3(0, 7, 0), Vector3(6.5, 7, 5.5), cor)
			v.caixa(Vector3i(-1, 14, -1), Vector3i(0, 16, 0), cor.darkened(0.3))
			v.caixa(Vector3i(-2, 13, -2), Vector3i(1, 13, 1), COURO)
	if r >= 1:
		v.veias(rar, 0.6 + r * 0.7, 5 + r, 0.05, 0.25)


## Capacetes na escala do explorador (0,1 m), base em y = 0.
static func _capacete(v: VoxelBuilder, base: String, cor: Color, bm: float, rar: Color, r: int) -> void:
	match base:
		"capacete_minerador":
			v.elipsoide(Vector3(-0.5, 0, -0.5), Vector3(6.6, 5.2, 6.2), cor, bm, 0.35)
			v.esvaziar(Vector3i(-8, -6, -8), Vector3i(8, -1, 8))
			v.caixa(Vector3i(-7, 0, -7), Vector3i(6, 0, 7), cor.darkened(0.3))
			v.esvaziar(Vector3i(-6, 0, -6), Vector3i(5, 0, 6))
			v.caixa(Vector3i(-2, 1, 5), Vector3i(1, 4, 7), Color("#2a2a2a"))
			v.caixa(Vector3i(-1, 2, 8), Vector3i(0, 3, 8), Color("#fff4c8"), 6.0, 0.05)
			v.caixa(Vector3i(-8, 1, -1), Vector3i(7, 1, 0), rar, 0.4 + r * 0.6)
		"elmo":
			v.elipsoide(Vector3(-0.5, 0, -0.5), Vector3(6.4, 6.0, 6.2), cor, bm, 0.3)
			v.esvaziar(Vector3i(-8, -7, -8), Vector3i(8, -1, 8))
			v.caixa(Vector3i(-1, -2, 5), Vector3i(0, 2, 6), cor.darkened(0.2), bm)
			v.caixa(Vector3i(-7, -2, -2), Vector3i(-6, 1, 3), cor.darkened(0.2), bm)
			v.caixa(Vector3i(5, -2, -2), Vector3i(6, 1, 3), cor.darkened(0.2), bm)
			v.caixa(Vector3i(-1, 5, -6), Vector3i(0, 7, 4), rar, 0.4 + r * 0.6)
		"capuz_peles":
			v.elipsoide(Vector3(-0.5, 0, -0.5), Vector3(6.8, 5.5, 6.4), Color("#d8d0bd"), 0.0, 0.9)
			v.esvaziar(Vector3i(-8, -7, -8), Vector3i(8, -1, 8))
			for p: Vector3i in v.voxels.keys():
				if VoxelBuilder.aleatorio(p, 3) > 0.6:
					v.pintar(p, Color("#b9ae98"))
			v.caixa(Vector3i(-7, 0, -7), Vector3i(6, 1, 6), cor)
			v.esvaziar(Vector3i(-5, 0, -5), Vector3i(4, 1, 4))
			if r >= 2:
				v.veias(rar, 0.5 + r * 0.6, 9, 0.05, 0.25)
		_:
			# máscara com visor grande
			for x in range(-6, 6):
				for y in range(-5, 6):
					if Vector2(x + 0.5, y + 0.5).length() <= 6.2:
						v.por(Vector3i(x, y, 6), cor, bm, 0.3)
						if Vector2(x + 0.5, y + 0.5).length() <= 3.6:
							v.pintar(Vector3i(x, y, 6), rar.lerp(Color("#a59cf0"), 0.4), 0.8 + r * 0.6)
			v.caixa(Vector3i(-7, -1, -6), Vector3i(-7, 1, 5), COURO)
			v.caixa(Vector3i(6, -1, -6), Vector3i(6, 1, 5), COURO)
