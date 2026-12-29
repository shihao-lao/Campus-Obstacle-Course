extends SceneTree
const Game = preload("res://scripts/basketball/three_match.gd")
var failed := 0
var checks := 0
var dt := 1./60.
var totals := {}

func check(ok: bool, label: String) -> void:
    checks += 1
    if not ok:
        failed += 1
        if failed<=10: printerr("FAIL ",label)

func _initialize() -> void:
    call_deferred("run")

func run() -> void:
    var ball := Game.Ball.new()
    root.add_child(ball)
    var game := Game.new(ball)
    var n := 3
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("games="): n = arg.get_slice("=",1).to_int()
    for i in n:
        game.rng.seed = 367+i
        game.auto_play = true
        game.rules.difficulty = i%3
        game.begin()
        var max_step := 0.
        var dead_frames := 0
        var largest_pause := 0
        var longest_shot := 0
        var flight_frames := 0
        var prev: Array[Vector2] = []
        for p in game.roster: prev.append(p.pos)
        for j in 24000:
            game.tick(dt)
            if game.phase==Game.Phase.FINAL: break
            if game.phase in [Game.Phase.DEAD,Game.Phase.CHECK]:
                dead_frames += 1
                largest_pause = maxi(largest_pause,dead_frames)
            else: dead_frames = 0
            if game.phase==Game.Phase.LIVE:
                if game.live_shot:
                    flight_frames += 1
                    longest_shot = maxi(longest_shot,flight_frames)
                else: flight_frames = 0
                if ball.owner_id>=0 and game.roster[ball.owner_id].team!=game.attack:
                    check(false,"wrong possession")
                    break
                if ball.position.y<.12 or not ball.position.is_finite():
                    check(false,"ball position")
                    break
            for p in game.roster:
                max_step = maxf(max_step,p.pos.distance_to(prev[p.id]))
                prev[p.id] = p.pos
        var points := 0
        for p in game.roster: points += p.points
        check(game.phase==Game.Phase.FINAL and game.rules.result(game.score,game.elapsed),"full game "+str(i))
        check(points==game.score[0]+game.score[1],"score ledger")
        check(max_step<.17,"no teleport")
        check(largest_pause<60*8,"restart within eight seconds")
        check(longest_shot<60*12,"loose ball or shot settled")
        check(game.stats.get("passes",0)>0,"AI passing")
        check(game.possession>=2,"change of possession")
        for key in game.stats: totals[key] = totals.get(key,0)+game.stats[key]
        print("Game %d level %d %s %.2fs possessions=%d step=%.3f" % [i,game.rules.difficulty,game.score,game.elapsed,game.possession,max_step])
    if n>=30:
        for event in ["screen_setup","screen","roll","cross","help","boxout","steal","intercept",
                "off_rebound","def_rebound","air_rebound","passes","catches","blocks","right_layup",
                "left_layup","made_three","made_mid","made_pullup","made_inside","made_layup"]:
            check(totals.get(event,0)>0,"action observed "+event)
    print("TOTAL ",totals)
    print("SIM ",checks," checks failed=",failed)
    quit(int(failed>0))
