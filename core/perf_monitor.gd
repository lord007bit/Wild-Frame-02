class_name PerfMonitor
extends Node
## Lightweight frame-time, draw-call, node-count, and memory sampler (`core/`,
## PLAN.md §13 Stage 2 & §17). Zero allocations in steady state.

var last_fps: float = 60.0
var last_frame_time_ms: float = 0.0
var peak_frame_time_ms: float = 0.0
var last_draw_calls: int = 0
var last_node_count: int = 0
var last_static_mem_mb: float = 0.0
var _sample_accum_s: float = 0.0


func _process(delta: float) -> void:
	_sample_accum_s += delta
	if _sample_accum_s < 0.25:
		return
	_sample_accum_s = 0.0
	sample_now()


func sample_now() -> Dictionary:
	last_fps = float(Performance.get_monitor(Performance.TIME_FPS))
	last_frame_time_ms = float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1000.0
	if last_frame_time_ms > peak_frame_time_ms:
		peak_frame_time_ms = last_frame_time_ms
	last_draw_calls = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	last_node_count = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	last_static_mem_mb = float(Performance.get_monitor(Performance.MEMORY_STATIC)) / (1024.0 * 1024.0)
	return {
		"fps": last_fps,
		"frame_ms": last_frame_time_ms,
		"peak_frame_ms": peak_frame_time_ms,
		"draw_calls": last_draw_calls,
		"nodes": last_node_count,
		"static_mem_mb": last_static_mem_mb,
	}
