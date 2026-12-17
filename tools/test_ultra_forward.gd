extends SceneTree
## GTA PASTO — Fase 12 (Bloque N3): Verificacion real de arranque en perfil ULTRA (Forward+ / Vulkan).
## Comprueba que el juego arranca sin crashear en Forward+, configura SDFGI/SSAO/SSIL/SSR/VolumetricFog/Glow
## y guarda una captura real de Plaza de Narino (rendimiento en GPU dedicada pendiente de hardware).

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var uargs := OS.get_cmdline_user_args()
	var out_png := uargs[0] if uargs.size() > 0 else "/home/johanxinho/GTAPASTO/docs/evidence/phase12_n3/ultra_forward_plus_plaza.png"
	DirAccess.make_dir_recursive_absolute(out_png.get_base_dir())

	var rm := RenderingServer.get_current_rendering_method()
	var gpu := RenderingServer.get_video_adapter_name()
	print("[N3] renderer=%s gpu=%s" % [rm, gpu])

	var t0 := Time.get_ticks_msec()
	var w: Node = load("res://main.tscn").instantiate()
	root.add_child(w)
	var guard := 0
	while not w.listo and guard < 4000:
		await process_frame
		guard += 1
	if not w.listo:
		push_error("[N3] Mundo no cargo en Forward+")
		quit(1)
		return
	var boot_ms := Time.get_ticks_msec() - t0
	GraphicsProfiles.apply(w, 3) # ULTRA
	var env: Environment = w.daynight.env
	var ok_method := (rm == "forward_plus")
	var ok_flags := env.sdfgi_enabled and env.ssao_enabled and env.ssil_enabled and env.ssr_enabled and env.volumetric_fog_enabled and env.glow_enabled
	print("[N3] boot_ms=%d method_ok=%s flags_ok=%s (sdfgi=%s ssao=%s ssil=%s ssr=%s vfog=%s glow=%s)" % [
		boot_ms, str(ok_method), str(ok_flags), str(env.sdfgi_enabled), str(env.ssao_enabled),
		str(env.ssil_enabled), str(env.ssr_enabled), str(env.volumetric_fog_enabled), str(env.glow_enabled)
	])

	w.daynight.day_minutes = 99999.0
	w.daynight.hour = 10.5
	w.weather.set_state(0, true)
	w.hud.visible = false
	w.player.visible = false
	w.slices.ensure_slice_loaded("centro_historico")
	var cam := Camera3D.new()
	cam.fov = 64.0
	cam.near = 0.2
	cam.far = 26000.0
	w.add_child(cam)
	cam.current = true
	var y := Ground.h(0.0, 0.0)
	cam.global_position = Vector3(6.5, Ground.h(6.5, 20.5) + 4.8, 20.5)
	cam.look_at(Vector3(-2.0, y + 3.6, -6.0), Vector3.UP)
	w.daynight._process(0.016)

	var t_f0 := Time.get_ticks_usec()
	for _i in 12:
		if w.toast != null:
			w.toast.visible = false
		await process_frame
	var dt_s := float(Time.get_ticks_usec() - t_f0) / 1000000.0
	var fps := 12.0 / maxf(dt_s, 0.001)
	var vram_mb := float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)) / 1048576.0
	var img := root.get_viewport().get_texture().get_image()
	img.save_png(out_png)
	print("[N3] Saved %s | vega_fwd_plus_fps=%.1f | vram_mb=%.1f" % [out_png, fps, vram_mb])

	quit(0 if (ok_method and ok_flags) else 1)
