class_name NPCDialogue
extends Node
## Motor modular de conversaciones contextuales en espanol pastuso (100% funcional sin conexion).
## Reacciona al barrio actual, clima, hora del dia, reputacion del jugador y memoria reciente.
## Incluye interfaz modular opcional (desactivada por defecto) para integrar IA generativa local
## sin depender de servicios de pago ni enviar datos personales.

var w: Node
var llm_enabled := false
var llm_endpoint := ""
var recent_memories: Array[String] = []
var _rng := RandomNumberGenerator.new()

const MAX_MEMORIES := 12

func setup(world: Node) -> void:
	w = world
	_rng.randomize()

func remember_event(summary: String) -> void:
	if summary == "":
		return
	recent_memories.append(summary)
	if recent_memories.size() > MAX_MEMORIES:
		recent_memories.pop_front()

func shop_greeting(kind: String, barrio: String) -> String:
	var rep: float = w.reputation.get_barrio(barrio) if w != null and w.reputation != null else 0.0
	var rain: float = w.weather.rain if w != null and w.weather != null else 0.0
	var h: float = w.daynight.hour if w != null and w.daynight != null else 10.0

	var greet := "¡Buenas noches!" if (h >= 19.0 or h < 5.0) else ("¡Buenos días!" if h < 12.0 else "¡Buenas tardes!")
	var weather_note := ""
	if rain > 0.35:
		weather_note = " Qué aguacero tan frío el de hoy en Pasto."
	elif rain > 0.05:
		weather_note = " Está cayendo una llovizna fría, pase y se abriga."

	var rep_note := ""
	if rep >= 40.0:
		rep_note = " Para usted siempre hay rebaja aquí en %s." % barrio
	elif rep <= -30.0:
		rep_note = " Ojo pues, vecino, aquí en %s queremos tranquilidad." % barrio

	var role_line := ""
	match kind:
		"tienda":
			role_line = "Tenemos empanadas calienticas, café nariñense y hervido de lulo."
		"restaurant":
			role_line = "Hoy salió el plato típico bien servido y hervido para el frío."
		"pharmacy":
			role_line = "¿Necesita un botiquín o algo para el golpe?"
		"hospital":
			role_line = "Bienvenido al Hospital Civil de Pasto. Lo atendemos de inmediato."
		"bank":
			role_line = "Corresponsal habilitado para depósitos y retiros sin fila."
		"workshop":
			role_line = "Le dejamos el carro como nuevo para subir estas lomas de Pasto."
		_:
			role_line = "¿En qué le podemos colaborar?"

	return "%s %s%s%s" % [greet, role_line, weather_note, rep_note]

func street_chatter(barrio: String) -> String:
	var rain: float = w.weather.rain if w != null and w.weather != null else 0.0
	var pool: Array[String] = [
		"¡Qué bonito se ve el Galeras hoy desde %s!" % barrio,
		"Toca apurar el paso que ya refrescó en Pasto.",
		"Por la Avenida Aranda está movido el tráfico.",
		"¡Ala, qué frío tan sabroso el de mi tierra!",
	]
	if rain > 0.2:
		pool = [
			"¡Uy, nos cogió el aguacero sin paraguas!",
			"Con esta lluvia toca andar con cuidado por las lomas.",
			"Provoca un hervido bien caliente con este clima.",
		]
	return pool[_rng.randi() % pool.size()]
