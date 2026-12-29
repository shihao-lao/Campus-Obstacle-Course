extends "ride_contacts.gd"

# Surveyed on the Camphor Lane shop front. This is the actual wall in HUBU.
const CONTACT := Vector3(406.7628,.134,-289.6411)
const NORMAL := Vector3(.548762,0.,.835978)

func shop(angle: float, speed: float, expected: String):
    player.recover()
    await frames(4)
    var facing:=NORMAL.rotated(Vector3.UP,deg_to_rad(angle))
    var yaw:=atan2(facing.x,facing.z)
    var start:=CONTACT+NORMAL*(1.65 if angle<45 else 1.08)
    if angle>70.: start+=facing.slide(NORMAL)*1.55
    bike.box.disabled=true
    place(bike,start,yaw)
    await frames(3)
    var axis:=Basis(Vector3.UP,yaw)
    for offset in [-axis.x,axis.x]:
        var spot: Vector3=rides.ground.floor_at(start+offset)
        if not spot.is_finite() or not rides.ground.can_stand(spot): continue
        await approach(spot,atan2(offset.x,offset.z))
        tap(KEY_F)
        await frames(115)
        if rides.phase==rides.Phase.RIDE: break
    check(rides.phase==rides.Phase.RIDE,"shop mount")
    if not rides.current: return
    await hit(speed)
    print("SHOP ",angle," ",speed," ",rides.last_hit," residual=",rides.speed)
    check(rides.last_hit==expected,"facade "+expected)
    await frames(32)
    check((bike.at-CONTACT).dot(NORMAL)>.2,"outside shop")

func run():
    await boot()
    bike=rides.fleet.filter(func(x):return x.extra and x.electric)[0]
    await shop(0.,2.6,"tap")
    await shop(0.,5.7,"stagger")
    await shop(55.,5.,"oblique")
    await shop(73.,8.8,"scrape")
    print("FACADE ",checks," failed=",failures)
    quit(int(failures>0))
