extends "res://scripts/tests/nav_audit.gd"
## v22.9 — PLAYER CREATOR 2.0: testes e capturas do editor de jogador.
## Cobre: NOVA CARREIRA abre o editor (sem os 5 heróis), todas as opções, girar, zoom, aleatório,
## confirmar, salvar, carregar, 2D (rosto/corpo/retrato/sprite animado), 3D (lance, construção,
## estádio), troca de clube, saves antigos, criador clássico de reserva e nada fora da tela.
##   xvfb-run -a godot --path . res://scenes/tests/creator_shots.tscn

const OUT := "user://shots_v229"
var cr: Node

func snap(n: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(OUT)
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [OUT, n])

func offscreen(root: Control) -> Array:
	var bad: Array = []
	var vw := get_viewport().get_visible_rect().size
	for c in root.find_children("*", "Control", true, false):
		var cc := c as Control
		if not cc.is_visible_in_tree() or cc.size.x <= 1.0: continue
		if cc is SubViewportContainer or cc.get_parent() is SubViewportContainer: continue
		# dentro de uma rolagem, conta só a largura (a altura rola)
		var r := cc.get_global_rect()
		if r.position.x < -2.0 or r.end.x > vw.x + 2.0: bad.append("%s %s" % [cc.name, str(r)])
	return bad

func _ready() -> void:
	await get_tree().process_frame
	OS.low_processor_usage_mode = false
	SaveManager.settings.hugo_tips = false
	SaveManager.settings.erase("creator")
	var t_all := Time.get_ticks_msec()
	# carreira antiga (herói M01) no espaço 2: precisa continuar igual depois da atualização
	SaveManager.delete_slot(2)
	GameManager.new_career({"hero": "M02", "slot": 2, "seed": 7})
	GameManager.save_now()
	var legacy_n := String(GameManager.s.n)
	GameManager.close_career()
	SaveManager.delete_slot(SLOT)
	main = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var t_menu := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - t_menu < 16000: await wait(0.1)
	await wait(1.2)

	print("\n-- NOVA CARREIRA abre o editor novo --")
	main.current._start(SLOT)
	await wait(1.0)
	cr = main.current
	ok(main.current_name == "creator" and main.current_game_state == "CREATING_PLAYER", "NOVA CARREIRA abre o PLAYER CREATOR 2.0", main.current_name)
	ok(cr.find_children("*", "HeroShowcase", true, false).is_empty() and menu_button("RAFA") == null, "os 5 protagonistas genéricos não aparecem mais")
	ok(cr.rig != null and cr.vpc != null and cr.rig.face_plate != null, "prévia 3D com o boneco e o rosto")
	await snap("01_identidade_vazia")
	cr.go_step(1)
	ok(cr.step == 0 and cr.warn != "", "sem nome não avança (aviso na tela)")
	cr.nome = "Lucas"; cr.sobrenome = "Andrade"; cr.apelido = "Lukinha"; cr.nat = "Argentina"; cr.nasc = {"d": 21, "m": 9}
	cr.warn = ""
	cr._build_panel()
	cr._update_info()
	await snap("02_identidade")
	var bad := offscreen(cr)
	ok(bad.is_empty(), "IDENTIDADE: nada fora da tela", str(bad.slice(0, 3)))

	print("\n-- APARÊNCIA: abas e todas as opções --")
	cr.go_step(1)
	ok(cr.step == 1 and cr.tabs_row.visible and cr.tabs_row.get_child_count() == 5, "APARÊNCIA com as abas CABELO, ROSTO, PELE, BARBA, DETALHES")
	var rig_id: int = cr.rig.get_instance_id()
	var vp_id: int = cr.vp.get_instance_id()
	var fails0 := fails
	var hair_ids := PlayerLook.ids("cabelos")
	for id in hair_ids:
		cr.look.hair = id
		cr._look_changed()
		var n: int = (cr.rig.roles.get("hair", []) as Array).size()
		if (id == "H16") != (n == 0): ok(false, "cabelo %s monta no 3D" % id, str(n))
	ok(fails == fails0 and hair_ids.size() >= 20, "%d cabelos montam no boneco 3D (careca sem peças)" % hair_ids.size())
	cr.look.hair = "H14"; cr.look.hi = "#dcc07a"
	cr._look_changed()
	ok((cr.rig.roles.get("hair_hi", []) as Array).size() == 2, "mechas aparecem no 3D")
	var cats := {"rostos": "face", "olhos": "eyes", "sobrancelhas": "brows", "bocas": "mouth", "narizes": "nose", "marcas": "marks", "barbas": "beard", "chuteiras": "boots", "uniformes": "kit", "mangas": "mangas"}
	var counts := {}
	for cat in cats:
		var okc := true
		for id in PlayerLook.ids(cat):
			cr.look[cats[cat]] = id
			cr._look_changed()
			if String(cr.rig.look.get(cats[cat], "")) != id: okc = false
		counts[cat] = PlayerLook.ids(cat).size()
		ok(okc, "%s: todas as %d opções aplicadas no boneco" % [cat, counts[cat]])
	cr.look.beard = "BD03"; cr.look.mangas = "curta"; cr.look.kit = "listrado"
	cr._look_changed()
	ok((cr.rig.roles.get("beard", []) as Array).size() > 0 and (cr.rig.roles.get("shirt2", []) as Array).size() >= 6, "barba e listras no 3D")
	for e in PlayerLook.EXPRS:
		cr.rig.set_expr(e)
		if cr.rig.expr != AvatarArt.expr_of(e): ok(false, "expressão %s" % e)
	ok(cr.rig.expr == "bravo", "as 6 expressões trocam o rosto 3D")
	var skins: Array = PlayerLook.lib().peles
	var sk_ok := true
	for c in skins:
		cr.look.skin = c
		cr._look_changed()
		for mi in cr.rig.roles.skin:
			if not ((mi as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.is_equal_approx(Color(c)): sk_ok = false
	ok(sk_ok and skins.size() >= 12, "%d tons de pele, iguais em rosto, braços, mãos e pernas" % skins.size())
	ok(cr.rig.get_instance_id() == rig_id and cr.vp.get_instance_id() == vp_id, "tudo atualiza sem recarregar a cena 3D")
	cr.look.skin = "#bb7a4f"; cr.look.expr = "confiante"
	cr._look_changed()
	for i in 5:
		cr.tab = i
		cr._build_tabs()
		cr._build_panel()
		await wait(0.35)
		await snap("0%d_aparencia_%s" % [3 + i, String(cr.TABS[i]).to_lower()])
		bad = offscreen(cr)
		if not bad.is_empty(): ok(false, "aba %s: nada fora da tela" % cr.TABS[i], str(bad.slice(0, 3)))
	ok(true, "abas montadas e capturadas")

	print("\n-- acessórios e regras de compatibilidade --")
	for a in PlayerLook.ids("acessorios"):
		var lk := PlayerLook.defaults()
		lk.acc = [a]
		var sl := PlayerLook.sanitize(lk)
		if not a in sl.acc: ok(false, "acessório %s sozinho" % a)
	var t1 := PlayerLook.sanitize({"hair": "H05", "acc": ["faixa"]})
	var t2 := PlayerLook.sanitize({"mangas": "longa", "acc": ["mangas"]})
	var t3 := PlayerLook.sanitize({"acc": ["meias", "tornozeleira"]})
	ok(t1.acc.is_empty() and t2.acc.is_empty() and t3.acc == ["meias"], "faixa x black power, manguito x manga longa e meias altas x tornozeleira não combinam")
	cr.look.acc = ["faixa", "munhequeira", "meias"]
	cr.look.hair = "H02"
	cr._look_changed()
	ok((cr.rig.roles.get("acc", []) as Array).size() >= 3, "acessórios aparecem no 3D")

	print("\n-- CORPO e UNIFORME --")
	cr.go_step(2)
	var bio_ok := true
	for b in ["magro", "atletico", "normal", "forte", "robusto"]:
		cr.look.body = b
		cr._look_changed()
		if cr.rig.look.body != b: bio_ok = false
	ok(bio_ok, "5 biotipos")
	cr.look.alt = 1.0
	cr._look_changed()
	var tall: float = cr.rig.scale.y
	cr.look.alt = 0.0
	cr._look_changed()
	ok(tall > cr.rig.scale.y and PlayerLook.height_cm({"alt": 1.0}) == 200 and PlayerLook.height_cm({"alt": 0.0}) == 165, "altura controlada (1,65 a 2,00 m)", "%.3f / %.3f" % [tall, cr.rig.scale.y])
	cr.look.alt = 0.55; cr.look.body = "atletico"; cr.look.musc = 0.6
	cr._look_changed()
	cr._build_panel()
	await snap("08_corpo")
	cr.go_step(3)
	cr.look.kit = "personalizado"; cr.look.kit_c1 = "#1565c0"; cr.look.kit_c2 = "#f5c518"; cr.look.boots = "BT07"; cr.look.boots_c1 = "#f2f2f2"; cr.look.boots_c2 = "#e8402a"
	cr._look_changed()
	cr._build_panel()
	ok(Color(cr.rig.kit.shirt).is_equal_approx(Color("#1565c0")), "uniforme personalizado com as cores escolhidas")
	await snap("09_uniforme")
	bad = offscreen(cr)
	ok(bad.is_empty(), "UNIFORME: nada fora da tela", str(bad.slice(0, 3)))

	print("\n-- girar e zoom --")
	cr._set_view("frente")
	await wait(0.6)
	var y0: float = cr.pivot.rotation.y
	var c := center(cr.vpc)
	var dr := InputEventScreenTouch.new(); dr.index = 0; dr.position = c; dr.pressed = true
	Input.parse_input_event(dr)
	for k in 10:
		var d := InputEventScreenDrag.new(); d.index = 0; d.position = c + Vector2(12 * (k + 1), 0); d.relative = Vector2(12, 0)
		Input.parse_input_event(d)
		await get_tree().process_frame
	dr = InputEventScreenTouch.new(); dr.index = 0; dr.position = c + Vector2(120, 0); dr.pressed = false
	Input.parse_input_event(dr)
	await wait(0.6)
	ok(absf(cr.pivot.rotation.y - y0) > 1.0, "arrastar com o dedo gira o jogador", "%.2f -> %.2f" % [y0, cr.pivot.rotation.y])
	cr._set_view("costas")
	await wait(0.8)
	await snap("10_costas")
	cr._set_view("lado")
	await wait(0.8)
	await snap("11_lado")
	var far: float = cr.cam.position.distance_to(Vector3(0, 1, 0))
	cr._set_view("rosto")
	await wait(0.9)
	ok(cr.cam.position.distance_to(Vector3(0, 1.7, 0)) < far * 0.6, "zoom no rosto")
	await snap("12_rosto_zoom")
	cr._set_view("frente")

	print("\n-- aparência aleatória coerente --")
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var coh := true
	var seen := {}
	for i in 60:
		var r := PlayerLook.random(rng)
		seen[r.hair] = true
		if r != PlayerLook.sanitize(r): coh = false
		if r.hair == "H16" and String(r.hi) != "": coh = false
		var si: int = skins.find(r.skin)
		if si >= 11 and not r.hair_col in ["#121012", "#2b1a12", "#4a2c1a", "#2f5fd0", "#c8283a", "#2fa05a", "#e06fa8"]: coh = false
	ok(coh and seen.size() >= 12, "60 aparências aleatórias válidas e coerentes (%d cabelos diferentes)" % seen.size())
	cr._randomize()
	await wait(0.4)
	ok(cr.rig.look == PlayerLook.sanitize(cr.look), "RANDOMIZAR aplica no boneco na hora")
	await snap("13_aleatorio")
	cr._restore()
	ok(cr.look == PlayerLook.defaults(), "RESTAURAR volta ao padrão")
	# aparência final do teste
	cr.look = PlayerLook.sanitize({"hair": "H08", "hair_col": "#121012", "hi": "#c4672c", "skin": "#78442b", "face": "F04", "eyes": "E02",
		"brows": "B02", "mouth": "M04", "beard": "BD01", "body": "forte", "alt": 0.62, "kit": "moderno", "boots": "BT02",
		"boots_c1": "#16161a", "boots_c2": "#f5c518", "acc": ["munhequeira", "faixa"], "acc_col": "#f2f2f2", "expr": "confiante"})
	cr._look_changed()

	print("\n-- POSIÇÃO e animações --")
	cr.go_step(4)
	cr.pos = "Meia"; cr.num = 8; cr.pe = "Canhoto"; cr.pos2 = ["Atacante"]; cr.sty = "Armador"
	cr._build_panel()
	await snap("14_posicao")
	bad = offscreen(cr)
	ok(bad.is_empty(), "POSIÇÃO: nada fora da tela", str(bad.slice(0, 3)))
	cr.go_step(5)
	var miss: Array = []
	for a in cr.ANIMS:
		if not cr.rig.ap.has_animation(String(a[0])): miss.append(a[0])
	ok(miss.is_empty() and cr.ANIMS.size() == 14, "14 animações no mesmo esqueleto", str(miss))
	for a in ["sprint", "giro", "passe", "drible", "vitoria", "alonga", "pose", "comemora"]:
		cr._play(a)
		await wait(0.45)
		if a in ["drible", "vitoria", "pose", "comemora"]: await snap("15_anim_%s" % a)
	ok(cr.rig.expr == "comemorando", "comemorar troca a expressão do rosto 3D")
	cr.go_step(6)
	await wait(0.4)
	await snap("16_confirmar")
	bad = offscreen(cr)
	ok(bad.is_empty(), "CONFIRMAR: nada fora da tela", str(bad.slice(0, 3)))

	print("\n-- voltar não perde as escolhas --")
	var keep: Dictionary = cr.look.duplicate(true)
	cr.go_step(5); cr.go_step(4); cr.go_step(3); cr.go_step(2); cr.go_step(1); cr.go_step(0)
	ok(cr.look == keep and cr.nome == "Lucas" and cr.nat == "Argentina", "VOLTAR até o começo mantém tudo")
	cr.go_step(6)

	print("\n-- CONFIRMAR cria a carreira --")
	cr._confirm()
	cr._confirm()   # toque duplo
	await wait(1.6)
	var s: Dictionary = GameManager.s
	ok(main.has_active_career and String(s.hero) == PlayerLook.ID and s.look == PlayerLook.sanitize(keep), "carreira criada com a aparência do editor", main.current_name)
	ok(String(s.n) == "Lucas Andrade" and String(s.nick) == "Lukinha" and String(s.nat) == "Argentina" and s.pos == "Meia" and s.pos2 == ["Atacante"] and int(s.num) == 8 and s.pe == "Canhoto", "identidade: nome, apelido, nacionalidade, posição, secundária, número, pé")
	ok(int(s.nasc.d) == 21 and int(s.nasc.m) == 9 and int(s.age) == 16, "data de nascimento guardada (16 anos)")
	var a_exp := PlayerLogic.make_attributes("Armador", "Meia", 16, "Canhoto")
	var same_keys := true
	for k in a_exp: if not s.a.has(k): same_keys = false
	ok(same_keys and s.a.size() == a_exp.size(), "atributos do sistema original (aparência não cria atributo)")
	ok(not main.has_meta("creator_draft"), "rascunho do editor apagado depois de criar")
	await snap("17_inicio_carreira")

	print("\n-- salvar e carregar --")
	GameManager.save_now()
	var meta := SaveManager.slot_meta(SLOT)
	ok(meta.get("look") is Dictionary and String(meta.hero) == PlayerLook.ID, "o espaço do save guarda a aparência (só dados)")
	var raw := FileAccess.get_file_as_string(SaveManager.path(SLOT))
	ok(not "res://" in raw.substr(raw.find("\"look\""), 900) and not "/home/" in raw and not "Node" in raw.substr(raw.find("\"look\""), 900), "save sem nós nem caminhos absolutos")
	GameManager.close_career()
	ok(GameManager.load_slot(SLOT), "carrega a carreira criada")
	ok(GameManager.s.look == PlayerLook.sanitize(keep) and String(GameManager.s.hero) == PlayerLook.ID, "aparência igual depois de carregar")

	print("\n-- 2D: rosto, corpo, retrato e sprite animado --")
	var f1 := Assets.hero_face(PlayerLook.ID, "comemorando")
	var f2 := Assets.hero_face(PlayerLook.ID, "triste")
	var bd := Assets.hero_body(PlayerLook.ID)
	var pt := Assets.hero_portrait(PlayerLook.ID)
	ok(f1 is ImageTexture and f1.get_size() == Vector2(320, 384) and f1 != f2, "rostos 2D com expressões diferentes", str(f1.get_size()) if f1 else "")
	ok(bd is ImageTexture and bd.get_height() > bd.get_width() * 1.8 and pt is ImageTexture, "corpo inteiro e retrato 2D", str(bd.get_size()) if bd else "")
	var d0 := AvatarArt.draws
	Assets.hero_face(PlayerLook.ID, "comemorando")
	ok(AvatarArt.draws == d0, "arte 2D fica no cache (não redesenha)")
	var ha := HeroAnim.make(PlayerLook.ID, [Color.RED, Color.WHITE])
	var hm := ha.material as ShaderMaterial
	ok(hm != null and float(hm.get_shader_parameter("use_skin")) > 0.5 and Color(hm.get_shader_parameter("skin")).is_equal_approx(Color(String(keep.skin))), "sprite animado das partidas 2D usa a pele do editor")
	ha.free()
	var drill_src := FileAccess.get_file_as_string("res://scripts/ui/train_drill.gd")
	ok("HeroAnim.make(String(s.get(\"hero\"" in drill_src, "treino usa o mesmo sprite do protagonista (pele e cabelo do editor)")
	# vitrine das artes 2D numa tela de teste
	var gal := Control.new()
	gal.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bgc := ColorRect.new(); bgc.color = Color("#0b0709"); bgc.set_anchors_preset(Control.PRESET_FULL_RECT); gal.add_child(bgc)
	main.overlay.add_child(gal)
	var ei := 0
	for e in ["normal", "sorrindo", "confiante", "serio", "determinado", "bravo", "comemorando", "triste"]:
		var tr := TextureRect.new(); tr.texture = Assets.hero_face(PlayerLook.ID, e)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT; tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		gal.add_child(tr)
		tr.position = Vector2(10 + (ei % 4) * 176, 10 + (ei / 4) * 214); tr.size = Vector2(170, 204)
		var el := Label.new(); el.text = e; el.position = tr.position + Vector2(4, 182); gal.add_child(el)
		ei += 1
	var tb := TextureRect.new(); tb.texture = bd
	tb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT; tb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; gal.add_child(tb)
	tb.position = Vector2(20, 450); tb.size = Vector2(300, 680)
	var tp := TextureRect.new(); tp.texture = pt
	tp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; tp.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT; tp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST; gal.add_child(tp)
	tp.position = Vector2(340, 450); tp.size = Vector2(360, 330)
	await snap("18_arte_2d")
	gal.queue_free()
	main.go("player")
	await wait(0.9)
	await snap("19_tela_jogador")

	print("\n-- troca de clube: uniforme segue o clube, aparência fica --")
	var old_club := String(GameManager.s.club)
	var b1 := Assets.hero_body(PlayerLook.ID)
	var other := ""
	for t in Data.teams.league:
		if String(t.n) != old_club and not Data.team_colors(String(t.n))[0].is_equal_approx(Data.team_colors(old_club)[0]): other = String(t.n); break
	GameManager.s.club = other
	var b2 := Assets.hero_body(PlayerLook.ID)
	ok(b1 != b2 and GameManager.s.look == PlayerLook.sanitize(keep), "outro clube: uniforme muda, aparência continua", other)
	var kk := AvatarArt.career_kit(GameManager.s.look)
	ok(Color(kk.shirt).is_equal_approx(Data.team_colors(other)[0]), "cor do clube novo no uniforme")
	GameManager.s.club = old_club

	print("\n-- 3D: lance, construção e estádio com o jogador criado --")
	var kit := Lance3D.kit_for(Data.team_colors(old_club), 8)
	kit.look = GameManager.s.look
	var gl: Control = (load("res://scenes/labs/pixel3d_goal_lab.tscn") as PackedScene).instantiate()
	main.overlay.add_child(gl)
	await wait(0.4)
	gl.play_match({"kit": kit, "outcome": "GOL", "kind": "shot", "cine": false})
	await wait(1.0)
	ok(not gl.shooter.look.is_empty() and gl.shooter.face_plate != null and gl.keeper.look.is_empty(), "finalização 3D: o atacante é o jogador criado")
	await snap("20_lance3d")
	gl.queue_free()
	await wait(0.3)
	var pl: Control = (load("res://scenes/labs/pixel3d_play_lab.tscn") as PackedScene).instantiate()
	main.overlay.add_child(pl)
	await wait(0.4)
	pl.play_match({"kit": kit, "foe_kit": Lance3D.kit_for([Color("#222222"), Color("#eeeeee")], 4), "outcome": "", "cine": false})
	await wait(1.2)
	var mates_clean := true
	for m in pl.mates:
		if not (m as P3DRig).look.is_empty() or Color(m.kit.skin).is_equal_approx(Color(String(GameManager.s.look.skin))): mates_clean = false
	ok(not pl.hero.look.is_empty() and mates_clean, "construção 3D: protagonista com a aparência; companheiros não copiam pele nem cabelo")
	await snap("21_construcao3d")
	pl.queue_free()
	await wait(0.3)
	var st: Control = (load("res://scenes/labs/pixel3d_stadium_lab.tscn") as PackedScene).instantiate()
	main.overlay.add_child(st)
	await wait(0.4)
	st.play_match({"mode": "entrada", "kit": kit, "title": "TESTE", "sub": "", "teams": "A x B"})
	await wait(3.2)
	ok(not st.home_rigs[0].look.is_empty() and st.home_rigs[1].look.is_empty(), "entrada no estádio: o jogador criado na fila")
	await snap("22_estadio")
	st.queue_free()
	await wait(0.3)

	print("\n-- saves antigos --")
	GameManager.close_career()
	ok(GameManager.load_slot(2), "carreira antiga (herói) carrega")
	ok(not GameManager.s.has("look") and String(GameManager.s.hero) == "M02" and String(GameManager.s.n) == legacy_n, "carreira antiga continua igual (sem aparência nova)")
	var lf := Assets.hero_face("M02", "feliz")
	ok(lf != null and lf.resource_path.begins_with("res://assets/players/"), "herói antigo mantém a arte dele", lf.resource_path if lf else "")
	var broken := SaveManager.migrate({"hero": PlayerLook.ID, "look": {"hair": "XYZ", "skin": 12}}, SaveManager.SAVE_VERSION)
	ok(broken.look.hair == "H02" and String(broken.look.skin).begins_with("#"), "aparência inválida no save vira a padrão (sem travar)")
	ok(SaveManager.SAVE_VERSION == 3, "SAVE_VERSION não mudou")
	GameManager.close_career()

	print("\n-- criador clássico de reserva --")
	main.show_menu()
	await wait(0.8)
	SaveManager.settings.creator = "classico"
	main.current._start(SLOT)
	await wait(0.8)
	ok(main.current_name == "creation", "Configurações > CLÁSSICO volta para a tela dos 5 heróis")
	SaveManager.settings.erase("creator")
	main.show_menu()
	await wait(0.5)

	SaveManager.delete_slot(SLOT)
	SaveManager.delete_slot(2)
	print("\nCRIADOR: %d falha(s) em %.1fs" % [fails, (Time.get_ticks_msec() - t_all) / 1000.0])
	get_tree().quit(1 if fails > 0 else 0)
