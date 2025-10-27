# simulador_gpu.gd
extends Node3D

@export var mesh_instance: MeshInstance3D
@export var transmissor: Node3D

@export_group("Parâmetros do Rádio e Mapa de Calor")
@export var potencia_tx_dbm: float = 20.0
@export var frequencia_mhz: float = 2400.0
@export var path_loss_exponent: float = 2.8
@export var min_sinal_dbm: float = -100.0
@export var max_sinal_dbm: float = -30.0

var material: ShaderMaterial

func _ready():
	# --- FUNÇÃO _ready() CORRIGIDA E ROBUSTA ---
	
	# 1. Pega o material que está ATIVO no objeto. É mais seguro que pegar o 'override'.
	var base_material = mesh_instance.get_active_material(0)
	
	# 2. Verifica se o material existe e é um ShaderMaterial.
	if base_material is ShaderMaterial:
		# 3. CRUCIAL: Duplica o material para garantir que temos uma instância única.
		#    Isso evita problemas se o material for compartilhado com outros objetos.
		material = base_material.duplicate()
		# 4. Atribui nossa cópia única de volta ao objeto.
		mesh_instance.material_override = material
	else:
		# Se não houver material ou ele for do tipo errado, avisa o erro.
		print("ERRO: O MeshInstance3D não tem um ShaderMaterial válido aplicado.")
		material = null


func _process(delta):
	# A verificação 'not material' agora é mais importante do que nunca.
	if not transmissor or not material or not material.shader:
		return
	
	# --- ATUALIZAÇÃO DOS PARÂMETROS A CADA QUADRO ---
	# Agora isso vai funcionar, pois temos a referência correta para 'material'.
	
	# 1. Envia a posição atual do transmissor para o shader
	material.set_shader_parameter("tx_pos", transmissor.global_transform.origin)
	
	# 2. Envia todos os outros parâmetros de rádio para o shader
	material.set_shader_parameter("potencia_tx_dbm", potencia_tx_dbm)
	material.set_shader_parameter("frequencia_mhz", frequencia_mhz)
	material.set_shader_parameter("path_loss_exponent", path_loss_exponent)
	material.set_shader_parameter("min_sinal_dbm", min_sinal_dbm)
	material.set_shader_parameter("max_sinal_dbm", max_sinal_dbm)
