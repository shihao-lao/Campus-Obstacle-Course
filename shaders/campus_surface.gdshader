shader_type spatial;
render_mode cull_disabled;

// Only used on the untextured site/OSM layers. v019's hand-made buildings keep their own materials.
uniform int kind = 0;
uniform vec3 tint : source_color = vec3(0.67, 0.68, 0.67);
uniform sampler2D pavement : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D facade : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 surface_position;
varying vec3 outward;

void vertex() {
    surface_position = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
    outward = MODEL_NORMAL_MATRIX * NORMAL;
}

float stroke(float d, float half_width, float width) {
    return 1.0 - smoothstep(half_width-width,half_width+width,abs(d));
}

void fragment() {
    vec2 xz = surface_position.xz * vec2(1.,-1.);
    vec2 ground = vec2(dot(xz,vec2(0.729,0.684)),dot(xz,vec2(-0.684,0.729)));
    float dist = length(VERTEX);
    vec3 color = tint;
    float rough=0.84;
    float metal=0.0;
    float spec=0.32;
    float grain_a=texture(grain,ground/3.2).r;
    float grain_b=texture(grain,xz/12.5).g;
    float micro=clamp(0.78+1.4*grain_a,0.76,1.32);
    float macro=clamp(0.94+0.44*grain_b,0.9,1.11);
    float aa=clamp(length(fwidth(ground))*0.35,0.001,0.15);
    if (kind==0) {
        vec2 tiles=vec2(ground.x*1.3,ground.y*1.8);
        tiles.x+=0.5*mod(floor(tiles.y),2.0);
        vec2 borders=min(fract(tiles),1.0-fract(tiles));
        float seam=stroke(min(borders.x,borders.y),0.006,aa)*0.32*(1.0-smoothstep(8.,42.,dist));
        color=tint*(0.90+texture(pavement,ground/1.9).g*0.62)*micro*(1.-seam);
    } else if (kind==1) {
        color=tint*clamp(0.46+3.75*grain_a,0.50,1.62)*macro;
        rough=0.78;
    } else if (kind==2) {
        color=tint*clamp(0.70+grain_b*1.27,0.63,1.48)*micro;
        color*=0.89+texture(grain,xz*2.5).g*0.74;
        rough=0.96;
    } else if (kind==6) {
        // Both of the artist's smaller court outlines are retained. Six nets fit the
        // long northern pad. A seventh fits the single trapezoidal pad by Jiahui.
        bool north = xz.y > 100.0;
        vec2 d = xz - (north ? vec2(166.05,550.78) : vec2(-8.3,-77.94));
        float yaw = radians(north ? -136.1 : 48.0);
        vec2 axis = vec2(cos(yaw),sin(yaw));
        vec2 p = vec2(dot(d,axis),dot(d,vec2(axis.y,-axis.x)));
        if(north) p.x=mod(p.x,18.2)-9.1;
        p=abs(p);
        float outside=max(p.x-5.485,p.y-11.885);
        float service=stroke(p.y-6.4,.033,aa)*step(p.x,4.115);
        service=max(service,stroke(p.x,.031,aa)*step(p.y,6.4));
        float singles=stroke(p.x-4.115,.033,aa)*step(p.y,11.885);
        float lines=max(stroke(outside,.038,aa),max(singles,service));
        color=mix(tint,vec3(.032,.128,.202),1.-step(0.,outside))*micro;
        color=mix(color,vec3(.87,.83,.73),lines);
        spec=.12;
    } else if (kind==4 || kind==5) {
        vec2 axis=normalize(vec2(outward.z+0.00001,-outward.x));
        vec2 wall=vec2(dot(surface_position.xz,axis),surface_position.y);
        vec2 j=abs(fract(wall/vec2(1.05,.55))-.5);
        float joint=stroke(max(j.x,j.y)-.5,.004,aa)*.23*(1.0-smoothstep(12.,55.,dist));
        float gray=texture(facade,wall/vec2(3.,1.6)).r;
        if (kind==4) {
            color=tint*(0.71+0.46*gray)*(1.-joint);
            color*=mix(vec3(0.5,0.464,0.452),vec3(1.),smoothstep(.5,.54,surface_position.y));
        } else {
            float idx=floor(wall.x/1.35)+floor(wall.y/3.2)*37.;
            float variation=fract(sin(idx*56.27)*1746.81);
            // Layer shallow frames, blinds and a reflected skyline on the
            // generic window strips only. Authored facades use their own PBR.
            float panel=fract(wall.x/1.35);
            float side=min(panel,1.0-panel);
            float border=stroke(side,.018,aa*.7);
            float mullion=stroke(panel-.5,.008,aa*.52);
            float frame=max(border,mullion*.66);
            float detail=1.0-smoothstep(55.,195.,dist);
            float pane=fract(wall.x/1.35*2.);
            vec3 direction=normalize(surface_position-CAMERA_POSITION_WORLD);
            float reflected=smoothstep(-.32,.58,direction.y+0.18*variation);
            vec3 glass=tint*(.57+.5*variation)*mix(.69,1.56,reflected);
            float blind=smoothstep(.23,.27,variation)*(1.-smoothstep(.70,.75,variation));
            float fabric=.82+.16*sin(pane*40.0+idx*7.0);
            glass=mix(glass,vec3(.355,.365,.348)*fabric,detail*blind*smoothstep(.76,.83,pane)*.4);
            float recess=mix(.57,1.,smoothstep(.015,.09,side));
            color=mix(glass*mix(1.,recess,detail),vec3(.20,.222,.244),frame*detail);
            rough=mix(.30,.61,frame);
            metal=mix(.28,.18,frame);
        }
    }
    ALBEDO=color;
    METALLIC=metal;
    ROUGHNESS=rough;
    SPECULAR=spec;
}

