local api={}
function api.focused(ctx)
 local ok,value=pcall(function()return ctx.game.invoke(ctx.game.find('UnityEngine','Application'),'get_isFocused',{})end)
 return ok and value==true
end
function api.typing(ctx)
 local ok,value=pcall(function()
  local g=ctx.game;local system=g.find('UnityEngine.EventSystems','EventSystem');if not system then return false end
  local current=g.invoke(system,'get_current',{});if not current then return false end
  local object=g.invoke(current,'get_currentSelectedGameObject',{});if not object then return false end
  for _,kind in ipairs({{'TMPro','TMP_InputField'},{'UnityEngine.UI','InputField'}}) do
   local t=g.find(kind[1],kind[2]);local input=t and g.invoke(object,'GetComponent',{'System.Type'},g.reflection_type(t))
   if input and g.invoke(input,'get_isFocused',{}) then return true end
  end
  return false
 end)
 return ok and value==true
end
return api
