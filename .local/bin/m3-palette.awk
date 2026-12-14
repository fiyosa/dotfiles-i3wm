# m3-palette.awk — Material 3 style palette from one seed colour.
#
# POSIX awk only; no Matugen/Rust. Prints "role<TAB>#rrggbb" lines:
#
#   awk -v src='#6750a4' -v mode=dark -v variant=fidelity -f m3-palette.awk
#
# `mode` is dark or light, `variant` only tweaks the chroma multiplier
# (fidelity/content/tonal-spot/smart = 1.0, vibrant = 1.4, neutral = 0.3,
# monochrome = 0, expressive = 1.15, rainbow/fruit-salad = 1.25).
function hd(c) { return index("0123456789abcdef", tolower(c)) - 1 }
function parse(hex,   h) {
    sub(/^#/, "", hex)
    R = hd(substr(hex,1,1))*16 + hd(substr(hex,2,1))
    G = hd(substr(hex,3,1))*16 + hd(substr(hex,4,1))
    B = hd(substr(hex,5,1))*16 + hd(substr(hex,6,1))
}
function lin(u) { return u <= 0.04045 ? u/12.92 : ((u+0.055)/1.055)^2.4 }
function enc(u) { return u <= 0.0031308 ? 12.92*u : 1.055*(u^(1/2.4)) - 0.055 }
function f(t) { return t > 0.008856451679 ? t^(1/3) : (7.787037037*t + 16/116) }
function finv(t) { return t > 0.206896552 ? t*t*t : (t - 16/116)/7.787037037 }
function lab2lin(L, C, H,   a,b,fy,fx,fz,xr,yr,zr,X,Y,Z) {
    a = C*cos(H); b = C*sin(H)
    fy = (L+16)/116; fx = fy + a/500; fz = fy - b/200
    xr = finv(fx); yr = finv(fy); zr = finv(fz)
    X = 0.95047*xr; Y = 1.0*yr; Z = 1.08883*zr
    XR = 3.2404542*X - 1.5371385*Y - 0.4985314*Z
    YG = -0.9692660*X + 1.8760108*Y + 0.0415560*Z
    ZB = 0.0556434*X - 0.2040259*Y + 1.0572252*Z
}
function gamut(eps) {
    return XR >= -eps && XR <= 1+eps && YG >= -eps && YG <= 1+eps && ZB >= -eps && ZB <= 1+eps
}
function clamp8(v) {
    v = int(v + 0.5)
    if (v < 0) v = 0
    if (v > 255) v = 255
    return v
}
function tone_hex(L, C, H,   i,r,g,b) {
    if (L <= 0.0001) return "#000000"
    if (L >= 99.9999) return "#ffffff"
    lab2lin(L, C, H)
    i = 0
    while (!gamut(0.0005) && i < 80) { C *= 0.92; lab2lin(L, C, H); i++ }
    r = clamp8(enc(XR)*255); g = clamp8(enc(YG)*255); b = clamp8(enc(ZB)*255)
    return sprintf("#%02x%02x%02x", r, g, b)
}
function mk(name, L, C, H) { printf "%s\t%s\n", name, tone_hex(L, C, H) }
BEGIN {
    parse(src)
    lr = lin(R/255); lg = lin(G/255); lb = lin(B/255)
    X = 0.4124564*lr + 0.3575761*lg + 0.1804375*lb
    Y = 0.2126729*lr + 0.7151522*lg + 0.0721750*lb
    Z = 0.0193339*lr + 0.1191920*lg + 0.9503041*lb
    xr = X/0.95047; yr = Y; zr = Z/1.08883
    a0 = 500*(f(xr) - f(yr))
    b0 = 200*(f(yr) - f(zr))
    C0 = sqrt(a0*a0 + b0*b0)
    H0 = (C0 > 0.5) ? atan2(b0, a0) : 0

    base = C0
    if (base < 12) base = 12
    if (base > 64) base = 64

    m = 1.0
    if (variant == "monochrome")      m = 0.0
    else if (variant == "neutral")    m = 0.30
    else if (variant == "vibrant")    m = 1.40
    else if (variant == "expressive") m = 1.15
    else if (variant == "rainbow")    m = 1.25
    else if (variant == "fruit-salad") m = 1.25

    C1 = base * m
    if (C1 > 64) C1 = 64
    C2 = C1 * 0.42
    C3 = C1 * 0.65
    CE = 58 * (m > 0 ? m : 1)
    if (CE > 64) CE = 64
    CN = C1 * 0.10
    if (CN > 6) CN = 6
    if (CN < 1.5) CN = 1.5

    H1 = H0
    H2 = H0
    H3 = H0 + 1.047197551
    if (variant == "rainbow") H3 = H0 + 2.094395102
    HE = 0.44

    if (mode == "light") {
        mk("primary", 40, C1, H1)
        mk("on_primary", 100, 0, H1)
        mk("primary_container", 90, C1*0.62, H1)
        mk("on_primary_container", 10, C1*0.50, H1)
        mk("primary_fixed", 90, C1*0.62, H1)
        mk("primary_fixed_dim", 80, C1*0.80, H1)
        mk("on_primary_fixed", 10, C1*0.50, H1)
        mk("on_primary_fixed_variant", 30, C1*0.62, H1)

        mk("secondary", 40, C2, H2)
        mk("on_secondary", 100, 0, H2)
        mk("secondary_container", 90, C2*0.90, H2)
        mk("on_secondary_container", 10, C2*0.50, H2)
        mk("secondary_fixed", 90, C2*0.90, H2)
        mk("secondary_fixed_dim", 80, C2*1.00, H2)
        mk("on_secondary_fixed", 10, C2*0.50, H2)
        mk("on_secondary_fixed_variant", 30, C2*0.90, H2)

        mk("tertiary", 40, C3, H3)
        mk("on_tertiary", 100, 0, H3)
        mk("tertiary_container", 90, C3*0.90, H3)
        mk("on_tertiary_container", 10, C3*0.50, H3)
        mk("tertiary_fixed", 90, C3*0.90, H3)
        mk("tertiary_fixed_dim", 80, C3*1.00, H3)
        mk("on_tertiary_fixed", 10, C3*0.50, H3)
        mk("on_tertiary_fixed_variant", 30, C3*0.90, H3)

        mk("error", 40, CE, HE)
        mk("on_error", 100, 0, HE)
        mk("error_container", 90, CE*0.62, HE)
        mk("on_error_container", 10, CE*0.50, HE)

        mk("surface", 98, CN, H0)
        mk("on_surface", 10, CN, H0)
        mk("surface_variant", 90, CN*1.2, H0)
        mk("on_surface_variant", 30, CN*1.2, H0)
        mk("surface_dim", 87, CN, H0)
        mk("surface_bright", 98, CN, H0)
        mk("surface_container_lowest", 100, CN, H0)
        mk("surface_container_low", 96, CN, H0)
        mk("surface_container", 94, CN, H0)
        mk("surface_container_high", 92, CN, H0)
        mk("surface_container_highest", 90, CN, H0)
        mk("outline", 50, CN*1.6, H0)
        mk("outline_variant", 80, CN*1.3, H0)
        mk("inverse_surface", 20, CN, H0)
        mk("inverse_on_surface", 95, CN, H0)
        mk("inverse_primary", 80, C1, H1)
        mk("shadow", 0, 0, H0)
        mk("scrim", 0, 0, H0)
    } else {
        mk("primary", 80, C1, H1)
        mk("on_primary", 20, C1*0.50, H1)
        mk("primary_container", 30, C1*0.62, H1)
        mk("on_primary_container", 90, C1*0.30, H1)
        mk("primary_fixed", 90, C1*0.62, H1)
        mk("primary_fixed_dim", 80, C1*0.80, H1)
        mk("on_primary_fixed", 10, C1*0.50, H1)
        mk("on_primary_fixed_variant", 30, C1*0.62, H1)

        mk("secondary", 80, C2, H2)
        mk("on_secondary", 20, C2*0.50, H2)
        mk("secondary_container", 30, C2*0.90, H2)
        mk("on_secondary_container", 90, C2*0.45, H2)
        mk("secondary_fixed", 90, C2*0.90, H2)
        mk("secondary_fixed_dim", 80, C2*1.00, H2)
        mk("on_secondary_fixed", 10, C2*0.50, H2)
        mk("on_secondary_fixed_variant", 30, C2*0.90, H2)

        mk("tertiary", 80, C3, H3)
        mk("on_tertiary", 20, C3*0.50, H3)
        mk("tertiary_container", 30, C3*0.90, H3)
        mk("on_tertiary_container", 90, C3*0.45, H3)
        mk("tertiary_fixed", 90, C3*0.90, H3)
        mk("tertiary_fixed_dim", 80, C3*1.00, H3)
        mk("on_tertiary_fixed", 10, C3*0.50, H3)
        mk("on_tertiary_fixed_variant", 30, C3*0.90, H3)

        mk("error", 80, CE, HE)
        mk("on_error", 20, CE*0.50, HE)
        mk("error_container", 30, CE*0.62, HE)
        mk("on_error_container", 90, CE*0.30, HE)

        mk("surface", 6, CN, H0)
        mk("on_surface", 90, CN, H0)
        mk("surface_variant", 30, CN*1.2, H0)
        mk("on_surface_variant", 80, CN*1.2, H0)
        mk("surface_dim", 6, CN, H0)
        mk("surface_bright", 24, CN, H0)
        mk("surface_container_lowest", 4, CN, H0)
        mk("surface_container_low", 10, CN, H0)
        mk("surface_container", 12, CN, H0)
        mk("surface_container_high", 17, CN, H0)
        mk("surface_container_highest", 22, CN, H0)
        mk("outline", 60, CN*1.6, H0)
        mk("outline_variant", 30, CN*1.3, H0)
        mk("inverse_surface", 90, CN, H0)
        mk("inverse_on_surface", 20, CN, H0)
        mk("inverse_primary", 40, C1, H1)
        mk("shadow", 0, 0, H0)
        mk("scrim", 0, 0, H0)
    }
}
