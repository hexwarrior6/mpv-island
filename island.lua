-- Floating island OSC, drawn in logical pixels
local ass=require 'mp.assdraw'
local utils=require 'mp.utils'
local fmt, min,max=string.format,math.min,math.max
local get,num,bool=mp.get_property,mp.get_property_number,mp.get_property_bool
local overlay=mp.create_osd_overlay('ass-events')
local hot,white,muted='2B6AFF','F1F6F8','D6DCE2'
local X,Y,W,H,S,mx,my,A,buttons,drag,active,menu,thumb,preview
local blockedUntil,awaySince,viewportW,viewportH=0,nil,nil,nil
local function clamp(x,a,b) return max(a,min(x,b)) end
local function time(t)
 t=math.floor(max(t,0))
 return (t>=3600 and fmt('%d:',math.floor(t/3600)) or '')..fmt('%02d:%02d',math.floor(t/60)%60,t%60)
end
local function inside(x,y,w,h) return mx>=x and mx<=x+w and my>=y and my<=y+h end
-- The popup and its hit areas share one transform. Only the popup moves.
local motion
local function transform(x,y)
 return x,y+motion.offset
end
local function phase(m)
 local f=clamp((mp.get_time()-m.start)/m.duration,0,1)
 if m.closing then return m.from*(1-f*f) end
 return 1-(1-m.from)*(1-f)^3
end
local function begin_motion()
 local p=phase(menu)
 if p>=1 then return end
 motion={offset=math.floor(5*(1-p)+.5),opacity=p}
end
local function button_origin(id)
 local fallback
 for _,b in ipairs(buttons or {}) do
  if b.id==id then return b.x+b.w/2,b.y+b.h/2 end
  if b.id=='more' then fallback=b end
 end
 return fallback and fallback.x+fallback.w/2 or X+W-36,Y+(H==64 and 39 or 49)
end
local function style(x,y,c,alpha,extra,an)
 if motion then
  x,y=transform(x,y)
  alpha=math.floor(255-(255-(alpha or 0))*motion.opacity+.5)
 end
 A:new_event(); A:pos(x,y)
 A:append(fmt('{\\an%d\\bord0\\shad0\\1c&H%s&\\alpha&H%02X&%s}',an or 7,c or white,alpha or 0,extra or ''))
end
local function box(x,y,w,h,r,c,a,blur)
 if w<=0 or h<=0 then return end
 style(x,y,c,a,blur and '\\blur'..blur)
 A:draw_start(); A:round_rect_cw(0,0,w,h,min(r,w/2,h/2)); A:draw_stop()
end
local function dot(x,y,r,c,a) box(x-r,y-r,r*2,r*2,r,c,a) end
local function label(x,y,str,sz,c,align,bold)
 -- Snap both the anchor and the font em to the output pixel grid.
 local scale=S or 1
 local function snap(v) return math.floor(v*scale+0.5)/scale end
 local zh=tostring(str):find('[\228-\233]')
 local font=zh and 'Microsoft YaHei UI' or (sz<=8 and 'Segoe UI' or 'Segoe UI Semibold')
 local weight=zh and (bold and 700 or 400) or (sz<=8 and 700 or 400)
 local size=snap(sz<=8 and 11 or (sz+1)*1.34)
 style(snap(x),snap(y),c,0,fmt('\\fn%s\\fs%.3f\\b%d\\blur0\\be0',font,size,weight),align or 5)
 A:append(mp.command_native({'escape-ass',tostring(str)}) or '')
end
local function poly(x,y,points,c)
 style(x,y,c); A:draw_start()
 for i=1,#points,2 do
  if i==1 then A:move_to(points[i],points[i+1]) else A:line_to(points[i],points[i+1]) end
 end
 A:draw_stop()
end
local function line(x,y,u,v,w,c)
 local dx,dy=u-x,v-y
 local r=w/2/math.sqrt(dx*dx+dy*dy)
 local a,b=dy*r,-dx*r
 poly(x,y,{a,b,dx+a,dy+b,dx-a,dy-b,-a,-b},c)
end
local music,cover=false,false
local finished,outside=false,false
local function icon(id,x,y,compact)
 local function L(a,b,c,d) line(x+a,y+b,x+c,y+d,1.65,white) end
 if id=='play' then
  if finished then
   local k=compact and .8 or 1
   local p={}
   local function point(i,r)
    local t=math.rad(-145+i*300/40)
    p[#p+1]=k*r*math.cos(t);p[#p+1]=k*r*math.sin(t)
   end
   for i=0,40 do point(i,9.5) end
   for i=40,0,-1 do point(i,7) end
   poly(x,y,p,'09101C')
   poly(x,y,{-10*k,-10*k,-10*k,-2*k,-2*k,-2*k},'09101C')
  elseif compact then
   if bool('pause') then poly(x,y,{-3.75,-6.25,6.25,0,-3.75,6.25},'09101C')
   else for _,i in ipairs({-4.5,1.5}) do box(x+i,y-5.5,3,11,0.8,'09101C') end end
  elseif bool('pause') then poly(x,y,{-5,-8,8,0,-5,8},'09101C')
  else for _,i in ipairs({-6,2}) do box(x+i,y-7,4,14,1,'09101C') end end
 elseif id=='prev' or id=='next' then
  local d=id=='next' and 1 or -1
  poly(x,y,{-6*d,-7,4*d,0,-6*d,7}); L(6*d,-7,6*d,7)
 elseif id=='rew' or id=='fwd' then
  local d=id=='rew' and 1 or -1
  local p={}
  for i=0,32 do local t=math.rad(202+i*310/32)
   p[#p+1]=9*math.cos(t)*d; p[#p+1]=9*math.sin(t)
  end
  for i=32,0,-1 do local t=math.rad(202+i*310/32)
   p[#p+1]=7.4*math.cos(t)*d; p[#p+1]=7.4*math.sin(t)
  end
  poly(x,y,p);L(-8*d,-8,-8*d,-2.6);L(-8*d,-3,-3*d,-3)
  label(x,y+0.5,'10',8,white,5,true)
 elseif id=='mute' then
  L(-8,-3,-4,-3); L(-4,-3,0,-6.5);L(0,-7,0,7)
  L(-8,-3,-8,3);L(-8,3,-4,3);L(-4,3,0,6.5)
  if bool('mute') or num('volume',0)==0 then L(4,-2,9,3);L(4,3,9,-2)
  else for i=1,2 do local n=i*2.7;local a=i*3
   L(a,-n,a+n*.42,0); L(a+n*.42,0,a,n)
  end end
 elseif id=='cc' then
  box(x-9,y-6.6,18,13.2,2.3,white);box(x-7.5,y-5.1,15,10.2,1,'202226')
  L(-5,-1,-1,-1);L(1,-1,5,-1);L(-5,2,-3,2);L(-1,2,5,2)
 elseif id=='more' then
  for i=-1,1 do dot(x+i*6,y,1.75,white) end
 elseif id=='list' then
  L(-7,-5,7,-5);L(-7,0,7,0);L(0,5,7,5);poly(x,y,{-7,2,-3,5,-7,8})
 elseif id=='full' then
  local a,b=7,2
  if bool('fullscreen') then a,b=b,a end
  for _,i in ipairs({-1,1}) do for _,j in ipairs({-1,1}) do
   L(a*i,(a+.1)*j,a*i,b*j);L((a+.7)*i,a*j,b*i,a*j)
  end end
 elseif id=='speed' then
  local s=num('speed',1);label(x,y,(s==1 and '1.0' or tostring(s))..'×',13,white,5,true)
 end
end
local function clear()
 if preview then mp.commandv('script-message-to','thumbfast','clear');preview=nil end
end
mp.register_script_message('thumbfast-info',function(s) thumb=utils.parse_json(s) end)
local function hit(id,x,y,w,h,action,item)
 if motion then
  x,y=transform(x,y)
 end
 local pad=id=='seek' and 7 or 0
 local v={id=id,x=x,y=y,w=w,h=h,action=action,pad=pad,item=item}
 buttons[#buttons+1]=v
 return inside(x-pad,y,w+pad*2,h)
end
local function hovered()
 for i=#buttons,1,-1 do local b=buttons[i]
  if inside(b.x-b.pad,b.y,b.w+2*b.pad,b.h) then return b end
 end
end
local function reset_menu()
 menu=nil
 for _,k in ipairs({'close','up','down','select'}) do mp.remove_key_binding('island-'..k) end
end
local function close(next_id)
 if not menu then return end
 menu.pending=next_id
 if menu.closing then return end
 local p=phase(menu)
 menu.closing=true
 menu.start,menu.from,menu.duration=mp.get_time(),p,max(.05,.105*p)
end
local control,choose
local function open(id)
 if menu then
  if menu.id~=id then close(id)
  elseif menu.closing then
   local p=phase(menu)
   menu.closing,menu.pending=false,nil
   menu.start,menu.from,menu.duration=mp.get_time(),p,max(.06,.145*(1-p))
  else close() end
  return
 end
 local items,selected={},1
 local function add(s,v,on)
  items[#items+1]={text=s,value=v,on=on}; if on then selected=#items end
 end
 if id=='more' then
  add('字幕','cc');add('播放速度','speed');add('播放列表','list')
  add('上一项','prev');add('下一项','next')
  if W<340 then add('后退 10 秒','rew');add('前进 10 秒','fwd') end
  if W<228 then add('静音切换','mute') end
 elseif id=='speed' then
  for _,v in ipairs({0.5,0.75,1,1.25,1.5,2}) do add(v==1 and '正常速度' or v..'×',v,num('speed')==v) end
 elseif id=='cc' then
  add('关闭字幕','no',not bool('sub-visibility') or get('sid')=='no')
  for _,t in ipairs(mp.get_property_native('track-list',{})) do
   if t.type=='sub' then add(t.title or t.lang or ('字幕 '..t.id),t.id,t.selected and bool('sub-visibility')) end
  end
 else
  for i,t in ipairs(mp.get_property_native('playlist',{})) do
   local name=t.title or (not t.filename:find('://',1,true) and utils.split_path and select(2,utils.split_path(t.filename))) or '视频'
   add(name=='视频' and ('视频 '..i) or name,i-1,t.current)
  end
 end
 if #items==0 then add('当前视频',0,true) end
 menu={id=id,items=items,tiny=W<340,mini=W<228,offset=max(0,selected-3)}
 menu.ax,menu.ay=button_origin(id)
 menu.start,menu.from,menu.duration=mp.get_time(),0,.145
 local function step(delta)
  if not menu or menu.closing or #menu.items==0 then return end
  menu.focus=((menu.focus or selected)-1+delta)%#menu.items+1
 end
 mp.add_forced_key_binding('UP','island-up',function() step(-1) end,{repeatable=true})
 mp.add_forced_key_binding('DOWN','island-down',function() step(1) end,{repeatable=true})
 mp.add_forced_key_binding('ENTER','island-select',function()
  if menu and menu.items[menu.focus or selected] then choose(menu.items[menu.focus or selected]) end
 end)
 mp.add_forced_key_binding('ESC','island-close',function() close() end)
end
choose=function(item)
 if not menu or menu.closing then return end
 local id=menu.id; close()
 if id=='more' then control(item.value)
 elseif id=='speed' then mp.set_property_number('speed',item.value)
 elseif id=='cc' then mp.set_property('sid',tostring(item.value)); mp.set_property_bool('sub-visibility',item.value~='no')
 elseif num('playlist-count',0)>0 then mp.commandv('playlist-play-index',item.value) end
end
local function panel(x,y,w,h)
 box(x,y+4,w,h,9,'000000',144,7)
 box(x,y,w,h,9,'454240',8)
 box(x+1,y+1,w-2,h-2,8,'212020',0)
 hit('panel',x,y,w,h)
end
local function fitted(s,width)
 s=s:gsub('[%c]',' ')
 local len=0
 for j,ch in s:gmatch('()([%z\1-\127\194-\244][\128-\191]*)') do
  len=len+(#ch>1 and 15 or ch:find('[MW]') and 12 or 8)
  if len>width-12 then return s:sub(1,j-1)..'…' end
 end
 return s
end
local function menu_row(item,x,y,w,h)
 local over=hit('option',x,y,w,h-1,function() choose(item) end,item)
 if not menu.closing and ((menu.focus and menu.items[menu.focus]==item) or (not menu.focus and over)) then
  box(x,y,w,h-1,4,white,drag and drag.item==item and 209 or 231)
 end
end
local function popup()
 local id,total=menu.id,#menu.items
 local short=id=='more' and Y>=78 and Y<total*29+24 and W>=228
 if short then
  local cols=total>5 and 4 or 3
  local width=min(W,cols*83+12)
  local cell=(width-12)/cols
  local left=clamp(menu.ax-width/2,X,X+W-width)
  local top=Y-76
  panel(left,top,width,68)
  for i,item in ipairs(menu.items) do
   local row=i<=3 and 0 or 1
   local n=row==0 and 3 or total-3
   local px=left+6+(i-1-row*3+(cols-n)/2)*cell
   local py=top+5+row*29
   menu_row(item,px,py,cell-1,29)
   local title=({speed='倍速',list='列表',prev='上一项',next='下一项',rew='退 10s',fwd='进 10s'})[item.value] or item.text
   label(px+cell/2,py+14,title,13,white)
  end
  return
 end
 local room=Y>=99 and Y or Y+H
 local head=(id=='list' or id=='cc') and room>=128 and 31 or 0
 local rows=min(9,total,max(1,math.floor((room-22-head)/29)))
 local w=min(W,({speed=128,more=152,cc=224,list=296})[id])
 local h=12+head+rows*29
 local x=math.floor(clamp(menu.ax-w/2,X,X+W-w)+.5)
 local y=max(0,room-h-8)
 if menu.focus then menu.offset=clamp(menu.offset,menu.focus-rows,menu.focus-1) end
 menu.offset=clamp(menu.offset,0,max(0,total-rows))
 panel(x,y,w,h)
 if head>0 then
  label(x+15,y+18,id=='cc' and '字幕' or '播放列表',12,muted,4,true)
  if total>rows and w>=170 then label(x+w-13,y+18,(menu.offset+1)..'–'..(menu.offset+rows)..' / '..total,11,muted,6) end
  box(x+10,y+33,w-20,1,0.5,white,225)
 end
 for i=1,rows do
  local index=menu.offset+i
  local item=menu.items[index]
  local top=y+head+6+(i-1)*29
  local cy=top+14
  local margin=id=='more' and 16 or 35
  menu_row(item,x+5,top,w-10,29)
  if item.on then
   line(x+13,cy,x+17,cy+4,1.75,hot)
   line(x+16.5,cy+4,x+24,cy-4,1.75,hot)
  end
  if id=='more' and index==4 and i>1 then box(x+12,top-1,w-24,1,.5,white,223) end
  if id=='more' and index<=3 then
   line(x+w-21,cy-4,x+w-17,cy,1.4,muted)
   line(x+w-17,cy,x+w-21,cy+4,1.4,muted)
  end
  label(x+margin,cy,fitted(item.text,w-margin-(id=='more' and 26 or 10)),13,item.on and 'FFFFFF' or 'E7E6E5',4)
 end
 if rows>0 and total>rows then
  local travel=rows*29-4
  local length=max(12,travel*rows/total)
  box(x+w-5,y+head+8+(travel-length)*menu.offset/(total-rows),2,length,1,white,159)
 end
end
local function cursor()
 if (finished or music) and outside then mx,my=-1,-1;return end
 local x,y=mp.get_mouse_pos();mx=x/S;my=y/S
end
local function area(x,y,w,h)
 mp.set_mouse_area(math.floor(x*S),math.floor(y*S),math.ceil((x+w)*S),math.ceil((y+h)*S),'island-bar')
end
local function hide()
 if active then mp.disable_key_bindings('island-bar');overlay:remove();overlay.data='';active=false;clear() end
end
local grow,prevtime=0,mp.get_time()
-- Fixed logical sizes. Only a change of monitor DPI scales the controls.
local widths={960,800,640,544,448,340,288,228,168,144}
local function fit(sw)
 for _,width in ipairs(widths) do
  if sw>=width+(width<228 and 0 or width==228 and 8 or 32) then return width end
 end
end
local function dismiss()
 drag=nil
 if menu then reset_menu() end
 awaySince=nil
 hide()
end

local function leave()
 outside=true
 if finished or music then drag=nil;return end
 dismiss()
end
local function resizing()
 if finished or music then drag=nil;return end
 blockedUntil=mp.get_time()+0.22
 dismiss()
end
-- At EOF keep the last video seekable. "yes" still advances through a playlist.

local function replay()
 if not finished then return end
 mp.commandv('seek',0,'absolute+exact')
 mp.set_property_bool('pause',false)
end
local function finish_state(_,eof)
 local done=eof and bool('pause') and bool('vo-configured') and not bool('seeking')
 if not done then
  if finished then
   finished=false
   mp.remove_key_binding('island-replay')
   dismiss()
  end
  return
 end
 if finished then return end
 finished=true
 dismiss()
 mp.add_forced_key_binding('SPACE','island-replay',replay)
 mp.set_property_bool('fullscreen',false)
 mp.set_property_bool('window-maximized',false)
 mp.add_timeout(0.2,function()
  if not finished or bool('fullscreen') or bool('window-maximized') then return end
  local w,h=num('dwidth',0),num('dheight',0)
  if w>0 and h>0 then
   mp.set_property_number('current-window-scale',min(960/w,540/h))
  end
 end)
end
local function check_end()
 finish_state(nil,bool('eof-reached'))
end
local loaded,artKey,artText=false
local function tracks()
 if not loaded then return end
 local v=mp.get_property_native('current-tracks/video')
 local audio=mp.get_property_native('current-tracks/audio')
 cover=v and v.albumart or false
 music=audio~=nil and (not v or cover)
 if music and not v and get('force-window')=='no' then
  mp.set_property('file-local-options/force-window','yes')
 end
 artKey=nil
end
mp.register_event('file-loaded',function()
 loaded=true
 tracks()
 if music or mp.get_property_native('current-tracks/video') then
  if get('keep-open')=='no' then mp.set_property('file-local-options/keep-open','yes') end
 end
end)
mp.observe_property('vid','native',tracks)
mp.observe_property('aid','native',tracks)
mp.register_event('end-file',function()
 loaded,music,cover=false,false,false
 finish_state(nil,false)
end)
-- Cache the static artwork separately from the moving progress indicator.
local function artwork(sw,sh)
 local title=get('metadata/by-key/title') or get('media-title') or get('filename','')
 local artist=get('metadata/by-key/artist','')
 local key=table.concat({sw,sh,S,title,artist},'\0')
 if key==artKey then A.text=artText;return end
 local x=math.floor(sw/2)
 local fs=Y<175 and 15 or 20
 local subtitle=artist~='' and Y>=92
 local textHeight=fs+10+(subtitle and 25 or 0)
 local r=math.floor(min(105,sw*.26,(Y-textHeight-48)/2))
 local ty=math.floor((Y-textHeight+fs)/2)
 box(0,0,sw,sh,0,'1B1715',0)
 if r>=26 then
  local y=math.floor((Y-textHeight-18)/2)
  dot(x,y+3,r+2,'0C0A09')
  dot(x,y,r,'494442')
  dot(x,y,r-1,'272322')
  for i=1,7 do dot(x,y,r*(.98-i*.075),i%2==1 and '302C2A' or '242120') end
  dot(x,y,r*.36,hot)
  dot(x,y,max(2,r*.055),'1B1715')
  ty=y+r+20+fs/2
 end
 if Y>=38 then label(x,ty,fitted(title,(sw-32)*13/fs),fs,white,5,true) end
 if subtitle then label(x,ty+fs+7,fitted(artist,sw-36),13,muted) end
 artKey,artText=key,A.text
end
for _,property in ipairs({'eof-reached','pause','seeking'}) do
 mp.observe_property(property,'bool',check_end)
end
local function draw()
 local w,h=mp.get_osd_size()
 if w~=viewportW or h~=viewportH then resizing();return end
 if mp.get_time()<blockedUntil or bool('idle-active') then hide();return end
 if w<10 or h<10 then hide();return end
 S=clamp(num('display-hidpi-scale',1),1,1.5)
 local sw,sh=math.floor(w/S+.5),math.floor(h/S+.5)
 local width=fit(sw)
 if not width or sh<82 then
  if menu then reset_menu() end
  drag=nil;hide();return
 end
 if width~=W or (active and (overlay.res_x~=sw or overlay.res_y~=sh)) then drag=nil end
 W=width; X=math.floor((sw-W)/2)
 local narrow=W<615
 -- Two fixed sizes in logical pixels, independent of the video aspect ratio.
 local compact=sw<576 or sh<320
 H=compact and 64 or 82
 Y=max(0,sh-H-(compact and 12 or 24))
 if menu and menu.id=='more' and (not narrow or menu.tiny~=(W<340) or menu.mini~=(W<228)) then reset_menu() end
 if menu and menu.closing and phase(menu)<=0 then
  local next_id=menu.pending
  reset_menu()
  if next_id then open(next_id) end
 end
 cursor()
 -- Only the bottom strip can wake the controls. Keep a little extra
 -- room above the seek bar while it is already visible.
 local zone=active and 12 or 0
 local near=inside(0,Y-zone,sw,sh-Y+zone)
 if music or finished or drag or menu or near then
  awaySince=nil
 else
  if not active then return end
  awaySince=awaySince or mp.get_time()
  if mp.get_time()-awaySince>=0.18 then hide();return end
 end
 A=ass.ass_new(); buttons={}
 if music and not cover then artwork(sw,sh) end
 local mid=X+W/2
 local dur=num('duration',0);local now=finished and dur or num('time-pos',0)
 local sx,sy,sl=X+28,Y+(compact and 12 or 16),W-56
 local pos=dur>0 and clamp(now/dur,0,1) or 0
 if drag and drag.id=='seek' then pos=clamp((mx-sx)/sl,0,1);now=pos*dur end
 -- The rail endpoints are knob centers, including when fully scrubbed.
 local corner=compact and 16 or 20
 box(X,Y+5,W,H,corner,'090E14',180,10)
 box(X,Y,W,H,corner,'202226',22)
 local seekPad=compact and 9 or 11
 local over=hit('seek',sx,sy-seekPad,sl,2*seekPad) or (drag and drag.id=='seek')
 local tick=mp.get_time()
 grow=grow+clamp((over and 1 or 0)-grow,-min(.4,(tick-prevtime)*10),min(.4,(tick-prevtime)*10))
 prevtime=tick
 local knob=sx+sl*pos
 local rail=math.max(2,math.floor(4*S+.5))/S
 local cap=rail/2
 box(sx-cap,sy-cap,sl+rail,rail,cap,white,194)
 box(sx-cap,sy-cap,knob-sx+rail,rail,cap,hot)
 dot(knob,sy,5+grow,hot)
 local cy=Y+(compact and 39 or 49)
 local function button(id,x,y)
  local play=id=='play'
  local radius=compact and 16 or 21
  local half=compact and 17 or 19
  local r=play and (compact and 18 or 21) or id=='speed' and 22 or 18
  local hover=hit(id,x-r,y-half,2*r,2*half)
  if play then dot(x,y,radius,hover and '5289FF' or hot)
  elseif hover or (menu and menu.id==id) then box(x-r,y-half+1,2*r,2*half-2,half-1,white,231) end
  icon(id,x,y,compact)
 end
 -- Keep one button row. Collapse secondary actions before shrinking targets.
 local small=W<805
 local inset=W<228 and 23 or narrow and 28 or (small and 22 or 34)
 local right=X+W-inset
 local left=X+inset
 if narrow then
  button('play',mid,cy)
  if W>=340 then
   button('rew',mid-51,cy);button('fwd',mid+51,cy)
  end
  button('more',W<228 and left or right-44,cy);button('full',right,cy)
 else
  for i,k in ipairs({'prev','rew','play','fwd','next'}) do button(k,mid+({-95,-51,0,51,95})[i],cy) end
  local gap=small and 40 or 46
  for i,k in ipairs({'full','list','speed','cc'}) do button(k,right-gap*(i-1),cy) end
 end
 if W>=228 then button('mute',left,cy) end
 local tx=left+22
 local vl=W>=800 and 67 or 0
 if vl>0 then
  local vol=bool('mute') and 0 or clamp(num('volume',0)/100,0,1)
  hit('vol',tx,cy-12,vl,24)
  box(tx,cy-1.5,vl,3,1.5,white,195);box(tx,cy-1.5,vl*vol,3,1.5,'DFE6ED')
  dot(tx+vol*vl,cy,5,'DFE6ED');tx=tx+vl+15
 end
 local stamp=time(now);local long=dur>=3600
 local avail=mid-(narrow and (W<340 and 32 or 80) or 117)-tx
 -- Never squeeze text. Drop the total, then the elapsed time.
 local fs=13
 local fullWidth=long and (dur>=36000 and 158 or 139) or 94
 if W>=228 and avail>=(long and (dur>=36000 and 70 or 62) or 44) then
  label(tx,cy,stamp,fs,'FFFFFF',4)
  if avail>=fullWidth then
   label(tx+fs*(#stamp>5 and (#stamp==7 and 4.45 or 5.1) or 3.25),cy,'/  '..time(dur),fs,muted,4)
  end
 end
 if over and dur>0 and not menu then
  local sec=clamp((mx-sx)/sl,0,1)*dur
  local px=clamp(mx,50,sw-50)
  local tw=long and 94 or 68
  box(px-tw/2,Y-36,tw,28,10,'212429',8);label(px,Y-22,time(sec),13,white)
  if not music and thumb and not thumb.disabled and (thumb.width or 0)>0 and Y*S>thumb.height+50*S then
   local ax=math.floor(clamp(px*S-thumb.width/2,0,w-thumb.width))
   local ay=math.floor((Y-42)*S-thumb.height)
   local key=ax..':'..ay..':'..math.floor(sec*10)
   if preview~=key then mp.commandv('script-message-to','thumbfast','thumb',sec,ax,ay);preview=key end
  end
 else clear() end
 if menu then
  if Y<99 and (menu.id~='more' or Y<78 or W<228) then A=ass.ass_new();buttons={} end
  begin_motion()
  popup()
  motion=nil
  area(0,0,sw,sh) else area(X,Y,W,H) end
 if not active then mp.enable_key_bindings('island-bar');active=true end
 local rx,ry=sw,sh
 if overlay.res_x~=rx or overlay.res_y~=ry or overlay.data~=A.text or not overlay.id then
  overlay.res_x=rx;overlay.res_y=ry;overlay.data=A.text;overlay:update()
 end
end
control=function(id)
 if id=='play' and finished then replay();return end
 if id=='speed' or id=='cc' or id=='list' or id=='more' then open(id);return end
 if menu then close() end
 if id=='mute' then mp.commandv('cycle','mute')
 elseif id=='play' then mp.commandv('cycle','pause')
 elseif id=='full' then resizing();mp.commandv('cycle','fullscreen')
 elseif id=='rew' or id=='fwd' then mp.commandv('seek',id=='rew' and -10 or 10,'relative+exact')
 elseif id=='next' or id=='prev' then
  local p=num('playlist-pos',0)+(id=='next' and 1 or -1)
  if p<0 or p>=num('playlist-count',0) then mp.osd_message(p<0 and '已是第一集' or '已是最后一集')
  else mp.commandv('playlist-'..id,'weak') end
 end
end
local function adjust(finish)
 if not drag then return end
 local ratio=clamp((mx-drag.x)/drag.w,0,1)
 if drag.id=='vol' then mp.set_property_bool('mute',false);mp.set_property_number('volume',math.floor(ratio*100+.5))
 elseif drag.id=='seek' and finish and num('duration',0)>0 then mp.commandv('seek',ratio*100,'absolute-percent+exact') end
end
local function down()
 if not active then return end
 cursor();drag=hovered()
 if not drag then close() else adjust(false) end
end
local function up()
 if not active then drag=nil;return end
 cursor()
 local b=hovered()
 if drag then
  adjust(true)
  if b and b.id==drag.id and (b.id~='option' or (b.item==drag.item and b.item~=nil)) then
   if b.action then b.action() elseif b.id~='panel' then control(b.id) end
  end
 end
 drag=nil;draw()
end
local function wheel(dir)
 if menu then menu.focus=nil;menu.offset=menu.offset-dir
 else mp.commandv('add','volume',dir*2) end
 draw()
end
mp.set_key_bindings({{'mbtn_left',up,down},{'mbtn_left_dbl',function() end},
 {'wheel_up',function() wheel(1) end},{'wheel_down',function() wheel(-1) end}},'island-bar','force')
local function moved()
 outside=false
 if menu then menu.focus=nil end
 if mp.get_time()<blockedUntil then return end
 if drag then cursor();adjust(false) end
 if not active then
  local _,y=mp.get_mouse_pos()
  if viewportH and y>=viewportH-160 then draw() end
 end
end
mp.set_key_bindings({{'mouse_move',moved},{'mouse_leave',leave}},'island-move','force')
mp.enable_key_bindings('island-move','allow-vo-dragging+allow-hide-cursor')
local function dimensions(_,d)
 if not d or not d.w or not d.h then leave();return end
 if d.w==viewportW and d.h==viewportH then return end
 viewportW,viewportH=d.w,d.h
 resizing()
 mp.set_mouse_area(0,0,d.w,d.h,'island-move')
end
mp.observe_property('osd-dimensions','native',dimensions)
mp.observe_property('display-hidpi-scale','number',resizing)
mp.observe_property('fullscreen','bool',resizing)
mp.observe_property('window-maximized','bool',resizing)
mp.register_event('file-loaded',dismiss)
mp.register_event('end-file',dismiss)
local refresh
refresh=mp.add_periodic_timer(1/30,function()
 if active or finished or music then draw() end
 refresh.timeout=menu and (menu.closing or phase(menu)<1) and 1/60 or 1/30
end)
