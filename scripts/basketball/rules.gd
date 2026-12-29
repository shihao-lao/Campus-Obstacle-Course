extends RefCounted

# Distances in metres, time in seconds. One game uses its own copy.
var target := 11
var difficulty := 1
var clock := 14.
var offensive_reset := 9.
var reset_requires_rim := true
var win_by := 1
var arc := 6.75
var short_corner := 6.6
var inner_points := 2
var outer_points := 3
var require_clear := true
var make_it_take_it := false
var check_time := .85
var court_half_width := 7.5
var baseline := 14.
var depth := 14.
var max_seconds := 0.
const DIFFICULTIES := ["入门","标准","挑战"]
const TARGETS := [5,7,11,15,21]
const CLOCKS := [12.,14.,18.,24.]
const SKILLS := [
    # Finish, midrange, long range, handle, defensive timing, speed
    [.86,.84,.79,.91,.76,5.95],
    [.78,.85,.89,.81,.8,5.7],
    [.92,.74,.62,.75,.88,5.35]
]
const NAMES := ["凯","小羽","大川","辰阳","一帆","阿峰"]

func long_range(pos: Vector2, hoop: Vector2) -> bool:
    return pos.distance_to(hoop)>=arc or absf(pos.x)>=short_corner

func clamp_player(pos: Vector2) -> Vector2:
    var edge := baseline-.26-.26*(1.-smoothstep(.68,1.14,absf(pos.x)))
    return pos.clamp(Vector2(-court_half_width+.26,baseline-depth+.26),
                     Vector2(court_half_width-.26,edge))

func out(pos: Vector2) -> bool:
    return absf(pos.x)>court_half_width or pos.y>baseline or pos.y<baseline-depth

func level(team: int) -> int:
    return difficulty if team==1 else 1

func result(points: Array, seconds: float) -> bool:
    var margin := absi(points[0]-points[1])
    if max_seconds>0. and seconds>=max_seconds and margin>0: return true
    return maxi(points[0],points[1])>=target and margin>=win_by
