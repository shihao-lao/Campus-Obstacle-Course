extends RefCounted

# Each row holds a clue, three choices and the correct index. Only the room
# authority draws a case. Other players receive the case number with the lesson.
const EVENTS = [
    {
        "name":"U 盘失踪", "point":"usb", "verb":"take", "prompt":"按张伟的线索找 U 盘",
        "options":["翻开公共桌上的课本","拉开书包侧袋","拉开桌下抽屉"],
        "cases":[
            ["张伟说，昨晚拿它当书签了。找找夹着东西的那一页。",0],
            ["张伟发来语音，出门前拉好拉链，别让 U 盘和水杯挤在一起。",1],
            ["桌面空空的。弯下腰，木把手边露出了一截挂绳。",2]
        ]
    },
    {
        "name":"投影黑屏", "point":"console", "verb":"hdmi", "prompt":"检查投影黑屏原因",
        "options":["关闭镜头遮挡模式","切换电脑输出到 HDMI","重新插紧信号线"],
        "cases":[
            ["电脑已接通 HDMI，投影面板上亮着「镜头遮挡」。",0],
            ["线接在 HDMI 口，电脑却只向 VGA 输出。",1],
            ["输出设置正确。动一下松动的插头，画面就闪一下。",2]
        ]
    },
    {
        "name":"临时点名", "point":"stage", "verb":"present", "prompt":"回答老师的课前提问",
        "options":["去 A 窗口","去 B 窗口","两个窗口一样快"],
        "cases":[
            ["陈老师问，A 前面 2 人，每份 20 秒。B 前面 3 人，每份 15 秒。怎么排更快？",0],
            ["陈老师问，A 前面 2 人，每份 35 秒。B 前面 3 人，每份 15 秒。怎么排更快？",1],
            ["陈老师问，A 前面 2 人，每份 30 秒。B 前面 3 人，每份 20 秒。怎么排更快？",2]
        ]
    }
]
var index := -1
var variant := 0
var tried := 0
var solved := false

func roll() -> void:
    # A restart should offer a different situation.
    if index<0:
        index=randi_range(0,EVENTS.size()-1)
    else:
        index=(index+randi_range(1,EVENTS.size()-1))%EVENTS.size()
    variant = randi_range(0,EVENTS[index].cases.size()-1)
    tried = 0
    solved = false

func snapshot() -> Dictionary:
    return {"index":index,"variant":variant,"tried":tried,"solved":solved}

func restore(data: Variant) -> void:
    index=-1
    variant=0
    tried=0
    solved=false
    if not data is Dictionary or not data.get("index") is int: return
    index=data.index
    if index<0 or index>=EVENTS.size():
        index = -1
        return
    if data.get("variant") is int:
        variant=clampi(data.variant,0,EVENTS[index].cases.size()-1)
    if data.get("tried") is int:
        # A damaged mask must never hide the only correct option.
        tried=data.tried & 7 & ~(1<<EVENTS[index].cases[variant][1])
    solved=data.get("solved") is bool and data.solved

func selectable(choice: int) -> bool:
    return pending() and choice in range(3) and (tried & (1<<choice))==0

func pending() -> bool:
    return index>=0 and not solved

func blocks(action: String) -> bool:
    return pending() and EVENTS[index].verb==action

func summary() -> String:
    if index<0: return "参加的同学到齐后一起上台。"
    if solved: return "已解决 · "+EVENTS[index].name
    return "突发 · "+EVENTS[index].name+"   "+EVENTS[index].prompt

func check_choice(choice: int) -> bool:
    if not selectable(choice): return false
    solved = choice==EVENTS[index].cases[variant][1]
    if not solved: tried |= 1<<choice
    return solved
