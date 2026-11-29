return [==[
local Ray={}
function Ray.bounds(o,d,minimum,maximum,limit)
 local near,far=0,limit or math.huge
 for _,key in ipairs({'x','y','z'})do
  local a,b,origin,direction=minimum[key],maximum[key],o[key],d[key]
  if math.abs(direction)<1e-10 then if origin<a or origin>b then return false end
  else
   local first,last=(a-origin)/direction,(b-origin)/direction
   if first>last then first,last=last,first end
   near=math.max(near,first);far=math.min(far,last);if near>far then return false end
  end
 end
 return far>=0
end
function Ray.triangle(ox,oy,oz,dx,dy,dz,a,b,c)
 local e1x,e1y,e1z=b.x-a.x,b.y-a.y,b.z-a.z
 local e2x,e2y,e2z=c.x-a.x,c.y-a.y,c.z-a.z
 local px,py,pz=dy*e2z-dz*e2y,dz*e2x-dx*e2z,dx*e2y-dy*e2x
 local determinant=e1x*px+e1y*py+e1z*pz
 if math.abs(determinant)<1e-10 then return nil end
 local inverse=1/determinant
 local tx,ty,tz=ox-a.x,oy-a.y,oz-a.z
 local u=(tx*px+ty*py+tz*pz)*inverse
 if u<-.00001 or u>1.00001 then return nil end
 local qx,qy,qz=ty*e1z-tz*e1y,tz*e1x-tx*e1z,tx*e1y-ty*e1x
 local v=(dx*qx+dy*qy+dz*qz)*inverse
 if v<-.00001 or u+v>1.00001 then return nil end
 local distance=(e2x*qx+e2y*qy+e2z*qz)*inverse
 if distance>=0 then return distance end
end
function Ray.mesh(vertices,indices,origin,direction,limit)
 local points={}
 local function vertex(index)
  local p=points[index]
  if not p then local v=vertices[index];p={x=v.x,y=v.y,z=v.z};points[index]=p end
  return p
 end
 local best,triangle=limit or math.huge,nil
 local ox,oy,oz,dx,dy,dz=origin.x,origin.y,origin.z,direction.x,direction.y,direction.z
 for offset=0,indices.Length-3,3 do
  local distance=Ray.triangle(ox,oy,oz,dx,dy,dz,vertex(indices[offset]),vertex(indices[offset+1]),vertex(indices[offset+2]))
  if distance and distance<best then best=distance;triangle=offset/3 end
 end
 if triangle~=nil then return {distance=best,triangle=triangle}end
end
]==]
