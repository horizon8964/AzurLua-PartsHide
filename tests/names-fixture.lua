return{on_start=function(ctx)
 local N=require('names')
 local expected={
  ['头发 · mesh_hair / Hair_All']='头发 · 发束主体',
  ['头发 · mesh_hair / LeftHairA']='头发 · 左侧发束 A',
  ['头发 · mesh_hair / LeftHairB']='头发 · 左侧发束 B',
  ['头发 · mesh_hair / MidHairFrontA']='头发 · 中央前侧发束 A',
  ['头发 · mesh_hair（整体）']='头发（整体）',
  ['身体 · mesh_body']='身体 · 主体',
  ['服装 · mesh_cloth / Cape_Back_02']='服装 · 后侧披风 2',
  ['眉毛 · mesh_eyebrow']='眉毛 · 主体',
  ['眼睛']='眼睛'
 }
 for source,want in pairs(expected)do local got=N.label(source);assert(got==want,source..' -> '..got..' expected '..want)end
 for _,source in ipairs({'mesh_hat','mesh_weapon / RightWing_3','身体 · mesh_body / Unrecognised42','服装 · mesh_cloth / Mat_Unknown_101029'})do local value=N.label(source);assert(not value:find('[A-Za-z]'),'Raw identifier leaked: '..value)end
 assert(N.label('身体 · mesh_body / UnknownA')~=N.label('身体 · mesh_body / UnknownB'),'Unknown labels collide')
 assert(N.label('头发 · 两侧发束 A')=='头发 · 两侧发束 A','Paired Chinese label retranslated')
 ctx.write_state('proof.txt','PASS hair/side/front/back/number translations, whole mesh labels, Chinese passthrough and safe numbered fallback without raw English')
end}
