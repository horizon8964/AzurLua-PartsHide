return [==[
local P=assert(_G.__AZML_PARTS_HIDE)
local Old=P.editor_api
local U,S=CS.UnityEngine,CS.System
local Uni={models={},labels={},masks={},groups={},current=nil}
local legacyReset=P.reset
local function valid(o)local ok,v=pcall(function()return o~=nil and o:GetInstanceID()~=0 and(not L_CommonUtil or L_CommonUtil.isValid(o))end);return ok and v end
local function destroy(o)if o~=nil then pcall(function()U.Object.Destroy(o)end)end end
local function path_of(tr,root)
 local names={};for i=1,64 do if not tr or tr==root then break end;table.insert(names,1,tr.name);tr=tr.parent end
 return table.concat(names,'/')
end
local function config_path()
 local bootstrap=S.IO.Path.GetFullPath(U.Application.dataPath..'/../azurlua-bootstrap.ini')
 local text=S.IO.File.ReadAllText(bootstrap)
 local lib=assert(text:match('[\r\n]Library%s*=%s*([^\r\n]+)'),'Runtime library missing'):match('^%s*(.-)%s*$')
 local dir=S.IO.Path.GetDirectoryName(lib)
 assert(S.IO.File.Exists(S.IO.Path.Combine(dir,'runtime/bootstrap.lua')),'Invalid runtime root')
 return S.IO.Path.Combine(dir,'config/parts.hide-profiles.ini')
end
local function read_profiles()
 local path=config_path();local values={}
 if S.IO.File.Exists(path)then for line in S.IO.File.ReadAllText(path):gmatch('[^\r\n]+')do local k,v=line:match('^%s*([%w_.%-]+)%s*=%s*(.-)%s*$');if k then values[k]=v end end end
 return values,path
end
local function enabled(v)return v=='true'or v=='1'end
local function label_of(rr,sub)
 local lower=rr.name:lower();local label=rr.name
 local names={{'hair','头发'},{'face','脸部'},{'body','身体'},{'eyebrow','眉毛'},{'eye','眼睛'},{'head','头部'},{'cloth','服装'},{'weapon','武器'},{'teeth','牙齿'},{'tongue','舌头'}}
 for _,pair in ipairs(names)do if lower:find(pair[1],1,true)then label=pair[2]..' · '..rr.name;break end end
 if rr.sharedMesh.subMeshCount>1 then local mats=rr.sharedMaterials;local mat=sub<mats.Length and mats[sub]or nil;label=label..' / '..(mat and mat.name or('材质 '..(sub+1)))end
 return label
end
function Uni.ensure(model)
 assert(valid(model),'No controlled character model')
 for other,entry in pairs(Uni.models)do if other~=model and not valid(other)then Uni.release(entry);Uni.models[other]=nil end end
 local cached=Uni.models[model]
 if cached then
  local good=true
  for _,it in ipairs(cached.items)do
   if not valid(it.rr)then good=false;break end
   local mesh=it.rr.sharedMesh
   if mesh~=it.orig and mesh~=it.cut and mesh~=it.preview then good=false;break end
  end
  if good then Uni.current=cached;return cached end
  Uni.release(cached);Uni.models[model]=nil
 end
 local entry={model=model,items={},known=model.name:find('101029',1,true)~=nil,labels={},editable={},prepared=false}
 local known={}
 if entry.known then for _,it in ipairs(Old.items(model))do known[it.rr]=it end end
 local renderers=model:GetComponentsInChildren(typeof(U.SkinnedMeshRenderer),true)
 local signature={model.name:gsub('%s*%(Clone%)','')}
 local duplicates={}
 for i=0,renderers.Length-1 do
  local rr=renderers[i];local name=rr.gameObject.name
  if not name:find('AzurLua_Preview_',1,true)and not name:find('AzurLua_',1,true)and rr.sharedMesh then
   local legacy=known[rr];local orig=legacy and legacy.orig or rr.sharedMesh
   if not orig.name:find('azlua_cut_',1,true)then
    local path=path_of(rr.transform,model.transform);duplicates[path]=(duplicates[path]or 0)+1
    path=path..'#'..duplicates[path]
    local layer='u_'..PartGroups.hash(path)
    local item={rr=rr,orig=orig,layer=layer,path=path,legacy=legacy,entry=entry}
    if not rr.name:lower():find('shadowproxy',1,true)then entry.items[#entry.items+1]=item end
    local shape={path,orig.name,tostring(orig.vertexCount),tostring(orig.subMeshCount)}
    for sub=0,orig.subMeshCount-1 do local desc=orig:GetSubMesh(sub);shape[#shape+1]=desc.indexStart..':'..desc.indexCount..':'..desc.baseVertex end
    local bones=rr.bones;for j=0,bones.Length-1 do shape[#shape+1]=bones[j]and bones[j].name or'?'end
    signature[#signature+1]=table.concat(shape,'|')
   end
  end
 end
 assert(#entry.items>0,'No editable character renderers')
 entry.profile='p_'..PartGroups.hash(table.concat(signature,'\n'))..'_'
 for _,it in ipairs(entry.items)do it.layer=entry.profile..it.layer end
 Uni.models[model]=entry;Uni.current=entry
 return entry
end
function Uni.prepare(model)
 local entry=Uni.ensure(model);if entry.prepared then return entry end
 for _,it in ipairs(entry.items)do
  local data=MeshAccess.read(it.orig);it.data=data
  local weights
  pcall(function()local list=S.Collections.Generic.List(U.BoneWeight)();it.orig:GetBoneWeights(list);if list.Count==it.orig.vertexCount then weights=list:ToArray()end end)
  local boneNames={};local bones=it.rr.bones;for i=0,bones.Length-1 do if bones[i]then boneNames[i]=bones[i].name end end
  local precise=it.legacy and Old.mask(it.legacy.layer)or nil
  if precise and precise.ntri~=#data.triangles then precise=nil end
  local mask=PartGroups.partition(data.triangles,weights,boneNames,precise and precise.groups,function(sub)return it.path..' · '..label_of(it.rr,sub)end)
  local whole='g_'..PartGroups.hash(it.path..' / whole')
  local all={};for tri=0,#data.triangles-1 do all[tri]=true end
  mask.groups[whole]=all;mask.labels[whole]=label_of(it.rr,0)..'（整体）';mask.sizes[whole]=#data.triangles
  -- Dynamic keys also include the renderer path, so duplicate bone names do not collide.
  local function plain(label)
   local prefix=it.path..' · '
   return label:sub(1,#prefix)==prefix and label:sub(#prefix+1)or label
  end
  mask.editableGroups={}
  for key,label in pairs(mask.labels)do
   local text=plain(label);local display=PartNames and PartNames.label(text)or text
   local detail=display:match(' · (.+)$')or''
   local arm=detail:match('^左侧手臂(.*)$')or detail:match('^右侧手臂(.*)$')
   -- Exclude arm surfaces, retaining separate sleeve ribbons and accessories.
   local clothingArm=display:find('服装',1,true)and arm and(arm==''or arm:match('^%s')or arm:find('（',1,true)==1)
   if not clothingArm and not display:find('主体',1,true)and not display:find('（整体）',1,true)then
    mask.editableGroups[key]=mask.groups[key];entry.editable[key]=true
   end
  end
  it.mask=mask;Uni.masks[it.layer]=mask
  for key,label in pairs(mask.labels)do local display=plain(label);entry.labels[key]=display;Uni.labels[key]=display;Uni.groups[key]=true end
 end
 PartGroups.merge_sides(entry,PartNames.label)
 for key in pairs(entry.pairs)do Uni.labels[key]=entry.labels[key];Uni.groups[key]=true end
 entry.prepared=true
 return entry
end
local function paired_value(entry,values,prefix,key,fallback)
 local value=values[prefix..key]
 if value~=nil then return enabled(value)end
 local children=entry.pairs and entry.pairs[key]
 if children then
  for _,child in ipairs(children)do
   local old=values[prefix..child]
   if enabled(old)or old==nil and fallback and fallback[child]then return true end
  end
  return false
 end
 return fallback and fallback[key]or false
end
function Uni.config(model,base)
 local entry=Uni.ensure(model);local cfg={all=false,mode='rebuild'}
 local profiles=read_profiles()
 if entry.known and not enabled(profiles[entry.profile..'work_saved'])then
  for k,v in pairs(base)do if k~='all'then cfg[k]=v end end
  if cfg.ears then cfg.ears_top=true;cfg.ears_side=true end
  if cfg.waist_deco then cfg.waist_hips=true;cfg.waist_low=true;cfg.waist_breast=true end
  if cfg.waist_lowback or cfg.waist_spine then cfg.waist_low=true end
  if base.all then for _,it in ipairs(entry.items)do if it.legacy then local mask=Old.mask(it.legacy.layer);if mask then for key in pairs(mask.groups)do cfg[key]=true end end end end end
 end
 for key in pairs(entry.labels)do
  local value=profiles[entry.profile..key]
  if key:find('g_',1,true)==1 or value~=nil then cfg[key]=enabled(value)end
 end
 for key in pairs(entry.pairs or{})do cfg[key]=paired_value(entry,profiles,entry.profile,key,cfg)end
 return cfg
end
local function write_profiles(values,path)
 local keys={};for k in pairs(values)do keys[#keys+1]=k end;table.sort(keys)
 local lines={'[parts]'};for _,k in ipairs(keys)do lines[#lines+1]=k..'='..values[k]end
 local temp=path..'.'..S.Guid.NewGuid():ToString('N')
 local ok,err=pcall(function()S.IO.File.WriteAllText(temp,table.concat(lines,'\r\n')..'\r\n',S.Text.Encoding.Unicode);if S.IO.File.Exists(path)then S.IO.File.Replace(temp,path,nil)else S.IO.File.Move(temp,path)end end)
 if S.IO.File.Exists(temp)then pcall(function()S.IO.File.Delete(temp)end)end
 assert(ok,err)
end
local function store_work(entry,values,cfg)
 for key in pairs(entry.editable)do values[entry.profile..key]=cfg[key]and'true'or'false'end
 values[entry.profile..'work_saved']='true'
end
local function slot_prefix(entry,slot)
 assert(type(slot)=='number'and slot==math.floor(slot)and slot>=1 and slot<=5,'请选择预设 1～5')
 return entry.profile..'slot_'..slot..'_'
end
function Uni.save(model,key,value,base)
 local entry=Uni.prepare(model);assert(entry.editable[key],'This model part is not editable')
 local values,path=read_profiles();local cfg=Uni.config(model,base or{})
 cfg[key]=value;store_work(entry,values,cfg);write_profiles(values,path)
end
function Uni.preset_info(model)
 local entry=Uni.ensure(model);local values=read_profiles()
 local last=tonumber(values[entry.profile..'last_slot'])or 1
 if last<1 or last>5 or last~=math.floor(last)then last=1 end
 local slots,names={},{};for i=1,5 do local prefix=slot_prefix(entry,i);slots[i]=enabled(values[prefix..'saved']);names[i]=values[prefix..'name']or('预设 '..i)end
 return{last=last,slots=slots,names=names}
end
local function preset_name(name)
 name=tostring(name or''):match('^%s*(.-)%s*$')
 assert(name~=''and not name:find('[%z\1-\31\127]'),'名称不能为空或包含换行等控制字符')
 local _,characters=name:gsub('[^\128-\191]','')
 assert(characters<=24,'预设名称最多 24 个字符')
 return name
end
function Uni.save_preset(model,slot,base,name)
 local entry=Uni.prepare(model);local prefix=slot_prefix(entry,slot)
 local values,path=read_profiles();local cfg=Uni.config(model,base or{})
 for key in pairs(entry.editable)do values[prefix..key]=cfg[key]and'true'or'false'end
 if name and name:match('%S')then values[prefix..'name']=preset_name(name)end
 values[prefix..'saved']='true';values[entry.profile..'last_slot']=tostring(slot)
 store_work(entry,values,cfg);write_profiles(values,path)
end
function Uni.load_preset(model,slot)
 local entry=Uni.prepare(model);local prefix=slot_prefix(entry,slot)
 local values,path=read_profiles();assert(enabled(values[prefix..'saved']),'此预设还没有存档')
 local cfg={};for key in pairs(entry.editable)do cfg[key]=paired_value(entry,values,prefix,key)end
 store_work(entry,values,cfg);values[entry.profile..'last_slot']=tostring(slot)
 write_profiles(values,path)
end
function Uni.rename_preset(model,slot,name)
 local entry=Uni.ensure(model);local prefix=slot_prefix(entry,slot)
 local values,path=read_profiles();assert(enabled(values[prefix..'saved']),'请先保存此预设')
 values[prefix..'name']=preset_name(name);write_profiles(values,path)
end
function Uni.delete_preset(model,slot)
 local entry=Uni.ensure(model);local prefix=slot_prefix(entry,slot)
 local values,path=read_profiles();assert(enabled(values[prefix..'saved']),'此预设没有存档')
 for key in pairs(values)do if key:sub(1,#prefix)==prefix then values[key]=nil end end
 write_profiles(values,path)
end
function Uni.reset_current(model)
 local entry=Uni.prepare(model);local values,path=read_profiles()
 store_work(entry,values,{});write_profiles(values,path)
end
function Uni.apply(entry,cfg)
 for _,it in ipairs(entry.items)do
  local hidden={};local count=0
  for key,set in pairs(it.mask.editableGroups)do if cfg.all or cfg[key]then for tri in pairs(set)do if not hidden[tri]then hidden[tri]=true;count=count+1 end end end end
  local signature={};for key in pairs(it.mask.editableGroups)do if cfg.all or cfg[key]then signature[#signature+1]=key end end;table.sort(signature);signature=table.concat(signature,'|')
  if it.signature~=signature then
   if count==0 then if it.rr.sharedMesh==it.cut then Old.set_mesh(it.rr,it.orig)end
   else
    if not it.cut then it.cut=MeshAccess.clone(it,'saved_'..it.layer)end
    MeshAccess.patch(it.cut,it.data,function(tri)return not hidden[tri]end)
    Old.set_mesh(it.rr,it.cut)
   end
   it.signature=signature
  end
 end
end
function Uni.sync(base)
 local model=Old.root();if not valid(model)then return'no_model'end
 local entry=Uni.ensure(model)
 if not entry.prepared then
  local profiles=read_profiles();local needed=false
  for key,value in pairs(profiles)do if enabled(value)and key:find(entry.profile,1,true)==1 then
   local suffix=key:sub(#entry.profile+1)
   if suffix=='work_saved'or not suffix:match('^slot_')and suffix~='last_slot'then needed=true;break end
  end end
  if entry.known then for key,value in pairs(base)do if value==true then needed=true;break end end end
  if not needed then return'ready 通用部件编辑；F10 打开（'..#entry.items..' 张网格）'end
  entry=Uni.prepare(model)
 end
 Uni.apply(entry,Uni.config(model,base))
 return'active 通用显隐；模型 '..model.name..'；'..#entry.items..' 张网格'
end
function Uni.release(entry)
 for _,it in ipairs(entry.items)do
  pcall(function()if it.rr.sharedMesh==it.cut then Old.set_mesh(it.rr,it.orig)end end)
  destroy(it.cut);it.cut=nil;Uni.masks[it.layer]=nil
 end
end
function P.reset()
 for _,entry in pairs(Uni.models)do Uni.release(entry)end
 Uni.models={};Uni.current=nil
 return legacyReset()
end
P.sync=Uni.sync
P.universal=Uni
P.editor_api={root=Old.root,set_mesh=Old.set_mesh,
 prepare=Uni.prepare,items=function(model)return Uni.prepare(model).items end,
 mask=function(layer)return Uni.masks[layer]end,
 label=function(key)local text=Uni.labels[key]or key;return PartNames and PartNames.label(text)or text end,
 config=Uni.config,save=Uni.save,
 is_editable=function(model,key)return Uni.prepare(model).editable[key]==true end,
 preset_info=Uni.preset_info,save_preset=Uni.save_preset,rename_preset=Uni.rename_preset,delete_preset=Uni.delete_preset,load_preset=Uni.load_preset,reset_current=Uni.reset_current,
 list=function(model)
  local result={}
  for key,label in pairs(Uni.prepare(model).labels)do
   local display=PartNames and PartNames.label(label)or label
   if Uni.current.editable[key]then
    result[#result+1]={key=key,label=display}
   end
  end
  table.sort(result,function(a,b)return a.label<b.label end)
  return result
 end} 
]==]
