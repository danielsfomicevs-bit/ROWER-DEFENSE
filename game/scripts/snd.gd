extends Node
## Sound pool plus three sample-locked music stems that crossfade with the state of the trip.
var pool: Array[AudioStreamPlayer] = []; var lib := {}; var last := {}; var idx := 0
var music: AudioStreamPlayer; var sync := AudioStreamSynchronized.new(); var tgt := [0.0, -60.0, -60.0, -14.0]; var cur := [-60.0, -60.0, -60.0, -60.0]; var place := ""; var low := AudioEffectLowPassFilter.new(); var phase := AudioEffectPhaser.new(); var wet := 0.0; var beat := 0.0
const BPM := 150.0
const STEMS := ["m_drone", "m_drums", "m_peak", "m_box"]
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	for b in ["Music", "Sfx"]: AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count - 1, b); AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	low.cutoff_hz = 20000; AudioServer.add_bus_effect(1, low); phase.rate_hz = 0.25; phase.feedback = 0.5; phase.depth = 0.8; AudioServer.add_bus_effect(1, phase); AudioServer.set_bus_effect_enabled(1, 1, false)
	for i in 18: var p := AudioStreamPlayer.new(); p.bus = "Sfx"; add_child(p); pool.append(p)
	sync.stream_count = 4
	for i in 4: var s: AudioStreamOggVorbis = load("res://assets/audio/%s.ogg" % STEMS[i]); s.loop = true; sync.set_sync_stream(i, s); sync.set_sync_stream_volume(i, -60)
	music = AudioStreamPlayer.new(); music.stream = sync; music.bus = "Music"; add_child(music); music.play(); volumes()
func volumes() -> void:
	AudioServer.set_bus_volume_db(1, linear_to_db(maxf(0.0001, Save.d.set.music * 0.7))); AudioServer.set_bus_volume_db(2, linear_to_db(maxf(0.0001, Save.d.set.sfx * 0.8)))
## 0 menu/plan, 1 wave, 2 boss or full peak
func mood(m: int) -> void: tgt = [[-2.0, -60.0, -60.0, -9.0 if place == "nursery" else -16.0], [-7.0, -3.0, -60.0, -10.0 if place == "nursery" else -60.0], [-8.0, -2.0, -5.0, -12.0 if place == "nursery" else -60.0]][m]
## the same tekno, heard from inside each area: underwater in the choir, out of phase on the dead channel, a music box in the nursery
func area(a: String) -> void: place = a; AudioServer.set_bus_effect_enabled(1, 1, a == "channel"); mood(0)
func _process(dt: float) -> void:
	var cut := 20000.0 if place != "choir" else 5200.0; low.cutoff_hz = lerpf(low.cutoff_hz, lerpf(cut, 520.0, wet), minf(1, dt * 3))
	for i in 4: if absf(cur[i] - tgt[i]) > 0.05: cur[i] = move_toward(cur[i], tgt[i], dt * (90.0 if tgt[i] > cur[i] else 34.0)); sync.set_sync_stream_volume(i, cur[i])
	var ps := music.get_playback_position() * BPM / 60.0; beat = pow(1.0 - fposmod(ps, 1.0), 3.0) * (1.0 if cur[1] > -30 else 0.25)
	RenderingServer.global_shader_parameter_set("beat", beat * float(Save.d.set.trip))
func play(id: String, pitch := 1.0, db := 0.0, gap := 0.045) -> void:
	var n := Time.get_ticks_msec() * 0.001
	if n - last.get(id, -9.0) < gap: return
	last[id] = n
	if not lib.has(id): lib[id] = load("res://assets/audio/%s.wav" % id)
	var p := pool[idx]; idx = (idx + 1) % pool.size(); p.stream = lib[id]; p.pitch_scale = clampf(pitch, 0.2, 4.0); p.volume_db = db; p.play()
