extends "res://tests/playthrough.gd"

func play() -> void:
    started=Time.get_ticks_msec()
    campus=load("res://campus.tscn").instantiate()
    campus.store.path=""
    root.add_child(campus)
    room=campus.session
    ui=campus.ui
    await frames(6)
    for kind in 3:
        for clue in 3:
            await click("solo")
            var l=room.lesson
            l.incident.restore({"index":kind,"variant":clue})
            if kind==0:
                # Direct enrolment at the desk, without opening the class group.
                campus.nav="usb"
                campus.refresh()
            else:
                await tap(KEY_J)
                await tap(KEY_ENTER)
            await go("usb")
            if kind==0:
                await tap(KEY_E)
                check(ui.screen=="incident","desk auto-registration")
                await tap(KEY_ESCAPE)
                check(l.incident.pending(),"leaving defers the choice")
            await lesson_action("usb")
            await go("console")
            await tap(KEY_E)
            await tap(KEY_E)
            await lesson_action("console")
            await go("stage")
            await lesson_action("stage")
            check(l.completed and l.incident.solved and campus.life.obtained.has("lesson"),
                "complete %d %d" % [kind,clue])
            campus.dispatch("disconnect")
            await frames(6)
    print("DONE event paths ",total)
    quit(1 if failed else 0)
