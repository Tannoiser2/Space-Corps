class_name IA
extends RefCounted
## Avversario artificiale (prima versione: sceglie a caso).
static func scegli(s: Dictionary, ms: Array) -> Dictionary:
	return ms[randi() % ms.size()]
