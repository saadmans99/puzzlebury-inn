extends RefCounted
## Synthesized audio (tools/gen_audio.gd): every sound exists, is short, isn't clipped or silent;
## the music loops without a click or a long silence. Nobody listens in CI, so measure.

const SFX := ["tap", "pick", "drop", "happy", "sad", "star", "hint", "wrong", "dial", "letter", "unlock", "win", "whoosh"]


## 16-bit mono PCM samples from a WAV file (skips the 44-byte header).
func _samples(path: String) -> PackedFloat32Array:
	var bytes := FileAccess.get_file_as_bytes(path)
	var out := PackedFloat32Array()
	out.resize((bytes.size() - 44) / 2)
	for i in out.size():
		out[i] = bytes.decode_s16(44 + i * 2) / 32768.0
	return out


func test_sound_effects(t) -> void:
	for n in SFX:
		var path := "res://audio/%s.wav" % n
		t.check(ResourceLoader.exists(path), "%s imported" % n)
		var s := _samples(path)
		var peak := 0.0
		for v in s:
			peak = maxf(peak, absf(v))
		t.check(s.size() > 200 and s.size() < 22050 * 2, "%s is short (%d samples)" % [n, s.size()])
		t.check(peak > 0.1 and peak <= 0.95, "%s level ok (peak %.2f)" % [n, peak])
		t.check(absf(s[s.size() - 1]) < 0.02, "%s ends quietly (no click)" % n)


func test_music_loop(t) -> void:
	var m: AudioStreamWAV = load("res://audio/music.wav")
	t.check(m.loop_mode == AudioStreamWAV.LOOP_FORWARD, "music import loops")
	var s := _samples("res://audio/music.wav")
	t.check(s.size() > 22050 * 30, "music is a 30+ s loop")
	var peak := 0.0
	var quiet_run := 0
	var longest := 0
	for v in s:
		peak = maxf(peak, absf(v))
		quiet_run = quiet_run + 1 if absf(v) < 0.002 else 0
		longest = maxi(longest, quiet_run)
	t.check(peak > 0.15 and peak <= 0.95, "music level ok (peak %.2f)" % peak)
	t.check(longest < 22050, "no silence longer than 1 s (%d samples)" % longest)
	t.check(absf(s[s.size() - 1] - s[0]) < 0.05, "loop seam is smooth (%.3f)" % absf(s[s.size() - 1] - s[0]))
