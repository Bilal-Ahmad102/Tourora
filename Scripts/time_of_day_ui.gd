extends CanvasLayer

const TimeDial = preload("res://Scripts/ui/time_dial.gd")
const WeatherWheel = preload("res://Scripts/ui/weather_wheel.gd")

@export var sky: Sky3D
@export var weather: WeatherManager

var wheel := WeatherWheel.new()


func _ready() -> void:
	var dial := TimeDial.new()
	dial.sky = sky
	add_child(dial)
	wheel.current = "live" if weather.live else weather.current
	wheel.picked.connect(weather.set_weather)
	add_child(wheel)


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("weather_wheel"):
		wheel.open()
		get_viewport().set_input_as_handled()
	elif event.is_action_released("weather_wheel"):
		wheel.close(true)
		get_viewport().set_input_as_handled()
