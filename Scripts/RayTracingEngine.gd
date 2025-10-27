# RayTracingEngine.gd
extends Node3D

# --- Variáveis Exportadas (para ajustar no Editor) ---
@export var plane_to_paint: NodePath # Arraste o nó do seu Plano para esta variável no Inspector do Godot
#@export var transmitter: NodePath # Arraste o nó do seu Transmissor para esta variável
@export var transmitters: Array[NodePath] # Arraste SEUS NÓS de TX para esta variável
@export var reflection_loss_db: float = 10.0:
	set(new_value):
		if reflection_loss_db == new_value: return
		reflection_loss_db = new_value
		if is_inside_tree(): # Garante que a simulação só rode se o nó estiver na cena
			start_simulation()

@export_group("Performance da Simulação - Configurações do Mapa de Calor")
@export var resolution = Vector2i(256, 256) # Resolução da textura do resultado

@export var total_rays_to_shoot: int = 500000
@export var rays_per_frame: int = 4096
# MUDANÇA: Contador de raios atirados
var _rays_shot_count: int = 0

@export var calculations_per_frame = 2048   # Quantos pixels calcular por frame (ajuste para performance)
@export var reflection_on : bool = false:
	set(new_value):
		if reflection_on == new_value: return
		reflection_on = new_value
		if is_inside_tree():
			start_simulation()
@export var max_reflections: int = 5 # NOVO: Limite de "quicadas" do raio
@export var offset_colider: float = 0.01

@export_group("Cores do Mapa de Calor")
@export var min_sinal_color: Color = Color(0, 0, 1)  # Azul para sinal fraco
@export var critical_sinal_color: Color = Color(0.0, 1.0, 0.0) # Verde para sinal crítico
@export var max_sinal_color: Color = Color(1, 0, 0)  # Vermelho para sinal forte

# --- Referências para os Nós da UI (pegas automaticamente) ---
@onready var slider_potencia: HSlider = $Control/VBoxContainer/Potencia/HSlider
@onready var label_valor_potencia: Label = $Control/VBoxContainer/Potencia/Label2

@onready var slider_freq: HSlider = $Control/VBoxContainer/Freq/HSlider
@onready var label_valor_freq: Label = $Control/VBoxContainer/Freq/Label2

# O expoente não é usado no modelo de Ray Tracing LOS, mas mantemos pela UI
# @onready var slider_expoent: HSlider = $Control/VBoxContainer/Expoent/HSlider
# @onready var label_valor_expoent: Label = $Control/VBoxContainer/Expoent/Label2

@onready var slider_min_sinal: HSlider = $Control/VBoxContainer/Min_sinal/HSlider
@onready var label_valor_min_sinal: Label = $Control/VBoxContainer/Min_sinal/Label2

@onready var slider_crit_sinal: HSlider = $Control/VBoxContainer/Crit_sinal/HSlider
@onready var label_valor_crit_sinal: Label = $Control/VBoxContainer/Crit_sinal/Label2

@onready var slider_max_sinal: HSlider = $Control/VBoxContainer/Max_sinal/HSlider
@onready var label_valor_max_sinal: Label = $Control/VBoxContainer/Max_sinal/Label2

@onready var barra_de_cor: TextureRect = $Control/VBoxContainer/cor_calor/TextureRect
@onready var label_legenda_min: Label = $Control/VBoxContainer/cor_calor/Label
@onready var label_legenda_max: Label = $Control/VBoxContainer/cor_calor/Label2

# --- Variáveis da Simulação (controladas pela UI) ---
var potencia_tx_dbm: float = 20.0
var frequencia_mhz: float = 2400.0
var min_sinal_dbm: float = -120.0
var critical_sinal_dbm: float = -85.0
var max_sinal_dbm: float = -30.0

# --- Variáveis Internas ---
var result_texture: ImageTexture
var result_image: Image

var _chao_parent: Node3D # Será o MeshInstance3D "ChaoMapaDeCalor"
var _chao_static_body: StaticBody3D
var last_collider_rid

var _tx_parents: Array[Node3D] = [] # Lista de nós dos TXs
var _tx_static_bodies: Array[RID] = [] # Lista dos RIDs dos colliders dos TXs

var tx_index_LOS = 0

#var _tx_parent: Node3D # Será o Node3D "TX"
#var _tx_static_body: StaticBody3D

var _space_state
var _plane_size: Vector2
var _current_pixel = Vector2i(0, 0)
var _is_calculating1 = false #LOS
var _is_calculating2 = false #rays

# --- Funções do Godot ---

func _ready():
	# --- TESTE DE DEBUG: VERIFICAR REFERÊNCIAS ---
	print("Iniciando verificação de nós da UI:")
	print("Slider Potência: ", slider_potencia)
	print("Slider Frequência: ", slider_freq)
	print("Slider Min Sinal: ", slider_min_sinal)
	print("Slider Max Sinal: ", slider_max_sinal)
	print("-----------------------------------------")
	
	# Pega as referências dos nós PAIS a partir dos NodePaths
	# _chao_parent aqui vai apontar para o seu MeshInstance3D
	_chao_parent = get_node_or_null(plane_to_paint)
	#_tx_parent = get_node_or_null(transmitter)

	#if not _chao_parent or not _tx_parent:
	#	push_error("Plano ou Transmissor não foram definidos no RayTracingEngine!")
	#	return
	
	# --- MUDANÇA AQUI ---
	# Pega as referências dos nós PAIS a partir dos NodePaths
	if transmitters.is_empty():
		push_error("Nenhum Transmissor (TX) foi definido no array 'transmitters'!")
		return
	
	for tx_path in transmitters:
		var tx_node = get_node_or_null(tx_path)
		if not tx_node:
			push_error("Nó de TX não encontrado no caminho: %s" % tx_path)
			continue
			
		var tx_collider = tx_node.get_node_or_null("MeshInstance3D/StaticBody3D")
		if not tx_collider:
			push_error("Não foi possível encontrar 'MeshInstance3D/StaticBody3D' no TX: %s" % tx_node.name)
			continue
			
		_tx_parents.append(tx_node)
		_tx_static_bodies.append(tx_collider.get_rid())
	
	if _tx_parents.is_empty():
		push_error("Nenhum TX válido foi carregado. Simulação cancelada.")
		return
	# --- FIM DA MUDANÇA ---
		
	# CORREÇÃO 1: Encontra o StaticBody filho do ChaoMapaDeCalor
	_chao_static_body = _chao_parent.get_node("StaticBody3D")

	# CORREÇÃO 2: O StaticBody do TX está dentro do MeshInstance3D
	# (Sua linha já estava correta, apenas confirmando!)
	#_tx_static_body = _tx_parent.get_node("MeshInstance3D/StaticBody3D")

	# Verificação de erros
	#if not _chao_static_body or not _tx_static_body:
	#	push_error("Não foi possível encontrar o 'StaticBody3D' filho no nó do Chão ou do TX. Verifique a hierarquia e os nomes.")
	#	return

	_space_state = get_world_3d().direct_space_state

	# CORREÇÃO 3: Como _chao_parent JÁ É o MeshInstance, usamos ele diretamente
	var plane_mesh = _chao_parent.mesh as PlaneMesh
	if plane_mesh:
		_plane_size = plane_mesh.size
	else:
		push_error("O nó 'plane_to_paint' não contém um PlaneMesh!")
		return
	
	setup_ui()
	start_simulation()
	
	# --- TESTE DE DEBUG ---
	# Pinta um retângulo VERMELHO (-30dBm) no canto SUPERIOR ESQUERDO do mundo
	#_debug_paint_world_rectangle(-1.0, 1.0, -2500.0, 2500.0, -30.0)
	#_debug_paint_world_rectangle(-2500.0, 2500.0, -1.0, 1.0, -30.0)

func setup_ui():
	# Conecta os sinais dos sliders às suas respectivas funções
	slider_potencia.value_changed.connect(_on_slider_potencia_value_changed)
	slider_freq.value_changed.connect(_on_slider_freq_value_changed)
	# slider_expoent.value_changed.connect(_on_slider_expoent_value_changed)
	slider_min_sinal.value_changed.connect(_on_slider_min_sinal_value_changed)
	slider_crit_sinal.value_changed.connect(_on_slider_crit_sinal_value_changed)
	slider_max_sinal.value_changed.connect(_on_slider_max_sinal_value_changed)

	# Define os valores iniciais dos sliders
	slider_potencia.value = potencia_tx_dbm
	slider_freq.value = frequencia_mhz
	# slider_expoent.value = 2.8
	slider_min_sinal.value = min_sinal_dbm
	slider_crit_sinal.value = critical_sinal_dbm
	slider_max_sinal.value = max_sinal_dbm

	# Atualiza os textos dos labels com os valores iniciais
	_on_slider_potencia_value_changed(slider_potencia.value)
	_on_slider_freq_value_changed(slider_freq.value)
	# _on_slider_expoent_value_changed(slider_expoent.value)
	_on_slider_min_sinal_value_changed(slider_min_sinal.value)
	_on_slider_crit_sinal_value_changed(slider_crit_sinal.value)
	_on_slider_max_sinal_value_changed(slider_max_sinal.value)

# ==============================================================================
# LÓGICA DA SIMULAÇÃO (O Motor de Ray Tracing)
# ==============================================================================

func start_simulation():
	print("Iniciando nova simulação de Ray Tracing...")
	if not is_instance_valid(_chao_parent): return # Checagem de segurança

	_current_pixel = Vector2i(0, 0)

	# Cria a imagem e a textura (apenas se necessário)
	if not result_image or result_image.get_size() != resolution:
		result_image = Image.create(resolution.x, resolution.y, false, Image.FORMAT_RF)
		result_texture = ImageTexture.create_from_image(result_image)

	#result_image.fill(Color(0, 0, 0, 1)) # Limpa a imagem para o novo cálculo ANTIGO FUNCIONAL
	
	# MUDANÇA: Preenche a imagem com o sinal mínimo (azul)
	result_image.fill(Color(min_sinal_dbm, 0, 0, 1)) # faz sentido mesmo... fill com 0 é 0 dB

	# Cria o material do shader e aplica
	var material = ShaderMaterial.new()
	material.shader = load("res://Shaders/mapa_calor_shader_material.gdshader") # Use o seu caminho
	_chao_parent.material_override = material

	# CORREÇÃO AQUI: Chama a função que envia TODOS os parâmetros para o shader
	update_shader_visualization_parameters()
	
	_is_calculating1 = true
	_is_calculating2 = true

func _calculate_pixel_signal(pixel_coords: Vector2i,tx_node: Node3D, tx_rid: RID,):
	# 1. Encontrar a posição do pixel no mundo
	var local_pos = Vector3(
		(pixel_coords.x / float(resolution.x) - 0.5) * _plane_size.x, #X
		0,                                                            #Y
		(pixel_coords.y / float(resolution.y) - 0.5) * _plane_size.y  #Z
	)
	#Manager.log_debug("Calculo para local_pos:"+str(local_pos))
	
	var world_pos_on_plane = _chao_parent.to_global(local_pos)
	#var tx_pos = _tx_parent.global_position
	var tx_pos = tx_node.global_position
	
	#var exclude_TX = [_tx_static_body.get_rid()] # isso é o objeto que não vamos considerar para colidir na reflexão
	var exclude_list = [tx_rid]
	
	var current_ray_start = tx_pos
	var current_direction = (world_pos_on_plane - tx_pos).normalized()
	
	# 2. Query de Linha de Visão (LOS)
	var query = PhysicsRayQueryParameters3D.create(current_ray_start, current_ray_start + current_direction * 10000.0) # Raio longo o suficiente
	query.exclude = [tx_rid, _chao_static_body.get_rid()] # no primeiro teste, só quero saber se colide com obstaculo
	var result_LOS = _space_state.intersect_ray(query)

	var sinal_recebido_dbm = min_sinal_dbm # Começa com o valor mínimo (-100.0 dB)

	if result_LOS.is_empty():
		var distancia = world_pos_on_plane.distance_to(tx_pos)
		if distancia < 1.0: distancia = 1.0
		
		var lambda_m = 300.0 / frequencia_mhz
		var path_loss_db = 20.0 * log(4.0 * PI * distancia / lambda_m) / log(10.0)
		sinal_recebido_dbm = potencia_tx_dbm - path_loss_db
		
		#result_image.set_pixel(pixel_coords.x, pixel_coords.y, Color(sinal_recebido_dbm, 0, 0))
		#_paint_pixel_at_global_pos(world_pos_on_plane, sinal_recebido_dbm) precisa ser melhorada!!!
		
		# --- A LÓGICA QUE VOCÊ PEDIU ---
		# 1. Lê o sinal que JÁ ESTÁ no pixel atual
		var current_signal = result_image.get_pixel(pixel_coords.x, pixel_coords.y).r
		
		# 2. Compara: O novo sinal é mais forte que o atual?
		if sinal_recebido_dbm > current_signal:
			# 3. Se for mais forte, PINTA o pixel atual
			result_image.set_pixel(pixel_coords.x, pixel_coords.y, Color(sinal_recebido_dbm, 0, 0))
		# -----------------------------
		
		return
	
	elif reflection_on: # Reflexão especular
		_shoot_and_paint_ray(tx_node, tx_rid,current_direction)

# NOVA FUNÇÃO: Atira um único raio
func _shoot_and_paint_ray(tx_node: Node3D, tx_rid: RID,direction: Vector3 = Vector3.ZERO):
	#var tx_pos = _tx_parent.global_position
	var tx_pos = tx_node.global_position
	
	# Pega uma direção aleatória (distribuição uniforme em uma esfera)
	
	var current_direction = Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
	if direction != Vector3.ZERO:
		current_direction = direction
		
	# Garante que o raio não vá "para baixo" do TX
	#if current_direction.y > 0.0:
	#	current_direction.y *= -1.0
		
	var current_ray_start = tx_pos
	var current_reflections = 0
	var total_distance = 0.0
	
	# Exclui APENAS a própria antena
	var exclude_list = [tx_rid]
	var max_loss_budget = potencia_tx_dbm - min_sinal_dbm

	# Loop 'while' que implementa a SUA HISTÓRIA
	while current_reflections <= max_reflections:
		
		var query = PhysicsRayQueryParameters3D.create(current_ray_start, current_ray_start + current_direction * 10000.0) # Raio longo
		query.exclude = exclude_list
		var result = _space_state.intersect_ray(query)

		if result.is_empty():
			# Raio atirado para o céu, não colidiu com nada.
			break

		# O raio colidiu. Acumula distância.
		total_distance += current_ray_start.distance_to(result.position)
		var hit_collider_rid = result.collider.get_rid()

		if hit_collider_rid == _chao_static_body.get_rid():
			# --- POUSOU NO CHÃO! ---
			# O raio terminou. Vamos calcular o sinal e pintar.
			var current_reflection_loss = float(current_reflections) * reflection_loss_db
			
			if total_distance < 1.0: total_distance = 1.0
			var lambda_m = 300.0 / frequencia_mhz
			var path_loss_db = 20.0 * log(4.0 * PI * total_distance / lambda_m) / log(10.0)
			
			var final_signal = potencia_tx_dbm - path_loss_db - current_reflection_loss
			
			# Pinta o pixel no local de pouso
			_paint_pixel_at_global_pos(result.position, final_signal)
			
			#break # Fim da vida do raio

		#else: o chao também reflete
			# --- COLISÃO COM PRÉDIO (OU OUTRO OBJETO) ---
			# Vamos refletir, como na sua história.
		current_reflections += 1
		
		var current_reflection_loss = float(current_reflections) * reflection_loss_db
		if current_reflection_loss > max_loss_budget:
			break # Sinal saturou, desiste deste raio
		
		#exclude_list = [_tx_static_body.get_rid()]#, hit_collider_rid]
		exclude_list = [tx_rid]#, hit_collider_rid]

		# Calcular direção refletida (como no seu código)
		var incident_dir = current_direction
		var hit_normal = result.normal.normalized()
		#current_direction = incident_dir.reflect(hit_normal).normalized()
		current_direction = incident_dir.bounce(hit_normal).normalized()
		
		# Novo ponto de partida com offset (como no seu código)
		current_ray_start = result.position + current_direction * offset_colider


# NOVA FUNÇÃO: Converte a posição 3D para o pixel da textura e pinta
func _paint_pixel_at_global_pos(global_pos: Vector3, signal_dbm: float):
	if signal_dbm < min_sinal_dbm:
		return # Sinal muito fraco, não pinta
		
	# 1. Converte a posição global do "pouso" para a posição local do plano
	#var local_pos = _chao_parent.to_local(global_pos)
	var local_pos = global_pos
	
	# 2. Converte a posição local (-size/2 a +size/2) para UV (0.0 a 1.0)
	var uv_x = (local_pos.x*+1.0 / _plane_size.x) + 0.5
	var uv_y = (local_pos.z*+1.0 / _plane_size.y) + 0.5
	
	# 3. Converte UV para coordenadas de pixel (0 a resolution)
	var px = int(uv_x * resolution.x)
	var py = int(uv_y * resolution.y)

	# 4. Checagem de segurança (se o raio pousou fora do plano)
	if px < 0 or px >= resolution.x or py < 0 or py >= resolution.y:
		Manager.log_error("Pintura REJEITADA. Raio pousou fora do mapa. global_pos: %s, px: %s, py: %s" % [global_pos, px, py])
		return

	# 5. Pinta o pixel (apenas se o novo sinal for mais forte)
	var current_signal = result_image.get_pixel(px, py).r#.r??
	if signal_dbm > current_signal:
		#Manager.log_debug("Pintura ACEITA. Posição: %s, Pixel: (%s, %s), Sinal: %s" % [global_pos, px, py, signal_dbm],"lime")
		result_image.set_pixel(px, py, Color(signal_dbm, 0, 0))


# --- FUNÇÃO DE DEBUG PARA PINTAR UM RETÂNGULO ---
#
# Pinta um retângulo no CHÃO usando coordenadas de MUNDO (global)
# xi, xo: início e fim do retângulo no eixo X global
# yi, yo: início e fim do retângulo no eixo Z global (você chamou de Y)
# potencia: o valor de dBm para pintar
#
func _debug_paint_world_rectangle(xi: float, xo: float, yi: float, yo: float, potencia: float):
	
	Manager.log_debug("Debug: Pintando retângulo de MUNDO de (x:%s, z:%s) até (x:%s, z:%s)" % [xi, yi, xo, yo])

	# Checagem de segurança
	if _plane_size.x == 0 or _plane_size.y == 0:
		Manager.log_debug("Erro de Debug: _plane_size é zero!")
		return
		
	# O "passo" do loop. Vamos usar o tamanho de um pixel no mundo.
	var step_x = _plane_size.x / resolution.x
	var step_z = _plane_size.y / resolution.y # _plane_size.y é o Z do PlaneMesh

	var x_start = min(xi, xo)
	var x_end = max(xi, xo)
	var z_start = min(yi, yo) # Usando yi/yo como Z
	var z_end = max(yi, yo)   # Usando yi/yo como Z

	var current_x = x_start
	while current_x < x_end:
		var current_z = z_start
		while current_z < z_end:
			
			# Cria o ponto no chão em coordenadas globais
			var global_pos = Vector3(current_x, 0.0, current_z)
			
			# Chama a sua função de pintura que você quer debugar
			_paint_pixel_at_global_pos(global_pos, potencia)
			
			current_z += step_z
		current_x += step_x

	Manager.log_debug("Debug: Pintura do retângulo de mundo concluída.")
	
	# IMPORTANTE: Força a atualização da textura para vermos o resultado
	result_texture.update(result_image)


# _process não muda
func _process(delta):
	if !(_is_calculating1 or _is_calculating2): return
	var calculated_count_LOS = 0
	while calculated_count_LOS < calculations_per_frame and _current_pixel.y < resolution.y:
		# --- MUDANÇA AQUI ---
		# Escolhe um TX aleatório da nossa lista para este raio
		var tx_index = randi() % _tx_parents.size()
		var tx_node = _tx_parents[tx_index]
		var tx_rid = _tx_static_bodies[tx_index]
		
		for i in _tx_parents.size():
			var tx_node_LOS = _tx_parents[i]
			var tx_rid_LOS = _tx_static_bodies[i]
			_calculate_pixel_signal(_current_pixel,tx_node,tx_rid)
		_current_pixel.x += 1
		if _current_pixel.x >= resolution.x:
			_current_pixel.x = 0
			_current_pixel.y += 1
		calculated_count_LOS += 1
	if _current_pixel.y >= resolution.y:
		_is_calculating1 = false
		#Manager.log_standard("Cálculo do Ray Tracing concluído!", "lime")
		
	
	var calculated_count = 0
	while calculated_count < rays_per_frame and _rays_shot_count < total_rays_to_shoot:
		var tx_index = randi() % _tx_parents.size()
		var tx_node = _tx_parents[tx_index]
		var tx_rid = _tx_static_bodies[tx_index]
		# Atira um raio e (se ele pousar) pinta o pixel
		_shoot_and_paint_ray(tx_node,tx_rid) 
		
		_rays_shot_count += 1
		calculated_count += 1
		
	if _rays_shot_count >= total_rays_to_shoot:
		_is_calculating2 = false
		Manager.log_standard("Cálculo de Ray Shooting concluído! (%d raios)" % total_rays_to_shoot, "lime")
	
	result_texture.update(result_image)


### PARA SALVAR A IMAGEM DO CHÃO --------------------------------------------------------------

func _create_colored_image_for_export() -> Image:
	var colored_image = Image.create(resolution.x, resolution.y, false, Image.FORMAT_RGBA8)

	# Recria o gradiente de cores que você usa na UI
	var grad = Gradient.new()
	var critical_point_normalized = inverse_lerp(min_sinal_dbm, max_sinal_dbm, critical_sinal_dbm)
	critical_point_normalized = clamp(critical_point_normalized, 0.0, 1.0)
	grad.offsets = PackedFloat32Array([0.0, critical_point_normalized, 1.0])
	grad.colors = PackedColorArray([min_sinal_color, critical_sinal_color, max_sinal_color])
	
	# Itera por cada pixel da sua imagem de dados (result_image)
	for y in resolution.y:
		for x in resolution.x:
			# Pega o valor bruto de dBm da imagem original
			var sinal_recebido_dbm = result_image.get_pixel(x, y).r

			# Normaliza o sinal dBm para o intervalo 0.0-1.0
			var normalized_strength = inverse_lerp(min_sinal_dbm, max_sinal_dbm, sinal_recebido_dbm)
			normalized_strength = clamp(normalized_strength, 0.0, 1.0)

			# Usa o gradiente para obter a cor final
			var final_color = grad.sample(normalized_strength)
			
			# Define o pixel na nova imagem colorida
			colored_image.set_pixel(x, y, final_color)
	
	return colored_image


# NOVO: Função para salvar a imagem
func _input(event):
	if Input.is_action_just_pressed("ui_accept"):
		if _is_calculating1 or _is_calculating2:
			print("Aguarde o cálculo terminar para salvar a imagem.")
			return
		
		if result_image:
			# NOVO: Crie a imagem colorida para exportação
			var colored_image_to_save = _create_colored_image_for_export()
			
			var timestamp = Time.get_unix_time_from_system()
			var file_path = "user://mapa_de_calor_exportado_%d.png" % timestamp
			
			# Salve a imagem COLORIDA
			var error = colored_image_to_save.save_png(file_path)
			
			if error == OK:
				print("Imagem do mapa de calor COLORIDA salva em: ", file_path)
				OS.shell_open(ProjectSettings.globalize_path("user://"))
			else:
				push_error("Falha ao salvar a imagem colorida! Código de erro: %d" % error)


# ==============================================================================
# CALLBACKS DA UI (Funções chamadas pelos sliders)
# ==============================================================================

func _on_slider_potencia_value_changed(value):
	# ADICIONE ESTA LINHA DE TESTE AQUI
	print("CALLBACK DE POTÊNCIA ACIONADO! Novo valor: ", value)
	potencia_tx_dbm = value
	label_valor_potencia.text = "%.1f dBm" % value
	start_simulation() # Reinicia a simulação com o novo valor

func _on_slider_freq_value_changed(value):
	frequencia_mhz = value
	label_valor_freq.text = "%d MHz" % value
	start_simulation()

# func _on_slider_expoent_value_changed(value):
#	path_loss_exponent = value
#	label_valor_expoent.text = "%.2f" % value
#   start_simulation()

func _on_slider_crit_sinal_value_changed(value):
	critical_sinal_dbm = value
	label_valor_crit_sinal.text = "%.1f dBm" % value
	if is_inside_tree(): update_shader_visualization_parameters()

func _on_slider_min_sinal_value_changed(value):
	min_sinal_dbm = value
	label_legenda_min.text = "%.0f" % value
	label_valor_min_sinal.text = "%.1f dBm" % value
	if is_inside_tree(): update_shader_visualization_parameters()

func _on_slider_max_sinal_value_changed(value):
	max_sinal_dbm = value
	label_legenda_max.text = "%.0f" % value
	label_valor_max_sinal.text = "%.1f dBm" % value
	if is_inside_tree(): update_shader_visualization_parameters()

func update_shader_visualization_parameters():
	# Função centralizada para atualizar todos os uniforms de visualização
	var material = _chao_parent.material_override as ShaderMaterial
	if not material: return
		
	material.set_shader_parameter("signal_map", result_texture)
	material.set_shader_parameter("min_color", min_sinal_color)
	material.set_shader_parameter("critical_color", critical_sinal_color)
	material.set_shader_parameter("max_color", max_sinal_color)
	material.set_shader_parameter("min_sinal_dbm", min_sinal_dbm)
	material.set_shader_parameter("critical_sinal_dbm", critical_sinal_dbm)
	material.set_shader_parameter("max_sinal_dbm", max_sinal_dbm)
	
	update_color_bar()

func update_color_bar():
	# Atualiza a legenda com o gradiente de 3 cores
	var gradiente = GradientTexture1D.new()
	var grad = Gradient.new()

	# Calcula a posição normalizada do ponto crítico (entre 0.0 e 1.0)
	var critical_point = inverse_lerp(min_sinal_dbm, max_sinal_dbm, critical_sinal_dbm)
	critical_point = clamp(critical_point, 0.0, 1.0)

	# Define os pontos e cores do gradiente de uma vez
	# Isso é mais seguro que usar add_point e evita pontos padrão indesejados
	grad.offsets = PackedFloat32Array([0.0, critical_point, 1.0])
	grad.colors = PackedColorArray([min_sinal_color, critical_sinal_color, max_sinal_color])

	gradiente.gradient = grad
	barra_de_cor.texture = gradiente
