extends RefCounted

const Rules = preload("semester_config.gd")
var value := Rules.MAX_STAMINA
var exhausted := false

func restore(amount: float) -> void:
    value = clampf(value+amount,0.,Rules.MAX_STAMINA)
    if value>=Rules.MAX_STAMINA*Rules.RESUME_RATIO: exhausted = false

func spend(amount: float) -> void:
    value = maxf(0.,value-amount)
    if value<=0.: exhausted = true

func ride(dt: float) -> void:
    restore(Rules.RIDE_REGEN*dt)

func travel(dt: float, moving: bool, sprint: bool, race: bool, playing: bool, carrying: bool) -> void:
    # After a collapse, the recovery walk must always make forward progress
    # on the meter, including with a parcel or a basketball in hand.
    if not moving and playing:
        spend(Rules.COURT_COST*dt)
    elif not moving:
        restore(Rules.REST_REGEN*dt)
    elif exhausted:
        restore(Rules.WALK_REGEN*dt)
    elif sprint or playing or carrying:
        var rate := Rules.SPRINT_COST if sprint else 0.
        if race and sprint: rate += Rules.TRACK_COST
        if playing: rate += Rules.COURT_COST
        if carrying: rate += Rules.CARRY_COST
        spend(rate*dt)
    else:
        restore(Rules.WALK_REGEN*dt)
