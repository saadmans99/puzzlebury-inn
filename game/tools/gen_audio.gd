extends SceneTree
## Synthesizes every sound effect and the music loop into res://audio/*.wav (no samples, no
## licensing). Soft, cozy timbres: sine "bloops", music-box bells, felt clicks.
## Run: godot --headless --path game -s res://tools/gen_audio.gd

const RATE := 22050
const OUT := "res://audio/"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var sfx := {
		"tap": _tap(),
		"pick": _sweep(420.0, 720.0, 0.075, 0.55),
		"drop": _drop(),
		"happy": _chirp([1318.5, 1568.0], 0.07, 0.45),
		"sad": _sad(),
		"star": _bell(1568.0, 0.45, 0.5),
		"hint": _arp([1046.5, 1568.0, 2093.0], 0.09, 0.6, 0.35),
		"wrong": _wrong(),
		"dial": _click(2600.0, 0.022, 0.5),
		"letter": _click(1500.0, 0.04, 0.55),
		"unlock": _unlock(),
		"win": _arp([523.25, 659.25, 783.99, 1046.5, 1318.5], 0.11, 1.1, 0.5),
		"whoosh": _whoosh(),
	}
	for name in sfx:
		_save(name, sfx[name], false)
	_save("music", _music(), true)
	print("audio written to ", ProjectSettings.globalize_path(OUT))
	quit(0)


# --- Building blocks ------------------------------------------------------------------

func _buf(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b


## Attack/decay envelope (seconds).
static func _env(t: float, attack: float, decay: float) -> float:
	if t < attack:
		return t / attack
	return exp(-(t - attack) / decay)


## A bell / music-box note added into b at time `at`.
func _add_bell(b: PackedFloat32Array, at: float, freq: float, length: float, vol: float) -> void:
	var start := int(at * RATE)
	var n := int(length * RATE)
	for i in n:
		if start + i >= b.size():
			break
		var t := float(i) / RATE
		var e := _env(t, 0.004, length * 0.28)
		var s := sin(TAU * freq * t) + 0.35 * sin(TAU * freq * 2.0 * t) * exp(-t * 9.0) + 0.12 * sin(TAU * freq * 3.01 * t) * exp(-t * 14.0)
		b[start + i] += s * e * vol


func _tap() -> PackedFloat32Array:
	var b := _buf(0.06)
	for i in b.size():
		var t := float(i) / RATE
		var f := lerpf(900.0, 520.0, t / 0.06)
		b[i] = sin(TAU * f * t) * _env(t, 0.002, 0.014) * 0.5
	return b


func _sweep(f0: float, f1: float, length: float, vol: float) -> PackedFloat32Array:
	var b := _buf(length)
	var phase := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var f := lerpf(f0, f1, pow(t / length, 0.6))
		phase += TAU * f / RATE
		b[i] = sin(phase) * _env(t, 0.006, length * 0.4) * vol
	return b


func _drop() -> PackedFloat32Array:
	var b := _sweep(560.0, 260.0, 0.11, 0.6)
	# A soft wooden knock on landing.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in int(0.03 * RATE):
		var t := float(i) / RATE
		b[i] += (sin(TAU * 180.0 * t) * 0.6 + rng.randf_range(-0.15, 0.15)) * _env(t, 0.001, 0.01)
	return b


func _chirp(freqs: Array, step: float, vol: float) -> PackedFloat32Array:
	var b := _buf(step * freqs.size() + 0.18)
	for k in freqs.size():
		_add_bell(b, k * step, freqs[k], 0.2, vol)
	return b


func _sad() -> PackedFloat32Array:
	var b := _buf(0.26)
	var phase := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var f := lerpf(330.0, 220.0, t / 0.26) * (1.0 + 0.02 * sin(TAU * 11.0 * t))
		phase += TAU * f / RATE
		b[i] = (sin(phase) + 0.2 * sin(phase * 2.0)) * _env(t, 0.01, 0.09) * 0.45
	return b


func _bell(freq: float, length: float, vol: float) -> PackedFloat32Array:
	var b := _buf(length)
	_add_bell(b, 0.0, freq, length, vol)
	_add_bell(b, 0.0, freq * 1.5, length * 0.7, vol * 0.25)
	return b


func _arp(freqs: Array, step: float, length: float, vol: float) -> PackedFloat32Array:
	var b := _buf(length + step * freqs.size())
	for k in freqs.size():
		_add_bell(b, k * step, freqs[k], length if k == freqs.size() - 1 else length * 0.6, vol)
	return b


func _wrong() -> PackedFloat32Array:
	var b := _buf(0.2)   # two soft pulses
	for i in b.size():
		var t := float(i) / RATE
		var f := 190.0 if t < 0.1 else 160.0
		var s := sin(TAU * f * t)
		s = clampf(s * 2.0, -1.0, 1.0) * 0.7 + 0.3 * sin(TAU * f * 2.0 * t)   # soft square
		b[i] = s * _env(fmod(t, 0.1), 0.004, 0.045) * 0.3
	return b


func _click(freq: float, length: float, vol: float) -> PackedFloat32Array:
	var b := _buf(length)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(freq)
	for i in b.size():
		var t := float(i) / RATE
		b[i] = (sin(TAU * freq * t) * 0.7 + rng.randf_range(-0.3, 0.3)) * _env(t, 0.0008, length * 0.25) * vol
	return b


func _unlock() -> PackedFloat32Array:
	var b := _buf(0.9)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in int(0.06 * RATE):   # the shackle clunk
		var t := float(i) / RATE
		b[i] += (sin(TAU * 140.0 * t) * 0.7 + rng.randf_range(-0.25, 0.25)) * _env(t, 0.001, 0.02) * 0.8
	for i in int(0.04 * RATE):
		var t := float(i) / RATE
		b[int(0.07 * RATE) + i] += sin(TAU * 2200.0 * t) * _env(t, 0.0005, 0.006) * 0.5
	_add_bell(b, 0.12, 1046.5, 0.7, 0.4)
	_add_bell(b, 0.2, 1568.0, 0.65, 0.3)
	return b


func _whoosh() -> PackedFloat32Array:
	var b := _buf(0.25)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var lp := 0.0
	for i in b.size():
		var t := float(i) / RATE
		var k := lerpf(0.05, 0.35, sin(PI * t / 0.25))   # filter opens and closes
		lp += (rng.randf_range(-1.0, 1.0) - lp) * k
		b[i] = lp * sin(PI * t / 0.25) * 0.35
	return b


# --- Music: a gentle music-box loop ------------------------------------------------------

## 16 bars at 84 bpm in C major; the melody is chosen once from chord tones with a fixed seed,
## over a soft pad. Loops seamlessly (the reverb tail is folded back to the start).
func _music() -> PackedFloat32Array:
	var bpm := 84.0
	var beat := 60.0 / bpm
	var chords := [
		[60, 64, 67], [57, 60, 64], [53, 57, 60], [55, 59, 62],
		[60, 64, 67], [57, 60, 64], [53, 57, 60], [55, 59, 62],
		[53, 57, 60], [55, 59, 62], [52, 55, 59], [57, 60, 64],
		[53, 57, 60], [55, 59, 62], [60, 64, 67], [60, 64, 67],
	]
	var length := chords.size() * 4 * beat
	var b := _buf(length)
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	# Pad: each chord fades in and out over its bar.
	for bar in chords.size():
		var t0 := bar * 4 * beat
		for note in chords[bar]:
			var f := _midi(note - 12)
			var n := int(4 * beat * RATE)
			for i in n:
				var t := float(i) / RATE
				var e := sin(PI * t / (4 * beat))
				var tri := 2.0 * absf(2.0 * fmod(f * t, 1.0) - 1.0) - 1.0
				b[int(t0 * RATE) + i] += tri * e * 0.035
	# Melody: mostly quarter notes from the chord (one octave up), some eighths and rests.
	var last := 72
	for bar in chords.size():
		var tones: Array = chords[bar].map(func(n): return n + 12) + chords[bar].map(func(n): return n + 24)
		var t := bar * 4 * beat
		var end := t + 4 * beat
		while t < end - 0.01:
			var dur := beat if rng.randf() < 0.7 else beat * 0.5
			if bar % 4 == 3 and t > end - beat * 1.5:
				dur = end - t   # breathe at the end of each phrase
			if rng.randf() < 0.82:
				# Prefer small steps from the last note.
				var best: int = tones[0]
				var best_d := 1000.0
				for c in tones:
					var d: float = absf(c - last) + rng.randf_range(0.0, 6.0)
					if d < best_d:
						best_d = d
						best = c
				last = best
				_add_bell(b, t, _midi(best), minf(beat * 2.2, 1.6), 0.16)
			t += dur
	# A little room: two feedback delays, tail wrapped around so the loop is seamless.
	var wet := b.duplicate()
	for d in [[0.137, 0.35], [0.211, 0.3]]:
		var off := int(d[0] * RATE)
		for i in range(off, wet.size() * 2):
			wet[i % wet.size()] += wet[(i - off) % wet.size()] * d[1] * (1.0 if i < wet.size() + off * 6 else 0.0)
	for i in b.size():
		b[i] = b[i] * 0.8 + wet[i] * 0.25
	return b


static func _midi(n: float) -> float:
	return 440.0 * pow(2.0, (n - 69.0) / 12.0)


# --- Output -----------------------------------------------------------------------------------

func _save(name: String, b: PackedFloat32Array, loop: bool) -> void:
	if not loop:   # 6 ms fade-out: a sound never ends on a click
		var fade := mini(int(0.006 * RATE), b.size())
		for i in fade:
			b[b.size() - fade + i] *= 1.0 - float(i + 1) / fade
	var peak := 0.0
	for v in b:
		peak = maxf(peak, absf(v))
	var gain := 0.9 / peak if peak > 0.9 else 1.0
	var data := PackedByteArray()
	data.resize(b.size() * 2)
	for i in b.size():
		data.encode_s16(i * 2, int(clampf(b[i] * gain, -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = b.size()
	s.save_to_wav(ProjectSettings.globalize_path(OUT + name + ".wav"))
	print("%-7s %5.2f s" % [name, b.size() / float(RATE)])
