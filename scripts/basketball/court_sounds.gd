extends RefCounted

# Original one-shots. Each surface has its own resonance and decay. Synthesis
# happens once when loading the scene, never during a live possession.
const LENGTHS := {&"rim":.32, &"glass":.19, &"net":.31, &"shoe":.153, &"palm":.098}

static func make(kind: StringName) -> AudioStreamWAV:
    var sample := AudioStreamWAV.new()
    sample.mix_rate = 24000
    sample.format = AudioStreamWAV.FORMAT_16_BITS
    var data := PackedByteArray()
    var noise := RandomNumberGenerator.new()
    noise.seed = 58412
    var n := roundi(sample.mix_rate*LENGTHS[kind])
    data.resize(n*2)
    var low := .0
    for i in n:
        var t := float(i)/sample.mix_rate
        var amp := 0.
        var x := noise.randf_range(-1.,1.)
        low += .31*(x-low)
        match kind:
            &"rim":
                amp = .54*sin(TAU*463.*t)+.23*sin(TAU*1167.*t)+.16*sin(TAU*783.*t)
                amp = amp*exp(-16.*t)+low*exp(-78.*t)
            &"glass":
                amp = (.66*sin(TAU*167.*t)+.34*sin(TAU*244.*t))*exp(-29.*t)+1.6*low*exp(-76.*t)
            &"net":
                var rush := (x-low)*.38+low
                amp = rush*smoothstep(.0,.055,t)*exp(-11.*maxf(.0,t-.054))
                amp *= 1.+.45*sin(TAU*31.*t)+.2*sin(TAU*72.*t)
            &"shoe":
                var phase := TAU*(931.*t+2050.*t*t+.17*sin(TAU*52.*t))
                amp = (.33*sin(phase)+.16*sin(phase*2.018)+.35*low)*sin(PI*i/n)*(1.-smoothstep(.052,.113,t)*.53)
            &"palm":
                amp = (low*2.1+sin(TAU*153.*t)+.32*sin(TAU*423.*t))*exp(-46.*t)
        var envelope := smoothstep(.0,.0015,t)*(1.-smoothstep(.85,1.,float(i)/n))
        data.encode_s16(i*2,roundi(9400.*amp*envelope))
    sample.data = data
    return sample
