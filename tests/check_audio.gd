extends SceneTree
## Confirms the real audio assets load and decode (length > 0). Run:
##   Godot --headless --script res://tests/check_audio.gd

func _initialize() -> void:
	var ok := true
	for path in [
		"res://assets/audio/rain_main.ogg",
		"res://assets/audio/rain_bed.ogg",
	]:
		var s := AudioStreamOggVorbis.load_from_file(path)
		if s == null or s.get_length() <= 0.0:
			printerr("  FAIL ogg: ", path)
			ok = false
		else:
			print("  ok  ogg %5.1fs  %s" % [s.get_length(), path])

	var mp3 := AudioStreamMP3.new()
	mp3.data = FileAccess.get_file_as_bytes("res://assets/audio/music_contemplation.mp3")
	if mp3.get_length() <= 0.0:
		printerr("  FAIL mp3 music")
		ok = false
	else:
		print("  ok  mp3 %5.1fs  music_contemplation.mp3" % mp3.get_length())

	print("AUDIO OK" if ok else "AUDIO FAIL")
	quit(0 if ok else 1)
