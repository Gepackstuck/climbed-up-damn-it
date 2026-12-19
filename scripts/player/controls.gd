extends RefCounted

const JUMP = 1
const LEFT = 2
const RIGHT = 4
const PULL = 8
const PUSH = 16
const TUCK = 32
const USE = 64
const THROW = 128
const RESET = 256
const WALK = 512
const RELEASE = 1024
const FOOT_L = 2048
const FOOT_R = 4096
const LOW = 8192
const CRAWL = 16384
const ACTIONS = {
	"up": [KEY_W, JOY_AXIS_LEFT_Y, -1],
	"down": [KEY_S, JOY_AXIS_LEFT_Y, 1],
	"left": [KEY_A, JOY_AXIS_LEFT_X, -1],
	"right": [KEY_D, JOY_AXIS_LEFT_X, 1],
	"look_l": [KEY_LEFT, JOY_AXIS_RIGHT_X, -1],
	"look_r": [KEY_RIGHT, JOY_AXIS_RIGHT_X, 1],
	"look_u": [KEY_UP, JOY_AXIS_RIGHT_Y, -1],
	"look_d": [KEY_DOWN, JOY_AXIS_RIGHT_Y, 1],
	"jump": [KEY_SPACE, JOY_BUTTON_A],
	"lh": [MOUSE_BUTTON_LEFT, JOY_AXIS_TRIGGER_LEFT, 1],
	"rh": [MOUSE_BUTTON_RIGHT, JOY_AXIS_TRIGGER_RIGHT, 1],
	"pull": [KEY_SHIFT, JOY_BUTTON_B],
	"push": [KEY_CTRL, JOY_BUTTON_LEFT_SHOULDER],
	"tuck": [KEY_C, JOY_BUTTON_RIGHT_SHOULDER],
	"use": [KEY_F, JOY_BUTTON_X],
	"throw": [KEY_G, JOY_BUTTON_DPAD_UP],
	"reset": [KEY_R, JOY_BUTTON_BACK],
	"walk": [KEY_ALT, JOY_BUTTON_LEFT_STICK],
	"release": [KEY_Z, JOY_BUTTON_Y],
	"menu": [KEY_ESCAPE, JOY_BUTTON_START],
	"foot_l": [KEY_Q, JOY_BUTTON_DPAD_LEFT],
	"foot_r": [KEY_E, JOY_BUTTON_DPAD_RIGHT],
	"low": [KEY_X, JOY_BUTTON_RIGHT_STICK],
	"crawl": [KEY_B, JOY_BUTTON_DPAD_DOWN]
}
const BUTTONS = [
	"jump", "lh", "rh", "pull", "push", "tuck", "use", "throw", "reset", "walk", "release", "foot_l", "foot_r", "low", "crawl"
]


static func setup(config: ConfigFile):
	for key in ACTIONS:
		var spec = ACTIONS[key]
		if not InputMap.has_action(key):
			InputMap.add_action(key, 0.21)
		InputMap.action_erase_events(key)
		var k
		if key in ["lh", "rh"]:
			k = InputEventMouseButton.new()
			k.button_index = spec[0]
		else:
			k = InputEventKey.new()
			k.physical_keycode = spec[0]
		InputMap.action_add_event(key, config.get_value("keys", key, k))
		var pad
		if spec.size() == 3:
			pad = InputEventJoypadMotion.new()
			pad.axis = spec[1]
			pad.axis_value = spec[2]
		else:
			pad = InputEventJoypadButton.new()
			pad.button_index = spec[1]
		InputMap.action_add_event(key, config.get_value("pad", key, pad))


static func read(yaw: float, pitch: float):
	var v = Input.get_vector("left", "right", "up", "down").rotated(-yaw)
	var bits = 0
	for i in BUTTONS.size():
		if Input.is_action_pressed(BUTTONS[i]) or Input.is_action_just_pressed(BUTTONS[i]):
			bits |= 1 << i
	return [Vector3(v.x, 0, v.y), yaw, bits, pitch]
