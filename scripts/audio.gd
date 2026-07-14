extends Node
## Data-driven audio. Sound is the narrator — and it's REAL recorded sound now,
## not synthesis. (CC0 assets, see assets/CREDITS.md.)
##
## The weather never changes in the opening — it rains the whole time. What
## changes is meaning, driven entirely by the `sheltered` flag:
##   exposed  — bright rain in the open + a low weather rumble through the gap.
##   sheltered — the rain muffles (as if a roof went on), the rumble drops, and a
##               sparse ambient piano fades in. Music becoming possible again is
##               itself a story beat.
##
## Files are loaded directly (load_from_file / byte data) so they work whether or
## not Godot has generated .import sidecars — robust from the command line too.

const RAIN_MAIN := "res://assets/audio/rain_main.ogg"
const RAIN_BED := "res://assets/audio/rain_bed.ogg"
const MUSIC := "res://assets/audio/music_contemplation.mp3"
const BARK := "res://assets/audio/dog_bark.wav"
const STEPS := ["res://assets/audio/step1.ogg", "res://assets/audio/step2.ogg",
	"res://assets/audio/step3.ogg", "res://assets/audio/step4.ogg"]

var _rain: AudioStreamPlayer      # the rain you stand in
var _rumble: AudioStreamPlayer    # low weather roar through the broken roof
var _music: AudioStreamPlayer     # ambient piano — soft from the start, swells sheltered
var _lp_rain: AudioEffectLowPassFilter

## Music floor: the level of the sad song when NOT sheltered. Starts audible-soft
## for the opening ("you hear a soft sad song"); the shelter beat swells it.
var music_floor := -22.0

var _bark_pool: Array[AudioStreamPlayer] = []
var _bark_i := 0

# footsteps — soft steps on wet ground while the man walks
var _step_pool: Array[AudioStreamPlayer] = []
var _step_i := 0
var _walking := false
var _walk_speed := 0.0
var _step_t := 0.0
# Footsteps are paced by his actual walking speed (metres per step) so they never
# drift from his stride; heavy/low when slow, quicker/brighter when he moves fast.
const STRIDE_DIST := 0.92        # metres of ground per footfall
const STEP_PITCH_HEAVY := 0.66   # low = big, weighted, tired (slow walk)
const STEP_PITCH_LIGHT := 0.92

func _ready() -> void:
	randomize()
	_setup_buses()

	_rain = _play(_ogg(RAIN_MAIN), "Rain", -6.0)
	# the "wind" is the same real rain, driven low — a weather rumble, not synth hiss
	_rumble = _play(_ogg(RAIN_BED), "Rumble", -8.0)
	_music = _play(_mp3(MUSIC), "Music", -80.0)

	_setup_barks()
	_setup_steps()
	Blackboard.changed.connect(_on_changed)
	_apply(Blackboard.get_flag("sheltered"), true)

func _process(dt: float) -> void:
	if not _walking:
		return
	_step_t -= dt
	if _step_t <= 0.0:
		var spd := maxf(_walk_speed, 0.3)
		_step_t = clampf(STRIDE_DIST / spd, 0.30, 1.10) * randf_range(0.95, 1.06)
		# faster pace → lighter, brighter step; slow trudge → low and heavy
		var pitch := remap(clampf(spd, 1.5, 3.0), 1.5, 3.0, STEP_PITCH_HEAVY, STEP_PITCH_LIGHT)
		var p := _step_pool[_step_i]
		_step_i = (_step_i + 1) % _step_pool.size()
		p.pitch_scale = pitch * randf_range(0.97, 1.03)
		p.play()

## Called by the man each frame: start/stop the footstep cadence + current pace.
func set_walking(on: bool, speed := 0.0) -> void:
	_walk_speed = speed
	if on and not _walking:
		_step_t = 0.0   # step immediately when he starts moving
	_walking = on

# ---------------------------------------------------------------- buses

func _setup_buses() -> void:
	var rain := _add_bus("Rain")
	_lp_rain = AudioEffectLowPassFilter.new()
	_lp_rain.cutoff_hz = 9000.0
	AudioServer.add_bus_effect(rain, _lp_rain)

	var rumble := _add_bus("Rumble")
	var lp := AudioEffectLowPassFilter.new()
	lp.cutoff_hz = 300.0            # deep, felt more than heard
	AudioServer.add_bus_effect(rumble, lp)

	var music := _add_bus("Music")
	var rev := AudioEffectReverb.new()
	rev.room_size = 0.6
	rev.wet = 0.22
	AudioServer.add_bus_effect(music, rev)

func _add_bus(nm: String) -> int:
	var idx := AudioServer.bus_count
	AudioServer.add_bus(idx)
	AudioServer.set_bus_name(idx, nm)
	AudioServer.set_bus_send(idx, "Master")
	return idx

# ---------------------------------------------------------------- crossfade

func _on_changed(key: String, value: Variant, _old: Variant) -> void:
	if key == "sheltered":
		_apply(value, false)

func _apply(sheltered: bool, instant: bool) -> void:
	var t := 0.0 if instant else 2.0
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
	# Rain muffles under the roof.
	tw.tween_property(_lp_rain, "cutoff_hz", 1200.0 if sheltered else 9000.0, t)
	tw.tween_property(_rain, "volume_db", -9.0 if sheltered else -6.0, t)
	# The weather rumble through the gap falls away once you're covered.
	tw.tween_property(_rumble, "volume_db", -26.0 if sheltered else -8.0, t)
	# The room finds a little music — it was always there, soft; sheltering swells it.
	tw.tween_property(_music, "volume_db", -9.0 if sheltered else music_floor, t)

## Re-run the crossfade toward the current floor (e.g. after changing music_floor).
func refresh() -> void:
	_apply(Blackboard.get_flag("sheltered"), false)

# ---------------------------------------------------------------- barks
# The dog's bark stays a short synthesized "ruff" — a tiny, transient SFX. (A
# real CC0 bark can drop in here later without touching anything else.)

func _setup_barks() -> void:
	var bark := _wav(BARK)
	for i in 3:
		var p := AudioStreamPlayer.new()
		p.stream = bark
		add_child(p)
		_bark_pool.append(p)

## Play a bark at `gain_db` — the dog passes a distance-based gain so barking
## fades as it flees into the rain.
func play_bark(gain_db := -8.0) -> void:
	var p := _bark_pool[_bark_i]
	_bark_i = (_bark_i + 1) % _bark_pool.size()
	p.volume_db = gain_db
	p.pitch_scale = randf_range(0.9, 1.12)
	p.play()

## A sharp, startled yelp — when the man shoos the dog off the porch.
func play_yelp() -> void:
	var p := _bark_pool[_bark_i]
	_bark_i = (_bark_i + 1) % _bark_pool.size()
	p.volume_db = -3.0
	p.pitch_scale = randf_range(1.32, 1.5)
	p.play()

func _setup_steps() -> void:
	for path in STEPS:
		var p := AudioStreamPlayer.new()
		p.stream = _ogg(path, false)
		p.volume_db = -12.0
		add_child(p)
		_step_pool.append(p)

# ---------------------------------------------------------------- loading

func _play(stream: AudioStream, bus: String, db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.bus = bus
	p.volume_db = db
	add_child(p)
	if stream != null:
		p.play()
	return p

func _ogg(path: String, loop := true) -> AudioStream:
	var s := AudioStreamOggVorbis.load_from_file(path)
	if s != null:
		s.loop = loop
	return s

func _wav(path: String) -> AudioStream:
	return AudioStreamWAV.load_from_file(path)

func _mp3(path: String) -> AudioStream:
	if not FileAccess.file_exists(path):
		return null
	var s := AudioStreamMP3.new()
	s.data = FileAccess.get_file_as_bytes(path)
	s.loop = true
	return s
