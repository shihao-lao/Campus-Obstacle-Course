extends "campus_mobility.gd"

# Repeat the original pedestrian storefront test with a full-speed e-bike.
func run() -> void:
    if not "campus-qa" in OS.get_cmdline_user_args():
        quit(2)
        return
    root.unfocusable = true
    root.position = Vector2i(-5100,-4200)
    game = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
    root.add_child(game)
    current_scene = game
    player = game.player
    rides = player.actions.rides
    await frames(30)
    var bike = rides.fleet.filter(func(b):return b.extra and b.electric)[0]
    var start: Vector3 = rides.ground.floor_at(game.Atlas.STOPS[0][2])
    var to := Vector3(405.,start.y,-294.)
    var forward := (to-start).normalized()
    var yaw := atan2(-forward.x,-forward.z)
    rides.bins[rides.cell(bike.at)].erase(bike)
    bike.at = start
    bike.heading = yaw
    bike.park()
    rides.index(bike)
    await approach(start+Basis(Vector3.UP,yaw).x,yaw+PI*.5)
    tap(KEY_F)
    await frames(120)
    check(rides.current==bike,"avenue mounted")
    rides.speed = Config.EBIKE.top
    key(KEY_W,true)
    await frames(68)
    key(KEY_W,false)
    var stopped: Vector3 = bike.at
    var distance := (to-stopped).dot(forward)
    print("Shop test start ",start," stop ",stopped," distance to indoor target ",distance)
    check(stopped.distance_to(start)>1. and distance>3. and rides.speed==0.,"shop facade blocks top speed")
    check(rides.phase>=rides.Phase.SEPARATE,"storefront crash")
    await frames(166)
    check(not rides.current and player.is_on_floor(),"recover at storefront")
    var d: Vector3=player.position-bike.at
    player.target_yaw=atan2(d.x,d.z)
    await frames(32)
    tap(KEY_F)
    await frames(144)
    check(rides.current==bike,"same vehicle")
    key(KEY_S,true)
    await frames(40)
    key(KEY_S,false)
    check(bike.at.distance_to(stopped)>.6,"back away from shop")
    tap(KEY_F)
    await frames(87)
    check(rides.current==null and player.is_on_floor(),"leave beside shop")
    print("STOREFRONT ",checks," failed=",failures)
    quit(int(failures>0))
