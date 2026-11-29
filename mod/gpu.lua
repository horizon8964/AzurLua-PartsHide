return [==[
local GPU={}
function GPU.new(A,model,config)
 local U,S,R=CS.UnityEngine,CS.System,CS.UnityEngine.Rendering
 local self={layers={},selected=nil,report={},active=true,mode='native-edit-transparency-v1'}
 local transparentShader=U.Shader.Find('Lens Render Pipeline/Effect/Common')
 if not transparentShader then
  local shaders=U.Resources.FindObjectsOfTypeAll(typeof(U.Shader))
  for i=0,shaders.Length-1 do if shaders[i].name=='Lens Render Pipeline/Effect/Common'then transparentShader=shaders[i];break end end
 end
 assert(transparentShader,'Native unlit preview material unavailable')
 self.mode='universal-unlit-alpha-v4'
 self.report[#self.report+1]='alpha shader='..transparentShader.name..' supported='..tostring(transparentShader.isSupported)
 local function array(values)
  local a=S.Array.CreateInstance(typeof(S.Int32),#values)
  for i,v in ipairs(values)do a[i-1]=v end
  return a
 end
 local function add_triangle(list,indices,tri)for j=0,2 do list[#list+1]=indices[tri*3+j]end end
 local colors={base=U.Color(1,1,1,1),shown=U.Color(.62,1,.72,1),hidden=U.Color(1,.72,.43,1),selected=U.Color(.48,.80,1,1)}
 local function set_alpha(part,alpha,state)
  state=state or'shown'
  if part.alpha==alpha and part.state==state then return end;part.alpha=alpha;part.state=state
  part.renderer.enabled=alpha>0
  part.block:SetFloat('_AlphaIntensity',alpha);part.block:SetFloat('_FadeClip',1);part.block:SetFloat('_FadeControl',1);part.block:SetFloat('_FadeSelf',1);part.block:SetFloat('_FXFadeControl',1)
  part.block:SetColor('_Color',colors[state]);part.block:SetColor('_ColorBack',colors[state])
  part.renderer:SetPropertyBlock(part.block)
 end
 local function preview(d,name)
  local mesh=MeshAccess.clone(d.item,'preview_'..name)
  MeshAccess.patch(mesh,d.item.data,function()return false end)
  local go=U.GameObject('AzurLua_Preview_'..name);go.layer=d.rr.gameObject.layer;go.transform:SetParent(d.rr.transform,false)
  local part={mesh=mesh,go=go,materials={}};d.parts[#d.parts+1]=part
  local rr=go:AddComponent(typeof(U.SkinnedMeshRenderer));part.renderer=rr
  rr.sharedMesh=mesh;rr.bones=d.rr.bones;rr.rootBone=d.rr.rootBone;rr.localBounds=d.rr.localBounds;rr.updateWhenOffscreen=true
  rr.renderingLayerMask=d.rr.renderingLayerMask;rr.shadowCastingMode=R.ShadowCastingMode.Off;rr.receiveShadows=false
  local materials=d.rr.sharedMaterials;part.originalMaterials=materials;local own=S.Array.CreateInstance(typeof(U.Material),materials.Length)
  for i=0,materials.Length-1 do
   local source=materials[i];local m=U.Material(transparentShader);own[i]=m;part.materials[#part.materials+1]=m;m.renderQueue=4999
   local values={_SrcBlend=5,_DstBlend=10,_SrcBlendAlpha=1,_ZWriteMode=0,_Cull=2,_AlphaMulti=0,_AlphaClip=0,_UseTexcoord=0,_ZTest=8,_StencilComp=8,_StencilRef=0,_UseVertexColor=0,_UseAdditionalLights=0,_Layer1PreMultiAlpha=0,_Layer1Intensity=1,_Layer1Panner=0,_UseFog=0,_Fade=0,_FadeClip=1,_FadeControl=1,_FadeSelf=1,_FXFadeControl=1}
   for key,value in pairs(values)do if m:HasProperty(key)then m:SetFloat(key,value)end end
   m:SetColor('_Color',U.Color(1,1,1,1));m:SetColor('_ColorBack',U.Color(1,1,1,1))
   m:SetTexture('_Layer1Map',U.Texture2D.whiteTexture)
  end
  rr.sharedMaterials=own;part.transparentMaterials=own
  part.block=U.MaterialPropertyBlock()
  set_alpha(part,.10)
  return part
 end
 local function backdrop()
  local camera=assert(U.Camera.main,'Main camera unavailable')
  local go=U.GameObject.CreatePrimitive(U.PrimitiveType.Quad);self.backdrop={go=go,camera=camera}
  go.name='AzurLua_Editor_BlackBackground';go.layer=A.items(model)[1].rr.gameObject.layer
  local collider=go:GetComponent(typeof(U.Collider));if collider then U.Object.Destroy(collider)end
  local rr=go:GetComponent(typeof(U.MeshRenderer))
  rr.shadowCastingMode=R.ShadowCastingMode.Off;rr.receiveShadows=false
  rr.renderingLayerMask=A.items(model)[1].rr.renderingLayerMask
  local material=U.Material(transparentShader);self.backdrop.material=material;material.renderQueue=4998
  local values={_SrcBlend=1,_DstBlend=0,_SrcBlendAlpha=1,_ZWriteMode=0,_Cull=0,_ZTest=8,_AlphaIntensity=1,_AlphaMulti=0,_AlphaClip=0,_UseTexcoord=0,_UseVertexColor=0,_UseAdditionalLights=0,_Layer1PreMultiAlpha=0,_Layer1Intensity=1,_Layer1Panner=0,_UseFog=0,_Fade=0,_FadeClip=1,_FadeControl=1,_FadeSelf=1,_FXFadeControl=1}
  for key,value in pairs(values)do if material:HasProperty(key)then material:SetFloat(key,value)end end
  material:SetColor('_Color',U.Color(0,0,0,1));material:SetColor('_ColorBack',U.Color(0,0,0,1))
  material:SetTexture('_Layer1Map',U.Texture2D.whiteTexture);rr.sharedMaterial=material
 end
 local function fit_backdrop()
  local camera=U.Camera.main;local bg=self.backdrop
  if not bg or not camera then return end
  bg.camera=camera;bg.go.transform:SetParent(camera.transform,false)
  local z=camera.nearClipPlane+.01
  local half=camera.orthographic and camera.orthographicSize or z*math.tan(camera.fieldOfView*math.pi/360)
  bg.go.transform.localPosition=U.Vector3(0,0,z);bg.go.transform.localRotation=U.Quaternion.identity
  bg.go.transform.localScale=U.Vector3(half*camera.aspect*2.1,half*2.1,1)
 end
 function self:rebuild()
  for _,d in ipairs(self.layers)do
   local visible,hidden,selected={},{},{}
   local selectedHidden=false
   for tri=0,d.mask.ntri-1 do
    local keys=d.memberships[tri]
    if keys then
     local hide=self.config.all or false
     for _,key in ipairs(keys)do if self.config[key]then hide=true;break end end
     local chosen=self.selected and d.mask.groups[self.selected]and d.mask.groups[self.selected][tri]
     if chosen then selected[tri]=true
     elseif hide then hidden[tri]=true else visible[tri]=true end
    end
   end
   MeshAccess.patch(d.visible.mesh,d.item.data,function(tri)return visible[tri]end)
   MeshAccess.patch(d.hidden.mesh,d.item.data,function(tri)return hidden[tri]end)
   MeshAccess.patch(d.selected.mesh,d.item.data,function(tri)return selected[tri]end)
   set_alpha(d.visible,.10,'shown');set_alpha(d.hidden,.10,'hidden');set_alpha(d.selected,self.feedback and .10 or 1,self.feedback or'selected')
   d.visible.renderer.enabled=next(visible)~=nil;d.hidden.renderer.enabled=next(hidden)~=nil;d.selected.renderer.enabled=next(selected)~=nil
  end
 end
 function self:animate()
  fit_backdrop()
  for _,d in ipairs(self.layers)do
   for i=0,d.item.orig.blendShapeCount-1 do
    local value=d.rr:GetBlendShapeWeight(i)
    if d.shapes[i]~=value then for _,part in ipairs(d.parts)do part.renderer:SetBlendShapeWeight(i,value)end;d.shapes[i]=value end
   end
  end
 end
 function self:select(group,feedback)if self.selected==group and self.feedback==feedback then return end;self.selected=group;self.feedback=feedback;self:rebuild()end
 function self:visibility(cfg)
  local signature=cfg.all and'all'or''
  for _,d in ipairs(self.layers)do for _,key in ipairs(d.keys)do if cfg[key]then signature=signature..'|'..key end end end
  if signature==self.signature then return end;self.signature=signature;self.config=cfg;self:rebuild()
 end
 function self:dispose()
  self.active=false
  if self.backdrop then U.Object.Destroy(self.backdrop.go);U.Object.Destroy(self.backdrop.material);self.backdrop=nil end
  for _,d in ipairs(self.layers)do
   pcall(function()if d.rr.sharedMesh==d.fill then A.set_mesh(d.rr,d.previousMesh)end end)
   for _,p in ipairs(d.parts)do U.Object.Destroy(p.go);U.Object.Destroy(p.mesh);for _,m in ipairs(p.materials)do U.Object.Destroy(m)end end
   if d.item then d.item.preview=nil end
   U.Object.Destroy(d.fill)
  end
  self.layers={}
 end
 local ok,err=pcall(function()
  for _,it in ipairs(A.items(model))do
   local fill=MeshAccess.clone(it,'base_'..it.layer);local mask=assert(A.mask(it.layer))
   local d={item=it,rr=it.rr,previousMesh=it.rr.sharedMesh,fill=fill,mask=mask,memberships={},keys={},parts={},shapes={}}
   self.layers[#self.layers+1]=d
   for key,tris in pairs(mask.editableGroups or mask.groups)do
    if next(tris)then d.keys[#d.keys+1]=key end
    for tri in pairs(tris)do local keys=d.memberships[tri]or{};d.memberships[tri]=keys;keys[#keys+1]=key end
   end
   table.sort(d.keys)
   MeshAccess.patch(fill,it.data,function()return false end)
   d.base=preview(d,'Body')
   MeshAccess.patch(d.base.mesh,it.data,function(tri)return not d.memberships[tri]end)
   set_alpha(d.base,.10,'base')
   d.visible=preview(d,'Visible');d.hidden=preview(d,'Hidden');d.selected=preview(d,'Selected')
   it.preview=fill
   self.report[#self.report+1]=it.path..' vertices='..it.orig.vertexCount..' submeshes='..it.orig.subMeshCount..' groups='..#d.keys
   A.set_mesh(it.rr,fill)
  end
  backdrop();self:visibility(config);self:animate()
 end)
 if not ok then self:dispose();return nil,tostring(err)end
 return self
end
]==]
