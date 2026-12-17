# GTA PASTO — Auditoría de Economía y Contenido (Bloque F)

**Fecha:** 2026-12-16  
**Rama:** `agy/pasto-complete-development`  

## 1. Fuente Única de Verdad

Toda la economía del jugador se centraliza en dos estructuras persistidas atómicamente por `SaveSystem` (`user://pasto_save.json` + respaldo `.bak.json`):

1. **`Wallet` (`scripts/wallet.gd`):** Saldo en efectivo (`cash`, inicial `$2.500.000` COP) y cuenta bancaria (`bank`, inicial `$8.750.000` COP). Ambos valores aplican protección `maxi(v, 0)` para impedir saldos negativos.
2. **`PlayerStats` (`scripts/player_stats.gd`):** Inventario consumible tipificado (`ITEMS`: `empanada`, `cafe`, `hervido`, `botiquin`, `kit_taller`), conteo clamped (`0..99`) y acumulador `total_spent`.

## 2. Mapa Completo de Transacciones Auditadas

| Flujo | Archivo | Tipo | Regla de Integridad Verificada |
|---|---|---|---|
| Trabajos (`TAXI`, `DOMICILIO`, `ENCARGO`) | `scripts/missions.gd:243` | Ingreso (`cash`) | Se paga una sola vez al completar fase 1; si expira el tiempo, arresto o muerte no paga. |
| Historia de Pasto (5 capítulos) | `scripts/story_missions.gd:194` | Ingreso (`cash`) | Guardia de re-entrada `if not active or is_finished(): return` + incremento inmediato de `step_idx`; imposible cobrar dos veces el mismo capítulo. |
| Compra de consumibles | `scripts/player_stats.gd:60-72` | Egreso (`cash`) + Ítem | Verifica `w.wallet.cash >= cost` antes de descontar; aplica multiplicador de reputación local (`ReputationSystem.price_multiplier`); registra `total_spent`. |
| Servicios de interiores (Restaurante, Hospital, Taller) | `scripts/interior_manager.gd:454-517` | Egreso (`cash`) | Verifica `w.wallet.cash >= cost` antes de descontar y aplicar curación/reparación; registra `total_spent`. |
| Corresponsal Bancario (Depósito / Retiro) | `scripts/interior_manager.gd:481-505` | Transferencia interna | Conservación estricta: `cash + bank` permanece constante en toda operación (depósito `$100.000`, retiro `$100.000`, depositar todo). |
| Gastos médicos por derribo / multas de arresto | `scripts/world.gd:821,915` | Egreso (`cash`) | Protegido por `Wallet.set_cash(maxi(v, 0))` — nunca produce saldo negativo. |
| Carga de guardado (`F6`) | `scripts/save_system.gd:176-199` | Restauración | Sanitiza montos (`maxi(..., 0)`), valida claves de inventario contra `PlayerStats.ITEMS` y soporta migración de guardados antiguos con bloques opcionales omitidos. |

## 3. Verificación Automatizada (`tools/test_phase9_content.gd`)

Validado en Godot 4.7.2 (`gl_compatibility`):
- Protección de sectores activos de misión/historia en `SectorManager.pinned_sectors()` con sincronización inmediata.
- Conservación de patrimonio en transferencias bancarias, compra/consumo de inventario y no duplicación de recompensas narrativas.
- Entrada, apertura de mostrador y salida limpia en los **6 tipos de interiores** (`tienda`, `restaurant`, `pharmacy`, `hospital`, `bank`, `workshop`), restaurando posición exterior, orientación de cámara y liberando el nodo `_room`.
- Carga de guardado heredado (`version=1` mínimo sin bloques opcionales) y recuperación automática desde `.bak.json` ante archivo principal corrupto.
