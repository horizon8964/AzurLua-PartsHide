return [==[
local PartGroups={}
function PartGroups.hash(text)
 local value=17;for i=1,#text do value=(value*131+text:byte(i))%2147483647 end
 return string.format('%08x',value)
end
function PartGroups.bone(name)
 local lower=name:lower()
 local tokens={'hair','ear','tail','ribbon','skirt','cape','bow','belt','sleeve','accessory','pendant','wing','hat'}
 for _,token in ipairs(tokens)do
  if lower:find(token,1,true)then
   -- Collapse numbered physics chains while keeping side/part names separate.
   return name:gsub('[%.%-_]?%d+$',''):gsub('[%.%-_]$','')
  end
 end
 return nil
end
-- Pair only matching labels and renderer paths; preserve A/B/C and other detail.
function PartGroups.merge_sides(entry,translate)
 translate=translate or function(label)return label end
 local buckets={};entry.pairs={}
 local function path_key(path)
  return path:gsub('([A-Z]+)([A-Z][a-z])','%1 %2'):gsub('([a-z%d])([A-Z])','%1 %2'):lower():gsub('%a+',function(token)
   if token=='left'or token=='right'or token=='l'or token=='r'then return'side'end
   return token
  end)
 end
 for _,it in ipairs(entry.items)do
  for key in pairs(it.mask.editableGroups)do
   local display=translate(entry.labels[key])
   local left,right=display:find('左侧',1,true),display:find('右侧',1,true)
   if (left and not right)or(right and not left)then
    local label=display:gsub(left and'左侧'or'右侧','两侧')
    local identity=path_key(it.path)..' / '..label
    local bucket=buckets[identity]or{label=label,left={},right={}};buckets[identity]=bucket
    local side=left and bucket.left or bucket.right;side[#side+1]={item=it,key=key}
   end
  end
 end
 for identity,bucket in pairs(buckets)do
  if #bucket.left==1 and #bucket.right==1 then
   local key='g_'..PartGroups.hash('paired / '..identity)
   local children={bucket.left[1].key,bucket.right[1].key};table.sort(children)
   entry.pairs[key]=children;entry.labels[key]=bucket.label;entry.editable[key]=true
   for _,child in ipairs({bucket.left[1],bucket.right[1]})do
    local mask=child.item.mask;local combined=mask.editableGroups[key]or{};local size=0
    for tri in pairs(mask.editableGroups[child.key])do combined[tri]=true end
    for _ in pairs(combined)do size=size+1 end
    mask.editableGroups[key]=combined;mask.groups[key]=combined;mask.labels[key]=bucket.label;mask.sizes[key]=size
    mask.editableGroups[child.key]=nil;entry.editable[child.key]=nil
   end
  end
 end
end
function PartGroups.partition(triangles,weights,bones,precise,fallback)
 local groups,labels,sizes={},{},{}
 local function add(key,label,tri)
  if not groups[key]then groups[key]={};labels[key]=label;sizes[key]=0 end
  if not groups[key][tri]then groups[key][tri]=true;sizes[key]=sizes[key]+1 end
 end
 for tri,t in ipairs(triangles)do
  local at=tri-1;local matched=false
  for key,set in pairs(precise or{})do if set[at]then add(key,key,at);matched=true end end
  if not matched then
   local scores={}
   if weights then
    for _,v in ipairs(t.vertices)do
     local bw=weights[v]
     if bw then for j=0,3 do
      local weight,index=bw['weight'..j],bw['boneIndex'..j]
      local name=weight and weight>0 and bones[index]or nil
      local branch=name and PartGroups.bone(name)
      if branch then scores[branch]=(scores[branch]or 0)+weight end
     end end
    end
   end
   local selected,score=nil,0
   for name,value in pairs(scores)do if value>score or(value==score and(not selected or name<selected))then selected,score=name,value end end
   -- A weak influence must not split a body triangle into a distant accessory.
   if score<1.5 then selected=nil end
   local label=fallback(t.submesh)..(selected and(' / '..selected)or'')
   add('g_'..PartGroups.hash(label),label,at)
  end
 end
 return{ntri=#triangles,groups=groups,labels=labels,sizes=sizes}
end
]==]
