extends SceneTree

# Offline material baking. Sources extracted by build_kai.py --prepare.
# The normal detail is synthesized from the diffuse's local micro-contrast.
# The ORM maps describe an artist-set response, not a measured scan.
const DIR := "res://build/urban/maps/"
var noise := RandomNumberGenerator.new()

func _initialize() -> void:
    noise.seed=601914
    skin()
    clothing()
    quit()

func save(tex: Image, name: String) -> void:
    var err := tex.save_png(DIR+name+".png")
    if err!=OK:
        push_error("Failed to save "+name)
    print("Baked ",name," ",tex.get_size())

func packed(side: int, data: PackedByteArray) -> Image:
    return Image.create_from_data(side,side,false,Image.FORMAT_RGB8,data)

func skin() -> void:
    var diffuse := Image.load_from_file(DIR+"young_lightskinned_male_diffuse3.png")
    var n := diffuse.get_width()
    diffuse.convert(Image.FORMAT_L8)
    var value := diffuse.get_data()
    diffuse.resize(n/6,n/6,Image.INTERPOLATE_LANCZOS)
    diffuse.resize(n,n,Image.INTERPOLATE_BILINEAR)
    var mean := diffuse.get_data()
    var bump := PackedByteArray()
    var orm := PackedByteArray()
    bump.resize(n*n)
    orm.resize(3*n*n)
    for i in n*n:
        var detail := clampi(value[i]-mean[i],-22,22)
        var grain := noise.randi_range(-6,6)
        bump[i]=128+detail+grain
        orm[3*i]=255
        orm[3*i+1]=clampi(198-int(value[i]*.186)-detail+grain,129,211)
    var normal := Image.create_from_data(n,n,false,Image.FORMAT_L8,bump)
    normal.bump_map_to_normal_map(1.75)
    normal.convert(Image.FORMAT_RGB8)
    save(normal,"dermis_n")
    save(packed(n,orm),"dermis_orm")

func clothing() -> void:
    var ao := Image.load_from_file(DIR+"male_casualsuit06_ao.png")
    var n := ao.get_width()
    ao.convert(Image.FORMAT_L8)
    var shadow := ao.get_data()
    var orm := PackedByteArray()
    orm.resize(n*n*3)
    for i in n*n:
        var darkness := 255-shadow[i]
        orm[3*i]=shadow[i]
        orm[3*i+1]=clampi(212+int(.10*darkness)+noise.randi_range(-5,5),196,249)
    save(packed(n,orm),"outfit_orm")
    # A separate knit material on the shirt island with a small woven
    # two-tone label below the back collar and stitched hems.
    var weave := PackedByteArray()
    n=1024
    weave.resize(n*n*3)
    for y in n:
        for x in n:
            var i := (y*n+x)*3
            var grain := noise.randi_range(-6,6)
            var knit := 174+grain+((x+y*2)%3)*5
            weave[i]=knit
            weave[i+1]=knit
            weave[i+2]=knit
            if x>536 and x<553 and y>68 and y<82:
                weave[i]=149 if x<545 else 212
                weave[i+1]=211 if x<545 else 222
                weave[i+2]=208 if x<545 else 226
    save(packed(n,weave),"carbon")
