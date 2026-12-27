extends Node

# Только смена выдаёт сюжетные задания. Печь, фотоловушка, кровать
# и шкаф сообщают о совершённом действии, не переключая день сами.
enum Stage {
	PHOTO, RETURN, DUSK, KNOCKS, SEAL, REPORT, REST, ASLEEP,
	ARM, NORTH, UNSEAL, BEARING, LAST_CALL, ENDING, FINISHED
}
const DISPATCH := "Вера  ·  Кордон-1"
const THOUGHT := "Андрей  ·  про себя"
const OTHER := "Несущая без позывного"
const ME := "Андрей  ·  в эфире"

var stage := Stage.PHOTO
var clock := 0.0
var bearing_time := 0.0
var choice_time := 0.0
var knock_index := 0
var need_fire := false
var saved_task := ""
var saved_target := ""
var prompt: Label
var hold_key := 0
var hold_time := 0.0
var hold_length := 0.0
var hold_point
var hold_text := ""
var ending_answer := false

@onready var player = get_parent()
@onready var world = player.get_parent()
@onready var stove = world.find_child("StovePoint", true, false)
@onready var tower = world.find_child("QuestPoint_2", true, false)
@onready var watcher = world.find_child("ForestWatcher", true, false)
@onready var env = player.env_node

func _ready():
	process_mode = Node.PROCESS_MODE_PAUSABLE
	prompt = player.prompt_label
	if not prompt:
		prompt = Label.new()
		player.hud.add_child(prompt)
		prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
		prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
		prompt.offset_top = -108
		prompt.offset_bottom = -48
		prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		prompt.add_theme_constant_override("outline_size", 5)
	prompt.visible = false
	task(Stage.PHOTO, "Проверить фотоловушку\nна южной просеке", "QuestPoint_1")
	_intro()

func _intro():
	await get_tree().create_timer(1.4, false).timeout
	if stage != Stage.PHOTO:
		return
	var lines: Array[String] = [
		"Андрей, приём. Это диспетчер с Кордона-1. Смена твоя началась.",
		"Сегодня по плану обход южной просеки — проверь фотоловушку, вчера там датчик сработал."
	]
	var clips: Array[AudioStream] = [
		preload("res://res/sound/radio/d1_1.mp3"),
		preload("res://res/sound/radio/d1_2.mp3")
	]
	player.play_radio_message(DISPATCH, lines, clips)
	say(DISPATCH, "И кружку с печки сними. Эмалированную, со сколом. В прошлый раз ты мне всю ручку расплавил.")
	say(THOUGHT, "Вера помнит про кружку. Значит, уже не сердится.")

func task(next: Stage, text: String, target := ""):
	cancel_hold()
	stage = next
	clock = 0.0
	player.set_quest(player.current_day, text, target)

func say(sender: String, words: String):
	var lines: Array[String] = [words]
	player.play_radio_message(sender, lines)

func photo_read():
	if stage != Stage.PHOTO:
		return
	player.startle(0.24)
	say(THOUGHT, "У оленя на шее что-то белое. Эмаль? Нет, отсюда не разобрать.")
	say(DISPATCH, "На обратном пути подбери бересты. К вечеру до минус восьми обещали.")
	_return_home()

func _return_home():
	if env and env.has_method("begin_dusk"):
		env.begin_dusk()
	task(Stage.RETURN, "Вернуться на пост\nи растопить печь", "StovePoint")
	if watcher and player.current_day > 1:
		watcher.spawn_watcher()

func check_locker():
	match stage:
		Stage.ARM:
			say(THOUGHT, "Ключ в замке. Под ним ещё тёплая капля воска. Кто вскрывал пломбу?")
			task(Stage.NORTH, "Осмотреть датчик\nна северной вышке", "QuestPoint_2")
		Stage.SEAL:
			say(THOUGHT, "Протянул нитку через обе дужки. Прижал большим пальцем воск. Теперь узнаю.")
			say(OTHER, "Покрепче прижми, Андрюш. У тебя руки холодные.")
			task(Stage.REPORT, "Вызвать Веру у печи", "StovePoint")
		Stage.UNSEAL:
			say(THOUGHT, "Воск цел. А на его обратной стороне — такой же отпечаток. Изнутри.")
			say("Записка в прикладе", "«Вера, если опять услышу себя, я промолчу. Ты тоже. А. 23 декабря».")
			say(THOUGHT, "Сегодня двадцать третье. Даже клякса моя, от левой руки.")
			task(Stage.NORTH, "Найти магнитофон\nна северной вышке", "QuestPoint_2")

func inspect_tower():
	if stage != Stage.NORTH:
		return
	if player.current_day == 2:
		say(THOUGHT, "Датчик вырван. В развилке провода — клочья зимней шерсти. А выше, на третьей перекладине, след от босой пятки.")
		say(OTHER, "Северная, сними кружку с печки. Эмалированную, со сколом.")
		say(DISPATCH, "Андрей, ты с кем там? У меня твоя кнопка передачи зажата с утра.")
		player.signal_status = "ПОМЕХИ"
		_return_home()
	else:
		say("Магнитофон  ·  23 декабря, 19:40", "Вера, вижу свой пост. В окне человек. Поднимаю руку… Господи. Он поднял раньше.")
		say(THOUGHT, "Мой голос. До семи сорока ещё полдня. Надо посмотреть, что там сейчас.")
		bearing_time = 0.0
		task(Stage.BEARING, "На вышке смотреть\nв сторону своего поста", "QuestPoint_2")

func _observe(delta: float):
	if not tower.player_in_zone:
		bearing_time = 0.0
		return
	var angle: float = tower.home_bearing(stove)
	if absf(angle) <= 0.21:
		bearing_time += delta
		if bearing_time >= 2.5:
			player.startle(0.55)
			say(THOUGHT, "Там дым. Я же выгреб золу перед выходом.")
			say(OTHER, "Вера, вижу свой пост. В окне человек. Поднимаю руку…")
			say(THOUGHT, "Я держу бинокль обеими руками.")
			_return_home()
	else:
		bearing_time = 0.0

func fire_tended():
	if need_fire:
		need_fire = false
		player.set_quest(player.current_day, saved_task, saved_target)
		return
	if stage != Stage.RETURN:
		return
	if watcher:
		watcher.stop_stalking()
	if env and env.has_method("finish_dusk"):
		env.finish_dusk()
	if player.current_day == 1:
		say(THOUGHT, "Потянуло смолой. В кружке на дне два чёрных волоска. Жёсткие, полые. Как у оленя.")
	elif player.current_day == 2:
		say(DISPATCH, "Я подняла журнал. Северную отключили в октябре. В рубке остался только старый магнитофон.")
	else:
		say(THOUGHT, "В золе отпечатались пять пальцев. У самого огня, где железо уже красное.")
	task(Stage.DUSK, "Остаться у огня\nдо темноты", "StovePoint")

func fire_out():
	if stage in [Stage.DUSK, Stage.KNOCKS, Stage.SEAL, Stage.REPORT, Stage.REST, Stage.LAST_CALL] and not need_fire:
		cancel_hold()
		need_fire = true
		saved_task = player.current_quest_text
		saved_target = str(player.quest_target.name) if player.quest_target else ""
		player.set_quest(player.current_day, "В печи одни угли.\nСрочно подбросить дров", "StovePoint")
		player.startle(0.22)

func _night():
	stove.night_reached = true
	knock_index = 0
	if player.current_day == 1:
		say(DISPATCH, "Друг мой, слышишь, как я стучу ложкой по кружке? Два раза. Это я связь проверяю.")
		task(Stage.KNOCKS, "Слушать эфир у огня", "StovePoint")
	elif player.current_day == 2:
		say(DISPATCH, "У меня на столе обе руки. Слышишь меня? Обе.")
		task(Stage.KNOCKS, "Прислушаться у огня", "StovePoint")
	else:
		say(OTHER, "Андрей, приём. Смена твоя началась.")
		task(Stage.KNOCKS, "Не отходить от печи", "StovePoint")

func _knocks():
	var day: int = player.current_day
	var beats := [1.0, 1.55, 4.8]
	var count := 2 if day == 1 else 3
	if knock_index < count and clock >= beats[knock_index]:
		var last := knock_index == 2
		player.knock(day, last)
		if day > 1:
			player.startle(0.63 if last else 0.15)
		knock_index += 1
	if clock < (2.6 if day == 1 else 5.55):
		return
	match day:
		1:
			say(DISPATCH, "Вот и славно. Скажи, как меня слышно, и ложись. Я до утра на связи.")
			task(Stage.REPORT, "Проверить связь у огня", "StovePoint")
		2:
			say(THOUGHT, "Два удара по стеклу. Третий — из оружейного шкафа.")
			task(Stage.SEAL, "Запереть шкаф\nи поставить пломбу", "GunLocker")
		3:
			stove.fuel = 5.0
			say(THOUGHT, "Рвануло тягу. Ещё чуть-чуть, и погаснет.")
			say(DISPATCH, "Андрей, я внизу, у лестницы. Я вижу тебя у окна. Отзовись, если ты меня видишь.")
			choice_time = 14.0
			task(Stage.LAST_CALL, "Ответить Вере\nили сохранить молчание", "StovePoint")
			fire_out()

func report():
	if stage == Stage.LAST_CALL:
		_end(true)
		return
	if player.current_day == 1:
		say(ME, "Слышу на пять. Кружка цела, Вер. Спокойной ночи.")
		say(THOUGHT, "Отпустил кнопку. Ещё секунду в ладони било чужое сердце.")
	else:
		say(ME, "Вер, скажи, как ты проверяешь связь?")
		say(DISPATCH, "Два раза ложкой. А что?")
		say(OTHER, "Три.")
	task(Stage.REST, "Лечь на койку,\nпока печь держит жар", "BedPoint")

func next_morning():
	if stage != Stage.ASLEEP:
		return
	stove.reset_fire()
	if env and env.has_method("morning"):
		env.morning()
	player.current_day += 1
	player.cold = 0.0
	player.fear = 0.08
	player.stamina = player.max_stamina
	player.signal_status = "ПРИЁМ" if player.current_day == 2 else "НЕТ СИГНАЛА"
	if player.current_day == 2:
		task(Stage.ARM, "Взять ружьё\nиз оружейного шкафа", "GunLocker")
	else:
		task(Stage.UNSEAL, "Проверить пломбу\nна оружейном шкафу", "GunLocker")

func wake():
	if stage == Stage.ARM:
		var lines: Array[String] = [
			"Андрей, подъём! Слышишь меня? Приём!",
			"Ночью снова сработала сигнализация, теперь уже на северной вышке. Наверное, браконьеры забрели.",
			"Сходи проверь периметр, пока светло. И ружьё с собой возьми, на всякий случай. Конец связи."
		]
		var clips: Array[AudioStream] = [
			preload("res://res/sound/radio/d2_1.mp3"),
			preload("res://res/sound/radio/d2_2.mp3"),
			preload("res://res/sound/radio/d2_3.mp3")
		]
		player.play_radio_message(DISPATCH, lines, clips)
	else:
		say(THOUGHT, "На койке с краю мокро. Кто-то сидел здесь всю ночь в снегу.")
		say(OTHER, "Северная. Плёнку забери. Иначе Вера услышит.")
		say(THOUGHT, "Вынул батарейки. Всё равно слышу.")

func _end(answered: bool):
	ending_answer = answered
	task(Stage.ENDING, "Конец смены")
	player.close_pda()
	player.light.visible = false
	player.startle(0.85)
	stove.reset_fire()
	if answered:
		say(ME, "Вера, стой! Я у печки. Я к окну даже не подходил.")
		say(DISPATCH, "Тогда зачем ты мне открыл?")
		say(THOUGHT, "Внизу хлопнула дверь. Я почувствовал, как моя рука поворачивает ключ. Обе ладони всё ещё на рации.")
	else:
		say(THOUGHT, "Кнопку я так и не нажал.")
		say("Андрей  ·  в эфире", "Поднимайся, Вер. Я тебе открыл.")
		say(THOUGHT, "Ступени скрипят подо мной. Вижу себя через стекло. Сижу у погасшей печки, зажав рот обеими руками.")

func _finish():
	task(Stage.FINISHED, "Конец записи")
	var screen := ColorRect.new()
	screen.color = Color(0.006, 0.009, 0.012)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	player.hud.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.modulate.a = 0.0
	var label := Label.new()
	screen.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = "КОРДОН-1     /     ЖУРНАЛ ПЕРЕДАЧИ СМЕНЫ\n\n21 декабря    10:05\n"
	label.text += "На пост заступили двое." if ending_answer else "Пост пуст. Ключ снаружи."
	label.text += "\n\n«Андрей, приём. Смена твоя началась».\n\n\n[Enter]  Начать заново"
	var fade := create_tween()
	fade.tween_property(screen, "modulate:a", 1.0, 2.2)
	fade.tween_callback(player.knock.bind(1, false))
	fade.tween_interval(0.55)
	fade.tween_callback(player.knock.bind(1, false))
	fade.tween_interval(2.8)
	fade.tween_callback(player.knock.bind(3, true))

func cancel_hold():
	hold_key = 0
	hold_time = 0.0

func action() -> String:
	if need_fire:
		return "Подбросить дров"
	match stage:
		Stage.PHOTO: return "Осмотреть фотоловушку"
		Stage.RETURN: return "Разжечь печь"
		Stage.ARM: return "Отпереть шкаф и взять ружьё"
		Stage.NORTH: return "Осмотреть датчик" if player.current_day == 2 else "Включить магнитофон"
		Stage.SEAL: return "Опечатать шкаф"
		Stage.UNSEAL: return "Снять пломбу"
		Stage.REPORT, Stage.LAST_CALL: return "Ответить Вере"
		Stage.REST: return "Лечь спать"
	return ""

func available():
	return player.quest_target and player.quest_target.player_in_zone and not player.radio_busy and not player.is_sleeping and not player.console_open and not player.photo_is_open and not player.photo_closing and not player.is_checking_ammo and not player.is_reloading and not player.is_shooting and not is_instance_valid(player.look_lock_target)

func begin(key):
	if not available() or action().is_empty():
		return false
	var radio := not need_fire and stage in [Stage.REPORT, Stage.LAST_CALL]
	if key != (KEY_V if radio else KEY_F):
		return false
	hold_key = key
	hold_point = player.quest_target
	hold_length = 1.6 if hold_point == stove and not radio else 0.75
	hold_time = 0.0
	return true

func _process(delta):
	prompt.visible = false
	if player.is_sleeping or player.radio_busy or player.console_open:
		cancel_hold()
		return
	if not need_fire:
		clock += delta
		match stage:
			Stage.DUSK:
				if stove.player_in_zone and (not env or env.time_of_day >= 0.8):
					_night()
			Stage.KNOCKS: _knocks()
			Stage.BEARING:
				_observe(delta)
				if stage == Stage.BEARING and tower.player_in_zone:
					var angle: float = tower.home_bearing(stove)
					prompt.text = "Смотреть на пост…" if absf(angle) <= 0.21 else ("← Левее" if angle > 0 else "Правее →")
					prompt.visible = true
			Stage.LAST_CALL:
				if stove.player_in_zone and not player.is_checking_ammo:
					choice_time -= delta
					if choice_time <= 0:
						_end(false)
			Stage.ENDING: _finish()
	if not available() or action().is_empty():
		cancel_hold()
		return
	var radio := not need_fire and stage in [Stage.REPORT, Stage.LAST_CALL]
	prompt.visible = true
	prompt.text = ("[V] " if radio else "[F] ") + action() + " · удерживать"
	if radio and stage == Stage.LAST_CALL:
		prompt.text += "  /  Молчать ещё %d с" % ceili(choice_time)
	if not hold_key:
		return
	if not Input.is_key_pressed(hold_key) or hold_point != player.quest_target:
		cancel_hold()
		return
	hold_time += delta
	prompt.text += "  %d%%" % int(100 * hold_time / hold_length)
	if hold_time >= hold_length:
		cancel_hold()
		prompt.visible = false
		if radio:
			report()
		elif stage == Stage.REST and not need_fire:
			task(Stage.ASLEEP, "До рассвета")
			hold_point.start_sleep_cinematic()
		else:
			hold_point.interact()
