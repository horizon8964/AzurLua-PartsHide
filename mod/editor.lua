return [==[
local P=assert(rawget(_G,'__AZML_PARTS_HIDE'),'PartsHide runtime missing')
local A=assert(P.editor_api,'PartsHide editor API missing')
local U,S=CS.UnityEngine,CS.System
local E={active=false,owned={},overlays={},materials={},selection=nil,message='点击角色配件以选中'}
local labels={ears_top='上方长假兔耳',ears_side='两侧真兔耳',tail='兔子尾巴',hairback='后发飘带',hairfront='前发飘带',ribbon_a='腰侧飘带 A',ribbon_bc='腰后飘带 B/C',ribbon_defg='胸前背后飘带 D/E/F/G',ribbon_h='荷叶边 H',ribbon_arm='袖口飘带',midribbon='主飘带',shoes='鞋饰',head_deco='头饰',neck_deco='颈部装饰',waist_hips='髋部装饰',waist_low='腹部装饰',waist_breast='胸部内侧装饰',shoulder_deco='肩部荷叶边',foot_deco='脚部装饰'}
local function alive(o)
 if o==nil then return false end
 local ok,v=pcall(function()return o:GetInstanceID()end)
 return ok and v~=0 and (not L_CommonUtil or L_CommonUtil.isValid(o))
end
local function destroy(o)if alive(o)then pcall(function()U.Object.Destroy(o)end)end end
local function mouse()
 local ok,v=pcall(function()return CS.UnityEngine.InputSystem.Mouse.current.position:ReadValue()end)
 if ok then return U.Vector3(v.x,v.y,0)end
 return U.Input.mousePosition
end
local function config_path()
 local file=S.IO.Path.GetFullPath(U.Application.dataPath..'/../azurlua-bootstrap.ini')
 local text=S.IO.File.ReadAllText(file)
 local lib=text:match('[\r\n]Library%s*=%s*([^\r\n]+)')
 assert(lib,'AzurLua bootstrap Library missing')
 lib=lib:match('^%s*(.-)%s*$')
 assert(S.IO.Path.GetFileName(lib):match('^AzurLuaHost[%w.%-]*%.dll$'),'Unexpected runtime library')
 local root=S.IO.Path.GetDirectoryName(lib)
 assert(S.IO.File.Exists(S.IO.Path.Combine(root,'runtime/bootstrap.lua')),'Runtime root unavailable')
 return S.IO.Path.Combine(root,'config/parts.hide.ini')
end
local function read_options()
 local path=E.config or config_path();E.config=path
 local values={}
 if S.IO.File.Exists(path)then
  for line in S.IO.File.ReadAllText(path):gmatch('[^\r\n]+')do
   local k,v=line:match('^%s*([%w_.%-]+)%s*=%s*(.-)%s*$')
   if k then values[k]=v end
  end
 end
 return values
end
local function current_cfg()
 local saved=read_options();local cfg={all=saved.all=='true'or saved.all=='1'}
 for key,value in pairs(saved)do cfg[key]=(value=='true'or value=='1')end
 return A.config and A.config(E.model or A.root(),cfg)or cfg
end
local function on(v)return v=='true'or v=='1'or v=='on'or v=='yes'or v=='开'or v=='是'end
local function save_options(changes)
 local values=read_options()
 for k,v in pairs(changes)do assert(k=='all'or labels[k]or k=='ears'or k=='waist_deco'or k=='waist_lowback'or k=='waist_spine','Unknown part');values[k]=v and'true'or'false'end
 local keys={};for k in pairs(values)do keys[#keys+1]=k end;table.sort(keys)
 local lines={'[options]'};for _,k in ipairs(keys)do lines[#lines+1]=k..'='..values[k]end
 local temp=E.config..'.editor-'..S.Guid.NewGuid():ToString('N')
 local ok,err=pcall(function()
  S.IO.File.WriteAllText(temp,table.concat(lines,'\r\n')..'\r\n',S.Text.Encoding.Unicode)
  if S.IO.File.Exists(E.config)then S.IO.File.Replace(temp,E.config,nil)else S.IO.File.Move(temp,E.config)end
 end)
 if S.IO.File.Exists(temp)then pcall(function()S.IO.File.Delete(temp)end)end
 assert(ok,err)
 return values
end
local function safe(fn)
 return function()local ok,err=pcall(fn);if not ok then E.message='操作失败：'..tostring(err):sub(1,160);E.update_label()end end
end
local function clear_selection()
 for _,go in ipairs(E.overlays)do destroy(go)end
 for _,mat in ipairs(E.materials)do destroy(mat)end
 E.overlays={};E.materials={};E.selection=nil
end
local function add_rect(name,parent,x,y,w,h)
 local go=U.GameObject(name);local rt=go:AddComponent(typeof(U.RectTransform));rt:SetParent(parent,false)
 rt.anchorMin=U.Vector2(0,1);rt.anchorMax=U.Vector2(0,1);rt.pivot=U.Vector2(0,1);rt.anchoredPosition=U.Vector2(x,-y);rt.sizeDelta=U.Vector2(w,h)
 return go,rt
end
local function text(parent,value,x,y,w,h,size)
 local go=add_rect('Text',parent,x,y,w,h)
 local t
 if E.font then t=go:AddComponent(typeof(CS.TMPro.TextMeshProUGUI));t.font=E.font;t.fontSize=size;t.enableWordWrapping=true
 else t=go:AddComponent(typeof(U.UI.Text));t.font=U.Resources.GetBuiltinResource(typeof(U.Font),'Arial.ttf');t.fontSize=size end
 t.text=value;t.color=U.Color(1,1,1,1);t.raycastTarget=false
 return t
end
local function button(parent,value,x,y,w,h,callback)
 local go,rt=add_rect('Button',parent,x,y,w,h);local image=go:AddComponent(typeof(U.UI.Image));image.color=U.Color(.12,.22,.28,.98)
 local b=go:AddComponent(typeof(U.UI.Button));b.targetGraphic=image;b.onClick:AddListener(safe(callback))
 local caption=text(rt,value,10,7,w-20,h-8,18)
 return b,caption
end
function E.update_label()
 if not alive(E.caption)then return end
 local name=E.selection and(labels[E.selection]or(A.label and A.label(E.selection))or E.selection)or'未选中'
 local state='';if E.selection then local cfg=current_cfg();state=(cfg.all or cfg[E.selection])and'【已隐藏】'or'【显示中】'end
 local message=E.message:gsub('中键释放鼠标','<color=#FFB45C>中键释放鼠标</color>'):gsub('中键继续观察','<color=#FFB45C>中键继续观察</color>')
 E.caption.text=name..' '..state..'\n'..message
 if alive(E.controlHint)then
  local middle=E.freeLook and'中键释放鼠标'or'中键继续观察'
  E.controlHint.text='WASD 移动 · Shift/Ctrl 升降 · <color=#FFB45C>'..middle..'</color> · F10 退出'
 end
end
local function group_at(layer,triangle)
 local mask=A.mask(layer);if not mask then return nil end
 local best,size
 for key,triangles in pairs(mask.editableGroups or mask.groups)do
  if triangles[triangle]then
   local count=mask.sizes and mask.sizes[key]or 0;if count==0 then for _ in pairs(triangles)do count=count+1 end end
   if not size or count<size or count==size and key<best then best,size=key,count end
  end
 end
 return best
end
E.group_at=group_at
local function select_group(group)
 E.resetConfirm=false;E.deleteConfirm=nil;if E.refresh_presets then E.refresh_presets()end
 clear_selection();E.selection=group
 E.message=group and'左键浅蓝选中；右键切换显隐'or'请左键点击部件，或从列表选择'
 if E.gpu then E.gpu:select(group)end
 E.update_label();if E.update_list then E.update_list()end
end
local function bake_hit(it,ray,limit)
 local rr,original=it.rr,it.orig
 local bounds=rr.bounds;if not Ray.bounds(ray.origin,ray.direction,bounds.min,bounds.max,limit)then return nil end
 local mesh
 local ok,result=pcall(function()
  mesh=U.Mesh();local prior=rr.sharedMesh
  local baked,err=pcall(function()rr.sharedMesh=original;rr:BakeMesh(mesh,false)end)
  rr.sharedMesh=prior;assert(baked,err)
  if mesh.vertexCount==0 then return nil end
  mesh:RecalculateBounds()
  local origin=rr.transform:InverseTransformPoint(ray.origin)
  -- Keep the inverse-transformed direction unnormalised: t remains world distance,
  -- including for nonuniformly scaled renderer transforms.
  local direction=rr.transform:InverseTransformVector(ray.direction)
  local bounds=mesh.bounds
  if not Ray.bounds(origin,direction,bounds.min,bounds.max,limit)then return nil end
  local indices=mesh.triangles
  if it.data then
   if not it.pickIndices then
    local a=S.Array.CreateInstance(typeof(S.Int32),#it.data.triangles*3)
    for tri,t in ipairs(it.data.triangles)do for j=1,3 do a[(tri-1)*3+j-1]=t.vertices[j]end end
    it.pickIndices=a
   end
   indices=it.pickIndices
  end
  return Ray.mesh(mesh.vertices,indices,origin,direction,limit)
 end)
 destroy(mesh)
 assert(ok,result)
 return result
end
function E.pick(screen)
 assert(E.active,'Editor inactive')
 local camera=U.Camera.main;assert(alive(camera),'Main camera unavailable')
 screen=screen or mouse()
 local chosen,chosenName
 -- White preview contours include hidden parts. Prioritise editable geometry,
 -- and allow a small pixel tolerance for thin ribbons without selecting the body.
 for _,offset in ipairs({{0,0},{5,0},{-5,0},{0,5},{0,-5}})do
  local ray=camera:ScreenPointToRay(U.Vector3(screen.x+offset[1],screen.y+offset[2],0))
  local nearest,group,nearestName
  for _,it in ipairs(A.items(E.model))do
   local hit=bake_hit(it,ray,nearest)
   if hit then
    local candidate=group_at(it.layer,hit.triangle)
    if candidate and(not nearest or hit.distance<nearest)then nearest=hit.distance;group=candidate;nearestName=it.rr.name..':'..hit.triangle end
   end
  end
  if group then chosen,chosenName=group,nearestName;break end
 end
 E.lastPick=(chosenName or'no_hit')..':'..(chosen or'none')
 select_group(chosen)
 return chosen or'none'
end
function E.toggle_selected()
 assert(E.selection,'请先点击或从列表选择一个部件')
 E.resetConfirm=false;E.deleteConfirm=nil;if E.refresh_presets then E.refresh_presets()end
 if A.save and(E.selection:match('^g_')or A.is_editable and A.is_editable(E.model,E.selection))then
  local cfg=current_cfg();A.save(E.model,E.selection,not cfg[E.selection],cfg);E.syncPending=nil
  if E.gpu then E.gpu:visibility(current_cfg())end
  E.message=cfg[E.selection]and'已显示（浅绿）并保存'or'已隐藏（浅橙）并保存';if E.gpu then E.gpu:select(E.selection,cfg[E.selection]and'shown'or'hidden')end;E.update_label();E.update_list();return
 end
 local cfg=read_options();assert(not on(cfg.all),'请先在面板取消“整层全隐藏”，再编辑单个配件')
 local changes={ears=false,waist_deco=false,waist_lowback=false,waist_spine=false}
 for key in pairs(labels)do changes[key]=on(cfg[key])end
 if on(cfg.ears)then changes.ears_top=true;changes.ears_side=true end
 if on(cfg.waist_deco)then changes.waist_hips=true;changes.waist_low=true;changes.waist_breast=true end
 if on(cfg.waist_lowback)or on(cfg.waist_spine)then changes.waist_low=true end
 changes[E.selection]=not changes[E.selection]
 local saved=save_options(changes);E.syncPending=nil;local values={all=false,mode=saved.mode=='buffer'and'buffer'or'rebuild'}
 for key in pairs(labels)do values[key]=on(saved[key])end
 if A.config then values=A.config(E.model,values)end
 if E.gpu then E.gpu:visibility(values)else A.apply(values,E.selection)end
 E.outlineNext=0
 E.message=changes[E.selection]and'已隐藏（浅橙）并保存'or'已显示（浅绿）并保存'
 if E.gpu then E.gpu:select(E.selection,changes[E.selection]and'hidden'or'shown')end
 E.update_label();if E.update_list then E.update_list()end
end
function E.right_click(screen)
 screen=screen or mouse()
 if E.panelRect and U.RectTransformUtility.RectangleContainsScreenPoint(E.panelRect,U.Vector2(screen.x,screen.y),nil)then return false end
 if not E.selection then E.message='请先左键选中一个部件';E.update_label();return false end
 E.toggle_selected();return true
end
local function right_pressed()
 local ok,pressed=pcall(function()return CS.UnityEngine.InputSystem.Mouse.current.rightButton.wasPressedThisFrame end)
 if ok then return pressed end
 local old,value=pcall(function()return U.Input.GetMouseButtonDown(1)end)
 return old and value
end
local function left_edge(released)
 local ok,pressed=pcall(function()
  local button=CS.UnityEngine.InputSystem.Mouse.current.leftButton
  if released then return button.wasReleasedThisFrame end
  return button.wasPressedThisFrame
 end)
 if ok then return pressed end
 local old,value=pcall(function()
  if released then return U.Input.GetMouseButtonUp(0)end
  return U.Input.GetMouseButtonDown(0)
 end)
 return old and value
end
local function over_panel(screen)
 return E.panelRect and U.RectTransformUtility.RectangleContainsScreenPoint(E.panelRect,U.Vector2(screen.x,screen.y),nil)
end
local function left_click(screen)
 screen=screen or mouse()
 if left_edge(false)then
  E.leftDown=not over_panel(screen)and{x=screen.x,y=screen.y}or nil
 end
 if left_edge(true)then
  local down=E.leftDown;E.leftDown=nil
  if down and not over_panel(screen)then
   local dx,dy=screen.x-down.x,screen.y-down.y
   if dx*dx+dy*dy<=25 then E.pick(screen)end
  end
 end
end
function E.update_list()
 if not E.rows then return end
 local cfg=current_cfg();local start=((E.page or 1)-1)*8
 for i,row in ipairs(E.rows)do
  local item=E.parts and E.parts[start+i];row.key=item and item.key or nil
  row.label.text=item and((E.selection==item.key and'▶ 'or'')..((cfg.all or cfg[item.key])and'【隐】'or'【显】')..(labels[item.key]or item.label))or''
  row.button.interactable=item~=nil
 end
 if E.pageLabel then E.pageLabel.text=tostring(E.page or 1)..' / '..math.max(1,math.ceil(#(E.parts or{})/8))end
end
function E.refresh_presets()
 if not E.presetLabel then return end
 local info=A.preset_info(E.model);local slot=E.presetSlot or info.last
 E.presetLabel.text=slot..' / 5 '..(info.names and info.names[slot]or('预设 '..slot))..(info.slots[slot]and'【已存档】'or'【空】')
 E.loadPresetButton.interactable=info.slots[slot]
 E.renamePresetButton.interactable=info.slots[slot]
 E.deletePresetButton.interactable=info.slots[slot]
 E.confirmDeleteButton.interactable=E.deleteConfirm==slot
 E.cancelDeleteButton.interactable=E.deleteConfirm~=nil
 E.confirmResetButton.interactable=E.resetConfirm==true
 E.cancelResetButton.interactable=E.resetConfirm==true
 E.resetHint.text=E.deleteConfirm and'确认删除当前预设存档？名称和存档将删除，人物当前编辑保留。'or E.resetConfirm and'确认重置当前角色／装扮的编辑？已有预设存档将保留。'or'编辑自动保存，下次启动自动恢复。重置后仍可加载预设。'
end
local function refresh_visibility()
 E.syncPending=nil;clear_selection()
 if E.gpu then E.gpu:select(nil);E.gpu:visibility(current_cfg())end
 E.update_label();E.update_list();E.refresh_presets()
end
function E.choose_preset(delta)
 E.presetSlot=((E.presetSlot or 1)-1+delta)%5+1;E.resetConfirm=false;E.deleteConfirm=nil;E.refresh_presets();E.refresh_preset_name()
end
function E.save_preset()
 assert(E.active,'Editor inactive')
 A.save_preset(E.model,E.presetSlot,current_cfg(),E.nameInput and E.nameInput.text);E.resetConfirm=false;E.deleteConfirm=nil
 E.message='已存档到预设 '..E.presetSlot..'；当前编辑也已记忆'
 E.update_label();E.refresh_presets()
end
function E.load_preset()
 assert(E.active,'Editor inactive')
 A.load_preset(E.model,E.presetSlot);E.resetConfirm=false;E.deleteConfirm=nil
 E.message='已加载预设 '..E.presetSlot..'；下次启动自动恢复'
 refresh_visibility()
end
function E.request_reset()
 assert(E.active,'Editor inactive');E.deleteConfirm=nil;E.resetConfirm=true;E.refresh_presets()
end
function E.cancel_reset()E.resetConfirm=false;E.refresh_presets()end
function E.confirm_reset()
 assert(E.active and E.resetConfirm,'请先点击重置当前编辑')
 A.reset_current(E.model);E.resetConfirm=false
 E.message='当前编辑已重置并记忆；已有预设存档保留'
 refresh_visibility()
end
function E.refresh_preset_name()
 if E.nameInput then
  local info=A.preset_info(E.model)
  E.nameInput.text=info.names and info.names[E.presetSlot]or('预设 '..E.presetSlot)
 end
end
function E.rename_preset()
 assert(E.active,'Editor inactive')
 A.rename_preset(E.model,E.presetSlot,E.nameInput.text);E.resetConfirm=false;E.deleteConfirm=nil
 E.message='预设名称已保存';E.update_label();E.refresh_presets();E.refresh_preset_name()
end
function E.request_delete()
 assert(E.active,'Editor inactive')
 assert(A.preset_info(E.model).slots[E.presetSlot],'此预设没有存档')
 E.resetConfirm=false;E.deleteConfirm=E.presetSlot;E.refresh_presets()
end
function E.cancel_delete()E.deleteConfirm=nil;E.refresh_presets()end
function E.confirm_delete()
 assert(E.active and E.deleteConfirm==E.presetSlot,'请先点击删除此预设')
 A.delete_preset(E.model,E.presetSlot);E.deleteConfirm=nil
 E.message='预设已删除；人物当前编辑和自动记忆保留'
 E.update_label();E.refresh_presets();E.refresh_preset_name()
end
local function name_input(parent)
 local go,rect=add_rect('PresetName',parent,18,668,354,38)
 local image=go:AddComponent(typeof(U.UI.Image));image.color=U.Color(.08,.1,.12,1)
 local label=text(rect,'',8,5,338,30,18);label.richText=false
 local field
 if E.font then
  field=go:AddComponent(typeof(CS.TMPro.TMP_InputField));field.textViewport=rect
 else field=go:AddComponent(typeof(U.UI.InputField))end
 field.textComponent=label;field.targetGraphic=image;field.characterLimit=24
 return field
end
local function make_ui()
 local fonts=U.Resources.FindObjectsOfTypeAll(typeof(CS.TMPro.TMP_Text))
 for i=0,fonts.Length-1 do if fonts[i].font then E.font=fonts[i].font;break end end
 local go=U.GameObject('AzurLua_PartsEditor');E.ui=go
 local canvas=go:AddComponent(typeof(U.Canvas));canvas.renderMode=U.RenderMode.ScreenSpaceOverlay;canvas.sortingOrder=32760
 go:AddComponent(typeof(U.UI.GraphicRaycaster))
 local scaler=go:AddComponent(typeof(U.UI.CanvasScaler));scaler.uiScaleMode=U.UI.CanvasScaler.ScaleMode.ScaleWithScreenSize;scaler.referenceResolution=U.Vector2(1920,1080);scaler.matchWidthOrHeight=.5
 local reticle,reticleRect=add_rect('Aim',go.transform,-12,-12,24,24);reticleRect.anchorMin=U.Vector2(.5,.5);reticleRect.anchorMax=U.Vector2(.5,.5)
 E.reticle=text(reticleRect,'+',0,0,24,24,20);E.reticle.enabled=false
 if E.font then E.reticle.alignment=CS.TMPro.TextAlignmentOptions.Center else E.reticle.alignment=U.TextAnchor.MiddleCenter end
 local panel,panelRect=add_rect('Panel',go.transform,-540,24,516,932);panelRect.anchorMin=U.Vector2.one;panelRect.anchorMax=U.Vector2.one
 E.panelRect=panelRect
 local bg=panel:AddComponent(typeof(U.UI.Image));bg.color=U.Color(.055,.075,.1,.96)
 text(panelRect,'部件显隐编辑',18,14,480,34,24)
 E.caption=text(panelRect,'',18,56,480,110,18)
 if E.font then E.caption.richText=true else E.caption.supportRichText=true end
 button(panelRect,'隐藏／显示选中部件',18,176,244,40,E.toggle_selected)
 button(panelRect,'退出编辑',374,176,124,40,function()E.close()end)
 E.controlHint=text(panelRect,'',18,230,480,28,16)
 if E.font then E.controlHint.richText=true else E.controlHint.supportRichText=true end
 E.rows={};E.parts=A.list and A.list(E.model)or{};E.page=1
 for i=1,8 do
  local row={};E.rows[i]=row
  row.button,row.label=button(panelRect,'',18,268+(i-1)*32,480,30,function()if row.key then select_group(row.key)end end)
  row.label.fontSize=15
 end
 button(panelRect,'上一页',18,538,120,36,function()E.page=math.max(1,E.page-1);E.update_list()end)
 E.pageLabel=text(panelRect,'',218,544,90,26,16)
 button(panelRect,'下一页',378,538,120,36,function()E.page=math.min(math.max(1,math.ceil(#E.parts/8)),E.page+1);E.update_list()end)
 if A.preset_info then
  E.presetSlot=A.preset_info(E.model).last;E.resetConfirm=false
  text(panelRect,'角色预设 · 按当前装扮独立存档',18,586,480,28,18)
  button(panelRect,'上一项',18,624,80,36,function()E.choose_preset(-1)end)
  E.presetLabel=text(panelRect,'',112,630,298,28,18)
  button(panelRect,'下一项',418,624,80,36,function()E.choose_preset(1)end)
  E.presetLabel.richText=false
  E.nameInput=name_input(panelRect)
  E.renamePresetButton=button(panelRect,'重命名',388,668,110,38,E.rename_preset)
  button(panelRect,'保存到此预设',18,716,230,38,E.save_preset)
  E.loadPresetButton=button(panelRect,'加载此预设',268,716,230,38,E.load_preset)
  E.deletePresetButton=button(panelRect,'删除此预设',18,764,230,38,E.request_delete)
  E.confirmDeleteButton=button(panelRect,'确认删除',268,764,110,38,E.confirm_delete)
  E.cancelDeleteButton=button(panelRect,'取消',388,764,110,38,E.cancel_delete)
  button(panelRect,'重置当前编辑',18,812,230,38,E.request_reset)
  E.confirmResetButton=button(panelRect,'确认重置',268,812,110,38,E.confirm_reset)
  E.cancelResetButton=button(panelRect,'取消',388,812,110,38,E.cancel_reset)
  E.resetHint=text(panelRect,'',18,862,480,58,16)
  E.refresh_presets();E.refresh_preset_name()
 end
 E.update_label();E.update_list()
end
local function binding_api()
 local extensions=U.InputSystem.InputActionRebindingExtensions
 if extensions.ApplyBindingOverride then return extensions end
 if E.bindingApi then return E.bindingApi end
 -- These extension methods exist in the game but are absent from its Lua wrappers.
 local methods=typeof(extensions):GetMethods(S.Enum.Parse(typeof(S.Reflection.BindingFlags),'Public, Static'))
 local applyString,applyBinding,remove
 for i=0,methods.Length-1 do
  local m=methods[i];local args=m:GetParameters()
  if args.Length>=2 and args[0].ParameterType.FullName=='UnityEngine.InputSystem.InputAction'then
   if m.Name=='ApplyBindingOverride'and args.Length==3 and args[1].ParameterType.FullName=='System.Int32'then
    if args[2].ParameterType.FullName=='System.String'then applyString=m else applyBinding=m end
   elseif m.Name=='RemoveBindingOverride'and args.Length==2 and args[1].ParameterType.FullName=='System.Int32'then remove=m end
  end
 end
 assert(applyString and applyBinding and remove,'Mouse binding API unavailable')
 local function invoke(method,action,index,value,count)
  local args=S.Array.CreateInstance(typeof(S.Object),count)
  args[0]=action
  -- Array.Copy boxes an Int32 directly; Lua numbers would otherwise become Double.
  local number=S.Array.CreateInstance(typeof(S.Int32),1);number[0]=index
  S.Array.Copy(number,0,args,1,1)
  if count==3 then args[2]=value end
  method:Invoke(nil,S.Reflection.BindingFlags.Default,nil,args,nil)
 end
 E.bindingApi={ApplyBindingOverride=function(action,index,value)
  invoke(type(value)=='string'and applyString or applyBinding,action,index,value,3)
 end,RemoveBindingOverride=function(action,index)invoke(remove,action,index,nil,2)end}
 return E.bindingApi
end
local flightKeys={w=true,a=true,s=true,d=true,shift=true,leftshift=true,rightshift=true,ctrl=true,leftctrl=true,rightctrl=true}
local function block_game_mouse(kind)
 kind=kind or'mouse'
 local input=U.InputSystem
 local extensions=binding_api()
 E[kind..'Bindings']={}
 local assets=U.Resources.FindObjectsOfTypeAll(typeof(input.InputActionAsset))
 for i=0,assets.Length-1 do
  local asset=assets[i]
  if asset.name=='InputActions'then
   local maps=asset.actionMaps
   for j=0,maps.Count-1 do
    local map=maps[j]
    -- UI click actions must remain available to the editor's buttons.
    if map.name~='UI'and map.name~='GamepadUI'then
     local actions=map.actions
     for k=0,actions.Count-1 do
      local action=actions[k];local bindings=action.bindings
      for n=0,bindings.Count-1 do
       local binding=bindings[n];local path=(binding.effectivePath or''):lower()
       if kind=='keyboard'and path:find('<keyboard>/',1,true)==1 or kind=='mouse'and(path=='<mouse>/leftbutton'or path=='<mouse>/rightbutton'or path=='<mouse>/middlebutton')or kind=='camera'and(path=='<mouse>/delta'or path:find('<mouse>/scroll',1,true)==1)or kind=='fly'and flightKeys[path:match('^<keyboard>/(.+)$')]then
        local owned=E[kind..'Bindings'];owned[#owned+1]={action=action,index=n,original=binding}
        extensions.ApplyBindingOverride(action,n,'')
       end
      end
     end
    end
   end
  end
 end
end
local function restore_game_mouse(kind)
 kind=kind or'mouse'
 local owned=E[kind..'Bindings']
 if not owned or #owned==0 then return end
 local extensions=binding_api()
 local failed={}
 for _,saved in ipairs(owned)do
  local ok=pcall(function()
   -- Restore only bindings still carrying our temporary empty override.
   if saved.action.bindings[saved.index].overridePath==''then
    extensions.RemoveBindingOverride(saved.action,saved.index)
    local b=saved.original
    if b.overridePath~=nil or b.overrideInteractions~=nil or b.overrideProcessors~=nil then
     extensions.ApplyBindingOverride(saved.action,saved.index,b)
    end
   end
  end)
  if not ok then failed[#failed+1]=saved end
 end
 E[kind..'Bindings']=failed
 assert(#failed==0,'Unable to restore editor input bindings')
end
local function middle_pressed()
 local ok,down=pcall(function()return U.InputSystem.Mouse.current.middleButton.isPressed end)
 if ok and type(down)=='boolean'then
  local pressed=down and not E.middleDown;E.middleDown=down;return pressed
 end
 local good,value=pcall(function()return U.InputSystem.Mouse.current.middleButton.wasPressedThisFrame end)
 if good then return value end
 local old,pressed=pcall(function()return U.Input.GetMouseButtonDown(2)end)
 return old and pressed
end
function E.toggle_freeview()
 assert(E.active,'Editor inactive')
 if E.nameInput and E.nameInput.isFocused then return false end
 if not E.orbit then
  local camera=U.Camera.main;assert(alive(camera),'Main camera unavailable')
  local pos,rotation=camera.transform.position,camera.transform.rotation
  local angles=rotation.eulerAngles;local pitch=angles.x
  if pitch>180 then pitch=pitch-360 end
  E.orbit={camera=camera,originalPosition=pos,originalRotation=rotation,originalNear=camera.nearClipPlane,
   position={x=pos.x,y=pos.y,z=pos.z},yaw=angles.y,pitch=math.max(-89,math.min(89,pitch))}
  block_game_mouse('camera');block_game_mouse('fly')
 end
 E.freeLook=not E.freeLook;E.leftDown=nil;E.resetConfirm=false;E.deleteConfirm=nil
 E.message=E.freeLook and'WASD 移动 · Shift 上升 / Ctrl 下降 · 左键选中 / 右键显隐；中键释放鼠标'or'鼠标点选：左键选中 · 右键显隐；WASD 移动相机，中键继续观察'
 U.Cursor.lockState=E.freeLook and U.CursorLockMode.Locked or U.CursorLockMode.None;U.Cursor.visible=not E.freeLook
 if E.reticle then E.reticle.enabled=E.freeLook end
 E.update_label();E.refresh_presets();return true
end
function E.orbit_pose()
 local view=E.orbit;if not view then return end
 if not alive(view.camera)or U.Camera.main~=view.camera then E.close('camera');return end
 local p=view.position;local position=U.Vector3(p.x,p.y,p.z)
 local rotation=U.Quaternion.Euler(view.pitch,view.yaw,0)
 view.camera.transform.position=position;view.camera.transform.rotation=rotation
 view.camera.nearClipPlane=.02
 view.appliedPosition=position;view.appliedRotation=rotation
end
local function held(name)
 local ok,value=pcall(function()return U.InputSystem.Keyboard.current[name..'Key'].isPressed end)
 if ok then return value==true end
 local aliases={leftShift='left shift',rightShift='right shift',leftCtrl='left ctrl',rightCtrl='right ctrl'}
 local good,pressed=pcall(function()return U.Input.GetKey(aliases[name]or name)end)
 return good and pressed
end
local function orbit_input(typing)
 local view=E.orbit;if not view or typing then return end
 if E.freeLook then
  local ok,delta=pcall(function()return U.InputSystem.Mouse.current.delta:ReadValue()end)
  if ok then
   view.yaw=(view.yaw+delta.x*.06)%360
   view.pitch=math.max(-89,math.min(89,view.pitch-delta.y*.06))
  end
 end
 local yaw,pitch=view.yaw*math.pi/180,view.pitch*math.pi/180
 local fx,fy,fz=math.cos(pitch)*math.sin(yaw),-math.sin(pitch),math.cos(pitch)*math.cos(yaw)
 local forward=(held('w')and 1 or 0)-(held('s')and 1 or 0)
 local side=(held('d')and 1 or 0)-(held('a')and 1 or 0)
 local up=((held('leftShift')or held('rightShift'))and 1 or 0)-((held('leftCtrl')or held('rightCtrl'))and 1 or 0)
 local x,y,z=fx*forward+math.cos(yaw)*side,fy*forward+up,fz*forward-math.sin(yaw)*side
 local length=math.sqrt(x*x+y*y+z*z)
 if length>0 then
  local step=1.2*math.min(.05,math.max(0,U.Time.unscaledDeltaTime or 1/60))/length
  view.position.x=view.position.x+x*step;view.position.y=view.position.y+y*step;view.position.z=view.position.z+z*step
 end
 local screen=mouse()
 if E.freeLook or not over_panel(screen)then
  local ok,wheel=pcall(function()return U.InputSystem.Mouse.current.scroll:ReadValue().y end)
  if ok and wheel~=0 then
   local step=math.max(-10,math.min(10,wheel/120))*.12
   view.position.x=view.position.x+fx*step;view.position.y=view.position.y+fy*step;view.position.z=view.position.z+fz*step
  end
 end
end
local function restore_orbit()
 local view=E.orbit;E.orbit=nil;E.freeLook=false
 if view and alive(view.camera)then
  local tr=view.camera.transform
  tr.position=view.originalPosition;tr.rotation=view.originalRotation
  view.camera.nearClipPlane=view.originalNear
 end
 restore_game_mouse('camera');E.cameraBindings=nil;restore_game_mouse('fly');E.flyBindings=nil
end
function E.freeze_character()
 local root=E.model.transform
 local frozen={model=E.model,root=root,position=root.position,rotation=root.rotation,
  localPosition=root.localPosition,localRotation=root.localRotation,animators={},transforms={},renderers={}}
 E.frozen=frozen
 -- Capture before preview objects are created, including secondary-motion bones.
 local transforms=E.model:GetComponentsInChildren(typeof(U.Transform),true)
 for i=0,transforms.Length-1 do
  local tr=transforms[i]
  frozen.transforms[#frozen.transforms+1]={transform=tr,position=tr.localPosition,rotation=tr.localRotation,scale=tr.localScale}
 end
 local animators=E.model:GetComponentsInChildren(typeof(U.Animator),true)
 for i=0,animators.Length-1 do
  local animator=animators[i];frozen.animators[#frozen.animators+1]={animator=animator,speed=animator.speed};animator.speed=0
 end
 for _,it in ipairs(A.items(E.model))do
  if it.rr and it.orig and it.orig.blendShapeCount>0 then
   local record={renderer=it.rr,weights={}};frozen.renderers[#frozen.renderers+1]=record
   for index=0,it.orig.blendShapeCount-1 do record.weights[index]=it.rr:GetBlendShapeWeight(index)end
  end
 end
end
function E.freeze_update()
 local frozen=E.frozen;if not frozen then return end
 for _,record in ipairs(frozen.animators)do
  if alive(record.animator)and record.animator.speed~=0 then record.animator.speed=0 end
 end
 for _,record in ipairs(frozen.transforms)do
  local tr=record.transform
  if alive(tr)then
   if tr.localPosition~=record.position then tr.localPosition=record.position end
   if tr.localRotation~=record.rotation then tr.localRotation=record.rotation end
   if tr.localScale~=record.scale then tr.localScale=record.scale end
  end
 end
 if alive(frozen.root)then frozen.root.position=frozen.position;frozen.root.rotation=frozen.rotation end
 for _,record in ipairs(frozen.renderers)do
  if alive(record.renderer)then for index,weight in pairs(record.weights)do
   if record.renderer:GetBlendShapeWeight(index)~=weight then record.renderer:SetBlendShapeWeight(index,weight)end
  end end
 end
end
local function restore_character()
 local frozen=E.frozen;E.frozen=nil;if not frozen then return end
 for _,record in ipairs(frozen.animators)do
  if alive(record.animator)and record.animator.speed==0 then record.animator.speed=record.speed end
 end
 -- Remove any local offset used to hold the visual root in world space.
 if alive(frozen.root)then
  frozen.root.localPosition=frozen.localPosition;frozen.root.localRotation=frozen.localRotation
 end
end
function E.close(reason)
 E.closeReason=reason or'manual';E.active=false
 restore_character();restore_orbit()
 restore_game_mouse('keyboard');E.keyboardBindings=nil;restore_game_mouse()
 if E.gpu then E.gpu:dispose();E.gpu=nil end
 clear_selection();destroy(E.ui);E.ui=nil;E.caption=nil;E.controlHint=nil;E.rows=nil;E.parts=nil;E.pageLabel=nil;E.panelRect=nil
 E.reticle=nil;E.leftDown=nil;E.middleDown=nil;E.resetConfirm=false;E.deleteConfirm=nil;E.nameInput=nil;E.presetSlot=nil;E.presetLabel=nil;E.resetHint=nil
 E.renamePresetButton=nil;E.deletePresetButton=nil;E.confirmDeleteButton=nil;E.cancelDeleteButton=nil
 E.loadPresetButton=nil;E.confirmResetButton=nil;E.cancelResetButton=nil
 if E.cursor and C_InputManager.GetCurrentInputMapType()==E.inputMap then
  if U.Cursor.lockState==U.CursorLockMode.None or U.Cursor.lockState==U.CursorLockMode.Locked then U.Cursor.lockState=E.cursor.lock end
  U.Cursor.visible=E.cursor.visible
 end
 E.cursor=nil;E.model=nil
 if E.lastCfg then E.syncPending=E.lastCfg end
 return 'editor closed'
end
function E.open()
 if E.active then return'editor active'end
 E.lastError=nil;E.lastFailure=nil;E.closeReason=nil
 local fp=rawget(_G,'__AZURLUA_FIRSTPERSON');assert(not(fp and fp.active),'请先按 F7 还原第三人称')
 local model=A.root();assert(model and #A.items(model)>0,'需要当前角色模型就绪')
 local ok,err=pcall(function()
  E.config=config_path();E.model=model;E.inputMap=C_InputManager.GetCurrentInputMapType()
  E.cursor={lock=U.Cursor.lockState,visible=U.Cursor.visible}
  assert(not C_InputManager.GetForbidInput(C_InputManager_LockReason.RuntimeDebugWindow),'已有调试界面占用输入')
  block_game_mouse()
  U.Cursor.lockState=U.CursorLockMode.None;U.Cursor.visible=true
  E.active=true;E.message='浅蓝选中 · 浅绿显示 · 浅橙隐藏；半透明白色区域不可编辑';make_ui()
  E.freeze_character();E.freeze_update()
  local cfg=current_cfg()
  E.stage='gpu-start';A.trace=function(stage)E.stage=stage end
  local gpu,gpuError=GPU.new(A,model,cfg);assert(gpu,gpuError);E.gpu=gpu;A.trace=nil;E.stage='gpu-ready';E.gpuReport=table.concat(E.gpu.report,'\n\n')
  E.toggle_freeview();E.orbit_pose()
  E.inputMap=C_InputManager.GetCurrentInputMapType();E.settleUntil=U.Time.realtimeSinceStartup+1
 end)
 if not ok then E.lastError=tostring(err);E.lastFailure=E.lastError;pcall(E.close,'open-error');return nil,E.lastError end
 return'editor active: click a character accessory'
end
function E.command(action)
 assert(action=='open'or action=='close'or action=='toggle','Unknown editor action')
 E.lastCommand=action;E.pending=action;E.lastError=nil;return'editor request queued: '..action
end
function E.sync(cfg)
 E.refresh=math.max(5,math.min(60,tonumber(cfg.refresh_hz)or 30))
 E.lastCfg=cfg;E.syncPending=cfg
 return E.lastSync or'waiting editor geometry update'
end
E.render=function()
 if E.stopRequested then
  local ok,err=pcall(function()E.close();E.pending=nil;E.syncPending=nil;P.reset();E.dispose()end)
  E.stopped=ok;E.stopFailure=not ok and tostring(err)or nil;return
 end
 E.frames=(E.frames or 0)+1
 if E.syncPending then
  local cfg=E.syncPending;E.syncPending=nil
  local ok,result=pcall(function()if E.gpu then E.gpu:visibility(A.config and A.config(E.model,cfg)or cfg);E.update_label();E.update_list();return'active GPU editor'else return P.sync(cfg)end end)
  E.lastSync=ok and result or('warn geometry '..tostring(result))
 end
 if E.pending then
  local action=E.pending;E.pending=nil;E.processed=action
  local ok,err=pcall(function()if action=='close'or(action=='toggle'and E.active)then E.close()else E.open()end end)
  if not ok then E.lastError=tostring(err);E.lastFailure=E.lastError;pcall(E.close,'callback-error')end
 end
 if not E.active then return end
 local ok,err=pcall(function()
  local fp=rawget(_G,'__AZURLUA_FIRSTPERSON')
  local now=U.Time.realtimeSinceStartup
  local settling=now<(E.settleUntil or 0)
  if settling then E.inputMap=C_InputManager.GetCurrentInputMapType()end
  if not U.Application.isFocused and not settling then E.close('focus');return end
  if not alive(E.model)or A.root()~=E.model then E.close('model');return end
  if fp and fp.active then E.close('first-person');return end
  if C_InputManager.GetCurrentInputMapType()~=E.inputMap and not settling then E.close('input-map');return end
  E.freeze_update()
  U.Cursor.lockState=E.freeLook and U.CursorLockMode.Locked or U.CursorLockMode.None;U.Cursor.visible=not E.freeLook
  if E.gpu and E.gpu.lastError then error(E.gpu.lastError)end
  local typing=E.nameInput and E.nameInput.isFocused
  if typing and not E.keyboardBindings then block_game_mouse('keyboard')
  elseif not typing and E.keyboardBindings then restore_game_mouse('keyboard');E.keyboardBindings=nil end
  if not typing and middle_pressed()then E.toggle_freeview()end
  orbit_input(typing);E.orbit_pose()
  if not E.active then return end
  if not typing then
   local screen=E.freeLook and U.Vector3(U.Screen.width/2,U.Screen.height/2,0)or mouse()
   left_click(screen)
   if right_pressed()then E.right_click(screen)end
  end
  if E.gpu and E.gpu.animate then E.gpu:animate()end
  -- Native skinning and blend shapes follow the original renderer.
 end)
 if not ok then E.lastError=tostring(err);E.lastFailure=E.lastError;pcall(E.close,'callback-error')end
end
function E.describe()return(E.active and'on'or'off')..';selected='..(E.selection or'none')..';stage='..(E.stage or'none')..';cmd='..(E.lastCommand or'none')..'/'..(E.processed or'none')..';close='..(E.closeReason or'none')..';failure='..(E.lastFailure or'none')..';frozen='..(E.frozen and'on'or'off')..';view='..(E.freeLook and'fly'or'pointer')..';backend='..(E.gpu and E.gpu.mode or'gpu-idle')..';pick='..(E.lastPick or'none')end
function E.dispose()
 E.close();E.pending=nil;E.syncPending=nil
 if E.registered then CS.Lens.Framework.UpdateSource.RemoveAfterLateUpdateEventHandler(E.render);E.registered=false end
 if E.cameraRegistered then U.Canvas.willRenderCanvases('-',E.camera_render);E.cameraRegistered=false end
end
E.camera_render=function()
 if not E.active or not E.orbit then return end
 local ok,err=pcall(function()
  if A.root()~=E.model then E.close('model');return end
  E.freeze_update();E.orbit_pose()
 end)
 if not ok then E.lastError=tostring(err);E.lastFailure=E.lastError;pcall(E.close,'camera-error')end
end
U.Canvas.willRenderCanvases('+',E.camera_render);E.cameraRegistered=true
CS.Lens.Framework.UpdateSource.AddAfterLateUpdateEventHandler(E.render,'AzurLua PartsHide editor');E.registered=true
P.editor=E
return true
]==]
