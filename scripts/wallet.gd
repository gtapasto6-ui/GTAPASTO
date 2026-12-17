class_name Wallet
extends RefCounted
## Fuente unica de verdad del dinero del jugador: efectivo (cash) y cuenta bancaria (bank).
## Todas las recompensas (Missions, StoryMissions), compras/servicios (PlayerStats, InteriorManager)
## y multas/hospital (world.gd) pasan por add_cash()/add_bank(); la interfaz (MoneyHud) anima cambios.

signal changed(cash: int, bank: int)

const START_CASH := 2500000
const START_BANK := 8750000

var cash := START_CASH
var bank := START_BANK

func set_cash(v: int) -> void:
	cash = maxi(v, 0)
	changed.emit(cash, bank)

func set_bank(v: int) -> void:
	bank = maxi(v, 0)
	changed.emit(cash, bank)

func add_cash(d: int) -> void:
	set_cash(cash + d)

func add_bank(d: int) -> void:
	set_bank(bank + d)

## 2500000 -> "$2.500.000" (puntos de mil, como en Colombia)
static func fmt(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + "$" + s + out
