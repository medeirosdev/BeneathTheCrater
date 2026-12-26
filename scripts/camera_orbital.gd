class_name CameraOrbital
extends Camera3D
## Câmera que orbita um ponto. Arrastar o mouse gira, roda dá zoom,
## WASD move o ponto, Q/E gira. Usada nas vitrines.

@export var pivo := Vector3(0, 0.8, 0)
@export var distancia := 12.0
@export var yaw_graus := 35.0
@export var pitch_graus := -28.0

var pivo_alvo: Vector3
var distancia_alvo: float
var _yaw: float
var _pitch: float
var _arrastando := false


func _ready() -> void:
	pivo_alvo = pivo
	distancia_alvo = distancia
	_yaw = deg_to_rad(yaw_graus)
	_pitch = deg_to_rad(pitch_graus)
	_atualizar()


func focar(ponto: Vector3, dist: float, instantaneo := false) -> void:
	pivo_alvo = ponto
	distancia_alvo = dist
	if instantaneo:
		pivo = ponto
		distancia = dist
		_atualizar()


func definir_angulo(yaw_g: float, pitch_g: float) -> void:
	_yaw = deg_to_rad(yaw_g)
	_pitch = deg_to_rad(pitch_g)
	_atualizar()


func _process(delta: float) -> void:
	var mover := Input.get_vector("mover_esquerda", "mover_direita", "mover_cima", "mover_baixo")
	if mover != Vector2.ZERO:
		pivo_alvo += Vector3(mover.x, 0, mover.y).rotated(Vector3.UP, _yaw) * delta * maxf(distancia, 4.0) * 0.5
	if Input.is_key_pressed(KEY_Q):
		_yaw += delta * 1.2
	if Input.is_key_pressed(KEY_E):
		_yaw -= delta * 1.2
	var k := 1.0 - exp(-delta * 6.0)
	pivo = pivo.lerp(pivo_alvo, k)
	distancia = lerpf(distancia, distancia_alvo, k)
	_atualizar()


func _unhandled_input(evento: InputEvent) -> void:
	if evento is InputEventMouseButton:
		var b := evento as InputEventMouseButton
		match b.button_index:
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT:
				_arrastando = b.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if b.pressed:
					distancia_alvo = maxf(1.5, distancia_alvo * 0.9)
			MOUSE_BUTTON_WHEEL_DOWN:
				if b.pressed:
					distancia_alvo = minf(60.0, distancia_alvo * 1.1)
	elif evento is InputEventMouseMotion and _arrastando:
		var m := evento as InputEventMouseMotion
		_yaw -= m.relative.x * 0.006
		_pitch = clampf(_pitch - m.relative.y * 0.005, deg_to_rad(-85.0), deg_to_rad(-3.0))


func _atualizar() -> void:
	var off := Vector3(sin(_yaw) * cos(_pitch), -sin(_pitch), cos(_yaw) * cos(_pitch)) * distancia
	position = pivo + off
	look_at(pivo)
