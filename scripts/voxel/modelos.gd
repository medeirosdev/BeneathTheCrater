class_name ModelosVoxel
extends RefCounted
## Catálogo dos modelos voxel do jogo. Cada função devolve um ArrayMesh.
## Escala: 1 voxel = 0,1 m (personagens ~1,8 m; peças de dungeon 2 x 2 m).

const S := 0.1
const NOMES: Array[String] = [
	"explorador", "mercador", "rastejador_gelo", "golem_meteorito",
	"chao_pedra", "parede_pedra", "pilar", "porta_selada", "bau", "caixote",
	"fogueira", "chama", "tocha", "cristais_gelo", "saco_moedas", "tanque_agua",
]

static var _cache: Dictionary = {}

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
	if not _cache.has(nome):
		_cache[nome] = criar(nome)
	return _cache[nome]


static func criar(nome: String) -> ArrayMesh:
	match nome:
		"explorador": return explorador()
		"mercador": return mercador()
		"rastejador_gelo": return rastejador_gelo()
		"golem_meteorito": return golem_meteorito()
		"chao_pedra": return chao_pedra(1)
		"parede_pedra": return parede_pedra(1)
		"pilar": return pilar()
		"porta_selada": return porta_selada()
		"bau": return bau()
		"caixote": return caixote()
		"fogueira": return fogueira()
		"chama": return chama()
		"tocha": return tocha()
		"cristais_gelo": return cristais_gelo()
		"saco_moedas": return saco_moedas()
		"tanque_agua": return tanque_agua()
	push_error("Modelo desconhecido: %s" % nome)
	return ArrayMesh.new()


# =============================================================================
# PERSONAGENS
# =============================================================================

## O explorador escolhido: macacão escuro, capuz laranja de proteção com visor
## redondo de vidro, manto sobre o ombro e um saco enorme preso por correias.
static func explorador() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	var traje := Color("#262631")
	var traje_esc := Color("#1c1c25")
	var laranja := Color("#f07a22")
	var laranja_esc := Color("#b8531c")
	var correia := Color("#6e2a24")
	var argola := Color("#9a7a62")
	var saco := Color("#34444f")
	var vidro := Color("#a59cf0")

	# Botas e pernas
	v.caixa_espelho(Vector3i(-3, 0, -1), Vector3i(-1, 1, 1), Color("#4a2620"))
	v.caixa_espelho(Vector3i(-3, 0, 2), Vector3i(-1, 0, 2), Color("#4a2620"))
	v.caixa_espelho(Vector3i(-3, 2, -1), Vector3i(-1, 4, 0), traje_esc)
	# Tronco, braços, luvas
	v.caixa(Vector3i(-4, 5, -2), Vector3i(3, 11, 1), traje)
	v.caixa_espelho(Vector3i(-6, 6, -1), Vector3i(-5, 10, 0), traje)
	v.caixa_espelho(Vector3i(-6, 4, -1), Vector3i(-5, 5, 0), Color("#3b2b2b"))
	# Cinto, correias do peito e argolas
	v.caixa(Vector3i(-4, 6, -2), Vector3i(3, 6, 1), correia)
	v.caixa(Vector3i(-1, 6, 2), Vector3i(0, 6, 2), argola, 0.0, 0.35)
	v.caixa_espelho(Vector3i(-3, 7, 2), Vector3i(-3, 11, 2), correia)
	v.caixa_espelho(Vector3i(-3, 9, 3), Vector3i(-3, 9, 3), argola, 0.0, 0.35)
	v.caixa_espelho(Vector3i(-3, 11, -3), Vector3i(-3, 12, -2), correia)

	# Saco enorme nas costas
	v.elipsoide(Vector3(0, 10.0, -7.5), Vector3(6.8, 6.5, 4.5), saco)
	v.caixa(Vector3i(-1, 16, -9), Vector3i(0, 17, -7), Color("#283640"))
	v.caixa(Vector3i(-2, 15, -9), Vector3i(1, 15, -7), correia)
	for p: Vector3i in v.voxels.keys():
		if p.z <= -4 and v.voxels[p][0] == saco and (p.y == 10 or ((p.x == -1 or p.x == 0) and p.z <= -9)):
			v.pintar(p, correia)
	for x in range(-3, 3):
		for y in range(6, 12):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(0.0, 8.5))
			if d >= 1.5 and d <= 2.6:
				v.por(Vector3i(x, y, -13), argola, 0.0, 0.35)
	v.geada(GELO, 0.35, 12)

	# Manto laranja caindo pelo ombro esquerdo e pelas costas
	v.caixa(Vector3i(-7, 10, -3), Vector3i(-3, 11, 2), laranja)
	v.caixa(Vector3i(-7, 4, -3), Vector3i(-7, 9, 1), laranja)
	v.caixa(Vector3i(-8, 3, -2), Vector3i(-7, 4, 1), laranja)
	v.caixa(Vector3i(-6, 6, -3), Vector3i(-4, 9, -3), laranja)
	for p: Vector3i in v.voxels.keys():
		if v.voxels[p][0] == laranja and p.x <= -6 and p.z % 2 == 0:
			v.pintar(p, laranja_esc)

	# Capuz arredondado com ponta caída para trás
	v.elipsoide(Vector3(0, 15.0, -0.5), Vector3(5.6, 4.4, 5.0), laranja)
	v.elipsoide(Vector3(0, 18.5, -2.5), Vector3(2.5, 1.8, 2.5), laranja)
	v.elipsoide(Vector3(0, 11.5, -0.5), Vector3(6.2, 1.8, 4.2), laranja)
	v.caixa(Vector3i(-4, 8, 2), Vector3i(-1, 10, 2), laranja)
	v.caixa(Vector3i(-4, 9, 3), Vector3i(-2, 10, 3), laranja_esc)
	for p: Vector3i in v.voxels.keys():
		if v.voxels[p][0] == laranja and p.y >= 11 and (p.x < -3 or p.x > 2) and p.y % 3 == 0:
			v.pintar(p, laranja_esc)

	# Visor redondo: aro escuro e vidro lilás com reflexo
	var centro_visor := Vector2(0.0, 15.5)
	var raio_visor := 2.5
	for x in range(-5, 5):
		for y in range(11, 21):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(centro_visor)
			if d <= raio_visor:
				v.esvaziar(Vector3i(x, y, 3), Vector3i(x, y, 7))
				var cor := vidro.lerp(Color("#5a4fb0"), clampf((x - y + 16) / 6.0, 0.0, 1.0))
				v.por(Vector3i(x, y, 2), cor, 0.08, 0.05)
			elif d <= raio_visor + 0.9:
				for z in range(7, -1, -1):
					if v.tem(Vector3i(x, y, z)):
						v.pintar(Vector3i(x, y, z), Color("#4a2416"), -1.0, 0.4)
						break
	v.por(Vector3i(-1, 16, 2), Color("#ffffff"), 1.2, 0.05)
	v.por(Vector3i(-2, 16, 2), Color("#ddd8ff"), 0.6, 0.05)

	# Cordões do capuz com contas
	for x in [-2, 1]:
		v.caixa(Vector3i(x, 10, 4), Vector3i(x, 11, 4), Color("#3a2a22"))
		v.por(Vector3i(x, 9, 4), Color("#7b5cff"), 0.5, 0.2)

	# Lanterna de brasa na mão direita
	v.caixa(Vector3i(4, 3, -1), Vector3i(5, 3, 0), METAL)
	v.caixa(Vector3i(4, 1, -1), Vector3i(5, 2, 0), Color("#ffb347"), 2.5)
	v.caixa(Vector3i(4, 0, -1), Vector3i(5, 0, 0), METAL)
	return v.construir()


## O mercador da cratera: chapéu de pele, barba, mochila cheia de mercadorias.
static func mercador() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	var casaco := Color("#6b3b2e")
	var avental := Color("#8b7a5a")
	var barba := Color("#bfb8ad")
	var chapeu := Color("#5b4636")

	v.caixa_espelho(Vector3i(-3, 0, -1), Vector3i(-1, 1, 1), BOTA)
	v.caixa_espelho(Vector3i(-3, 2, -1), Vector3i(-1, 3, 0), CALCA)
	# Casaco largo
	v.caixa(Vector3i(-5, 4, -3), Vector3i(4, 4, 2), PELO)
	v.caixa(Vector3i(-5, 5, -3), Vector3i(4, 10, 2), casaco)
	v.caixa(Vector3i(-3, 5, 3), Vector3i(2, 8, 3), avental)
	v.caixa(Vector3i(-5, 9, -3), Vector3i(4, 9, 3), COURO)
	v.caixa(Vector3i(-1, 9, 4), Vector3i(0, 9, 4), OURO, 0.0, 0.35)
	# Bolsa de moedas
	v.caixa(Vector3i(5, 6, 0), Vector3i(5, 8, 1), Color("#7a5a2a"))
	v.por(Vector3i(5, 7, 2), OURO, 0.3, 0.3)
	# Braços e mãos
	v.caixa_espelho(Vector3i(-7, 6, -1), Vector3i(-6, 10, 0), casaco)
	v.caixa_espelho(Vector3i(-7, 5, -1), Vector3i(-6, 5, 0), PELE)
	# Cabeça, barba, nariz, olhos
	v.caixa(Vector3i(-3, 11, -2), Vector3i(2, 15, 2), PELE)
	v.caixa(Vector3i(-3, 9, 3), Vector3i(2, 11, 3), barba)
	v.caixa(Vector3i(-3, 11, 1), Vector3i(-3, 12, 2), barba)
	v.caixa(Vector3i(2, 11, 1), Vector3i(2, 12, 2), barba)
	v.caixa_espelho(Vector3i(-3, 12, 3), Vector3i(-2, 12, 3), barba)
	v.caixa(Vector3i(-1, 12, 3), Vector3i(0, 13, 3), Color("#c98b67"))
	v.por(Vector3i(-2, 13, 2), OLHO)
	v.por(Vector3i(1, 13, 2), OLHO)
	v.caixa_espelho(Vector3i(-3, 14, 3), Vector3i(-2, 14, 3), barba)
	# Chapéu de pele
	v.caixa(Vector3i(-4, 15, -3), Vector3i(3, 18, 3), chapeu)
	v.caixa(Vector3i(-4, 15, -3), Vector3i(3, 15, 3), PELO)
	for x in [-4, 3]:
		for z in [-3, 3]:
			v.tirar(Vector3i(x, 18, z))
	# Mochila gigante: tapete enrolado, panela, lamparina
	v.caixa(Vector3i(-4, 6, -7), Vector3i(3, 14, -4), COURO)
	v.caixa(Vector3i(-3, 8, -8), Vector3i(2, 11, -8), COURO_ESC)
	v.caixa(Vector3i(-5, 15, -7), Vector3i(4, 16, -5), Color("#7a3d4a"))
	v.caixa(Vector3i(-6, 11, -6), Vector3i(-5, 12, -5), METAL)
	v.caixa(Vector3i(4, 12, -6), Vector3i(4, 13, -6), Color("#ffb347"), 2.0)
	v.geada(GELO, 0.5, 21)
	return v.construir()


# =============================================================================
# INIMIGOS
# =============================================================================

## Rastejador de gelo: inseto de seis patas com cristais nas costas
## e quatro olhos que brilham no escuro.
static func rastejador_gelo() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	var carapaca := Color("#7fa9c4")
	var carapaca_esc := Color("#4e7390")
	var barriga := Color("#2e3d4c")
	var olho := Color("#5ff3ff")

	v.caixa(Vector3i(-3, 3, -6), Vector3i(2, 5, 4), barriga)
	v.caixa(Vector3i(-4, 5, -5), Vector3i(3, 7, 3), carapaca, 0.0, 0.4)
	v.caixa(Vector3i(-3, 8, -4), Vector3i(2, 8, 2), carapaca, 0.0, 0.4)
	for z in [-3, 0]:
		for x in range(-4, 4):
			for y in range(5, 9):
				v.pintar(Vector3i(x, y, z), carapaca_esc)
	# Cabeça e olhos
	v.caixa(Vector3i(-3, 3, 5), Vector3i(2, 6, 8), carapaca_esc, 0.0, 0.4)
	v.caixa(Vector3i(-2, 7, 5), Vector3i(1, 7, 7), carapaca, 0.0, 0.4)
	v.por(Vector3i(-3, 5, 8), olho, 2.5)
	v.por(Vector3i(2, 5, 8), olho, 2.5)
	v.por(Vector3i(-2, 6, 8), olho, 2.5)
	v.por(Vector3i(1, 6, 8), olho, 2.5)
	# Mandíbulas de gelo
	v.caixa_espelho(Vector3i(-3, 3, 9), Vector3i(-3, 3, 10), GELO, 0.0, 0.15)
	v.caixa_espelho(Vector3i(-2, 3, 11), Vector3i(-2, 3, 11), GELO, 0.0, 0.15)
	# Seis patas
	for z in [-4, 0, 3]:
		v.caixa_espelho(Vector3i(-6, 6, z), Vector3i(-5, 6, z), carapaca_esc)
		v.caixa_espelho(Vector3i(-7, 6, z), Vector3i(-7, 7, z), carapaca_esc)
		v.caixa_espelho(Vector3i(-8, 1, z), Vector3i(-8, 6, z), carapaca_esc)
		v.caixa_espelho(Vector3i(-8, 0, z), Vector3i(-8, 0, z), GELO, 0.0, 0.15)
	# Ferrão
	v.caixa(Vector3i(-1, 5, -8), Vector3i(0, 6, -6), carapaca_esc)
	v.caixa(Vector3i(-1, 7, -9), Vector3i(0, 8, -9), carapaca_esc)
	v.por(Vector3i(0, 9, -9), GELO_BRILHO, 1.0, 0.1)
	# Cristais nas costas
	for c in [Vector3(-1.5, 9, -2.5), Vector3(1.5, 9, -1.0), Vector3(-0.5, 9, 0.8), Vector3(2.0, 8.5, 1.8), Vector3(-2.5, 8.5, 1.0)]:
		var inclinacao := Vector3(c.x * 0.25, 1.0, c.z * 0.15)
		v.cristal(c, inclinacao, 3.0 + VoxelBuilder.aleatorio(Vector3i(c), 3) * 2.5, 0.9, GELO_BRILHO, 0.7)
	return v.construir()


## Golem de meteorito: rocha viva com veias incandescentes do meteoro
## e um núcleo pulsante no peito.
static func golem_meteorito() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	var rocha := Color("#4a4850")
	var rocha_esc := Color("#34333a")
	var veia := Color("#ff5a2a")
	var nucleo := Color("#ffc46b")
	var cristal_meteoro := Color("#c08cff")

	v.caixa_espelho(Vector3i(-6, 0, -2), Vector3i(-3, 6, 2), rocha_esc)
	v.caixa(Vector3i(-6, 7, -3), Vector3i(5, 9, 3), rocha)
	v.caixa(Vector3i(-7, 10, -4), Vector3i(6, 17, 4), rocha)
	v.caixa(Vector3i(-8, 15, -4), Vector3i(7, 19, 4), rocha)
	# Braços enormes e punhos
	v.caixa_espelho(Vector3i(-12, 8, -3), Vector3i(-9, 18, 2), rocha)
	v.caixa_espelho(Vector3i(-13, 3, -3), Vector3i(-9, 7, 3), rocha_esc)
	# Cabeça afundada
	v.caixa(Vector3i(-3, 20, -2), Vector3i(2, 23, 2), rocha_esc)
	v.veias(veia, 1.8, 5, 0.06)
	v.geada(GELO, 0.25, 31)
	# Núcleo no peito, emoldurado
	v.caixa(Vector3i(-3, 11, 5), Vector3i(2, 17, 5), rocha_esc)
	v.esvaziar(Vector3i(-2, 12, 5), Vector3i(1, 16, 5))
	v.caixa(Vector3i(-2, 12, 4), Vector3i(1, 16, 4), nucleo, 3.0)
	# Olhos
	v.por(Vector3i(-2, 21, 2), nucleo, 3.0)
	v.por(Vector3i(1, 21, 2), nucleo, 3.0)
	# Cristais do meteoro saindo dos ombros
	v.cristal(Vector3(-6.5, 19.5, -1.0), Vector3(-0.4, 1.0, -0.2), 4.5, 1.2, cristal_meteoro, 1.2)
	v.cristal(Vector3(-4.0, 19.5, 1.5), Vector3(-0.1, 1.0, 0.3), 3.0, 0.8, cristal_meteoro, 1.2)
	v.cristal(Vector3(6.0, 19.5, 0.0), Vector3(0.5, 1.0, 0.0), 3.5, 1.0, cristal_meteoro, 1.2)
	return v.construir()


# =============================================================================
# DUNGEON
# =============================================================================

## Piso de pedra 2 x 2 m com rejunte, pedras soltas e manchas de gelo.
static func chao_pedra(semente: int) -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	for x in 20:
		for z in 20:
			var linha_ := z / 5
			var xs := (x + (linha_ % 2) * 2) % 20
			var rejunte := (xs % 5 == 4) or (z % 5 == 4)
			if rejunte:
				v.por(Vector3i(x, 0, z), PEDRA_ESC)
				continue
			var celula := Vector3i(xs / 5, 0, linha_)
			var tom := VoxelBuilder.aleatorio(celula, semente)
			var cor := PEDRA.lerp(PEDRA_CLARA, tom * 0.8)
			var altura := 2 if tom > 0.82 else 1
			for y in altura + 1:
				v.por(Vector3i(x, y, z), cor)
	v.geada(GELO, 0.2, semente * 13, true, 0.12)
	return v.construir()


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
