return [==[
local PartNames={}
local directions={left='左侧',right='右侧',mid='中央',middle='中央',center='中央',centre='中央',front='前侧',back='后侧',rear='后侧',upper='上部',lower='下部',up='上部',down='下部',inner='内侧',outer='外侧',side='侧面',top='顶部',bottom='底部',l='左侧',r='右侧'}
local nouns={hair='发束',ear='耳朵',ears='耳朵',tail='尾巴',weiba='尾巴',ribbon='飘带',skirt='裙摆',dress='裙装',cloth='服装',clothes='服装',cape='披风',bow='蝴蝶结',belt='腰带',sleeve='袖子',accessory='配饰',accessories='配饰',pendant='吊饰',wing='翅膀',wings='翅膀',hat='帽饰',head='头部',face='脸部',body='身体',eye='眼睛',eyes='眼睛',eyebrow='眉毛',eyelash='睫毛',eyelashes='睫毛',eyeball='眼球',teeth='牙齿',tooth='牙齿',tongue='舌头',mouth='嘴部',lip='嘴唇',neck='颈部',shoulder='肩部',arm='手臂',hand='手部',finger='手指',wrist='手腕',elbow='肘部',chest='胸部',breast='胸部',spine='背部',waist='腰部',hip='臀部',hips='臀部',pelvis='髋部',leg='腿部',thigh='大腿',knee='膝部',calf='小腿',ankle='脚踝',foot='脚部',feet='脚部',toe='脚趾',shoe='鞋饰',shoes='鞋饰',boot='靴子',stocking='长袜',sock='袜子',armor='护甲',glove='手套',collar='领饰',tie='领带',button='纽扣',chain='链饰',rope='绳饰',string='细绳',strap='绑带',bag='包饰',pouch='腰包',flower='花饰',feather='羽饰',horn='角饰',mask='面饰',crown='冠饰',ring='环饰',weapon='武器',sword='剑',blade='刀刃',staff='法杖',gun='枪械',shield='盾牌',book='书本',lantern='灯饰',umbrella='伞',bell='铃铛',deco='装饰',decoration='装饰',metal='金属饰件',fur='绒毛',fluff='绒毛',clothtrans='服装配件',clothtail='衣摆',trans='配件',hairpin='发簪',hairclip='发夹',braid='发辫',bang='刘海',bangs='刘海',ponytail='马尾',curl='卷发',ribbonarm='袖口飘带',frill='荷叶边',ruffle='褶边',veil='面纱',scarf='围巾',ribbonback='后侧飘带',ribbonfront='前侧飘带'}
local ignored={mesh=true,mat=true,material=true,bone=true,joint=true,root=true,endbone=true,nub=true,bip=true,j=true,dummy=true,pre=true,ctrl=true,control=true,phys=true,physics=true,dynamic=true,jiggle=true,spring=true,bind=true,endnode=true,def=true}
local words={};for k in pairs(directions)do if #k>1 then words[#words+1]=k end end;for k in pairs(nouns)do words[#words+1]=k end;for k in pairs(ignored)do words[#words+1]=k end;words[#words+1]='all';words[#words+1]='main';words[#words+1]='base';words[#words+1]='end'
table.sort(words,function(a,b)return #a>#b or #a==#b and a<b end)
local function stable_number(text)local n=7;for i=1,#text do n=(n*131+text:byte(i))%100000 end;return tostring(n)end
function PartNames.name(raw)
 local split=raw:gsub('([A-Z]+)([A-Z][a-z])','%1 %2'):gsub('([a-z%d])([A-Z])','%1 %2'):gsub('([A-Za-z])(%d)','%1 %2'):gsub('(%d)([A-Za-z])','%1 %2')
 local positions,parts,numbers={},{},{};local seen={};local unknown=false;local whole=false
 local function add(list,text)if text and not seen[text]then seen[text]=true;list[#list+1]=text end end
 local function token(word,original)
  if directions[word]then add(positions,directions[word])
  elseif nouns[word]then add(parts,nouns[word])
  elseif word=='all'or word=='main'or word=='base'then whole=true
  elseif ignored[word]or word=='end'then
  elseif word:match('^%d+$')then if #word<=3 then add(numbers,tostring(tonumber(word)))end
  elseif #word==1 and original:match('^[A-Z]$')then add(numbers,original)
  else return false end
  return true
 end
 for original in split:gmatch('[A-Za-z%d]+')do
  local word=original:lower()
  if not token(word,original)then
   local at=1;local count=0
   while at<=#word do
    local found
    for _,known in ipairs(words)do if word:sub(at,at+#known-1)==known then found=known;break end end
    if not found then unknown=true;break end
    token(found,found);count=count+1;at=at+#found
   end
   if count==0 then unknown=true end
  end
 end
 local result=table.concat(positions)..table.concat(parts)
 if result==''then result=whole and'主体'or'其他部件'end
 if whole and #parts>0 then result=result..'主体'end
 if #numbers>0 then result=result..' '..table.concat(numbers,'-')end
 if unknown then result=result..'（编号 '..stable_number(raw)..'）'end
 return result
end
function PartNames.label(raw)
 if not raw:find('[A-Za-z]')then return raw end
 local translated=raw:find('[\128-\255]')~=nil
 for word in raw:gmatch('[A-Za-z]+')do if not word:match('^[A-Z]$')then translated=false;break end end
 if translated then return raw end
 local overall=raw:find('（整体）',1,true)~=nil
 local base,rest=raw:match('^(.-) · (.+)$')
 if base and base:find('[A-Za-z]')then base=nil end
 if not base then
  local root=raw:match('^([^/]+)')or raw
  base=PartNames.name(root:gsub('（整体）',''))
 end
 if overall then return base..'（整体）'end
 local detail=raw:match('/%s*(.-)%s*$')
 if detail then return base..' · '..PartNames.name(detail)end
 if rest then return base..' · 主体'end
 return base
end
]==]
