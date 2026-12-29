extends RefCounted

const Rules = preload("semester_config.gd")
enum Status { OPEN, ACTIVE, DONE }
var tasks := {}
var history := []
var pool := {}
var limits := {}
var tracked := ""

func populate(cast) -> void:
    var deck := Rules.ERRANDS.keys()
    deck.shuffle()
    for id in cast.visitors:
        var giver = cast.members[id]
        if not giver.data.interactable: continue
        var possible := []
        for kind in Rules.ERRANDS:
            var info: Dictionary = Rules.ERRANDS[kind]
            var point: Vector3 = cast.things[info.target].position if cast.things.has(info.target) else cast.members[info.target].home
            var distance: float = giver.home.distance_to(point)
            if distance<32.: continue
            if info.get("timed",false):
                # Leave time for detours, a mount and a dismount.
                limits[id] = maxf(Rules.EXPRESS_MIN,ceilf(distance/Rules.EXPRESS_PACE)+35.)
            possible.append(kind)
        pool[id] = possible
        var choices := deck.filter(func(k): return possible.has(k))
        var kind: String = choices.front() if not choices.is_empty() else pick(id,"")
        if kind=="":
            giver.data.interactable = false
            continue
        deck.erase(kind)
        offer(id,kind,limits.get(id,Rules.EXPRESS_MIN))

func pick(id: String, previous: String) -> String:
    var choices: Array = pool.get(id,Rules.ERRANDS.keys()).duplicate()
    choices.erase(previous)
    # Keep the wallet and the countdown unique, even after several cooldowns.
    var fresh := choices.duplicate()
    for t in tasks.values():
        if t.status==Status.DONE: continue
        fresh.erase(t.kind)
        if t.kind=="wallet" or t.limit>0.: choices.erase(t.kind)
    if not fresh.is_empty(): return fresh.pick_random()
    return "" if choices.is_empty() else choices.pick_random()

func offer(id: String, kind: String, limit := 0.) -> void:
    var info: Dictionary = Rules.ERRANDS[kind]
    tasks[id] = {"status":Status.OPEN,"kind":kind,"returning":false,
        "limit":limit if info.get("timed",false) else 0.,"remaining":0.}

func accept(id: String) -> bool:
    if not tasks.has(id) or tasks[id].status!=Status.OPEN: return false
    var t: Dictionary = tasks[id]
    t.status = Status.ACTIVE
    t.remaining = t.limit
    tracked = id
    return true

func active() -> Array:
    var ids := []
    for id in tasks:
        if tasks[id].status!=Status.ACTIVE: continue
        if id==tracked: continue
        if tasks[id].limit>0.: ids.push_front(id)
        else: ids.append(id)
    if tasks.has(tracked) and tasks[tracked].status==Status.ACTIVE: ids.push_front(tracked)
    return ids

func target(id: String) -> String:
    return id if tasks[id].returning else Rules.ERRANDS[tasks[id].kind].target

func description(id: String) -> String:
    if tasks[id].returning: return "把蓝色卡包还给失主"
    return Rules.ERRANDS[tasks[id].kind].task

func has_target(where: String) -> bool:
    for id in tasks:
        if tasks[id].status==Status.ACTIVE and target(id)==where: return true
    return false

func carrying() -> bool:
    for t in tasks.values():
        if t.status==Status.ACTIVE and Rules.ERRANDS[t.kind].get("carry",false): return true
    return false

func cancel(id: String) -> void:
    var t: Dictionary = tasks[id]
    if t.status!=Status.ACTIVE: return
    t.status = Status.OPEN
    t.returning = false
    t.remaining = 0.

func timed() -> bool:
    for t in tasks.values():
        if t.status==Status.ACTIVE and t.limit>0.: return true
    return false

func resolve(where: String, progress) -> int:
    var total := 0
    for id in active():
        if target(id)!=where: continue
        var t: Dictionary = tasks[id]
        if where=="wallet":
            t.returning = true
            continue
        total += Rules.ERRANDS[t.kind].pay
        history.append([id,t.kind])
        t.status = Status.DONE
        t.remaining = Rules.COOLDOWN
    progress.coins += total
    return total

# Physics time only. Map, pause and focus loss freeze both kinds of timer.
func tick(dt: float) -> Array:
    var expired := []
    for id in tasks:
        var t: Dictionary = tasks[id]
        if t.remaining<=0.: continue
        t.remaining = maxf(0.,t.remaining-dt)
        if t.remaining>0.: continue
        if t.status==Status.DONE:
            var next := pick(id,t.kind)
            if next!="": offer(id,next,limits.get(id,Rules.EXPRESS_MIN))
            else: t.remaining = Rules.COOLDOWN
        elif t.status==Status.ACTIVE:
            expired.append(id)
            cancel(id)
    return expired
