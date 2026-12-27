class_name ModelosVoxel
extends RefCounted
## Catálogo dos modelos voxel do jogo (cenário e objetos). Cada função devolve
## um ArrayMesh. Criaturas animadas: ModelosVoxel.rig(nome), ver CriaturasVoxel.
## Escala: 1 voxel = 0,1 m (personagens ~1,8 m; peças de dungeon 2 x 2 m).

const S := 0.1
## Objetos estáticos. As criaturas ficam em CriaturasVoxel.INFO.
const NOMES: Array[String] = [
	"chao_pedra", "parede_pedra", "pilar", "porta_selada", "bau", "bau_aberto", "caixote",
	"fogueira", "chama", "tocha", "cristais_gelo", "saco_moedas", "tanque_agua",
]

static var _cache: Dictionary = {}
static var _rigs: Dictionary = {}

# Paleta compartilhada
const PELE := Color("#d9a27e")
const PELO := Color("#d8d0bd")
const COURO := Color("#5a3a26")
const COURO_ESC := Color("#3e281b")
const METAL := Color("#4a4d52")
const METAL_ESC := Color("#2e3138")
const OURO := Color("#d4a94a")
const BOTA := Color("#2b2320")
const CALCA := Color("#3d3a40")
const OLHO := Color("#16161c")
const GELO := Color("#bfe6f7")
const GELO_BRILHO := Color("#8fe3ff")
const PEDRA := Color("#4b5059")
const PEDRA_CLARA := Color("#626873")
const PEDRA_ESC := Color("#2c3037")
const MADEIRA := Color("#6b4429")
const MADEIRA_CLARA := Color("#9a7350")
const FOGO := Color("#ff6a1f")
const FOGO_CLARO := Color("#ffd36b")


static func obter(nome: String) -> ArrayMesh:
	PreAquecer.trava.lock()
	var m: ArrayMesh = _cache.get(nome)
	PreAquecer.trava.unlock()
	if m != null:
		return m
	m = criar(nome)
	PreAquecer.trava.lock()
	if _cache.has(nome):
		m = _cache[nome]
	else:
		_cache[nome] = m
	PreAquecer.trava.unlock()
	return m


static func criar(nome: String) -> ArrayMesh:
	if CriaturasVoxel.existe(nome):
		return CriaturasVoxel.builder(nome).construir()
	match nome:
		"chao_pedra": return chao_pedra(1)
		"parede_pedra": return parede_pedra(1)
		"pilar": return pilar()
		"porta_selada": return porta_selada()
		"bau": return bau()
		"bau_aberto": return bau_aberto()
		"caixote": return caixote()
		"fogueira": return fogueira()
		"chama": return chama()
		"tocha": return tocha()
		"cristais_gelo": return cristais_gelo()
		"saco_moedas": return saco_moedas()
		"tanque_agua": return tanque_agua()
		"arco": return arco()
		"sarcofago": return sarcofago(false)
		"sarcofago_aberto": return sarcofago(true)
		"velas": return velas()
		"ossos": return ossos()
		"lanterna_apagada": return DecorBiomas.lanterna_apagada()
		"viga": return DecorBiomas.viga()
		"musgo": return DecorBiomas.musgo()
		"cogumelo_gigante": return DecorBiomas.cogumelo_gigante()
		"cogumelos": return DecorBiomas.cogumelos()
		"raizes": return DecorBiomas.raizes()
		"barril": return DecorBiomas.barril()
		"trilho": return DecorBiomas.trilho()
		"console": return DecorBiomas.console()
		"canos": return DecorBiomas.canos()
		"corda": return corda()
		"item_brasa_viva": return item_brasa_viva()
		"item_cristal_gelo": return item_cristal_gelo()
		"item_fragmento_meteoro": return item_fragmento_meteoro()
		"item_lagrima_abismo": return item_lagrima_abismo()
	push_error("Modelo desconhecido: %s" % nome)
	return ArrayMesh.new()


## Criatura pronta e animada (RigVoxel). Cada chamada devolve uma instância nova.
static func rig(nome: String) -> RigVoxel:
	return cena_rig(nome).instantiate() as RigVoxel


## A cena empacotada da criatura (gerada uma vez; segura para threads).
static func cena_rig(nome: String) -> PackedScene:
	PreAquecer.trava.lock()
	var cena: PackedScene = _rigs.get(nome)
	PreAquecer.trava.unlock()
	if cena != null:
		return cena
	var novo := CriaturasVoxel.builder(nome).construir_rig()
	CriaturasVoxel.configurar(novo, nome)
	for filho in novo.find_children("*", "", true, false):
		filho.owner = novo
	cena = PackedScene.new()
	cena.pack(novo)
	novo.free()
	PreAquecer.trava.lock()
	if _rigs.has(nome):
		cena = _rigs[nome]
	else:
		_rigs[nome] = cena
	PreAquecer.trava.unlock()
	return cena


# =============================================================================
# DUNGEON
# =============================================================================

## Piso de pedra 2 x 2 m com rejunte, pedras soltas e manchas de gelo.
static func chao_pedra(semente: int) -> ArrayMesh:
	return _chao(semente).construir()


static func _chao(semente: int) -> VoxelBuilder:
	# Lajes planas e largas: cada quadrante de 1 m vira uma laje inteira,
	# duas meias ou quatro quartos. O rejunte fica rebaixado e é simétrico
	# (linhas em 0/9/10/19 e 4/5 dentro do quadrante), então o piso continua
	# casando quando a peça é girada.
	var v := VoxelBuilder.new(S)
	var divisao := {}
	for qx in 2:
		for qz in 2:
			var r := VoxelBuilder.aleatorio(Vector3i(qx, 7, qz), semente)
			divisao[Vector2i(qx, qz)] = 0 if r < 0.4 else (1 if r < 0.6 else (2 if r < 0.8 else 3))
	for x in 20:
		for z in 20:
			var lx := x % 10
			var lz := z % 10
			var q := Vector2i(x / 10, z / 10)
			var tipo: int = divisao[q]
			var rejunte := lx == 0 or lx == 9 or lz == 0 or lz == 9
			if tipo == 1 or tipo == 3:
				rejunte = rejunte or lx == 4 or lx == 5
			if tipo == 2 or tipo == 3:
				rejunte = rejunte or lz == 4 or lz == 5
			if rejunte:
				v.por(Vector3i(x, 0, z), PEDRA_ESC)
				continue
			var laje := Vector3i(q.x * 2 + int(lx >= 5 and (tipo == 1 or tipo == 3)), 0,
				q.y * 2 + int(lz >= 5 and (tipo == 2 or tipo == 3)))
			var tom := VoxelBuilder.aleatorio(laje, semente)
			var cor := PEDRA.lerp(PEDRA_CLARA, 0.15 + tom * 0.45)
			# granulado sutil e borda levemente mais escura (chanfro)
			cor = cor.darkened((VoxelBuilder.aleatorio(Vector3i(x, 1, z), semente) - 0.5) * 0.08)
			var borda := lx == 1 or lx == 8 or lz == 1 or lz == 8 \
				or ((tipo == 1 or tipo == 3) and (lx == 3 or lx == 6)) \
				or ((tipo == 2 or tipo == 3) and (lz == 3 or lz == 6))
			if borda:
				cor = cor.darkened(0.1)
			v.por(Vector3i(x, 0, z), PEDRA_ESC)
			v.por(Vector3i(x, 1, z), cor)
	# trincas finas, raras
	if VoxelBuilder.aleatorio(Vector3i(3, 3, 3), semente) < 0.5:
		var p := Vector2i(2 + int(VoxelBuilder.aleatorio(Vector3i(1, 2, 0), semente) * 16), 2)
		for passo in 12:
			if v.voxels.has(Vector3i(p.x, 1, p.y)):
				v.pintar(Vector3i(p.x, 1, p.y), PEDRA_ESC.lerp(PEDRA, 0.35))
			p += Vector2i(int(VoxelBuilder.aleatorio(Vector3i(passo, 9, 0), semente) * 3.0) - 1, 1)
			p.x = clampi(p.x, 1, 18)
	v.geada(GELO, 0.5, semente * 13, true, 0.09)
	return v


## Parede de tijolos 2 m de largura x 3 m de altura, com gelo,
## estalactites de gelo e líquen bioluminescente.
static func parede_pedra(semente: int) -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	for y in 28:
		var fileira := y / 3
		for x in 20:
			var xs := x + (fileira % 2) * 3
			var argamassa := (y % 3 == 2) or (xs % 6 == 5)
			var prof := 2 if argamassa else 3
			var tom := VoxelBuilder.aleatorio(Vector3i(xs / 6, fileira, 0), semente)
			var cor := PEDRA_ESC if argamassa else PEDRA.lerp(PEDRA_CLARA, tom * 0.7)
			for z in prof + 1:
				v.por(Vector3i(x, y, z), cor)
	# Cornija no topo
	v.caixa(Vector3i(0, 28, 0), Vector3i(19, 29, 4), PEDRA_ESC)
	v.geada(GELO, 0.15, semente * 7, false, 0.1)
	v.veias(Color("#3fe0c0"), 1.2, semente * 3 + 1, 0.025, 0.08)
	# Estalactites de gelo pendendo da cornija
	for x in 20:
		var r := VoxelBuilder.aleatorio(Vector3i(x, 0, 0), semente + 99)
		if r < 0.35:
			var comp := 1 + int(r * 14.0)
			v.caixa(Vector3i(x, 28 - comp, 4), Vector3i(x, 27, 4), GELO, 0.15, 0.1)
	return v.construir()


static func pilar() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	v.caixa(Vector3i(-4, 0, -4), Vector3i(3, 2, 3), PEDRA_ESC)
	for y in range(3, 27):
		var cor := PEDRA_ESC if y % 4 == 2 else PEDRA.lerp(PEDRA_CLARA, VoxelBuilder.aleatorio(Vector3i(0, y / 4, 0), 4) * 0.7)
		v.caixa(Vector3i(-3, y, -3), Vector3i(2, y, 2), cor)
	v.caixa(Vector3i(-4, 27, -4), Vector3i(3, 29, 3), PEDRA_ESC)
	v.geada(GELO, 0.1, 41, false, 0.15)
	for x in range(-4, 4):
		if VoxelBuilder.aleatorio(Vector3i(x, 0, 0), 5) < 0.4:
			var comp := 1 + int(VoxelBuilder.aleatorio(Vector3i(x, 1, 0), 5) * 5.0)
			v.caixa(Vector3i(x, 27 - comp, 4), Vector3i(x, 26, 4), GELO, 0.15, 0.1)
	return v.construir()


## Porta selada dos andares profundos: placas de metal, correntes
## e o selo de monitoramento brilhando.
static func porta_selada() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	var selo := Color("#59e1ff")
	# Moldura de pedra
	v.caixa(Vector3i(-10, 0, 0), Vector3i(-8, 29, 5), PEDRA_CLARA)
	v.caixa(Vector3i(7, 0, 0), Vector3i(9, 29, 5), PEDRA_CLARA)
	v.caixa(Vector3i(-10, 24, 0), Vector3i(9, 29, 5), PEDRA_CLARA)
	v.caixa(Vector3i(-7, 22, 0), Vector3i(-6, 23, 5), PEDRA_CLARA)
	v.caixa(Vector3i(5, 22, 0), Vector3i(6, 23, 5), PEDRA_CLARA)
	v.caixa(Vector3i(-10, 26, 6), Vector3i(9, 26, 6), PEDRA_ESC)
	# Folhas de metal
	v.caixa(Vector3i(-7, 0, 1), Vector3i(6, 23, 2), METAL_ESC, 0.0, 0.45)
	v.caixa(Vector3i(-1, 0, 2), Vector3i(0, 23, 2), Color("#1d1f24"))
	for y in [3, 10, 17]:
		v.caixa(Vector3i(-7, y, 3), Vector3i(6, y, 3), METAL, 0.0, 0.4)
		for x in [-6, -3, 2, 5]:
			v.por(Vector3i(x, y + 1, 3), METAL, 0.0, 0.4)
	# Selo circular com runa
	for x in range(-7, 7):
		for y in range(5, 21):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(0.0, 12.5))
			if d > 4.3 and d < 5.4:
				v.por(Vector3i(x, y, 4), selo, 2.2, 0.2)
	v.caixa(Vector3i(-1, 9, 4), Vector3i(0, 16, 4), selo, 2.2, 0.2)
	v.caixa(Vector3i(-3, 12, 4), Vector3i(2, 13, 4), selo, 2.2, 0.2)
	# Correntes cruzadas
	v.linha(Vector3(-7.5, 21.5, 5), Vector3(6.5, 1.5, 5), METAL, 0.0, 0.4)
	v.linha(Vector3(6.5, 21.5, 5), Vector3(-7.5, 1.5, 5), METAL, 0.0, 0.4)
	v.geada(GELO, 0.2, 51, true, 0.15)
	return v.construir()


static func bau() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	v.caixa(Vector3i(-5, 0, -3), Vector3i(4, 4, 3), MADEIRA)
	v.caixa(Vector3i(-5, 5, -3), Vector3i(4, 7, 3), MADEIRA_CLARA.darkened(0.25))
	for x in range(-5, 5):
		v.tirar(Vector3i(x, 7, -3))
		v.tirar(Vector3i(x, 7, 3))
	for y in [1, 3]:
		for x in range(-5, 5):
			v.pintar(Vector3i(x, y, 3), MADEIRA.darkened(0.2))
			v.pintar(Vector3i(x, y, -3), MADEIRA.darkened(0.2))
	for p: Vector3i in v.voxels.keys():
		if p.x == -4 or p.x == 3:
			v.pintar(p, METAL, 0.0, 0.4)
	v.caixa(Vector3i(-1, 4, 4), Vector3i(0, 5, 4), OURO, 0.0, 0.3)
	v.geada(GELO, 0.3, 61)
	return v.construir()


## Baú já aberto: tampa em pé para trás, dentro escuro e vazio.
static func bau_aberto() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	v.caixa(Vector3i(-5, 0, -3), Vector3i(4, 4, 3), MADEIRA)
	for x in range(-4, 4):
		for z in range(-2, 3):
			for y in range(2, 5):
				v.tirar(Vector3i(x, y, z))
			v.pintar(Vector3i(x, 1, z), Color("#1a1410"))
	for y in [1, 3]:
		for x in range(-5, 5):
			v.pintar(Vector3i(x, y, 3), MADEIRA.darkened(0.2))
			v.pintar(Vector3i(x, y, -3), MADEIRA.darkened(0.2))
	# tampa aberta (dobradiça atrás), inclinada um pouco para trás
	for y in range(5, 12):
		var z0 := -4 - int((y - 5) / 3)
		for x in range(-5, 5):
			for dz in 3:
				v.por(Vector3i(x, y, z0 - dz), MADEIRA_CLARA.darkened(0.25))
	for p: Vector3i in v.voxels.keys():
		if p.x == -4 or p.x == 3:
			v.pintar(p, METAL, 0.0, 0.4)
	v.caixa(Vector3i(-1, 10, -3), Vector3i(0, 11, -3), OURO, 0.0, 0.3)
	v.geada(GELO, 0.3, 61)
	return v.construir()


static func caixote() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	for x in 8:
		for y in 8:
			for z in 8:
				var bordas := int(x == 0 or x == 7) + int(y == 0 or y == 7) + int(z == 0 or z == 7)
				v.por(Vector3i(x, y, z), MADEIRA.darkened(0.25) if bordas >= 2 else MADEIRA_CLARA.darkened(0.1))
	v.geada(GELO, 0.3, 71)
	return v.construir()


## Base da fogueira (pedras, toras, brasas). A chama é um modelo separado para animar.
static func fogueira() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	for x in range(-5, 5):
		for z in range(-5, 5):
			if Vector2(x + 0.5, z + 0.5).length() < 4.6:
				v.por(Vector3i(x, 0, z), Color("#2a2522"))
	for i in 10:
		var ang := TAU * i / 10.0
		var c := Vector2(cos(ang), sin(ang)) * 5.2
		var p := Vector3i(floori(c.x), 0, floori(c.y))
		v.caixa(p, p + Vector3i(1, 1 + int(VoxelBuilder.aleatorio(p, 2) * 1.5), 1), PEDRA.lerp(PEDRA_CLARA, VoxelBuilder.aleatorio(p, 3)))
	v.caixa(Vector3i(-4, 1, -1), Vector3i(3, 2, 0), MADEIRA)
	v.caixa(Vector3i(-4, 1, -1), Vector3i(-4, 2, 0), MADEIRA_CLARA)
	v.caixa(Vector3i(3, 1, -1), Vector3i(3, 2, 0), MADEIRA_CLARA)
	v.caixa(Vector3i(-1, 3, -4), Vector3i(0, 4, 3), MADEIRA.darkened(0.15))
	v.caixa(Vector3i(-1, 3, -4), Vector3i(0, 4, -4), MADEIRA_CLARA)
	v.caixa(Vector3i(-1, 3, 3), Vector3i(0, 4, 3), MADEIRA_CLARA)
	for p in [Vector3i(-2, 1, 1), Vector3i(1, 1, 1), Vector3i(1, 1, -2), Vector3i(-2, 1, -2), Vector3i(0, 1, 2), Vector3i(-1, 2, 1), Vector3i(2, 1, 0)]:
		v.por(p, FOGO, 2.0)
	v.veias(FOGO, 1.5, 9, 0.12, 0.3)
	return v.construir()


static func chama() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	v.variacao = 0.0
	for y in 10:
		var t := y / 9.0
		var r := 2.8 * pow(1.0 - t, 0.8) + 0.3
		var cx := sin(y * 1.3) * 0.6
		var cz := cos(y * 1.1) * 0.5
		for x in range(-4, 4):
			for z in range(-4, 4):
				var d := Vector2(x + 0.5 - cx, z + 0.5 - cz).length()
				if d <= r:
					var interno := d < r * 0.55
					var cor := FOGO_CLARO.lerp(Color("#fff4d0"), 1.0 - t) if interno else FOGO.lerp(Color("#ff3a12"), t)
					v.por(Vector3i(x, y, z), cor, 3.5 if interno else 2.5)
	return v.construir()


static func tocha() -> ArrayMesh:
	var v := VoxelBuilder.new(0.06)
	v.caixa(Vector3i(-1, 0, 0), Vector3i(0, 5, 0), METAL)
	v.caixa(Vector3i(-1, 2, 1), Vector3i(0, 2, 2), METAL)
	v.caixa(Vector3i(-1, 1, 3), Vector3i(0, 5, 4), MADEIRA)
	v.caixa(Vector3i(-2, 5, 2), Vector3i(1, 5, 5), METAL)
	v.esvaziar(Vector3i(-1, 5, 3), Vector3i(0, 5, 4))
	v.caixa(Vector3i(-1, 5, 3), Vector3i(0, 5, 4), FOGO, 3.0)
	v.caixa(Vector3i(-1, 6, 3), Vector3i(0, 7, 4), FOGO, 3.0)
	v.caixa(Vector3i(-1, 8, 3), Vector3i(0, 8, 4), FOGO_CLARO, 3.5)
	v.por(Vector3i(0, 9, 3), FOGO_CLARO, 3.5)
	return v.construir()


static func cristais_gelo() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	v.esfera(Vector3(0, 0, 0), 3.5, PEDRA_ESC)
	v.esvaziar(Vector3i(-5, -5, -5), Vector3i(5, -1, 5))
	v.cristal(Vector3(0, 1, 0), Vector3(0.1, 1, 0.05), 9.0, 1.6, GELO_BRILHO, 0.8)
	v.cristal(Vector3(2, 1, 1), Vector3(0.6, 1, 0.3), 6.0, 1.1, GELO_BRILHO, 0.8)
	v.cristal(Vector3(-2, 1, 1), Vector3(-0.7, 1, 0.4), 5.0, 1.0, GELO_BRILHO, 0.8)
	v.cristal(Vector3(0, 1, -2), Vector3(0.1, 1, -0.7), 5.5, 1.0, GELO_BRILHO, 0.8)
	v.cristal(Vector3(1, 1, 2.5), Vector3(0.3, 1, 0.9), 3.5, 0.8, GELO_BRILHO, 0.8)
	return v.construir()


static func saco_moedas() -> ArrayMesh:
	var v := VoxelBuilder.new(0.04)
	var saco := Color("#7a5a2a")
	v.esfera(Vector3(0, 3.5, 0), 3.6, saco)
	v.esvaziar(Vector3i(-5, -3, -5), Vector3i(5, -1, 5))
	v.caixa(Vector3i(-1, 7, -1), Vector3i(0, 7, 0), COURO_ESC)
	v.caixa(Vector3i(-2, 8, -2), Vector3i(1, 9, 1), saco.darkened(0.15))
	for p in [Vector3i(4, 0, 1), Vector3i(5, 0, -2), Vector3i(3, 0, 4), Vector3i(6, 0, 2), Vector3i(-5, 0, 3), Vector3i(4, 1, 2)]:
		v.caixa(p, p + Vector3i(1, 0, 1), OURO, 0.15, 0.3)
	return v.construir()


## Tanque de água 4 x 4 m, 1,2 m de profundidade. O fundo tem cristais
## e a lanterna de um explorador que não voltou.
static func tanque_agua() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	var fundo := Color("#2b3d44")
	v.caixa(Vector3i(-20, 0, -20), Vector3i(19, 1, 19), fundo)
	for x in range(-20, 20):
		for z in range(-20, 20):
			var borda := x < -18 or x > 17 or z < -18 or z > 17
			if borda:
				for y in range(2, 12):
					v.por(Vector3i(x, y, z), PEDRA.lerp(PEDRA_CLARA, VoxelBuilder.aleatorio(Vector3i(x / 3, y / 2, z / 3), 8) * 0.6))
				if x < -19 or x > 18 or z < -19 or z > 18:
					v.por(Vector3i(x, 12, z), PEDRA_CLARA)
			elif VoxelBuilder.aleatorio(Vector3i(x / 2, 0, z / 2), 81) > 0.8:
				v.por(Vector3i(x, 2, z), PEDRA_ESC)
	# Cristais e a lanterna perdida no fundo
	v.cristal(Vector3(-12, 2, -10), Vector3(0.2, 1, 0.1), 5.0, 1.2, GELO_BRILHO, 1.2)
	v.cristal(Vector3(-10, 2, -12), Vector3(-0.4, 1, -0.2), 3.0, 0.8, GELO_BRILHO, 1.2)
	v.cristal(Vector3(9, 2, 8), Vector3(0.3, 1, 0.4), 4.0, 1.0, GELO_BRILHO, 1.2)
	v.caixa(Vector3i(3, 2, -6), Vector3i(5, 2, -4), METAL)
	v.caixa(Vector3i(3, 3, -6), Vector3i(5, 4, -4), Color("#ffb347"), 2.0)
	v.caixa(Vector3i(4, 2, -10), Vector3i(10, 3, -9), MADEIRA.darkened(0.3))
	v.geada(GELO, 0.25, 91, true, 0.15)
	return v.construir()


# =============================================================================
# PEÇAS DAS SALAS GERADAS
# =============================================================================

## Piso na beira do abismo: o mesmo piso com um bloco de rocha irregular embaixo.
## A base da malha fica 1,2 m abaixo do topo: posicione em y = -1.0.
static func chao_borda(semente: int) -> ArrayMesh:
	var v := _chao(semente)
	for x in 20:
		for z in 20:
			var fundo := -4 - int(VoxelBuilder.aleatorio(Vector3i(x / 3, 0, z / 3), semente + 5) * 8.0)
			for y in range(fundo, 0):
				v.por(Vector3i(x, y, z), PEDRA_ESC.lerp(PEDRA, VoxelBuilder.aleatorio(Vector3i(x, y / 3, z), 2) * 0.4))
	v.geada(GELO, 0.35, semente * 3, false, 0.2)
	return v.construir()


## Passagem aberta (substitui uma peça de parede de 2 m).
static func arco() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	v.caixa(Vector3i(-10, 0, 0), Vector3i(-7, 29, 5), PEDRA_CLARA)
	v.caixa(Vector3i(6, 0, 0), Vector3i(9, 29, 5), PEDRA_CLARA)
	v.caixa(Vector3i(-10, 24, 0), Vector3i(9, 29, 5), PEDRA_CLARA)
	v.caixa(Vector3i(-6, 22, 0), Vector3i(-5, 23, 5), PEDRA_CLARA)
	v.caixa(Vector3i(4, 22, 0), Vector3i(5, 23, 5), PEDRA_CLARA)
	v.caixa(Vector3i(-10, 26, 6), Vector3i(9, 26, 6), PEDRA_ESC)
	for y in range(0, 24, 4):
		for x in [-7, 6]:
			v.pintar(Vector3i(x, y, 5), PEDRA_ESC)
	v.geada(GELO, 0.15, 17, false, 0.15)
	for x in range(-6, 6):
		var r := VoxelBuilder.aleatorio(Vector3i(x, 0, 0), 23)
		if r < 0.5:
			v.caixa(Vector3i(x, 21 - int(r * 8.0), 3), Vector3i(x, 21, 3), GELO, 0.2, 0.1)
	return v.construir()


## Mureta: parede baixa usada nos lados virados para a câmera.
static func parede_baixa(semente: int) -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	for y in 6:
		var fileira := y / 3
		for x in 20:
			var xs := x + (fileira % 2) * 3
			var argamassa := (y % 3 == 2) or (xs % 6 == 5)
			var tom := VoxelBuilder.aleatorio(Vector3i(xs / 6, fileira, 0), semente)
			var cor := PEDRA_ESC if argamassa else PEDRA.lerp(PEDRA_CLARA, tom * 0.7)
			for z in (3 if argamassa else 4):
				v.por(Vector3i(x, y, z), cor)
	v.caixa(Vector3i(0, 6, 0), Vector3i(19, 6, 4), PEDRA_ESC)
	v.geada(GELO, 0.1, semente * 5, true, 0.15)
	return v.construir()


static func sarcofago(aberto: bool) -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	var pedra := Color("#5d5a62")
	v.caixa(Vector3i(-4, 0, -9), Vector3i(3, 5, 8), pedra)
	v.caixa(Vector3i(-4, 0, -9), Vector3i(3, 0, 8), PEDRA_ESC)
	for z in range(-8, 8, 4):
		v.caixa(Vector3i(-4, 2, z), Vector3i(-4, 3, z + 1), PEDRA_ESC)
		v.caixa(Vector3i(3, 2, z), Vector3i(3, 3, z + 1), PEDRA_ESC)
	var dz := 5 if aberto else 0
	var dx := 2 if aberto else 0
	v.caixa(Vector3i(-5 + dx, 6, -10 + dz), Vector3i(4 + dx, 6, 9 + dz), PEDRA_CLARA)
	# Figura entalhada na tampa
	v.esfera(Vector3(0 + dx, 7, -6 + dz), 1.6, PEDRA_CLARA.lightened(0.1))
	v.caixa(Vector3i(-2 + dx, 7, -4 + dz), Vector3i(1 + dx, 7, 5 + dz), PEDRA_CLARA.lightened(0.1))
	v.caixa(Vector3i(-1 + dx, 8, -2 + dz), Vector3i(0 + dx, 8, 1 + dz), Color("#59e1ff"), 1.0, 0.2)
	if aberto:
		v.caixa(Vector3i(-3, 5, -8), Vector3i(2, 5, -6), Color("#0a0a0e"))
		v.por(Vector3i(-1, 5, -7), Color("#9ff0ff"), 2.0)
	v.geada(GELO, 0.2, 33)
	return v.construir()


static func velas() -> ArrayMesh:
	var v := VoxelBuilder.new(0.04)
	var cera := Color("#e8dcc0")
	v.caixa(Vector3i(-4, 0, -3), Vector3i(3, 0, 3), cera.darkened(0.1))
	for c in [Vector3i(-3, 0, -2), Vector3i(0, 0, -1), Vector3i(2, 0, 1), Vector3i(-2, 0, 2), Vector3i(1, 0, -3)]:
		var h := 3 + int(VoxelBuilder.aleatorio(c, 4) * 6.0)
		v.caixa(c + Vector3i(0, 1, 0), c + Vector3i(0, h, 0), cera)
		v.por(c + Vector3i(0, h + 1, 0), FOGO_CLARO, 3.5)
		v.por(c + Vector3i(0, h + 2, 0), FOGO, 3.0)
	return v.construir()


static func ossos() -> ArrayMesh:
	var v := VoxelBuilder.new(0.05)
	var osso := Color("#d8cfb8")
	v.esfera(Vector3(0, 2, 0), 2.2, osso)
	v.esvaziar(Vector3i(-3, -3, -3), Vector3i(3, -1, 3))
	v.por(Vector3i(-1, 2, 2), Color("#1a1612"))
	v.por(Vector3i(0, 2, 2), Color("#1a1612"))
	v.caixa(Vector3i(-1, 0, 2), Vector3i(0, 0, 3), osso.darkened(0.1))
	v.linha(Vector3(4, 0, -3), Vector3(9, 0, 1), osso)
	v.linha(Vector3(-6, 0, 3), Vector3(-2, 0, 6), osso)
	v.linha(Vector3(5, 0, 4), Vector3(7, 0, 7), osso)
	v.caixa(Vector3i(-7, 0, -4), Vector3i(-4, 0, -3), osso.darkened(0.15))
	return v.construir()


## Corda pendurada lá de cima (por onde os exploradores descem).
static func corda() -> ArrayMesh:
	var v := VoxelBuilder.new(0.05)
	for y in range(0, 120):
		var cor := Color("#8a7350") if (y / 2) % 2 == 0 else Color("#6b5a40")
		v.por(Vector3i(0, y, 0), cor)
	for i in 14:
		var ang := TAU * i / 14.0
		v.por(Vector3i(roundi(cos(ang) * 3.0), 0, roundi(sin(ang) * 3.0)), Color("#7a6648"))
		v.por(Vector3i(roundi(cos(ang) * 2.0), 1, roundi(sin(ang) * 2.0)), Color("#8a7350"))
	return v.construir()


## Tanque de água de tamanho livre (em voxels). Borda no nível do piso quando
## posicionado em y = -1.0.
static func tanque(largura: int, profundidade: int, semente: int) -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	var fundo := Color("#2b3d44")
	var x0 := -largura / 2
	var z0 := -profundidade / 2
	var x1 := x0 + largura - 1
	var z1 := z0 + profundidade - 1
	v.caixa(Vector3i(x0, 0, z0), Vector3i(x1, 1, z1), fundo)
	for x in range(x0, x1 + 1):
		for z in range(z0, z1 + 1):
			var borda := x < x0 + 2 or x > x1 - 2 or z < z0 + 2 or z > z1 - 2
			if borda:
				for y in range(2, 12):
					v.por(Vector3i(x, y, z), PEDRA.lerp(PEDRA_CLARA, VoxelBuilder.aleatorio(Vector3i(x / 3, y / 2, z / 3), semente) * 0.6))
			elif VoxelBuilder.aleatorio(Vector3i(x / 2, 0, z / 2), semente + 1) > 0.8:
				v.por(Vector3i(x, 2, z), PEDRA_ESC)
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	for i in maxi(1, largura * profundidade / 500):
		var c := Vector3(rng.randf_range(x0 + 4, x1 - 4), 2, rng.randf_range(z0 + 4, z1 - 4))
		v.cristal(c, Vector3(rng.randf_range(-0.4, 0.4), 1, rng.randf_range(-0.4, 0.4)), rng.randf_range(2.5, 5.0), 1.0, GELO_BRILHO, 1.2)
	v.geada(GELO, 0.3, semente, true, 0.15)
	return v.construir()


# --- Itens da bolsa (flutuam e giram no chão das salas) ----------------------

static func item_brasa_viva() -> ArrayMesh:
	var v := VoxelBuilder.new(0.045)
	v.esfera(Vector3(0, 0, 0), 3.2, Color("#3a2018"))
	v.veias(FOGO, 3.5, 21, 0.12, 0.35)
	for p: Vector3i in v.voxels.keys():
		if VoxelBuilder.aleatorio(p, 4) > 0.82:
			v.pintar(p, FOGO_CLARO, 4.0)
	v.esfera(Vector3(0, 0.5, 0), 1.6, Color("#ffb347"), 4.5)
	return v.construir()


static func item_cristal_gelo() -> ArrayMesh:
	var v := VoxelBuilder.new(0.045)
	v.cristal(Vector3(0, -3, 0), Vector3(0, 1, 0), 9.0, 2.2, GELO_BRILHO, 1.6)
	v.cristal(Vector3(1, -2, 1), Vector3(0.7, 1, 0.3), 5.0, 1.2, Color("#d6f6ff"), 2.0)
	v.cristal(Vector3(-1, -2, -1), Vector3(-0.6, 1, -0.4), 4.5, 1.1, GELO_BRILHO, 1.8)
	return v.construir()


static func item_fragmento_meteoro() -> ArrayMesh:
	var v := VoxelBuilder.new(0.045)
	v.elipsoide(Vector3(0, 0, 0), Vector3(3.6, 2.8, 3.0), Color("#1c1a1f"))
	v.esvaziar(Vector3i(1, 1, -4), Vector3i(4, 4, 4))
	v.veias(Color("#ff3b2f"), 4.0, 7, 0.14, 0.3)
	for p: Vector3i in v.voxels.keys():
		if VoxelBuilder.aleatorio(p, 9) > 0.9:
			v.pintar(p, Color("#ff9a45"), 4.0)
	return v.construir()


static func item_lagrima_abismo() -> ArrayMesh:
	var v := VoxelBuilder.new(0.045)
	for y in range(-3, 6):
		var r := 3.0 * (1.0 - pow(maxf(0.0, (y + 0.5) / 6.0), 1.3)) if y >= 0 else sqrt(maxf(0.0, 9.0 - pow(y + 0.5, 2)))
		for x in range(-4, 4):
			for z in range(-4, 4):
				var d := Vector2(x + 0.5, z + 0.5).length()
				if d <= r:
					var cor := Color("#b45cff").lerp(Color("#f0d8ff"), clampf(1.0 - d / maxf(r, 0.1), 0.0, 1.0) * 0.6)
					v.por(Vector3i(x, y, z), cor, 2.5 if d < r * 0.6 else 1.4, 0.1)
	v.por(Vector3i(-1, 1, 2), Color.WHITE, 4.0, 0.05)
	return v.construir()
