local NagiAdapter=setmetatable({},{__index=StockAdapter})
NagiAdapter.__index=NagiAdapter
local expected_books=tonumber(os.getenv("BENCHMARK_BOOK_COUNT"))
local function nagi_panel()
 local p=top_widget()
 if p and p.owner and p.owner.name=="filemanagernagi" and p.owner.panel==p then return p end
end
function NagiAdapter:startup_ready()
 local p=nagi_panel()
 if p and p.mode=="home" and #p.shelf==4 and #p.files==expected_books then return self:ok({startup_widget="nagi_home"}) end
 return self:fail("Nagi not home")
end
function NagiAdapter:start_to_home()
 local p=nagi_panel()
 if not p then return self:fail("Nagi absent") end
 p:go("home")
 return self:deferred(function() return self:startup_ready() end)
end
function NagiAdapter:home_to_library()
 local p=nagi_panel()
 if not p then return self:fail("Nagi absent") end
 p:go("library")
 return self:deferred(function()
  if nagi_panel()==p and p.mode=="library" and #p.files==expected_books and p.listPage then return self:ok({active_widget="nagi_library",expected_refresh=true}) end
  return self:fail("No Nagi library")
 end)
end
function NagiAdapter:library_first_render()
 local p=nagi_panel()
 if not p or p.mode~="library" then return self:fail("No Nagi library for render") end
 p.listRows=nil; p.listPage=1; p:go("library")
 return self:deferred(function() if nagi_panel()==p and p.listPage and #p.files==expected_books then return self:ok({expected_refresh=true}) end;return self:fail("Not rendered") end)
end
