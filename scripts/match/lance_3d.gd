class_name Lance3D
extends RefCounted
## v22.1: a finalização do herói em 3D com visual pixel, dentro da partida da carreira.
##
## Só a parte visual: o MatchEngine já resolveu o lance antes. A cena recebe o resultado
## (GOL, DEFESA ou ERRO) e monta um chute que termina exatamente assim. Nada é gravado.
## Desliga em animações reduzidas, na velocidade Turbo e na opção "Lances em 3D" (Configurações).

const SCENE := "res://scenes/labs/pixel3d_goal_lab.tscn"
const MAX_MS := 20000

static var last_result := ""      # o que a cena mostrou por último (testes)

static func enabled() -> bool:
	return bool(SaveManager.settings.get("lance3d", true)) and not Motion.reduced()

## Que cena mostrar para o lance já resolvido. "" = este lance não tem cena 3D.
## Cabeçada de escanteio, falta (tem minigame próprio) e impedimento ficam no minicampo.
static func outcome_of(kind: String, res: Dictionary) -> String:
	if res.is_empty() or bool(res.get("off", false)): return ""
	if String(res.get("sp", "")) in ["escanteio", "falta"]: return ""
	var fx := String(res.get("fx", ""))
	if kind == "dribble": return "GOL" if fx == "gol" else ""
	if kind != "shot" and kind != "pen": return ""
	if fx == "gol": return "GOL"
	if fx != "chute": return ""
	# sem gol: o texto da narração diz se foi o goleiro ou se a bola saiu
	return "DEFESA" if "goleiro" in String(res.get("t", "")).to_lower() else "ERRO"

## Uniforme do herói a partir das cores do clube (sem escudo, sem marca).
static func kit_for(cols: Array, number: int) -> Dictionary:
	var c0: Color = cols[0] if cols.size() > 0 else Color("#c4182c")
	var c1: Color = cols[1] if cols.size() > 1 else Color("#f2f2f2")
	if c0.get_luminance() > 0.8 and c1.get_luminance() > 0.8: c1 = Color("#14204a")
	return {"shirt": c0, "shorts": c1, "socks": c0, "num": Color("#14204a") if c0.get_luminance() > 0.6 else Color.WHITE, "number": str(number)}

## Toca a cena por cima da partida e devolve o resultado mostrado.
## Não depende da tela da partida continuar viva: se ela for remontada no meio, a cena termina sozinha.
static func play(host: Node, opts: Dictionary) -> String:
	last_result = ""
	if host == null or not host.is_inside_tree() or not ResourceLoader.exists(SCENE): return ""
	var tree := host.get_tree()
	CrashGuard.enter("lance3d")   # v22.2: se o app morrer aqui, a próxima abertura desliga o 3D
	var lab: Control = (load(SCENE) as PackedScene).instantiate()
	lab.name = "Lance3D"
	host.add_child(lab)
	lab.play_match(opts)
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(lab) and lab.is_inside_tree() and String(lab.stage) != "FIM" and Time.get_ticks_msec() - t0 < MAX_MS:
		await tree.process_frame
	CrashGuard.leave("lance3d")
	if not is_instance_valid(lab): return ""
	last_result = String(lab.result)
	# pequena pausa no quadro final e some suavemente
	var t1 := Time.get_ticks_msec()
	while is_instance_valid(lab) and Time.get_ticks_msec() - t1 < 250: await tree.process_frame
	if is_instance_valid(lab):
		lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var tw := lab.create_tween()
		tw.tween_property(lab, "modulate:a", 0.0, 0.25)
		tw.tween_callback(lab.queue_free)
	return last_result
