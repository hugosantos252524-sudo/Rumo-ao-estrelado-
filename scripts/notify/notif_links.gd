class_name NotifLinks
extends RefCounted
## Deep links (v19.0): o destino de cada notificação abre a tela certa.
## Ordem segura: sem carreira ativa -> guarda o destino e abre depois do CONTINUAR (sem perder nada);
## destino inexistente -> abre a Central de Notificações com aviso.
## Formato: "tela" ou "tela:aba" (ex.: "life:familia", "studio:update_190").

const VALID := ["home", "match", "training", "player", "club", "transfers", "finances", "life", "relationships",
	"news", "achievements", "medical", "social", "studio", "calendar", "notifs", "inventory", "shop"]

## Abre o destino. Devolve true se abriu a tela pedida, false se caiu na central.
static func route(main: Node, target: String) -> bool:
	if target == "":
		return false
	var parts := target.split(":", true, 1)
	var screen: String = parts[0]
	var arg: String = parts[1] if parts.size() > 1 else ""
	NotifAnalytics.count("abertas", screen)
	if not main.can_access_career_module() and screen != "studio":
		# sem carreira aberta (jogo aberto pela notificação): a carreira só abre pelo fluxo oficial
		# (CONTINUAR/CARREGAR do menu). O destino fica guardado e abre logo depois da entrada.
		main.set_meta("notif_pending", target)
		if main.current_name != "menu" and main.current_name != "loading": main.go("menu")
		main.toast("Toque em CONTINUAR para abrir o aviso.", "info")
		return false
	if not screen in VALID:
		main.go("notifs")
		main.toast("Esse aviso não está mais disponível.", "info")
		return false
	if screen == "life" and arg != "": main.set_meta("life_tab", arg)
	if screen == "studio" and arg != "": main.set_meta("studio_open", arg)
	if main.current_name == screen: return true   # já está lá: nada de tela duplicada
	return main.go(screen)
