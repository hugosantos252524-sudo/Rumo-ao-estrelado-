extends Node
## v21.4: teste e galeria do gerador original de escudos (CrestForge). Roda sem tela:
##   godot --headless --path . res://scenes/tests/crest_gallery.tscn
## Confere combinações, determinismo, variedade, transparência, versões alternativas, todos os
## formatos e emblemas, e o tempo de desenho. Salva as folhas em user://crest_gallery.

const OUT := "user://crest_gallery"
var ok := 0
var fails: Array = []

func _check(cond: bool, nm: String) -> void:
	if cond: ok += 1
	else:
		fails.append(nm)
		print("CREST FALHA: ", nm)

func _sig(img: Image) -> int:
	return hash(img.get_data())

func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
	_check(CrestForge.combinations() >= 100000, "centenas de milhares de combinações (%d)" % CrestForge.combinations())
	# determinismo
	var a := CrestForge.spec_from_id("CLUBE_TESTE")
	_check(str(a) == str(CrestForge.spec_from_id("CLUBE_TESTE")), "mesmo ID, mesmo escudo")
	_check(_sig(CrestForge.render(a, 64)) == _sig(CrestForge.render(a, 64)), "mesmo desenho nas duas vezes")
	# variedade
	var specs: Array = []
	var seen := {}
	var sigs := {}
	for i in 48:
		var sp := CrestForge.spec_from_seed(1000 + i * 7919)
		specs.append(sp)
		seen[str(sp)] = true
		sigs[_sig(CrestForge.render(sp, 48))] = true
	_check(seen.size() == 48, "48 sementes, 48 escudos diferentes (%d)" % seen.size())
	_check(sigs.size() == 48, "48 desenhos diferentes (%d)" % sigs.size())
	# transparência fora do escudo e escudo opaco no centro
	var t0 := Time.get_ticks_msec()
	var all_ok := true
	for sp in specs.slice(0, 12):
		var im := CrestForge.render(sp, 96)
		if im.get_pixel(0, 0).a > 0.01 or im.get_pixel(95, 95).a > 0.01 or im.get_pixel(95, 0).a > 0.01: all_ok = false
		if im.get_pixel(48, 52).a < 0.99: all_ok = false
	var ms := (Time.get_ticks_msec() - t0) / 12.0
	_check(all_ok, "cantos transparentes e centro opaco")
	print("CREST tempo médio por escudo de 96 px: %.1f ms" % ms)
	_check(ms < 1500.0, "tempo de desenho aceitável (%.0f ms)" % ms)
	# entradas ruins não quebram
	var bad := CrestForge.sanitize({"shape": 99, "layout": -4, "emblem": 500, "border": 9, "stars": 40, "badge": 7, "c1": "lixo", "c2": "#00ff00"})
	_check(bad.shape == CrestForge.SHAPES.size() - 1 and bad.layout == 0 and bad.emblem == CrestForge.EMBLEMS.size() - 1 and bad.stars == 5 and bad.badge == 1, "valores fora do intervalo são corrigidos")
	_check(Color.html_is_valid(String(bad.c1)) and String(bad.c2) == "#00ff00", "cor inválida trocada, cor válida mantida")
	_check(CrestForge.render({}, 32).get_width() == 32, "spec vazio desenha um escudo padrão")
	# versões alternativas
	var base := CrestForge.spec_from_seed(4242)
	base.stars = 2
	base.layout = 1
	var vs := {}
	for vn in CrestForge.VARIANTS:
		vs[_sig(CrestForge.render(base, 64, vn))] = true
	_check(vs.size() == CrestForge.VARIANTS.size(), "as 5 versões saem diferentes (%d)" % vs.size())
	_check(_sig(CrestForge.render(base, 64, "xyz")) == _sig(CrestForge.render(base, 64, "principal")), "versão desconhecida vira a principal")
	# todos os formatos e emblemas desenham algo dentro do escudo
	var shape_specs: Array = []
	for sh in CrestForge.SHAPES.size():
		var sp2 := CrestForge.spec_from_seed(77)
		sp2.shape = sh
		sp2.stars = sh % 4
		shape_specs.append(sp2)
	var emb_specs: Array = []
	var emb_sigs := {}
	for e in CrestForge.EMBLEMS.size():
		var sp3 := {"shape": 1, "layout": 0, "emblem": e, "border": 0, "stars": 0, "badge": 0, "c1": "#1f3f8f", "c2": "#ffffff", "c3": "#eebd40"}
		emb_specs.append(sp3)
		emb_sigs[_sig(CrestForge.render(sp3, 48))] = true
	_check(emb_sigs.size() == CrestForge.EMBLEMS.size(), "22 emblemas, 22 desenhos (%d)" % emb_sigs.size())
	var layout_specs: Array = []
	for l in CrestForge.LAYOUTS.size():
		layout_specs.append({"shape": 0, "layout": l, "emblem": l % CrestForge.EMBLEMS.size(), "border": l % 5, "stars": 0, "badge": 1, "c1": "#c8102e", "c2": "#ffffff"})
	_check(CrestForge.describe(a).begins_with("Escudo "), "descrição em português")
	# cache
	var tx := CrestForge.texture(a, 64)
	_check(tx == CrestForge.texture(a, 64), "textura reaproveitada do cache")
	# folhas da galeria
	CrestForge.sheet(specs, 128, 8).save_png(OUT + "/galeria.png")
	CrestForge.sheet(emb_specs, 128, 6).save_png(OUT + "/emblemas.png")
	CrestForge.sheet(shape_specs, 128, 5).save_png(OUT + "/formatos.png")
	CrestForge.sheet(layout_specs, 128, 6).save_png(OUT + "/campos.png")
	var var_specs: Array = []
	for i in 4: var_specs.append(specs[i * 5])
	var rows: Array = []
	for vn in CrestForge.VARIANTS: rows.append(CrestForge.sheet(var_specs, 128, 4, vn))
	var vimg := Image.create(rows[0].get_width(), 128 * rows.size(), false, Image.FORMAT_RGBA8)
	vimg.fill(Color(0, 0, 0, 0))
	for i in rows.size(): vimg.blend_rect(rows[i], Rect2i(Vector2i.ZERO, rows[i].get_size()), Vector2i(0, i * 128))
	vimg.save_png(OUT + "/versoes.png")
	_check(FileAccess.file_exists(OUT + "/galeria.png"), "galeria salva")
	print("CREST ok %d falhas %d" % [ok, fails.size()])
	get_tree().quit(0 if fails.is_empty() else 1)
