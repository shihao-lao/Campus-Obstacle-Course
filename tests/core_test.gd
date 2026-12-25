extends SceneTree
const Progress = preload("res://game/core/game_state.gd")
const Clock = preload("res://game/core/time_manager.gd")
const Storage = preload("res://game/core/save_manager.gd")
var count := 0
var errors := 0

func expect(ok: bool, name: String) -> void:
    count+=1
    if not ok:
        push_error("FAIL "+name)
        errors+=1

func _initialize():
    var sim = Progress.new(Clock.new())
    var clock = sim.clock
    var q = sim.quests
    var stats = sim.stats.values
    expect(stats.money==500 and stats.hunger==80 and stats.mood==80,"fresh stats")
    clock.step(120)
    sim.update_clock()
    expect(clock.stamp()=="08:00" and stats.energy==99,"independent time")
    expect(q.status("thanks")==q.LOCKED,"prerequisite")
    sim.ask_roommate(2)
    var dish = {"name":"鸡腿","price":8,"mood":7,"hunger":22}
    var ticket = q.begin("meal")
    expect(sim.serve_meal(ticket,dish,.45,"一般","下一勺"),"serve")
    expect(stats.money==480 and stats.hunger==87 and sim.items.chicken,"portion and errand deposit")
    expect(not sim.serve_meal(ticket,dish,1.0,"好","重复"),"one payment")
    expect(sim.give_meal() and sim.npc.friends.wei==5 and stats.money==494,"reimbursed once")
    expect(not sim.give_meal() and q.status("thanks")==q.AVAILABLE,"no double hand-in")
    expect(sim.accept_order() and not sim.accept_order(),"only one parcel")
    var old = q.tasks.delivery.ticket
    q.tick(1000)
    expect(q.active("delivery") and sim.pickup(),"limit begins at pickup")
    expect(not sim.deliver("stage") and not sim.pickup(),"wrong drop location")
    q.tick(65.1)
    expect(q.status("delivery")==q.FAILED and not sim.items.has("parcel"),"timeout")
    expect(sim.accept_order() and sim.pickup() and not sim.settle("delivery",old),"retry ticket")
    expect(sim.deliver(q.tasks.delivery.data.destination) and stats.money==520,"efficiency bonus")
    sim.once("books")
    expect(not sim.once("books"),"daily reward")
    sim.accept_order()
    sim.pickup()
    q.tick(16)
    var data = sim.snapshot()
    data.position = Vector3(2,0,6)
    data.lesson = {}
    data.campus = {}
    var store = Storage.new()
    store.path = "user://qa-%s.sav" % Time.get_ticks_usec()
    expect(store.write(data) and store.write(data) and store.write(data),"rotate slot")
    if errors>0:
        quit(1)
        return
    var again = Progress.new(Clock.new())
    again.restore(store.read())
    expect(again.npc.friends.wei==5 and again.quests.tasks.delivery.remaining==49 and again.items.has("parcel"),"save roundtrip")
    var broken := FileAccess.open(store.path,FileAccess.WRITE)
    if not broken:
        push_error("FAIL test slot is not writable")
        quit(1)
        return
    broken.store_8(42)
    broken.close()
    expect(not store.read().is_empty() and store.recovered,"recover previous slot")
    for ext in ["",".bak"]:
        DirAccess.remove_absolute(store.path+ext)
    sim.abandon("delivery")
    expect(q.status("delivery")==q.ABANDONED and not sim.items.has("parcel"),"abandon")
    clock.sleep()
    expect(sim.update_clock() and clock.weekday()=="周二" and q.can_start("books"),"next morning")
    print("CORE ",count," / failed: ",errors)
    quit(1 if errors else 0)
