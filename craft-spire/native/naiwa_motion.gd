extends RefCounted

const STAND = preload("res://native/illustrations/motion/naiwa/stand.webp")
const BLINK_SHEET = preload("res://native/illustrations/motion/naiwa/blink.webp")
const LAUGH_SHEET = preload("res://native/illustrations/motion/naiwa/laugh.webp")
const FRAME_SIZE := Vector2i(272, 384)
const FPS := 30.0
const LAUGH_RELEASE := 12.0 / FPS
const BLINK_FRAMES := 7
const LAUGH_FRAMES := 74

static var _blink: Array[Texture2D] = []
static var _laugh: Array[Texture2D] = []


static func idle_frame(elapsed: float) -> Texture2D:
	var frame := floori(fposmod(elapsed + 1.6, 3.9) * FPS)
	if frame >= BLINK_FRAMES:
		return STAND
	if _blink.is_empty():
		_blink = _read_sheet(BLINK_SHEET, BLINK_FRAMES)
	return _blink[frame]


static func laugh_frames() -> Array[Texture2D]:
	if _laugh.is_empty():
		_laugh = _read_sheet(LAUGH_SHEET, LAUGH_FRAMES)
	return _laugh


static func _read_sheet(sheet: Texture2D, frame_count: int) -> Array[Texture2D]:
	var image := sheet.get_image()
	@warning_ignore("integer_division")
	var columns := image.get_width() / FRAME_SIZE.x
	var frames: Array[Texture2D] = []
	for i in frame_count:
		@warning_ignore("integer_division")
		var origin := Vector2i(i % columns, i / columns) * FRAME_SIZE
		frames.append(ImageTexture.create_from_image(image.get_region(Rect2i(origin, FRAME_SIZE))))
	return frames
