extends Camera3D

# Match-space camera. The viewing direction never rotates with possession, so
# W remains up-court. Leave the scoreboard and the input strip outside play.
const AXIS := Vector3(0.,.488,-.87284)
const UP := Vector3(0.,.87284,.488)
const WIDE := 14.34
const TIGHT := 9.43
var distance := WIDE
var elevation := .96

func _ready() -> void:
    fov = 51.
    far = 380.

# Solve the minimum distance along the viewing ray so the projected point
# fits in the visible part of the 16:9 game canvas.
func room(delta: Vector3, top := .675) -> float:
    var height := UP.dot(delta)
    var vertical := height/top if height>0. else -height/.695
    var horizontal := absf(delta.x)/1.58
    return AXIS.dot(delta)+maxf(vertical,horizontal)/tan(deg_to_rad(fov*.5))

func compose(g, center: Vector2, dt: float, close: bool) -> void:
    var mine: Vector3 = g.world(g.roster[g.controlled].pos)
    var ball: Vector3 = g.ball.position
    var prediction := ball
    var airborne: bool = g.ball.owner_id<0 and g.phase==g.Phase.LIVE
    if airborne:
        var t := clampf(g.ball.flight,0.,.24)
        prediction += g.ball.velocity*t-Vector3.UP*(g.Ball.G*t*t*.5)
    var framing := .96+.38*smoothstep(1.65,3.72,maxf(ball.y,prediction.y))
    elevation = lerpf(elevation,framing,1.-exp(-dt*4.8))
    var target: Vector3 = g.world(center,elevation)
    var base := TIGHT if close else WIDE
    var needed := maxf(room(g.Ball.RIM-target,.635),room(mine-target))
    if g.phase==g.Phase.LIVE:
        needed = maxf(needed,room(ball-target))
    var goal := maxf(base,needed)
    if airborne: goal = maxf(goal,room(prediction-target))
    # Pull out faster than the return. The final bound protects an unexpected deflection.
    distance = lerpf(distance,goal,1.-exp(-dt*(6.9 if goal>distance else 3.3)))
    distance = maxf(distance,needed-.44)
    position = target+AXIS*distance
    look_at(get_parent().to_global(target),Vector3.UP)
