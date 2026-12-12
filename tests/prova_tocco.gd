extends SceneTree
## Prova dei gesti con le dita sulle mappe 2D e 3D:
## la rotazione segue le dita, due dita inclinano la vista 3D, la mappa non salta quando si staccano le dita.
## godot --headless --path . -s tests/prova_tocco.gd

var errori := 0
var passate := 0

func controlla(ok: bool, cosa: String) -> void:
	print(("OK    " if ok else "ERRORE ") + cosa)
	if ok:
		passate += 1
	else:
		errori += 1

func tocca(n: Control, i: int, p: Vector2, giu: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = i
	e.position = p
	e.pressed = giu
	n._gui_input(e)

func trascina(n: Control, i: int, da: Vector2, a: Vector2) -> void:
	# a piccoli passi, come le dita vere
	var passi := 10
	for k in passi:
		var e := InputEventScreenDrag.new()
		e.index = i
		var p0 := da.lerp(a, float(k) / passi)
		var p1 := da.lerp(a, float(k + 1) / passi)
		e.position = p1
		e.relative = p1 - p0
		n._gui_input(e)

## due dita che girano insieme attorno al loro centro (il punto medio resta fermo: niente spostamento)
func gira_due(n: Control, c: Vector2, a: Vector2, b: Vector2, gradi: float) -> void:
	var passi := 10
	for k in passi:
		for coppia in [[0, a], [1, b]]:
			var e := InputEventScreenDrag.new()
			e.index = coppia[0]
			var p0 := ruota_intorno(c, coppia[1], gradi * k / passi)
			var p1 := ruota_intorno(c, coppia[1], gradi * (k + 1) / passi)
			e.position = p1
			e.relative = p1 - p0
			n._gui_input(e)

func ruota_intorno(c: Vector2, p: Vector2, gradi: float) -> Vector2:
	return c + (p - c).rotated(deg_to_rad(gradi))

func aspetta(k := 5) -> void:
	for i in k:
		await process_frame

func fine() -> void:
	print("PROVA TOCCO: %d verifiche passate, " % passate, "tutto a posto" if errori == 0 else "%d errori" % errori)
	quit(1 if errori > 0 else 0)

## Prova di una vista 2D. da_schermo/a_schermo: conversioni schermo <-> mappa; stato: valori della vista
## (per controllare che non cambi nulla); ruota: se la vista ha la rotazione con due dita.
func prova_2d(m: Control, c: Vector2, da_schermo: Callable, a_schermo: Callable, stato: Callable, ruota: bool, nome := "2D") -> void:
	var a := c + Vector2(-150, 0)
	var b := c + Vector2(150, 0)
	if ruota:
		var punto: Vector2 = da_schermo.call(a)
		tocca(m, 0, a, true)
		tocca(m, 1, b, true)
		var a2 := ruota_intorno(c, a, 20)
		trascina(m, 0, a, a2)
		var dove: Vector2 = a_schermo.call(punto)
		controlla(dove.distance_to(a2) < 25.0, nome + ": il punto sotto il dito segue la rotazione delle dita (scarto %.1f px)" % dove.distance_to(a2))
		tocca(m, 0, a2, false)
	else:
		tocca(m, 0, a, true)
		tocca(m, 1, b, true)
		trascina(m, 0, a, a + Vector2(-40, 0))
		tocca(m, 0, a + Vector2(-40, 0), false)
	# stacco un dito e trascino l'altro: non deve muoversi nulla
	var prima = stato.call()
	trascina(m, 1, b, b + Vector2(100, 60))
	controlla(str(stato.call()) == str(prima), nome + ": staccando un dito la mappa non salta")
	tocca(m, 1, b + Vector2(100, 60), false)
	# un dito solo sposta, e il punto sotto il dito resta sotto il dito
	var p0 := c + Vector2(40, 30)
	var w0: Vector2 = da_schermo.call(p0)
	tocca(m, 0, p0, true)
	trascina(m, 0, p0, p0 + Vector2(60, -40))
	tocca(m, 0, p0 + Vector2(60, -40), false)
	var sc: float = (a_schermo.call(w0) as Vector2).distance_to(p0 + Vector2(60, -40))
	controlla(sc < 3.0, nome + ": un dito trascina la mappa (scarto %.1f px)" % sc)
	# pizzico: le dita si allontanano, lo zoom cresce (la distanza fra due punti della mappa sullo schermo aumenta)
	var q1: Vector2 = da_schermo.call(c + Vector2(-50, 0))
	var q2: Vector2 = da_schermo.call(c + Vector2(50, 0))
	tocca(m, 0, c + Vector2(-100, 0), true)
	tocca(m, 1, c + Vector2(100, 0), true)
	trascina(m, 0, c + Vector2(-100, 0), c + Vector2(-160, 0))
	tocca(m, 0, c + Vector2(-160, 0), false)
	tocca(m, 1, c + Vector2(100, 0), false)
	var d1: float = (a_schermo.call(q1) as Vector2).distance_to(a_schermo.call(q2))
	controlla(d1 > 100.0 * 1.15, nome + ": il pizzico ingrandisce (%.0f -> %.0f px)" % [100.0, d1])

## Prova di una vista 3D. proietta: punto 3D -> schermo (coordinate del Control); pitch: valore
## dell'inclinazione; posa: posizione della camera (per controllare che non salti).
func prova_3d(m: Control, c: Vector2, terra: Vector3, proietta: Callable, pitch: Callable, posa: Callable, nome := "3D") -> void:
	var s0: Vector2 = proietta.call(terra)
	var a := c + Vector2(-150, 0)
	var b := c + Vector2(150, 0)
	tocca(m, 0, a, true)
	tocca(m, 1, b, true)
	gira_due(m, c, a, b, 20)
	await aspetta(2)
	var s1: Vector2 = proietta.call(terra)
	var giro := (s0 - c).angle_to(s1 - c)
	controlla(giro > 0.05, nome + ": la mappa gira nello stesso verso delle dita (%.1f gradi)" % rad_to_deg(giro))
	tocca(m, 0, ruota_intorno(c, a, 20), false)
	await aspetta(2)
	var cam_prima: Vector3 = posa.call()
	var b2 := ruota_intorno(c, b, 20)
	trascina(m, 1, b2, b2 + Vector2(-90, 120))
	await aspetta(2)
	controlla((posa.call() as Vector3).distance_to(cam_prima) < 0.001, nome + ": staccando un dito la mappa non salta")
	tocca(m, 1, b2 + Vector2(-90, 120), false)
	# un dito solo sposta la camera
	await aspetta(2)
	var cp: Vector3 = posa.call()
	tocca(m, 0, c, true)
	trascina(m, 0, c, c + Vector2(80, 60))
	tocca(m, 0, c + Vector2(80, 60), false)
	await aspetta(2)
	controlla((posa.call() as Vector3).distance_to(cp) > 0.001, nome + ": un dito sposta la vista")
	# pizzico: la camera si avvicina
	var cz: Vector3 = posa.call()
	tocca(m, 0, c + Vector2(-100, 0), true)
	tocca(m, 1, c + Vector2(100, 0), true)
	trascina(m, 0, c + Vector2(-100, 0), c + Vector2(-160, 0))
	tocca(m, 0, c + Vector2(-160, 0), false)
	tocca(m, 1, c + Vector2(100, 0), false)
	await aspetta(2)
	var dz0: float = cz.distance_to(terra)
	var dz1: float = (posa.call() as Vector3).distance_to(terra)
	controlla(dz1 < dz0 * 0.95, nome + ": il pizzico avvicina la camera (%.2f -> %.2f)" % [dz0, dz1])
	# due dita che salgono insieme: cambia l'inclinazione
	var p_prima: float = pitch.call()
	tocca(m, 0, c + Vector2(-120, 100), true)
	tocca(m, 1, c + Vector2(120, 100), true)
	trascina(m, 0, c + Vector2(-120, 100), c + Vector2(-120, 0))
	trascina(m, 1, c + Vector2(120, 100), c + Vector2(120, 0))
	tocca(m, 0, c + Vector2(-120, 0), false)
	tocca(m, 1, c + Vector2(120, 0), false)
	await aspetta(2)
	var p_dopo: float = pitch.call()
	controlla(absf(p_dopo - p_prima) > 0.01, nome + ": due dita che salgono insieme inclinano la vista (pitch %.2f -> %.2f)" % [p_prima, p_dopo])

func _initialize() -> void:
	var main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	await aspetta(5)
	seed(12)
	var ses := DPSession.new()
	ses.nuova({"posti": ["ia", "ia", "ia", "ia", "u", "ia", "ia"], "nomi": ["", "", "", "", "Prova", "", ""], "livello": 1,
		"ultimo_anno": 0, "classiche": true, "seme": 4242})
	main.start_game(ses)
	await aspetta(20)
	var b = main.current.board
	b.pitch = 0.9
	b.dist = 6.0
	b.yaw = 0.3
	b.target = Vector3.ZERO
	b._cam()
	await aspetta(2)
	var scala: Vector2 = b.size / Vector2(b.vp.size)
	await prova_3d(b, b.size / 2.0, b.target + Vector3(1.0, 0, 0.4),
		func(p: Vector3) -> Vector2: return b.cam.unproject_position(p) * scala,
		func() -> float: return b.pitch,
		func() -> Vector3: return b.cam.global_position)
	fine()
