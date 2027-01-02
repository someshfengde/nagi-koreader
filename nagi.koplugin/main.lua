local Widget = require("ui/widget/container/widgetcontainer")
local Input = require("ui/widget/container/inputcontainer")
local UI = require("ui/uimanager")
local Geom = require("ui/geometry")
local Gesture = require("ui/gesturerange")
local Screen = require("device").screen
local Font = require("ui/font")
local Text = require("ui/widget/textwidget")
local BB = require("ffi/blitbuffer")
local Event = require("ui/event")
local floor, min = math.floor, math.min
local ink, paper = BB.COLOR_BLACK, BB.COLOR_WHITE
local function gray(n) return BB.Color8(n) end
-- Limits count off-screen thumbnails only. No changes to OS power policy.
local modes={
    balanced={name="Balanced",keep=4,first=.10,gap=.055,sample=300},
    saver={name="Power save",keep=0,sample=900},
    fast={name="Performance",keep=12,first=.015,gap=.015,sample=300},
}
local function powerMode()
    local key=G_reader_settings:readSetting("nagi_power_mode","balanced")
    return modes[key] and key or "balanced"
end
local Panel = Input:extend{ covers_fullscreen=true, stop_events_propagation=true }
function Panel:init()
    self.power=powerMode()
    self.cache={}
    self.dimen = Geom:new{x=0,y=0,w=Screen:getWidth(),h=Screen:getHeight()}
    self.ges_events={ NagiPull={Gesture:new{ges="pan",range=self.dimen}}, NagiSwipe={Gesture:new{ges="swipe",range=self.dimen}}, NagiTap={Gesture:new{ges="tap",range=self.dimen}} }
end
function Panel:getSize() return self.dimen end
local Arcade=(function()
-- Nagi arcade. All mutable state is ordinary Lua data so a round can be saved.
local A = {}
local floor, min = math.floor, math.min
local function shuffle(a)
    for i=#a,2,-1 do
        local j=math.random(i)
        a[i],a[j]=a[j],a[i]
    end
end

-- Taps commute, and a second tap at the same spot cancels the first.
local function flip(v,i)
    v[i]=1-v[i]
    if i%4~=1 then v[i-1]=1-v[i-1] end
    if i%4~=0 then v[i+1]=1-v[i+1] end
    if i>4 then v[i-4]=1-v[i-4] end
    if i<=12 then v[i+4]=1-v[i+4] end
end
local function dark(v)
    for i=1,16 do if v[i]==1 then return false end end
    return true
end
-- Once the top row taps are chosen, the three following rows are forced.
local function solve(v)
    local best
    for seed=0,15 do
        local board,taps={},{}
        for i=1,16 do board[i]=v[i] end
        for i=1,16 do
            if (i<=4 and floor(seed/2^(i-1))%2==1) or (i>4 and board[i-4]==1) then
                flip(board,i)
                taps[#taps+1]=i
            end
        end
        if dark(board) and (not best or #taps<#best) then best=taps end
    end
    return best
end
function A.new(id)
    local s={id=id,moves=0,won=false,tiles={}}
    if id=="lights" then
        local positions={}
        for i=1,16 do positions[i]=i end
        s.history={}
        for attempt=1,24 do
            for i=1,16 do s.tiles[i]=0 end
            shuffle(positions)
            for i=1,math.random(4,7) do flip(s.tiles,positions[i]) end
            s.par=#solve(s.tiles)
            if s.par>=4 then break end
        end
        if s.par==0 then flip(s.tiles,6); s.par=1 end
    else
        s.found,s.count={},0
        for i=1,16 do s.tiles[i]=(i-1)%8+1 end
        shuffle(s.tiles)
    end
    return s
end
function A.tap(s,id)
    if s.won or type(id)~="string" then return end
    local i=tonumber(id:match("^g:(%d+)$"))
    if s.id=="lights" then
        if id=="g:hint" then
            local solution=solve(s.tiles)
            s.hint=solution and solution[1]
            return
        elseif id=="g:undo" then
            s.hint=nil
            i=table.remove(s.history)
            if not i then return end
            s.moves=s.moves-1
        elseif i and s.tiles[i] then
            s.history[#s.history+1]=i
            s.moves=s.moves+1
        else return end
        s.hint=nil
        flip(s.tiles,i)
        s.won=dark(s.tiles)
    else
        if not i or not s.tiles[i] or s.found[i] then return end
        -- Mismatches stay visible until the next card is chosen.
        if s.second then s.first,s.second=nil,nil end
        if not s.first then
            s.first=i
        elseif i~=s.first then
            s.moves=s.moves+1
            if s.tiles[i]==s.tiles[s.first] then
                s.found[i],s.found[s.first]=true,true
                s.first=nil
                s.count=s.count+1
                s.won=s.count==8
            else s.second=i end
        end
    end
    if s.won then return "won" end
end

-- Small stencil seals, independent of the device's installed fonts.
local seals={
    -- Summit
    {"....#....","...###...","..#####..","..#.#.#..",".#.....#.",".##...##.","##.....##","#########","........."},
    -- Pine
    {"....#....","...###...","..#####..","...###...",".#######.","..#####..","#########","....#....","...###..."},
    -- Gate
    {"#.......#","#########","..#...#..","#########","..#...#..","..#...#..","..#...#..",".##...##.",".##...##."},
    -- Flower
    {"...###...","...###...",".#..#..#.","##.....##","###.#.###","##.....##",".#..#..#.","...###...","...###..."},
    -- Crescent
    {"...####..",".####....",".###.....","###......","###......","####.....",".####...#","..######.","...####.."},
    -- Ripple
    {".........","..##...##",".####.###","##..##...",".........","..##...##",".####.###","##..##...","........."},
    -- Butterfly
    {"##.....##","###...###",".###.###.",".#######.","...###...",".#######.","####.####","###...###",".#.....#."},
    -- Nested diamonds
    {"....#....","...#.#...","..#...#..",".#..#..#.","#..###..#",".#..#..#.","..#...#..","...#.#...","....#...."},
}
local function stamp(c,number,x,y,d,color)
    local unit=math.max(1,floor(d/15))
    local left,top=floor(x-unit*4.5),floor(y-unit*4.5)
    for j,row in ipairs(seals[number]) do
        for a,b in row:gmatch("()#+()") do
            c.box(left+(a-1)*unit,top+(j-1)*unit,(b-a)*unit,unit,color)
        end
    end
end
function A.draw(s,c)
    local w,h,box,label,hit,gray,ink,paper=c.w,c.h,c.box,c.label,c.hit,c.gray,c.ink,c.paper
    local d=floor(min(w*.206,h*.122))
    local x0,y0=floor(w/2)-2*d,floor(h*.495)-2*d
    local gap=math.max(2,floor(d*.038))
    local size=d-2*gap
    local lights=s.id=="lights"
    local line
    if lights then
        line=s.won and "All lanterns out." or "Turn every lantern dark."
    else
        line=s.won and "All eight pairs found." or (s.second and "Choose a card to try again." or "Find the eight matching crests.")
    end
    label(line,w/2,h*.197,17,"center",w*.92,ink,"NotoSerif-Regular.ttf")
    local small
    if lights then
        small=s.hint and "Tap the outlined tile." or "Tap to toggle a tile and its four neighbors."
    else
        small=s.count.." / 8 pairs     ·     "..s.moves.." turns"
    end
    label(small,w/2,h*.231,14,"center",w*.93,gray(72))
    for i=1,16 do
        local x=x0+((i-1)%4)*d+gap
        local y=y0+floor((i-1)/4)*d+gap
        local cx,cy=x+size/2,y+size/2
        local function square(f,color)
            local a=floor(size*f)
            box(cx-floor(a/2),cy-floor(a/2),a,a,color)
        end
        if lights then
            local on=s.tiles[i]==1
            local bg=on and paper or gray(38)
            box(x,y,size,size,ink)
            square(.967,bg)
            if s.hint==i then
                square(.88,on and ink or paper)
                square(.78,bg)
            end
            local fg=on and ink or gray(118)
            local a=floor(size/18)
            box(cx-2*a,cy-5*a,4*a,a,fg)
            box(cx-3*a,cy-3*a,6*a,6*a,fg)
            box(cx-2*a,cy+4*a,4*a,a,fg)
            if on then
                for j=-1,1 do box(cx+j*1.6*a-.35*a,cy-2*a,.7*a,4*a,paper) end
            end
        elseif s.found[i] then
            box(x,y,size,size,gray(241))
            stamp(c,s.tiles[i],cx,cy,size,gray(118))
        elseif i==s.first or i==s.second then
            box(x,y,size,size,ink)
            square(.94,paper)
            stamp(c,s.tiles[i],cx,cy,size,ink)
        else
            box(x,y,size,size,gray(42))
            square(.85,gray(170))
            square(.83,gray(42))
            square(.16,paper)
            square(.10,gray(42))
        end
        if not s.won and (lights or not s.found[i]) then
            hit(x-gap,y-gap,d,d,"g:"..i)
        end
    end
    if lights then
        label(s.moves.." moves  /  par "..s.par,w/2,h*.782,15,"center",w*.44)
        if not s.won then
            label("Undo",w*.19,h*.782,16,"center",w*.21,s.moves==0 and gray(144) or ink)
            label("Hint",w*.81,h*.782,16,"center",w*.21)
            hit(w*.06,h*.748,w*.25,h*.067,"g:undo")
            hit(w*.69,h*.748,w*.25,h*.067,"g:hint")
        end
    else
        label(s.won and "Round complete" or "Pale crests are matched.",w/2,h*.782,15,"center",w*.9,gray(75))
    end
end
return A

end)()
local lfs=require("libs/libkoreader-lfs")
-- The profile uses KOReader's own bars, so the renderer reserves their space.
local Profile = {}
local header = {
    title=1, author=0, clock=1, auto_refresh=0, battery=1, battery_percent=0,
    page_number=0, page_count=0, reading_percent=0, chapter_marks=0, status_font_size=30,
}
function Profile.enabled()
    return G_reader_settings:readSetting("nagi_reader_backup") ~= nil
end
function Profile.toggle()
    local cfg=G_reader_settings
    local backup=cfg:readSetting("nagi_reader_backup")
    if backup then
        for key,item in pairs(backup) do
            if item.present then cfg:saveSetting(key,item.value) else cfg:delSetting(key) end
        end
        cfg:delSetting("nagi_reader_backup")
        return
    end
    local current=cfg:readSetting("footer") or require("apps/reader/modules/readerfooter").default_settings
    local footer={}
    for key,value in pairs(current) do footer[key]=value end
    local style={
        disabled=false, all_at_once=true, disable_progress_bar=false, progress_style_thin=true,
        progress_style_thin_height=3, progress_bar_position="above", progress_margin_width=16,
        align="center", items_separator="dot", item_prefix="compact_items", text_font_size=15,
        container_height=21, container_bottom_padding=5, text_font_bold=false, toc_markers=false,
        page_progress=true, percentage=true, book_chapter=true, book_chapter_max_width_pct=45,
        dynamic_filler=true, order={[0]="off","book_chapter","dynamic_filler","page_progress","percentage"},
        hide_empty_generators=true, reclaim_height=false, bottom_horizontal_separator=false,
    }
    for _,key in ipairs({"time","battery","pages_left","pages_left_book","chapter_progress","book_time_to_read",
            "chapter_time_to_read","book_author","book_title","bookmark_count","custom_text","frontlight",
            "frontlight_warmth","mem_usage","wifi_status","page_turning_inverted","chapter_progress_bar"}) do
        footer[key]=false
    end
    for key,value in pairs(style) do footer[key]=value end
    local changes={footer=footer,reader_footer_mode=1}
    for k,v in pairs(header) do changes["cre_header_"..k]=v end
    backup={}
    for k in pairs(changes) do
        local old=cfg:readSetting(k)
        backup[k]={present=old~=nil,value=old}
    end
    cfg:saveSetting("nagi_reader_backup",backup)
    cfg:saveSetting("nagi_header_30_applied",true)
    for k,v in pairs(changes) do cfg:saveSetting(k,v) end
end

local Insights={}
local function midnight(days)
    local t=os.date("*t")
    t.day,t.hour,t.min,t.sec,t.isdst=t.day+days,0,0,0,nil
    return os.time(t)
end
function Insights.week(empty)
    local week={total=0}
    for i=1,7 do week[i]={start=midnight(i-7),seconds=0} end
    if empty then return week end
    local db
    local ok=pcall(function()
        local file=require("datastorage"):getSettingsDir().."/statistics.sqlite3"
        if lfs.attributes(file,"mode")~="file" then return end
        db=require("lua-ljsqlite3/init").open(file)
        db:exec("PRAGMA query_only=ON")
        -- Build local midnight boundaries in Lua, including 23/25-hour days.
        local cols={}
        for i,day in ipairs(week) do
            local stop=week[i+1] and week[i+1].start or midnight(1)
            cols[i]=string.format("coalesce(sum(case when start_time >= %d and start_time < %d then duration end),0)",day.start,stop)
        end
        local sql="SELECT "..table.concat(cols,",")..
            string.format(" FROM page_stat_data WHERE start_time >= %d AND start_time < %d",week[1].start,midnight(1))
        local totals={db:rowexec(sql)}
        for i,day in ipairs(week) do
            day.seconds=assert(tonumber(totals[i]))
            week.total=week.total+day.seconds
        end
        week.ready=true
    end)
    if db then pcall(db.close,db) end
    if not ok then week.ready=false end
    return week
end
function Insights.sample()
    local ok,cap=pcall(function() return require("device"):getPowerDevice():getCapacity() end)
    cap=ok and tonumber(cap)
    if not cap or cap<0 or cap>100 then return end
    local samples=G_reader_settings:readSetting("nagi_charge_history",{})
    local now=os.time()
    local last=samples[#samples]
    if last and now-last[1]<300 and last[2]==cap then return cap end
    while #samples>0 and (samples[1][1]<now-7*86400 or #samples>=336) do table.remove(samples,1) end
    if last and now<=last[1] then return cap end
    samples[#samples+1]={now,cap}
    G_reader_settings:saveSetting("nagi_charge_history",samples)
    return cap
end
local function minutes(sec)
    local n=floor(sec/60+.5)
    if sec>0 and n==0 then return "<1m" end
    if n<60 then return n.."m" end
    return string.format("%dh %02dm",floor(n/60),n%60)
end
function Insights.paint(self,c,full)
    local w,h,box,label=c.w,c.h,c.box,c.label
    local m=floor(.062*w)
    local span=w-2*m
    local week=self.week or Insights.week()
    local muted,soft=c.gray(76),c.gray(192)
    local peak=60
    for _,d in ipairs(week) do peak=math.max(peak,d.seconds) end
    local x,y,width,height=m,h*.837,w*.17,h*.046
    if full then
        x,y,width,height=m,h*.407,span,h*.149
        label("Last seven days",m,h*.166,22,nil,span*.63,c.ink,c.serif)
        label(week.ready and minutes(week.total) or "No data",w-m,h*.166,19,"right",span*.36)
    else
        box(m,h*.768,span,2,soft)
        label("Today",m+w*.196,h*.793,13,nil,w*.22,muted)
        label(week.ready and minutes(week[7].seconds) or "—",m+w*.196,h*.831,18,nil,w*.225,c.ink,c.serif)
        box(w*.5,h*.786,2,h*.052,soft)
        c.hit(0,h*.766,w,h*.093,"insights")
    end
    -- One observation per local calendar day. Leave missing statistics blank.
    local function connect(x1,y1,x2,y2,r)
        local dx,dy=x2-x1,y2-y1
        local count=math.max(1,math.ceil(math.max(math.abs(dx),math.abs(dy))/r))
        for j=0,count do
            box(x1+dx*j/count-r,y1+dy*j/count-r,2*r,2*r)
        end
    end
    local step=width/7
    local radius=math.max(1,floor(min(w,h)*(full and .0025 or .0018)))
    local points={}
    if full then
        for j=0,2 do box(x,y-height*j/2,width,2,c.gray(218)) end
    end
    for i,d in ipairs(week) do
        local px=x+(i-.5)*step
        local py=y-height*d.seconds/peak
        if full then label(os.date("%a",d.start),px,y+h*.031,14,"center",step) end
        if week.ready then
            local prev=points[i-1]
            if prev then connect(prev.x,prev.y,px,py,radius) end
            points[i]={x=px,y=py,seconds=d.seconds}
        end
    end
    local function dot(point,r,color)
        for row=-r,r do
            local dx=floor(math.sqrt(r*r-row*row))
            box(point.x-dx,point.y+row,2*dx+1,1,color)
        end
    end
    for i,point in ipairs(points) do
        local r=math.max(2,floor(min(w,h)*(full and .008 or .0035)))
        dot(point,r,c.ink)
        if i<7 and full then dot(point,math.max(1,r-2*radius),c.paper) end
        if full then
            local n=floor(point.seconds/60+.5)
            local text=n==0 and point.seconds>0 and "<1m" or n.."m"
            label(text,point.x,point.y-h*.024,13,"center",step)
        end
    end
    if not week.ready and full then
        label("Reading statistics unavailable",w/2,y-height*.75,15,"center",span,muted)
    end
    local samples=G_reader_settings:readSetting("nagi_charge_history",{})
    local now=os.time()
    local first=now-86400
    local low,high=0,100
    if not full then
        low,high=100,0
        for _,s in ipairs(samples) do
            if s[1]>=first and s[1]<=now then low,high=min(low,s[2]),math.max(high,s[2]) end
        end
        low,high=low-3,high+3
    end
    local a,b
    x,y,width,height=w*.546,h*.839,w*.158,h*.052
    if full then
        x,y,width,height=m,h*.746,span,h*.153
        box(m,h*.486,span,2,soft)
        label("Battery",m,h*.536,22,nil,span*.5,c.ink,c.serif)
        label("Last 24 hours",w-m,h*.536,16,"right",span*.48,muted)
        for j=0,2 do box(x,y-height*j/2,width,2,c.gray(206)) end
    end
    for _,s in ipairs(samples) do
        if s[1]>=first and s[1]<=now then
            local px=x+(s[1]-first)*width/86400
            local py=y-height*(s[2]-low)/(high-low)
            local r=math.max(1,floor(min(w,h)*(full and .003 or .002)))
            if b then connect(b.x,b.y,px,py,r) end
            box(px-r,py-r,2*r+1,2*r+1)
            b={x=px,y=py,v=s[2],time=s[1]}
            a=a or b
        end
    end
    local delta=a and string.format("%d→%d%%",a.v,b.v) or "—"
    if full then
        label(os.date("%H:%M",first),m,h*.78,13,nil,w*.2,muted)
        label("Now",w-m,h*.78,13,"right",w*.2,muted)
        local summary="Waiting for more battery readings"
        if a and a~=b then
            summary=string.format("%d%% to %d%% in %s, including charging",a.v,b.v,minutes(b.time-a.time))
        end
        label(summary,w/2,h*.834,16,"center",span)
    else
        label("Battery · 24h",w*.72,h*.793,12,nil,w*.20,muted)
        label(a and a~=b and delta or "—",w*.72,h*.831,15,nil,w*.19,c.ink,c.serif)
        label("›",w-m,h*.811,22,"right",w*.04)
    end
end

local Home=(function()
-- Nagi's portrait reading desk. All dimensions use KOReader screen pixels.
local floor, min, max, sqrt = math.floor, math.min, math.max, math.sqrt
local nav = {{"Library","books"},{"Search","search"},{"Games","play"},
             {"Stats","stats"},{"Settings","settings"},{"Tools","tools"}}

-- A long title gets two balanced lines, preferably split at a subtitle.
local function heading(title)
    local text=tostring(title or ""):gsub("%s+"," ")
    local function count(t) return (t:gsub("[\128-\191]","")):len() end
    if count(text)<=19 then return text,"" end
    local target=min(19,math.ceil(count(text)*.52))
    local split,cost=nil,math.huge
    for at in text:gmatch("() ") do
        local length=count(text:sub(1,at-1))
        if length>21 then break end
        local score=math.abs(length-target)
        if text:sub(at-1,at-1)==":" and length>6 then score=score-5 end
        if score<cost then cost,split=score,at end
    end
    if split then return text:sub(1,split-1),text:sub(split+1) end
    return text,""
end

return function(self,c)
    local w,h,box,label,hit=c.w,c.h,c.box,c.label,c.hit
    local ink,paper,serif=c.ink,c.paper,c.serif
    local ash,mist,pale=c.gray(75),c.gray(154),c.gray(212)
    local m=floor(.062*w)
    local right,span=w-m,w-2*m
    local unit=max(1,floor(min(w,h)/360))
    local function rect(x,y,width,height,color)
        box(x,y,max(1,width),max(1,height),color or ink)
    end
    local function disk(x,y,r,color)
        r=max(1,floor(r))
        for j=-r,r do
            local a=floor(sqrt(r*r-j*j))
            rect(x-a,y+j,2*a+1,1,color)
        end
    end
    local function ring(x,y,r,t)
        disk(x,y,r,ink)
        disk(x,y,r-t,paper)
    end
    -- Compact ink landscape, drawn without fonts or external images.
    local function landscape(x,y,size)
        local d=max(1,floor(size))
        disk(x+d*.75,y+d*.16,d*.117,ink)
        for i=0,d-1 do
            local t=i/d
            local rear=max(0,1-math.abs(t-.61)*2.4)
            local near=max(0,1-math.abs(t-.37)*2.5)
            local a=floor(.27*d*rear^1.4)
            local b=floor(.405*d*near^1.35)
            local base=y+.48*d
            if a>0 then rect(x+i,base-a,1,a,mist) end
            if b>0 then
                rect(x+i,base-b,1,b,ink)
                if b>.31*d then
                    local snow=floor((b-.31*d)*(1+.18*math.sin(t*105)))
                    if snow>0 then rect(x+i,base-b,1,snow,paper) end
                end
            end
        end
        rect(x,y+.48*d,d,unit)
        rect(x+.16*d,y+.55*d,.42*d,unit,ash)
        rect(x+.64*d,y+.55*d,.17*d,unit,mist)
    end
    local hour=tonumber(os.date("%H"))
    local period=hour<12 and "morning" or (hour<17 and "afternoon" or "evening")
    local clock=c.clock or os.date("%H:%M")
    local battery=tonumber(c.cap)
    -- Keep the time on the screen axis, independent of date and charge widths.
    local wide=w>h
    local status=h*(wide and .032 or .033)
    local date=os.date("%a")..", "..os.date("%d"):gsub("^0","").." "..os.date("%b")
    local scale=min(w,h)
    label(date,m,status,15,nil,span*.38,ink)
    label(clock,w*.5,status,17,"center",span*.22,ink)
    if battery then
        local pct=max(0,min(100,floor(battery)))
        local stroke=max(1,floor(scale*.002))
        local bw,bh=floor(scale*.044),2*floor(scale*.011)
        local bx,by=right-bw-2*stroke,floor(status-bh/2)
        rect(bx,by,bw,bh)
        rect(bx+stroke,by+stroke,bw-2*stroke,bh-2*stroke,paper)
        rect(bx+bw,status-2*stroke,2*stroke,4*stroke)
        if pct>0 then
            rect(bx+2*stroke,by+2*stroke,(bw-4*stroke)*pct/100,bh-4*stroke)
        end
        label(pct.."%",bx-scale*.012,status,15,"right",span*.21,ink)
    end
    hit(right-.23*scale,0,.23*scale,h*.055,"power")
    local logo=scale*(wide and .078 or .099)
    local row=h*.091
    landscape(m,row-.29*logo,logo)
    local greeting_x=m+logo+scale*.018
    local timer_w=scale*(c.focus and .243 or .185)
    local timer_x=right-timer_w
    local name=G_reader_settings:readSetting("nagi_name","")
    label("Good "..period..(name~="" and ", "..name or ""),greeting_x,row,wide and 20 or c.focus and 21 or 23,nil,
          timer_x-greeting_x-scale*.014,ink,serif)
    if c.focus then
        rect(timer_x,row-h*.023,timer_w,h*.046,ink)
        label(c.focus,timer_x+timer_w/2,row,15,"center",timer_w-.016*scale,paper)
    else
        local r=scale*.012
        local tw=label("Timer",right,row,16,"right",timer_w-.045*scale)
        local x=right-tw-r-scale*.012
        ring(x,row,r,unit)
        rect(x-unit/2,row-r*.56,unit,r*.65)
        rect(x,row,r*.48,unit)
    end
    hit(timer_x-.005*scale,h*.055,timer_w+.025*scale,h*.073,"timer")
    rect(m,h*.131,span,unit)

    local b=self.current
    if b then
        local coverWidth=min(.242*w,.185*h)
        c.cover(b,m,.16*h,coverWidth,.251*h)
        local x=m+coverWidth+scale*.044
        local width=right-x
        label("CONTINUE  READING",x,h*.18,14,nil,width,ash)
        local first,second=heading(b.title)
        if wide and #b.title<34 then first,second=b.title,"" end
        local has_author=type(b.author)=="string" and b.author~=""
        local mid=h*(has_author and .255 or .273)
        local size=wide and 20 or second=="" and 25 or 23
        label(first,x,mid-(second~="" and h*.022 or 0),size,nil,width,ink,serif)
        if second~="" then label(second,x,mid+h*.022,size,nil,width,ink,serif) end
        if has_author then label(b.author:gsub("[\r\n]+",", "),x,.328*h,15,nil,width,ash) end
        local progress=tonumber(b.progress)
        if progress then
            local fraction=max(0,min(1,progress))
            local length=width-w*.126
            rect(x,h*.385,length,h*.006,pale)
            if fraction>0 then rect(x,h*.385,length*fraction,h*.006) end
            label(floor(fraction*100+.5).."%",right,.388*h,16,"right",.12*w)
        else
            label("Open book  ›",x,.388*h,16,nil,width)
        end
        hit(0,.132*h,w,.31*h,"resume")
    else
        landscape((w-.23*scale)/2,h*.17,.23*scale)
        label("Choose a book to begin",w/2,h*.327,24,"center",span,ink,serif)
        label("Open library  ›",w/2,h*.391,16,"center",span,ash)
        hit(0,.132*h,w,.31*h,"books")
    end
    rect(m,h*.447,span,unit,mist)
    label("My library",m,.493*h,22,nil,.43*w,ink,serif)
    if self.page and self.pages and self.pages>1 then
        local cx=right-.185*w
        label("‹",cx-.14*w,.49*h,26,"center",.09*w)
        label(tostring(self.page).." / "..self.pages,cx,.493*h,15,"center",.16*w,ash)
        label("›",cx+.14*w,.49*h,26,"center",.09*w)
        hit(0,h*.451,cx-.21*w,h*.08,"books")
        hit(cx-.21*w,h*.451,.14*w,h*.08,"prevpage")
        hit(cx+.07*w,h*.451,.14*w,h*.08,"nextpage")
    else
        label("View all  ›",right,.493*h,15,"right",.32*w,ash)
        hit(0,h*.451,w,h*.08,"books")
    end
    local gap=floor(w*.028)
    local cw=floor((span-3*gap)/4)
    local shelf=self.shelf or {}
    local offset=(4-min(#shelf,4))*(cw+gap)/2
    for i=1,min(4,#shelf) do
        local item=shelf[i]
        local x=m+offset+(i-1)*(cw+gap)
        if wide then
            local bw=h*.119
            c.cover(item,x,h*.545,bw,h*.178)
            local tx=x+bw+h*.014
            local tw=cw-bw-h*.014
            local lines={""}
            for word in item.title:gmatch("%S+") do
                local last=lines[#lines]
                if last~="" and #last+#word>10 then
                    lines[#lines+1]=word
                else
                    lines[#lines]=last=="" and word or last.." "..word
                end
            end
            for j=1,min(#lines,3) do label(lines[j],tx,h*(.536+j*.032),13,nil,tw,ink,serif) end
            label(item.progress and floor(item.progress*100+.5).."%" or "Open",tx,h*.699,13,nil,tw,ash)
        else
            c.cover(item,x,h*.54,cw,h*.196)
        end
        local progress=tonumber(item.progress)
        if progress and progress>0 then
            rect(x,h*.748,cw,unit,pale)
            rect(x,h*.748,cw*min(1,progress),unit)
        end
        hit(x-gap/2,h*.532,cw+gap,h*.233,"shelf"..i)
    end
    if #shelf==0 then
        label("Browse your books",w/2,h*.639,18,"center")
        hit(0,h*.532,w,h*.233,"books")
    end
    -- Monochrome pictograms keep all six actions legible on older e-ink panels.
    local function icon(i,x,y)
        local r=floor(min(.018*w,.014*h))
        local t=max(2,floor(r*.19))
        if i==1 then
            rect(x-r,y-r*.78,t*1.4,r*1.56)
            rect(x-r*.43,y-r,t*1.4,r*1.78)
            for j=0,r*1.54 do rect(x+.1*r+j*.29,y-r*.76+j,t*1.5,1) end
        elseif i==2 then
            ring(x-.2*r,y-.2*r,r*.7,t)
            for j=0,r*.58 do rect(x+.29*r+j,y+.29*r+j,t,t) end
        elseif i==3 then
            for j=-1,1,2 do for k=-1,1,2 do
                local a,b=x+j*.48*r,y+k*.48*r
                rect(a-r*.37,b-r*.37,r*.74,r*.74)
                if j==1 and k==-1 then rect(a-r*.37+t,b-r*.37+t,r*.74-2*t,r*.74-2*t,paper) end
            end end
        elseif i==4 then
            for k=0,2 do
                local height=r*(.74+.51*k)
                rect(x+(-.84+k*.64)*r,y+.85*r-height,.4*r,height)
            end
        elseif i==5 then
            for j=-1,1 do
                local line=y+r*.65*j
                rect(x-r,line-t/2,2*r,t)
                disk(x+(j==0 and -.4 or .4)*r,line,r*.24,ink)
            end
        else
            for j=-1,1 do for k=-1,1 do disk(x+.73*r*j,y+.73*r*k,r*.18,ink) end end
        end
    end
    Insights.paint(self,c,false)
    local top=.859*h
    rect(m,top,span,unit)
    for i,v in ipairs(nav) do
        local x=m+(i-1)*span/6
        icon(i,x+span/12,top+h*.047)
        label(v[1],x+span/12,top+h*.092,14,"center",span/6-4)
        hit(x,top,span/6,h-top,v[2])
    end
end

end)()
-- Relabel and reflect a uniquely solvable four-by-four puzzle.
local function puzzle()
    local seq={1,2,3,4}
    for i=4,2,-1 do local j=math.random(i); seq[j],seq[i]=seq[i],seq[j] end
    local givens={[0]=1,[1]=1,[6]=1,[7]=1,[10]=1,[13]=1}
    local a,b,c=math.random(2),math.random(2),math.random(2)
    local p={cells={},fixed={},answer={}}
    for k=0,15 do
        local r,col=floor(k/4),k%4
        if a==1 then r=3-r end
        if b==1 then col=3-col end
        if c==1 then col,r=r,col end
        local i=r*4+col+1
        local v=seq[tonumber(("1234341221434321"):sub(k+1,k+1))]
        p.answer[i]=v
        if givens[k] then p.cells[i]=v; p.fixed[i]=true end
    end
    return p
end
local List=require("ui/widget/booklist")
local Render=require("ui/renderimage")
local root=G_reader_settings:readSetting("home_dir") or "/mnt/us/Books"
if lfs.attributes(root,"mode")~="directory" then root="/mnt/us/documents" end
local function resolve(path)
    if not path then return end
    if lfs.attributes(path,"mode")=="file" then return path end
    local name=path:match("([^/]+)$")
    if name and lfs.attributes(root.."/"..name,"mode")=="file" then return root.."/"..name end
end
local function book(path,opened)
    local title=path:match("([^/]+)$"):gsub("%.[^%.]+$",""):gsub("_"," ")
    local b={path=path,title=title}
    pcall(function()
        if opened==true or (opened==nil and List.hasBookBeenOpened(path)) then
            local doc=List.getDocSettings(path)
            local props=doc:readSetting("doc_props") or {}
            b.title=props.title or b.title
            b.author=props.authors
            b.progress=tonumber(doc:readSetting("percent_finished"))
        end
    end)
    return b
end
local titles={sudoku="Mini Sudoku",lights="Lanterns",pairs="Crest Pairs"}
local info={
    sudoku="Fill the four-by-four grid.",
    lights="Put out every lantern.",
    pairs="Find eight matching crests."
}
local function duration(sec)
    sec=math.max(0,floor(sec))
    return string.format("%02d:%02d",floor(sec/60),sec%60)
end
local function remaining(self)
    local rt=self.owner.ui.readtimer
    if rt and rt:scheduled() then return math.ceil(rt:remaining()) end
end
function Panel:elapsed()
    return (self.round.elapsed or 0)+(self.began and math.max(0,os.time()-self.began) or 0)
end
function Panel:pauseRound()
    if self.round then self.round.elapsed=self:elapsed() end
    self.began=nil
end
function Panel:save()
    G_reader_settings:saveSetting("nagi_arcade_v3",self.record)
end
function Panel:finish()
    if self.round.finished then return end
    self:pauseRound()
    local t=self.round.elapsed
    self.round.finished=true
    self.record.wins=(self.record.wins or 0)+1
    local best=self.record.best
    best[self.mode]=min(best[self.mode] or t,t)
    self:save()
end
function Panel:begin(id,reset)
    self.mode=id
    if reset or not self.record.games[id] then
        self.record.games[id]=id=="sudoku" and puzzle() or Arcade.new(id)
    end
    self.round=self.record.games[id]
    self.began=not self.round.finished and os.time() or nil
    self.selected=nil
    self.message=nil
    self.confirm=nil
    self.paused=nil
end
function Panel:go(where)
    self:pauseRound()
    self:save()
    self:cancelCovers()
    self:cancelWeek()
    if where=="home" and self.week and self.week[7].start~=midnight(0) then self.week=Insights.week() end
    self.mode=where
    if where=="home" then self:loadCovers(); self:loadWeek() end
    self.round=nil
    self.paused=nil
    self.confirm=nil
    self.selected=nil
    self.message=nil
    self:refresh()
end
function Panel:onBack()
    self:go(titles[self.mode] and "games" or "home")
    return true
end
function Panel:onClose() return self:onBack() end
function Panel:onSimpleUIGoHomescreen() self:go("home"); return true end
Panel.onSimpleUIToggleHomeLibrary=Panel.onSimpleUIGoHomescreen
function Panel:onSetDimensions(d)
    local w,h=Screen:getWidth(),Screen:getHeight()
    if w~=self.dimen.w or h~=self.dimen.h then
        self:clearCovers()
        self.targets={}
        self.dimen=Geom:new{x=0,y=0,w=w,h=h}
        self.ges_events.NagiTap[1]=Gesture:new{ges="tap",range=self.dimen}
        self.ges_events.NagiPull[1]=Gesture:new{ges="pan",range=self.dimen}
        self.ges_events.NagiSwipe[1]=Gesture:new{ges="swipe",range=self.dimen}
        self:loadCovers()
        self:refresh()
    end
end
function Panel:onSuspend()
    self:cancelWeek()
    self.suspended=true
    self:cancelCovers()
    Insights.sample()
    self:pauseRound()
    self:save()
    if self.tick then UI:unschedule(self.tick) end
end
function Panel:onResume()
    self.suspended=false
    self.weekPending=false
    if not self.week or not self.week.ready or self.week[7].start~=midnight(0) then self.week=Insights.week() end
    self:loadCovers()
    self.charge=Insights.sample()
    if self.round and not self.round.finished and not self.paused then self.began=os.time() end
    self:refresh()
end
function Panel:arm()
    if self.closed or self.suspended then return end
    if not self.tick then
        self.tick=function()
            if self.closed or self.suspended then return end
            if UI:getTopmostVisibleWidget()~=self then
                UI:scheduleIn(60,self.tick)
                return
            end
            local h,w=self.dimen.h,self.dimen.w
            if self.mode=="home" and self.week and self.week[7] and self.week[7].start~=midnight(0) then
                self.week=Insights.week()
                self:refresh()
                return
            end
            local y,dh=0,.135
            if self.mode=="timer" then y,dh=0,remaining(self) and .49 or 1 end
            UI:setDirty(self,"ui",Geom:new{x=0,y=floor(y*h),w=w,h=math.ceil(dh*h)})
            self:arm()
        end
    end
    UI:unschedule(self.tick)
    local quick=self.began or (self.mode=="timer" and remaining(self))
    if self.power=="saver" and not quick and not (self.mode=="home" and remaining(self)) then return end
    local delay=quick and 1 or 60-os.time()%60
    if self.mode=="home" and remaining(self) then
        delay=min(delay,math.max(1,min(self.power=="saver" and 60 or 10,remaining(self))))
    end
    UI:scheduleIn(delay,self.tick)
end
function Panel:refresh()
    if self.closed then return end
    UI:setDirty(self,"ui",self.dimen)
    self:arm()
end
local function release(b)
    if b and b.image then b.image:free(); b.image=nil end
end
function Panel:cancelCovers()
    if self.coverStep then UI:unschedule(self.coverStep); self.coverStep=nil end
end
function Panel:clearCovers()
    self:cancelCovers()
    release(self.current)
    if self.current then self.current.tried=nil end
    for _,b in ipairs(self.shelf or {}) do release(b); b.tried=nil end
    for _,b in ipairs(self.cache) do release(b) end
    self.cache={}
end
function Panel:setPower(key)
    if not modes[key] or key==self.power then return end
    self:clearCovers()
    self.power=key
    G_reader_settings:saveSetting("nagi_power_mode",key)
    self:loadCovers()
    self:refresh()
end
function Panel:setPage(page)
    self:cancelCovers()
    local previous=self.shelf or {}
    self.page=(page-1)%self.pages+1
    self.shelf={}
    local start=(self.page-1)*4
    for i=start+1,min(start+4,#self.files) do
        local path=self.files[i].path
        local cached
        for j=#self.cache,1,-1 do
            if self.cache[j].path==path then cached=table.remove(self.cache,j); break end
        end
        self.shelf[#self.shelf+1]=cached or book(path,self.files[i].opened)
    end
    for _,b in ipairs(previous) do self.cache[#self.cache+1]=b end
    while #self.cache>modes[self.power].keep do release(table.remove(self.cache,1)) end
end
function Panel:turn(n)
    if self.pages>1 then self:setPage(self.page+n); self:loadCovers(); self:refresh() end
end
-- One overlay per pull. No polling or permanent status widgets.
local Quick=Input:extend{stop_events_propagation=true}
local function pullEnabled()
    return G_reader_settings:readSetting("nagi_pull_down",true)
end
local function fromTop(ev)
    local p=ev.start_pos or ev.pos
    return ev.direction=="south" and p and p.y<=Screen:getHeight()*.10 and pullEnabled()
end
function Quick:init()
    local w,h=Screen:getWidth(),Screen:getHeight()
    self.dimen=Geom:new{x=0,y=0,w=w,h=h}
    self.ges_events={QuickTap={Gesture:new{ges="tap",range=self.dimen}},
        QuickSwipe={Gesture:new{ges="swipe",range=self.dimen}},
        QuickDrag={Gesture:new{ges="pan",range=self.dimen}},
        QuickRelease={Gesture:new{ges="pan_release",range=self.dimen}}}
    local device=require("device")
    local pd=device:getPowerDevice()
    self.lights={}
    if device:hasFrontlight() then
        self.lights[1]={name="Brightness",max=pd.fl_max,step=1,
            get=function() return pd:frontlightIntensity() end,
            set=function(v) pd:setIntensity(v) end}
        if device:hasNaturalLight() then
            self.lights[2]={name="Warmth",max=100,step=5,suffix="%",
                get=function() return pd:frontlightWarmth() end,
                set=function(v) pd:setWarmth(v) end}
        end
    end
    self.charge=pd:getCapacity()
    -- Use only metadata already held by the open book or dashboard.
    local ui=self.owner.ui
    if self.panel then
        local b=self.panel.current
        if b then self.bookTitle,self.fraction=b.title,b.progress end
    elseif ui.doc_props then
        self.bookTitle=ui.doc_props.display_title or ui.doc_props.title
        if ui.getCurrentPage and ui.document and ui.document.getPageCount then
            local page,total=ui:getCurrentPage(),ui.document:getPageCount()
            if page and total and total>0 then
                self.fraction=page/total
                self.pageLabel=page.." / "..total
            end
        end
    end
    if self.fraction then self.fraction=math.max(0,min(1,self.fraction)) end
end
function Quick:getSize() return self.dimen end
function Quick:onClose()
    if not self.closed then
        self.closed=true
        self.owner.quick=nil
        UI:close(self)
    end
    return true
end
Quick.onBack=Quick.onClose
function Quick:onSetDimensions() self:onClose() end
function Quick:onSuspend() self:onClose() end
function Quick:onQuickSwipe(_,ev)
    self.drag=nil
    if ev.direction=="north" then self:onClose()
    elseif (ev.direction=="east" or ev.direction=="west") and ev.end_pos then
        self:adjustTrack(ev.pos,ev.end_pos.x)
    end
    return true
end
-- Commit at lift, keeping e-ink refreshes and hardware writes off the pan path.
function Quick:adjustTrack(start,x)
    for _,r in ipairs(self.targets or {}) do
        if (r.id=="Brightness" or r.id=="Warmth") and start.x>=r.x and start.x<r.x+r.w
            and start.y>=r.y and start.y<r.y+r.h then
            r.fn(x)
            return
        end
    end
end
function Quick:onQuickDrag(_,ev)
    self.drag=(ev.direction=="east" or ev.direction=="west") and ev.start_pos or nil
    return true
end
function Quick:onQuickRelease(_,ev)
    if self.drag then self:adjustTrack(self.drag,ev.pos.x);self.drag=nil end
    return true
end
function Quick:onQuickTap(_,ev)
    local x,y=ev.pos.x,ev.pos.y
    if not self.bottom or y>=self.bottom then return self:onClose() end
    for _,r in ipairs(self.targets) do
        if x>=r.x and x<r.x+r.w and y>=r.y and y<r.y+r.h then
            r.fn(x)
            break
        end
    end
    return true
end
-- One replaceable tile in each context keeps Home and KOReader in fixed places.
function Quick:shortcuts()
    if self.panel then
        return "nagi_shelf_shortcut",{
            {"power","Power mode","appbar.tools"},{"timer","Timer","position.marker"},
            {"games","Games","appbar.pokeball"},{"history","History","book.opened"},
        }
    end
    return "nagi_book_shortcut",{
        {"ShowGotoDialog","Go to page","book.opened"},{"ShowFulltextSearchInput","Find in book","appbar.search"},
        {"ShowHist","History","appbar.filebrowser"},{"ShowBookInfo","Book details","info"},
    }
end
function Quick:favorite()
    local key,options=self:shortcuts()
    local saved=G_reader_settings:readSetting(key)
    for _,option in ipairs(options) do if option[1]==saved then return option end end
    return options[1]
end
function Quick:editShortcut()
    local key,options=self:shortcuts()
    local selected=self:favorite()[1]
    local dialog
    local rows={{},{}}
    for i,option in ipairs(options) do
        local row=rows[math.ceil(i/2)]
        row[#row+1]={text=(option[1]==selected and "✓ " or "")..option[2],callback=function()
            UI:close(dialog)
            G_reader_settings:saveSetting(key,option[1])
            if not self.closed then UI:setDirty(self,"ui",self.dimen) end
        end}
    end
    rows[3]={{text="Cancel",callback=function() UI:close(dialog) end}}
    dialog=require("ui/widget/buttondialog"):new{
        title=self.panel and "Bottom-left shortcut on the shelf" or "Bottom-left shortcut in books",
        title_align="center",buttons=rows}
    UI:show(dialog)
end
function Quick:activate(key)
    self:onClose()
    local owner,p=self.owner,self.panel
    if key=="home" and not p then return owner:readerHome() end
    if key=="resume" and p and p.current then return p:openBook(p.current.path) end
    if key=="history" and p then owner.ui.history:onShowHist();return end
    if key=="night" then UI:broadcastEvent(Event:new("ToggleNightMode"));return end
    if key=="menu" then owner.ui.menu:onShowMenu();return end
    if p then p:go(key) else owner.ui:handleEvent(Event:new(key)) end
end
function Quick:paintTo(bb)
    local w,h=self.dimen.w,self.dimen.h
    local s=min(w,h)
    local function unit(n) return floor(n*s/600+.5) end
    local m,g,row,head,tile,foot=unit(24),unit(10),unit(56),unit(66),unit(72),unit(42)
    local span=w-2*m
    local strip=self.bookTitle and unit(59) or 0
    local top=head+strip+#self.lights*row+g
    self.bottom=top+tile*2+g+foot
    self.targets={}
    local function hit(id,x,y,width,height,fn)
        self.targets[#self.targets+1]={id=id,x=x,y=y,w=width,h=height,fn=fn}
    end
    local function text(str,x,y,size,limit,align,face)
        local t=Text:new{text=str,face=Font:getFace(face or "cfont",size),max_width=floor(limit),fgcolor=ink}
        local d=t:getSize()
        t:paintTo(bb,floor(x-(align or 0)*d.w),floor(y-d.h/2))
        t:free()
    end
    local Icon=require("ui/widget/iconwidget")
    local function icon(name,x,y,size)
        local i=Icon:new{icon=name,width=size,height=size}
        i:paintTo(bb,floor(x-size/2),floor(y-size/2))
        i:free()
    end
    bb:paintRect(0,0,w,self.bottom,paper)
    local line=math.max(1,unit(1))
    bb:paintRect(0,self.bottom-line,w,line,ink)
    text("Quick settings",m,head/2,23,span*.53,0,"NotoSerif-Regular.ttf")
    local status=os.date("%H:%M")..(self.charge and "   ·   "..self.charge.."%" or "")
    text(status,w-m-unit(42),head/2,15,span*.37,1)
    icon("close",w-m-unit(10),head/2,unit(23))
    hit("close",w-m-unit(34),0,m+unit(34),head,function() self:onClose() end)
    bb:paintRect(m,head,span,line,gray(185))
    if self.bookTitle then
        local action=self.panel and "Resume" or "Page browser"
        local detail=self.pageLabel or (self.fraction and floor(self.fraction*100+.5).."%") or ""
        local y=head+floor(strip*.43)
        icon("book.opened",m+unit(12),y,unit(22))
        text(self.bookTitle,m+unit(35),y,16,span-unit(263))
        text(detail,w-m-unit(142),y,14,unit(76),1)
        text(action.."  ›",w-m,y,15,unit(135),1,"tfont")
        local bar=unit(3)
        bb:paintRect(m,head+strip-bar,span,bar,gray(214))
        if self.fraction and self.fraction>0 then
            bb:paintRect(m,head+strip-bar,math.max(1,floor(span*self.fraction)),bar,ink)
        end
        local id=self.panel and "resume" or "ShowPageBrowser"
        hit(id,m,head,span,strip,function() self:activate(id) end)
        head=head+strip
    end
    for index,control in ipairs(self.lights) do
        local y=head+(index-1)*row
        local cy=y+floor(row/2)
        local value=control.get()
        local start,stop=m+unit(192),w-m-unit(55)
        text(control.name,m,cy,16,unit(103))
        text(value..(control.suffix or ""),m+unit(138),cy,14,unit(44),1)
        local function adjust(v)
            v=math.max(0,min(control.max,floor(v+.5)))
            if v~=value then
                control.set(v)
                UI:setDirty(self,"ui",Geom:new{x=m,y=y,w=span,h=row})
            end
        end
        local b=unit(42)
        text("−",start-b/2,cy,22,b,.5)
        text("+",stop+b/2,cy,22,b,.5)
        hit(control.name.."-",start-b,y,b,row,function() adjust(value-control.step) end)
        hit(control.name.."+",stop,y,b,row,function() adjust(value+control.step) end)
        local bar=unit(6)
        local amount=floor((stop-start)*value/control.max)
        bb:paintRect(start,cy-floor(bar/2),stop-start,bar,gray(205))
        if amount>0 then bb:paintRect(start,cy-floor(bar/2),amount,bar,ink) end
        bb:paintRect(start+amount-unit(3),cy-unit(10),unit(6),unit(20),ink)
        hit(control.name,start,y,stop-start,row,function(x) adjust((x-start)*control.max/(stop-start)) end)
    end
    local items=self.panel and {
        {"home","Home","home"},{"library","Library","appbar.filebrowser"},{"search","Search","appbar.search"},
    } or {
        {"home","Home","home"},{"ShowToc","Chapters","appbar.navigation"},{"ShowBookmark","Bookmarks","bookmark"},
    }
    items[4]=self:favorite()
    items[5]={"night",Screen.night_mode and "Day mode" or "Night mode","appbar.contrast"}
    items[6]={"menu","KOReader","appbar.menu"}
    local width=floor((span-2*g)/3)
    for i,item in ipairs(items) do
        local x,y=m+((i-1)%3)*(width+g),top+floor((i-1)/3)*(tile+g)
        bb:paintBorder(x,y,width,tile,line,gray(128),unit(8))
        icon(item[3],x+width/2,y+unit(23),unit(25))
        text(item[2],x+width/2,y+unit(51),15,width-g,.5)
        hit(item[1],x,y,width,tile,function() self:activate(item[1]) end)
    end
    icon("chevron.up",w/2,self.bottom-foot/2,unit(24))
    text("Edit shortcut",m,self.bottom-foot/2,14,unit(133))
    hit("edit",0,self.bottom-foot,m+unit(133),foot,function() self:editShortcut() end)
    hit("collapse",m+unit(133),self.bottom-foot,w-m-unit(133),foot,function() self:onClose() end)
end
local function openQuick(owner,panel)
    if not owner.quick then
        owner.quick=Quick:new{owner=owner,panel=panel}
        UI:show(owner.quick)
    end
    return true
end
function Panel:onNagiPull(_,ev)
    if (self.mode=="home" or self.mode=="library") and fromTop(ev) then return openQuick(self.owner,self) end
end
function Panel:onNagiSwipe(_,ev)
    if self:onNagiPull(nil,ev) then return true end
    if self.mode=="home" and (ev.direction=="east" or ev.direction=="west") then
        self:turn(ev.direction=="west" and 1 or -1)
    elseif self.mode=="library" and (ev.direction=="east" or ev.direction=="west") then
        self.listPage=(self.listPage-1+(ev.direction=="west" and 1 or -1))%math.max(1,math.ceil(#self.files/7))+1
        self:refresh()
    elseif ev.direction=="east" then self:onBack() end
    return true
end
-- Use the already-enumerated stock folder when it is complete. Never sort
-- or modify FileChooser's table, which also contains parent and folder rows.
local function supported(name)
    if name:byte(1)==46 then return false end
    local ext=name:sub(-4):lower()
    return ext==".pdf" or ((ext=="epub" or ext=="mobi") and name:byte(-5)==46)
end
local function fromChooser(chooser,current)
    if not chooser or chooser.path~=root or chooser.show_flat_view or
       (chooser.show_filter and chooser.show_filter.status) or
       type(chooser.item_table)~="table" or #chooser.item_table==0 then return end
    local files={}
    local prefix=root.."/"
    for _,item in ipairs(chooser.item_table) do
        if item.is_file then
            local path=item.path
            if not path or path:sub(1,#prefix)~=prefix then return end
            local name=path:sub(#prefix+1)
            if name:find("/",1,true) then return end
            if path~=current and supported(name) then
                if not item.attr or not item.attr.modification then return end
                files[#files+1]={path=path,stamp=item.attr.modification,opened=item.opened}
            end
        end
    end
    return files
end
function Panel:cancelWeek()
    if self.weekTask then UI:unschedule(self.weekTask); self.weekTask=nil end
end
function Panel:loadWeek()
    if not self.weekPending or self.weekTask or self.suspended or self.closed then return end
    local function fetch()
        if self.weekTask~=fetch then return end
        self.weekTask=nil
        if self.closed or self.suspended or self.mode~="home" then return end
        self.week=Insights.week()
        self.weekPending=false
        if self.week.ready and not self.coverStep then
            local h=self.dimen.h
            UI:setDirty(self,"ui",Geom:new{x=0,y=floor(h*.766),w=self.dimen.w,h=math.ceil(h*.094)})
        end
    end
    self.weekTask=fetch
    UI:scheduleIn(.035,fetch)
end
-- Cache only the sorted order. Never deserialize Lua or trust paths from disk.
-- Verify names even on a timestamp hit: FAT can collapse two changes into one
-- timestamp. The time limit bounds stale ordering after in-place book edits.
local MAX_BOOKS, MAX_BYTES = 10000, 1024*1024
local function newer(a,b)
    if a.stamp==b.stamp then return a.path<b.path end
    return a.stamp>b.stamp
end
local function cacheLocation()
    local storage=require("datastorage")
    if not storage.getDataDir then return end
    local stamp=lfs.attributes(root,"modification")
    if type(stamp)~="number" then return end
    return storage:getDataDir().."/cache/nagi-order-v1.dat",stamp
end
local function cachedOrder(path,stamp)
    local f=io.open(path,"rb")
    if not f then return end
    local size=f:seek("end")
    if not size or size>MAX_BYTES or not f:seek("set") then f:close(); return end
    local raw=f:read(size)
    f:close()
    if not raw or #raw>MAX_BYTES or raw:sub(-1)~="\n" then return end
    local pos=1
    local function line()
        local stop=raw:find("\n",pos,true)
        if not stop then return end
        local value=raw:sub(pos,stop-1)
        pos=stop+1
        return value
    end
    if line()~=root or tonumber(line())~=stamp then return end
    local saved=tonumber(line())
    local now=os.time()
    if not saved or saved>now or now-saved>=3600 then return end
    -- Only construct paths from names seen in the actual directory.
    local names,files={},{}
    local count=0
    for name in lfs.dir(root) do
        if supported(name) then
            names[name]=true
            count=count+1
            if count>MAX_BOOKS then return end
        end
    end
    local prefix=root.."/"
    for name in line do
        if not names[name] then return end
        names[name]=nil
        files[#files+1]={path=prefix..name}
    end
    if count==#files then return files end
end
local function saveOrder(path,stamp,files)
    if #files==0 or #files>MAX_BOOKS or root:find("%c") or lfs.attributes(root,"modification")~=stamp then return end
    local rows={root,tostring(stamp),tostring(os.time())}
    local bytes=#root+64
    for _,item in ipairs(files) do
        local name=item.path:sub(#root+2)
        bytes=bytes+#name+1
        if bytes>MAX_BYTES or #name>255 or name:find("[/%c]") then return end
        rows[#rows+1]=name
    end
    local tmp=path..".tmp"
    if lfs.attributes(tmp,"mode") then os.remove(tmp) end
    local f=io.open(tmp,"wb")
    if not f then return end
    local ok=f:write(table.concat(rows,"\n"),"\n")
    local closed=f:close()
    if not ok or not closed or not os.rename(tmp,path) then os.remove(tmp) end
end
local function shelfOrder(chooser,current)
    local files=fromChooser(chooser,current)
    if files then table.sort(files,newer); return files end
    if lfs.attributes(root,"mode")~="directory" then return {} end
    local ok,path,stamp=pcall(cacheLocation)
    if ok and path then
        local hit,result=pcall(cachedOrder,path,stamp)
        if hit then files=result end
    end
    if not files then
        files={}
        for f in lfs.dir(root) do
            if supported(f) then
                local full=root.."/"..f
                local attr=lfs.attributes(full)
                if attr and attr.mode=="file" then
                    files[#files+1]={path=full,stamp=attr.modification}
                end
            end
        end
        table.sort(files,newer)
        if ok and path then pcall(saveOrder,path,stamp,files) end
    end
    if current then
        for i,item in ipairs(files) do
            if item.path==current then table.remove(files,i); break end
        end
    end
    return files
end
function Panel:prepare()
    self.week=Insights.week(true)
    self.weekPending=true
    self.charge=Insights.sample()
    self.battery_at=os.time()
    local current=resolve(G_reader_settings:readSetting("lastfile"))
    local files=shelfOrder(self.owner.ui.file_chooser,current)
    self.files=files
    self.pages=math.max(1,math.ceil(#files/4))
    if current then self.current=book(current) end
    self:setPage(1)
end
-- Reuse CoverBrowser's decoded thumbnail when available. KOReader owns
-- the DB, and each lookup returns a fresh buffer for the caller to scale.
local function thumbnail(path)
    local manager=package.loaded.bookinfomanager
    if type(manager)~="table" or not manager.getBookInfo then return end
    local doc=package.loaded.docsettings
    if type(doc)=="table" and doc.findCustomCoverFile and doc:findCustomCoverFile(path) then return end
    local info=manager:getBookInfo(path,true)
    if info and not info.ignore_cover then return info.cover_bb end
    if info and info.cover_bb then info.cover_bb:free() end
end
function Panel:loadCovers()
    self:cancelCovers()
    if self.closed or self.suspended or self.mode~="home" or self.power=="saver" then return end
    local policy=modes[self.power]
    local queue={}
    local function enqueue(b)
        if b and not b.image and not b.tried then queue[#queue+1]=b end
    end
    enqueue(self.current)
    for _,b in ipairs(self.shelf) do enqueue(b) end
    if #queue==0 then return end
    local function step()
        if self.coverStep~=step or self.closed or self.suspended or self.mode~="home" then return end
        local b=table.remove(queue,1)
        b.tried=true
        local ok,err=pcall(function()
            local found,raw=pcall(thumbnail,b.path)
            if not found or not raw then raw=self.owner.ui.bookinfo:getCoverImage(nil,b.path) end
            if raw then
                local w,h=raw:getWidth(),raw:getHeight()
                local sw,sh=self.dimen.w,self.dimen.h
                local thumb=floor((sw-2*floor(sw*.062)-3*floor(sw*.028))/4)
                local scale
                if b==self.current then scale=min(sw*.242/w,sh*.185/w,sh*.251/h)
                elseif sw>sh then scale=min(sh*.119/w,sh*.178/h)
                else scale=min(thumb/w,sh*.196/h) end
                b.image=Render:scaleBlitBuffer(raw,math.max(1,floor(w*scale)),math.max(1,floor(h*scale)),true)
            end
        end)
        if not ok then require("logger").warn("Nagi cover",err) end
        if #queue>0 then UI:scheduleIn(policy.gap,step)
        else self.coverStep=nil; self:refresh() end
    end
    self.coverStep=step
    UI:scheduleIn(policy.first,step)
end
function Panel:onCloseWidget()
    self.closed=true; self:onSuspend()
    self:clearCovers()
    if self.owner.panel==self then self.owner.panel=nil end
end
function Panel:paintTo(bb)
    local w,h=self.dimen.w,self.dimen.h

    local m=floor(w*.062)
    local function box(x,y,width,height,color)
        bb:paintRect(floor(x),floor(y),floor(width),floor(height),color or ink)
    end
    local function label(str,x,y,size,align,width,color,face)
        local t=Text:new{text=str,face=Font:getFace(face or "cfont",size),
            fgcolor=color or ink,max_width=floor(width or (w-2*m))}
        local d=t:getSize()
        t:paintTo(bb,floor(x-(align=="center" and d.w/2 or align=="right" and d.w or 0)),floor(y-d.h/2))
        t:free()
        return d.w
    end
    self.targets={}
    local function hit(x,y,width,height,id)
        table.insert(self.targets,{x,y,x+width,y+height,id})
    end
    box(0,0,w,h,paper)
    local serif="NotoSerif-Regular.ttf"
    if self.mode=="home" and (not self.battery_at or os.time()-self.battery_at>=(self.power=="saver" and 300 or 60)) then
        self.charge=Insights.sample()
        self.battery_at=os.time()
    end
        local function cover(b,x,y,cw,ch)
            local img=b.image
            if img then
                local dx,dy=img:getWidth(),img:getHeight()
                local left,top=floor(x+(cw-dx)/2),floor(y+(ch-dy)/2)
                box(left-1,top-1,dx+2,dy+2,gray(145))
                bb:blitFrom(img,left,top,0,0,dx,dy)
            else
                box(x,y,cw,ch,gray(234))
                box(x+cw*.07,y,2,ch,gray(182))
                box(x+cw*.19,y+ch*.23,cw*.25,3)
                if w>h and ch<h*.19 then
                    local initial=b.title:match("^%s*(.[\128-\191]*)") or ""
                    label(initial,x+cw*.535,y+ch*.54,29,"center",cw*.78,gray(70),serif)
                    return
                end
                local line,lines="",{}
                for word in b.title:gmatch("%S+") do
                    if #line+#word>10 and #line>0 then lines[#lines+1]=line; line="" end
                    line=line=="" and word or line.." "..word
                end
                lines[#lines+1]=line
                for j=1,min(4,#lines) do
                    label(lines[j],x+cw*.13,y+ch*(.22+.12*j),13,nil,cw*.81,ink,serif)
                end
            end
        end
    local left,right=m,w-m
    local span=right-left
    local ctx={box=box,label=label,hit=hit,gray=gray,ink=ink,paper=paper,serif=serif,
        w=w,h=h,cover=cover,cap=self.charge,clock=os.date("%H:%M")}
    local mode=self.mode
    local remain=remaining(self)
    local function button(id,str,x,y,width,height,solid)
        box(x,y,width,height,solid and ink or gray(234))
        label(str,x+width/2,y+height/2,17,"center",width-10,solid and paper or ink)
        hit(x,y,width,height,id)
    end
    local function header(title)
        label("‹  "..(titles[mode] and "Games" or "Home"),m,h*.054,17,nil,w*.26)
        hit(0,0,w*.31,h*.108,"back")
        label(title,w*.5,.054*h,22,"center",w*.43,ink,serif)
        label(self.round and duration(self:elapsed()) or ctx.clock,right,h*.054,17,"right",w*.22)
        box(m,.105*h,span,2)
    end
    if mode=="home" then
        if remain then ctx.focus=duration(remain) end
        Home(self,ctx)
    elseif mode=="power" then
        header("Power mode")
        local hints={balanced="Keep one previous shelf in memory.",
            saver="Text covers and clock updates on interaction.",
            fast="Load sooner and keep three previous shelves."}
        for i,key in ipairs({"balanced","saver","fast"}) do
            local y=h*(.17+(i-1)*.236)
            local active=self.power==key
            button("power_"..key,modes[key].name..(active and "   •" or ""),m,y,span,h*.105,active)
            label(hints[key],w/2,y+h*.149,15,"center",span,gray(75))
        end
        label("Timers and puzzles keep their timing.",w/2,h*.931,15,"center",span,gray(75))
    elseif mode=="insights" then
        header("Reading stats")
        Insights.paint(self,ctx,true)
        button("details","Reading history",m,h*.89,span,h*.076,true)
    elseif mode=="timer" then
        header("Read timer")
        local rt=self.owner.ui.readtimer
        label(remain and "R E M A I N I N G" or "R E A D I N G   T I M E",w/2,h*.21,14,"center")
        local sec=remain or self.minutes*60
        label(duration(sec),w/2,h*.322,55,"center",span,ink,serif)
        local total=remain and math.max(1,rt.last_interval_time or 0,sec) or sec
        for i=1,48 do
            local x=m+span*(i-1)/48
            local tall=(i-1)%4==0
            local height=h*(tall and .038 or .023)
            box(x,h*.45-height/2,span/80,height,i<=48*sec/total and ink or gray(201))
        end
        if remain then
            label("Ends at "..os.date("%H:%M",os.time()+sec),w/2,h*.55,21,"center",span,ink,serif)
            button("stop","Stop timer",m,h*.654,span,h*.086,false)
        else
            for i,n in ipairs({5,15,25,45}) do
                button("min"..n,n.." min",m+(i-1)*span/4,h*.53,span/4-5,h*.081,self.minutes==n)
            end
            button("less","−  1 min",m,h*.638,span*.49,h*.075)
            button("more","+  1 min",m+span*.51,h*.638,span*.49,h*.075)
            if rt then button("start","Start timer",m,h*.754,span,h*.088,true)
            else label("Enable Read timer in Plugin management.",w/2,h*.79,16,"center") end
        end
        if remain and self.current then button("resume","Continue reading",m,h*.768,span,h*.088,true) end
        label("The timer follows you into your book.",w/2,h*.922,15,"center",span,gray(80))
    elseif mode=="games" then
        header("Games")
        label("Play a little",m,h*.186,30,nil,span,ink,serif)
        local n=self.record.wins or 0
        label(n==0 and "Your place is saved when you leave." or (n.." puzzle"..(n==1 and "" or "s").." solved"),m,h*.25,16,nil,span,gray(70))
        for i,id in ipairs({"sudoku","lights","pairs"}) do
            local y=h*(.323+(i-1)*.187)
            box(m,y,span,2,gray(160))
            local a=w*.026
            for k=0,8 do
                local u,v=k%3,floor(k/3)
                local x1,y1=m+u*a,y+.068*h+v*a
                local symbol=({"101010101","010111010","110101011"})[i]:sub(k+1,k+1)
                box(x1,y1,a*.8,a*.8,symbol=="1" and ink or gray(200))
            end
            label(titles[id],m+w*.117,y+h*.069,22,nil,w*.53,ink,serif)
            label(info[id],m+w*.117,y+h*.12,15,nil,w*.61,gray(80))
            local game=self.record.games[id]
            label(game and not game.finished and "Resume" or "Play",right,y+h*.069,15,"right",w*.205)
            local best=self.record.best[id]
            if best then label(duration(best),right,y+h*.12,14,"right",w*.18,gray(90)) end
            hit(0,y,w,h*.187,id)
        end
        box(m,h*.884,span,2,gray(160))
        label("Nagi home",w/2,h*.944,17,"center")
        hit(0,h*.89,w,h*.11,"home")
    elseif mode=="library" then
        header("Library")
        local total=#self.files
        local pages=math.max(1,math.ceil(total/7))
        self.listPage=math.max(1,min(pages,self.listPage or 1))
        for i=1,7 do
            local index=(self.listPage-1)*7+i
            local file=self.files[index]
            if file then
                local y=(.136+(i-1)*.09)*h
                if not self.listRows or self.listRows.page~=self.listPage then self.listRows={page=self.listPage} end
                self.listRows[i]=self.listRows[i] or book(file.path,file.opened)
                local b=self.listRows[i]
                label(b.title,m,y+.043*h,18,nil,span-w*.14,ink,serif)
                label(b.progress and (floor(b.progress*100+.5).."%") or file.path:match("%.([^%.]+)$"):upper(),right,y+.043*h,13,"right",w*.14,gray(95))
                hit(0,y,w,.09*h,"open"..index)
                box(m,y+.089*h,span,1,gray(182))
            end
        end
        if total==0 then label("Use Files to browse other folders.",w/2,.46*h,17,"center") end
        label("‹",w*.2,h*.818,25,"center")
        label(self.listPage.." / "..pages,w*.5,h*.818,16,"center")
        label("›",w*.8,h*.818,25,"center")
        hit(0,.772*h,w*.37,.09*h,"prevlist")
        hit(w*.63,.772*h,w*.37,.09*h,"nextlist")
        for i,pair in ipairs({{"files","Files"},{"history","History"},{"collections","Collections"}}) do
            button(pair[1],pair[2],m+span*(i-1)/3,.885*h,span/3-4,.078*h)
        end
    elseif mode=="search" then
        header("Search")
        label("Find a book",m,h*.196,29,nil,span,ink,serif)
        button("localfind","Search on Kindle",m,.31*h,span,h*.09,true)
        if self.owner.ui["Z-library"] or self.owner.ui.zlibrary or self.owner.ui.Zlibrary then
            button("zlib","Z-library",m,.43*h,span,h*.09)
        else button("history","Reading history",m,.43*h,span,h*.09) end
        button("surprise","Pick a book for me",m,.55*h,span,h*.09)
        if self.suggestion then
            label(book(self.suggestion).title,w/2,h*.762,21,"center",span,ink,serif)
            button("suggested","Open book",m,h*.835,span,h*.08,true)
        end
    else
        header(titles[mode])
        local p=self.round
        if self.paused then
            label("Paused",w/2,h*.42,36,"center",span,ink,serif)
            button("pause","Resume",w*.22,h*.53,w*.56,h*.09,true)
        elseif mode=="sudoku" then
            label("Use 1–4 once per row, column and 2×2 box.",w/2,.168*h,15,"center")
            local d=floor(min(w*.195,h*.113))
            local x0,y0=floor(w/2)-2*d,floor(h*.217)
            for i=1,16 do
                local x,y=x0+((i-1)%4)*d,y0+floor((i-1)/4)*d
                if self.selected==i then box(x,y,d,d,ink)
                elseif p.fixed[i] then box(x,y,d,d,gray(224)) end
                if p.cells[i] then
                    label(tostring(p.cells[i]),x+d/2,y+d/2,26,"center",d,
                        self.selected==i and paper or ink,p.fixed[i] and "tfont" or "cfont")
                end
                if not p.fixed[i] and not p.finished then hit(x,y,d,d,i) end
            end
            for i=0,4 do
                local thick=i%2==0 and 5 or 2
                box(x0+i*d,y0,thick,4*d+5)
                box(x0,y0+i*d,4*d+5,thick)
            end
            label(p.finished and "Solved. Well done!" or self.message or "Tap a white square, then a number.",w/2,h*.71,16,"center")
            if not p.finished then
                for i=1,5 do button(16+i,i==5 and "Clear" or tostring(i),m+(i-1)*span/5,h*.753,span/5-5,h*.074) end
            end
        else
            Arcade.draw(p,ctx)
        end
        box(m,h*.861,span,2)
        for i,v in ipairs({{"home","Home"},{"pause",p.finished and "Games" or self.paused and "Resume" or "Pause"},{"new",self.confirm and "Confirm?" or "New"}}) do
            label(v[2],m+(i-.5)*span/3,h*.923,17,"center",span/3-5)
            hit(m+(i-1)*span/3,h*.875,span/3,h*.119,v[1])
        end
    end
end
function Panel:openBook(path)
    path=resolve(path)
    if not path then return false end
    local fm=self.owner.ui
    UI:close(self)
    UI:nextTick(function() fm:openFile(path) end)
    return true
end
function Panel:onNagiTap(_,ev)
    local id
    for _,t in ipairs(self.targets or {}) do
        if ev.pos.x>=t[1] and ev.pos.y>=t[2] and ev.pos.x<t[3] and ev.pos.y<t[4] then id=t[5]; break end
    end
    if not id then return true end
    local fm=self.owner.ui
    local rt=fm.readtimer
    local p=self.round
    if id~="new" then self.confirm=nil end
    if type(id)=="number" then
        if not p or p.finished or self.paused then return true end
        if id<=16 then self.selected=id; self.message="Choose a number or clear the square."
        elseif self.selected then
            p.cells[self.selected]=id~=21 and id-16 or nil
            self.selected=nil
            local correct=true
            self.message=nil
            for i=1,16 do
                if not p.cells[i] then correct=false; self.message=nil; break end
                if p.cells[i]~=p.answer[i] then correct=false; self.message="Check the rows, columns and boxes." end
            end
            if correct then self:finish() end
        end
    elseif id=="power" then self:go("power")
    elseif id:match("^power_") then self:setPower(id:sub(7)); self:go("home")
    elseif id=="home" then self:go("home")
    elseif id=="back" then return self:onBack()
    elseif id=="play" then self:go("games")
    elseif id=="books" then self:go("library")
    elseif id=="search" or id=="timer" then self:go(id)
    elseif titles[id] then
        local saved=self.record.games[id]
        self:begin(id,saved and saved.finished)
    elseif id=="new" then
        if self.confirm or p.finished then self:begin(self.mode,true) else self.confirm=true end
    elseif id=="pause" then
        if p.finished then self:go("games")
        elseif self.paused then self.paused=nil; self.began=os.time()
        else self:pauseRound(); self.paused=true end
    elseif id:sub(1,2)=="g:" then
        if not self.paused and Arcade.tap(p,id)=="won" then self:finish() end
    elseif id=="prevpage" or id=="nextpage" then self:turn(id=="prevpage" and -1 or 1)
    elseif id=="prevlist" or id=="nextlist" then
        self.listPage=(self.listPage-1+(id=="nextlist" and 1 or -1))%math.max(1,math.ceil(#self.files/7))+1
    elseif id=="surprise" then
        if #self.files>0 then self.suggestion=self.files[math.random(#self.files)].path end
    elseif id:match("^min%d+$") then self.minutes=tonumber(id:sub(4))
    elseif id=="less" or id=="more" then self.minutes=math.max(1,min(120,self.minutes+(id=="more" and 1 or -1)))
    elseif id=="start" and rt and not rt:scheduled() then
        rt:unschedule()
        if rt.settings and rt.settings.show_value_in_footer==nil then
            rt.settings.show_value_in_footer=true
            G_reader_settings:saveSetting("readtimer",rt.settings)
        end
        rt.last_interval_time=self.minutes*60
        rt:rescheduleIn(rt.last_interval_time)
        G_reader_settings:saveSetting("nagi_minutes",self.minutes)
    elseif id=="stop" and rt then
        rt:unschedule(); rt.last_interval_time=0
    elseif id=="tools" or id=="settings" then fm.menu:onShowMenu(id=="tools" and 3 or 2)
    elseif id=="stats" or id=="insights" then
        self.weekPending=false
        self.week=Insights.week()
        self.charge=Insights.sample()
        self:go("insights")
    elseif id=="details" then
        if fm.statistics and fm.statistics.onShowReaderProgress then fm.statistics:onShowReaderProgress()
        else fm.menu:onShowMenu(3) end
    elseif id=="files" then
        UI:close(self)
        if lfs.attributes(root,"mode")=="directory" then fm.file_chooser:changeToPath(root) end
        return true
    elseif id=="history" then fm.history:onShowHist()
    elseif id=="collections" then fm.collections:onShowCollList()
    elseif id=="zlib" then fm:handleEvent(Event:new("ZlibrarySearch"))
    elseif id=="localfind" then fm.filesearcher:onShowFileSearch()
    else
        local shelf=tonumber(id:match("^shelf(%d+)$"))
        local idx=tonumber(id:match("^open(%d+)$"))
        local path=(id=="resume" and self.current and self.current.path)
            or (shelf and self.shelf[shelf] and self.shelf[shelf].path)
            or (idx and self.files[idx] and self.files[idx].path)
            or (id=="suggested" and self.suggestion)
        if self:openBook(path) then return true end
    end
    self:refresh()
    return true
end
local Nagi=Widget:extend{name="nagi",is_doc_only=false}
local function bookTarget(on)
    local cfg=package.loaded["infra/sui_config"]
    if not cfg or not cfg.getBookCloseTarget or not cfg.setBookCloseTarget then return end
    local key="nagi_previous_target"
    if on then
        if not G_reader_settings:readSetting(key) then G_reader_settings:saveSetting(key,cfg.getBookCloseTarget()) end
        if cfg.getBookCloseTarget()=="homescreen" then cfg.setBookCloseTarget("library") end
    else
        cfg.setBookCloseTarget(G_reader_settings:readSetting(key,"homescreen"))
    end
end
function Nagi:onCloseWidget()
    if self.panel then UI:close(self.panel) end
end
function Nagi:onShowNagi()
    if not self.ui.view then self:open();return true end
end
local function enabled() return G_reader_settings:readSetting("nagi_start",false)==true end
function Nagi:open()
    if self.panel then return end
    local panel=Panel:new{owner=self,mode="home",files={},pages=1,page=1,
        minutes=G_reader_settings:readSetting("nagi_minutes",25),
        record=G_reader_settings:readSetting("nagi_arcade_v3",{games={},best={}})}
    local ok,err=pcall(panel.prepare,panel)
    if not ok then
        require("logger").warn("Nagi library",err)
        panel.shelf={}
    end
    self.panel=panel
    UI:show(panel)
    panel:loadCovers(); panel:loadWeek(); panel:arm()
end
-- Enable the native header for this view without changing the book's saved switch.
function Nagi:onReadSettings()
    local ui=self.ui
    if not ui.view or not ui.rolling or not Profile.enabled() then return end
    local opt=ui.document and ui.document.configurable
    if opt and opt.status_line==1 and ui.view.view_mode=="page" then
        ui:handleEvent(Event:new("SetStatusLine",0))
    end
end
function Nagi:onPageUpdate()
    local now=os.time()
    if not self.sampled or now-self.sampled>=self.sampleInterval then
        self.sampled=now
        Insights.sample()
    end
end
function Nagi:onSuspend() Insights.sample() end
function Nagi:onResume() Insights.sample() end
-- Only the initial FileManager instance beneath an automatic dashboard can
-- skip building its list. Restore the class before setupLayout returns, even
-- on errors. A real refresh or first paint consumes the deferral exactly once.
local function postponeBrowser(fm)
    local chooser=package.loaded["ui/widget/filechooser"]
    if type(chooser)~="table" or not chooser.refreshPath or not chooser.paintTo or
       not fm.setupLayout or fm.file_chooser or fm.selected_files or
       package.loaded["infra/sui_config"] or chooser.show_flat_view then return end
    local layout=fm.setupLayout
    local ownLayout=rawget(fm,"setupLayout")
    fm.setupLayout=function(manager,...)
        manager.setupLayout=ownLayout
        local refresh=chooser.refreshPath
        local ownRefresh=rawget(chooser,"refreshPath")
        local deferred=false
        chooser.refreshPath=function(view,...)
            if deferred or view.ui~=manager or view.name~="filemanager" or
               view.path~=root then return refresh(view,...) end
            deferred=true
            local function restore()
                view.refreshPath=nil
                view.paintTo=nil
            end
            view.refreshPath=function(browser,...)
                restore()
                return browser:refreshPath(...)
            end
            view.paintTo=function(browser,...)
                restore()
                browser:refreshPath()
                return browser:paintTo(...)
            end
        end
        local ok,result=pcall(layout,manager,...)
        chooser.refreshPath=ownRefresh
        if not ok then error(result) end
        return result
    end
end
-- Use KOReader's close path so the document saves progress and annotations.
local returnHome=false
function Nagi:readerHome()
    returnHome=true
    return self.ui:onHome()
end
function Nagi:readerShortcuts()
    local dialog
    local function button(label,event)
        return {text=label,callback=function()
            UI:close(dialog)
            if event then self.ui:handleEvent(Event:new(event)) end
        end}
    end
    dialog=require("ui/widget/buttondialog"):new{
        buttons={
            {button("Table of contents","ShowToc")},
            {button("Bookmarks","ShowBookmark"),button("Go to page","ShowGotoDialog")},
            {button("Back to reading")},
        },
    }
    UI:show(dialog)
    return true
end
function Nagi:onReaderReady()
    local ui=self.ui
    local view=ui.view
    if view and ui.registerTouchZones and not self.pullInstalled then
        self.pullInstalled=true
        local function pull(ev)
            if not fromTop(ev) then return end
            ui:handleEvent(Event:new("HandledAsSwipe"))
            return openQuick(self)
        end
        local zones={}
        for _,kind in ipairs({"swipe","pan"}) do
            zones[#zones+1]={id="nagi_pull_"..kind,ges=kind,
                screen_zone={ratio_x=0,ratio_y=0,ratio_w=1,ratio_h=kind=="pan" and 1 or .1},
                overrides={"readermenu_ext_"..kind,"readermenu_"..kind,"rolling_"..kind,"paging_"..kind},
                handler=pull}
        end
        ui:registerTouchZones(zones)
    end
    local footer=view and view.footer
    if not Profile.enabled() or not footer or not ui.registerTouchZones
        or not footer.settings.all_at_once or not footer.settings.dynamic_filler
        or not footer.footerTextGenerators or not footer.getTextWidth
        or footer.genFooterText~=footer.genAllFooterText or self.homeInstalled then return end
    self.homeInstalled=true
    local mirrored=require("ui/bidi").mirroredUILayout
    local home,menu,gap=" ‹ Home "," Menu "," "
    local homeWidth,menuWidth,gapWidth,face,bold,fullMenuWidth
    local function controls()
        if not homeWidth or face~=footer.footer_text_face or bold~=footer.settings.text_font_bold then
            face,bold=footer.footer_text_face,footer.settings.text_font_bold
            homeWidth=footer:getTextWidth(home)
            fullMenuWidth=footer:getTextWidth(menu)
            gapWidth=footer:getTextWidth(gap)
        end
        menuWidth=fullMenuWidth
        -- Keep progress legible on narrow screens and at large font sizes.
        if homeWidth+gapWidth+menuWidth>Screen:getWidth()*.32 then
            menuWidth=0
            return home
        end
        if mirrored() then return menu..gap..home end
        return home..gap..menu
    end
    local function install()
        local list=footer.footerTextGenerators
        if footer.settings.all_at_once and footer.settings.dynamic_filler and
           footer.genFooterText==footer.genAllFooterText and list[1]~=controls then
            table.insert(list,1,controls)
        end
    end
    install()
    local rebuild=footer.updateFooterTextGenerator
    if rebuild then
        footer.updateFooterTextGenerator=function(f,...)
            local result=rebuild(f,...)
            install()
            return result
        end
    end
    local function visible()
        return view.footer_visible and homeWidth and footer.genFooterText==footer.genAllFooterText
            and footer.footerTextGenerators[1]==controls
    end
    local container=footer.text_container
    local paint=container.paintTo
    container.paintTo=function(c,bb,x,y)
        paint(c,bb,x,y)
        if not visible() then return end
        local d=c.dimen
        local function outline(offset,width)
            local left=mirrored() and d.w-offset-width or offset
            bb:paintBorder(d.x+left,d.y+math.min(floor(d.h/10),footer.bottom_padding or 0),width,d.h,math.max(1,floor(d.h/21)),ink,floor(d.h/5))
        end
        outline(0,homeWidth)
        if menuWidth>0 then outline(homeWidth+gapWidth,menuWidth) end
    end
    footer:onUpdateFooter()
    ui:registerTouchZones({{
        id="nagi_reader_home",ges="tap",
        screen_zone={ratio_x=0,ratio_y=.80,ratio_w=1,ratio_h=.20},
        overrides={"tap_left_bottom_corner","tap_right_bottom_corner","readerfooter_tap","readerconfigmenu_ext_tap","readerconfigmenu_tap","tap_forward","tap_backward"},
        handler=function(ges)
            if not visible() then return end
            local d=container.dimen
            local area=footer.footer_content.dimen
            if not area or not d.x or not area:contains(ges.pos) then return end
            local offset=ges.pos.x-d.x
            if mirrored() then offset=d.w-offset end
            if offset>=-d.h and offset<=homeWidth then return self:readerHome() end
            if menuWidth>0 and offset>=homeWidth+gapWidth and offset<=homeWidth+gapWidth+menuWidth then
                return self:readerShortcuts()
            end
        end,
    }})
end
-- Upgrade the previous preset once. Keep the original backup intact and
-- leave custom sizes (including later changes back to 20) alone.
local function upgradeHeader(ui)
    local cfg=G_reader_settings
    if not Profile.enabled() or cfg:readSetting("nagi_header_30_applied") then return end
    if cfg:readSetting("cre_header_status_font_size")==20 then
        cfg:saveSetting("cre_header_status_font_size",header.status_font_size)
        -- A direct launch into a book may already have loaded the old size.
        local engine=ui.rolling and ui.document and ui.document._document
        if engine and engine.setIntProperty then
            engine:setIntProperty("crengine.page.header.font.size",header.status_font_size)
        end
    end
    cfg:saveSetting("nagi_header_30_applied",true)
end
function Nagi:init()
    upgradeHeader(self.ui)
    self.sampleInterval=modes[powerMode()].sample
    if self.ui.view then
        if self.ui.menu then self.ui.menu:registerToMainMenu(self) end
        return
    end
    self.ui.menu:registerToMainMenu(self)
    local once=returnHome
    returnHome=false
    if once and not enabled() then
        UI:nextTick(function() if not self.ui.tearing_down then self:open() end end)
    elseif enabled() then
        postponeBrowser(self.ui)
        local initial=G_reader_settings:readSetting("start_with","filemanager")
        if initial~="filemanager" then
            G_reader_settings:saveSetting("nagi_previous_start",initial)
            G_reader_settings:saveSetting("start_with","filemanager")
        end
        UI:nextTick(function()
            if not self.ui.tearing_down and self.ui.file_chooser then bookTarget(true); self:open() end
        end)
    end
end
function Nagi:addToMainMenu(items)
    items.nagi_pull_down={text="Nagi pull-down menu",sorting_hint="tools",checked_func=pullEnabled,
        callback=function() G_reader_settings:saveSetting("nagi_pull_down",not pullEnabled()) end}
    if self.ui.view then
        if enabled() and items.filemanager then
            items.filemanager.icon="home"
        end
        items.nagi_shortcuts={text="Reading shortcuts",sorting_hint="tools",callback=function()
            self.ui.menu:onTapCloseMenu()
            self:readerShortcuts()
        end}
        items.nagi_home={text="Nagi Home",sorting_hint="tools",callback=function()
            self.ui.menu:onTapCloseMenu()
            self:readerHome()
        end}
        return
    end
    local choices={}
    for _,key in ipairs({"balanced","saver","fast"}) do
        choices[#choices+1]={text=modes[key].name,checked_func=function() return powerMode()==key end,
            callback=function()
                if self.panel then self.panel:setPower(key)
                else G_reader_settings:saveSetting("nagi_power_mode",key) end
            end}
    end
    items.nagi_power={text="Nagi power mode",sorting_hint="tools",sub_item_table=choices}
    items.nagi_reading={text="Nagi reading bars",sorting_hint="tools",
        checked_func=Profile.enabled,callback=Profile.toggle}
    items.nagi_personal={text="Nagi greeting",sorting_hint="tools",callback=function()
        local dialog
        dialog=require("ui/widget/inputdialog"):new{
            title="Name in greeting",input=G_reader_settings:readSetting("nagi_name",""),
            buttons={{{text="Cancel",callback=function() UI:close(dialog) end},
                      {text="Save",is_enter_default=true,callback=function()
                        G_reader_settings:saveSetting("nagi_name",dialog:getInputText())
                        UI:close(dialog)
                        if self.panel then self.panel:refresh() end
                      end}}}}
        UI:show(dialog)
        dialog:onShowKeyboard()
    end}
    items.nagi={text="Nagi",sorting_hint="tools",callback=function() self:open() end}
    items.nagi_default={text="Open Nagi at startup",sorting_hint="tools",checked_func=enabled,
        callback=function()
            local turn_on=not enabled()
            bookTarget(turn_on)
            G_reader_settings:saveSetting("nagi_start",turn_on)
            if turn_on then
                G_reader_settings:saveSetting("nagi_previous_start",G_reader_settings:readSetting("start_with","filemanager"))
            end
            local previous=G_reader_settings:readSetting("nagi_previous_start","filemanager")
            if previous=="homescreen_simpleui" and not package.loaded["infra/sui_config"] then
                previous="filemanager"
            end
            G_reader_settings:saveSetting("start_with",turn_on and "filemanager" or previous)
        end}
end
return Nagi
