class_name DecorBiomas
extends RefCounted
## Enfeites dos biomas (estáticos). Base em y = 0; ver Biomas "decor".

const S := 0.1
const METAL := Color("#4a4d52")
const METAL_ESC := Color("#2e3138")
const MADEIRA := Color("#4a3426")
const MADEIRA_ESC := Color("#33241a")
const FERRUGEM := Color("#8a4a2a")
const ESPORO := Color("#c9a8ff")
const MUSGO := Color("#3fe0b0")
const ALERTA := Color("#ffc42a")


## Lanterna de expedição tombada e apagada (só um brilho fraco no vidro).
static func lanterna_apagada() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	v.caixa(Vector3i(-1, 0, -1), Vector3i(1, 0, 1), METAL_ESC)
	v.caixa(Vector3i(-1, 1, -1), Vector3i(1, 3, 1), Color("#6a7a80"), 0.15, 0.1)
	v.caixa(Vector3i(-1, 4, -1), Vector3i(1, 4, 1), METAL_ESC)
	v.linha(Vector3(-1, 5, 0), Vector3(1, 5, 0), METAL)
	return v.construir()


## Viga de madeira podre escorando a parede, com geada.
static func viga() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	v.caixa(Vector3i(-1, 0, -1), Vector3i(0, 24, 0), MADEIRA)
	v.caixa(Vector3i(-3, 22, -1), Vector3i(2, 23, 0), MADEIRA_ESC)
	for y in [6, 15]:
		v.caixa(Vector3i(-2, y, -2), Vector3i(1, y, 1), METAL_ESC)
	v.geada(Color("#bfe6f7"), 0.1, 77, true, 0.25)
	return v.construir()


## Placa de musgo bioluminescente no chão (pisável).
static func musgo() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	for x in range(-5, 5):
		for z in range(-5, 5):
			var r := Vector2(x + 0.5, z + 0.5).length()
			var a := VoxelBuilder.aleatorio(Vector3i(x, 0, z), 31)
			if r < 4.5 - a * 1.5:
				v.por(Vector3i(x, 0, z), MUSGO.darkened(0.55 + a * 0.2), 0.6 if a > 0.8 else 0.0)
	return v.construir()


## Cogumelo gigante: haste clara e chapéu largo com esporos brilhando.
static func cogumelo_gigante() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	v.caixa(Vector3i(-1, 0, -1), Vector3i(1, 16, 1), Color("#d8d0c0"))
	v.caixa(Vector3i(-2, 0, -2), Vector3i(2, 2, 2), Color("#b8b0a0"))
	v.elipsoide(Vector3(0, 18, 0), Vector3(7.5, 2.5, 7.5), Color("#8a80a8"), 0.0, 0.6)
	v.elipsoide(Vector3(0, 16.5, 0), Vector3(6.5, 0.8, 6.5), Color("#4a4060"))  # lamelas
	for p in v.voxels.keys():
		if p.y >= 18 and VoxelBuilder.aleatorio(p, 41) > 0.9:
			v.pintar(p, ESPORO, 2.0)
	return v.construir()


## Tufo de cogumelos pequenos (pisável).
static func cogumelos() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	for c in [Vector3(0, 0, 0), Vector3(2.5, 0, 1.5), Vector3(-2, 0, 2), Vector3(1, 0, -2.5)]:
		var h := 2 + int(VoxelBuilder.aleatorio(Vector3i(c), 5) * 3.0)
		v.caixa(Vector3i(c), Vector3i(c) + Vector3i(0, h, 0), Color("#d8d0c0"))
		v.elipsoide(c + Vector3(0, h + 1, 0), Vector3(1.6, 0.6, 1.6), Color("#a89ac0"))
		v.por(Vector3i(c) + Vector3i(0, h + 2, 0), ESPORO, 2.5)
	return v.construir()


## Cortina de raízes brancas brotando do chão (pisável).
static func raizes() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	for i in 6:
		var a := VoxelBuilder.aleatorio(Vector3i(i, 0, 0), 9)
		var base := Vector3(-4 + i * 1.6, 0, (a - 0.5) * 4.0)
		v.linha(base, base + Vector3((a - 0.5) * 2.0, 2 + a * 3.0, 1.0), Color("#d8d4c4"))
	return v.construir()


## Barril de pólvora/escória com aros de ferro.
static func barril() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	for y in 8:
		var r := 3.2 + (0.5 if y in [3, 4] else 0.0)
		for x in range(-4, 4):
			for z in range(-4, 4):
				if Vector2(x + 0.5, z + 0.5).length() <= r:
					v.por(Vector3i(x, y, z), METAL_ESC if y in [1, 6] else MADEIRA)
	v.caixa(Vector3i(-1, 8, -1), Vector3i(0, 8, 0), Color("#ff6a1a"), 1.5)
	return v.construir()


## Trilho de vagonete enferrujado (pisável).
static func trilho() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	for z in range(-9, 10, 3):
		v.caixa(Vector3i(-5, 0, z), Vector3i(4, 0, z), MADEIRA_ESC)
	for x in [-4, 3]:
		v.caixa(Vector3i(x, 1, -10), Vector3i(x, 1, 9), FERRUGEM)
	return v.construir()


## Console de monitoramento morto, tela verde piscando fraco.
static func console() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	v.caixa(Vector3i(-5, 0, -3), Vector3i(4, 8, 2), Color("#3a4040"))
	v.caixa(Vector3i(-5, 9, -3), Vector3i(4, 14, -1), Color("#2a3030"))
	v.caixa(Vector3i(-4, 10, 0), Vector3i(3, 13, 0), Color("#5aff9a").darkened(0.5), 1.2)
	for x in range(-4, 4, 2):
		v.por(Vector3i(x, 8, 2), [ALERTA, Color("#ff3a2a"), Color("#5aff9a")][abs(x) % 3], 2.0)
	return v.construir()


## Feixe de canos congelados saindo do chão.
static func canos() -> ArrayMesh:
	var v := VoxelBuilder.new(S)
	for i in 3:
		var x := -4 + i * 3
		v.caixa(Vector3i(x, 0, -1), Vector3i(x + 1, 10 + i * 3, 0), METAL if i != 1 else FERRUGEM)
		v.caixa(Vector3i(x - 1, 4 + i * 2, -2), Vector3i(x + 2, 4 + i * 2, 1), METAL_ESC)
	v.geada(Color("#bfe6f7"), 0.2, 88, true, 0.3)
	return v.construir()
