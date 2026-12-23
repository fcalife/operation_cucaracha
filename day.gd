extends Control
## One day: loads the stage, runs the clock and gauge, and reports the result.
## The day only runs while the mouse is captured, so releasing it pauses everything.

signal finished(kills: int, target: int, silver: float)

const Data = preload("res://data.gd")
const MIX_RATE := 22050
const SOUND_PEAK := 100.0  # out of 127
const CRACK_SECONDS := 0.004
const DEATH_VOICES := 2  # per level
const DUST_RADIUS_MIN := 0.15  # weak throws still raise visible dust
const CENTER: PackedVector2Array = [Vector2.ZERO]
const WEAPON := Data.FLIPFLOP
const CHARGING_PITCH := Vector2(0.6, 1.5)  # at no charge and full charge
const CHARGING_QUIET_DB := -20.0  # added at no charge, and gone by full charge
const ANNOUNCE_SECONDS := 1.4
const SPRAY := Data.SPRAY
const CLOUD_FADE_SECONDS := 1.0
const GAS_SLOWEST := 0.25  # how fast the gas moves at the end of its life, against 1 at the start
const GAS_DRIFT := 0.1  # meters per second, up at the start and down at the end

var kills := 0
var silver := 0.0
var time_left := 0.0
var stage: Node3D
var death_sounds: Array[AudioStreamPlayer] = []

var _rules: Dictionary = Data.STAGES[Game.stage_index]
var _tier := -1
var _is_finished := false
var _day_length := 0.0
var _silver_per_kill := 0.0
var _bonus_scale := 1.0
var _impact_volume := 0.0
var _charging_volume := 0.0
var _smack_damage := 0.0
var _prop_sound := AudioStreamPlayer.new()
var _flipflop_kills := 0
var _spray_sound := AudioStreamPlayer.new()
var _spray_label := Label.new()
var _spray_charges := 0
var _poison_spec: Dictionary
var _poison_radius := 0.0
var _poison_seconds := 0.0
var _poison_interval_ticks := 1
var _poison_clock := 0.0
var _cloud_id := 0
var _clouds: Array[Dictionary] = []
var _cloud_mesh := SphereMesh.new()
var _fog_sent := false
var _fleck_mesh := QuadMesh.new()
var _fleck_material := ShaderMaterial.new()

@onready var view: SubViewportContainer = $View
@onready var viewport: SubViewport = $View/Viewport
@onready var player: Camera3D = $View/Viewport/Player
@onready var swarm: MultiMeshInstance3D = $View/Viewport/Swarm
@onready var effects: MultiMeshInstance3D = $View/Viewport/Effects
@onready var impact_sound: AudioStreamPlayer = $ImpactSound
@onready var charged_sound: AudioStreamPlayer = $ChargedSound
@onready var charging_sound: AudioStreamPlayer = $ChargingSound
@onready var full_charge_sound: AudioStreamPlayer = $FullChargeSound
@onready var music: AudioStreamPlayer = $Music
@onready var clock: Label = $Clock
@onready var earnings: Label = $Earnings
@onready var gauge: ProgressBar = $Gauge
@onready var gauge_label: Label = $GaugeLabel
@onready var announcement: Label = $Announcement
@onready var pause_overlay: Control = $PauseOverlay
@onready var pause_label: Label = $PauseOverlay/Center/Box/Message
@onready var end_day: Button = $PauseOverlay/Center/Box/EndDay


func _ready() -> void:
	stage = load(_rules.scene).instantiate()
	viewport.add_child(stage)
	viewport.move_child(stage, 0)
	player.can_move = stage.player_can_move
	player.position = stage.player_start.position
	player.rotation = stage.player_start.rotation
	player.smack_radius = Game.stat("smack_radius", WEAPON.radius)
	player.smack_cooldown = Game.stat("smack_cooldown", WEAPON.cooldown)
	swarm.setup(stage.bounds, stage.blocked_areas(), stage.nests(), Game.stat("spawn_rate", stage.spawn_rate), int(Game.stat("spawn_cap", stage.spawn_cap)))
	swarm.spawn(int(Game.stat("start_count", stage.start_count)))
	_smack_damage = Game.stat("smack_damage", WEAPON.damage)
	_prop_sound.stream = _make_noise(Data.PROP_SOUND)
	_prop_sound.max_polyphony = 2
	add_child(_prop_sound)
	_setup_spray()
	_day_length = Game.stat("day_seconds", _rules.day_seconds)
	_silver_per_kill = Game.stat("silver_per_kill", _rules.silver_per_kill)
	_bonus_scale = Game.stat("gauge_bonus_scale", 1.0)
	player.charge_seconds = WEAPON.throw.charge_seconds
	player.throw_radius_spread = WEAPON.throw.radius_spread
	player.charged.connect(charged_sound.play)
	charged_sound.stream = _make_ding(WEAPON.throw.charged_sound)
	player.smacked.connect(_on_smacked)
	player.thrown.connect(_on_thrown)
	_impact_volume = impact_sound.volume_db
	_charging_volume = charging_sound.volume_db
	end_day.pressed.connect(finish)
	for sound: Dictionary in WEAPON.death_sounds:
		var voice := AudioStreamPlayer.new()
		voice.stream = _make_noise(sound)
		voice.volume_db = sound.volume_db
		voice.max_polyphony = DEATH_VOICES
		add_child(voice)
		death_sounds.append(voice)
	impact_sound.stream = _make_noise(WEAPON.impact_sound)
	time_left = _day_length
	_add_gauge_ticks()
	_update_hud()


func _input(event: InputEvent) -> void:
	# Motion doesn't reach nodes inside the SubViewport, so it's passed on from here.
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.look(event.screen_relative)
	elif event.is_action_pressed(&"ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(delta: float) -> void:
	var running := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	view.process_mode = Node.PROCESS_MODE_INHERIT if running else Node.PROCESS_MODE_DISABLED
	pause_overlay.visible = not running
	_update_loops(running)
	if not running:
		var started := time_left < _day_length
		pause_label.text = "Day %d: %s\nClick to %s" % [Game.day, _rules.name, "resume" if started else "start"]
		end_day.visible = started
		return
	time_left -= delta
	if Input.is_action_just_pressed(&"weapon_1"):
		_fire_spray()
	_update_clouds(delta)
	_update_hud()
	if time_left <= 0.0:
		finish()


## The music plays while the day runs. Charging hums higher and louder, then gives way to the full-charge hum.
func _update_loops(running: bool) -> void:
	if running and not music.playing and not music.stream_paused:
		music.play()
	music.stream_paused = not running and music.has_stream_playback()
	var charge: float = player.charge_level()
	charging_sound.pitch_scale = lerpf(CHARGING_PITCH.x, CHARGING_PITCH.y, maxf(charge, 0.0))
	charging_sound.volume_db = _charging_volume + CHARGING_QUIET_DB * (1.0 - maxf(charge, 0.0))
	_set_playing(charging_sound, charge >= 0.0 and charge < 1.0)
	_set_playing(full_charge_sound, charge >= 1.0)


func _set_playing(sound: AudioStreamPlayer, on: bool) -> void:
	if on and not sound.playing:
		sound.play()
	elif not on and sound.playing:
		sound.stop()


func finish() -> void:
	if _is_finished:
		return
	_is_finished = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	finished.emit(kills, _rules.target, silver)


func _on_smacked(surface: Transform3D) -> void:
	_play_impact_sound(randf_range(0.9, 1.1), 0.0)
	# Particles wait for the flip-flop to land, so they burst out from under it.
	effects.play(WEAPON.impact, CENTER, Vector2.ZERO, player.DROP_SECONDS, player.smack_radius / Data.IMPACT_RADIUS, 1.0, surface)
	_hit(surface.origin, player.smack_radius, player.DROP_SECONDS, 1.0)
	_damage_props(surface, _smack_damage, player.DROP_SECONDS)


## Called when the thrown flip-flop lands, so nothing waits.
func _on_thrown(surface: Transform3D, charge: float) -> void:
	var radius: float = player.throw_radius(charge)
	var power: float = player.throw_power(charge)
	_play_impact_sound(lerpf(1.0, 0.5, charge) * randf_range(0.95, 1.05), lerpf(0.0, 5.0, charge))
	effects.play(WEAPON.throw.impact, CENTER, Vector2.ZERO, 0.0, maxf(radius, DUST_RADIUS_MIN) / Data.IMPACT_RADIUS, power, surface)
	_hit(surface.origin, radius, 0.0, maxf(power, 1.0))
	_damage_props(surface, lerpf(WEAPON.throw.damage.x, WEAPON.throw.damage.y, charge), 0.0)


func _play_impact_sound(pitch: float, extra_db: float) -> void:
	impact_sound.pitch_scale = pitch
	impact_sound.volume_db = _impact_volume + extra_db
	impact_sound.play()


## Kills around a point, scares the survivors and pays out. Roaches are on the floor,
## so hits higher up reach a smaller circle of it, and none at all when they're too high.
func _hit(at: Vector3, radius: float, effect_delay: float, gore_power: float) -> void:
	var point := Vector2(at.x, at.z)
	var killed: int = swarm.kill_in_radius(point, _floor_reach(radius, at.y), _floor_reach(radius + WEAPON.scare_margin, at.y))
	# Corpses it finishes off burst too, but only living roaches pay.
	var bursts: int = swarm.killed_at.size()
	if bursts == 0:
		return
	effects.play(WEAPON.death, swarm.killed_at, point, effect_delay, 1.0, gore_power)
	var death_sound := death_sounds[_death_level(bursts)]
	death_sound.pitch_scale = randf_range(0.85, 1.2)
	death_sound.play()
	if killed > 0:
		_score(killed)
		_flipflop_kills += killed
		player.dirt = minf(_flipflop_kills / float(WEAPON.dirt_kills), 1.0)


## Pays for kills and moves the gauge, whatever killed them.
func _score(killed: int) -> void:
	silver += Data.silver_for(kills, killed, _rules.target, _silver_per_kill, _bonus_scale)
	kills += killed
	var tier := Data.tier_at(kills, _rules.target)
	if tier > _tier:
		_tier = tier
		_announce(Data.THRESHOLDS[tier].name)
	_update_hud()


func _setup_spray() -> void:
	_spray_charges = int(Game.stat("spray_charges", 0.0))
	_poison_radius = Game.stat("poison_radius", SPRAY.radius)
	_poison_seconds = Game.stat("poison_seconds", SPRAY.seconds)
	_poison_interval_ticks = maxi(1, roundi(Game.stat("poison_interval", SPRAY.interval) / Data.POISON_TICK))
	# Poison ignores armor and only ever targets enemies, never props.
	_poison_spec = {"amount": Game.stat("poison_damage", SPRAY.damage), "targets": Data.TARGET_ENEMY, "pierce": true, "tint": SPRAY.flash, "death": "poison"}
	# A whole sphere a little wider than the dome, centered on the floor. The shader only draws what is above it.
	_cloud_mesh.radius = _poison_radius * 1.1
	_cloud_mesh.height = _poison_radius * 2.2
	_cloud_mesh.radial_segments = 16
	_cloud_mesh.rings = 8
	_fleck_material.shader = load("res://poison_flecks.gdshader")
	_fleck_material.set_shader_parameter(&"flecks", load("res://assets/effects/flecks.png"))
	_fleck_material.set_shader_parameter(&"height", _poison_radius * 0.9)
	_fleck_material.set_shader_parameter(&"radius", _poison_radius)
	_spray_sound.stream = _make_noise(SPRAY.sound)
	_spray_sound.volume_db = SPRAY.sound.volume_db
	add_child(_spray_sound)
	swarm.died.connect(func(points: PackedVector2Array) -> void: _score(points.size()))
	_spray_label.add_theme_font_size_override(&"font_size", 22)
	_spray_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_spray_label.visible = _spray_charges > 0
	add_child(_spray_label)
	_spray_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_spray_label.offset_left = 16.0
	_spray_label.offset_top = -44.0


func _fire_spray() -> void:
	var surface: Variant = player.aim()
	if _spray_charges <= 0 or surface == null:
		return
	_spray_charges -= 1
	_spray_sound.pitch_scale = randf_range(0.9, 1.1)
	_spray_sound.play()
	player.show_spray()
	_cloud_id += 1
	var built := _build_cloud()
	var node: Node3D = built.node
	var material: ShaderMaterial = built.material
	var origin: Vector3 = surface.origin
	node.position = Vector3(origin.x, 0.0, origin.z)
	node.scale = Vector3.ONE * 0.05
	(node.get_child(1).material_override as ShaderMaterial).set_shader_parameter(&"center", node.position)
	viewport.add_child(node)
	_clouds.append({"id": _cloud_id, "node": node, "material": material, "center": Vector2(origin.x, origin.z), "age": 0.0, "ticks": 0, "active": false, "fade": 1.0, "flow": randf() * 40.0, "lift": 0.0})
	_update_hud()


## The cloud's look: one mist-filled cylinder, see poison_cloud.gdshader. It's floor to ceiling, and the mesh a
## little wider than the mist so that its flat sides never show.
func _build_cloud() -> Dictionary:
	var material := ShaderMaterial.new()
	material.shader = load("res://poison_cloud.gdshader")  # already loaded by the loading screen
	var green: Color = SPRAY.body_from.lerp(SPRAY.body_to, randf())
	material.set_shader_parameter(&"body_color", green)
	material.set_shader_parameter(&"radius", _poison_radius)
	var node := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = _cloud_mesh
	body.material_override = material
	body.position.y = 0.01  # a hair above the floor
	node.add_child(body)
	node.add_child(_build_flecks(green))
	return {"node": node, "material": material}


## A few specks that drift up through the mist: one MultiMesh and one draw call, animated by poison_flecks.gdshader.
func _build_flecks(color: Color) -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = _fleck_mesh
	multimesh.instance_count = SPRAY.flecks
	for i in SPRAY.flecks:
		var angle := randf() * TAU
		var reach := sqrt(randf()) * _poison_radius * 0.85
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(cos(angle) * reach, 0.0, sin(angle) * reach)))
		multimesh.set_instance_custom_data(i, Color(randf(), float(randi() % 3) * 0.5, randf_range(0.16, 0.3), randf_range(0.04, 0.1)))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = multimesh
	var material: ShaderMaterial = _fleck_material.duplicate()
	material.set_shader_parameter(&"tint", color.lightened(0.15))
	instance.material_override = material
	instance.extra_cull_margin = _poison_radius  # the shader moves them, so the mesh bounds are wrong
	return instance


## Draws everything that's first used mid-day once in front of the camera, so the graphics driver compiles
## it now, under the loading screen, and not as a freeze the first time the player does it.
func warm_up() -> void:
	var cloud: Node3D = _build_cloud().node
	cloud.position = player.position + player.basis * Vector3(0.0, 0.0, -1.5)
	viewport.add_child(cloud)
	player.warm_up(true)
	for frame in 3:
		await get_tree().process_frame
	player.warm_up(false)
	cloud.queue_free()


## Clouds grow for a moment, then bite, pulse on the global poison tick, and fade out.
func _update_clouds(delta: float) -> void:
	_poison_clock += delta
	var pulses := 0
	while _poison_clock >= Data.POISON_TICK:
		_poison_clock -= Data.POISON_TICK
		pulses += 1
	for i in range(_clouds.size() - 1, -1, -1):
		var cloud := _clouds[i]
		cloud.age += delta
		var node: Node3D = cloud.node
		var live: float = cloud.age - SPRAY.delay
		# The gas slows as it ages, and drifts up at first, then sinks. Gentle on purpose.
		var life := clampf(live / _poison_seconds, 0.0, 1.0)
		cloud.flow += delta * lerpf(1.0, GAS_SLOWEST, life)
		cloud.lift += delta * lerpf(GAS_DRIFT, -GAS_DRIFT, life)
		_set_gas(cloud)
		if not cloud.active and live >= 0.0:
			cloud.active = true
			swarm.add_zone(cloud.id, cloud.center, _poison_radius, _poison_spec)
		if not cloud.active:
			node.scale = Vector3.ONE * lerpf(0.05, 1.0, sin(cloud.age / SPRAY.delay * PI * 0.5))
			continue
		node.scale = Vector3.ONE
		for p in pulses:
			cloud.ticks += 1
			if cloud.ticks >= _poison_interval_ticks:
				cloud.ticks = 0
				swarm.hurt_in_zone(cloud.id, _poison_spec)
		var left: float = _poison_seconds - live
		var fading := clampf(left / CLOUD_FADE_SECONDS, 0.0, 1.0)
		cloud.fade = fading
		cloud.material.set_shader_parameter(&"fade", fading)
		(cloud.node.get_child(1).material_override as ShaderMaterial).set_shader_parameter(&"fade", fading)
		if left <= 0.0:
			swarm.remove_zone(cloud.id)
			node.queue_free()
			_clouds.remove_at(i)
	_update_fog()


## The roach shader dims roaches inside the clouds, and needs to know where they are. Sent only while there's news.
func _update_fog() -> void:
	if _clouds.is_empty() and not _fog_sent:
		return
	var fog: Array[Vector4] = []
	for cloud in _clouds:
		fog.append(Vector4(cloud.center.x, cloud.center.y, _poison_radius * cloud.node.scale.x, cloud.fade))
	_fog_sent = not fog.is_empty()
	swarm.set_fog(fog.slice(0, swarm.FOG_CLOUDS))


func _set_gas(cloud: Dictionary) -> void:
	for material: ShaderMaterial in [cloud.material, cloud.node.get_child(1).material_override]:
		material.set_shader_parameter(&"flow", cloud.flow)
		material.set_shader_parameter(&"lift", cloud.lift)


## Only what was struck takes damage, so things resting on it survive to fall.
func _damage_props(surface: Transform3D, damage: float, effect_delay: float) -> void:
	for prop in stage.props():
		if not prop.is_touching(surface.origin) or prop.take_damage(damage) <= 0.0:
			continue
		var is_broken: bool = prop.health <= 0.0
		_prop_sound.pitch_scale = randf_range(0.85, 1.1) * (1.0 if is_broken else 2.0)
		_prop_sound.volume_db = 0.0 if is_broken else -8.0
		_prop_sound.play()
		effects.play(_tinted(Data.PROP_HURT, prop.color()), CENTER, Vector2.ZERO, effect_delay, 1.0, 1.0, surface)
		if is_broken:
			_break(prop, surface.origin)


func _break(prop: RigidBody3D, from: Vector3) -> void:
	for copy: MeshInstance3D in get_tree().get_nodes_in_group(&"stuck"):
		if prop.is_touching(copy.get_meta(&"at")):
			stage.add_debris(copy.mesh, copy.global_transform, Vector3.UP * 2.0)
			copy.queue_free()
	var layers := _tinted(Data.PROP_BREAK, prop.color())
	var height := Transform3D(Basis.IDENTITY, Vector3.UP * prop.global_position.y)
	effects.play(layers, stage.break_prop(prop, from), Vector2(from.x, from.z), 0.0, 1.0, 1.0, height)
	swarm.set_blocked(stage.blocked_areas())


func _tinted(layers: Array[Dictionary], color: Color) -> Array[Dictionary]:
	var tinted: Array[Dictionary] = []
	for layer in layers:
		tinted.append(layer.merged({"color": color}))
	return tinted


func _floor_reach(radius: float, height: float) -> float:
	return sqrt(maxf(radius * radius - height * height, 0.0))


func _update_hud() -> void:
	clock.text = "%d" % ceili(maxf(time_left, 0.0))
	earnings.text = "Silver: %d" % floori(silver)
	gauge.value = minf(float(kills) / _rules.target, 1.0) * 100.0
	var bonus: String = ""
	if _tier >= 0:
		bonus = "  |  %s +%d%% silver" % [Data.THRESHOLDS[_tier].name, roundi(Data.THRESHOLDS[_tier].bonus * _bonus_scale * 100.0)]
	_spray_label.text = "[1] Bug Spray: %d" % _spray_charges
	gauge_label.text = "Roaches: %d / %d%s" % [kills, _rules.target, bonus]


func _announce(text: String) -> void:
	announcement.text = "%s!" % text
	announcement.modulate.a = 1.0
	create_tween().tween_property(announcement, ^"modulate:a", 0.0, ANNOUNCE_SECONDS).set_delay(0.4)


func _add_gauge_ticks() -> void:
	for threshold in Data.THRESHOLDS:
		if threshold.at >= 1.0:
			continue
		var tick := ColorRect.new()
		tick.color = Color(1.0, 0.9, 0.3)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tick.anchor_left = threshold.at
		tick.anchor_right = threshold.at
		tick.anchor_bottom = 1.0
		tick.offset_right = 2.0
		gauge.add_child(tick)


## Index of the weapon's death sound for a number of kills in one attack.
func _death_level(killed: int) -> int:
	var level := 0
	for i in WEAPON.death_sounds.size():
		if killed >= WEAPON.death_sounds[i].kills:
			level = i
	return level


## Placeholder sound: a burst of noise with short cracks scattered over it. Higher brightness is crisper,
## and higher decay fades faster. Every sound has the same peak, so more cracks don't make it louder.
func _make_noise(sound: Dictionary) -> AudioStreamWAV:
	var samples := int(sound.seconds * MIX_RATE)
	var wave := PackedFloat32Array()
	wave.resize(samples)
	var previous := 0.0
	for i in samples:
		previous = lerpf(previous, randf_range(-1.0, 1.0), sound.brightness)
		wave[i] = previous * pow(1.0 - float(i) / samples, sound.decay)
	var crack_samples := int(CRACK_SECONDS * MIX_RATE)
	for crack: int in sound.cracks:
		var at := randi_range(0, samples * 3 / 4 - crack_samples)
		var strength := randf_range(0.2, 0.55) * (1.0 - float(at) / samples)
		for i in crack_samples:
			wave[at + i] += randf_range(-strength, strength) * (1.0 - float(i) / crack_samples)
	var peak := 0.001
	for value in wave:
		peak = maxf(peak, absf(value))
	var data := PackedByteArray()
	data.resize(samples)
	for i in samples:
		data[i] = int(wave[i] / peak * SOUND_PEAK) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_8_BITS
	stream.mix_rate = MIX_RATE
	stream.data = data
	return stream


## Placeholder bell: a few sine waves that fade out, the higher ones faster.
func _make_ding(sound: Dictionary) -> AudioStreamWAV:
	var samples := int(sound.seconds * MIX_RATE)
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in samples:
		var time := float(i) / MIX_RATE
		var wave := 0.0
		for partial: Vector3 in [Vector3(1.0, 0.6, 7.0), Vector3(2.76, 0.25, 14.0), Vector3(5.4, 0.15, 25.0)]:
			wave += sin(TAU * sound.pitch * partial.x * time) * partial.y * exp(-partial.z * time)
		data.encode_s16(i * 2, int(wave * (1.0 - float(i) / samples) * 30000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.data = data
	return stream
