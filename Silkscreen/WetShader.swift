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
                            constant U &u [[buffer(0)]], constant float *profile [[buffer(1)]],
                            uint2 id [[thread_position_in_grid]]) {
            float2 px = 1.0/float2(dst.get_width(),dst.get_height());
            float2 uv = (float2(id)+0.5)*px;
            float dt = u.motion.y;
            float t = u.motion.x;
            int mode = int(u.contact.z);
            float amount = mass.read(id).x;
            bool clear = u.history.z > 0.0;
            float4 old = clear ? float4(0) : src.sample(lin,uv);
            float2 x = float2(px.x,0), y = float2(0,px.y);
            if(mode==1) {
                // Sweep the moving impact over the last sample interval, then carry
                // water and bubbles down the screen. Empty space above the top rail
                // supplies no water. Clamping here would create an endless source.
                float2 aspect = float2(1.0,1.25);
                float2 sweep = (u.contact.xy-u.history.xy)*aspect;
                float2 d = (uv-u.history.xy)*aspect;
                float along = saturate(dot(d,sweep)/max(0.000001,dot(sweep,sweep)));
                float2 delta = d - along*sweep;
                float r2 = dot(delta,delta);
                float impact = u.motion.z*exp(-r2*550.0);
                float fan = u.motion.z*exp(-r2*110.0);
                float channel = noise(float2(uv.x*83.0,uv.y*4.7));
                float ripple = noise(uv*float2(76.0,104.0)-float2(0.0,t*37.0));
                float fall = (0.012+0.023*old.y+0.006*old.x)*(0.76+0.48*channel);
                float2 carry = float2((channel-0.5)*0.0022,fall);
                carry += delta*fan*float2(0.31,0.16);
                float2 origin = uv-carry*dt;
                bool dry = clear || origin.x<0.0 || origin.x>1.0 || origin.y<0.0 || origin.y>1.0;
                float4 incoming = dry ? float4(0) : src.sample(lin,origin);
                float lateral = dry ? 0.0 : 0.5*(src.sample(lin,origin-x).x+src.sample(lin,origin+x).x);
                float h = mix(incoming.x,lateral,0.18);
                float injected = impact*0.47 + fan*(0.036+0.095*ripple);
                // The free film accelerates after impact. Open holes drain more
                // quickly and the dissipating tail falls below visibility in <1 s.
                h = max(0.0,h*(1.0-0.035*dt) + dt*(injected-0.006-0.036*amount));
                float speed = h>0.002 ? saturate(incoming.y+0.060*dt)*(1.0-impact) : 0.0;
                float foam = max(incoming.z*(1.0-0.16*dt),fan*pow(ripple,3.0));
                dst.write(float4(min(h,1.0),speed,foam,impact),id);
                return;
            }

            float blade = u.contact.y;
            float direction = u.contact.w;
            float cross = uv.x;
            float lane = saturate(profile[id.x]);
            float load = lane;
            if(mode==3) {
                // Stop the crest at the exact edge of each scraped column. An
                // offset coater leaves the missed end of the bead where it was.
                blade = lane;
                load = 0.21 + 0.79*lane;
            } else if(mode==2) {
                blade = 0.935;
                direction = 0.0;
            }
            if(load<=0.0 && amount<=0.0) {
                dst.write(float4(0),id);
                return;
            }
            float edge = noise(float2(cross*17.0,blade*6.0));
            float grit = noise(float2(cross*147.0,blade*12.0));
            float amplitude = 0.72+0.4*edge+0.15*grit;
            float radius = (mode==2 ? 0.026 : 0.010+0.022*sqrt(load))*amplitude;
            if(mode==2) radius *= sqrt(load);
            float centre = clamp(blade + direction*radius*0.52, radius*0.82,1.0-radius*0.82);
            // The blade catches the line on its way up, without teleporting
            // a placed bead back to the near rail at the start of the flood.
            if(mode==4 && direction<0.0) centre=min(centre,0.935);
            float q = ((uv.y-centre)*1.25+(edge-0.5)*0.009)/max(radius,0.0001);
            float mound = sqrt(max(0.0,1.0-q*q))*sqrt(load)*amplitude;
            // A return pass can cross already coated mesh. Only the actual
            // trough lip carries this smaller secondary meniscus.
            if(mode==3 && abs(cross-u.contact.x)<0.515 && abs(blade-u.contact.y)>0.018) {
                float lip = clamp(u.contact.y-0.006,0.010,0.990);
                float rim = (uv.y-lip+(edge-0.5)*0.003)/0.009;
                mound = max(mound,sqrt(max(0.0,1.0-rim*rim))*0.31*amplitude);
            }
            float ribs = noise(float2(cross*230.0,uv.y*3.0));
            float trail = mode==2 ? 0.0 : amount*(0.115+0.022*ribs);
            float speed = saturate(abs(u.contact.y-u.history.y)*25.0);
            if(mode==3 && abs(blade-u.contact.y)>0.004) speed=0.0;
            float excess = mode==2 ? 0.0 : max(0.0,old.x-trail)*0.085;
            float height = trail + max(mound*(1.0+0.20*speed+u.motion.z*0.08),excess);
            if(!clear && mode!=2) {
                float avg = 0.25*(src.sample(lin,uv+x).x+src.sample(lin,uv-x).x+
                                  src.sample(lin,uv+y).x+src.sample(lin,uv-y).x);
                height = mix(avg,height,0.82);
            }
            dst.write(float4(height,trail,mound,amount),id);
        }
        struct Pixel { float4 position [[position]]; float2 uv; };
        vertex Pixel sheet(uint i [[vertex_id]]) {
            float2 xy = float2((i<<1)&2,i&2);
            return {float4(xy*float2(2,-2)+float2(-1,1),0,1),xy};
        }
        // A continuous refractive core connects the mouth to the impact, even
        // when the display is wide enough to resolve individual atomised droplets.
        float4 hoseStream(float2 uv, constant U &u) {
            float2 start = float2(u.motion.w,u.history.w);
            float2 aspect = float2(1.0,1.25);
            float2 axis = (u.contact.xy-start)*aspect;
            float2 positionDelta = (uv-start)*aspect;
            float length2 = max(0.000001,dot(axis,axis));
            float a = dot(positionDelta,axis)/length2;
            if(a<0.0 || a>1.0) return float4(0);
            float off = dot(positionDelta,float2(-axis.y,axis.x))*rsqrt(length2);
            float width = 0.008+0.019*a*a;
            if(abs(off)>width*1.65) return float4(0);
            float phase = a*10.0-u.motion.x*79.0;
            float rib = noise(float2(off*343.0,phase));
            float f = off/width + (rib-0.5)*0.31;
            float glint = 1.0-smoothstep(0.05,0.30,abs(f+0.42));
            float rim = 1.0-smoothstep(0.03,0.19,abs(abs(f)-0.82));
            float alpha = (1.0-smoothstep(0.74,1.23,abs(f)))*(0.51+0.38*rib);
            float3 hue = mix(float3(0.46,0.73,0.81),float3(0.86,0.98,1.0),rib);
            hue = saturate(hue+glint*0.38+rim*0.21);
            return float4(hue*alpha,alpha);
        }
        fragment float4 shadeFluid(Pixel p [[stage_in]], texture2d<float> field [[texture(0)]], constant U &u [[buffer(0)]]) {
            float2 uv = p.uv;
            float4 f = field.sample(lin,uv);
            bool water = u.contact.z == 1;
            float4 ray = water && u.motion.z>0.0 ? hoseStream(uv,u) : float4(0);
            if (f.x < 0.0005 && f.z<0.001) return ray;
            float2 x = float2(1.0/field.get_width(),0), y = float2(0,1.0/field.get_height());
            float2 slope = float2(field.sample(lin,uv-x).x-field.sample(lin,uv+x).x,
                                  field.sample(lin,uv-y).x-field.sample(lin,uv+y).x);
            float3 n = normalize(float3(slope*(water ? 8.0 : 5.0),1.0));
            float3 light = normalize(float3(-0.48,-0.67,0.94));
            float shine = pow(saturate(dot(n,normalize(light+float3(0,0,1)))),55.0);
            float3 r = reflect(float3(0,0,-1),n);
            float window = 1.0-smoothstep(0.04,0.11,abs(r.y+r.x*0.20+0.52));
            float fresnel = pow(1.0-abs(n.z),3.0);
            float spec = (shine*0.50 + window*0.36 + fresnel*0.28);
            if(water) {
                float film = smoothstep(0.003,0.071,f.x);
                float opacity = saturate(0.25*f.x+spec*film*0.94+f.z*0.77+0.34*f.w);
                float3 hue = mix(float3(0.28,0.56,0.68),float3(0.98,1,1),
                                 saturate(spec*1.94+f.z+0.56*f.w));
                return ray+(1.0-ray.a)*float4(hue*opacity,opacity);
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
            float speed = 8.3+hash(float2(id,7))*7.1;
            float age = fract(u.motion.x*speed+hash(float2(id,2)));
            float rad = sqrt(hash(float2(id,3)));
            float2 flow = float2(cos(angle),0.8*sin(angle));
            float2 start = float2(u.motion.w,u.history.w);
            float2 uv = mix(start,u.contact.xy,age)+flow*rad*(0.007+0.030*age*age);
            float sz = 1.2+rad*1.4;
            float opacity = 0.32+0.37*rad;
            if (i>310) {
                age = fract(u.motion.x*speed*0.41+hash(float2(id,1)));
                float2 origin = mix(u.contact.xy,u.history.xy,age*0.7);
                uv = origin+flow*rad*(0.008+age*0.16);
                uv.y += age*(age*0.143-0.084);
                sz = 1.3+pow(hash(float2(id,5)),3.0)*5.6;
                opacity = (1.0-age*age)*0.83;
            }
            return {float4(uv*float2(2,-2)+float2(-1,1),0,1),sz,opacity};
        }
        fragment float4 droplet(Drop p [[stage_in]],float2 q [[point_coord]]) {
            float2 xy = q*2-1;
            float a = (1.0-smoothstep(0.58,1.0,length(xy)))*p.opacity;
            float gleam = 1.0-smoothstep(0.0,0.74,length(xy+0.34));
            return float4((float3(0.66,0.85,0.94)+gleam*0.34)*a,a);
        }
        """#
}
