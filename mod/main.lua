-- parts.hide : hide individual accessories (ears / tail / ribbons / shoe frills) one by one.
-- v0.3.0 : real geometry removal driven by an offline triangle mask.
--   * the two accessory layers (mesh_clothtrans / mesh_clothtrans01) are read once,
--     the triangles whose dominant bone belongs to a hidden group are dropped, and
--     the result becomes a runtime Mesh assigned to the renderer.
--   * the triangle sets are precomputed offline from the dumped vertex/weight data
--     and shipped as mask_l1.txt / mask_l2.txt, so the game side never has to touch
--     bone weights and the cut is perfectly stable (same triangles every time).
--   * bones, bindposes and every transform stay untouched: gpu skinning and magica
--     cloth keep working and there is no per-frame cost.
local mod = { manages_status = true }
local bridge = require('bridge')
local input = require('input')
local hotkey = require('hotkey')
local editor_code = require('ray_math')..require('grouping')..require('names_zh')..require('mesh_access')..require('universal')..require('gpu')..require('editor')
local editor_key, editor_revision, gpu_report_written

local OPTION_KEYS = {'all','ribbon_arm','midribbon','ribbon_h','ribbon_defg','ribbon_bc','ribbon_a','shoes','foot_deco','ears_top','ears_side','hairback','hairfront','tail','neck_deco','head_deco','waist_hips','waist_low','waist_breast','shoulder_deco','ears','waist_deco','waist_lowback','waist_spine'}
local function options(ctx)
 local cfg={}
 for _,key in ipairs(OPTION_KEYS)do
  local v=ctx.setting(key,'false'):lower();cfg[key]=(v=='1'or v=='true'or v=='yes'or v=='on'or v=='开'or v=='是')
 end
 if cfg.ears then cfg.ears_top=true;cfg.ears_side=true end
 if cfg.waist_deco then cfg.waist_hips=true;cfg.waist_low=true;cfg.waist_breast=true end
 if cfg.waist_lowback or cfg.waist_spine then cfg.waist_low=true end
 cfg.refresh_hz=math.max(5,math.min(60,ctx.setting('editor_refresh',30)))
 cfg.mode=ctx.setting('mode','rebuild')=='buffer'and 'buffer'or 'rebuild'
 local args={'{'};for _,key in ipairs(OPTION_KEYS)do args[#args+1]=key..'='..tostring(cfg[key])..',' end;args[#args+1]='mode="'..cfg.mode..'",refresh_hz='..cfg.refresh_hz..'}';return table.concat(args)
end

local lib = [==[
local P = {}
local U = CS.UnityEngine
local S = CS.System
local MASK_L1, MASK_L2 = 'mesh_clothtrans', 'mesh_clothtrans01'
local MASK_TEXT = { mesh_clothtrans=[===[#tri 22942
ribbon_arm 18280-19383
midribbon 7633-7800,8493-8528,17723-17914,20209-20328,21560-21679
ribbon_h 705-888,1629-1824,2707-2918,7981-8492
ribbon_defg 3159-3230,4467-4682,6346-6561,7113-7380,21096-21167
ribbon_bc 2229-2380,3638-3651,3981-4206,5517-5530,5860-6085,11125-12070,20968-21095,21714-21791,22012-22023,22264-22275
ribbon_a 601-704,1957-2228,10657-11124
shoes 8705-9856,17675-17706,22634-22941
foot_deco 3554-3637,3668-3751,4207-4466,5433-5516,5547-5630,6086-6345
ears_top 2919-2936,2967-3158,8529-8704,12275-13366,17915-17916,20729-20736,21168-21171,21244-21247
ears_side 0-238,3327-3472,5206-5351,13367-16170,17917-18155,19897-20208,21248-21559
hairback 1269-1628,2381-2444,3652-3667,3752-3980,4683-5109,5531-5546,5631-5859,6562-6907,7032-7112,9857-10656,20329-20664,20784-20967,21792-22011,22024-22263,22276-22443
hairfront 6908-7031,18156-18279
tail 16171-16184
neck_deco 239-600,2937-2966,7381-7632,17707-17722,21172-21243,22444-22633
head_deco 889-1268,1825-1956,3231-3326,3473-3553,5110-5205,5352-5432
waist_hips 2474-2500,16979-16990,17027-17338,17375-17674,19413-19439,21680-21713
waist_low 2445-2473,2501-2706,7801-7980,16991-17026,17339-17374,19384-19412,19440-19645
waist_breast 12071-12274,19646-19896,20737-20783
shoulder_deco 16185-16978,20665-20728
]===], mesh_clothtrans01=[===[#tri 3294
ribbon_arm 
midribbon 
ribbon_h 
ribbon_defg 2958-3293
ribbon_bc 
ribbon_a 
shoes 
foot_deco 
ears_top 
ears_side 
hairback 
hairfront 
tail 2-549
neck_deco 
head_deco 0-1,550-2957
waist_hips 
waist_low 
waist_breast 
shoulder_deco 
]===] }
local MARKER_PREFIX = 'azlua_pm_'
local ORIG_PREFIX = 'azlua_orig_'
local CUT_PREFIX = 'azlua_cut_'
local PROGRESS_PREFIX = 'azlua_pg_'
local MASKS = { mesh_clothtrans = MASK_L1, mesh_clothtrans01 = MASK_L2 }
-- Configuration arrives from ctx.setting; masks are embedded, so no absolute paths or disk reads.

-- group names must match the identifiers used in mask_l1.txt / mask_l2.txt
local GROUPS = {
    'ribbon_arm', 'midribbon', 'ribbon_h', 'ribbon_defg', 'ribbon_bc', 'ribbon_a',
    'shoes', 'foot_deco', 'ears_top', 'ears_side', 'hairback', 'hairfront',
    'tail', 'neck_deco', 'head_deco', 'waist_hips', 'waist_low',
    'waist_breast', 'shoulder_deco',
}

local LAYERS = { 'mesh_clothtrans', 'mesh_clothtrans01' }

local function sig_of(cfg)
    local parts = {}
    if cfg.all then parts[#parts + 1] = 'all' end
    for i = 1, #GROUPS do
        local g = GROUPS[i]
        if cfg[g] then parts[#parts + 1] = g end
    end
    if #parts == 0 then return 'off' end
    return table.concat(parts, '+')
end

local function root()
    local ok, em = pcall(function()
        return CS.Lens.Gameplay.Modules.BigWorld.EntityManager.ControllingHeroEntity.entity
    end)
    if not ok or em == nil then return nil end
    local ok2, m = pcall(function() return em.model end)
    if not ok2 then return nil end
    return m
end

local function smr_list(model)
    local ok, arr = pcall(function()
        return model:GetComponentsInChildren(typeof(U.SkinnedMeshRenderer), true)
    end)
    if not ok then return nil end
    return arr
end

local function all_tr(model)
    local ok, arr = pcall(function()
        return model:GetComponentsInChildren(typeof(U.Transform), true)
    end)
    if not ok then return nil end
    return arr
end

local function is_ours(name)
    if type(name) ~= 'string' then return false end
    if name:sub(1, #MARKER_PREFIX) == MARKER_PREFIX then return true end
    if name:sub(1, #ORIG_PREFIX) == ORIG_PREFIX then return true end
    if name:sub(1, #CUT_PREFIX) == CUT_PREFIX then return true end
    return false
end

local function find_named(model, name)
    local arr = all_tr(model)
    if arr == nil then return nil end
    for i = 0, arr.Length - 1 do
        local t = arr[i]
        local n = nil
        pcall(function() n = t.name end)
        if n == name then return t end
    end
    return nil
end

local function holder(model, name, with_filter)
    local t = find_named(model, name)
    if t ~= nil then return t end
    local ok, g = pcall(function() return U.GameObject(name) end)
    if not ok or g == nil then return nil end
    pcall(function() g.transform:SetParent(model.transform, false) end)
    pcall(function() g:SetActive(false) end)
    if with_filter then pcall(function() g:AddComponent(typeof(U.MeshFilter)) end) end
    return g.transform
end

local function meshfilter_of(t)
    if t == nil then return nil end
    local ok, mf = pcall(function() return t:GetComponent(typeof(U.MeshFilter)) end)
    if not ok then return nil end
    return mf
end

local function mesh_name(m)
    local n = ''
    if m == nil then return n end
    pcall(function() n = tostring(m.name) end)
    return n
end

local function is_cut(m)
    return mesh_name(m):sub(1, #CUT_PREFIX) == CUT_PREFIX
end

local OWN = {}
local function set_mesh(rr, mesh)
    local r = OWN[rr]
    if not is_cut(mesh) then
        if r and r.appliedMesh ~= nil then
            if rr.sharedMesh == r.appliedMesh then rr.sharedMesh = r.originalMesh end
            r.appliedMesh = nil
        end
        return
    end
    if not r then r = {}; OWN[rr] = r end
    if r.appliedMesh == nil or rr.sharedMesh ~= r.appliedMesh then r.originalMesh = rr.sharedMesh end
    rr.sharedMesh = mesh; r.appliedMesh = mesh
end
local function set_off(rr, value)
    local r = OWN[rr]
    if not value then
        if r and r.appliedOff ~= nil then
            if rr.forceRenderingOff == r.appliedOff then rr.forceRenderingOff = r.originalOff end
            r.appliedOff = nil
        end
        return
    end
    if not r then r = {}; OWN[rr] = r end
    if r.appliedOff == nil or rr.forceRenderingOff ~= r.appliedOff then r.originalOff = rr.forceRenderingOff end
    rr.forceRenderingOff = true; r.appliedOff = true
end

-- last-resort recovery: the untouched mesh asset is still resident in memory,
-- only the renderer points somewhere else. Find it by name so a poisoned
-- session heals itself instead of demanding a costume change.
local function find_source_mesh(layer, expect_vc)
    local ok, arr = pcall(function() return U.Resources.FindObjectsOfTypeAll(typeof(U.Mesh)) end)
    if not ok or arr == nil then return nil end
    local best, bestv = nil, -1
    local fallback, fallbackv = nil, -1
    for i = 0, arr.Length - 1 do
        local m = arr[i]
        local n, vc = nil, 0
        pcall(function() n = tostring(m.name); vc = m.vertexCount end)
        if n == layer and not is_cut(m) then
            if expect_vc ~= nil and vc == expect_vc then
                if vc > bestv then best, bestv = m, vc end
            elseif vc > fallbackv then
                fallback, fallbackv = m, vc
            end
        end
    end
    return best or fallback
end

-- The stored copy is the only trustworthy source of the untouched mesh: after a
-- session reload the renderer may already be wearing one of our cut meshes, and
-- that must never be mistaken for the original.
local function get_orig(model, layer, cur)
    local t = holder(model, ORIG_PREFIX .. layer, true)
    if t == nil then return cur end
    local mf = meshfilter_of(t)
    if mf == nil then return cur end
    local ok, m = pcall(function() return mf.sharedMesh end)
    if ok and m ~= nil and not is_cut(m) then return m end
    local src = nil
    if not is_cut(cur) then
        src = cur
    else
        local evc = nil
        pcall(function() evc = cur.vertexCount end)
        src = find_source_mesh(layer, evc)
    end
    if src == nil then return cur end
    pcall(function() mf.sharedMesh = src end)
    return src
end

local function new_byte_array(n)
    return S.Array.CreateInstance(typeof(S.Byte), n)
end

local function buffer_bytes(buf)
    if buf == nil then return nil, 0 end
    local n = buf.count * buf.stride
    if n <= 0 then return nil, 0 end
    local arr = new_byte_array(n)
    local ok = pcall(function() buf:GetData(arr) end)
    if not ok then return nil, n end
    return arr, n
end

local function block_copy_float(bytes, nbytes)
    local n = math.floor(nbytes / 4)
    if n <= 0 then return nil end
    local out = S.Array.CreateInstance(typeof(S.Single), n)
    local ok = pcall(function() S.Buffer.BlockCopy(bytes, 0, out, 0, n * 4) end)
    if not ok then return nil end
    return out
end

local function block_copy_ushort(bytes, nbytes)
    local n = math.floor(nbytes / 2)
    if n <= 0 then return nil end
    local out = S.Array.CreateInstance(typeof(S.UInt16), n)
    local ok = pcall(function() S.Buffer.BlockCopy(bytes, 0, out, 0, n * 2) end)
    if not ok then return nil end
    return out
end

-- half float (IEEE 754 binary16) -> number
local function half2f(h)
    h = h % 65536
    local sign = 1
    if h >= 32768 then sign = -1; h = h - 32768 end
    local e = math.floor(h / 1024)
    local m = h % 1024
    if e == 0 then
        if m == 0 then return sign * 0.0 end
        return sign * m * 2 ^ -24
    elseif e == 31 then
        if m == 0 then return sign * math.huge end
        return 0.0
    end
    return sign * (1 + m / 1024) * 2 ^ (e - 15)
end

local function new_list(t)
    return CS.System.Collections.Generic.List(t)()
end

local function list_at(list, i)
    local v = list[i]
    if v ~= nil then return v end
    local ok, r = pcall(function() return list:get_Item(i) end)
    if ok then return r end
    return nil
end

-- ---------------------------------------------------------------------------
-- mask files: "#tri N" then "group a-b,c-d,..." with triangle index ranges
-- ---------------------------------------------------------------------------
local MASK_CACHE = {}

local function load_mask(path)
    if MASK_CACHE[path] ~= nil then return MASK_CACHE[path] end
    local txt = MASK_TEXT[path]
    if txt == nil then MASK_CACHE[path] = false; return false end
    local ntri = nil
    local map = {}
    for line in txt:gmatch('[^\r\n]+') do
        local n = line:match('^#%s*tri%s*(%d+)')
        if n ~= nil then
            ntri = tonumber(n)
        else
            local g, rest = line:match('^([%w_]+)%s*(.*)$')
            if g ~= nil and ntri ~= nil then
                local set = {}
                for a, b in (rest or ''):gmatch('(%d+)%-(%d+)') do
                    local s, e = tonumber(a), tonumber(b)
                    if s ~= nil and e ~= nil then
                        for t = s, e do set[t] = true end
                    end
                end
                map[g] = set
            end
        end
    end
    local m = { ntri = ntri, groups = map }
    MASK_CACHE[path] = m
    return m
end

local function build_cut(rr, mesh, drop, ntri, allow_empty)
    local tc = U.Time.realtimeSinceStartup
    local function lap()
        local now = U.Time.realtimeSinceStartup
        local d = math.floor((now - tc) * 1000)
        tc = now
        return d
    end
    local vcount = mesh.vertexCount
    if vcount <= 0 then return nil, 'no_verts' end
    if is_cut(mesh) then return nil, 'stale_source' end

    -- validate the topology before touching the vertex streams: a stale cut
    -- mesh from an earlier session would otherwise cost hundreds of ms only to
    -- be rejected afterwards.
    local oki, ib0 = pcall(function() return mesh:GetIndexBuffer(0) end)
    if not oki or ib0 == nil then return nil, 'no_indexbuffer' end
    local nti = math.floor(ib0.count / 3)
    if ntri ~= nil and ntri ~= nti then
        return nil, ('tri_mismatch %d~=%d'):format(nti, ntri)
    end

    -- the layers are imported without Read/Write, so mesh.vertices and friends
    -- come back empty; only the raw vertex buffers are readable.
    local verts = S.Array.CreateInstance(typeof(U.Vector3), vcount)
    local normals = S.Array.CreateInstance(typeof(U.Vector3), vcount)
    local tangents = S.Array.CreateInstance(typeof(U.Vector4), vcount)
    local uvs = S.Array.CreateInstance(typeof(U.Vector2), vcount)

    local ok0, vb0 = pcall(function() return mesh:GetVertexBuffer(0) end)
    if not ok0 or vb0 == nil then return nil, 'no_stream0' end
    local b0, n0 = buffer_bytes(vb0)
    if b0 == nil then return nil, 'read_stream0' end
    local f0 = block_copy_float(b0, n0)
    if f0 == nil then return nil, 'conv_stream0' end
    local per = math.floor(vb0.stride / 4)
    if per < 10 then return nil, 'stride0_' .. tostring(vb0.stride) end

    local ok1, vb1 = pcall(function() return mesh:GetVertexBuffer(1) end)
    local u1, uper = nil, 8
    if ok1 and vb1 ~= nil then
        local b1, n1 = buffer_bytes(vb1)
        if b1 ~= nil then
            u1 = block_copy_ushort(b1, n1)
            uper = math.floor(vb1.stride / 2)
        end
    end

    for v = 0, vcount - 1 do
        local b = v * per
        verts[v] = U.Vector3(f0[b], f0[b + 1], f0[b + 2])
        normals[v] = U.Vector3(f0[b + 3], f0[b + 4], f0[b + 5])
        tangents[v] = U.Vector4(f0[b + 6], f0[b + 7], f0[b + 8], f0[b + 9] or 1.0)
        if u1 ~= nil then
            local ub = v * uper + 2
            uvs[v] = U.Vector2(half2f(u1[ub]), half2f(u1[ub + 1]))
        else
            uvs[v] = U.Vector2(0, 0)
        end
    end

    local okw, wlist = pcall(function()
        local l = new_list(CS.UnityEngine.BoneWeight)
        mesh:GetBoneWeights(l)
        return l
    end)
    if not okw or wlist == nil or wlist.Count ~= vcount then return nil, 'no_weights' end
    local weights = S.Array.CreateInstance(typeof(U.BoneWeight), vcount)
    for v = 0, vcount - 1 do
        local bw = list_at(wlist, v)
        if bw == nil then return nil, 'weight_' .. tostring(v) end
        weights[v] = bw
    end

    local oki, ib = pcall(function() return mesh:GetIndexBuffer(0) end)
    if not oki or ib == nil then return nil, 'no_index' end
    local bidx, nidx = buffer_bytes(ib)
    if bidx == nil then return nil, 'read_index' end
    if ib.stride ~= 2 then return nil, 'index_stride_' .. tostring(ib.stride) end
    local idx = block_copy_ushort(bidx, nidx)
    if idx == nil then return nil, 'conv_index' end

    local total = ib.count
    -- the mask was produced from a dump of exactly this mesh, so the triangle
    -- count has to match; a different mesh (other costume / LOD) bails out and
    -- keeps the layer intact instead of cutting the wrong triangles.
    local nti = math.floor(total / 3)
    if ntri ~= nil and ntri ~= nti then
        return nil, ('tri_mismatch %d~=%d'):format(nti, ntri)
    end
    local keep = {}
    local kept, dropped, t = 0, 0, 0
    while t + 2 < total do
        local ti = math.floor(t / 3)
        if drop[ti] then
            dropped = dropped + 1
        else
            keep[kept + 1] = idx[t]
            keep[kept + 2] = idx[t + 1]
            keep[kept + 3] = idx[t + 2]
            kept = kept + 3
        end
        t = t + 3
    end
    if dropped == 0 and not allow_empty then return nil, 'no_tri_dropped' end

    local t_idx = lap()
    local tris = S.Array.CreateInstance(typeof(S.Int32), kept)
    for i = 1, kept do tris[i - 1] = keep[i] end

    local out = U.Mesh()
    out.name = CUT_PREFIX .. rr.name
    out:SetVertices(verts)
    out:SetNormals(normals)
    out:SetTangents(tangents)
    out:SetUVs(0, uvs)
    out.boneWeights = weights
    out.bindposes = mesh.bindposes
    out.subMeshCount = 1
    out:SetTriangles(tris, 0, true)
    pcall(function() out:RecalculateBounds() end)
    return out, ('cut tris=%d dropped=%d idx=%dms total=%dms'):format(kept / 3, dropped, t_idx, lap())
end

local function layer_of(rr)
    local n = nil
    local ok = pcall(function() n = rr.name end)
    if not ok then return nil end
    for i = 1, #LAYERS do
        if n == LAYERS[i] then return n end
    end
    return nil
end

local function sig_key(sig)
    return (string.gsub(sig, '[^%w]', '_'))
end

local function get_cut(model, layer, sig, vcount)
    local t = find_named(model, CUT_PREFIX .. layer .. '__' .. sig_key(sig))
    if t == nil then return nil end
    local mf = meshfilter_of(t)
    if mf == nil then return nil end
    local ok, m = pcall(function() return mf.sharedMesh end)
    -- a costume change replaces the source mesh; a cached cut built from the
    -- previous one has to be thrown away or the bindposes no longer match.
    if ok and m ~= nil and m.vertexCount == vcount then return m end
    return nil
end

local function put_cut(model, layer, sig, mesh)
    local t = holder(model, CUT_PREFIX .. layer .. '__' .. sig_key(sig), true)
    if t == nil then return end
    local mf = meshfilter_of(t)
    if mf == nil then return end
    pcall(function() mf.sharedMesh = mesh end)
end

local function find_prefixed(model, prefix)
    local arr = all_tr(model)
    if arr == nil then return nil end
    for i = 0, arr.Length - 1 do
        local t = arr[i]
        local n = nil
        pcall(function() n = t.name end)
        if type(n) == 'string' and n:sub(1, #prefix) == prefix then return t, n end
    end
    return nil
end

local function set_progress(model, text)
    local t = find_prefixed(model, PROGRESS_PREFIX)
    if t == nil then return holder(model, text, false) end
    pcall(function() t.name = text end)
    return t
end

-- collect the two translucent shells that carry the accessories
local function collect(model)
    local arr = smr_list(model)
    local out = {}
    if arr == nil then return out end
    for i = 0, arr.Length - 1 do
        local rr = arr[i]
        local layer = layer_of(rr)
        if layer ~= nil then
            local cur = nil
            pcall(function() cur = rr.sharedMesh end)
            if cur ~= nil and (is_cut(cur) or (layer == 'mesh_clothtrans' and cur.vertexCount == 17692) or (layer == 'mesh_clothtrans01' and cur.vertexCount == 1796)) then
                local orig = get_orig(model, layer, cur)
                if orig ~= nil and ((layer == 'mesh_clothtrans' and orig.vertexCount == 17692) or (layer == 'mesh_clothtrans01' and orig.vertexCount == 1796)) then
                    out[#out + 1] = { layer = layer, rr = rr, orig = orig }
                end
            end
        end
    end
    return out
end

-- cache the collect() result: the renderer + orig references stay valid as
-- long as the model object is unchanged and no renderer's sharedMesh was
-- swapped (costume change). Re-walking the whole model every sync was pure
-- waste; this makes the common case a zero-cost lookup.
local CACHE = { model = nil, items = nil }

local function get_items(model)
    local cached = CACHE.items
    if CACHE.model == model and cached ~= nil then
        local stale = false
        for i = 1, #cached do
            local cur = nil
            pcall(function() cur = cached[i].rr.sharedMesh end)
            if cur ~= cached[i].cur then stale = true; break end
        end
        if not stale then return cached end
    end
    local items = collect(model)
    for i = 1, #items do
        local cur = nil
        pcall(function() cur = items[i].rr.sharedMesh end)
        items[i].cur = cur
    end
    CACHE.model = model
    CACHE.items = items
    return items
end

-- compact the index buffer, dropping whole triangles; no vertex work at all
local function kept_indices(mesh, drop, ntri)
    local oki, ib = pcall(function() return mesh:GetIndexBuffer(0) end)
    if not oki or ib == nil then return nil, 'no_index' end
    local total = ib.count
    local nti = math.floor(total / 3)
    if ntri ~= nil and ntri ~= nti then
        return nil, ('tri_mismatch %d~=%d'):format(nti, ntri)
    end
    if ib.stride ~= 2 then return nil, 'index_stride_' .. tostring(ib.stride) end
    local ndrop = 0
    for t = 0, nti - 1 do
        if drop[t] then ndrop = ndrop + 1 end
    end
    if ndrop == 0 then return nil, 'no_tri_dropped' end
    local bidx, nidx = buffer_bytes(ib)
    if bidx == nil then return nil, 'read_index' end
    local idx = block_copy_ushort(bidx, nidx)
    if idx == nil then return nil, 'conv_index' end
    local kept = (nti - ndrop) * 3
    local out = S.Array.CreateInstance(typeof(S.Int32), kept)
    local w = 0
    for t = 0, total - 3, 3 do
        if not drop[math.floor(t / 3)] then
            out[w] = idx[t]
            out[w + 1] = idx[t + 1]
            out[w + 2] = idx[t + 2]
            w = w + 3
        end
    end
    return out, ('tris=%d dropped=%d'):format(kept / 3, ndrop)
end

-- preferred path: let Unity clone the mesh (vertices, weights and bindposes come
-- along) and only replace the index buffer. no per-vertex Lua loop involved.
local function clone_cut(rr, orig, drop, ntri)
    local ok, copy = pcall(function() return U.Object.Instantiate(orig) end)
    if not ok or copy == nil then
        ok, copy = pcall(function() return U.Object.Instantiate(typeof(U.Mesh), orig) end)
    end
    if not ok or copy == nil then return nil, 'no_clone' end
    local idx, why = kept_indices(orig, drop, ntri)
    if idx == nil then
        pcall(function() U.Object.Destroy(copy) end)
        return nil, why
    end
    local oks = pcall(function() copy:SetTriangles(idx, 0, true) end)
    if not oks then
        pcall(function() U.Object.Destroy(copy) end)
        return nil, 'set_tris'
    end
    pcall(function() copy:RecalculateBounds() end)
    pcall(function() copy.name = CUT_PREFIX .. rr.name end)
    return copy, why .. ' clone'
end

-- Fast path: clone the mesh (Unity copies vertices/weights/bindposes in C++) and
-- collapse the dropped triangles into degenerate ones by rewriting only their
-- three index slots. No per-vertex Lua loop, so the cost scales with the number
-- of dropped triangles instead of the whole mesh.
local function index_array_of(m)
    local ok, arr = pcall(function() return m:GetTriangles(0) end)
    if ok and arr ~= nil and arr.Length ~= nil and arr.Length > 0 then return arr end
    local lk, list = pcall(function() return CS.System.Collections.Generic.List(CS.System.Int32)() end)
    if lk and list ~= nil then
        local fk = pcall(function() m:GetTriangles(list, 0) end)
        if fk then
            local tk, ta = pcall(function() return list:ToArray() end)
            if tk and ta ~= nil then return ta end
        end
    end
    return nil
end

local function collapse_cut(rr, orig, drop)
    if is_cut(orig) then return nil, 'stale_source' end
    local ok, copy = pcall(function() return U.Object.Instantiate(orig) end)
    if not ok or copy == nil then return nil, 'no_clone' end
    local arr = index_array_of(copy)
    if arr == nil then
        pcall(function() U.Object.Destroy(copy) end)
        return nil, 'no_index'
    end
    local n = arr.Length
    local hit = 0
    for t in pairs(drop) do
        local i = t * 3
        if i + 2 < n then
            local a = arr[i]
            arr[i + 1] = a
            arr[i + 2] = a
            hit = hit + 1
        end
    end
    if hit == 0 then
        pcall(function() U.Object.Destroy(copy) end)
        return nil, 'no_tri_dropped'
    end
    local sok = pcall(function() copy:SetTriangles(arr, 0, true) end)
    if not sok then
        pcall(function() U.Object.Destroy(copy) end)
        return nil, 'set_tris'
    end
    pcall(function() copy.name = CUT_PREFIX .. rr.name end)
    return copy, ('tris=%d dropped=%d collapse'):format(math.floor(n / 3), hit)
end

-- Zero-reorder path: hand the raw interleaved vertex streams straight to a new
-- Mesh through SetVertexBufferParams/SetVertexBufferData. Unity copies them in
-- C++, so no per-vertex Lua loop runs at all. This is what keeps a rebuild under
-- the host's 100 ms callback budget.
local function buffer_mesh(rr, mesh, drop, ntri)
    local VA = CS.UnityEngine.Rendering.VertexAttribute
    local VF = CS.UnityEngine.Rendering.VertexAttributeFormat
    local VD = CS.UnityEngine.Rendering.VertexAttributeDescriptor
    local MF = CS.UnityEngine.Rendering.MeshUpdateFlags
    if VA == nil or VF == nil or VD == nil then return nil, 'no_render_api' end

    local vcount = mesh.vertexCount
    if vcount <= 0 then return nil, 'no_verts' end

    local oki, ib = pcall(function() return mesh:GetIndexBuffer(0) end)
    if not oki or ib == nil then return nil, 'no_indexbuffer' end
    local nti = math.floor(ib.count / 3)
    if ntri ~= nil and ntri ~= nti then
        return nil, ('tri_mismatch %d~=%d'):format(nti, ntri)
    end

    local ok0, vb0 = pcall(function() return mesh:GetVertexBuffer(0) end)
    if not ok0 or vb0 == nil then return nil, 'no_stream0' end
    local b0, n0 = buffer_bytes(vb0)
    if b0 == nil then return nil, 'read_stream0' end
    local f0 = block_copy_float(b0, n0)
    if f0 == nil then return nil, 'conv_stream0' end
    if math.floor(vb0.stride / 4) < 10 then return nil, 'stride0_' .. tostring(vb0.stride) end

    local ok1, vb1 = pcall(function() return mesh:GetVertexBuffer(1) end)
    local u1 = nil
    if ok1 and vb1 ~= nil then
        local b1, n1 = buffer_bytes(vb1)
        if b1 ~= nil and vb1.stride == 16 then
            u1 = block_copy_ushort(b1, n1)
        end
    end

    local out = U.Mesh()
    local sok, serr
    -- IL2CPP/XLua rejected the typed VertexAttributeDescriptor[] (old
    -- System.Array path threw "invalid arguments"). Try a plain Lua table
    -- first, then fall back to the typed array.
    sok, serr = pcall(function()
        out:SetVertexBufferParams(vcount, {
            VD(VA.Position, VF.Float32, 3, 0),
            VD(VA.Normal, VF.Float32, 3, 0),
            VD(VA.Tangent, VF.Float32, 4, 0),
            VD(VA.TexCoord0, VF.Float16, 2, 1),
        })
    end)
    if not sok then
        local desc = S.Array.CreateInstance(typeof(VD), 4)
        local dok = pcall(function()
            desc[0] = VD(VA.Position, VF.Float32, 3, 0)
            desc[1] = VD(VA.Normal, VF.Float32, 3, 0)
            desc[2] = VD(VA.Tangent, VF.Float32, 4, 0)
            desc[3] = VD(VA.TexCoord0, VF.Float16, 2, 1)
        end)
        if dok then
            sok, serr = pcall(function() out:SetVertexBufferParams(vcount, desc) end)
        end
        if not sok then return nil, 'vbparams ' .. tostring(serr) end
    end
    local sok0, e0 = pcall(function() out:SetVertexBufferData(f0, 0, 0, vcount, 0, MF.Default) end)
    if not sok0 then return nil, 'vbdata0 ' .. tostring(e0) end
    if u1 ~= nil then
        pcall(function() out:SetVertexBufferData(u1, 0, 0, vcount, 1, MF.Default) end)
    end

    -- bone weights: keep the C#-side read when the list overload is available
    local lk, list = pcall(function() return S.Collections.Generic.List(CS.UnityEngine.BoneWeight)() end)
    local weights = nil
    if lk and list ~= nil then
        local gk = pcall(function() mesh:GetBoneWeights(list) end)
        if gk and list.Count == vcount then
            local tk, ta = pcall(function() return list:ToArray() end)
            if tk and ta ~= nil and ta.Length == vcount then weights = ta end
        end
    end
    if weights ~= nil then
        pcall(function() out.boneWeights = weights end)
    end
    pcall(function() out.bindposes = mesh.bindposes end)

    local idx, why = kept_indices(mesh, drop, ntri)
    if idx == nil then
        pcall(function() U.Object.Destroy(out) end)
        return nil, why
    end
    out.subMeshCount = 1
    local st = pcall(function() out:SetTriangles(idx, 0, true) end)
    if not st then
        pcall(function() U.Object.Destroy(out) end)
        return nil, 'set_tris'
    end
    pcall(function() out:RecalculateBounds() end)
    out.name = CUT_PREFIX .. rr.name
    return out, ('tris=%d dropped=%d buffer'):format((idx.Length or 0) / 3, 0)
end

-- one layer per call keeps every single Lua callback far below the host budget
local function apply_layer(model, cfg, sig, it, mode)
    local rr, layer, orig = it.rr, it.layer, it.orig
    local mask = load_mask(MASKS[layer])
    if mask == false or mask.ntri == nil then
        pcall(function() set_mesh(rr, orig) end)
        return 'restored', layer .. ':no_mask'
    end
    local drop, nsel = {}, 0
    for g, set in pairs(mask.groups) do
        if cfg[g] then
            for t in pairs(set) do
                drop[t] = true
                nsel = nsel + 1
            end
        end
    end
    if is_cut(orig) then
        return 'failed', layer .. ':need_fresh_model src=' .. mesh_name(orig)
    end
    if nsel == 0 then
        pcall(function() set_mesh(rr, orig) end)
        return 'restored', layer .. ':empty'
    end
    pcall(function() set_off(rr, false) end)
    local vc = 0
    pcall(function() vc = orig.vertexCount end)
    local cut = get_cut(model, layer, sig, vc)
    local why = 'cached'
    if cut == nil then
        if mode == 'rebuild' then
            cut, why = build_cut(rr, orig, drop, mask.ntri)
        else
            cut, why = buffer_mesh(rr, orig, drop, mask.ntri)
            local vc = 0
            pcall(function() vc = orig.vertexCount end)
            if cut == nil and vc <= 4000 then
                cut, why = build_cut(rr, orig, drop, mask.ntri)
                why = tostring(why) .. ' (fallback)'
            end
        end
    end
    if cut ~= nil then
        pcall(function() set_mesh(rr, cut) end)
        if why ~= 'cached' then put_cut(model, layer, sig, cut) end
        return 'cut', layer .. ':' .. why
    end
    pcall(function() set_mesh(rr, orig) end)
    return 'failed', layer .. ':' .. tostring(why)
end

local function ensure_marker(model, sig)
    local name = MARKER_PREFIX .. sig
    local arr = all_tr(model)
    if arr ~= nil then
        for i = 0, arr.Length - 1 do
            local tt = arr[i]
            local n = nil
            pcall(function() n = tt.name end)
            if n == name then return tt end
        end
        for i = 0, arr.Length - 1 do
            local tt = arr[i]
            local n = nil
            pcall(function() n = tt.name end)
            if type(n) == 'string' and n:sub(1, #MARKER_PREFIX) == MARKER_PREFIX then
                pcall(function() tt.name = name end)
                return tt
            end
        end
    end
    return holder(model, name, false)
end

local function find_marker(model)
    local arr = all_tr(model)
    if arr == nil then return nil end
    for i = 0, arr.Length - 1 do
        local t = arr[i]
        local n = nil
        pcall(function() n = t.name end)
        if type(n) == 'string' and n:sub(1, #MARKER_PREFIX) == MARKER_PREFIX then
            return n
        end
    end
    return nil
end

local function layer_bit(layer)
    if layer == 'mesh_clothtrans' then return 1 end
    if layer == 'mesh_clothtrans01' then return 2 end
    return 0
end

local function state_of_items(items)
    local out = {}
    for i = 1, #items do
        local nm = '?'
        pcall(function()
            local m = items[i].rr.sharedMesh
            if m ~= nil then nm = tostring(m.name) end
        end)
        local tag = 'orig'
        if nm:sub(1, #CUT_PREFIX) == CUT_PREFIX then tag = 'cut' end
        if items[i].rr.forceRenderingOff then tag = 'off' end
        out[#out + 1] = items[i].layer .. '=' .. tag
    end
    return table.concat(out, ',')
end

local function needs_apply(items, cfg)
    for _,it in ipairs(items) do
        local mask = load_mask(MASKS[it.layer])
        if mask then
            local selected = false
            for group,triangles in pairs(mask.groups) do if cfg[group] and next(triangles) ~= nil then selected = true; break end end
            if selected and not is_cut(it.rr.sharedMesh) then return true end
        end
    end
    return false
end

local progress_model = nil
local progress = {sig='',mask=0,retry=0,cool=0,err=''}
local function prefs_read() return progress end
local function prefs_write(st) progress = st end

function P.sync(cfg)
    cfg = cfg or {}
    local sig = sig_of(cfg)
    local model = root()
    if model == nil then return 'no_model ' .. sig end
    if progress_model ~= model then
        progress_model = model
        prefs_write({sig='',mask=0,retry=0,cool=0,err=''})
    end

    local items = get_items(model)
    if #items == 0 then return 'no_smr ' .. sig end

    if cfg.all or sig == 'off' then
        for i = 1, #items do
            pcall(function() set_mesh(items[i].rr, items[i].orig) end)
            pcall(function() set_off(items[i].rr, cfg.all) end)
        end
        prefs_write({ sig = sig, mask = 3, retry = 0, cool = 0, err = '' })
        return ('ok %s restored=%d'):format(sig, #items)
    end

    local st = prefs_read()
    if st.sig ~= sig then st = { sig = sig, mask = 0, retry = 0, cool = 0, err = '' } end
    if st.mask >= 3 then
        local stt = state_of_items(items)
        if needs_apply(items, cfg) then
            -- the game (cloth sim / LOD / costume refresh) reverted
            -- renderer.sharedMesh after we finished. Reset progress so the
            -- next tick re-applies the cached cut mesh (cheap when the holder
            -- is still alive; a full rebuild only happens after a costume swap).
            st.mask = 0
            st.retry = 0
            st.cool = 0
            prefs_write(st)
        elseif st.err ~= nil and st.err ~= '' then
            return ('warn %s %s last=%s'):format(sig, stt, st.err)
        else
            return 'active ' .. sig .. ' ' .. stt
        end
    end

    if st.cool > 0 then
        st.cool = st.cool - 1
        prefs_write(st)
        return ('cool %s %d'):format(sig, st.cool + 1)
    end

    local pick = nil
    for i = 1, #items do
        local bit = layer_bit(items[i].layer)
        if bit ~= 0 and (st.mask % (bit * 2)) < bit then pick = items[i]; break end
    end
    if pick == nil then
        st.mask = 3
        prefs_write(st)
        return ('ok %s layers=%d'):format(sig, #items)
    end

    local bit = layer_bit(pick.layer)
    local mode = (st.retry > 0) and 'rebuild' or cfg.mode or 'rebuild'
    local t0 = 0
    pcall(function() t0 = U.Time.realtimeSinceStartup end)
    local ok, kind, msg = pcall(apply_layer, model, cfg, sig, pick, mode)
    local ms = 0
    pcall(function() ms = math.floor((U.Time.realtimeSinceStartup - t0) * 1000) end)

    if not ok then
        local e = tostring(kind)
        if #e > 200 then e = e:sub(1, 200) end
        st.retry = st.retry + 1
        if st.retry >= 3 then
            pcall(function() set_mesh(pick.rr, pick.orig) end)
            st.mask = st.mask + bit
            st.retry = 0
            st.cool = 10
            prefs_write(st)
            return ('slow %s %s skip err=%s'):format(sig, pick.layer, e)
        end
        prefs_write(st)
        return ('slow %s %s retry=%d err=%s'):format(sig, pick.layer, st.retry, e)
    end

    st.mask = st.mask + bit
    st.cool = kind == 'cut' and 1 or 0
    if kind ~= 'failed' then
        st.retry = 0
        st.err = ''
    end
    prefs_write(st)

    local note = tostring(msg)
    if kind == 'failed' then
        pcall(function() set_mesh(pick.rr, pick.orig) end)
        st.retry = st.retry + 1
        st.err = note
        if st.retry < 3 then
            st.mask = st.mask - bit
            st.cool = 4
            prefs_write(st)
            return ('slow %s %s retry=%d err=%s'):format(sig, pick.layer, st.retry, note)
        end
        st.err = 'gave_up ' .. note
        note = note .. ' GAVEUP'
    end
    local left = 0
    for i = 1, #items do
        local b = layer_bit(items[i].layer)
        if b ~= 0 and (st.mask % (b * 2)) < b then left = left + 1 end
    end
    if left == 0 then
        return ('ok %s layers=%d %s %dms'):format(sig, #items, note, ms)
    end
    return ('work %s %s %dms'):format(sig, note, ms)
end

function P.reset()
    local restored = 0
    for rr, r in pairs(OWN) do
        pcall(function() set_mesh(rr, r.originalMesh); set_off(rr, false); restored = restored + 1 end)
    end
    OWN = {}
    CACHE.model = nil; CACHE.items = nil; progress_model = nil
    prefs_write({sig='off',mask=3,retry=0,cool=0,err=''})
    return ('ok off restored=%d'):format(restored)
end

P.editor_api = {
 root=root, items=get_items, set_mesh=set_mesh,
 readable=function(model,it)
  local base=get_cut(model,it.layer,'gpu_editor_base',it.orig.vertexCount)
  if not base then local why;base,why=build_cut(it.rr,it.orig,{},load_mask(MASKS[it.layer]).ntri,true);assert(base,why);put_cut(model,it.layer,'gpu_editor_base',base)end
  local copy=U.Object.Instantiate(base);copy.name=CUT_PREFIX..'gpu_'..it.layer;return copy
 end,
 apply=function(cfg,group)
  local model=root();assert(model,'No controlled model')
  local sig=sig_of(cfg)
  for _,it in ipairs(get_items(model))do
   local mask=load_mask(MASKS[it.layer])
   if mask and mask.groups[group]and next(mask.groups[group])~=nil then
    local kind,note=apply_layer(model,cfg,sig,it,cfg.mode)
    assert(kind~='failed',note)
   end
  end
  progress_model=model;prefs_write({sig=sig,mask=3,retry=0,cool=0,err=''})
  return true
 end,
 mask=function(layer)return load_mask(MASKS[layer])end,
 group_mesh=function(model,it,group)
  local mask=load_mask(MASKS[it.layer]);if not mask or not mask.groups[group]or next(mask.groups[group])==nil then return nil end
  local name='editor_'..group
  local cached=get_cut(model,it.layer,name,it.orig.vertexCount);if cached then return cached end
  local drop={};for t=0,mask.ntri-1 do if not mask.groups[group][t]then drop[t]=true end end
  local mesh,err=build_cut(it.rr,it.orig,drop,mask.ntri);assert(mesh,err)
  put_cut(model,it.layer,name,mesh);return mesh
 end
}
_G.__AZML_PARTS_HIDE = P
]==]

local env = nil
local lib_ready = false

local function call(ctx, body)
    if env == nil then
        local ok, e = pcall(bridge.environment, ctx.game)
        if not ok or e == nil then return nil, 'no_env' end
        env = e
    end
    if not lib_ready then
        -- Run the (large) lib body exactly once and keep P alive in _G.
        -- Re-doing DoString(lib) every tick was the main FPS killer.
        local ok, err = pcall(bridge.execute, ctx.game, env, lib, '@AZML/parts.hide')
        if not ok then return nil, 'boot ' .. tostring(err) end
        local installed, err = pcall(bridge.execute, ctx.game, env, editor_code, '@AZML/parts.hide-editor')
        if not installed then return nil, 'editor boot '..tostring(err)end
        lib_ready = true
    end
    local source = 'local P = _G.__AZML_PARTS_HIDE; return ' .. body
    local ok, rows = pcall(bridge.execute, ctx.game, env, source, '@AZML/parts.hide')
    if not ok then return nil, tostring(rows) end
    if rows == nil or rows[1] == nil then return nil, 'no_result' end
    return rows[1], nil
end

local last = nil
local tick_acc = 0

function mod.on_start(ctx)
    last = nil
    tick_acc = 0
    editor_key=hotkey.new();editor_revision=ctx.setting('revision','');gpu_report_written=false
    ctx.log('parts.hide armed (AzurLua config adapter)')
    ctx.report('waiting_game','等待大世界；仅适配小玉桃兔绮乐的配件网格')
end

function mod.on_tick(ctx, dt)
    local pressed=editor_key(function(key,default)return ctx.setting(key:gsub('^hotkey_','editor_hotkey_'),default)end,ctx.key_down,input.focused(ctx),function()return input.typing(ctx)end)
    local revision=ctx.setting('revision','');local action
    if revision~=editor_revision then editor_revision=revision;action=ctx.setting('editor_action','')end
    if (pressed or action=='open'or action=='close')and ctx.world_ready()then
        local result,err=call(ctx,'P.editor.command("'..(pressed and'toggle'or action)..'")')
        if result then ctx.report('active',result)else ctx.report('warn','编辑模式：'..tostring(err));ctx.log(tostring(err))end
    end
    tick_acc = tick_acc + math.min(dt, 1)
    if tick_acc < 1.0 then return end
    tick_acc = 0
    if not ctx.world_ready() then return end
    local res, err = call(ctx, '(function() local result=P.editor.sync(' .. options(ctx) .. ');if P.editor.lastError then return "warn editor "..P.editor.lastError end;return result.." editor="..P.editor.describe() end)()')
    if res == nil then
        if err ~= last then
            last = err
            ctx.log('sync failed: ' .. tostring(err))
            ctx.report('warn', 'sync failed: ' .. tostring(err))
        end
        return
    end
    if not gpu_report_written then local report=call(ctx,'P.editor.gpuReport or ""');if type(report)=='string'and #report>0 then ctx.write_state('gpu-native-diagnostics.txt',report);gpu_report_written=true end end
    if res == last then return end
    last = res
    ctx.log(res)
    local head = res:match('^([%a_]+)')
    local sig = res:match('^%S+ ([^ ]+)')
    if head == 'active' or head == 'work' or head == 'slow' or head == 'cool' then
        if head == 'active' and sig == 'off' then
            ctx.report('ready', 'all parts restored')
        else
            ctx.report('active', res)
        end
    elseif head == 'ok' then
        if sig == 'off' or sig == 'all' then
            ctx.report('ready', res)
        else
            ctx.report('active', res)
        end
    elseif head == 'no_smr' or head == 'no_model' then
        ctx.report('ready', res)
    else
        ctx.report('warn', res)
    end
end

function mod.on_stop(ctx)
    if lib_ready then
        local result, err = call(ctx, '(function() if P.editor and not P.editor.stopped then P.editor.stopRequested=true;return "pending" end;_G.__AZML_PARTS_HIDE=nil;return "restored" end)()')
        if result=='pending'then return false end
        if not result then ctx.report('stop_failed',tostring(err));return false end
        ctx.log('stopped: '..tostring(result))
    end
    env = nil
    last = nil
    lib_ready = false
    return true
end

return mod
