return [==[
local MeshAccess={}
local MU,MS=CS.UnityEngine,CS.System
function MeshAccess.indices(mesh)
 local buffer=mesh:GetIndexBuffer(0)
 assert(buffer and(buffer.stride==2 or buffer.stride==4),'Unsupported mesh index format')
 local bytes=MS.Array.CreateInstance(typeof(MS.Byte),buffer.count*buffer.stride);buffer:GetData(bytes)
 local values=MS.Array.CreateInstance(buffer.stride==2 and typeof(MS.UInt16)or typeof(MS.UInt32),buffer.count)
 MS.Buffer.BlockCopy(bytes,0,values,0,bytes.Length)
 return values,buffer.stride
end
function MeshAccess.read(mesh)
 local indices,stride=MeshAccess.indices(mesh)
 local triangles,submeshes={},{ }
 for i=0,mesh.subMeshCount-1 do
  local sub=mesh:GetSubMesh(i);submeshes[i]=sub
  if sub.topology==MU.MeshTopology.Triangles then
   assert(sub.indexCount%3==0 and sub.indexStart+sub.indexCount<=indices.Length,'Invalid submesh range')
   for slot=sub.indexStart,sub.indexStart+sub.indexCount-3,3 do
    local vertices={indices[slot]+sub.baseVertex,indices[slot+1]+sub.baseVertex,indices[slot+2]+sub.baseVertex}
    for _,v in ipairs(vertices)do assert(v>=0 and v<mesh.vertexCount,'Invalid vertex index')end
    triangles[#triangles+1]={slot=slot,submesh=i,vertices=vertices}
   end
  end
 end
 return{indices=indices,stride=stride,triangles=triangles,submeshes=submeshes}
end
function MeshAccess.clone(it,name)
 local mesh=MU.Object.Instantiate(it.orig)
 local ok,err=pcall(function()
  mesh.name='azlua_cut_universal_'..name
  assert(mesh:GetIndexBuffer(0):GetNativeBufferPtr()~=it.orig:GetIndexBuffer(0):GetNativeBufferPtr(),'Mesh clone shares source buffer')
 end)
 if not ok then MU.Object.Destroy(mesh);error(err)end
 return mesh
end
function MeshAccess.patch(mesh,data,keep)
 local source=data.indices
 local values=MS.Array.CreateInstance(data.stride==2 and typeof(MS.UInt16)or typeof(MS.UInt32),source.Length)
 MS.Array.Copy(source,values,source.Length)
 for tri,t in ipairs(data.triangles)do
  if not keep(tri-1)then local slot=t.slot;values[slot+1]=values[slot];values[slot+2]=values[slot]end
 end
 mesh:GetIndexBuffer(0):SetData(values)
end
]==]
