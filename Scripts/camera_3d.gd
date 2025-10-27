# fly_camera.gd
extends Camera3D

@export var speed = 10.0
@export var sensitivity = 0.002

# Nova variável para controlar se a câmera está travada
var is_camera_fixed = false

func _ready():
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

func _input(event):
	# Se a tecla Esc for pressionada, alterna o estado da câmera
	if Input.is_action_just_pressed("ui_cancel"):
		is_camera_fixed = not is_camera_fixed # Inverte o valor (true -> false, false -> true)
		
		if is_camera_fixed:
			# Se a câmera foi travada, mostra o mouse
			Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		else:
			# Se a câmera foi liberada, captura o mouse novamente
			Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)

	# Se a câmera estiver travada, ignora qualquer input de movimento do mouse
	if is_camera_fixed:
		return

	if event is InputEventMouseMotion:
		rotate_y(-event.relative.x * sensitivity)
		rotate_object_local(Vector3.RIGHT, -event.relative.y * sensitivity)
		# Trava a rotação vertical para não virar de cabeça para baixo
		var current_rotation = rotation_degrees
		current_rotation.x = clamp(current_rotation.x, -89, 89)
		rotation_degrees = current_rotation

func _physics_process(delta):
	# Se a câmera estiver travada, ignora qualquer input de movimento do teclado
	if is_camera_fixed:
		return

	var direction = Vector3.ZERO
	if Input.is_action_pressed("ui_up"):
		direction -= transform.basis.z
	if Input.is_action_pressed("ui_down"):
		direction += transform.basis.z
	if Input.is_action_pressed("ui_left"):
		direction -= transform.basis.x
	if Input.is_action_pressed("ui_right"):
		direction += transform.basis.x
		
	# Movimento de subida e descida com E e Q
	if Input.is_action_pressed("ui_page_up"): # Tecla E ou PageUp
		direction += Vector3.UP
	if Input.is_action_pressed("ui_page_down"): # Tecla Q ou PageDown
		direction -= Vector3.UP

	if direction != Vector3.ZERO:
		# Normaliza para que andar na diagonal não seja mais rápido
		direction = direction.normalized()
		global_translate(direction * speed * delta)
