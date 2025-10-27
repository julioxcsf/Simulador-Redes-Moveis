shader_type spatial;

// --- Uniforms: Dados que o GDScript vai nos enviar ---
uniform vec3 tx_pos; // A posição global do transmissor
uniform sampler2D color_ramp; // A nossa rampa de cores

// Parâmetros do rádio para o cálculo
uniform float potencia_tx_dbm = 20.0;
uniform float frequencia_mhz = 2400.0;
uniform float path_loss_exponent = 2.8;
uniform float min_sinal_dbm = -100.0;
uniform float max_sinal_dbm = -30.0;

// --- Varying: A variável que passa o resultado do vertex para o fragment ---
// Varying: agora só passa a posição do pixel
varying vec3 world_pos;

void vertex() {
	// A única tarefa do vertex shader é calcular a posição global do vértice
	// e passá-la para o fragment shader. A GPU irá interpolar essa posição para cada pixel.
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// --- TODA A LÓGICA DE CÁLCULO ESTÁ AQUI ---
	// 'world_pos' é a posição 3D interpolada e precisa deste pixel
	
	// 1. Calcula a distância
	float distancia = distance(world_pos, tx_pos);
	if (distancia < 1.0) distancia = 1.0;
	
	// 2. Calcula a perda de sinal (Log-Distance Model)
	// (a mesma matemática de antes)
	float lambda_m = 300.0 / frequencia_mhz; // frequencia_mhz viria de um uniform
	float pl_d0_db = 20.0 * log(4.0 * PI * 1.0 / lambda_m) / log(10.0);
	float path_loss_db = pl_d0_db + 10.0 * path_loss_exponent * log(distancia / 1.0) / log(10.0);
	
	// 3. Calcula a potência do sinal recebido
	float sinal_recebido_dbm = potencia_tx_dbm - path_loss_db;
	
	// 4. Normaliza e pega a cor
	float signal_strength = (sinal_recebido_dbm - min_sinal_dbm) / (max_sinal_dbm - min_sinal_dbm);
	signal_strength = clamp(signal_strength, 0.0, 1.0);
	
	vec4 color = texture(color_ramp, vec2(signal_strength, 0.0));
	ALBEDO = color.rgb;
}

//void light() {
//	// Called for every pixel for every light affecting the material.
//	// Uncomment to replace the default light processing function with this one.
//}
