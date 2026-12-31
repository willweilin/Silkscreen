// Runtime compilation keeps this native Metal pass usable in Xcode installations
// without a separate offline Metal toolchain. Uniforms mirror WetSurface.Input.
nonisolated enum WetShader {
    static let source = #"""
    #include <metal_stdlib>
    using namespace metal;
    struct U { float4 paint, contact, motion, history; };
    constexpr sampler lin(coord::normalized,address::clamp_to_edge,filter::linear);
    float hash(float2 a) {
        float3 p = fract(float3(a.xyx)*float3(0.1031,0.1030,0.0973));
        p += dot(p,p.yzx+33.33);
        return fract((p.x+p.y)*p.z);
    }
    float noise(float2 p) {
        float2 i = floor(p), f = fract(p);
        f = f*f*(3.0-2.0*f);
        return mix(mix(hash(i),hash(i+float2(1,0)),f.x),
                   mix(hash(i+float2(0,1)),hash(i+1),f.x),f.y);
    }
    kernel void advance(texture2d<float,access::sample> src [[texture(0)]],
                        texture2d<float,access::write> dst [[texture(1)]],
                        texture2d<float,access::read> mass [[texture(2)]],
                        constant U &u [[buffer(0)]], uint2 id [[thread_position_in_grid]]) {
        float2 px = 1.0/float2(dst.get_width(),dst.get_height());
        float2 uv = (float2(id)+0.5)*px;
        float dt = u.motion.y;
        float t = u.motion.x;
        int mode = int(u.contact.z);
        float amount = mass.read(id).x;
        float4 old = u.history.z>0 ? float4(0) : src.sample(lin,uv);
        float2 x = float2(px.x,0), y = float2(0,px.y);
        float4 avg = u.history.z>0 ? float4(0) : 0.25*(src.sample(lin,uv+x)+src.sample(lin,uv-x)+src.sample(lin,uv+y)+src.sample(lin,uv-y));
        if(mode==1) {
            // Shallow water with a damped wave, down-screen advection and drainage
            // through open stencil cells. Thickness and surface velocity persist.
            float2 d = (uv-u.contact.xy)*float2(1,1.25);
            float radius = length(d);
            float jet = u.motion.z * exp(-radius*radius*98.0);
            float ripple = noise(uv*90.0+float2(0,t*13.0));
            float flow = 0.4+noise(uv*float2(78,3))*1.4;
            float v = (old.y+0.78*(avg.x-old.x)+jet*(ripple-0.46)*0.17)*0.83;
            float2 p = uv - float2(d.x*jet*0.08, (0.0012+0.0038*old.x)*flow + d.y*jet*0.042)*dt;
            float carried = u.history.z>0 ? 0.0 : src.sample(lin,p).x;
            float h = mix(carried,avg.x,0.11)+v+jet*dt*0.046;
            h = max(0.0,h - dt*(0.0024+amount*0.016));
            float foam = max(old.z*0.90,jet*pow(ripple,4.0));
            dst.write(float4(min(h,1.0),v,foam,jet),id);
            return;
        }
        float blade = u.contact.y;
        float direction = u.contact.w;
        float cross = uv.x;
        float load = u.paint.w;
        float edge = noise(float2(cross*17.0,blade*6.0));
        float grit = noise(float2(cross*147.0,blade*12.0));
        float amplitude = 0.72+0.4*edge+0.15*grit;
        float radius = (0.010+0.022*sqrt(load))*amplitude;
        float lo = 0.03, hi = 0.97;
        if(mode==2) {
            lo = min(u.motion.w,u.contact.x);
            hi = max(u.motion.w,u.contact.x);
            blade = 0.937;
            radius = 0.025*amplitude;
            load = u.motion.z * smoothstep(0.70,0.76,u.contact.y);
        }
        // A rolling meniscus ahead of the blade. A little film stays behind
        // along the walls and in the fine grooves of the rubber.
        float centre = clamp(blade + direction*radius*0.52, radius*0.77,1.0-radius*0.77);
        float2 q = float2(max(0.0,max(lo-cross,cross-hi)), (uv.y-centre)*1.25+(edge-0.5)*0.009);
        float mound = sqrt(max(0.0,1.0-dot(q,q)/(radius*radius)))*sqrt(load)*amplitude;
        float ribs = noise(float2(cross*230.0,uv.y*3.0));
        float trail = mode==2 ? 0.0 : amount*(0.115+0.022*ribs);
        float speed = clamp(abs(blade-u.history.y)*25.0,0.0,1.0);
        float excess = mode==2 ? 0.0 : max(0.0, old.x-trail)*(0.06+0.44*smoothstep(0.44,0.5,abs(cross-0.5)));
        float height = trail + max(mound*(1.0+0.20*speed+u.motion.z*0.08),excess);
        float relax = mode==2 ? 1.0 : 0.75;
        height = mix(avg.x,height,relax);
        dst.write(float4(height,trail,mound,amount),id);
    }
    struct Pixel { float4 position [[position]]; float2 uv; };
    vertex Pixel sheet(uint i [[vertex_id]]) {
        float2 xy = float2((i<<1)&2,i&2);
        return {float4(xy*float2(2,-2)+float2(-1,1),0,1),xy};
    }
    fragment float4 shadeFluid(Pixel p [[stage_in]], texture2d<float> field [[texture(0)]], constant U &u [[buffer(0)]]) {
        float2 uv = p.uv;
        float4 f = field.sample(lin,uv);
        if (f.x < 0.0005 && f.z<0.001) return float4(0);
        float2 x = float2(1.0/field.get_width(),0), y = float2(0,1.0/field.get_height());
        float2 slope = float2(field.sample(lin,uv-x).x-field.sample(lin,uv+x).x,
                              field.sample(lin,uv-y).x-field.sample(lin,uv+y).x);
        bool water = u.contact.z == 1;
        float3 n = normalize(float3(slope*(water ? 8.0 : 5.0),1.0));
        float3 light = normalize(float3(-0.48,-0.67,0.94));
        float shine = pow(saturate(dot(n,normalize(light+float3(0,0,1)))),55.0);
        float3 r = reflect(float3(0,0,-1),n);
        float window = 1.0-smoothstep(0.04,0.11,abs(r.y+r.x*0.20+0.52));
        float fresnel = pow(1.0-abs(n.z),3.0);
        float spec = (shine*0.50 + window*0.36 + fresnel*0.28);
        if(water) {
            float opacity = saturate(0.23*f.x+spec*0.89+f.z*0.78+0.09*f.w);
            float3 hue = mix(float3(0.31,0.56,0.66),float3(0.98,1,1),saturate(spec*1.82+f.z+0.30*f.w));
            return float4(hue*opacity,opacity);
        }
        float strength = saturate(0.47*f.w+smoothstep(0.02,0.22,f.x-f.y));
        float3 hue = u.paint.rgb * (0.64+0.47*dot(n,light)) + spec;
        hue += 0.085*exp(-pow(abs(uv.y+uv.x*0.47-0.61)*5.0,2.0));
        hue += (hash(p.position.xy)-0.5)*0.017;
        return float4(saturate(hue)*strength,strength);
    }
    struct Drop { float4 position [[position]]; float size [[point_size]]; float opacity; };
    vertex Drop jet(uint i [[vertex_id]],constant U &u [[buffer(0)]]) {
        float id = float(i);
        float angle = hash(float2(id,8))*6.283185;
        float speed = 3.4+hash(float2(id,7))*4.0;
        float age = fract(u.motion.x*speed+hash(float2(id,2)));
        float rad = sqrt(hash(float2(id,3)));
        float2 flow = float2(cos(angle),0.8*sin(angle));
        float2 start = float2(u.motion.w,u.history.w);
        float2 end = u.contact.xy+flow*rad*0.119;
        float2 uv = mix(start,end,age);
        uv.y -= 0.034*age*(1.0-age);
        float sz = 1.6+rad*2.9;
        if (i>970) {
            uv = end+age*flow*rad*0.080;
            uv.y += age*(age*0.14-0.07);
            sz *= 1.0+age*0.65;
        }
        return {float4(uv*float2(2,-2)+float2(-1,1),0,1),sz,(1.0-age*0.66)*0.83};
    }
    fragment float4 droplet(Drop p [[stage_in]],float2 q [[point_coord]]) {
        float2 xy = q*2-1;
        float a = (1.0-smoothstep(0.58,1.0,length(xy)))*p.opacity;
        float gleam = 1.0-smoothstep(0.0,0.74,length(xy+0.34));
        return float4((float3(0.66,0.85,0.94)+gleam*0.34)*a,a);
    }
    """#
}
