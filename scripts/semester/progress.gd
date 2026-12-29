extends RefCounted

const Rules = preload("semester_config.gd")
var coins := Rules.START_COINS
var credits := Rules.START_CREDITS
var drinks := 0
var chapter := 1
var completed: Array[String] = []
var job := ""
var event_choice := ""
var bonus := false
var lap_time := 0.
var duel_time := 0.
var verdict := ""
var final_coins := 0
var bike_trial := true
var owned: Array[String] = []
var step: String:
    get: return Rules.STORY[completed.size()][0] if completed.size()<Rules.STORY.size() else "end"

func price(kind: String) -> int:
    if kind in owned or (kind=="bike" and bike_trial): return 0
    return Rules.PRICES[kind]

func advance(event: String) -> bool:
    if step=="end" or event!=step: return false
    var next_total: int = credits+Rules.STORY[completed.size()][3]
    var section: Dictionary = Rules.CHAPTERS[chapter-1]
    if event==section.last:
        if next_total<section.goal: return false
        chapter = mini(chapter+1,Rules.CHAPTERS.size())
    completed.append(event)
    credits = next_total
    if event in ["keys","duel"]: coins += Rules.REWARDS[event]
    if event=="register":
        final_coins = coins
        if bonus and final_coins>=Rules.HONORS_COINS: verdict = "优秀学生"
        elif duel_time>0. and duel_time<=Rules.FAST_TIME: verdict = "校园车神"
        elif bonus: verdict = "运动之星"
        elif final_coins>=Rules.HONORS_COINS: verdict = "勤工之星"
        else: verdict = "合格新生"
    return true

func buy(item: String, stamina) -> bool:
    if item not in ["meal","drink"] or coins<Rules.PRICES[item]: return false
    coins -= Rules.PRICES[item]
    if item=="drink":
        drinks += 1
    else:
        stamina.restore(Rules.MEAL_RESTORE)
        if advance("meal"): drinks += 1
    return true

func drink(stamina) -> bool:
    if drinks<=0 or stamina.value>=Rules.MAX_STAMINA: return false
    drinks -= 1
    stamina.restore(Rules.DRINK_RESTORE)
    return true

func start_job(id: String, stamina) -> bool:
    if job!="" or not Rules.JOBS.has(id): return false
    var cost: float = Rules.JOBS[id].lift
    if stamina.exhausted or stamina.value<cost: return false
    stamina.spend(cost)
    job = id
    return true

func finish_job(target: String, stamina) -> bool:
    if job=="": return false
    var task: Dictionary = Rules.JOBS[job]
    if target!=task.target or stamina.value<task.cost or stamina.exhausted: return false
    stamina.spend(task.cost)
    coins += task.pay
    job = ""
    advance("work")
    return true

func sign_up(choice: String) -> void:
    if choice in ["run","basketball"] and advance("signup"): event_choice = choice

func can_race() -> bool:
    return step=="duel" and (event_choice=="run" or bonus)

# Called once by the venue when a result becomes final. Repeat games pay coins,
# the lap credit and the games bonus are each awarded at most once.
func sports_result(kind: String, result: float) -> int:
    var before := coins
    if kind=="lap":
        if lap_time==0. or result<lap_time: lap_time = result
        advance("lap")
    elif kind in ["shoot","match"]:
        if result<(Rules.WIN_SHOTS if kind=="shoot" else 1): return 0
        if "signup" in completed and "register" not in completed and not bonus:
            bonus = true
            coins += Rules.REWARDS.bonus
    else: return 0
    coins += Rules.REWARDS[kind]
    return coins-before

func race_result(seconds: float, won: bool) -> void:
    if won and can_race():
        duel_time = seconds
        advance("duel")

func grade(correct: int) -> bool:
    return correct>=Rules.PASS_MARK and advance("exam")
