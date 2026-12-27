extends "res://tests/invasion_waves_test.gd"

func _run() -> void:
	root.size = Vector2i(1280, 800)
	await _training_attack_restore()
	print("%s: Training wave scales (%d checks, %d failures)." % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(0 if failures == 0 else 1)


func _capture_training(label: Label) -> void:
	var previous := root.content_scale_factor
	for factor: float in preload("res://scripts/system/settings_manager.gd").UI_SCALES:
		root.content_scale_factor = factor
		await _capture("training-break-%d" % roundi(factor * 100))
		var counts := label.get_node("../TaskCounts") as Label
		if counts.max_lines_visible == 1:
			_check(counts.text.contains("Zapas") and counts.get_line_count() == 1 and counts.tooltip_text.contains("Magazyn:"),
				"compact task totals fit with complete inventory on hover")
			var ordinary := counts.text
			var large := VoxelWorldManager.compact_task_counts(1234, 5678, 9999)
			counts.text = large
			await _capture("counts-large-%d" % roundi(factor * 100))
			var width := counts.get_theme_font("font").get_string_size(large, HORIZONTAL_ALIGNMENT_LEFT, -1, counts.get_theme_font_size("font")).x
			_check(counts.text == large and width <= counts.size.x and counts.get_line_count() == 1
				and large.contains("1234") and large.contains("5678") and large.contains("9999"),
				"four-digit counts fit without rounding or clipping")
			counts.text = ordinary
		else:
			_check(counts.text.contains("Magazyn:"), "wide panel restores full task totals")
		_check(label.text.contains("Fala 2/3 za 01:30 · liczba wrogów: 2") and label.is_visible_in_tree() and root.get_visible_rect().encloses(label.get_global_rect()),
			"Training forecast fits viewport at scale %s" % factor)
		_check(label.get_visible_line_count() >= label.get_line_count(),
			"Training forecast shows every line at scale %s" % factor)
	var world := current_scene.get_node("VoxelWorldManager") as VoxelWorldManager
	world.advance_session_waves(90.0)
	world.advance_session_waves(0.01)
	world._show_threat_status()
	for factor: float in [1.25, 1.5]:
		root.content_scale_factor = factor
		await _capture("training-spawn-%d" % roundi(factor * 100))
		_check(label.text.begins_with("Fala 2/3 · 1/2 · następny za ") and label.text.ends_with(" s")
			and label.get_line_count() == 1, "compact spawning progress and countdown fit together")
		_check(str(label.get_meta("status_details", "")).contains("Wprowadzeni wrogowie: 1/2"),
			"compact spawning retains full status details")
		_check(label.tooltip_text.contains("Wprowadzeni wrogowie: 1/2"), "tooltip updates as the wave starts")
	root.content_scale_factor = 1.0
	await _capture("training-expanded-100")
	_check(label.max_lines_visible == -1 and label.text.contains("Kryształ:") and label.text.contains("Wprowadzeni wrogowie: 1/2")
		and not label.has_meta("status_details") and label.tooltip_text.is_empty()
		and label.get_visible_line_count() >= label.get_line_count(), "full wave details return without a stale tooltip")
	_check((label.get_node("../TaskCounts") as Label).text.contains("Magazyn:"), "inventory returns after compact layout")
	root.content_scale_factor = previous
