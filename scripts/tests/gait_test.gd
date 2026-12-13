extends Node
## Visual Upgrade 2.0, Fase 7: passadas com o pé preso ao chão e comemoração sem flutuar.
## Mede o deslizamento do pé de apoio (velocidade da sola no chão / velocidade do corpo) e a altura
## dos pés nas animações paradas. Não abre carreira nem mexe em save.
var ok := 0
var fail := 0

func _check(c: bool, msg: String, extra := "") -> void:
	if c: ok += 1
	else: fail += 1
	print(("  OK  " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func _sole(r: P3DRig, s: String) -> Vector3:
	return (r.j["shin_" + s] as Node3D).global_transform * P3DRig.SOLE

## Deslizamento médio do pé de apoio, em fração da velocidade do corpo.
func _slip(anim: String, v: float, keeper := false, k := 1.0) -> Dictionary:
	var r := P3DRig.make({}, keeper)
	add_child(r)
	r.play(anim, 0.0)
	r.step(0.0)
	var dt := 1.0 / 240.0 * k
	var prev := {"l": _sole(r, "l"), "r": _sole(r, "r")}
	var data := {"l": [], "r": []}
	for i in 720:
		r.position.z -= v * dt
		r.step(dt)
		for s in ["l", "r"]:
			var p := _sole(r, s)
			data[s].append([p.y, Vector2(p.x - prev[s].x, p.z - prev[s].z).length() / dt])
			prev[s] = p
	var miny := INF
	for s in data:
		for e in data[s]: miny = minf(miny, e[0])
	var tot := 0.0
	var n := 0
	for s in data:
		for e in (data[s] as Array).slice(240):
			if e[0] < miny + 0.008:
				tot += e[1]
				n += 1
	r.queue_free()
	return {"slip": tot / maxf(1, n) / maxf(v, 0.001), "miny": miny, "n": n}

## Altura do pé mais baixo ao longo da animação: [mín, máx, fração no ar > 4 cm, mín na janela pedida].
func _feet(anim: String, length: float, win := Vector2(-1, -1), keeper := false) -> Array:
	var r := P3DRig.make({}, keeper)
	add_child(r)
	r.play(anim, 0.0)
	r.step(0.0)
	var lo := INF
	var hi := -INF
	var air := 0
	var wlo := -INF
	var whi := -INF
	var n := int(length * 120.0)
	for i in n:
		r.step(1.0 / 120.0)
		var t := float(i + 1) / 120.0
		var m := minf(_sole(r, "l").y, _sole(r, "r").y)
		lo = minf(lo, m)
		hi = maxf(hi, m)
		if m > 0.04: air += 1
		if t >= win.x and t <= win.y: whi = maxf(whi, m)
	r.queue_free()
	return [lo, hi, float(air) / n, whi]

func _ready() -> void:
	await get_tree().process_frame
	var t0 := Time.get_ticks_msec()
	print("== PASSADAS (Fase 7) ==")
	for c in [["caminha", 1.2], ["caminha", 2.2], ["corrida", 3.5], ["corrida", 5.6], ["sprint", 7.6], ["drible", 3.0], ["drible", 4.2]]:
		var m := _slip(c[0], c[1])
		_check(m.slip < 0.2 and m.n > 30, "%s a %.1f m/s: pé de apoio desliza menos de 20%%" % [c[0], c[1]], "%.0f%%" % (m.slip * 100.0))
		_check(m.miny > -0.04, "%s: a chuteira não afunda no gramado" % c[0], "%.3f m" % m.miny)
	var gk := _slip("corrida", 5.6, true)
	_check(gk.slip < 0.2, "goleiro correndo: pé de apoio desliza menos de 20%", "%.0f%%" % (gk.slip * 100.0))
	var slow := _slip("corrida", 5.6, false, 0.25)
	_check(slow.slip < 0.2, "câmera lenta: o pé continua preso (relógio da passada pela distância)", "%.0f%%" % (slow.slip * 100.0))
	# parado no lugar a passada ainda roda (vitrine, menu, criação)
	var r := P3DRig.make({})
	add_child(r)
	r.play("corrida", 0.0)
	r.step(0.0)
	for i in 30: r.step(1.0 / 60.0)
	_check(absf(r.ap.current_animation_position - 0.5) < 0.02, "parado no lugar a corrida roda no tempo normal", "%.3f s" % r.ap.current_animation_position)
	r.queue_free()
	print("== PÉS NO CHÃO ==")
	for a in ["idle", "vitoria", "aplaude", "taca_loop", "pose", "lamento", "preparo"]:
		var f := _feet(a, 3.0)
		_check(f[0] > -0.03 and f[1] < 0.03, "%s: os dois pés no chão, sem flutuar nem afundar" % a, "%.3f a %.3f m" % [f[0], f[1]])
	var cm := _feet("comemora", 2.6, Vector2(0.9, 1.8))
	_check(cm[0] > -0.03, "comemoração: a chuteira não afunda", "%.3f m" % cm[0])
	_check(cm[3] < 0.03, "comemoração (aviãozinho): um pé sempre no chão", "%.3f m" % cm[3])
	_check(cm[1] < 0.3 and cm[2] < 0.5, "comemoração: só sai do chão nos pulos, sem pairar", "máx %.2f m, %.0f%% no ar" % [cm[1], cm[2] * 100.0])
	var pu := _feet("pula", 1.2)
	_check(pu[0] > -0.03 and pu[1] < 0.4, "pulos: aterrissa no chão (sem afundar) e pula até 40 cm", "%.3f a %.2f m" % [pu[0], pu[1]])
	var gc := _feet("comemora", 1.2, Vector2(-1, -1), true)
	_check(gc[0] > -0.03, "goleiro comemorando: não afunda", "%.3f m" % gc[0])
	var lf := (load("res://scripts/live/live_field.gd") as GDScript).source_code
	_check(not lf.contains("clampf(sp2 / ref"), "campo ao vivo não acelera a passada por conta própria (o rig usa a distância)")
	# mistura entre passadas devagar: dura o mesmo tempo real (não se estica por segundos)
	var rb := P3DRig.make({}, false)
	add_child(rb)
	rb.play("caminha", 0.0)
	rb.step(0.0)
	for i in 30:
		rb.position.z -= 1.0 / 60.0
		rb.step(1.0 / 60.0)
	rb.play("corrida", 0.2)
	var blend_frames := 0
	for i in 120:
		rb.position.z -= 1.0 / 60.0
		rb.step(1.0 / 60.0)
		if _blending(rb): blend_frames += 1
	_check(blend_frames <= 15, "troca caminhada → corrida a 1 m/s: a mistura dura ~0,2 s de tempo real", "%d quadros" % blend_frames)
	rb.queue_free()
	_fase8()
	print("PASSADAS: %d verificações, %d falha(s) em %.1fs" % [ok + fail, fail, (Time.get_ticks_msec() - t0) / 1000.0])
	get_tree().quit(1 if fail > 0 else 0)

## A pose ainda difere da corrida pura = a mistura com a caminhada continua.
func _blending(r: P3DRig) -> bool:
	# sem API pública de pesos: compara a pose com a corrida pura no mesmo instante
	var pos := r.ap.current_animation_position
	var ref := P3DRig.make({}, false)
	add_child(ref)
	ref.play("corrida", 0.0)
	ref.ap.seek(pos, true)
	var d := (_sole(r, "l") - r.global_position).distance_to(_sole(ref, "l") - ref.global_position)
	ref.free()
	return d > 0.01

## Visual Upgrade 2.0, Fase 8: goleiro, árbitro e bola (modelo e textura).
func _fase8() -> void:
	print("== GOLEIRO, ÁRBITRO E BOLA (Fase 8) ==")
	var img: Image = P3DArt.ball_tex().get_image()
	var dark := 0
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).v < 0.3: dark += 1
	var frac := float(dark) / (img.get_width() * img.get_height())
	_check(img.get_width() >= 64 and img.get_height() >= 32, "bola: textura com mais detalhe (64 x 32)", "%dx%d" % [img.get_width(), img.get_height()])
	_check(frac > 0.08 and frac < 0.3, "bola: gomos pretos de bola de futebol (sem marca)", "%.0f%% escuro" % (frac * 100.0))
	var b := P3DBall.new()
	add_child(b)
	var sm := b.mesh.mesh as SphereMesh
	_check(sm.radial_segments >= 16 and sm.rings >= 10, "bola: esfera mais redonda", "%d x %d" % [sm.radial_segments, sm.rings])
	b.free()
	var gk := P3DRig.make({"gloves": Color("#2e9e4f")}, true)
	add_child(gk)
	_check(gk.roles.has("gloves2") and (gk.roles["gloves2"] as Array).size() == 2, "goleiro: punho da luva em outra cor nos dois braços")
	var glove: BoxMesh = ((gk.roles["gloves"] as Array)[0] as MeshInstance3D).mesh
	_check(glove.size.x >= 0.15 and glove.size.y >= 0.16, "goleiro: luva grande (palma larga)", "%.3f x %.3f" % [glove.size.x, glove.size.y])
	_check(not gk.roles.has("badge"), "goleiro não tem distintivo de árbitro")
	gk.free()
	var pl := P3DRig.make({}, false)
	add_child(pl)
	_check(not pl.roles.has("badge") and not pl.roles.has("gloves2"), "jogador de linha: sem luva nem distintivo")
	pl.free()
	var lab := load("res://scripts/labs/pixel3d_stadium_lab.gd")
	var rk: Dictionary = lab.REF_KIT
	var rf := P3DRig.make(rk, false)
	add_child(rf)
	_check(rf.roles.has("badge") and bool(rk.get("ref", false)), "árbitro: distintivo no peito, apito e relógio")
	_check(String(rk.get("number", "")) == "", "árbitro: sem número na camisa")
	var ok_col := true
	for mi in rf.roles.get("badge", []):
		var m := (mi as MeshInstance3D).material_override as StandardMaterial3D
		if m and m.albedo_color.r < 0.8: ok_col = false
	_check(ok_col, "árbitro: distintivo amarelo")
	rf.free()
