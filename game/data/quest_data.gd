extends RefCounted

# Each objective is [interaction point, visible instruction].
# "daily" resets at the start of a new day; repeatable challenges require a new attempt.
static func entry(id: String, name: String, kind: String, summary: String, npc: String,
        objectives: Array, rewards: Dictionary, repeatable := false, seconds := 0,
        required := "", next_task := "") -> Dictionary:
    return {"id":id, "name":name, "description":summary, "type":kind,
        "start_conditions":[required] if required!="" else [], "objectives":objectives,
        "progress":0,"rewards":rewards,"failure_conditions":["超过取餐后的配送时限"] if seconds else [],
        "time_limit":seconds,"npc_id":npc,"location":objectives[0][0],
        "repeatable":repeatable,"next_task":next_task}

static func all() -> Dictionary:
    var data := {}
    for item in [
        entry("lesson","今天又要迟到了","合作","带 U 盘到 3 号楼 101，接通投影并上台。","teacher",
            [["usb","从宿舍公共桌取 U 盘"],["console","调好投影并插入 U 盘"],["stage","到齐后上台展示"]],
            {"course":40,"study":2,"mood":4,"energy":-6},true),
        entry("meal","阿姨别抖了","挑战","选一道菜，坚持 7 秒，稳住锅铲。","aunt",
            [["meal","在嘉会园选菜，稳住锅铲"]],{},true),
        entry("errand","帮室友带饭","好感","张伟想吃鸡腿饭。打饭时会顺带打包，交给他后拿回餐费。","wei",
            [["meal","到嘉会园打饭，顺带一份鸡腿饭"],["roommate","把鸡腿饭带给宿舍里的张伟"]],
            {"money":12,"social":2,"mood":5,"score":1},false,0,"","thanks"),
        entry("thanks","下次我来叫你","隐藏","帮过室友后，再聊聊早八的事。","wei",
            [["roommate","和张伟约好明早叫醒你"]],{"mood":3,"social":1},false,0,"errand"),
        entry("defense","论文答辩","主线","把嘉会园的排队调查讲给老师听，回应四次追问。","teacher",
            [["stage","到 3 号楼 101 右侧讲台答辩"]],{"course":35,"social":2,"energy":-6}),
        entry("delivery","校园跑腿","兼职","先取餐再送达，取餐后开始计时。","vendor",
            [["pickup","到嘉会园侧边的取餐柜领餐"],["customer","交给图书馆门口的同学"]],
            {"money":16,"fitness":1,"energy":-5,"hunger":-3},true,65),
        entry("rest","明天见","每日","回到宿舍睡一觉，第二天再出发。","wei",
            [["bed","在宿舍床边选择睡到明天"]],{"energy":100,"mood":10,"hunger":-12},true),
        entry("books","自习笔记","每日","把三张便签按研究步骤整理好。","",
            [["books","到图书馆自习区排好笔记"]],{"study":3,"course":10,"energy":-6}),
        entry("patrol","课堂躲巡视","每日","在 101 后排记笔记，观察老师的视线。","teacher",
            [["patrol","到 101 后排参加课堂"]],{"study":2,"course":10,"energy":-3}),
        entry("seats","图书馆抢座","每日","寻找空位，借书并完成三页笔记。","",
            [["seats","到图书馆阅览室抢座"]],{"study":2,"course":8,"energy":-3}),
        entry("exam","期末测验","每日","在 5 号楼前独立作答三题。","teacher",
            [["exam","去 5 号楼考务处测验"]],{"study":1,"energy":-6}),
        entry("track","体测跑圈","挑战","依次通过十个标记，试着刷新个人纪录。","",
            [["track","在 2 号体育场起跑"]],{"fitness":2,"mood":6,"energy":-12,"hunger":-8}),
        entry("club","摄影社采风","支线","到求索广场加入摄影社，再去夜市拍一张照片。","club",
            [["club","在求索广场找摄影社"],["market","在后街夜市取景拍照"]],{"social":3,"mood":6,"score":5}),
        entry("record","整理综测","每日","回到宿舍公告栏，选出两项经历。","",
            [["record","在 7 栋前整理综测记录"]],{"score":3,"mood":2}),
        entry("postcard","晚风明信片","偶遇","傍晚的摄影社征集夜市街景，天黑后去拍一张吧。","club",
            [["market","19:00 后在后街夜市拍照"]],{"score":3,"social":1,"mood":4})
    ]:
        data[item.id] = item
    return data
