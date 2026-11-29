local function array(kind,count)
 local a={kind=kind,Length=count};for i=0,count-1 do a[i]=0 end;return a
end
local function copy(a)local b=array(a.kind,a.Length);for i=0,a.Length-1 do b[i]=a[i]end;return b end
local function ints(values,kind)local a=array(kind or'UInt16',#values);for i,v in ipairs(values)do a[i-1]=v end;return a end
local U,S={},{}
S.UInt16='UInt16';S.UInt32='UInt32';S.Byte='Byte';S.Array={CreateInstance=array,Copy=function(a,b,n)for i=0,n-1 do b[i]=a[i]end end}
S.Buffer={BlockCopy=function(bytes,_,out,_,count)
 local width=out.kind=='UInt16'and 2 or 4
 for i=0,out.Length-1 do local value=0;for j=0,width-1 do value=value+bytes[i*width+j]*256^j end;out[i]=value end
end}
local function buffer(data,stride)
 local b={values=data,stride=stride,count=data.Length,ptr={}}
 function b:GetNativeBufferPtr()return self.ptr end
 function b:GetData(bytes)for i=0,self.count-1 do for j=0,self.stride-1 do bytes[i*self.stride+j]=math.floor(self.values[i]/256^j)%256 end end end
 function b:SetData(values)self.values=copy(values)end
 return b
end
local function mesh(data,stride,subs)
 local m={buffer=buffer(data,stride),subMeshCount=#subs,vertexCount=100000,name='source'}
 function m:GetIndexBuffer()return self.buffer end
 function m:GetSubMesh(i)return subs[i+1]end
 return m
end
local alias=false;local destroyed={}
U.MeshTopology={Triangles=0};U.Object={Destroy=function(o)destroyed[o]=true end,Instantiate=function(m)
 local n=mesh(copy(m.buffer.values),m.buffer.stride,{})
 if alias then n.buffer=m.buffer end
 return n
end}
_G.CS={UnityEngine=U,System=S};_G.typeof=function(t)return t end
return {on_start=function(ctx)
 local G=require('groups');local A=require('mesh')
 local descriptor=function(start,count,base,topology)return{indexStart=start,indexCount=count,baseVertex=base,topology=topology or 0}end
 local original=mesh(ints({0,1,2,0,2,3,0,1,2,99,99,99}),2,{descriptor(0,6,0),descriptor(6,3,12),descriptor(9,3,0,1)})
 local data=A.read(original)
 assert(#data.triangles==3 and data.triangles[3].vertices[1]==12 and data.triangles[3].submesh==1,'Submesh/baseVertex mapping failed')
 local own=A.clone({orig=original},'test');A.patch(own,data,function(tri)return tri==1 end)
 assert(own.buffer.values[1]==0 and own.buffer.values[4]==2 and own.buffer.values[7]==0,'Selected triangle collapse failed')
 assert(own.buffer.values[9]==99,'Nontriangle submesh modified')
 assert(original.buffer.values[1]==1 and original.buffer.values[7]==1,'Source index buffer mutated')
 local wide=mesh(ints({70000,70001,70002},'UInt32'),4,{descriptor(0,3,0)});local w=A.read(wide);assert(w.triangles[1].vertices[3]==70002,'32-bit indices truncated')
 alias=true;local ok=pcall(A.clone,{orig=original},'unsafe');assert(not ok,'Aliased source buffer accepted');alias=false
 local weights={};for i=0,3 do weights[i]={boneIndex0=0,weight0=1,boneIndex1=1,weight1=0,boneIndex2=1,weight2=0,boneIndex3=1,weight3=0}end
 local triangles={{vertices={0,1,2},submesh=0},{vertices={1,2,3},submesh=0}}
 local groups=G.partition(triangles,weights,{[0]='HairBack_01',[1]='Spine'},{specific={[0]=true}},function()return'body'end)
 assert(groups.groups.specific[0]and not groups.groups.specific[1],'Precise group overwritten by automatic grouping')
 local found;for key,set in pairs(groups.groups)do if key~='specific'then found=key;assert(set[1]and not set[0])end end
 assert(found and groups.labels[found]=='body / HairBack'and groups.sizes[found]==1,'Accessory chain grouping failed')
 weights[0].weight0=.1;weights[1].weight0=.1;weights[2].weight0=.1
 local weak=G.partition({triangles[1]},weights,{[0]='Tail01'},nil,function()return'body'end)
 for key in pairs(weak.groups)do assert(weak.labels[key]=='body','Weak accessory influence split a body triangle')end
 assert(G.hash('characterA/skin1')~=G.hash('characterB/skin1')and G.hash('characterA/skin1')==G.hash('characterA/skin1'),'Profile identity unstable')
 ctx.write_state('proof.txt','PASS UInt16/UInt32, submesh ranges, baseVertex, nontriangle preservation, source ownership, alias rollback, precise-mask priority, bone grouping and weak-influence fallback')
end}
