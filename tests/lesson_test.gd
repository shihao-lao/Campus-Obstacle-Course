extends SceneTree

const Lesson = preload("res://game/lesson.gd")
const Places = preload("res://game/places.gd")

var failures := 0
var count := 0

func check(ok: bool, label: String) -> void:
    count += 1
    if not ok:
        failures += 1
        push_error("FAILED " + label)

func _init() -> void:
    var lesson = Lesson.new()
    var desk = Places.xyz(Places.POINTS.usb[0])
    var pc = Places.xyz(Places.POINTS.console[0])
    var stage = Places.xyz(Places.POINTS.stage[0])
    var pos = {1: desk, 7: desk}
    lesson.command(7, "take", pos)
    check(lesson.drive == 0, "unregistered")
    for id in [1,7]:
        lesson.command(id, "join", pos)
        lesson.command(id, "take", pos)
    check(lesson.drive == 1, "exclusive drive")
    lesson.command(1, "insert", pos)
    check(lesson.drive == 1, "out of range")
    lesson.command(1, "pass", pos)
    check(lesson.drive == 7, "pass")
    lesson.leave(7)
    check(lesson.drive == 0 and lesson.members == [1], "drop on departure")
    lesson.command(1, "take", pos)
    pos[7] = pc
    lesson.command(7, "join", pos)
    lesson.command(7, "hdmi", pos)
    check(not lesson.hdmi, "no source without power")
    lesson.command(7, "power", pos)
    lesson.command(7, "vga", pos)
    check(not lesson.hdmi, "wrong source")
    lesson.command(7, "hdmi", pos)
    lesson.command(1, "pass", pos)
    check(lesson.drive == 1, "no remote pass")
    pos[1] = pc
    lesson.command(1, "insert", pos)
    lesson.leave(7)
    check(lesson.drive == Lesson.INSERTED and lesson.hdmi, "disconnect after insert")
    lesson.command(7, "join", pos)
    pos[7] = desk
    pos[1] = stage
    lesson.command(1, "present", pos)
    check(not lesson.completed, "everyone at stage")
    pos[7] = pc
    lesson.advance(90.0)
    lesson.command(1, "present", pos)
    check(lesson.completed and lesson.on_time(), "bell inclusive")
    var replica = Lesson.new()
    replica.restore(lesson.snapshot())
    check(replica.snapshot() == lesson.snapshot(), "restore")
    lesson.command(7, "restart", pos)
    check(lesson.completed, "guest reset denied")
    lesson.command(1, "restart", pos)
    check(not lesson.completed and lesson.members.is_empty() and lesson.drive == 0, "reset")
    # A pre-update save should not gain a new requirement halfway to the stage.
    var old_state := lesson.snapshot()
    old_state.erase("incident")
    old_state.members=[7]
    lesson.restore(old_state)
    check(not lesson.incident.pending(),"legacy lesson continues unchanged")
    lesson.command(7, "join", pos)
    pos[7] = desk
    lesson.command(7, "take", pos)
    pos[7] = pc
    for action in ["insert","power","hdmi"]:
        lesson.command(7, action, pos)
    lesson.advance(91.0)
    pos[7] = stage
    lesson.command(7, "present", pos)
    check(lesson.completed and not lesson.on_time(), "late solo as guest")
    print("LESSON TESTS ", count, " / failed: ", failures)
    quit(1 if failures else 0)
