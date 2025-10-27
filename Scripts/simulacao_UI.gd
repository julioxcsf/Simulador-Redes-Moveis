extends Node3D

@export var mesh_instance: MeshInstance3D
@export var transmissor: Node3D

# --- Referências para os Nós da UI (pegas automaticamente pelo caminho) ---
@onready var slider_potencia: HSlider = $Control/VBoxContainer/Potencia/HSlider
@onready var label_valor_potencia: Label = $Control/VBoxContainer/Potencia/Label2

@onready var slider_freq: HSlider = $Control/VBoxContainer/Freq/HSlider
@onready var label_valor_freq: Label = $Control/VBoxContainer/Freq/Label2

@onready var slider_expoent: HSlider = $Control/VBoxContainer/Expoent/HSlider
@onready var label_valor_expoent: Label = $Control/VBoxContainer/Expoent/Label2

@onready var slider_min_sinal: HSlider = $Control/VBoxContainer/Min_sinal/HSlider
@onready var label_valor_min_sinal: Label = $Control/VBoxContainer/Min_sinal/Label2

@onready var slider_max_sinal: HSlider = $Control/VBoxContainer/Max_sinal/HSlider
@onready var label_valor_max_sinal: Label = $Control/VBoxContainer/Max_sinal/Label2

@onready var barra_de_cor: TextureRect = $Control/VBoxContainer/cor_calor/TextureRect
@onready var label_legenda_min: Label = $Control/VBoxContainer/cor_calor/Label
@onready var label_legenda_max: Label = $Control/VBoxContainer/cor_calor/Label2

# --- Variáveis internas para guardar os valores ---
var potencia_tx_dbm: float = 20.0
var frequencia_mhz: float = 2400.0
var path_loss_exponent: float = 2.8
var min_sinal_dbm: float = -100.0
var max_sinal_dbm: float = -30.0

var material: ShaderMaterial

func _ready():
	# Pega e configura o material do shader
	material = mesh_instance.get_active_material(0).duplicate()
	mesh_instance.material_override = material
	
	# --- Configura e Inicializa a UI ---
	
	# Potência
	slider_potencia.min_value = 0.0
	slider_potencia.max_value = 50.0
	slider_potencia.value = potencia_tx_dbm
	slider_potencia.value_changed.connect(_on_slider_potencia_value_changed)
	_on_slider_potencia_value_changed(potencia_tx_dbm) # Chama uma vez para iniciar o texto

	# Frequência
	slider_freq.min_value = 100.0
	slider_freq.max_value = 6000.0
	slider_freq.value = frequencia_mhz
	slider_freq.value_changed.connect(_on_slider_freq_value_changed)
	_on_slider_freq_value_changed(frequencia_mhz)

	# Expoente
	slider_expoent.min_value = 1.5
	slider_expoent.max_value = 6.0
	slider_expoent.step = 0.1 # Passos de 0.1 para mais precisão
	slider_expoent.value = path_loss_exponent
	slider_expoent.value_changed.connect(_on_slider_expoent_value_changed)
	_on_slider_expoent_value_changed(path_loss_exponent)

	# Sinal Mínimo
	slider_min_sinal.min_value = -150.0
	slider_min_sinal.max_value = 0.0
	slider_min_sinal.value = min_sinal_dbm
	slider_min_sinal.value_changed.connect(_on_slider_min_sinal_value_changed)
	_on_slider_min_sinal_value_changed(min_sinal_dbm)

	# Sinal Máximo
	slider_max_sinal.min_value = -150.0
	slider_max_sinal.max_value = 0.0
	slider_max_sinal.value = max_sinal_dbm
	slider_max_sinal.value_changed.connect(_on_slider_max_sinal_value_changed)
	_on_slider_max_sinal_value_changed(max_sinal_dbm)
	
	# Configura a barra de cores
	var gradiente = GradientTexture1D.new()
	var grad = Gradient.new()
	grad.set_color(0, Color.BLUE)
	grad.set_color(0.5, Color.BLUE)
	grad.set_color(1.0, Color.GREEN)
	gradiente.gradient = grad
	barra_de_cor.texture = gradiente

func _process(delta):
	if not transmissor or not material or not material.shader:
		return
	
	# Envia os valores atuais das variáveis para o shader a cada quadro
	material.set_shader_parameter("tx_pos", transmissor.global_transform.origin)
	material.set_shader_parameter("potencia_tx_dbm", potencia_tx_dbm)
	material.set_shader_parameter("frequencia_mhz", frequencia_mhz)
	material.set_shader_parameter("path_loss_exponent", path_loss_exponent)
	material.set_shader_parameter("min_sinal_dbm", min_sinal_dbm)
	material.set_shader_parameter("max_sinal_dbm", max_sinal_dbm)

# --- Funções que são chamadas quando os sliders mudam ---

func _on_slider_potencia_value_changed(value):
	potencia_tx_dbm = value
	label_valor_potencia.text = "%.1f" % value

func _on_slider_freq_value_changed(value):
	frequencia_mhz = value
	label_valor_freq.text = "%d" % value

func _on_slider_expoent_value_changed(value):
	path_loss_exponent = value
	label_valor_expoent.text = "%.2f" % value

func _on_slider_min_sinal_value_changed(value):
	min_sinal_dbm = value
	label_legenda_min.text = "%.1f" % value
	label_valor_min_sinal.text = "%.1f" % value

func _on_slider_max_sinal_value_changed(value):
	max_sinal_dbm = value
	label_legenda_max.text = "%.1f" % value
	label_valor_max_sinal.text = "%.1f" % value
