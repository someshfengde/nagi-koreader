local base={}
function base:extend(t) return setmetatable(t,{__index=self}) end
function base:new(t) local v=self:extend(t); if v.init then v:init() end; return v end
for _,k in ipairs{"ui/widget/container/widgetcontainer","ui/widget/container/inputcontainer","ui/geometry","ui/gesturerange"} do package.loaded[k]=base end
local panel,action
local nop=function() end
local function now(_,cb) cb() end
package.loaded["ui/uimanager"]={show=function(_,v)panel=v end,setDirty=nop,close=function(_,p)p:onCloseWidget()end,nextTick=now,scheduleIn=function(_,d,cb) if d<1 then cb() end end,unschedule=nop,getTopmostVisibleWidget=function()return panel end}
package.loaded["device"]={getPowerDevice=function()return {getCapacity=function()return 83 end}end,screen={getWidth=function()return 1236 end,getHeight=function()return 1648 end}}
package.loaded["ui/font"]={getFace=nop}
local labels={}
package.loaded["ui/widget/textwidget"]=base:extend{paintTo=function(o)labels[o.text]=true end,free=nop,getSize=function()return {w=60,h=60} end}
package.loaded["ffi/blitbuffer"]={Color8=nop}
package.loaded["ui/event"]={new=function()return {} end}
local values={nagi_start=true,footer={},lastfile="/mnt/us/Test.epub",start_with="homescreen_simpleui"}
local function read(_,k,def)if values[k]==nil then return def end;return values[k]end
G_reader_settings={delSetting=function(_,k)values[k]=nil end,readSetting=read,saveSetting=function(_,k,v)values[k]=v end}
local root="/mnt/us/Books"
package.loaded["libs/libkoreader-lfs"]={attributes=function(p,k)
 if p==root then return "directory" end
 if p:find(root,1,true) then if k then return "file" end;return {mode="file",modification=2} end
end,dir=function() local i=0;return function()i=i+1;return ({"A.epub","B.epub","C.epub","D.epub","Test.epub","E.epub","F.epub","G.epub","H.epub",".foo.pdf"})[i] end end}
package.loaded["ui/widget/booklist"]={hasBookBeenOpened=function()return true end,getDocSettings=function()return {readSetting=function(_,k)if k=="percent_finished" then return .72 end;return {title="Test title",authors="A. Reader"} end}end}
local function image(w,h)return {getWidth=function()return w end,getHeight=function()return h end,free=nop}end
package.loaded["ui/renderimage"]={scaleBlitBuffer=function(_,b,w,h)return image(w,h) end}
local fm={menu={registerToMainMenu=nop,onShowMenu=function(_,n)action=n end},bookinfo={getCoverImage=function()return image(600,900)end},file_chooser={changeToPath=function(_,p)action=p end},openFile=function(_,p)action=p end,statistics={onShowReaderProgress=function()action="stats" end},filesearcher={onShowFileSearch=function()action="search"end}}
local clock=0
local epoch=os.time
os.time=function(t) if t then return epoch(t) end return clock end
local target="homescreen"
package.loaded["infra/sui_config"]={getBookCloseTarget=function()return target end,setBookCloseTarget=function(t)target=t end}
fm.readtimer={scheduled=function(t)return t.stop~=nil end,remaining=function(t)return t.stop-clock end,unschedule=function(t)t.stop=nil end,rescheduleIn=function(t,d)t.stop=clock+d end}
local plugin=dofile("main.lua")
local n=plugin:new{ui=fm}
local menu={}
n:addToMainMenu(menu)
assert(panel and values.start_with=="filemanager" and #panel.shelf==4)
local function draw() panel:paintTo({paintRect=nop,blitFrom=nop}) end
local function tap(id)
 for _,t in ipairs(panel.targets) do if t[5]==id then
 panel:onNagiTap(nil,{pos={x=(t[1]+t[3])/2,y=(t[2]+t[4])/2}}); if not panel.closed then draw() end;return end end
 error(tostring(id))
end

draw()
assert(target=="library")
assert(labels["72%"] and labels["83%"] and labels["Test title"])
tap("timer");tap("min15");tap("more");tap("less");tap("start")
clock=100;panel.tick();draw();assert(labels["13:20"])
tap("back");tap("timer");tap("stop");tap("back")
assert(not fm.readtimer:scheduled())
tap("nextpage");assert(panel.page==2);panel:onNagiSwipe(nil,{direction="east"});draw();assert(panel.page==1)
local query_only=false
package.loaded["datastorage"]={getSettingsDir=function() return root end}
package.loaded["lua-ljsqlite3/init"]={open=function()return {
 exec=function(_,sql)query_only=sql=="PRAGMA query_only=ON" end,
 rowexec=function()assert(query_only);return 120,120,120,120,120,120,120 end,close=nop}end}
tap("stats");assert(panel.mode=="insights" and panel.week.total==840);tap("details");assert(action=="stats");tap("back")
local old=values.footer
menu.nagi_reading.callback()
assert(values.cre_header_status_font_size==30 and values.footer.dynamic_filler and values.cre_header_title==1 and values.cre_header_author==0)
local reader=plugin:new{ui={view={view_mode="page"},rolling={},document={configurable={status_line=1}},
 handleEvent=function(_,ev) action="header" end}}
reader:onReadSettings()
assert(action=="header" and reader.ui.document.configurable.status_line==1)
menu.nagi_reading.callback()
assert(values.footer==old and values.cre_header_title==nil and values.cre_header_status_font_size==nil)
do
    local engine={}
    function engine:setIntProperty(key,value)
        assert(key=="crengine.page.header.font.size")
        self.size=value
    end
    local ui={view={},rolling={},document={_document=engine}}
    local backup={cre_header_status_font_size={present=true,value=17}}
    values.nagi_reader_backup=backup
    values.nagi_header_30_applied=nil
    values.cre_header_status_font_size=20
    plugin:new{ui=ui}
    assert(values.cre_header_status_font_size==30 and engine.size==30)
    values.cre_header_status_font_size=20
    plugin:new{ui=ui}
    assert(values.cre_header_status_font_size==20)
    values.nagi_header_30_applied=nil
    values.cre_header_status_font_size=25
    plugin:new{ui=ui}
    assert(values.cre_header_status_font_size==25)
    menu.nagi_reading.callback()
    assert(values.cre_header_status_font_size==17)
    values.cre_header_status_font_size=nil
    plugin:new{ui=ui}
    assert(values.cre_header_status_font_size==nil)
end
print("30 px header, direct book launch, user overrides and restoration passed")
tap("books");panel:onNagiSwipe(nil,{direction="west"});assert(panel.listPage==2)
panel:onNagiSwipe(nil,{direction="east"});assert(panel.listPage==1)
tap("nextlist");tap("prevlist");tap("back")
tap("search");tap("surprise");tap("back")
tap("play");tap("sudoku")
clock=120;draw();assert(labels["00:20"]);tap("pause");clock=150;assert(panel:elapsed()==20);tap("pause")
for k=1,30 do
 local p=panel.round
 for i=1,16 do if not p.fixed[i] then tap(i);tap(p.answer[i]+16) end end
 assert(p.finished);tap("new")
end
tap("back");assert(panel.mode=="games")
tap("lights");tap("g:hint")
while not panel.round.finished do
 tap("g:hint");tap("g:"..panel.round.hint)
end
tap("home");assert(panel.mode=="home")
tap("play");tap("pairs")
local q={}
for i,v in ipairs(panel.round.tiles) do
 if q[v] then tap("g:"..q[v]);tap("g:"..i) else q[v]=i end
end
assert(panel.round.finished and panel.record.wins==32)
panel:onBack();panel:onBack();panel:onSetDimensions();draw();assert(not panel.closed and panel.mode=="home")
tap("play");tap("pairs");tap("g:1");panel:onSuspend();panel:onResume();panel:onBack();panel:onBack();draw()
for id,want in pairs({resume=root.."/Test.epub",shelf1=root.."/A.epub",shelf4=root.."/D.epub",settings=2,tools=3}) do
 action=nil;tap(id);assert(action==want,id)
 if panel.closed then n=plugin:new{ui=fm};n:addToMainMenu(menu);draw() end
end
menu.nagi_default.callback();assert(values.start_with=="homescreen_simpleui" and target=="homescreen")
menu.nagi_default.callback();assert(values.start_with=="filemanager" and target=="library")
print("Navigation, relaunch, timer, bookshelf, 32 rounds, pause, sleep, back and restore passed")

-- Regression checks on the actual paint calls. A bar chart, disconnected
-- points or inverted scale must fail even if the day labels are unchanged.
assert(dofile("_meta.lua").version:match("^%d+%.%d+%.%d+$"))
local function chart(width,height,full,series)
    panel.dimen.w,panel.dimen.h=width,height
    panel.mode=full and "insights" or "home"
    panel.week={ready=series~=nil,total=0}
    local peak=60
    for i=1,7 do
        local seconds=series and series[i] or 0
        panel.week[i]={seconds=seconds,start=clock-(7-i)*86400}
        panel.week.total=panel.week.total+seconds
        peak=math.max(peak,seconds)
    end
    local left=math.floor(width*.062)
    local step=(full and width-2*left or width*.17)/7
    local baseline=height*(full and .407 or .837)
    local amplitude=height*(full and .149 or .046)
    local ink={}
    labels={}
    panel:paintTo({blitFrom=nop,paintRect=function(_,x,y,w,h,color)
        if color~=0 or x<left-1 or x>left+7*step or
           y<baseline-amplitude-12 or y>baseline+12 then return end
        for col=x,x+w-1 do
            local pixels=ink[col] or {}
            ink[col]=pixels
            for row=y,y+h-1 do pixels[row]=true end
        end
    end})
    if not series then
        assert(next(ink)==nil,"unavailable statistics plotted as zeros")
        if full then assert(labels["Reading statistics unavailable"]) end
        return
    end
    for i=1,6 do
        local x0=left+(i-.5)*step
        for _,fraction in ipairs({.25,.5,.75}) do
            local x=math.floor(x0+step*fraction)
            local seconds=series[i]*(1-fraction)+series[i+1]*fraction
            local y=baseline-amplitude*seconds/peak
            local match=false
            for row in pairs(ink[x] or {}) do
                if math.abs(row-y)<6 then match=true end
            end
            assert(match,"missing line segment "..i.." at width "..width)
        end
    end
end
local bb=package.loaded["ffi/blitbuffer"]
-- Reload with numeric ink to distinguish plotted pixels from grid lines.
bb.COLOR_BLACK,bb.COLOR_WHITE,bb.Color8=0,255,function(n)return n end
plugin=dofile("main.lua")
n=plugin:new{ui=fm}
for _,size in ipairs({{600,800},{758,1024},{1236,1648},{800,600},{1024,758},{1648,1236}}) do
    for _,full in ipairs({false,true}) do
        chart(size[1],size[2],full,{60,0,300,15,0,120,240})
        if full then assert(labels["<1m"] and labels["5m"] and labels["0m"]) end
        chart(size[1],size[2],full,{0,0,0,0,0,0,0})
        chart(size[1],size[2],full,nil)
    end
end
print("Weekly line geometry, no data, zero activity and minute labels passed in portrait and landscape")

local closed=false
package.loaded["lua-ljsqlite3/init"].open=function()
    return {exec=nop,rowexec=function()error("missing statistics table")end,
        close=function()closed=true end}
end
panel.week=nil
panel:onResume()
assert(closed and not panel.week.ready,"must close DB on failed query")
local history={}
values.nagi_charge_history=history
clock=1000000
for i=1,340 do clock=clock+301; reader:onPageUpdate() end
assert(#history==336,"history bound")
reader:onSuspend();reader:onResume()
assert(#history==336,"duplicate samples")
clock=clock+8*86400;reader:onPageUpdate()
assert(#history==1 and history[1][1]==clock,"expired samples")
print("Database failure recovery and battery retention passed")

-- Exercise the rotation event, including invalidating stale tap regions.
local screen=package.loaded.device.screen
local text=package.loaded["ui/widget/textwidget"]
local positions={}
text.paintTo=function(o,_,x,y) positions[o.text]={x=x,y=y} end
panel.mode="home"
panel.dimen.w,panel.dimen.h=1236,1648
for _,size in ipairs({{1648,1236},{600,800},{800,600},{1236,1648}}) do
    local w,h=size[1],size[2]
    screen.getWidth=function()return w end
    screen.getHeight=function()return h end
    panel:onSetDimensions()
    assert(#panel.targets==0 and panel.ges_events.NagiTap[1].range.w==w)
    assert(panel.ges_events.NagiSwipe[1].range.h==h)
    for _,level in ipairs({0,83,100,false}) do
        positions={}
        panel.charge=level or nil
        panel.battery_at=clock
        draw()
        local time=assert(positions[os.date("%H:%M")])
        assert(math.abs(time.x+30-w/2)<=1,"clock drift")
        if level then
            local battery=assert(positions[level.."%"])
            assert(battery.x>time.x+60 and battery.y==time.y)
        else assert(not positions["83%"]) end
    end
    for _,target in ipairs(panel.targets) do
        assert(target[1]>=0 and target[2]>=0 and target[3]<=w+1 and target[4]<=h+1,
               "off-screen tap target "..tostring(target[5]))
    end
    tap("timer");assert(panel.mode=="timer");tap("back")
    tap("stats");assert(panel.mode=="insights");tap("back")
end
print("Clock alignment, charge boundaries, rotation and touch regions passed")

-- Synchronous cover requests let us count work separately from device speed.
local ui=package.loaded["ui/uimanager"]
local requests,freed,queued=0,0,{}
fm.bookinfo.getCoverImage=function()
    requests=requests+1
    return image(600,900)
end
package.loaded["ui/renderimage"].scaleBlitBuffer=function(_,raw,w,h)
    local scaled=image(w,h)
    scaled.free=function(o)
        assert(not o.released,"double release")
        o.released=true
        freed=freed+1
    end
    return scaled
end
local function deterministic()
    ui.scheduleIn=function(_,delay,cb)
        if delay<1 then cb() else queued[cb]=delay end
    end
end
ui.unschedule=function(_,cb)queued[cb]=nil end
deterministic()
for _,case in ipairs({{"balanced",24,4},{"fast",16,12},{"saver",0,0}}) do
    values.nagi_power_mode=case[1]
    requests,freed,queued=0,0,{}
    n=plugin:new{ui=fm}
    panel.files={}
    for i=1,16 do panel.files[i]={path=root.."/"..i..".epub"} end
    panel.pages=4
    panel:clearCovers()
    panel.current=nil
    panel.shelf={}
    panel:setPage(1)
    requests,freed=0,0
    panel:loadCovers()
    for _,dir in ipairs({1,1,1,-1,-1,-1}) do
        panel:turn(dir)
        assert(#panel.cache<=case[3],"cache budget")
    end
    assert(requests==case[2],"unexpected cover requests: "..requests)
    assert((queued[panel.tick]==nil)==(case[1]=="saver"),"idle timer policy")
    print(case[1].." shelf requests: "..requests)
    panel:onCloseWidget()
    assert(requests==freed and next(queued)==nil,"cover or timer leaked")
end

ui.scheduleIn=function(_,delay,cb) queued[cb]=delay end
values.nagi_power_mode="unknown"
n=plugin:new{ui=fm}
assert(panel.power=="balanced")
local stale=panel.coverStep
panel:onSuspend()
assert(next(queued)==nil,"work pending during suspend")
stale()
assert(requests==0,"stale cover decoded")
panel:onResume()
assert(panel.coverStep)
draw();tap("power");tap("power_saver")
assert(values.nagi_power_mode=="saver" and not panel.coverStep and not queued[panel.tick])
tap("timer");tap("start");assert(queued[panel.tick]==1)
tap("stop");tap("back");tap("power");tap("power_fast")
assert(panel.coverStep and queued[panel.coverStep]<.05)
panel:onCloseWidget()
assert(next(queued)==nil)
print("Mode switching, suspend, cancellation, timer precision and resource cleanup passed")

-- Start without a second UI. The plugin must never restore a removed target.
package.loaded["infra/sui_config"]=nil
values.nagi_previous_start="homescreen_simpleui"
values.nagi_start=true
values.nagi_power_mode="balanced"
local fs=package.loaded["libs/libkoreader-lfs"]
local scan=fs.dir
fs.dir=function()error("duplicate directory scan")end
fm.file_chooser.path=root
fm.file_chooser.item_table={
    {path=root.."/Old.epub",attr={modification=10},is_file=true,opened=false},
    {path=root.."/Test.epub",attr={modification=40},is_file=true},
    {path=root.."/New.epub",attr={modification=30},is_file=true},
    {path=root.."/.hidden.pdf",attr={modification=50},is_file=true},
    {path=root.."/directory"},
}
n=plugin:new{ui=fm}
n:addToMainMenu(menu)
assert(#panel.files==2 and panel.files[1].path==root.."/New.epub")
assert(fm.file_chooser.item_table[1].path==root.."/Old.epub")
local pending=assert(panel.weekTask)
assert(panel.weekPending and not panel.week.ready)
panel:onSuspend()
assert(not next(queued))
pending()
assert(panel.weekPending)
panel:onResume()
local cacheHits=0
requests=0
package.loaded.bookinfomanager={getBookInfo=function(_,path,cover)
    assert(cover)
    cacheHits=cacheHits+1
    return {cover_bb=image(120,160)}
end}
package.loaded.docsettings={findCustomCoverFile=function(_,path)return path==root.."/New.epub" end}
while panel.coverStep do
    local nextCover=panel.coverStep
    queued[nextCover]=nil
    nextCover()
end
assert(cacheHits==2 and requests==1,"prefer cached thumbnails except custom covers")
panel:onCloseWidget()
menu.nagi_default.callback()
assert(values.start_with=="filemanager")
fs.dir=scan
fm.file_chooser.show_filter={status={}}
menu.nagi_default.callback()
n=plugin:new{ui=fm}
assert(#panel.files==8,"filtered file manager must fall back to disk")
panel:onCloseWidget()
print("Standalone startup, deferred statistics, file list reuse and custom covers passed")

-- Deferral is local to one covered browser, never other folder choosers.
local refreshed,painted=0,0
local chooser={}
function chooser:refreshPath() refreshed=refreshed+1 end
function chooser:paintTo() painted=painted+1 end
package.loaded["ui/widget/filechooser"]=chooser
local refresh=chooser.refreshPath
local function setup(self)
    self.file_chooser=setmetatable({name="filemanager",ui=self,path=root},{__index=chooser})
    self.file_chooser:refreshPath()
end
local function newManager(layout)
    local manager={menu=fm.menu,setupLayout=layout}
    plugin:new{ui=manager}
    return manager
end
local manager=newManager(setup)
manager:setupLayout()
assert(manager.setupLayout==setup and chooser.refreshPath==refresh and refreshed==0)
manager.file_chooser:paintTo()
manager.file_chooser:paintTo()
assert(refreshed==1 and painted==2)
manager=newManager(setup)
manager:setupLayout()
manager.file_chooser:refreshPath()
manager.file_chooser:paintTo()
assert(refreshed==2 and painted==3)
manager=newManager(function()error("test layout error")end)
assert(not pcall(manager.setupLayout,manager) and chooser.refreshPath==refresh)
values.nagi_start=false
manager=newManager(setup)
manager:setupLayout()
assert(refreshed==3)
print("Stock browser restoration on reveal, refresh, disabled startup and failure passed")

-- Exercise cold/warm shelf order using an in-memory, non-executable cache.
do
    local storage=package.loaded.datastorage
    local originalGetDataDir=storage.getDataDir
    local attrs,dir=fs.attributes,fs.dir
    local open,remove,rename=io.open,os.remove,os.rename
    local cache="/mock/cache/nagi-order-v1.dat"
    local disk,files={},{"A.EPUB","B.pdf","C.mobi",".hidden.epub","other.txt","notepub","notmobi"}
    local stamp,stats=1,0
    storage.getDataDir=function() return "/mock" end
    io.open=function(path,mode)
        assert(path==cache or path==cache..".tmp")
        if mode=="rb" and not disk[path] then return nil end
        return {
            seek=function(_,whence) return whence=="end" and #disk[path] or 0 end,
            read=function(_,n) return disk[path]:sub(1,n) end,
            write=function(_,...) disk[path]=table.concat({...}); return true end,
            close=function() return true end,
        }
    end
    os.remove=function(path) disk[path]=nil end
    os.rename=function(a,b) disk[b],disk[a]=disk[a],nil;return true end
    fs.dir=function()
        local i=0
        return function() i=i+1; return files[i] end
    end
    fs.attributes=function(path,key)
        if path==root then return key=="modification" and stamp or "directory" end
        if key then return "file" end
        stats=stats+1
        return {mode="file",modification=path:byte(#root+2)}
    end
    local function visit(current,first,length,count)
        values.lastfile=current and root.."/"..current or nil
        stats=0
        plugin:new{ui=fm}
        assert(#panel.files==length and panel.files[1].path==root.."/"..first,"stale shelf")
        assert(stats==count,"unexpected book stat count: "..stats)
        panel:onCloseWidget()
    end
    values.nagi_start=true
    fm.file_chooser.item_table=nil
    visit("B.pdf","C.mobi",2,3)
    assert(disk[cache],"cold scan did not save shelf")
    visit("C.mobi","B.pdf",2,0)
    files[3]="D.epub"
    visit(nil,"D.epub",3,3) -- Same-second rename.
    visit(nil,"D.epub",3,0)
    files[4]="E.PDF"
    visit(nil,"E.PDF",4,4)
    files[4]=".hidden.epub"
    visit(nil,"D.epub",3,3)
    stamp=stamp+1
    visit(nil,"D.epub",3,3)
    for _,bad in ipairs({"error('must never execute')",root.."\n2\n"..clock.."\n../bad.epub\n",
                          string.rep("x",1024*1024+1)}) do
        disk[cache]=bad
        visit(nil,"D.epub",3,3)
    end
    clock=clock+3601
    visit(nil,"D.epub",3,3)
    io.open=function()error("unavailable cache")end
    visit(nil,"D.epub",3,3)
    fs.attributes,fs.dir=attrs,dir
    storage.getDataDir=originalGetDataDir
    io.open,os.remove,os.rename=open,remove,rename
end
print("Shelf cache hits, dynamic exclusions, expiry, mutations and corrupt cache fallback passed")

do
    local zone,homes,rtl=nil,0,false
    local dispatched
    package.loaded["ui/widget/buttondialog"]=base:extend{onCloseWidget=nop}
    package.loaded["ui/event"].new=function(_,name) return name end
    local screen=package.loaded.device.screen
    screen.getWidth=function() return 1236 end
    package.loaded["ui/bidi"]={mirroredUILayout=function() return rtl end}
    local d={x=32,w=1172,h=44}
    local f={settings={all_at_once=true,dynamic_filler=true},footerTextGenerators={nop},
        genAllFooterText=nop,genFooterText=nop,getTextWidth=function(_,text) return text==" " and 16 or 110 end,
        updateFooterTextGenerator=function(self) self.footerTextGenerators={nop};return true end,
        onUpdateFooter=nop,text_container={dimen=d},
        footer_content={dimen={contains=function(_,pos) return pos.y>=1580 end}}}
    values.nagi_reader_backup={}
    local view={footer_visible=true,footer=f}
    local r=plugin:new{ui={view=view,menu={registerToMainMenu=nop,onTapCloseMenu=nop},
        registerTouchZones=function(_,zones) zone=zones[1] end,
        handleEvent=function(_,name) dispatched=name end,onHome=function() homes=homes+1; return true end}}
    local items={filemanager={icon="folder"}}
    r:addToMainMenu(items)
    assert(items.filemanager.icon=="home" and items.nagi_home)
    r:onReaderReady()
    r:onReaderReady()
    assert(#f.footerTextGenerators==2 and f.footerTextGenerators[1]():find("Home"))
    local function press(x,y) return zone.handler({pos={x=x,y=y}}) end
    assert(not press(40,1500) and not press(500,1600))
    view.footer_visible=false
    assert(not press(40,1600))
    view.footer_visible=true
    assert(f:updateFooterTextGenerator() and #f.footerTextGenerators==2)
    assert(f.footerTextGenerators[1]():find("Menu"))
    assert(not press(150,1600))
    for _,target in ipairs({{1,1,"ShowToc"},{2,1,"ShowBookmark"},{2,2,"ShowGotoDialog"},{3,1,false}}) do
        dispatched=false
        assert(press(200,1600))
        panel.buttons[target[1]][target[2]].callback()
        assert(dispatched==target[3] and homes==0)
    end
    screen.getWidth=function() return 600 end
    assert(not f.footerTextGenerators[1]():find("Menu") and not press(200,1600))
    assert(press(60,1600))
    rtl=true
    assert(not press(60,1600) and press(1180,1600))
    items.nagi_home.callback()
    assert(homes==3)
end
print("Reader Home label, tap boundaries, mirrored layout and menu passed")

do
    local device=package.loaded.device
    local pd=device:getPowerDevice()
    local light,warm=12,50
    pd.fl_max=24
    pd.frontlightIntensity=function() return light end
    pd.frontlightWarmth=function() return warm end
    pd.setIntensity=function(_,v) light=v end
    pd.setWarmth=function(_,v) warm=v end
    device.getPowerDevice=function() return pd end
    device.hasFrontlight=function() return true end
    device.hasNaturalLight=function() return true end
    package.loaded["ui/widget/iconwidget"]=base:extend{paintTo=nop,free=nop}
    package.loaded["ui/uimanager"].close=nop
    local zones={}
    local reader=plugin:new{ui={view={},handleEvent=nop,registerTouchZones=function(_,items)
        for _,item in ipairs(items) do zones[item.id]=item.handler end
    end}}
    reader:onReaderReady()
    reader.ui.doc_props={display_title=string.rep("A long title ",12)}
    reader.ui.getCurrentPage=function() return 2 end
    reader.ui.document={getPageCount=function() return 3 end}
    local pull=zones.nagi_pull_swipe
    local ev={direction="south",pos={x=300,y=6}}
    for _,size in ipairs({{600,800},{1236,1648},{1648,1236}}) do
        device.screen.getWidth=function()return size[1] end
        device.screen.getHeight=function()return size[2] end
        assert(not pull({direction="south",pos={x=300,y=300}}))
        assert(not pull({direction="west",pos=ev.pos}))
        values.nagi_pull_down=false
        assert(not pull(ev))
        values.nagi_pull_down=true
        assert(pull(ev))
        local q=reader.quick
        local function render()
            q:paintTo({paintRect=nop,paintBorder=nop})
            local hits={}
            for _,r in ipairs(q.targets) do
                assert(r.x>=0 and r.x+r.w<=size[1] and r.y>=0 and r.y+r.h<=q.bottom and q.bottom<size[2])
                hits[r.id]=r
            end
            return hits
        end
        light,warm=12,50
        local hits=render()
        assert(hits.ShowPageBrowser and hits.edit and q.pageLabel=="2 / 3" and q.fraction==2/3)
        values.nagi_book_shortcut="unknown"
        assert(q:favorite()[1]=="ShowGotoDialog")
        q:editShortcut()
        panel.buttons[1][2].callback()
        assert(q:favorite()[1]=="ShowFulltextSearchInput")
        q.panel={}
        assert(q:favorite()[1]=="power")
        q:editShortcut()
        panel.buttons[2][1].callback()
        assert(q:favorite()[1]=="games")
        q.panel=nil
        assert(q:favorite()[1]=="ShowFulltextSearchInput")
        values.nagi_shelf_shortcut=nil
        local bar=hits.Brightness
        local pos={x=bar.x+5,y=bar.y+1}

        q:onQuickDrag(nil,{direction="east",start_pos=pos})
        assert(light==12)
        q:onQuickRelease(nil,{pos={x=bar.x+bar.w+100}})
        assert(light==24)
        hits=render()
        hits["Brightness+"].fn()
        assert(light==24)
        hits.Warmth.fn(hits.Warmth.x)
        assert(warm==0)
        q:onQuickTap(nil,{pos={x=5,y=q.bottom+5}})
        assert(not reader.quick)
        assert(zones.nagi_pull_pan({direction="south",start_pos=ev.pos,pos={x=300,y=300}}))
        reader.quick:onQuickSwipe(nil,{direction="north"})
        assert(not reader.quick)
    end
    reader.ui.doc_props=nil
    device.hasFrontlight=function() return false end
    assert(pull(ev) and #reader.quick.lights==0 and not reader.quick.bookTitle)
    reader.quick:onSuspend()
    assert(not reader.quick)
end
print("Pull-down gestures, orientation, dismissal, light bounds and device capabilities passed")
