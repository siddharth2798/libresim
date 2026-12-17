"""Wear and grime masks for the c208 interior atlas, and a second UV layer in metres (called by c208_interior_ao.py).

The baked atlas image carries three masks: R = ambient occlusion (the glTF occlusion input, read by Godot as the
material's AO), G = grime, B = edge wear. The game's cockpit detail shader reads G and B (aircraft/common/
cockpit_surface.gdshaderinc, CKPT_DETAIL; how strongly per material: aircraft.json cockpit.surface_detail).
  grime  soft dirt where little sky reaches (low AO) and in creases (AO below its surroundings), broken up by large,
         slow world-space noise, so a big flat panel never reads as one colour.
  wear   convex edges (a Cycles Bevel normal against the true normal, so it follows real geometry: armrest and seat
         edges, yoke horns, knob rims, switch guards), only where the edge is open (high AO), broken up by finer noise.
detail_uv() adds the UV layer "detail": the atlas UV divided by its texels-per-metre, so TEXCOORD_1 (Godot UV2) is in
metres and the tiling detail maps (c208_detail_maps.py) have the same size on every part. Same islands and orientation
as the atlas, so the tangents Godot builds from UV1 also hold for UV2.
"""
import bpy
import numpy as np

BEVEL_R = 0.012       # m: the edge band the wear mask finds (an atlas texel is about 7 mm)
EDGE_GAIN = 8.0
MOTTLE_SCALE = 2.5    # noise cycles a metre (blotches about 0.3 m)
BREAK_SCALE = 28.0    # wear break-up noise
SAMPLES = 24
CAVITY_PX = 10


def detail_uv(obs):
    """Adds UV layer "detail" (metres) to every object in `obs`; returns the atlas UV units per metre."""
    uv_area = area = 0.0
    for o in obs:
        me = o.data
        uv = me.uv_layers[0].data
        sc = abs(o.matrix_world.to_3x3().determinant()) ** (2.0 / 3.0)
        for p in me.polygons:
            area += p.area * sc
            pts = [uv[i].uv for i in p.loop_indices]
            for k in range(1, len(pts) - 1):
                a, b, c = pts[0], pts[k], pts[k + 1]
                uv_area += abs((b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])) * 0.5
    per_m = (uv_area / max(area, 1e-9)) ** 0.5
    for o in obs:
        me = o.data
        src = me.uv_layers[0]
        dst = me.uv_layers.new(name="detail")
        n = len(src.data) * 2
        buf = np.empty(n, dtype=np.float32)
        src.data.foreach_get("uv", buf)
        dst.data.foreach_set("uv", buf / per_m)
        me.uv_layers.active = src
        src.active_render = True
    print("DETAIL UV atlas units per metre %.4f" % per_m)
    return per_m


def _emit_tree(m):
    """Swap `m`'s surface for an emission of (edge, mottle, break-up); returns what to relink afterwards."""
    nt = m.node_tree
    out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
    old = out.inputs["Surface"].links[0].from_socket if out.inputs["Surface"].links else None
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    bev = nt.nodes.new("ShaderNodeBevel")
    bev.inputs["Radius"].default_value = BEVEL_R
    bev.samples = 8
    dot = nt.nodes.new("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    nt.links.new(bev.outputs["Normal"], dot.inputs[0])
    nt.links.new(geo.outputs["Normal"], dot.inputs[1])
    edge = nt.nodes.new("ShaderNodeMath")
    edge.operation = "SUBTRACT"
    edge.inputs[0].default_value = 1.0
    nt.links.new(dot.outputs["Value"], edge.inputs[1])
    noises = []
    for scale in (MOTTLE_SCALE, BREAK_SCALE):
        nz = nt.nodes.new("ShaderNodeTexNoise")
        nz.inputs["Scale"].default_value = scale
        nz.inputs["Detail"].default_value = 4.0
        nt.links.new(geo.outputs["Position"], nz.inputs["Vector"])
        noises.append(nz)
    comb = nt.nodes.new("ShaderNodeCombineColor")
    nt.links.new(edge.outputs["Value"], comb.inputs[0])
    nt.links.new(noises[0].outputs["Fac"], comb.inputs[1])
    nt.links.new(noises[1].outputs["Fac"], comb.inputs[2])
    em = nt.nodes.new("ShaderNodeEmission")
    nt.links.new(comb.outputs["Color"], em.inputs["Color"])
    nt.links.new(em.outputs["Emission"], out.inputs["Surface"])
    added = [geo, bev, dot, edge, comb, em] + noises
    return out, old, added


def _bake_inputs(obs, mats, size):
    sc = bpy.context.scene
    keep = sc.cycles.samples
    sc.cycles.samples = SAMPLES
    img = bpy.data.images.new("c208_interior_masks", size, size, alpha=False, float_buffer=True)
    undo = []
    for m in mats:
        out, old, added = _emit_tree(m)
        tex = m.node_tree.nodes.new("ShaderNodeTexImage")
        tex.image = img
        m.node_tree.nodes.active = tex
        undo.append((m, out, old, added + [tex]))
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.bake(type="EMIT", margin=6, margin_type="EXTEND", use_clear=True)
    px = np.empty(size * size * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    for m, out, old, added in undo:
        nt = m.node_tree
        for n in added:
            nt.nodes.remove(n)
        if old is not None:
            nt.links.new(old, out.inputs["Surface"])
        nt.nodes.active = nt.nodes["ao_bake"]
    bpy.data.images.remove(img)
    sc.cycles.samples = keep
    return [px[i::4].reshape(size, size) for i in range(3)]


def masks(obs, mats, ao, valid, soften):
    """(grime, wear) arrays like `ao` (the final AO, 0..1); `valid` marks baked texels; soften(x, mask, r) blurs
    inside the islands only."""
    size = ao.shape[0]
    edge, mottle, brk = _bake_inputs(obs, mats, size)
    edge = np.clip(soften(edge, valid, 1) * EDGE_GAIN, 0.0, 1.0)
    smooth = soften(ao, valid, 3)  # the bake's grain would read as dirt speckle
    cavity = np.clip((soften(ao, valid, CAVITY_PX) - smooth) * 4.0, 0.0, 1.0)
    grime = 0.55 * (1.0 - smooth) ** 1.4 + 0.6 * cavity + 0.45 * (mottle - 0.5) + 0.15
    open_ = np.clip((smooth - 0.45) / 0.3, 0.0, 1.0)
    wear = edge * open_ * np.clip((brk - 0.3) * 2.2, 0.0, 1.0)
    grime, wear = np.clip(grime, 0.0, 1.0) * valid, np.clip(wear, 0.0, 1.0) * valid
    print("MASKS grime mean %.3f wear mean %.3f (baked texels)" % (
        float(grime.sum() / max(valid.sum(), 1)), float(wear.sum() / max(valid.sum(), 1))))
    return grime, wear
