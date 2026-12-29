extends "campus_mobility.gd"

func boot():
    game=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    root.add_child(game)
    current_scene=game
    player=game.player
    rides=player.actions.rides
    people=player.actions.people
    sports=player.actions.sports
    await frames(26)

func layout():
    var data := {}
    for b in rides.fleet:
        data[b.id]=[b.electric,b.at,b.heading,b.rideable]
    return data

func run():
    await boot()
    var original=layout()
    check(original.size()==485 and rides.by_id.size()==485,"unique")
    var rideable=rides.fleet.filter(func(b):return b.rideable)
    print("RIDES ",rideable.size()," electric ",rideable.filter(func(b):return b.electric).size())
    for i in [3,9]:
        var nearest:=INF
        for b in rides.fleet: nearest=minf(nearest,b.at.distance_to(game.Atlas.STOPS[i][2]))
        print("CLEAR ",i," nearest vehicle ",nearest)
        check(nearest>12.,"library and motto stone clear "+str(i))
    for i in [0,2,5,6,7,8,10,11,12,13,14,15,16,17]:
        var best:=INF
        for b in rideable:
            if not b.electric: best=minf(best,b.at.distance_to(game.Atlas.STOPS[i][2]))
        print("STOP ",i," closest bicycle ",best)
        check(best<14.,"stop "+str(i))
    var decor=rides.fleet.filter(func(b):return not b.rideable)[0]
    check(not await test_lot(decor),"decoration")
    var bike=rideable.filter(func(b):return b.batch)[0]
    var batch=bike.batch
    var old_mesh=batch.multimesh
    rides.detach(bike)
    check(batch.multimesh!=old_mesh,"private batch")
    bike.at+=Vector3.RIGHT
    bike.park()
    rides.index(bike)
    player.recover()
    await frames(10)
    check(bike.at!=bike.initial,"retain moved bike")
    player.actions.reset_session()
    check(layout()==original and bike.batch==batch,"new round")
    game.queue_free()
    await frames(3)
    await boot()
    check(layout()==original,"two independent starts")
    print("LAYOUT ",checks," failed=",failures)
    quit(int(failures>0))
