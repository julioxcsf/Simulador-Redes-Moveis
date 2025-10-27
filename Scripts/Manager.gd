# manager.gd
extends Node

# --- VÁRIAVEIS MESTRE ---
# Define os níveis de log. A ordem de menos para mais importante é crucial.
enum LogLevel { DEBUG, STANDARD, WARNING, ERROR, NONE }

@export var current_log_level: LogLevel = LogLevel.DEBUG


# FUNÇÃO DE PRINT DE ARVORE ------------------------------------------------------------------------

# Função auxiliar recursiva para imprimir a árvore
func _print_node_tree(node, indent):
	# Imprime o nome do nó atual com indentação para mostrar a hierarquia
	print_rich(indent + "- " + node.name + " [color=yellow](" + node.get_class() + ")[/color]")
	
	# Chama a si mesma para cada filho do nó atual
	for child in node.get_children():
		_print_node_tree(child, indent + "  ")

# Função principal que você vai chamar para iniciar a impressão
func print_scene_tree():
	# Começa a impressão a partir da raiz da cena atual
	var root = get_tree().get_root()
	print_rich("\n[color=cyan]==================== ÁRVORE DE CENAS ====================[/color]")
	_print_node_tree(root, "")
	print_rich("[color=cyan]========================================================[/color]\n")

# SISTEMA DE LOG -----------------------------------------------------------------------------------

# Esta é a função principal que faz todo o trabalho pesado.
func log(level: LogLevel, message: String, text_color: String = "white",label_complement : String = ""):
	# 1. FILTRO: Se o nível da mensagem for menor que o nível atual, ignora.
	if level < current_log_level:
		return

	var stack = get_stack()
	var caller_function = stack[2].function

	# --- NOVO: Prefixo de Instância Multiplayer ---
	var instance_prefix = ""
	# Só adicionamos o prefixo se estivermos em uma sessão de multiplayer.
	if multiplayer.has_multiplayer_peer():
		# Se estamos online, verificamos se somos o servidor (Host) ou um cliente.
		if multiplayer.is_server():
		# Se formos o servidor, o rótulo é [HOST] em laranja.
			instance_prefix = "[color=orange][HOST][/color] "
		else:
		# Se NÃO somos o servidor, então SOMOS um cliente.
		# SÓ AQUI é seguro pedir a ID.
			var id = multiplayer.get_unique_id()
			instance_prefix = "[color=cyan][CLIENT %s][/color] " % str(id)
	else:
	# Se NÃO temos um peer, estamos OFFLINE.
		instance_prefix = "[color=gray][OFFLINE][/color] "
	# -----------------------------------------------

	# 2. RÓTULOS E CORES: Define o texto e a cor para cada nível (sem alterações aqui).
	var label_text = ""
	var label_color = "white"

	match level:
		LogLevel.DEBUG:
			label_text = "DEBUG"
			label_color = "cyan"
		LogLevel.STANDARD:
			label_text = "STANDARD"
			label_color = "green"
		LogLevel.WARNING:
			label_text = "WARNING"
			label_color = "yellow"
		LogLevel.ERROR:
			label_text = "ERROR"
			label_color = "red"

	# 3. FORMATAÇÃO: Monta a mensagem final, agora incluindo o prefixo de instância.
	var formatted_message = "%s[color=%s]%s-%s[/color]: (%s) - [color=%s]%s[/color]" % [instance_prefix, label_color, label_text,label_complement, caller_function, text_color, message]
	
	# 4. IMPRESSÃO: Usa print_rich para imprimir a mensagem formatada e colorida.
	print_rich(formatted_message)

# --- Funções de Atalho (Use estas no seu código) ---

func log_debug(message: String, text_color: String = "white", complement: String = ""):
	# Pega a pilha de chamadas no momento em que a função foi chamada.
	#var stack = get_stack()
	# O item [0] da pilha é a própria função log_debug.
	# O item [1] é a função que chamou a log_debug, que é o que queremos!
	#var caller_func = stack[1].function
	# Chamamos a função principal, passando o nome que descobrimos.
	self.log(LogLevel.DEBUG, message, text_color, complement)

func log_standard(message: String, text_color: String = "white", complement: String = ""):
	#var stack = get_stack()
	#var caller_func = stack[1].function
	self.log(LogLevel.STANDARD, message, text_color, complement)

func log_warning(message: String, text_color: String = "white", complement: String = ""):
	#var stack = get_stack()
	#var caller_func = stack[1].function
	self.log(LogLevel.WARNING, message, text_color, complement)

func log_error(message: String, text_color: String = "white", complement: String = ""):
	#var stack = get_stack()
	#var caller_func = stack[1].function
	self.log(LogLevel.ERROR, message, text_color, complement)
