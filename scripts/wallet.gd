class_name Wallet
extends RefCounted
## Dinero del jugador: efectivo (en la mano) y banco. De momento SOLO guarda el valor inicial;
## todavia no hay formas de ganar ni gastar dinero (eso se desarrolla despues). Cuando las haya,
## basta llamar add_cash()/add_bank() y la interfaz (MoneyHud) anima el cambio sola.

signal changed(cash: int, bank: int)

const START_CASH := 2500000
const START_BANK := 8750000

var cash := START_CASH
var bank := START_BANK

func set_cash(v: int) -> void:
	cash = v
	changed.emit(cash, bank)

func set_bank(v: int) -> void:
	bank = v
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
