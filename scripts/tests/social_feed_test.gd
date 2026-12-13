extends Control
## v24.8: Football Social. O feed dos outros perfis sai das notícias da carreira, é sempre o
## mesmo para as mesmas notícias, não mexe no sorteio da carreira e não grava nada.
var ok := 0
var fail := 0

func _check(c: bool, msg: String, extra := "") -> void:
	if c: ok += 1
	else: fail += 1
	print(("  OK  " if c else "  FAIL ") + msg + ("  (" + extra + ")" if extra != "" else ""))

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var safety := get_tree().create_timer(120.0)
	safety.timeout.connect(func() -> void:
		print("TEMPO ESGOTADO")
		get_tree().quit(2))
	print("== FOOTBALL SOCIAL ==")
	await get_tree().process_frame
	SaveManager.settings.hugo_tips = false
	var keep: Dictionary = {}
	for suf in ["", ".bak", ".tmp"]:
		var p: String = SaveManager.path(3) + String(suf)
		if FileAccess.file_exists(p): keep[p] = FileAccess.get_file_as_bytes(p)
	SaveManager.delete_slot(3)
	GameManager.new_career({"hero": "M01", "slot": 3, "seed": 31, "nome": "Teste Social", "apelido": "Testinho"})
	var s: Dictionary = GameManager.s
	for _k in 20: GameManager.auto_day()
	NewsSys.add(s, "Testinho marca dois e decide o clássico.", "partida")
	NewsSys.add(s, "Testinho se envolve em discussão com o árbitro.", "polemica")
	NewsSys.add(s, "Clube europeu observa Testinho.", "mercado")
	NewsSys.add(s, "Testinho sente a coxa e vira dúvida.", "lesao")
	NewsSys.add(s, "Testinho é eleito o melhor do mês.", "carreira")
	var news_n := (s.news as Array).size()
	var rng_before := str(GameManager.rng.state)
	var a := SocialFeed.build(s)
	var b := SocialFeed.build(s)
	_check(str(GameManager.rng.state) == rng_before, "montar o feed não mexe no sorteio da carreira")
	_check(a.size() > 0 and a.size() <= SocialFeed.MAX_ITEMS, "o feed tem posts (até %d)" % SocialFeed.MAX_ITEMS, "%d" % a.size())
	_check(JSON.stringify(a) == JSON.stringify(b), "as mesmas notícias geram sempre o mesmo feed")
	_check((s.news as Array).size() == news_n, "o feed não cria notícias")
	var cats := {}
	var good := true
	for it in a:
		cats[String(it.cat)] = it
		if not String(it.who).begins_with("@") or String(it.who).contains(" "): good = false
		if int(it.likes) < 0 or (it.c as Array).size() != 2 or String(it.text) == "": good = false
		if String(it.c[0]).get_slice(": ", 1) == String(it.c[1]).get_slice(": ", 1): good = false
		if String(it.cat) != "partida" and String(it.cat) != "premio":
			for cm in it.c: if "GOLAÇO" in String(cm) or "lance" in String(cm): good = false
	_check(good, "cada post tem perfil (@ sem espaço), texto, curtidas e 2 comentários diferentes que combinam com o assunto")
	_check(cats.has("partida") and String(cats.partida.who).ends_with("_oficial") and String(cats.partida.who).begins_with(SocialFeed.handle(String(s.club))), "jogo: quem posta é o perfil oficial do clube do jogador", String(cats.get("partida", {}).get("who", "")))
	_check(cats.has("polemica") and String(cats.polemica.who) == SocialFeed.PRESS and String(cats.polemica.tone) == "bad", "polêmica: a imprensa critica")
	_check(cats.has("mercado") and String(cats.mercado.who) == SocialFeed.MARKET, "mercado: o perfil de mercado comenta")
	_check(cats.has("lesao") and String(cats.lesao.tone) == "care" and "Testinho" in String(cats.lesao.text), "lesão: o clube manda força pelo apelido")
	var mates := {}
	for p in s.squad: mates[SocialFeed.handle(String(p.n))] = true
	_check(cats.has("carreira") and mates.has(String(cats.carreira.who)), "carreira: um companheiro do elenco comenta", String(cats.get("carreira", {}).get("who", "")))
	_check(SocialFeed.handle("São João Ãé") == "@sao_joao_ae", "nome com acento vira perfil sem acento", SocialFeed.handle("São João Ãé"))
	var main: Node = load("res://scenes/main/main.tscn").instantiate()
	add_child(main)
	var t0 := Time.get_ticks_msec()
	while main.current_name != "menu" and Time.get_ticks_msec() - t0 < 16000: await get_tree().create_timer(0.1).timeout
	await get_tree().create_timer(0.8).timeout
	# o menu e o cartão do jogador já gravam o que viram (card_tier etc.); aqui só conta a rede social
	var keys_before: Array = GameManager.s.keys()
	keys_before.sort()
	var snap := JSON.stringify(GameManager.s.get("soc", {}))
	main.go("social")
	await get_tree().create_timer(1.0).timeout
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("shot="):
			for sc in main.host.find_children("*", "ScrollContainer", true, false):
				(sc as ScrollContainer).scroll_vertical = 1150
			await get_tree().create_timer(0.5).timeout
			get_viewport().get_texture().get_image().save_png(arg.substr(5))
	var found := false
	var first := String(a[0].text)
	for l in main.host.find_children("*", "Label", true, false):
		if String((l as Label).text) == "O QUE ESTÃO FALANDO": found = true
	var shown := false
	for l in main.host.find_children("*", "Label", true, false):
		if String((l as Label).text) == first: shown = true
	_check(main.current_name == "social" and found, "a tela da rede social mostra O QUE ESTÃO FALANDO", main.current_name)
	_check(shown, "o post mais recente aparece na tela")
	var keys_after: Array = GameManager.s.keys()
	keys_after.sort()
	var extra: Array = []
	for k in keys_after: if not k in keys_before: extra.append(k)
	for k in keys_before: if not k in keys_after: extra.append("-" + str(k))
	_check(keys_after == keys_before, "abrir a rede social não cria campo no save", str(extra))
	_check(JSON.stringify(GameManager.s.get("soc", {})) == snap, "abrir a rede social não muda seguidores nem posts")
	main.queue_free()
	GameManager.s = {}
	SaveManager.delete_slot(3)
	for p: String in keep.keys():
		var f := FileAccess.open(String(p), FileAccess.WRITE)
		if f: f.store_buffer(keep[p]); f.close()
	print("%d verificações, %d falha(s)" % [ok + fail, fail])
	get_tree().quit(0 if fail == 0 else 1)
