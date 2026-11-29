local function array(items)local a={Length=#items};for i,v in ipairs(items)do a[i-1]=v end;return a end
local serial=0
local function id(o)serial=serial+1;o.id=serial;function o:GetInstanceID()return self.id end;return o end
local files={['/game/azurlua-bootstrap.ini']='[Loader]\nLibrary=/loader/AzurLuaHost.0.2.2.dll\n',['/loader/runtime/bootstrap.lua']='runtime'}
local failWrite=false
local File={Exists=function(path)return files[path]~=nil end,ReadAllText=function(path)return assert(files[path],path)end,
 WriteAllText=function(path,value)assert(not failWrite,'simulated write failure');files[path]=value end,
 Replace=function(a,b)files[b]=files[a];files[a]=nil end,Move=function(a,b)files[b]=files[a];files[a]=nil end,Delete=function(path)files[path]=nil end}
local Path={GetFullPath=function()return'/game/azurlua-bootstrap.ini'end,GetDirectoryName=function(path)return path:match('^(.*)/[^/]+$')end,Combine=function(a,b)return a..'/'..b end}
local destroyed={};local U={Application={dataPath='/game/Game_Data'},SkinnedMeshRenderer='renderer',Object={Destroy=function(o)destroyed[o]=true end}}
_G.CS={UnityEngine=U,System={IO={File=File,Path=Path},Guid={NewGuid=function()return{ToString=function()return'nonce'end}end},Text={Encoding={Unicode='unicode'}}}}
_G.typeof=function(x)return x end
CS.System.Collections={Generic={List=function()return function()return{Count=4,ToArray=function()
 return array({{weight0=1,boneIndex0=0},{weight0=1,boneIndex0=0},{weight0=1,boneIndex0=0},{weight0=1,boneIndex0=0}})
end}end end}}

local function mesh(name)return{name=name,vertexCount=4,subMeshCount=1,GetBoneWeights=function()end,GetSubMesh=function()return{indexStart=0,indexCount=3,baseVertex=0}end}end
local function character(name)
 local model=id({name=name});model.transform=id({name=name})
 local renderers={}
 for _,part in ipairs({'mesh_hair','mesh_body','mesh_shadowproxy'})do
  local rr=id({name=part,sharedMesh=mesh(part),sharedMaterials=array({}),bones=array({{name=part=='mesh_hair'and'LeftHairA'or'Spine'}})});rr.gameObject={name=part};rr.transform={name=part,parent=model.transform};renderers[#renderers+1]=rr
 end
 function model:GetComponentsInChildren()return array(renderers)end
 model.renderers=renderers;return model
end
local current=character('RoleA_skinA');local originalA=current;local sourceHair=current.renderers[1].sharedMesh
_G.MeshAccess={read=function()return{triangles={{vertices={0,1,2},submesh=0}}}end,
 clone=function(it,name)local m=mesh('azlua_cut_'..name);m.source=it.orig;return m end,
 patch=function(m,data,keep)m.hidden=not keep(0)end}
local owned={}
local function set_mesh(rr,m)
 if m.name:find('azlua_cut_',1,true)==1 then owned[rr]=owned[rr]or{original=rr.sharedMesh};owned[rr].applied=m;rr.sharedMesh=m
 elseif owned[rr]and rr.sharedMesh==owned[rr].applied then rr.sharedMesh=owned[rr].original;owned[rr].applied=nil end
end
_G.__AZML_PARTS_HIDE={reset=function()for rr,o in pairs(owned)do if rr.sharedMesh==o.applied then rr.sharedMesh=o.original end end;return'restored'end,editor_api={root=function()return current end,items=function()return{}end,set_mesh=set_mesh}}
return{on_start=function(ctx)
 _G.PartGroups=require('groups');_G.PartNames=require('names');local old=_G.__AZML_PARTS_HIDE.editor_api;require('universal-game')
 local P=_G.__AZML_PARTS_HIDE;local Uni=P.universal
 local ready=P.sync({ears=true});assert(ready:match('ready')and current.renderers[1].sharedMesh==sourceHair,'Defaults changed an unconfigured character')
 local a=Uni.prepare(current);assert(#a.items==2,'Shadow proxy exposed as a visual part');assert(not next(a.items[2].mask.editableGroups),'Fallback body geometry still editable')
 local hair;for key,label in pairs(a.labels)do if label:find('头发',1,true)and label:find('LeftHairA',1,true)then hair=key end end
 assert(hair,'Fine hair group missing')
 local blocked
 for key,label in pairs(a.labels)do if label:find('整体',1,true)then blocked=key;break end end
 assert(blocked and not a.editable[blocked],'Whole body group still editable')
 assert(not pcall(Uni.save,current,blocked,true),'Excluded body part accepted a save')
 for _,row in ipairs(P.editor_api.list(current))do assert(not row.label:find('主体',1,true)and not row.label:find('（整体）',1,true),'Excluded item still in list')end
 files['/loader/config/parts.hide-profiles.ini']='[parts]\r\n'..a.profile..blocked..'=true\r\n';P.sync({});assert(current.renderers[1].sharedMesh==sourceHair,'Old whole-body hide remained active')
 Uni.save(current,hair,true);P.sync({});assert(current.renderers[1].sharedMesh~=sourceHair and current.renderers[1].sharedMesh.hidden,'Saved hide not applied')
 local cut=current.renderers[1].sharedMesh;local persisted=files['/loader/config/parts.hide-profiles.ini'];assert(persisted:find('\r\n',1,true)and not persisted:find('\\r',1,true),'INI saved with literal escape sequences')
 current=character('RoleB_skinA');local b=Uni.prepare(current);assert(a.profile~=b.profile and not Uni.config(current,{ears=true})[hair],'Character profile crossed to another role')
 P.sync({});assert(not current.renderers[1].sharedMesh.hidden,'Unconfigured role inherited visibility')
 current=character('RoleA_skinB');local costume=Uni.prepare(current);assert(a.profile~=costume.profile and not Uni.config(current,{})[hair],'Costume profiles mixed')
 current=originalA;P.sync({});assert(current.renderers[1].sharedMesh==cut and Uni.config(current,{})[hair],'Switching back lost saved visibility')
 failWrite=true;local ok=pcall(Uni.save,current,hair,false);assert(not ok and files['/loader/config/parts.hide-profiles.ini']==persisted,'Failed save changed the original config');failWrite=false
 Uni.save(current,hair,false);P.sync({});assert(current.renderers[1].sharedMesh==sourceHair,'Show did not restore the source mesh')
 Uni.save(current,hair,true);P.sync({});local foreign=mesh('foreign');current.renderers[1].sharedMesh=foreign;P.reset();assert(current.renderers[1].sharedMesh==foreign,'Stop overwrote a foreign renderer edit');assert(destroyed[cut],'Owned cloned mesh leaked on stop')
 local known=character('Role101029');local entry=Uni.prepare(known);entry.items[1].legacy={layer='fixture'};old.mask=function()return{groups={ears_top={[0]=true}}}end;local cfg=Uni.config(known,{all=true,ears=true});assert(not cfg.all and cfg.ears_top and cfg.ears_side,'Legacy all escaped its original accessory scope')
 -- Saved slots and automatic work memory survive reconstruction with no model cache.
 current=character('RolePresets_skinA');local presetEntry=Uni.prepare(current)
 local part;for key in pairs(presetEntry.editable)do part=key;break end;assert(part)
 Uni.save(current,part,true);Uni.save_preset(current,1,{})
 Uni.save(current,part,false);Uni.save_preset(current,2,{})
 assert(Uni.preset_info(current).last==2 and Uni.preset_info(current).slots[1]and Uni.preset_info(current).slots[2],'Preset metadata missing')
 Uni.load_preset(current,1);assert(Uni.config(current,{})[part],'Slot 1 not loaded')
 Uni.save(current,part,false)
 P.reset();current=character('RolePresets_skinA');P.sync({})
 assert(Uni.preset_info(current).last==1 and not Uni.config(current,{})[part],'Restart lost latest work or last selected preset')
 Uni.load_preset(current,1);assert(Uni.config(current,{})[part],'Autosave overwrote slot snapshot')
 local before=files['/loader/config/parts.hide-profiles.ini']
 assert(not pcall(Uni.load_preset,current,5)and files['/loader/config/parts.hide-profiles.ini']==before,'Empty slot changed work')
 assert(not pcall(Uni.save_preset,current,6,{})and not pcall(Uni.load_preset,current,1.5),'Invalid slot accepted')
 failWrite=true
 assert(not pcall(Uni.save_preset,current,3,{})and not pcall(Uni.reset_current,current),'Failed preset/reset writes accepted')
 assert(files['/loader/config/parts.hide-profiles.ini']==before and Uni.config(current,{})[part],'Failed preset/reset write damaged memory')
 failWrite=false
 Uni.reset_current(current);assert(not Uni.config(current,{})[part]and Uni.preset_info(current).slots[1],'Reset removed snapshot or retained edits')
 P.reset();current=character('RolePresets_skinA');P.sync({})
 assert(not Uni.config(current,{})[part]and not current.renderers[1].sharedMesh.hidden,'Reset did not persist through restart')
 Uni.load_preset(current,1);P.sync({});assert(current.renderers[1].sharedMesh.hidden,'Loading snapshot after reset failed')
 current=character('RolePresets_skinB');assert(not Uni.preset_info(current).slots[1],'Costume inherited another preset')
 current=character('OtherPresets_skinA');assert(not Uni.preset_info(current).slots[1],'Role inherited another preset')
 current=character('RolePresets_skinA');P.sync({});assert(Uni.preset_info(current).slots[1]and Uni.config(current,{})[part],'Switching back lost preset memory')
 -- Names and deletion affect only one snapshot, preserving automatic work memory.
 Uni.rename_preset(current,1,'出战 A = 测试');assert(Uni.preset_info(current).names[1]=='出战 A = 测试','Unicode preset name did not round-trip')
 local named=files['/loader/config/parts.hide-profiles.ini']
 assert(not pcall(Uni.rename_preset,current,1,'bad\nname')and not pcall(Uni.rename_preset,current,1,string.rep('字',25))and not pcall(Uni.rename_preset,current,1,'   '),'Invalid name accepted')
 assert(files['/loader/config/parts.hide-profiles.ini']==named,'Rejected name altered disk')
 failWrite=true;assert(not pcall(Uni.delete_preset,current,1)and files['/loader/config/parts.hide-profiles.ini']==named,'Failed delete damaged disk');failWrite=false
 Uni.delete_preset(current,1);assert(not Uni.preset_info(current).slots[1]and Uni.preset_info(current).slots[2]and Uni.config(current,{})[part],'Delete affected work or other slots')
 assert(Uni.preset_info(current).names[1]=='预设 1','Delete retained old name')
 P.reset();current=character('RolePresets_skinA');P.sync({});assert(Uni.config(current,{})[part]and not Uni.preset_info(current).slots[1],'Delete damaged restart memory')
 -- Fully visible snapshots must override legacy defaults on restart as well.
 current=character('Role101029_Preset');local legacyEntry=Uni.prepare(current)
 local legacyItem=legacyEntry.items[1];legacyItem.mask.editableGroups.ears_top={[0]=true};legacyEntry.editable.ears_top=true;legacyEntry.labels.ears_top='ears_top'
 Uni.save_preset(current,1,{ears=true});assert(Uni.config(current,{}).ears_top,'Legacy setting omitted from snapshot')
 Uni.reset_current(current);assert(not Uni.config(current,{ears=true,all=true}).ears_top,'Global defaults defeated reset')
 Uni.save_preset(current,2,{ears=true});Uni.load_preset(current,1);assert(Uni.config(current,{}).ears_top,'Legacy snapshot failed to restore')
 Uni.load_preset(current,2);assert(not Uni.config(current,{ears=true}).ears_top,'All-visible snapshot inherited global hidden defaults')
 -- Material-defined clothing arms must be excluded without removing accessories.
 current=character('RoleArms_skinA')
 local cloth=current.renderers[2];cloth.name='mesh_cloth';cloth.sharedMesh.subMeshCount=4
 cloth.sharedMaterials=array({{name='LeftArm'},{name='RightArm'},{name='Cape_Back_A'},{name='LeftArmRibbon'}})
 local read=MeshAccess.read
 MeshAccess.read=function(m)if m==cloth.sharedMesh then return{triangles={
  {vertices={0,1,2},submesh=0},{vertices={0,1,2},submesh=1},
  {vertices={0,1,2},submesh=2},{vertices={0,1,2},submesh=3}}}end;return read(m)end
 local arms=Uni.prepare(current);local rejected,kept=0,0;local saved={}
 for key,label in pairs(arms.labels)do
  local display=PartNames.label(label)
  if display=='服装 · 左侧手臂'or display=='服装 · 右侧手臂'then
   rejected=rejected+1;assert(not arms.editable[key],'Clothing arm editable')
   assert(not pcall(Uni.save,current,key,true),'Clothing arm save accepted')
   saved[#saved+1]=arms.profile..key..'=true'
  elseif display=='服装 · 后侧披风 A'or display=='服装 · 左侧手臂飘带'then
   kept=kept+1;assert(arms.editable[key],'Independent clothing accessory excluded')
  end
 end
 assert(rejected==2 and kept==2,'Arm/accessory material fixture not exercised')
 for _,row in ipairs(P.editor_api.list(current))do assert(row.label~='服装 · 左侧手臂'and row.label~='服装 · 右侧手臂','Arm remains in list')end
 files['/loader/config/parts.hide-profiles.ini']='[parts]\r\n'..table.concat(saved,'\r\n')..'\r\n'
 P.sync({});assert(cloth.sharedMesh.name=='mesh_body','Saved arm hide still changes mesh')
 -- Mirrored sides share editing geometry while A/B/C and mesh identities stay separate.
 local priorRead=MeshAccess.read
 local pairedMeshes={}
 local function mirrored()
  local role=character('RoleMirrored_skinA');local hair=role.renderers[1]
  hair.sharedMesh.subMeshCount=5;hair.bones=array({{name='Spine'}})
  hair.sharedMaterials=array({{name='LeftHairA'},{name='RightHairA'},{name='LeftHairB'},{name='RightHairB'},{name='LeftHairC'}})
  pairedMeshes[hair.sharedMesh]=true;return role
 end
 MeshAccess.read=function(m)
  if not pairedMeshes[m]then return priorRead(m)end
  local triangles={};for sub=0,4 do triangles[#triangles+1]={vertices={0,1,2},submesh=sub}end
  return{triangles=triangles}
 end
 local oldPatch=MeshAccess.patch
 MeshAccess.patch=function(m,data,keep)
  oldPatch(m,data,keep);m.hiddenTriangles={}
  for tri=0,#data.triangles-1 do m.hiddenTriangles[tri]=not keep(tri)end
 end
 current=mirrored();local merged=Uni.prepare(current);local groupA,groupB,solo
 for key in pairs(merged.editable)do local label=PartNames.label(merged.labels[key])
  if label=='头发 · 两侧发束 A'then groupA=key
  elseif label=='头发 · 两侧发束 B'then groupB=key
  elseif label=='头发 · 左侧发束 C'then solo=key end
 end
 assert(groupA and groupB and solo and groupA~=groupB,'Mirrored groups or unpaired C missing')
 local mask=merged.items[1].mask
 assert(mask.groups[groupA][0]and mask.groups[groupA][1]and not mask.groups[groupA][2],'Merged triangle set incorrect')
 assert(mask.groups[groupB][2]and mask.groups[groupB][3],'B sides missing')
 for _,key in ipairs(merged.pairs[groupA])do assert(not merged.editable[key],'Old individual side remains editable')end
 local rows=P.editor_api.list(current);assert(#rows==3,'Merged sides still duplicated in list')
 local children=merged.pairs[groupA];local prefix=merged.profile
 files['/loader/config/parts.hide-profiles.ini']='[parts]\r\n'..prefix..children[1]..'=true\r\n'..prefix..children[2]..'=false\r\n'..prefix..'slot_1_saved=true\r\n'..prefix..'slot_1_name=旧左右预设\r\n'..prefix..'slot_1_'..children[1]..'=true\r\n'
 P.sync({});local cut=current.renderers[1].sharedMesh
 assert(cut.hiddenTriangles[0]and cut.hiddenTriangles[1]and not cut.hiddenTriangles[2],'Legacy work did not hide both sides exclusively')
 Uni.save(current,groupA,false);P.sync({});assert(current.renderers[1].sharedMesh==merged.items[1].orig,'Showing merged group retained old side hide')
 Uni.load_preset(current,1);assert(Uni.config(current,{})[groupA]and Uni.preset_info(current).names[1]=='旧左右预设','Legacy snapshot failed to migrate')
 Uni.save_preset(current,2,{},'两侧存档');Uni.reset_current(current);Uni.load_preset(current,2)
 P.reset();current=mirrored();P.sync({});local loaded=Uni.prepare(current)
 assert(loaded.profile==prefix and loaded.editable[groupA]and Uni.config(current,{})[groupA],'Restart changed pair identity or lost paired snapshot')
 Uni.reset_current(current);P.sync({});assert(not Uni.config(current,{})[groupA],'Reset retained a merged side hide')
 -- Separate left/right renderers pair; unrelated renderer names remain independent.
 local split={items={},labels={},editable={}}
 for index,path in ipairs({'mesh_hair_Left#1','mesh_hair_Right#1','mesh_hair01#1'})do
  local key='split'..index;local label='头发 · '..(index==2 and'右侧'or'左侧')..'发束 A'
  split.labels[key]=label;split.editable[key]=true
  split.items[index]={path=path,mask={groups={[key]={[0]=true}},editableGroups={[key]={[0]=true}},labels={[key]=label},sizes={[key]=1}}}
 end
 local translator=PartNames.label;local names=PartNames;_G.PartNames=nil
 PartGroups.merge_sides(split,translator);_G.PartNames=names
 local pairKey;for key in pairs(split.pairs)do pairKey=key end
 assert(pairKey and split.items[1].mask.editableGroups[pairKey]and split.items[2].mask.editableGroups[pairKey]and split.editable.split3,'Cross-renderer pair mismatch or unrelated mesh merged')
 ctx.write_state('proof.txt','PASS mirrored side union, A/B/C separation, cross-renderer pairing, legacy side migration, paired restart memory, Unicode preset names, invalid name rejection, deletion isolation and atomic failure, preset slot isolation, empty/invalid slots, atomic preset/reset failures, snapshots vs autosave, restart memory, persistent reset, legacy defaults, all visual renderers, proxy exclusion, excluded clothing arms with accessory retention, excluded base/whole parts, per-character and per-costume profiles, switch-back persistence, valid INI newlines, atomic-save failure, source restoration and foreign-writer ownership')
end}
