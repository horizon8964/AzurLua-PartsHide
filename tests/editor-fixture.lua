
local function arr(items)local a={Length=#items};for i,v in ipairs(items)do a[i-1]=v end;return a end
local function vec(x,y,z)return {x=x,y=y,z=z}end
local V2=setmetatable({zero=vec(0,0),one=vec(1,1)},{__call=function(_,...)return vec(...)end})
local V3=setmetatable({zero=vec(0,0,0),one=vec(1,1,1)},{__call=function(_,...)return vec(...)end})
local id=0;local objects={};local failFont=false
local function obj()
 id=id+1;local o={id=id};function o:GetInstanceID()return self.id end;return o
end
local function gameObject(name)
 local go=obj();go.name=name;objects[#objects+1]=go
 local tr=obj();tr.owner=go;function tr:SetParent(p)self.parent=p end;go.transform=tr
 function go:AddComponent(kind)
  if kind=='rect'then return tr end
  local c=obj();c.gameObject=go
  if kind=='button'then c.onClick={AddListener=function(_,fn)c.callback=fn end}end
  return c
 end
 return go
end
local memory={['/game/azurlua-bootstrap.ini']='[Loader]\nLibrary=E:/loader/AzurLuaHost.0.2.2.dll\n',['E:/loader/runtime/bootstrap.lua']='runtime',['E:/loader/config/parts.hide.ini']='[options]\nears_top=false\nunknown_keep=7\nrevision=old\n'}
local path={GetFullPath=function()return'/game/azurlua-bootstrap.ini'end,GetFileName=function(p)return p:match('[^/]+$')end,GetDirectoryName=function(p)return p:match('^(.*)/[^/]+$')end,Combine=function(a,b)return a..'/'..b end}
local file={Exists=function(p)return memory[p]~=nil end,ReadAllText=function(p)return assert(memory[p],p)end,
 WriteAllText=function(p,s,enc)assert(enc=='utf16');memory[p]=s end,
 Replace=function(a,b)assert(memory[b]);memory[b]=memory[a];memory[a]=nil end,Move=function(a,b)memory[b]=memory[a];memory[a]=nil end,Delete=function(p)memory[p]=nil end}
local callbacks={};local U={Vector2=V2,Vector3=V3,Color=function(...)return{...}end,GameObject=gameObject,RectTransform='rect',Font='font',Cursor={lockState=1,visible=false},CursorLockMode={None=0,Locked=2},Application={dataPath='/game/Game_Data',isFocused=true},Object={Destroy=function(o)o.id=0 end},RenderMode={ScreenSpaceOverlay=1},Camera={main={}},Time={realtimeSinceStartup=0},UI={RawImage='raw',Text='text',Image='image',Button='button',GraphicRaycaster='raycaster',CanvasScaler={ScaleMode={ScaleWithScreenSize=1}}}}
U.Canvas={willRenderCanvases=function(op,fn)if op=='+'then callbacks[fn]=true else callbacks[fn]=nil end end}
U.Resources={FindObjectsOfTypeAll=function()return arr({})end,GetBuiltinResource=function()assert(not failFont,'Font failure');return{}end}
V3.up=vec(0,1,0)
local camera=obj();camera.transform=obj();camera.transform.position=vec(0,2,-4);camera.transform.rotation={initial=true,eulerAngles=vec(0,0,0)};camera.nearClipPlane=.3;U.Screen={width=1920,height=1080};U.TextAnchor={MiddleCenter='center'};U.Camera.main=camera
U.Quaternion={Euler=function(x,y,z)return{eulerAngles=vec(x,y,z)}end}
local forbidden=false;local forbidCalls=0;local map=1
_G.C_InputManager_LockReason={RuntimeDebugWindow=5};_G.C_InputManager_MapType={MainInputMap=1}
_G.C_InputManager={GetCurrentInputMapType=function()return map end,GetForbidInput=function()return forbidden end,ForbidInput=function(on,reason,m)assert(reason==5 and m==1);forbidCalls=forbidCalls+1;forbidden=on end}
local left={wasPressedThisFrame=false,wasReleasedThisFrame=false};local pointer=vec(500,500,0)
local middle={wasPressedThisFrame=false,isPressed=false};local delta=vec(0,0);local wheel=vec(0,0)
local right={wasPressedThisFrame=false};U.InputSystem={Mouse={current={leftButton=left,rightButton=right,middleButton=middle,delta={ReadValue=function()return delta end},scroll={ReadValue=function()return wheel end},position={ReadValue=function()return pointer end}}}};U.RectTransformUtility={RectangleContainsScreenPoint=function(_,screen)return screen.x>1400 end}
local keys={};for _,name in ipairs({'w','a','s','d','leftShift','rightShift','leftCtrl','rightCtrl'})do keys[name..'Key']={isPressed=false}end;U.InputSystem.Keyboard={current=keys}
_G.CS={UnityEngine=U,System={IO={Path=path,File=file},Guid={NewGuid=function()return{ToString=function()return'nonce'end}end},Text={Encoding={Unicode='utf16'}}},TMPro={TMP_Text='tmp'}}
_G.typeof=function(x)return x end
U.Transform='transform';U.Animator='animator'
local model=obj();model.transform=obj();model.transform.position=vec(0,0,0);model.transform.rotation={identity=true}
model.transform.localPosition=vec(0,0,0);model.transform.localRotation={identity=true};model.transform.localScale=vec(1,1,1)
local bone=obj();bone.localPosition=vec(0,1,0);bone.localRotation={pose=true};bone.localScale=vec(1,1,1)
local animator=obj();animator.speed=1.25;local stoppedAnimator=obj();stoppedAnimator.speed=0
function model:GetComponentsInChildren(kind)if kind=='transform'then return arr({self.transform,bone})elseif kind=='animator'then return arr({animator,stoppedAnimator})end;return arr({})end
local face=obj();face.weight=42;function face:GetBlendShapeWeight()return self.weight end;function face:SetBlendShapeWeight(_,value)self.weight=value end
local mask={groups={big={[1]=true,[2]=true,[3]=true},small={[1]=true},tie_b={[4]=true},tie_a={[4]=true}}}
_G.Outline={new=function()return{update=function()end,dispose=function()end}end}
local applied,synced=0,0
_G.__AZML_PARTS_HIDE={sync=function(cfg)synced=synced+1;return'active fixture'end,editor_api={apply=function(cfg,group)applied=applied+1;assert(group=='ears_top'and type(cfg.ears_top)=='boolean');return true end,root=function()return model end,items=function()return{{rr=face,orig={blendShapeCount=1}}}end,mask=function()return mask end}}

CS.Lens={Framework={UpdateSource={AddAfterLateUpdateEventHandler=function(fn)callbacks[fn]=true end,RemoveAfterLateUpdateEventHandler=function(fn)callbacks[fn]=nil end}}}
local dynamic={};local preview;local restored=0
local P=_G.__AZML_PARTS_HIDE
P.reset=function()restored=restored+1;return'restored'end
P.editor_api.list=function()return{{key='ears_top',label='耳朵'},{key='g_ab',label='身体'}}end
P.editor_api.config=function(_,cfg)local merged={};for k,v in pairs(cfg)do merged[k]=v end;merged.g_ab=dynamic.g_ab or false;return merged end
P.editor_api.save=function(_,key,value)assert(key=='g_ab');dynamic[key]=value end
local slots,names={},{};local deleteCount=0;local lastSlot=1;local resetCount=0
P.editor_api.preset_info=function()return{last=lastSlot,slots=slots,names=names}end
P.editor_api.save_preset=function(_,slot,cfg,name)slots[slot]={g_ab=cfg.g_ab};names[slot]=name;lastSlot=slot end
P.editor_api.load_preset=function(_,slot)assert(slots[slot]);dynamic.g_ab=slots[slot].g_ab;lastSlot=slot end
P.editor_api.rename_preset=function(_,slot,name)assert(slots[slot]);names[slot]=name end
P.editor_api.delete_preset=function(_,slot)deleteCount=deleteCount+1;slots[slot]=nil;names[slot]=nil end
P.editor_api.reset_current=function()resetCount=resetCount+1;dynamic.g_ab=false end
local failGPU=false
_G.GPU={new=function()
 if failGPU then return nil,'fixture GPU failure'end
 preview={mode='fixture',report={}}
 function preview:select(group,feedback)self.selected=group;self.feedback=feedback or'selected'end
 function preview:visibility(cfg)self.config=cfg end
 function preview:dispose()self.disposed=true end
 return preview
end}
local function collection(items)local a=arr(items);a.Count=#items;return a end
local function binding(path,override)return{path=path,overridePath=override,effectivePath=override or path}end
local attack={bindings=collection({binding('<Mouse>/leftButton'),binding('<Keyboard>/r')})}
local evade={bindings=collection({binding('<Keyboard>/leftShift'),binding('<Mouse>/rightButton','<Mouse>/rightButton')})}
local scroll={bindings=collection({binding('<Mouse>/scroll')})}
local cameraLook={bindings=collection({binding('<Mouse>/delta')})}
local lockTarget={bindings=collection({binding('<Mouse>/middleButton')})}
local uiClick={bindings=collection({binding('<Mouse>/leftButton')})}
local asset={name='InputActions',actionMaps=collection({
 {name='MainInput',actions=collection({attack,evade,scroll,cameraLook,lockTarget})},
 {name='UI',actions=collection({uiClick})}})}
U.InputSystem.InputActionAsset='action-asset'
U.InputSystem.InputActionRebindingExtensions={
 ApplyBindingOverride=function(a,n,v)
  local b=a.bindings[n];local copy={};for k,x in pairs(b)do copy[k]=x end
  if type(v)=='string'then copy.overridePath=v else
   copy.overridePath=v.overridePath;copy.overrideInteractions=v.overrideInteractions;copy.overrideProcessors=v.overrideProcessors
  end
  copy.effectivePath=copy.overridePath or copy.path;a.bindings[n]=copy
 end,
 RemoveBindingOverride=function(a,n)local b=a.bindings[n];a.bindings[n]=binding(b.path)end}
local find=U.Resources.FindObjectsOfTypeAll
U.Resources.FindObjectsOfTypeAll=function(kind)if kind=='action-asset'then return arr({asset})end;return find(kind)end
local function mouse_blocked()
 assert(attack.bindings[0].effectivePath==''and evade.bindings[1].effectivePath=='','Gameplay mouse buttons still bound')
 assert(attack.bindings[1].effectivePath=='<Keyboard>/r'and evade.bindings[0].effectivePath=='','Keyboard binding changed')
 assert(scroll.bindings[0].effectivePath==''and uiClick.bindings[0].effectivePath=='<Mouse>/leftButton','Scroll or UI clicks blocked')
end
local function mouse_restored()
 assert(attack.bindings[0].overridePath==nil and attack.bindings[0].effectivePath=='<Mouse>/leftButton','Default mouse binding not restored')
 assert(evade.bindings[1].overridePath=='<Mouse>/rightButton','Previous custom override lost')
end
return{on_start=function(ctx)
 require('editor-game');local E=P.editor
 local m=P.editor_api.mask('fixture');m.editableGroups={small=m.groups.small};assert(E.group_at('fixture',4)==nil and E.group_at('fixture',1)=='small','Noneditable body still selectable');m.editableGroups=nil
 local initialPosition,initialRotation,initialNear=camera.transform.position,camera.transform.rotation,camera.nearClipPlane
 E.command('open');assert(not E.active,'Host opened editor synchronously');E.render()
 assert(E.active and E.freeLook and not forbidden and forbidCalls==0 and not U.Cursor.visible,'Open blocked gameplay input: '..tostring(E.lastError))
 mouse_blocked()
 assert(E.frozen and animator.speed==0 and stoppedAnimator.speed==0,'Animator freeze failed')
 local pose=bone.localPosition;local root=model.transform.position
 bone.localPosition=vec(4,5,6);model.transform.position=vec(10,0,0);face.weight=77;animator.speed=1
 E.render();assert(bone.localPosition==pose and model.transform.position==root and face.weight==42 and animator.speed==0,'Late motion/facial/root update escaped freeze')
 bone.localPosition=vec(7,8,9);E.camera_render();assert(bone.localPosition==pose,'Render-time secondary motion escaped freeze')
 assert(camera.nearClipPlane==.02,'Close-up near plane not enabled')
 local z=E.orbit.position.z;keys.wKey.isPressed=true;E.render();keys.wKey.isPressed=false
 assert(E.orbit.position.z>z and model.transform.position.z==0,'W failed to move camera or moved character')
 z=E.orbit.position.z;keys.sKey.isPressed=true;E.render();keys.sKey.isPressed=false;assert(E.orbit.position.z<z,'S camera movement failed')
 local x=E.orbit.position.x;keys.aKey.isPressed=true;E.render();keys.aKey.isPressed=false;assert(E.orbit.position.x<x,'A camera movement failed')
 x=E.orbit.position.x;keys.dKey.isPressed=true;E.render();keys.dKey.isPressed=false;assert(E.orbit.position.x>x,'D camera movement failed')
 local y=E.orbit.position.y;keys.leftShiftKey.isPressed=true;E.render();keys.leftShiftKey.isPressed=false;assert(E.orbit.position.y>y,'Shift did not raise camera')
 y=E.orbit.position.y;keys.leftCtrlKey.isPressed=true;E.render();keys.leftCtrlKey.isPressed=false;assert(E.orbit.position.y<y,'Ctrl did not lower camera')
 local before=E.orbit.position.z;E.nameInput.isFocused=true;keys.wKey.isPressed=true;E.render();keys.wKey.isPressed=false;E.nameInput.isFocused=false;assert(E.orbit.position.z==before,'Name typing moved camera')
 local pick=E.pick;E.pick=function(screen)assert(screen.x==960 and screen.y==540,'Free camera did not pick at crosshair')end
 left.wasPressedThisFrame=true;E.render();left.wasPressedThisFrame=false;left.wasReleasedThisFrame=true;E.render();left.wasReleasedThisFrame=false;E.pick=pick
 E.toggle_freeview();assert(not E.freeLook and E.orbit and U.Cursor.visible,'Middle pointer mode failed')
 assert(#E.rows==8 and #E.parts==2,'Universal list unavailable')
 for _,go in ipairs(objects)do assert(go.name~='PickSurface','Fullscreen UI intercepts gameplay mouse/scroll')end
 local pick=E.pick;local picks=0;E.pick=function()picks=picks+1 end
 local function press(x,y)pointer=vec(x,y,0);left.wasPressedThisFrame=true;E.render();left.wasPressedThisFrame=false end
 local function release(x,y)pointer=vec(x,y,0);left.wasReleasedThisFrame=true;E.render();left.wasReleasedThisFrame=false end
 press(500,500);release(502,500);assert(picks==1,'Normal click did not select')
 press(500,500);release(550,500);assert(picks==1,'Camera drag selected a part')
 press(1500,500);release(1500,500);assert(picks==1,'Panel click selected world geometry')
 press(1500,500);release(500,500);assert(picks==1,'Panel drag selected world geometry')
 E.pick=pick

 E.rows[2].button.callback();assert(E.selection=='g_ab'and preview.feedback=='selected','Left selection did not choose the blue selection state')
 E.sync({stale=true});assert(E.right_click({x=500,y=500}));assert(dynamic.g_ab and preview.feedback=='hidden'and E.syncPending==nil,'Right click did not save hidden/orange immediately')
 assert(E.right_click({x=500,y=500}));assert(not dynamic.g_ab and preview.feedback=='shown','Second right click did not restore shown/green')
 E.rows[2].button.callback();assert(preview.feedback=='selected','Reselection failed to reset blue state')
 assert(not E.right_click({x=1500,y=500})and not dynamic.g_ab,'Right click on panel changed the model')
 right.wasPressedThisFrame=true;E.render();right.wasPressedThisFrame=false;assert(dynamic.g_ab and preview.feedback=='hidden','Native right-button event not routed')
 E.render();assert(dynamic.g_ab,'Button hold caused repeated toggles')
 E.save_preset();assert(slots[1]and lastSlot==1,'Save preset control failed')
 E.nameInput.text='战斗造型 A';E.rename_preset();assert(names[1]=='战斗造型 A','Rename control failed')
 E.nameInput.isFocused=true;E.render();assert(attack.bindings[1].effectivePath==''and scroll.bindings[0].effectivePath=='','Typing leaked keyboard or blocked zoom')
 E.nameInput.isFocused=false;E.render();mouse_blocked()
 E.request_delete();assert(deleteCount==0 and E.confirmDeleteButton.interactable,'Delete ran without confirmation')
 E.cancel_delete();assert(not E.confirmDeleteButton.interactable and deleteCount==0,'Cancel delete failed')
 assert(not pcall(E.confirm_delete),'Unarmed deletion accepted')
 E.request_delete();E.choose_preset(1);assert(not E.deleteConfirm,'Slot change retained pending deletion');E.choose_preset(-1)
 E.request_delete();E.confirm_delete();assert(deleteCount==1 and not slots[1]and dynamic.g_ab,'Deletion changed current work')
 E.save_preset()
 E.request_reset();assert(resetCount==0 and E.confirmResetButton.interactable,'Reset executed before confirmation')
 E.cancel_reset();assert(resetCount==0 and not E.confirmResetButton.interactable,'Cancel reset failed')
 assert(not pcall(E.confirm_reset)and resetCount==0,'Unarmed reset accepted')
 E.request_reset();E.choose_preset(1);assert(not E.resetConfirm,'Changing slot kept reset confirmation armed')
 E.choose_preset(-1);E.request_reset();E.confirm_reset();assert(resetCount==1 and not dynamic.g_ab and preview.config.g_ab==false,'Confirmed reset did not update preview')
 E.load_preset();assert(dynamic.g_ab and preview.config.g_ab and not E.selection,'Preset load did not restore saved state/clear selection')
 E.request_reset();E.rows[2].button.callback();assert(not E.resetConfirm,'Selection did not cancel reset confirmation')
 E.rows[1].button.callback();E.toggle_selected();local cfg=memory['E:/loader/config/parts.hide.ini'];assert(cfg:find('ears_top=true',1,true)and cfg:find('unknown_keep=7',1,true)and preview.feedback=='hidden','Legacy precise-mask options lost')
 middle.isPressed=true;middle.wasPressedThisFrame=true;E.render();middle.wasPressedThisFrame=false;middle.isPressed=false
 middle.isPressed=true;E.render();assert(E.freeLook,'Held middle button retriggered switch');middle.isPressed=false
 assert(E.freeLook and E.orbit and U.Cursor.lockState==2 and not U.Cursor.visible,'Middle button did not enter free view')
 assert(lockTarget.bindings[0].effectivePath==''and cameraLook.bindings[0].effectivePath==''and scroll.bindings[0].effectivePath=='','Orbit inputs leaked into gameplay')
 assert(attack.bindings[1].effectivePath=='<Keyboard>/r','Free view blocked keyboard movement')
 local yaw,flightZ=E.orbit.yaw,E.orbit.position.z
 E.rows[2].button.callback();local hidden=dynamic.g_ab;right.wasPressedThisFrame=true;delta=vec(80,-20);wheel=vec(0,120);E.render()
 right.wasPressedThisFrame=false;delta=vec(0,0);wheel=vec(0,0)
 assert(E.orbit.yaw~=yaw and E.orbit.position.z~=flightZ and dynamic.g_ab~=hidden,'Free flight rotation/zoom or editing failed')
 local angle=E.orbit.yaw;E.camera_render();assert(E.orbit.yaw==angle,'Camera render consumed mouse delta twice')
 middle.isPressed=true;middle.wasPressedThisFrame=true;E.render();middle.wasPressedThisFrame=false;middle.isPressed=false
 assert(not E.freeLook and E.orbit and U.Cursor.visible,'Middle button did not return to picking while retaining angle')
 E.render();assert(not E.freeLook,'Held middle button retriggered mode')
 E.command('close');E.render();assert(not E.active and not forbidden and preview.disposed and U.Cursor.lockState==1,'Close did not restore input/material ownership')
 assert(not E.frozen and animator.speed==1.25 and stoppedAnimator.speed==0,'Close did not restore original animator speeds')
 assert(not E.orbit and camera.transform.position==initialPosition and camera.transform.rotation==initialRotation and camera.nearClipPlane==initialNear,'Close did not restore original camera')
 assert(cameraLook.bindings[0].effectivePath=='<Mouse>/delta'and scroll.bindings[0].effectivePath=='<Mouse>/scroll'and lockTarget.bindings[0].effectivePath=='<Mouse>/middleButton','Close did not restore orbit input bindings')
 mouse_restored()
 E.open();animator.speed=.75;E.close();assert(animator.speed==.75,'Close overwrote a foreign animator change');animator.speed=1.25
 E.open();mouse_blocked();U.Time.realtimeSinceStartup=2;U.Application.isFocused=false;E.render();assert(not E.active and not E.orbit and not E.frozen and animator.speed==1.25 and not forbidden,'Focus loss left editing or orbit active');U.Application.isFocused=true
 mouse_restored()
 failFont=true;assert(not E.open()and not E.active and not forbidden,'UI creation failure leaked input ownership');failFont=false
 mouse_restored()
 failGPU=true;assert(not E.open()and not E.frozen and animator.speed==1.25,'GPU failure leaked frozen animation');failGPU=false
 E.open();E.stopRequested=true;E.render();assert(E.stopped and restored==1 and next(callbacks)==nil and not E.frozen and animator.speed==1.25 and not forbidden,'Deferred stop did not restore and unsubscribe')
 mouse_restored()
 assert(forbidCalls==0,'Editor changed the gameplay input lock')
 ctx.write_state('proof.txt','PASS animator/pose/root/facial freeze, secondary-motion pinning, original speed restoration, failure/stop rollback, default free-flight camera, WASD movement, Shift/Ctrl elevation, close-up clipping, editing crosshair, typing isolation, middle-button pointer switch, camera/binding restoration, named presets, guarded deletion, typing isolation, preset controls, preview refresh, reset confirmation/cancel/invalidation, mouse gameplay bindings blocked/restored, keyboard/scroll/UI preserved, gameplay input unlocked, no fullscreen scroll interceptor, click vs camera drag, queued initialization, left selection, blue/green/orange feedback, right-click persistence, panel exclusion, press-edge input, legacy settings, close/focus rollback, failed UI and deferred stop')
end}
