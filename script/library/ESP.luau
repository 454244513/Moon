local ESP={LiveArrowAnchor=true,ConfigurableRenderPriority=true,ChamsShader=true
}local Renderer={}Renderer.__index=Renderer local Entry={}Entry.__index=Entry
local ITEMS={Box=true,Name=true,Distance=true,Health=true,Weapon=true,Skeleton=
true,Chams=true,Arrow=true,Tracer=true}local DEFAULT_ITEMS={'Box','Name',
'Distance','Health','Weapon','Skeleton','Arrow'}local EDGES={{1,2},{3,4},{5,6},{
7,8},{1,3},{2,4},{5,7},{6,8},{1,5},{2,6},{3,7},{4,8}}local CORNERS={{-1,-1,-1},{
1,-1,-1},{-1,1,-1},{1,1,-1},{-1,-1,1},{1,-1,1},{-1,1,1},{1,1,1}}local
IDENTITY_FRAME=CFrame.new()local HEAD_FRAME=CFrame.Angles(math.pi/2,0,0)local
NUMBERS={MaxDistance={1,100000},NameSize={8,24},TextSize={8,24},Font={0,3},
Thickness={1,5},Transparency={0,1},ChamsTransparency={0,1},
ChamsOutlineTransparency={0,1},ChamsGlowSize={1,5},ArrowSize={5,20},ArrowRadius=
{1,100},ArrowTransparency={0,1},SkeletonTransparency={0,1},StateRate={1,60},
HealthSmoothing={0,40},MinHealth={1,100},FillTransparency={0,1},BoxTransparency=
{0,1},NameTransparency={0,1},DistanceTransparency={0,1},HealthTransparency={0,1}
,TracerTransparency={0,1},WeaponTransparency={0,1},ShaderIntensity={0,2},
ShaderSpeed={0,5}}local STYLES={Cormers=true,Full=true,['3D']=true,Rounded=true,
Glow=true}local STARTS={Mouse=true,Center=true,Top=true,Bottom=true,TopLeft=true
,Left=true,BottomLeft=true,TopRight=true,Right=true,BottomRight=true}local
LABELS={'Name','Weapon','Distance','Health'}local SIDES={Top=true,Bottom=true,
Left=true,Right=true}local DEFAULT_LAYOUT={Name={Side='Top',Order=1},Weapon={
Side='Bottom',Order=1},Distance={Side='Bottom',Order=2},Health={Side='Left',
Order=1}}local function copyLayout(layout)if type(layout)~='table'then return
nil end local result={}for _,name in ipairs(LABELS)do local value=layout[name]if
type(value)~='table'or not SIDES[value.Side]or type(value.Order)~='number'or
value.Order~=math.floor(value.Order)or value.Order<1 or value.Order>4 then
return nil end result[name]={Side=value.Side,Order=value.Order}end return result
end local function layoutOrder(layout)local result=table.clone(LABELS)table.
sort(result,function(a,b)local x,y=layout[a],layout[b]return x.Order<y.Order or(
x.Order==y.Order and a<b)end)return result end function ESP.LayoutLabels(box,
sizes,layout,result,order)local top,bottom,left,right=box.Top-2,box.Bottom+2,box
.Left-2,box.Right+2 for _,name in ipairs(order or layoutOrder(layout))do local
size,placement=sizes[name],layout[name]local rect=result[name]if not rect then
rect={}result[name]=rect end rect.Visible=size~=nil and size.X>0 and size.Y>0 if
not rect.Visible then continue end local width,height=size.X,size.Y local x,y if
placement.Side=='Top'then x,y=(box.Left+box.Right-width)/2,top-height top=y-2
elseif placement.Side=='Bottom'then x,y=(box.Left+box.Right-width)/2,bottom
bottom+=height+2 elseif placement.Side=='Left'then x,y=left-width,(box.Top+box.
Bottom-height)/2 left=x-2 else x,y=right,(box.Top+box.Bottom-height)/2 right+=
width+2 end rect.X,rect.Y,rect.Width,rect.Height=x,y,width,height end return
result end function ESP.DefaultLayout()return copyLayout(DEFAULT_LAYOUT)end
local function finite(value)return type(value)=='number'and value==value and
math.abs(value)<math.huge end local function vectorFinite(value)return value~=
nil and finite(value.X)and finite(value.Y)and finite(value.Z)end local function 
fullscreenSize(guiService,fallback)if guiService then local ok,rect=pcall(
function()return guiService:GetInsetArea(Enum.ScreenInsets.None)end)if ok and(
typeof(rect)=='Rect'or type(rect)=='table')and rect.Min and rect.Max then local
width,height=rect.Max.X-rect.Min.X,rect.Max.Y-rect.Min.Y if finite(width)and
finite(height)and width>=2 and height>=2 then return width,height end end end
return fallback.X,fallback.Y end local function projectionFocal(camera,width,
height)local fov=camera.FieldOfView if not finite(fov)or fov<=0 or fov>=180 then
return nil end local mode=camera.FieldOfViewMode local modeName=if typeof(mode)
=='EnumItem'then mode.Name else tostring(mode)local axis=height if modeName==
'Diagonal'then axis=math.sqrt(width*width+height*height)elseif modeName==
'MaxAxis'then axis=math.max(width,height)elseif modeName=='Horizontal'then axis=
width end local focal=axis/(2*math.tan(math.rad(fov)*0.5))return if finite(focal
)and focal>0 then focal else nil end local function colorValid(value)return
typeof(value)=='Color3'and finite(value.R)and finite(value.G)and finite(value.B)
and value.R>=0 and value.R<=1 and value.G>=0 and value.G<=1 and value.B>=0 and
value.B<=1 end local function names(value,allowed)if type(value)~='table'or#
value>64 then return nil end local array,set={},{}local count=0 for key,name in
pairs(value)do count+=1 if type(key)~='number'or key%1~=0 or key<1 or key>#value
or type(name)~='string'or name==''or#name>64 or(allowed and not allowed[name])
then return nil end end if count~=#value then return nil end for _,name in
ipairs(value)do if not set[name]then set[name]=true table.insert(array,name)end
end return array,set end local function copyOptions(previous,patch)if type(patch
)~='table'then return nil,'Options must be a table'end local result=table.clone(
previous)result.Colors=table.clone(previous.Colors)for key,value in pairs(patch)
do if type(key)~='string'then return nil,'Option names must be strings'end if
NUMBERS[key]then local limits=NUMBERS[key]if not finite(value)or value<limits[1]
or value>limits[2]or(key=='Font'and value%1~=0)then return nil,
'Invalid numeric option: '..key end result[key]=value elseif key==
'RenderPriority'then if not finite(value)or value%1~=0 or value<0 or value>10000
then return nil,'Invalid RenderPriority'end result[key]=value elseif key==
'Targets'or key=='Items'or key=='TracerTargets'then local array,set=names(value,
if key=='Items'then ITEMS else nil)if not array then return nil,
'Invalid selection: '..key end result[key],result[key..'Set']=array,set elseif
key=='Colors'then if type(value)~='table'then return nil,
'Colors must be a table'end for category,color in pairs(value)do if type(
category)~='string'or#category>64 or not colorValid(color)then return nil,
'Invalid category color'end result.Colors[category]=color end elseif key==
'ChamsStyle'then if value~='Standard'and value~='Shader'then return nil,
'Invalid ChamsStyle'end result[key]=value elseif key=='ShaderEffect'then if
value~='Solid'and value~='Pulse'and value~='Scanline'then return nil,
'Invalid ShaderEffect'end result[key]=value elseif key=='OnShaderStatus'then if
type(value)~='function'then return nil,'Invalid OnShaderStatus'end result[key]=
value elseif key=='TracerFrom'then if not STARTS[value]then return nil,
'Invalid TracerFrom'end result[key]=value elseif key=='BoxStyle'then if not
STYLES[value]then return nil,'Invalid BoxStyle'end result[key]=value elseif key
=='HealthMode'then if value~='Bar'and value~='Text'then return nil,
'Invalid HealthMode'end result[key]=value elseif key=='NameSource'then if value
~='Display Name'and value~='Model Name'then return nil,'Invalid NameSource'end
result[key]=value elseif key=='BoxFilled'or key=='LimitDistance'or key==
'TeamCheck'or key=='HealthCheck'or key=='ChamsGlow'then if type(value)~=
'boolean'then return nil,'Invalid boolean option: '..key end result[key]=value
elseif key=='Layout'then local layout=copyLayout(value)if not layout then return
nil,'Invalid label layout'end result.Layout,result.LayoutOrder=layout,
layoutOrder(layout)elseif key:match('Color$')then if previous[key]==nil or not
colorValid(value)then return nil,'Invalid component color: '..key end result[key
]=value else return nil,'Unknown option: '..tostring(key)end end return result
end local function defaultOptions()local result={ChamsStyle='Standard',
ShaderEffect='Pulse',ShaderIntensity=0.65,ShaderSpeed=1,RenderPriority=Enum.
RenderPriority.Camera.Value+1,MaxDistance=2000,NameSize=13,TextSize=13,Font=0,
Thickness=1,Transparency=0,ChamsColor=Color3.fromRGB(0,0,0),ChamsTransparency=
0.7,ChamsOutlineColor=Color3.new(1,1,1),ChamsOutlineTransparency=0,ChamsGlow=
false,ChamsGlowSize=1,SkeletonColor=Color3.new(1,1,1),SkeletonTransparency=0,
ArrowColor=Color3.new(1,1,1),ArrowTransparency=0,ArrowSize=10,ArrowRadius=55,
StateRate=10,HealthSmoothing=12,TracerFrom='Bottom',BoxStyle='Full',BoxFilled=
false,NameSource='Display Name',HealthMode='Bar',LimitDistance=true,TeamCheck=
false,HealthCheck=false,MinHealth=1,FillColor=Color3.new(1,1,1),FillTransparency
=0.8,BoxColor=Color3.new(1,1,1),BoxTransparency=0,NameColor=Color3.new(1,1,1),
NameTransparency=0,DistanceColor=Color3.new(1,1,1),DistanceTransparency=0,
HealthColor=Color3.fromRGB(100,225,125),HealthTransparency=0,TracerColor=Color3.
new(1,1,1),TracerTransparency=0,WeaponColor=Color3.new(1,1,1),WeaponTransparency
=0,Layout=copyLayout(DEFAULT_LAYOUT),LayoutOrder=layoutOrder(DEFAULT_LAYOUT),
Colors={Enemy=Color3.fromRGB(239,110,130),Team=Color3.fromRGB(100,185,245),
Neutral=Color3.fromRGB(240,210,120),Default=Color3.fromRGB(137,211,235)}}result.
Targets,result.TargetsSet=names({'Enemy','Neutral'})result.Items,result.ItemsSet
=names(DEFAULT_ITEMS,ITEMS)result.TracerTargets,result.TracerTargetsSet=names({}
)return result end local function readable(value)if value==nil then return''end
local text=tostring(value):gsub('[%c]',' ')if#text>16384 or utf8.len(text)==nil
then return''end local boundary=utf8.offset(text,65)return if boundary then text
:sub(1,boundary-1)else text end local function validModel(model)return typeof(
model)=='Instance'and(model:IsA('Model')or model:IsA('BasePart'))end local 
function validPlayer(player)return typeof(player)=='Instance'and player:IsA(
'Player')end function ESP.GetPosition(player)if not validPlayer(player)then
return nil end local model=player.Character if not model then return nil end
local root=model:FindFirstChild('HumanoidRootPart')or model.PrimaryPart return
if root and root:IsA('BasePart')then root.CFrame else nil,model end function ESP
.TeamCheck(player)if not validPlayer(player)then return nil end local
localPlayer=game:GetService('Players').LocalPlayer if not localPlayer or player.
Neutral or localPlayer.Neutral or not player.Team or not localPlayer.Team then
return nil end return player.Team==localPlayer.Team end function ESP.GetHealth(
player)if not validPlayer(player)or not player.Character then return nil end
local humanoid=player.Character:FindFirstChildOfClass('Humanoid')if humanoid
then return humanoid.Health,humanoid.MaxHealth end return nil end function ESP.
GetWeapon(player)if not validPlayer(player)or not player.Character then return
nil end local tool=player.Character:FindFirstChildOfClass('Tool')return if tool
then tool.Name else nil end local nativeHealth,nativeWeapon,nativeTeam=ESP.
GetHealth,ESP.GetWeapon,ESP.TeamCheck function ESP.PaintBox(options,box,corners,
painter,context)local left,top,right,bottom=box.Left,box.Top,box.Right,box.
Bottom local width,height=right-left,bottom-top if width<=0 or height<=0 then
return end local color,opacity=options.BoxColor,1-options.BoxTransparency local
thickness,style=options.Thickness,options.BoxStyle local black=Color3.new(0,0,0)
if options.BoxFilled then local fillOpacity=1-options.FillTransparency if style
=='Rounded'then local radius=math.min(8,width/4,height/4)painter.Square(context,
'Box:fill',left,top+radius,width,height-radius*2,options.FillColor,true,
fillOpacity,1,1)for row=0,math.ceil(radius)-1 do local band=math.min(1,radius-
row)local dy=radius-row-band*0.5 local inset=radius-math.sqrt(math.max(0,radius*
radius-dy*dy))painter.Square(context,'Box:fill:top'..row,left+inset,top+row,
width-inset*2,band,options.FillColor,true,fillOpacity,1,1)painter.Square(context
,'Box:fill:bottom'..row,left+inset,bottom-row-band,width-inset*2,band,options.
FillColor,true,fillOpacity,1,1)end else painter.Square(context,'Box:fill',left,
top,width,height,options.FillColor,true,fillOpacity,1,1)end end if style=='Full'
or style=='Glow'then if style=='Glow'then for layer=4,1,-1 do painter.Square(
context,'Box:glow'..layer,left,top,width,height,color,false,opacity*(5-layer)*
0.035,thickness+layer*2,1)end end painter.Square(context,'Box:outline',left,top,
width,height,black,false,opacity,thickness+2,2)painter.Square(context,'Box:main'
,left,top,width,height,color,false,opacity,thickness,3)return end for pass=1,2
do local outline=pass==1 local tint,weight,layer=if outline then black else
color,thickness+(if outline then 2 else 0),pass+1 local prefix=if outline then
'Box:outline:'else'Box:'if style=='3D'then if corners then for index,edge in
ipairs(EDGES)do painter.Edge(context,prefix..'edge'..index,corners[edge[1] ],
corners[edge[2] ],tint,weight,opacity,layer)end end elseif style=='Cormers'then
local horizontal,vertical=math.min(width*0.25,height*0.25),math.min(height*0.25,
width*0.5)for index=0,3 do local x,y=if index%2==0 then left else right,if index
<2 then top else bottom local dx,dy=if index%2==0 then horizontal else-
horizontal,if index<2 then vertical else-vertical painter.Line(context,prefix..
'cornerX'..index,x,y,x+dx,y,tint,weight,opacity,layer)painter.Line(context,
prefix..'cornerY'..index,x,y,x,y+dy,tint,weight,opacity,layer)end elseif style==
'Rounded'then local radius=math.min(8,width/4,height/4)painter.Line(context,
prefix..'top',left+radius,top,right-radius,top,tint,weight,opacity,layer)painter
.Line(context,prefix..'bottom',left+radius,bottom,right-radius,bottom,tint,
weight,opacity,layer)painter.Line(context,prefix..'left',left,top+radius,left,
bottom-radius,tint,weight,opacity,layer)painter.Line(context,prefix..'right',
right,top+radius,right,bottom-radius,tint,weight,opacity,layer)for corner=0,3 do
local cx=if corner==0 or corner==3 then right-radius else left+radius local cy=
if corner<2 then bottom-radius else top+radius for segment=0,5 do local a=(
corner*6+segment)*math.pi/12 local b=a+math.pi/12 painter.Line(context,prefix..
'arc'..(corner*6+segment),cx+math.cos(a)*radius,cy+math.sin(a)*radius,cx+math.
cos(b)*radius,cy+math.sin(b)*radius,tint,weight,opacity,layer)end end end end
end function Entry:_disconnectState()for _,connection in ipairs(self.
_stateConnections or{})do connection:Disconnect()self._owner._stats.Connections
-=1 end self._stateConnections={}end function Entry:_watchState()self:
_disconnectState()local watched={}local function watch(object,property,rebuild)
if not object then return end local keys=watched[object]if not keys then keys={}
watched[object]=keys end if keys[property]then return end keys[property]=true
local connection=object:GetPropertyChangedSignal(property):Connect(function()
self._stateDirty=true if rebuild then self._watchDirty=true end end)table.
insert(self._stateConnections,connection)self._owner._stats.Connections+=1 end
local function character(model)if not model then return end local function 
changed(descendant)if descendant:IsA('Humanoid')or descendant:IsA('Tool')then
self._stateDirty,self._watchDirty=true,true end end if model~=self.Model then
for _,signal in ipairs({model.DescendantAdded,model.DescendantRemoving})do table
.insert(self._stateConnections,signal:Connect(changed))self._owner._stats.
Connections+=1 end end local humanoid=if model==self.Model and not self.Player
then self._humanoid else model:FindFirstChildOfClass('Humanoid')watch(humanoid,
'Health')watch(humanoid,'MaxHealth')watch(model:FindFirstChildOfClass('Tool'),
'Name')end watch(self.Model,'Name')if self.Player then watch(self.Player,
'Character',true)watch(self.Player,'DisplayName')watch(self.Player,'Team')watch(
self.Player,'Neutral')local localPlayer=game:GetService('Players').LocalPlayer
watch(localPlayer,'Team')watch(localPlayer,'Neutral')character(self.Player.
Character)else character(self.Model)end self._watchDirty=false end local 
function removeDrawing(object)local remove=object.Remove or object.Destroy if
type(remove)=='function'then remove(object)end end local shaderStatus={State=
'Unknown',Reason=''}local ShaderSurface={}ShaderSurface.__index=ShaderSurface
local SHADER_PART_LIMIT=32 local SHADER_TILE_LIMIT=128 local SHADER_TILE_SIZE=
512 local SHADER_PREVIEW_RESIZE_DELAY=0.15 local SHADER_VERTEX=
'\r\nstruct Output { float4 position : SV_POSITION; float2 uv : TEXCOORD0; };\r\nOutput main(uint id : SV_VertexID) {\r\n\tOutput o;\r\n\to.uv = float2((id << 1) & 2, id & 2);\r\n\to.position = float4(o.uv * float2(2, -2) + float2(-1, 1), 0, 1);\r\n\treturn o;\r\n}\r\n'
local shaderBodyFields={}for index=0,SHADER_TILE_LIMIT-1 do shaderBodyFields[
index+1]='row_major float4x4 body'..index..' : packoffset(c'..(index*4)..');'end
local SHADER_PIXEL=
'\r\nTexture2D sceneTexture : register(t0);\r\nSamplerState sceneSampler : register(s0);\r\ncbuffer Params : register(b0) { float time; float2 resolution; float2 mouse; };\r\ncbuffer User : register(b1) {\r\n\t'
..table.concat(shaderBodyFields,'\n')..
'\r\n\tfloat4 packed[512] : packoffset(c0);\r\n\tfloat4 projection : packoffset(c512);\r\n\tfloat4 drawRect : packoffset(c513);\r\n\tfloat3 tint : packoffset(c514); float opacity : packoffset(c514.w);\r\n\tfloat3 rimTint : packoffset(c515); float rimOpacity : packoffset(c515.w);\r\n\tint bodyCount : packoffset(c516); int effect : packoffset(c516.y); float intensity : packoffset(c516.z); float speed : packoffset(c516.w);\r\n\tfloat nearPlane : packoffset(c517);\r\n\tfloat4 maskRect : packoffset(c518);\r\n};\r\nfloat4x4 bodyAt(int index) {\r\n\treturn float4x4(packed[index * 4], packed[index * 4 + 1], packed[index * 4 + 2], packed[index * 4 + 3]);\r\n}\r\nfloat4 main(float4 screen : SV_POSITION, float2 uv : TEXCOORD0) : SV_TARGET {\r\n\tfloat2 pixel = drawRect.xy + uv * drawRect.zw;\r\n\t// Transparent writes blend with stale target pixels on this host.\r\n\tfloat3 scene = sceneTexture.Sample(sceneSampler, uv).rgb;\r\n\tif (pixel.x < maskRect.x || pixel.y < maskRect.y || pixel.x > maskRect.z || pixel.y > maskRect.w) return float4(scene, 1);\r\n\tfloat3 ray = normalize(float3((pixel.x - projection.x) / projection.z,\r\n\t\t(projection.y - pixel.y) / projection.w, -1));\r\n\tfloat closest = 1e20;\r\n\tfloat3 normal = float3(0, 0, 1);\r\n\tbool visible = false;\r\n\t[loop] for (int i = 0; i < bodyCount; ++i) {\r\n\t\tfloat4x4 body = bodyAt(i);\r\n\t\tfloat4 center = body[0];\r\n\t\tfloat4 ax = body[1], ay = body[2], az = body[3];\r\n\t\tfloat3 halfSize = max(float3(ax.w, ay.w, az.w), 0.001);\r\n\t\tfloat3 origin = -float3(dot(center.xyz, ax.xyz), dot(center.xyz, ay.xyz), dot(center.xyz, az.xyz));\r\n\t\tfloat3 direction = float3(dot(ray, ax.xyz), dot(ray, ay.xyz), dot(ray, az.xyz));\r\n\t\tfloat enter, leave;\r\n\t\tfloat3 localNormal;\r\n\t\tif (((int)center.w & 1) != 0) {\r\n\t\t\tfloat3 o = origin / halfSize, d = direction / halfSize;\r\n\t\t\tfloat a = dot(d, d), b = dot(o, d), c = dot(o, o) - 1;\r\n\t\t\tfloat discriminant = b * b - a * c;\r\n\t\t\tif (discriminant < 0) continue;\r\n\t\t\tfloat root = sqrt(discriminant);\r\n\t\t\tenter = (-b - root) / a; leave = (-b + root) / a;\r\n\t\t\tlocalNormal = (origin + direction * max(enter, 0)) / (halfSize * halfSize);\r\n\t\t} else {\r\n\t\t\tfloat3 safeDirection = float3(direction.x < 0 ? -1 : 1,\r\n\t\t\t\tdirection.y < 0 ? -1 : 1, direction.z < 0 ? -1 : 1) * max(abs(direction), 0.000001);\r\n\t\t\tfloat3 a = (-halfSize - origin) / safeDirection, b = (halfSize - origin) / safeDirection;\r\n\t\t\tfloat3 low = min(a, b), high = max(a, b);\r\n\t\t\tenter = max(max(low.x, low.y), low.z); leave = min(min(high.x, high.y), high.z);\r\n\t\t\tlocalNormal = (low.x >= low.y && low.x >= low.z) ? float3(-sign(direction.x), 0, 0)\r\n\t\t\t\t: ((low.y >= low.z) ? float3(0, -sign(direction.y), 0) : float3(0, 0, -sign(direction.z)));\r\n\t\t}\r\n\t\tfloat hit = max(enter, nearPlane / max(-ray.z, 0.000001));\r\n\t\tif (leave < hit || hit >= closest) continue;\r\n\t\tclosest = hit;\r\n\t\tvisible = center.w >= 2;\r\n\t\tnormal = normalize(ax.xyz * localNormal.x + ay.xyz * localNormal.y + az.xyz * localNormal.z);\r\n\t}\r\n\tif (closest >= 1e19) return float4(scene, 1);\r\n\tfloat rim = pow(1 - saturate(abs(dot(normal, ray))), 2);\r\n\tfloat animation = 1;\r\n\tif (effect == 1) animation = 0.65 + 0.35 * sin(time * speed * 2.5);\r\n\tif (effect == 2) animation = 0.65 + 0.35 * sin(pixel.y * 0.12 - time * speed * 6);\r\n\tfloat glow = intensity * (rim * 0.8 + animation * 0.35);\r\n\tfloat3 color = visible ? tint : rimTint;\r\n\tfloat alpha = visible ? opacity : rimOpacity;\r\n\treturn float4(lerp(scene, saturate(color * (1 + glow)), alpha), 1);\r\n}\r\n'
local function shaderFailed(issue)shaderStatus.State=if shaderStatus.State==
'Supported'then'Failed'else'Unsupported'shaderStatus.Reason=tostring(issue)end
function ESP.GetShaderStatus()return table.clone(shaderStatus)end function ESP.
CreateShaderSurface(size)if size~=nil and(typeof(size)~='Vector2'or not finite(
size.X)or not finite(size.Y)or size.X<=0 or size.Y<=0 or size.X>8192 or size.Y>
8192)then return nil,'Invalid Shader size'end if shaderStatus.State==
'Unsupported'or shaderStatus.State=='Failed'then return nil,shaderStatus.Reason
end local object local ok,issue=pcall(function()object=Drawing.new('Shader')
object.Visible=false object.Position,object.Size=Vector2.new(0,0),size or
Vector2.new(512,512)if type(object.Create)~='function'or type(object.Set)~=
'function'or type(object.Remove or object.Destroy)~='function'then error(
'Shader methods are unavailable',0)end object.Vertex,object.Pixel=SHADER_VERTEX,
SHADER_PIXEL object:Create()object:Set('body0',table.create(16,0))object:Set(
'bodyCount',0)end)if not ok then if object then pcall(removeDrawing,object)end
shaderFailed(issue)return nil,shaderStatus.Reason end shaderStatus.State,
shaderStatus.Reason='Supported',''return setmetatable({Object=object,_canvasSize
=object.Size,_values={},_bodies={},Deleted=false},ShaderSurface)end function
ShaderSurface:_set(name,value)if type(value)=='table'then local previous=self.
_values[name]local same=previous~=nil and#previous==#value if same then for i,
field in ipairs(value)do if previous[i]~=field then same=false break end end end
if not same then self.Object:Set(name,value)self._values[name]=table.clone(value
)end return end if self._values[name]~=value then self.Object:Set(name,value)
self._values[name]=value end end function ShaderSurface:Hide()if self.Deleted
then return end local ok,issue=pcall(function()self.Object.Visible=false end)if
not ok then shaderFailed(issue)self:Destroy()end end function ShaderSurface:
Destroy()if self.Deleted then return end self.Deleted=true pcall(function()self.
Object.Visible=false end)local ok,issue=pcall(removeDrawing,self.Object)if not
ok then shaderFailed(issue)end table.clear(self._values)table.clear(self._bodies
)end function ShaderSurface:_resize(size)if self._canvasSize==size then return
true end local ok,issue=pcall(function()self.Object.Visible=false self.Object.
Size=size self.Object:Create()self._canvasSize=size table.clear(self._values)
table.clear(self._bodies)end)if not ok then shaderFailed(issue)self:Destroy()
return false end return true end function ShaderSurface:Draw(bodies,count,
projection,position,size,options,nearPlane)if self.Deleted or shaderStatus.State
~='Supported'then self:Hide()return false end local ok,issue=pcall(function()if
not finite(count)or count%1~=0 or count<0 or count>SHADER_TILE_LIMIT or not
finite(size.X)or not finite(size.Y)or size.X<=0 or size.Y<=0 or not finite(
position.X)or not finite(position.Y)then error('Invalid Shader frame',0)end if
type(projection)~='table'or#projection~=4 then error('Invalid Shader projection'
,0)end for _,field in ipairs(projection)do if not finite(field)then error(
'Invalid Shader projection',0)end end if projection[3]<=0 or projection[4]<=0
then error('Invalid Shader focal length',0)end if count==0 then self.Object.
Visible=false return end local canvas=self._canvasSize if size~=canvas then if
size.X>8192 or size.Y>8192 then error('Shader surface is too large',0)end canvas
=size if not self:_resize(canvas)then error('Shader resize failed',0)end end if
self.Object.Position~=position then self.Object.Position=position end for body=0
,count-1 do local buffer=self._bodies[body+1]local changed=buffer==nil if not
buffer then buffer={}self._bodies[body+1]=buffer end for field=1,16 do local
value=bodies[body*16+field]if not finite(value)then error('Invalid Shader body',
0)end if buffer[field]~=value then changed=true buffer[field]=value end end if
changed then self.Object:Set('body'..body,buffer)end end self:_set('bodyCount',
count)self:_set('projection',projection)self:_set('drawRect',{position.X,
position.Y,canvas.X,canvas.Y})self:_set('maskRect',{position.X,position.Y,
position.X+size.X,position.Y+size.Y})self:_set('tint',options.ChamsColor)self:
_set('opacity',(1-options.ChamsTransparency)*(1-options.Transparency))self:_set(
'rimTint',options.ChamsOutlineColor)self:_set('rimOpacity',(1-options.
ChamsOutlineTransparency)*(1-options.Transparency))self:_set('intensity',options
.ShaderIntensity)self:_set('speed',options.ShaderSpeed)self:_set('effect',if
options.ShaderEffect=='Pulse'then 1 elseif options.ShaderEffect=='Scanline'then
2 else 0)self:_set('nearPlane',nearPlane or 0.1)if not self.Object.Visible then
self.Object.Visible=true end end)if not ok then shaderFailed(issue)self:Destroy(
)return false end return true end function Renderer:_shaderNotice()if self.
_shaderNotified then return end self._shaderNotified=true local callback=self.
_options.OnShaderStatus if callback then pcall(callback,ESP.GetShaderStatus())
end end function Renderer:_requestShader()if self._options.ChamsStyle=='Shader'
and self._options.ItemsSet.Chams and(shaderStatus.State=='Unsupported'or
shaderStatus.State=='Failed')then self:_shaderNotice()end end function Renderer:
_acquireShader(size)local pool=self._shaderPool for index,surface in ipairs(pool
)do if surface._canvasSize==size then table.remove(pool,index)self._stats.
PooledShaders-=1 return surface end end if self._shaderCompileFrame==self._frame
then return nil end self._shaderCompileFrame=self._frame return ESP.
CreateShaderSurface(size)end function Renderer:_recycleShader(surface)surface:
Hide()if not surface.Deleted and shaderStatus.State=='Supported'and#self.
_shaderPool<64 and not self.Deleted then table.insert(self._shaderPool,surface)
self._stats.PooledShaders+=1 else surface:Destroy()end end function Renderer:
_clearShaderPool()for _,surface in ipairs(self._shaderPool)do surface:Destroy()
end table.clear(self._shaderPool)self._stats.PooledShaders=0 end function
Renderer:_beginShaderTiles()if not self._shaderTiles then self._shaderTiles={}
end for _,tile in pairs(self._shaderTiles)do tile.Count=0 end end function
Renderer:_prepareShaderTiles()if self._options.ChamsStyle~='Shader'or not self.
_options.ItemsSet.Chams or shaderStatus.State=='Unsupported'or shaderStatus.
State=='Failed'then return end if self._shaderGridWidth~=self._width or self.
_shaderGridHeight~=self._height then if self._viewport and self._shaderGridWidth
then local now=os.clock()if self._shaderResizeWidth~=self._width or self.
_shaderResizeHeight~=self._height then self._shaderResizeWidth,self.
_shaderResizeHeight=self._width,self._height self._shaderResizeAt=now+
SHADER_PREVIEW_RESIZE_DELAY end if now<self._shaderResizeAt then return end end
self:_clearShaderTiles()self._shaderGridWidth,self._shaderGridHeight=self._width
,self._height self._shaderGridReady=false end self._shaderResizeWidth,self.
_shaderResizeHeight,self._shaderResizeAt=nil,nil,nil if self._shaderGridReady
then return end local origin=self._viewportOrigin or Vector2.new()local columns=
math.ceil(self._width/SHADER_TILE_SIZE)local rows=math.ceil(self._height/
SHADER_TILE_SIZE)local ready=true for y=0,rows-1 do for x=0,columns-1 do local
key=x..':'..y local tile=self._shaderTiles[key]if not tile then tile={Data={},
Count=0,Size=Vector2.new(math.min(SHADER_TILE_SIZE,self._width-x*
SHADER_TILE_SIZE),math.min(SHADER_TILE_SIZE,self._height-y*SHADER_TILE_SIZE))}
self._shaderTiles[key]=tile end tile.Position=origin+Vector2.new(x*
SHADER_TILE_SIZE,y*SHADER_TILE_SIZE)if not tile.Surface then tile.Surface=self:
_acquireShader(tile.Size)if tile.Surface then self._stats.ShaderObjects+=1 else
ready=false end end end end self._shaderGridReady=ready end function Renderer:
_queueShader(data,count,left,top,right,bottom)local tiles,required=self.
_shaderTiles,{}if not self._shaderGridReady or self._shaderGridWidth~=self.
_width or self._shaderGridHeight~=self._height then self._stats.ShaderPending+=1
return false end local origin=self._viewportOrigin or Vector2.new()for y=math.
floor(top/SHADER_TILE_SIZE),math.floor((bottom-1)/SHADER_TILE_SIZE)do for x=math
.floor(left/SHADER_TILE_SIZE),math.floor((right-1)/SHADER_TILE_SIZE)do local key
=x..':'..y local tile=tiles[key]if not tile or not tile.Surface then self._stats
.ShaderPending+=1 return false end if tile.Count+count>SHADER_TILE_LIMIT then
return false end tile.Position=origin+Vector2.new(x*SHADER_TILE_SIZE,y*
SHADER_TILE_SIZE)table.insert(required,tile)end end for _,tile in ipairs(
required)do for index=1,count*16 do tile.Data[tile.Count*16+index]=data[index]
end tile.Count+=count end return true end function Renderer:_finishShaderTiles()
local origin=self._viewportOrigin or Vector2.new()for _,tile in pairs(self.
_shaderTiles or{})do if tile.Count>0 and shaderStatus.State=='Supported'then
tile.Surface:Draw(tile.Data,tile.Count,{self._cx+origin.X,self._cy+origin.Y,self
._fx,self._fy},tile.Position,tile.Size,self._options,self._near)else if tile.
Surface then tile.Surface:Hide()end end end end function Renderer:
_clearShaderTiles()for _,tile in pairs(self._shaderTiles or{})do if tile.Surface
then self:_recycleShader(tile.Surface)self._stats.ShaderObjects-=1 end end self.
_shaderTiles={}self._shaderGridWidth,self._shaderGridHeight,self.
_shaderGridReady=nil,nil,false self._shaderResizeWidth,self._shaderResizeHeight,
self._shaderResizeAt=nil,nil,nil end function Entry:_releaseShader()self.
_shaderBodies=nil self._shaderVisibility=nil self._shaderRayParams=nil self.
_shaderMeshes=nil end local function shaderGeometry(entry,part)local size,offset
,rounded=part.Size,Vector3.new(),false if part.Name=='Head'then local meshes=
entry._shaderMeshes if not meshes then meshes={}entry._shaderMeshes=meshes end
local mesh=meshes[part]if mesh==nil then mesh=part:FindFirstChildOfClass(
'SpecialMesh')or false meshes[part]=mesh end if mesh and mesh.MeshType==Enum.
MeshType.Head then size,offset,rounded=mesh.Scale,mesh.Offset or offset,true
elseif not part:IsA('MeshPart')then size,rounded=Vector3.new(math.min(size.X,
size.Z),size.Y,size.Z),true end end return size,offset,rounded end function
Entry:_shaderPartVisible(part,position,now)local owner=self._owner if owner.
_viewport then return true end local cache=self._shaderVisibility if not cache
then cache={}self._shaderVisibility=cache end local record=cache[part]local
cameraPosition=owner._cameraFrame.Position if record and now<record.At and
record.Camera==cameraPosition and record.Position==position then return record.
Visible end local params=self._shaderRayParams if not params then params=
RaycastParams.new()params.FilterType=Enum.RaycastFilterType.Exclude self.
_shaderRayParams=params end local localCharacter=game:GetService('Players').
LocalPlayer localCharacter=localCharacter and localCharacter.Character params.
FilterDescendantsInstances=if localCharacter then{localCharacter}else{}local hit
=owner._workspace:Raycast(cameraPosition,position-cameraPosition,params)local
visible=hit==nil or hit.Instance==part or hit.Instance:IsDescendantOf(self.Model
)cache[part]={At=now+0.1,Camera=cameraPosition,Position=position,Visible=visible
}return visible end function Entry:_shader(rootFrame)local owner,options=self.
_owner,self._owner._options if shaderStatus.State=='Unsupported'or shaderStatus.
State=='Failed'then self:_releaseShader()owner:_shaderNotice()return false end
local ok,drawn=pcall(function()local data,count=self._shaderBodies or{},0 self.
_shaderBodies=data local transform=owner._cameraFrame:ToObjectSpace(rootFrame)
local root=self._root.CFrame local left,top,right,bottom=owner._width,owner.
_height,0,0 local now=os.clock()for _,part in ipairs(self._parts)do if not self:
_bodyPartValid(part)or part.Name=='HumanoidRootPart'or(part.Transparency==1 and
not self.RenderTransparent)then continue end if count>=SHADER_PART_LIMIT then
error('Shader body limit exceeded',0)end local size,offset,rounded=
shaderGeometry(self,part)local frame=transform*root:ToObjectSpace(part.CFrame*
CFrame.new(offset))local x,y,z,xx,yx,zx,xy,yy,zy,xz,yz,zz=frame:GetComponents()
local index=count*16 local radius=size.Magnitude*0.5 local farDepth=-z+radius if
farDepth<=owner._near then continue end local nearDepth=math.max(owner._near,-z-
radius)left=math.min(left,owner._cx+math.min((x-radius)/nearDepth,(x-radius)/
farDepth)*owner._fx)right=math.max(right,owner._cx+math.max((x+radius)/nearDepth
,(x+radius)/farDepth)*owner._fx)top=math.min(top,owner._cy-math.max((y+radius)/
nearDepth,(y+radius)/farDepth)*owner._fy)bottom=math.max(bottom,owner._cy-math.
min((y-radius)/nearDepth,(y-radius)/farDepth)*owner._fy)data[index+1],data[index
+2],data[index+3]=x,y,z local worldPosition=owner._cameraFrame:
PointToWorldSpace(frame.Position)data[index+4]=(if rounded then 1 else 0)+(if
self:_shaderPartVisible(part,worldPosition,now)then 2 else 0)data[index+5],data[
index+6],data[index+7],data[index+8]=xx,xy,xz,size.X*0.5 data[index+9],data[
index+10],data[index+11],data[index+12]=yx,yy,yz,size.Y*0.5 data[index+13],data[
index+14],data[index+15],data[index+16]=zx,zy,zz,size.Z*0.5 count+=1 end if
count==0 then return true end left,top=math.max(0,math.floor(left)),math.max(0,
math.floor(top))right,bottom=math.min(owner._width,math.ceil(right)),math.min(
owner._height,math.ceil(bottom))if right<=left or bottom<=top then return true
end return owner:_queueShader(data,count,left,top,right,bottom)end)if ok and
drawn then self._shaderFrame=owner._frame self._shaderRootFrame=rootFrame self:
_releaseChams()return true end if ok and shaderStatus.State=='Supported'then
return false end if not ok then shaderFailed(drawn)end for _,entry in ipairs(
owner._entries)do entry:_releaseShader()end owner:_shaderNotice()return false
end function Renderer:_purgeFailedShader()if shaderStatus.State~='Failed'and
shaderStatus.State~='Unsupported'then return end if self._shaderFailureSeen==
shaderStatus.State then return end self._shaderFailureSeen=shaderStatus.State
self:_clearShaderTiles()self:_clearShaderPool()for _,entry in ipairs(self.
_entries)do entry:_releaseShader()if entry._shaderFrame==self._frame and self.
_options.ItemsSet.Chams then local ok,issue=pcall(entry._chams,entry,entry.
_shaderRootFrame)if not ok then self:_error(issue)end end end if self._options.
ChamsStyle=='Shader'and self._options.ItemsSet.Chams then self:_shaderNotice()
end end function Renderer:_error(issue)self._stats.Errors+=1 self._stats.
LastError=tostring(issue)end function Renderer:_set(record,key,value)if record.
Screen and self._viewport and(key=='Position'or key=='From'or key=='To')then
value=value+self._viewportOrigin end if record.Values[key]~=value then record.
Object[key]=value record.Values[key]=value self._stats.PropertyWrites+=1 end end
function Entry:_object(key,kind)local record=self._objects[key]if record then
return record end local owner=self._owner local object=owner._drawing.new(kind)
record={Object=object,Values={},Frame=-1,Screen=true}self._objects[key]=record
owner._stats.DrawingObjects+=1 owner._stats.CreatedDrawings+=1 owner:_set(record
,'Visible',false)owner:_set(record,'ZIndex',if kind=='Text'then 4 else 2)if kind
=='Text'then owner:_set(record,'Center',true)owner:_set(record,'Outline',true)
owner:_set(record,'OutlineColor',Color3.new(0,0,0))end return record end
function Entry:_show(record,color,opacity)local owner=self._owner self._active[
record]=true record.Frame=owner._frame owner:_set(record,'Color',color)owner:
_set(record,'Transparency',(1-owner._options.Transparency)*(opacity or 1))owner:
_set(record,'Visible',true)end function Entry:_line(key,x0,y0,x1,y1,color,
thickness,opacity)local owner=self._owner local width,height=owner._width,owner.
_height local dx,dy=x1-x0,y1-y0 local low,high=0,1 for axis=1,4 do local p,q if
axis==1 then p,q=-dx,x0 elseif axis==2 then p,q=dx,width-x0 elseif axis==3 then
p,q=-dy,y0 else p,q=dy,height-y0 end if p==0 then if q<0 then return end else
local ratio=q/p if p<0 then low=math.max(low,ratio)else high=math.min(high,ratio
)end if low>high then return end end end local line=self:_object(key,'Line')
owner:_set(line,'From',Vector2.new(x0+dx*low,y0+dy*low))owner:_set(line,'To',
Vector2.new(x0+dx*high,y0+dy*high))owner:_set(line,'Thickness',thickness or
owner._options.Thickness)self:_show(line,color,opacity)end function Entry:
_square(key,x,y,width,height,color,filled,opacity,thickness)if width<=0 or
height<=0 then return end local owner=self._owner local square=self:_object(key,
'Square')owner:_set(square,'Position',Vector2.new(x,y))owner:_set(square,'Size',
Vector2.new(width,height))owner:_set(square,'Filled',filled)owner:_set(square,
'Thickness',thickness or owner._options.Thickness)self:_show(square,color,
opacity)end function Entry:_text(key,value,x,y,color,size,opacity)if value==''
then return end local owner=self._owner local label=self:_object(key,'Text')
owner:_set(label,'Position',Vector2.new(x,y))self:_show(label,color,opacity)end
function Entry:_finish()local owner=self._owner for record in pairs(self._active
)do if record.Frame~=owner._frame then owner:_set(record,'Visible',false)self.
_active[record]=nil end end end function Entry:_hide()for record in pairs(self.
_active)do self._owner:_set(record,'Visible',false)end table.clear(self._active)
end function Entry:_releaseChams()for part,layers in pairs(self._chamParts or{})
do for _,record in ipairs(layers)do record.Object:Destroy()self._active[record]=
nil self._owner._stats.ChamsObjects-=1 end self._chamParts[part]=nil end end
function Entry:_releaseGraphics()local owner=self._owner for key,record in
pairs(self._objects)do local ok,issue=pcall(removeDrawing,record.Object)if not
ok then owner:_error(issue)end owner._stats.DrawingObjects-=1 owner._stats.
RemovedDrawings+=1 self._objects[key]=nil end self:_releaseChams()self:
_releaseShader()if self._arrowLabel then self._arrowLabel.Object:Destroy()self.
_arrowLabel=nil owner._stats.ArrowObjects-=1 end table.clear(self._active)end
function Entry:_disconnect()self:_disconnectState()for _,connection in ipairs(
self._connections)do connection:Disconnect()self._owner._stats.Connections-=1
end table.clear(self._connections)end function Entry:_connect(signal,callback)
local connection=signal:Connect(callback)table.insert(self._connections,
connection)self._owner._stats.Connections+=1 end local function bodyPart(part,
model)local ancestor=part.Parent while ancestor and ancestor~=model do if
ancestor:IsA('Accessory')or ancestor:IsA('Tool')then return false end ancestor=
ancestor.Parent end return true end local function skeletonJoint(joint)return
joint:IsA('Motor6D')or joint:IsA('AnimationConstraint')end local function 
skeletonParts(joint)if joint:IsA('AnimationConstraint')then local a,b=joint.
Attachment0,joint.Attachment1 return a and a.Parent,b and b.Parent end return
joint.Part0,joint.Part1 end function Entry:_r6Skeleton(descendants)local torso=
self.Model:FindFirstChild('Torso')local head=self.Model:FindFirstChild('Head')if
not self._humanoid or not self._partSet[torso]or not self._partSet[head]then
return end local limbs,joints={},{}for _,name in ipairs({'Left Arm','Right Arm',
'Left Leg','Right Leg'})do local limb=self.Model:FindFirstChild(name)if not self
._partSet[limb]then return end for _,joint in ipairs(descendants)do if joint:
IsA('Motor6D')and((joint.Part0==torso and joint.Part1==limb)or(joint.Part1==
torso and joint.Part0==limb))then joints[limb]=joint break end end if not joints
[limb]then return end table.insert(limbs,limb)end table.clear(self._bones)local 
function bone(a,b,fromMode,toMode,joint)table.insert(self._bones,{A=a,B=b,
FromMode=fromMode,ToMode=toMode,Joint=joint,Key='Skeleton:'..(#self._bones+1)})
end bone(torso,torso,'Top','Bottom')bone(torso,head,'Top',nil)for _,limb in
ipairs(limbs)do bone(torso,limb,'CenterJoint','Joint',joints[limb])bone(limb,
limb,'Joint','Bottom',joints[limb])end end function Entry:_customSkeleton()if
not self.GetSkeleton then return end local bones=self.GetSkeleton(self.Model,
self)if type(bones)~='table'or#bones>128 then error(
'GetSkeleton must return at most 128 links',0)end table.clear(self._bones)for
index,bone in ipairs(bones)do if type(bone)~='table'or not self._partSet[bone.A]
or not self._partSet[bone.B]then error('Invalid skeleton endpoints',0)end for _,
mode in ipairs({bone.FromMode or'Center',bone.ToMode or'Center'})do if mode~=
'Center'and mode~='Top'and mode~='Bottom'then error(
'Invalid skeleton point mode',0)end end table.insert(self._bones,{A=bone.A,B=
bone.B,FromMode=bone.FromMode,ToMode=bone.ToMode,Key='Skeleton:'..index})end end
function Entry:_structure()local model=self.Model self._shaderMeshes=nil self.
_shaderVisibility=nil table.clear(self._parts)table.clear(self._partSet)table.
clear(self._bones)table.clear(self._partSizes)self._humanoid,self._tool=nil,nil
if model:IsA('BasePart')then self._root=model self._parts[1],self._partSet[model
]=model,true else local descendants=model:GetDescendants()for _,descendant in
ipairs(descendants)do if descendant:IsA('BasePart')and bodyPart(descendant,model
)and(not self.IsBodyPart or self.IsBodyPart(descendant,model,self))then table.
insert(self._parts,descendant)self._partSet[descendant]=true elseif descendant:
IsA('Humanoid')and not self._humanoid then self._humanoid=descendant elseif
descendant:IsA('Tool')and descendant.Parent==model then self._tool=descendant
end end self._root=model:FindFirstChild('HumanoidRootPart')or model.PrimaryPart
or model:FindFirstChild('Hips')or model:FindFirstChild('UpperTorso')or model:
FindFirstChild('Torso')or model:FindFirstChild('Chest')or self._parts[1]if self.
_root and not self._partSet[self._root]then self._root=self._parts[1]end for _,
descendant in ipairs(descendants)do if skeletonJoint(descendant)then local a,b=
skeletonParts(descendant)if self._partSet[a]and self._partSet[b]then table.
insert(self._bones,{A=a,B=b,Key='Skeleton:'..(#self._bones+1)})end end end self:
_r6Skeleton(descendants)end self:_customSkeleton()for part,layers in pairs(self.
_chamParts or{})do if not self._partSet[part]then for _,record in ipairs(layers)
do record.Object:Destroy()self._active[record]=nil self._owner._stats.
ChamsObjects-=1 end self._chamParts[part]=nil end end self._limitsDirty=true
self._boundsAt=-math.huge self._dirty=false self._poseAt=-math.huge end function
Entry:_bodyPartValid(part)if not part.Parent or(self.IsBodyPart and not self.
IsBodyPart(part,self.Model,self))then return false end if not self._humanoid
then return true end local position,origin,size=part.Position,self._root.
Position,part.Size local dx,dy,dz=position.X-origin.X,position.Y-origin.Y,
position.Z-origin.Z return vectorFinite(position)and size.X*size.X+size.Y*size.Y
+size.Z*size.Z<=self._bodySizeLimit*self._bodySizeLimit and dx*dx+dy*dy+dz*dz<=
self._bodyReach*self._bodyReach end function Entry:_bounds()local root=self.
_root if not root or not root.Parent then return false end local rootFrame=root.
CFrame local sizesChanged=self._limitsDirty for _,part in ipairs(self._parts)do
local size=part.Size if self._partSizes[part]~=size then self._partSizes[part]=
size sizesChanged=true end end if self._humanoid and sizesChanged then local
dimensions=self._dimensions or{}self._dimensions=dimensions table.clear(
dimensions)for _,part in ipairs(self._parts)do if part.Parent and vectorFinite(
part.Size)then table.insert(dimensions,part.Size.Magnitude)end end table.sort(
dimensions)local median=dimensions[math.max(1,math.ceil(#dimensions/2))]or root.
Size.Magnitude self._bodyReach=math.max(root.Size.Magnitude*3,median*4)self.
_bodySizeLimit=math.max(root.Size.Magnitude*2,median*4)end self._limitsDirty=
false local minX,minY,minZ=math.huge,math.huge,math.huge local maxX,maxY,maxZ=-
math.huge,-math.huge,-math.huge for _,part in ipairs(self._parts)do if self:
_bodyPartValid(part)then local x,y,z,r00,r01,r02,r10,r11,r12,r20,r21,r22=
rootFrame:ToObjectSpace(part.CFrame):GetComponents()local half=self._partSizes[
part]*0.5 local hx=math.abs(r00)*half.X+math.abs(r01)*half.Y+math.abs(r02)*half.
Z local hy=math.abs(r10)*half.X+math.abs(r11)*half.Y+math.abs(r12)*half.Z local
hz=math.abs(r20)*half.X+math.abs(r21)*half.Y+math.abs(r22)*half.Z if not finite(
x+y+z+hx+hy+hz)then return false end minX,minY,minZ=math.min(minX,x-hx),math.
min(minY,y-hy),math.min(minZ,z-hz)maxX,maxY,maxZ=math.max(maxX,x+hx),math.max(
maxY,y+hy),math.max(maxZ,z+hz)end end if minX==math.huge then return false end
self._center=Vector3.new((minX+maxX)/2,(minY+maxY)/2,(minZ+maxZ)/2)self._radius=
Vector3.new(maxX-minX,maxY-minY,maxZ-minZ).Magnitude/2 for index,sign in ipairs(
CORNERS)do self._corners[index]=Vector3.new(if sign[1]<0 then minX else maxX,if
sign[2]<0 then minY else maxY,if sign[3]<0 then minZ else maxZ)end return
finite(self._radius)end function Entry:_refresh(now)if self._dirty then self:
_structure()end if self._watchDirty then self:_watchState()end if self.
_toolDirty then self._tool=if self.Model:IsA('Model')then self.Model:
FindFirstChildOfClass('Tool')else nil self._toolDirty=false end local data if
self.GetData then data=self.GetData(self.Model,self)if self.Deleted then return
end if data~=nil and type(data)~='table'then error(
'GetData must return a table or nil',0)end end local humanoid=self._humanoid
local health,maximum,weapon if self.Player then health,maximum=ESP.GetHealth(
self.Player)weapon=ESP.GetWeapon(self.Player)self._teammate=ESP.TeamCheck(self.
Player)==true else health,maximum=if humanoid then humanoid.Health else nil,if
humanoid then humanoid.MaxHealth else nil weapon=if self._tool then self._tool.
Name else nil self._teammate=self.Category=='Team'end if self.Deleted then
return end if data and data.Health~=nil then health=data.Health end if data and
data.MaxHealth~=nil then maximum=data.MaxHealth end self._healthValid=finite(
health)and finite(maximum)and maximum>0 self._health=if self._healthValid then
math.clamp(health,0,maximum)else 0 self._healthRatio=if self._healthValid then
self._health/maximum else 0 self._alive=if data and data.Alive~=nil then data.
Alive==true else not(finite(health)and health<=0)self._name=readable(if data and
data.Name~=nil then data.Name else(self.Name or self.Model.Name))self._weapon=
readable(if data and data.Weapon~=nil then data.Weapon else weapon)self.
_modelName=readable(self.Model.Name)self._displayName=readable(if data and data.
DisplayName~=nil then data.DisplayName else(if self.Player then self.Player.
DisplayName else self._name))self._healthAdapter,self._weaponAdapter,self.
_teamAdapter=ESP.GetHealth,ESP.GetWeapon,ESP.TeamCheck self._stateDirty=false
self._refreshAt=if self.GetData or(self.Player and(ESP.GetHealth~=nativeHealth
or ESP.GetWeapon~=nativeWeapon or ESP.TeamCheck~=nativeTeam))then now+1/self.
_owner._options.StateRate else math.huge end function Entry:SetModel(model)if
self.Deleted then return false,'Entry is destroyed'end if not validModel(model)
then return false,'Model must be a Model or BasePart'end local other=self._owner
._models[model]if other and other~=self then return false,
'Model is already registered'end self:_hide()self:_disconnect()self:
_releaseChams()self:_releaseShader()if self.Model then self._owner._models[self.
Model]=nil end self.Model=model self._owner._models[model]=self self._dirty,self
._boundsValid,self._refreshAt,self._displayHealth=true,false,-math.huge,nil self
._boundsAt=-math.huge self._stateDirty,self._watchDirty=true,true local function 
changed(descendant)if descendant:IsA('Tool')then self._toolDirty=true self.
_watchDirty=true self._refreshAt=-math.huge elseif(descendant:IsA('BasePart')or
skeletonJoint(descendant)or descendant:IsA('Humanoid'))and bodyPart(descendant,
model)then self._dirty=true self._boundsAt=-math.huge self._stateDirty,self.
_watchDirty=true,true end end self:_connect(model.DescendantAdded,changed)self:
_connect(model.DescendantRemoving,changed)self:_connect(model.AncestryChanged,
function()if not model:IsDescendantOf(self._owner._workspace)then self:_hide()
end self._dirty=true end)if model:IsA('Model')then self:_connect(model:
GetPropertyChangedSignal('PrimaryPart'),function()self._dirty=true self.
_boundsAt=-math.huge end)end self:_connect(model.Destroying,function()self:
Destroy()end)return true end function Entry:Update(patch)if self.Deleted then
return false,'Entry is destroyed'end if type(patch)~='table'then return false,
'Entry patch must be a table'end for _,key in ipairs({'IsBodyPart','GetSkeleton'
})do if patch[key]~=nil and type(patch[key])~='function'then return false,key..
' must be a function'end end if patch.RenderTransparent~=nil and type(patch.
RenderTransparent)~='boolean'then return false,
'RenderTransparent must be a boolean'end local category=patch.Category or self.
Category if type(category)~='string'or not self._owner._options.TargetsSet[
category]then return false,'Category is not enabled'end if patch.GetData~=nil
and type(patch.GetData)~='function'then return false,
'GetData must be a function'end if patch.Name~=nil and type(patch.Name)~=
'string'then return false,'Name must be a string'end if patch.Player~=nil and
not validPlayer(patch.Player)then return false,'Player must be a Player'end if
patch.Model~=nil and patch.Model~=self.Model then local ok,issue=self:SetModel(
patch.Model)if not ok then return false,issue end end local changed=category~=
self.Category self.Category=category if patch.Player~=nil then changed=changed
or patch.Player~=self.Player self.Player=patch.Player end if patch.Name~=nil
then changed=changed or patch.Name~=self.Name self.Name=patch.Name end if patch.
GetData~=nil then changed=changed or patch.GetData~=self.GetData self.GetData=
patch.GetData end if changed then self._refreshAt=-math.huge self._watchDirty=
true end for _,key in ipairs({'IsBodyPart','GetSkeleton','RenderTransparent'})do
if patch[key]~=nil and self[key]~=patch[key]then self[key]=patch[key]self._dirty
=true self._poseAt=-math.huge end end return true end function Entry:Destroy()if
self.Deleted then return end self.Deleted=true self:_disconnect()self:
_releaseGraphics()local owner=self._owner if self.Model then owner._models[self.
Model]=nil end local last=owner._entries[#owner._entries]owner._entries[self.
_index]=last if last then last._index=self._index end owner._entries[#owner.
_entries]=nil owner._stats.Entries-=1 table.clear(self._parts)table.clear(self.
_partSet)table.clear(self._bones)table.clear(self._partSizes)self.Model,self.
Player,self._root,self._humanoid,self._tool=nil,nil,nil,nil,nil end function
Renderer:Add(settings)if self.Deleted then return nil,'Renderer is destroyed'end
if type(settings)=='table'and settings.Player~=nil then if not validPlayer(
settings.Player)then return nil,'Player must be a Player'end if settings.Model==
nil then local ok,position,model=pcall(ESP.GetPosition,settings.Player)if not ok
then return nil,'GetPosition failed: '..tostring(position)end settings=table.
clone(settings)settings.Model=model or settings.Player.Character end end if
type(settings)~='table'or not validModel(settings.Model)then return nil,
'Model must be a Model or BasePart'end if settings.IsBodyPart~=nil and type(
settings.IsBodyPart)~='function'then return nil,'IsBodyPart must be a function'
end if settings.GetSkeleton~=nil and type(settings.GetSkeleton)~='function'then
return nil,'GetSkeleton must be a function'end if settings.RenderTransparent~=
nil and type(settings.RenderTransparent)~='boolean'then return nil,
'RenderTransparent must be a boolean'end local category=settings.Category or
'Neutral'if type(category)~='string'or not self._options.TargetsSet[category]
then return nil,'Category is not enabled'end if settings.GetData~=nil and type(
settings.GetData)~='function'then return nil,'GetData must be a function'end if
settings.Name~=nil and type(settings.Name)~='string'then return nil,
'Name must be a string'end local existing=self._models[settings.Model]if
existing then local ok,issue=existing:Update(settings)return if ok then existing
else nil,issue end local entry=setmetatable({_owner=self,Category=category,Name=
settings.Name,Player=settings.Player,GetData=settings.GetData,IsBodyPart=
settings.IsBodyPart,RenderTransparent=settings.RenderTransparent==true,
GetSkeleton=settings.GetSkeleton,_objects={},_active={},_partSizes={},
_connections={},_parts={},_partSet={},_bones={},_corners={},_cameraCorners={},
_labelSizes={},_labelRects={},_box={},_index=#self._entries+1,Deleted=false},
Entry)table.insert(self._entries,entry)self._stats.Entries+=1 local ok,issue=
pcall(entry.SetModel,entry,settings.Model)if not ok then entry:Destroy()return
nil,tostring(issue)end return entry end function Renderer:SetOptions(patch)if
self.Deleted then return false,'Renderer is destroyed'end local options,issue=
copyOptions(self._options,patch)if not options then return false,issue end if
options.RenderPriority~=self._options.RenderPriority then return false,
'RenderPriority is creation-only'end local previous=self._options self._options=
options self._styleVersion+=1 self:_requestShader()if not options.ItemsSet.Chams
or options.ChamsStyle~=previous.ChamsStyle then self:_clearShaderTiles()end for
index=#self._entries,1,-1 do local entry=self._entries[index]if not options.
TargetsSet[entry.Category]then entry:Destroy()else if options.StateRate~=
previous.StateRate then entry._refreshAt,entry._boundsAt=-math.huge,-math.huge
elseif options.TeamCheck~=previous.TeamCheck or options.HealthCheck~=previous.
HealthCheck or options.MinHealth~=previous.MinHealth then entry._refreshAt=-math
.huge end for key,record in pairs(entry._objects)do local component=key:match(
'^([^:]+)')if not options.ItemsSet[component]then self:_set(record,'Visible',
false)end end if not options.ItemsSet.Chams or options.ChamsStyle~=previous.
ChamsStyle then entry:_releaseChams()entry:_releaseShader()end if entry.
_arrowLabel and not options.ItemsSet.Arrow then self:_set(entry._arrowLabel,
'Visible',false)end if#options.Items==0 then entry:_hide()end end end return
true end function Renderer:_camera()if self._viewport then return self:
_viewportCamera()end local camera=self._workspace.CurrentCamera if not camera
then return false end local viewport,frame=camera.ViewportSize,camera.CFrame if
not finite(viewport.X)or not finite(viewport.Y)or viewport.X<2 or viewport.Y<2
then return false end local width,height=fullscreenSize(self._guiService,
viewport)self._width,self._height,self._cameraFrame=width,height,frame self._cx,
self._cy=width*0.5,height*0.5 local focal=projectionFocal(camera,width,height)if
focal then self._fx,self._fy=focal,focal else local calibration=camera:
WorldToViewportPoint(frame:PointToWorldSpace(Vector3.new(1,1,-1)))self._fx,self.
_fy=calibration.X-self._cx,self._cy-calibration.Y end if not finite(self._fx)or
not finite(self._fy)or self._fx<=0 or self._fy<=0 then return false end self.
_planeX=math.sqrt(self._fx*self._fx+self._cx*self._cx)self._planeY=math.sqrt(
self._fy*self._fy+self._cy*self._cy)local ok,near=pcall(function()return math.
abs(camera.NearPlaneZ)end)self._near=if ok and finite(near)then math.max(0.01,
near)else 0.1 return true end function Renderer:_project(x,y,depth)return self.
_cx+x*self._fx/depth,self._cy-y*self._fy/depth end function Entry:_projectBounds
(rootFrame,relative)local owner=self._owner relative=relative or owner.
_cameraFrame:ToObjectSpace(rootFrame)local minX,minY,maxX,maxY=math.huge,math.
huge,-math.huge,-math.huge local clipped=false for index=1,8 do local point=
relative:PointToWorldSpace(self._corners[index])if not vectorFinite(point)then
return nil end self._cameraCorners[index]=point if-point.Z>=owner._near then
local x,y=owner:_project(point.X,point.Y,-point.Z)minX,minY,maxX,maxY=math.min(
minX,x),math.min(minY,y),math.max(maxX,x),math.max(maxY,y)else clipped=true end
end if clipped then for _,edge in ipairs(EDGES)do local a,b=self._cameraCorners[
edge[1] ],self._cameraCorners[edge[2] ]local da,db=-a.Z,-b.Z if(da<owner._near)
~=(db<owner._near)then local t=(owner._near-da)/(db-da)local x,y=owner:_project(
a.X+(b.X-a.X)*t,a.Y+(b.Y-a.Y)*t,owner._near)minX,minY,maxX,maxY=math.min(minX,x)
,math.min(minY,y),math.max(maxX,x),math.max(maxY,y)end end end if minX==math.
huge or maxX<0 or maxY<0 or minX>owner._width or minY>owner._height then return
nil end return math.clamp(minX,0,owner._width),math.clamp(minY,0,owner._height),
math.clamp(maxX,0,owner._width),math.clamp(maxY,0,owner._height)end function
Entry:_arrow(point,color)local owner,options=self._owner,self._owner._options if
not options.ItemsSet.Arrow then return end local dx,dy=point.X*owner._fx,-point.
Y*owner._fy local length=math.sqrt(dx*dx+dy*dy)if length<0.000001 then dx,dy,
length=0,1,1 end dx,dy=dx/length,dy/length local distance=math.min(owner._width,
owner._height)*0.5*options.ArrowRadius/100 local x,y=owner._cx+dx*distance,owner
._cy+dy*distance if not owner._arrowGui then owner._arrowGui=Instance.new(
'ScreenGui')owner._arrowGui.Name=game:GetService('HttpService'):GenerateGUID(
false)owner._arrowGui.IgnoreGuiInset=true owner._arrowGui.ResetOnSpawn=false
owner._arrowGui.DisplayOrder=2147483646 owner._arrowGui.Parent=gethui()owner.
_arrowFullscreen=pcall(function()owner._arrowGui.ClipToDeviceSafeArea=false
owner._arrowGui.ScreenInsets=Enum.ScreenInsets.None end)owner._arrowOrigin=
Instance.new('Frame')owner._arrowOrigin.Name='ArrowOrigin'owner._arrowOrigin.
BackgroundTransparency=1 owner._arrowOrigin.Size=UDim2.fromScale(1,1)owner.
_arrowOrigin.Position=UDim2.fromOffset(0,0)owner._arrowOrigin.Parent=owner.
_arrowGui end if not self._arrowLabel then self._arrowLabel={Object=Instance.
new('TextLabel'),Values={},Frame=-1}local arrow=self._arrowLabel.Object arrow.
Name,arrow.Text,arrow.BackgroundTransparency='OffscreenArrow','\u{25b2}',1 arrow
.TextStrokeTransparency,arrow.AnchorPoint=0,Vector2.new(0.5,0.5)arrow.TextScaled
,arrow.Font=true,Enum.Font.GothamBold arrow.Parent=owner._arrowOrigin owner.
_stats.ArrowObjects+=1 end local arrow=self._arrowLabel local origin=owner.
_arrowOrigin.AbsolutePosition if owner._arrowFullscreen then origin=Vector2.new(
)end owner:_set(arrow,'Position',UDim2.fromOffset(x-origin.X,y-origin.Y))owner:
_set(arrow,'Size',UDim2.fromOffset(options.ArrowSize*2,options.ArrowSize*2))
owner:_set(arrow,'Rotation',math.deg(math.atan2(dy,dx))+90)owner:_set(arrow,
'TextColor3',options.ArrowColor)owner:_set(arrow,'TextTransparency',1-(1-options
.ArrowTransparency)*(1-options.Transparency))owner:_set(arrow,'Visible',true)
self._active[arrow]=true arrow.Frame=owner._frame end local function 
skeletonPoint(part,mode,joint)if mode=='Top'then return part.CFrame:
PointToWorldSpace(Vector3.new(0,part.Size.Y*0.5,0))end if mode=='Bottom'then
return part.CFrame:PointToWorldSpace(Vector3.new(0,-part.Size.Y*0.5,0))end if
joint then local frame=if joint.Part0==part then joint.C0 else joint.C1 if
typeof(frame)=='CFrame'then local offset=frame.Position if mode=='CenterJoint'
then offset=Vector3.new(0,offset.Y,offset.Z)end return part.CFrame:
PointToWorldSpace(offset)end end return part.Position end function Entry:
_skeleton(rootFrame,distance,now,color)local owner,options=self._owner,self.
_owner._options local rate=if distance<300 then 60 else(if distance<1000 then 30
else 15)if now>=self._poseAt then for _,bone in ipairs(self._bones)do if self:
_bodyPartValid(bone.A)and self:_bodyPartValid(bone.B)then bone.From=self._root.
CFrame:PointToObjectSpace(skeletonPoint(bone.A,bone.FromMode,bone.Joint))bone.To
=self._root.CFrame:PointToObjectSpace(skeletonPoint(bone.B,bone.ToMode,bone.
Joint))else bone.From,bone.To=nil,nil end end self._poseAt=now+1/rate end for _,
bone in ipairs(self._bones)do if bone.From and bone.To and self:_bodyPartValid(
bone.A)and self:_bodyPartValid(bone.B)then local a=owner._cameraFrame:
PointToObjectSpace(rootFrame:PointToWorldSpace(bone.From))local b=owner.
_cameraFrame:PointToObjectSpace(rootFrame:PointToWorldSpace(bone.To))if not
vectorFinite(a)or not vectorFinite(b)then continue end self:_worldLine(bone.Key
..':outline',a,b,Color3.new(0,0,0),1-options.SkeletonTransparency,options.
Thickness+2,2)self:_worldLine(bone.Key,a,b,options.SkeletonColor,1-options.
SkeletonTransparency,options.Thickness,3)end end end function Entry:_chams(
rootFrame)local owner,options=self._owner,self._owner._options local root=self.
_root.CFrame local native=rootFrame==root if not owner._folder then owner.
_folder=Instance.new('Folder')owner._folder.Name=owner._binding owner._folder.
Parent=owner._workspace end self._chamParts=self._chamParts or{}for _,part in
ipairs(self._parts)do if not self:_bodyPartValid(part)or part.Name==
'HumanoidRootPart'or(part.Transparency==1 and not self.RenderTransparent)then
continue end local layers=self._chamParts[part]local head=part.Name=='Head'if
layers and layers.Head~=head then for _,record in ipairs(layers)do record.Object
:Destroy()self._active[record]=nil owner._stats.ChamsObjects-=1 end layers=nil
end if not layers then layers={Head=head}self._chamParts[part]=layers for i=1,2
do local object=Instance.new(if part.Name=='Head'then'CylinderHandleAdornment'
else'BoxHandleAdornment')local record={Object=object,Values={},Frame=-1}table.
insert(layers,record)owner._stats.ChamsObjects+=1 object.Visible=false object.
AdornCullingMode=Enum.AdornCullingMode.Never owner:_set(record,'Adornee',part)
owner:_set(record,'ZIndex',if i==1 then-1 else 1)object.Parent=owner._folder end
end local size=part.Size local geometryChanged=layers.Size~=size local
styleChanged=layers.StyleVersion~=owner._styleVersion local transformChanged=not
native or layers.Native~=true local offset if transformChanged then offset=if
native then IDENTITY_FRAME else part.CFrame:ToObjectSpace(rootFrame*root:
ToObjectSpace(part.CFrame))if head then offset=offset*HEAD_FRAME end end for i,
record in ipairs(layers)do local outline=i==1 if styleChanged then owner:_set(
record,'AlwaysOnTop',not outline or options.ChamsGlow)owner:_set(record,'Color3'
,if outline then options.ChamsOutlineColor else options.ChamsColor)local alpha=
if outline then options.ChamsOutlineTransparency/(if options.ChamsGlow then
options.ChamsGlowSize else 1)else options.ChamsTransparency owner:_set(record,
'Transparency',1-(1-alpha)*(1-options.Transparency))end if geometryChanged then
if head then local width=math.min(size.X,size.Z)local padding=if outline then
width*0.05 else 0 owner:_set(record,'Height',math.max(0.01,size.Y+padding*2))
owner:_set(record,'Radius',math.max(0.01,width*0.5+padding))else local inset=if
outline then 0.1 else-0.1 owner:_set(record,'Size',Vector3.new(math.max(0.01,
size.X+inset),math.max(0.01,size.Y+inset),math.max(0.01,size.Z+inset)))end end
if transformChanged then owner:_set(record,'CFrame',offset)end owner:_set(record
,'Visible',true)record.Frame=owner._frame self._active[record]=true end layers.
Size,layers.StyleVersion,layers.Native=size,owner._styleVersion,native end end
function Entry:_worldLine(key,a,b,color,opacity,thickness,layer)local owner=self
._owner local ax,ay,da,bx,by,db=a.X,a.Y,-a.Z,b.X,b.Y,-b.Z if da<owner._near and
db<owner._near then return end if da<owner._near then local t=(owner._near-da)/(
db-da)ax,ay,da=ax+(bx-ax)*t,ay+(by-ay)*t,owner._near elseif db<owner._near then
local t=(owner._near-db)/(da-db)bx,by,db=bx+(ax-bx)*t,by+(ay-by)*t,owner._near
end local x0,y0=owner:_project(ax,ay,da)local x1,y1=owner:_project(bx,by,db)self
:_line(key,x0,y0,x1,y1,color,thickness,opacity)local record=self._objects[key]if
record and layer then owner:_set(record,'ZIndex',layer)end end local BOX_PAINTER
={}function BOX_PAINTER.Line(entry,key,x0,y0,x1,y1,color,thickness,opacity,layer
)entry:_line(key,x0,y0,x1,y1,color,thickness,opacity)local record=entry._objects
[key]if record then entry._owner:_set(record,'ZIndex',layer)end end function
BOX_PAINTER.Square(entry,key,x,y,width,height,color,filled,opacity,thickness,
layer)entry:_square(key,x,y,width,height,color,filled,opacity,thickness)local
record=entry._objects[key]if record then entry._owner:_set(record,'ZIndex',layer
)end end function BOX_PAINTER.Edge(entry,key,a,b,color,thickness,opacity,layer)
entry:_worldLine(key,a,b,color,opacity,thickness,layer)end function Entry:
_boxDraw(left,top,right,bottom)local box=self._box box.Left,box.Top,box.Right,
box.Bottom=left,top,right,bottom ESP.PaintBox(self._owner._options,box,self.
_cameraCorners,BOX_PAINTER,self)end function Entry:_measure(name,text,size)if
text==''then self._labelSizes[name]=nil return end local owner=self._owner local
record=self:_object(name..':label','Text')local changed=record.Values.Text~=text
or record.Values.Size~=size or record.Values.Font~=owner._options.Font if
changed or record.MeasurePending then owner:_set(record,'Text',text)owner:_set(
record,'Size',size)owner:_set(record,'Font',owner._options.Font)local bounds=
record.Object.TextBounds local valid=bounds and finite(bounds.X)and bounds.X>0
and finite(bounds.Y)and bounds.Y>0 local width=if valid then bounds.X else math.
max(1,#text*size*0.6)record.TextWidth=width record.LabelSize=Vector2.new(width,
if valid then bounds.Y else size)record.MeasurePending=changed or not valid end
self._labelSizes[name]=record.LabelSize end function Entry:_labelsDraw(left,top,
right,bottom,distance,dt)local owner,options=self._owner,self._owner._options
local items=options.ItemsSet local displayName=if options.NameSource==
'Model Name'then self._modelName else self._displayName self:_measure('Name',if
items.Name then displayName else'',options.NameSize)self:_measure('Weapon',if
items.Weapon then self._weapon else'',options.TextSize)local rounded=math.floor(
distance+0.5)if rounded~=self._distanceRounded then self._distanceRounded,self.
_distanceText=rounded,tostring(rounded)..' studs'end self:_measure('Distance',if
items.Distance then self._distanceText else'',options.TextSize)local health=
items.Health and self._healthValid if health then local roundedHealth=math.
floor(self._health+0.5)if roundedHealth~=self._healthRounded then self.
_healthRounded,self._healthText=roundedHealth,tostring(roundedHealth)end end if
health and options.HealthMode=='Bar'then local side=options.Layout.Health.Side
self._labelSizes.Health=if side=='Left'or side=='Right'then Vector2.new(3,bottom
-top)else Vector2.new(right-left,3)else self:_measure('Health',if health then
self._healthText else'',options.TextSize)end local box=self._box box.Left,box.
Top,box.Right,box.Bottom=left,top,right,bottom ESP.LayoutLabels(box,self.
_labelSizes,options.Layout,self._labelRects,options.LayoutOrder)if self.
_labelDrag then local rect=self._labelRects[self._labelDrag.Name]if rect then
rect.X=self._labelDrag.Position.X-rect.Width/2 rect.Y=self._labelDrag.Position.Y
-rect.Height/2 end end for _,name in ipairs(LABELS)do local rect=self.
_labelRects[name]if not rect.Visible then continue end if name=='Health'and
options.HealthMode=='Bar'then local gain=if options.HealthSmoothing==0 then 1
else 1-math.exp(-options.HealthSmoothing*dt)self._displayHealth=if self.
_displayHealth==nil then self._healthRatio else self._displayHealth+(self.
_healthRatio-self._displayHealth)*gain local ratio=math.clamp(self.
_displayHealth,0,1)local x,y=rect.X,rect.Y local alpha=1-options.
HealthTransparency self:_square('Health:back',x,y,rect.Width,rect.Height,Color3.
new(0,0,0),true,alpha)if rect.Width==3 then self:_square('Health:bar',x+1,y+rect
.Height*(1-ratio),1,rect.Height*ratio,options.HealthColor,true,alpha)else self:
_square('Health:bar',x,y+1,rect.Width*ratio,1,options.HealthColor,true,alpha)end
else local text=if name=='Name'then displayName else(if name=='Weapon'then self.
_weapon else(if name=='Health'then self._healthText else self._distanceText))
local color=options[name..'Color']or options.Colors[self.Category]or options.
Colors.Default local alpha=1-(options[name..'Transparency']or 0)self:_text(name
..':label',text,rect.X+rect.Width/2,rect.Y,color,if name=='Name'then options.
NameSize else options.TextSize,alpha)end end end function Entry:_draw(now,dt)
local owner,options=self._owner,self._owner._options local position if self.
Player then local model position,model=ESP.GetPosition(self.Player)if self.
Deleted then return end model=model or self.Player.Character if not validModel(
model)then self:_hide()return end if model~=self.Model then local changed,issue=
self:SetModel(model)if not changed then error(issue,0)end end if typeof(position
)~='CFrame'and typeof(position)~='Vector3'then self:_hide()return end if not
vectorFinite(if typeof(position)=='CFrame'then position.Position else position)
then self:_hide()return end end if not self.Model.Parent or not self.Model:
IsDescendantOf(owner._workspace)then self:_hide()return end if self._dirty or
self._stateDirty or self._watchDirty or(self.Player and(self._healthAdapter~=ESP
.GetHealth or self._weaponAdapter~=ESP.GetWeapon or self._teamAdapter~=ESP.
TeamCheck))or now>=self._refreshAt then self:_refresh(now)end if self.Deleted
then return end if not self._alive or not self._root or not self._root.Parent
then self:_hide()return end if(options.TeamCheck and self._teammate)or(options.
HealthCheck and(not self._healthValid or self._healthRatio*100<options.MinHealth
))then self:_hide()return end if now>=self._boundsAt then self._boundsValid=self
:_bounds()self._boundsAt=now+1/options.StateRate end if not self._boundsValid
then self:_hide()return end local rootFrame=self._root.CFrame if typeof(position
)=='CFrame'then rootFrame=position elseif position then rootFrame=rootFrame+(
position-rootFrame.Position)end local relative=owner._cameraFrame:ToObjectSpace(
rootFrame)local center=relative:PointToWorldSpace(self._center)if not
vectorFinite(center)then self:_hide()return end local distanceSquared=center.X*
center.X+center.Y*center.Y+center.Z*center.Z if options.LimitDistance and
distanceSquared>options.MaxDistance*options.MaxDistance then self:_hide()return
end local color=options.Colors[self.Category]or options.Colors.Default local
depth,radius=-center.Z,self._radius local outside=depth+radius<owner._near or
math.abs(center.X)*owner._fx-depth*owner._cx>radius*owner._planeX or math.abs(
center.Y)*owner._fy-depth*owner._cy>radius*owner._planeY local left,top,right,
bottom if not outside then left,top,right,bottom=self:_projectBounds(rootFrame,
relative)end if not left or right<=left or bottom<=top then self:_arrow(if
position then relative.Position else center,color)self:_finish()return end owner
._stats.VisibleEntries+=1 local items,middle=options.ItemsSet,(left+right)*0.5
if items.Box then self:_boxDraw(left,top,right,bottom)end local distance=math.
sqrt(distanceSquared)self:_labelsDraw(left,top,right,bottom,distance,dt)if items
.Skeleton then self:_skeleton(rootFrame,distance,now,color)end if items.Chams
then if options.ChamsStyle~='Shader'or not self:_shader(rootFrame)then self:
_chams(rootFrame)end end if items.Tracer and options.TracerTargetsSet[self.
Category]then local x,y=owner._cx,owner._cy local start=options.TracerFrom if
start=='Top'or start=='TopLeft'or start=='TopRight'then y=0 elseif start==
'Bottom'or start=='BottomLeft'or start=='BottomRight'then y=owner._height end if
start=='Left'or start=='TopLeft'or start=='BottomLeft'then x=0 elseif start==
'Right'or start=='TopRight'or start=='BottomRight'then x=owner._width end if
start=='Mouse'then local mouse=owner._input:GetMouseLocation()x,y=mouse.X,mouse.
Y end self:_line('Tracer:line',x,y,middle,bottom,options.TracerColor,nil,1-
options.TracerTransparency)end self:_finish()end function Renderer:_step(dt)if
self.Deleted or self._previewHidden then return end self._frame+=1 self._stats.
ShaderPending=0 self:_beginShaderTiles()self:_purgeFailedShader()if#self.
_entries==0 or#self._options.Items==0 then self._stats.VisibleEntries,self.
_stats.LastMs=0,0 self:_finishShaderTiles()return end local started=os.clock()
self._stats.VisibleEntries=0 local ok,available=pcall(self._camera,self)if not
ok then self:_error(available)end if ok and available then self:
_prepareShaderTiles()end local now=os.clock()local delta=if finite(dt)then math.
clamp(dt,0,1)else 0 for index=#self._entries,1,-1 do local entry=self._entries[
index]if entry and not entry.Deleted then if ok and available then local drawn,
issue=pcall(entry._draw,entry,now,delta)if not drawn then self:_error(issue)
pcall(entry._hide,entry)end else pcall(entry._hide,entry)end end end self:
_finishShaderTiles()self:_purgeFailedShader()local elapsed=(os.clock()-started)*
1000 self._sampleIndex=self._sampleIndex%120+1 self._samples[self._sampleIndex]=
elapsed self._stats.LastMs=elapsed end function Renderer:GetStats()local result=
table.clone(self._stats)result.ShaderState=shaderStatus.State result.
EffectiveChamsStyle=if self._options.ChamsStyle=='Shader'and shaderStatus.State
=='Supported'then'Shader'else'Standard'local samples,sum=table.clone(self.
_samples),0 for _,value in ipairs(samples)do sum+=value end table.sort(samples)
result.MeanMs=if#samples>0 then sum/#samples else 0 result.P95Ms=samples[math.
max(1,math.ceil(#samples*0.95))]or 0 result.Samples=#samples result.Bindings=if
self.Deleted then 0 else 1 result.Folders=if self._folder then 1 else 0 result.
ScreenGuis=if self._arrowGui then 1 else 0 return result end function Renderer:
GetOptions()local options=table.clone(self._options)options.Colors=table.clone(
options.Colors)options.Layout=copyLayout(options.Layout)options.LayoutOrder=
table.clone(options.LayoutOrder)for _,key in ipairs({'Targets','Items',
'TracerTargets'})do options[key]=table.clone(options[key])options[key..'Set']=
table.clone(options[key..'Set'])end return options end function Renderer:Clear()
for index=#self._entries,1,-1 do self._entries[index]:Destroy()end self:
_clearShaderTiles()self:_clearShaderPool()if self._folder then self._folder:
Destroy()self._folder=nil end if self._arrowGui then self._arrowGui:Destroy()
self._arrowGui=nil self._arrowOrigin=nil self._arrowFullscreen=nil end self.
_stats.VisibleEntries=0 end function Renderer:Destroy()if self.Deleted then
return end self.Deleted=true self._runService:UnbindFromRenderStep(self._binding
)self:Clear()table.clear(self._samples)end function ESP.newViewport(options,
viewport,camera,world)if typeof(viewport)~='Instance'or not viewport:IsA(
'ViewportFrame')or typeof(camera)~='Instance'or not camera:IsA('Camera')or
typeof(world)~='Instance'or not world:IsA('WorldModel')then return nil,
'Invalid preview scene'end local renderer,issue=ESP.new(options)if not renderer
then return nil,issue end renderer._viewport,renderer._previewCamera,renderer.
_workspace=viewport,camera,world renderer._guiService=game:GetService(
'GuiService')renderer._viewportOrigin=viewport.AbsolutePosition return renderer
end function Renderer:_viewportCamera()local viewport=self._viewport local size,
position=viewport.AbsoluteSize,viewport.AbsolutePosition local node=viewport
while node do if node:IsA('GuiObject')and not node.Visible then return false end
if node:IsA('GuiObject')and node.ClipsDescendants then local start,bounds=node.
AbsolutePosition,node.AbsoluteSize if position.X<start.X-1 or position.Y<start.Y
-1 or position.X+size.X>start.X+bounds.X+1 or position.Y+size.Y>start.Y+bounds.Y
+1 then return false end end if node:IsA('ScreenGui')and not node.Enabled then
return false end node=node.Parent end if size.X<2 or size.Y<2 then return false
end local inset=self._guiService:GetGuiInset()self._viewportOrigin=position+
inset self._width,self._height=size.X,size.Y self._cameraFrame=self.
_previewCamera.CFrame self._cx,self._cy=size.X*0.5,size.Y*0.5 self._fy=size.Y/(2
*math.tan(math.rad(self._previewCamera.FieldOfView)*0.5))self._fx=self._fy self.
_planeX=math.sqrt(self._fx*self._fx+self._cx*self._cx)self._planeY=math.sqrt(
self._fy*self._fy+self._cy*self._cy)self._near=0.1 return true end function
Renderer:SetPreviewVisible(visible)if not self._viewport or self.Deleted then
return end self._previewHidden=not visible if not visible then self.
_shaderResizeWidth,self._shaderResizeHeight,self._shaderResizeAt=nil,nil,nil
self._stats.VisibleEntries=0 for _,entry in ipairs(self._entries)do entry:_hide(
)end for _,tile in pairs(self._shaderTiles or{})do if tile.Surface then tile.
Surface:Hide()end end end end function Renderer:GetPreviewOrigin()return self.
_viewportOrigin end function Entry:SetLabelPosition(name,position)if position==
nil then self._labelDrag=nil return true end if typeof(position)~='Vector2'or
not table.find(LABELS,name)or not finite(position.X)or not finite(position.Y)
then return false end self._labelDrag={Name=name,Position=position}return true
end function Entry:GetLabelRects()local result={}for name,rect in pairs(self.
_labelRects)do result[name]=table.clone(rect)end return result,table.clone(self.
_box)end function ESP.new(options)local settings,issue=copyOptions(
defaultOptions(),options or{})if not settings then return nil,issue end if type(
Drawing)~='table'or type(Drawing.new)~='function'then return nil,
'Drawing API is required'end local probes={}local supported,failure=pcall(
function()for _,kind in ipairs({'Line','Square','Text'})do local probe=Drawing.
new(kind)table.insert(probes,probe)probe.Visible=false probe.Transparency=1 if
type(probe.Remove or probe.Destroy)~='function'then error(
'Drawing removal is unavailable',0)end end end)for _,probe in ipairs(probes)do
pcall(removeDrawing,probe)end if not supported then return nil,
'Drawing initialization failed: '..tostring(failure)end local self=setmetatable(
{_options=settings,_entries={},_models={},_samples={},_sampleIndex=0,
_styleVersion=0,_frame=0,_shaderPool={},_drawing=Drawing,_workspace=game:
GetService('Workspace'),_guiService=game:GetService('GuiService'),_runService=
game:GetService('RunService'),_input=game:GetService('UserInputService'),
_binding='MoonESP_'..game:GetService('HttpService'):GenerateGUID(false),Deleted=
false,_stats={Entries=0,VisibleEntries=0,DrawingObjects=0,ChamsObjects=0,
ShaderObjects=0,PooledShaders=0,ShaderPending=0,ArrowObjects=0,Connections=0,
CreatedDrawings=0,RemovedDrawings=0,PropertyWrites=0,Errors=0,LastMs=0,LastError
=''}},Renderer)local bound,bindIssue=pcall(function()self._runService:
BindToRenderStep(self._binding,settings.RenderPriority,function(dt)self:_step(dt
)end)end)if not bound then self.Deleted=true return nil,
'Render binding failed: '..tostring(bindIssue)end self:_requestShader()return
self end ESP.CreatePreview=(function()return function(ESP,window,runtime,
services,getOptions,saveLayout,parent)local input,runService=services.Input,
services.RunService local connections,bindings={},{}local palette=window:
GetThemeColors()local function create(kind,properties,owner)local object=
Instance.new(kind)for key,value in pairs(properties)do object[key]=value end
object.Parent=owner return object end local function themed(object,property,
token)object[property]=palette[token]table.insert(bindings,{object,property,
token})return object end local function connect(signal,callback)local connection
=signal:Connect(callback)table.insert(connections,connection)table.insert(
runtime.connections,connection)end local root=create('Frame',{Name=
'ESPPreviewRow',Size=UDim2.new(1,0,0,378),BackgroundTransparency=1,
BorderSizePixel=0},parent)local panel=create('Frame',{Name='ESPPreview',Size=
UDim2.fromOffset(340,378),BackgroundTransparency=1,BorderSizePixel=0},root)local
scale=create('UIScale',{Scale=1},panel)local canvas=themed(create('Frame',{Name=
'Scene',Position=UDim2.fromOffset(14,0),Size=UDim2.fromOffset(312,330),
BorderSizePixel=0,ClipsDescendants=true,ZIndex=21},panel),'BackgroundColor3',
'Group')create('UICorner',{CornerRadius=UDim.new(0,10)},canvas)themed(create(
'UIStroke',{Thickness=1},canvas),'Color','GroupBorder')local reset=themed(
create('TextButton',{Name='ResetLayout',Text='Reset Layout',Font=Enum.Font.
GothamMedium,TextSize=20,BackgroundTransparency=1,Position=UDim2.fromOffset(14,
338),Size=UDim2.fromOffset(312,36),ZIndex=21},panel),'TextColor3','Accent')local
viewport=create('ViewportFrame',{Name='R6Viewport',Size=UDim2.fromScale(1,1),
BackgroundTransparency=1,BorderSizePixel=0,Ambient=Color3.fromRGB(170,170,170),
LightColor=Color3.new(1,1,1),LightDirection=Vector3.new(-1,-1,-2),ZIndex=23},
canvas)local world=create('WorldModel',{},viewport)local origin=Vector3.new(0,
10000,0)local camera=create('Camera',{FieldOfView=36,CFrame=CFrame.lookAt(origin
+Vector3.new(0,-0.5,-12),origin+Vector3.new(0,-0.5,0))},viewport)viewport.
CurrentCamera=camera local model=create('Model',{Name='PlayerModel'},world)local
skin=Color3.fromRGB(245,205,48)local parts,baseColors={},{}local function part(
name,size,offset,color,transparency)local body=create('Part',{Name=name,Size=
size,CFrame=CFrame.new(origin+offset),Color=color,Transparency=transparency or 0
,Anchored=true,CanCollide=false,CanTouch=false,CanQuery=false,TopSurface=Enum.
SurfaceType.Smooth,BottomSurface=Enum.SurfaceType.Smooth},model)parts[name],
baseColors[body]=body,color return body end local torso=part('Torso',Vector3.
new(2,2,1),Vector3.new(),Color3.fromRGB(40,100,180))local head=part('Head',
Vector3.new(2,1,1),Vector3.new(0,1.5,0),skin)create('SpecialMesh',{MeshType=Enum
.MeshType.Head,Scale=Vector3.new(1.25,1.25,1.25)},head)create('Decal',{Texture=
'rbxasset://textures/face.png',Face=Enum.NormalId.Front},head)part('Left Arm',
Vector3.new(1,2,1),Vector3.new(-1.5,0,0),skin)part('Right Arm',Vector3.new(1,2,1
),Vector3.new(1.5,0,0),skin)part('Left Leg',Vector3.new(1,2,1),Vector3.new(-0.5,
-2,0),Color3.fromRGB(80,125,65))part('Right Leg',Vector3.new(1,2,1),Vector3.new(
0.5,-2,0),Color3.fromRGB(80,125,65))local rootPart=part('HumanoidRootPart',
Vector3.new(2,2,1),Vector3.new(),skin,1)model.PrimaryPart=rootPart local 
function joint(name,a,b,c0,c1)create('Motor6D',{Name=name,Part0=a,Part1=b,C0=
CFrame.new(c0),C1=CFrame.new(c1)},a)end joint('RootJoint',rootPart,torso,Vector3
.new(),Vector3.new())joint('Neck',torso,head,Vector3.new(0,1,0),Vector3.new(0,-
0.5,0))joint('Left Shoulder',torso,parts['Left Arm'],Vector3.new(-1,0.5,0),
Vector3.new(0.5,0.5,0))joint('Right Shoulder',torso,parts['Right Arm'],Vector3.
new(1,0.5,0),Vector3.new(-0.5,0.5,0))joint('Left Hip',torso,parts['Left Leg'],
Vector3.new(-0.5,-1,0),Vector3.new(0,1,0))joint('Right Hip',torso,parts[
'Right Leg'],Vector3.new(0.5,-1,0),Vector3.new(0,1,0))create('Humanoid',{Name=
'Humanoid',RigType=Enum.HumanoidRigType.R6,MaxHealth=100,Health=72,
DisplayDistanceType=Enum.HumanoidDisplayDistanceType.None},model)create('Tool',{
Name='Tool',RequiresHandle=false},model)local outlineView=create('ViewportFrame'
,{Name='ChamsOutline',Size=UDim2.fromScale(1,1),BackgroundTransparency=1,
BorderSizePixel=0,Ambient=Color3.new(1,1,1),LightColor=Color3.new(),
CurrentCamera=camera,ZIndex=22,Visible=false},canvas)local outlineWorld=create(
'WorldModel',{},outlineView)local outlines={}for name,body in pairs(parts)do if
name~='HumanoidRootPart'then local copy=create('Part',{Name=name,Size=body.Size,
CFrame=body.CFrame,Color=Color3.new(1,1,1),Anchored=true,CanCollide=false,
CanTouch=false,CanQuery=false},outlineWorld)if name=='Head'then create(
'SpecialMesh',{MeshType=Enum.MeshType.Head,Scale=Vector3.new(1.25,1.25,1.25)},
copy)end outlines[body]=copy end end local function shaderSelected(options)local
state=ESP.GetShaderStatus().State return options.ChamsStyle=='Shader'and state~=
'Failed'and state~='Unsupported'end local function previewOptions()local options
=table.clone(getOptions())local selected=options.ItemsSet or{}local items={}for
_,name in ipairs({'Box','Name','Weapon','Distance','Health','Skeleton','Chams'})
do if selected[name]and(name~='Chams'or shaderSelected(options))then table.
insert(items,name)end end options.Items,options.Targets,options.TracerTargets=
items,{'Enemy'},{}options.ItemsSet,options.TargetsSet,options.TracerTargetsSet,
options.LayoutOrder=nil,nil,nil,nil options.TeamCheck,options.HealthCheck,
options.LimitDistance=false,false,false return options end local renderer,issue=
ESP.newViewport(previewOptions(),viewport,camera,world)if not renderer then root
:Destroy()error(issue,0)end local entry,entryIssue=renderer:Add({Model=model,
Category='Enemy',Name='Player'})if not entry then renderer:Destroy()root:
Destroy()error(entryIssue,0)end local labels,names={},{'Name','Weapon',
'Distance','Health'}for _,name in ipairs(names)do labels[name]=create(
'TextButton',{Name=name,Text='',BackgroundTransparency=1,BorderSizePixel=0,
AutoButtonColor=false,Visible=false,ZIndex=27},canvas)end local dead,dragging,
activeInput,dragPosition local effectiveScale,lastFit,lastTheme,pending=1,nil,
window.ThemeName,false local lastStatus=ESP.GetShaderStatus().State local
controller={Renderer=renderer,Model=model,Camera=camera,Viewport=viewport,Entry=
entry}local function refresh()if dead or not runtime.alive then return end
renderer:SetOptions(previewOptions())local options=getOptions()local standard=
options.ItemsSet.Chams and not shaderSelected(options)local alpha=(1-options.
ChamsTransparency)*(1-options.Transparency)local padding=if options.ChamsGlow
then math.max(0.1,options.ChamsGlowSize*0.1)else 0.06 for body,original in
pairs(baseColors)do body.Color=if standard then original:Lerp(options.ChamsColor
,alpha)else original local outline=outlines[body]if outline then outline.Size=
body.Size+Vector3.new(padding,padding,padding)end end outlineView.Visible=
standard outlineView.ImageColor3=options.ChamsOutlineColor outlineView.
ImageTransparency=1-(1-options.ChamsOutlineTransparency)*(1-options.Transparency
)end local function hitboxes()local rects=entry:GetLabelRects()local showing=
renderer:GetStats().VisibleEntries>0 for name,button in pairs(labels)do local
rect=rects[name]local visible=showing and rect~=nil and rect.Visible if button.
Visible~=visible then button.Visible=visible end if visible then local position=
UDim2.fromOffset(rect.X/effectiveScale,rect.Y/effectiveScale)local size=UDim2.
fromOffset(math.max(8,rect.Width)/effectiveScale,math.max(8,rect.Height)/
effectiveScale)if button.Position~=position then button.Position=position end if
button.Size~=size then button.Size=size end end end end for name,button in
pairs(labels)do connect(button.InputBegan,function(event)if event.UserInputType
==Enum.UserInputType.MouseButton1 or event.UserInputType==Enum.UserInputType.
Touch then dragging,activeInput=name,event end end)end connect(input.
InputChanged,function(event)if not dragging or(event.UserInputType~=Enum.
UserInputType.MouseMovement and event~=activeInput)then return end dragPosition=
Vector2.new(event.Position.X,event.Position.Y)-renderer:GetPreviewOrigin()entry:
SetLabelPosition(dragging,dragPosition)end)connect(input.InputEnded,function(
event)if event~=activeInput and event.UserInputType~=Enum.UserInputType.
MouseButton1 then return end if dragging and dragPosition then local rects,box=
entry:GetLabelRects()local x,y=dragPosition.X,dragPosition.Y local dx=(x-(box.
Left+box.Right)/2)/math.max(1,(box.Right-box.Left)/2)local dy=(y-(box.Top+box.
Bottom)/2)/math.max(1,(box.Bottom-box.Top)/2)local side=if math.abs(dx)>math.
abs(dy)then(if dx<0 then'Left'else'Right')else(if dy<0 then'Top'else'Bottom')
local layout,ordered=getOptions().Layout,{}for _,name in ipairs(names)do if name
~=dragging and layout[name].Side==side then table.insert(ordered,name)end end
table.sort(ordered,function(a,b)return layout[a].Order<layout[b].Order end)local 
function distance(px,py)return if side=='Left'then box.Left-px elseif side==
'Right'then px-box.Right elseif side=='Top'then box.Top-py else py-box.Bottom
end local insertion=#ordered+1 for i,name in ipairs(ordered)do local rect=rects[
name]if rect and rect.Visible and distance(x,y)<distance(rect.X+rect.Width/2,
rect.Y+rect.Height/2)then insertion=i break end end table.insert(ordered,
insertion,dragging)local replacement={}for _,name in ipairs(names)do replacement
[name]=table.clone(layout[name])end for i,name in ipairs(ordered)do replacement[
name]={Side=side,Order=i}end saveLayout(replacement)end entry:SetLabelPosition(
'Name',nil)dragging,activeInput,dragPosition=nil,nil,nil refresh()end)connect(
reset.Activated,function()saveLayout(ESP.DefaultLayout())refresh()end)local 
function followWindow()local bounds=window:GetWindowBounds()local visible=bounds
~=nil and bounds.Visible if panel.Visible~=visible then panel.Visible=visible
end renderer:SetPreviewVisible(visible)if bounds then local width=root.
AbsoluteSize.X/bounds.Scale local fit=if width>0 then math.min(1,width/340)else
1 if fit~=lastFit then lastFit=fit scale.Scale=fit root.Size=UDim2.new(1,0,0,378
*fit)end effectiveScale=bounds.Scale*fit end if not visible then dragging,
activeInput,dragPosition=nil,nil,nil entry:SetLabelPosition('Name',nil)end if
window.ThemeName~=lastTheme then lastTheme=window.ThemeName palette=window:
GetThemeColors()for _,binding in ipairs(bindings)do binding[1][binding[2] ]=
palette[binding[3] ]end end local state=ESP.GetShaderStatus().State if state~=
lastStatus then lastStatus=state pending=true end if visible and pending then
pending=false refresh()end end connect(runService.RenderStepped,function()if
dead or not runtime.alive then return end followWindow()hitboxes()end)function
controller:Refresh()if dead then return end if panel.Visible then refresh()else
pending=true end end function controller:GetStats()return renderer:GetStats()end
function controller:Destroy()if dead then return end dead=true for _,connection
in ipairs(connections)do connection:Disconnect()end table.clear(connections)
renderer:Destroy()root:Destroy()end followWindow()refresh()return controller end
end)()local createSession=(function()return function(core)assert(type(core)==
'table'and type(core.new)=='function','Invalid project ESP library')local
session={library=core,createPreview=core.CreatePreview,renderers={},styles={},
observed={},connections={},alive=true}local white=Color3.new(1,1,1)local
features={'Box','Name','Distance','Health','Tracer','Weapon','Skeleton','Chams',
'Arrow'}local allowed={}for _,key in ipairs(features)do allowed[key]=true end
local aliases={Highlight='Chams',Box2D='Box',Box3D='Box',['Held Weapon']=
'Weapon'}local options={Targets={},Items={'Name','Chams','Health'},TracerTargets
={},BoxStyle='Full',BoxFilled=false,BoxColor=white,FillColor=white,
BoxTransparency=0,FillTransparency=0.8,NameColor=white,NameTransparency=0,
DistanceColor=white,DistanceTransparency=0,HealthColor=Color3.fromRGB(100,225,
125),HealthTransparency=0,WeaponColor=white,WeaponTransparency=0,TracerColor=
white,TracerTransparency=0,SkeletonColor=white,SkeletonTransparency=0,ChamsColor
=Color3.fromRGB(0,0,0),ChamsTransparency=0.7,ChamsOutlineColor=Color3.fromRGB(
255,255,255),ChamsOutlineTransparency=0,ChamsStyle='Standard',ShaderEffect=
'Pulse',ShaderIntensity=0.65,ShaderSpeed=1,ChamsGlow=false,ChamsGlowSize=1,
ArrowColor=white,ArrowTransparency=0,ArrowSize=10,ArrowRadius=55,Font=0,NameSize
=13,TextSize=13,Thickness=1,LimitDistance=true,MaxDistance=2000,TeamCheck=false,
HealthCheck=false,MinHealth=1,HealthMode='Bar',NameSource='Display Name',
TracerFrom=if game:GetService('UserInputService').MouseEnabled then'Mouse'else
'Center',Layout={Name={Side='Top',Order=1},Weapon={Side='Bottom',Order=1},
Distance={Side='Bottom',Order=2},Health={Side='Left',Order=1}}}for key,value in
pairs(defaultOptions())do if options[key]==nil then options[key]=value end end
options.TargetsSet,options.ItemsSet,options.TracerTargetsSet,options.LayoutOrder
=nil,nil,nil,nil local function selected(list)local set={}for _,key in ipairs(
list)do set[key]=true end return set end function session:GetOptions()local
result=table.clone(options)result.Layout,result.Colors=copyLayout(options.Layout
),table.clone(options.Colors)for _,key in ipairs({'Targets','Items',
'TracerTargets'})do result[key],result[key..'Set']=table.clone(options[key]),
selected(options[key])end return result end local function sameValue(a,b,depth)
if a==b then return true end if depth==0 or type(a)~='table'or type(b)~='table'
then return false end for key,value in pairs(a)do if not sameValue(value,b[key],
depth-1)then return false end end for key in pairs(b)do if a[key]==nil then
return false end end return true end function session:SetOptions(patch)if not
self.alive then return false,'ESP session is destroyed'end local validated,issue
=copyOptions(options,patch)if not validated then return false,issue end local
changed=false for key,value in pairs(patch)do if not sameValue(options[key],
value,3)then changed=true break end end if not changed then for _,style in
pairs(self.styles)do for key in pairs(patch)do if style[key]~=nil then changed=
true break end end end end if not changed then return true end for category,
renderer in pairs(self.renderers)do local combined=table.clone(patch)for key in
pairs(patch)do self.styles[category][key]=nil end local ok,issue=renderer:
SetOptions(combined)if not ok then return false,issue end end validated.
TargetsSet,validated.ItemsSet,validated.TracerTargetsSet,validated.LayoutOrder=
nil,nil,nil,nil options=validated if self.preview then self.preview:Refresh()end
return true end function session:TrackStyle(category,color,alpha,distance)local
old=self.observed[category]if old and old[1]==color and old[2]==alpha and old[3]
==distance then return end self.observed[category]={color,alpha,distance}local
patch=self.styles[category]or{}self.styles[category]=patch if not old or old[1]
~=color then patch.NameColor,patch.DistanceColor,patch.TracerColor,patch.
ChamsColor,patch.ChamsOutlineColor=color,color,color,color,color end if not old
or old[2]~=alpha then local transparency=1-math.clamp(alpha or 1,0,1)patch.
Transparency=transparency end if distance and(not old or old[3]~=distance)then
patch.MaxDistance=math.max(1,distance)end local renderer=self.renderers[category
]if renderer then renderer:SetOptions(patch)end end function session:Load()if
not self.alive then error('ESP session is destroyed',0)end if self.core then
return self end local core=self.library assert(type(core)=='table'and type(core.
new)=='function','Invalid project ESP library')if not self.alive then error(
'ESP session is destroyed',0)end self.core=core if self.adapters then self.
adapters(core)end if self.mountPreview then self.mountPreview()end return self
end function session:Add(settings)if not self.alive or not self.core then return
nil,'ESP is unavailable'end local category=settings.Category if not table.find(
options.Targets,category)then return nil,'Category is not enabled'end local
styleKey=settings.StyleKey or category local renderer=self.renderers[styleKey]if
not renderer then local initial=table.clone(options)self.styles[styleKey]=self.
styles[styleKey]or{}for key,value in pairs(self.styles[styleKey])do initial[key]
=value end local issue renderer,issue=self.core.new(initial)if not renderer then
return nil,issue end self.renderers[styleKey]=renderer end return renderer:Add(
settings)end function session:Clear()for _,renderer in pairs(self.renderers)do
renderer:Clear()end end function session:Destroy()if not self.alive then return
end self.alive,self.Deleted=false,true if self.preview then self.preview:
Destroy()end for _,connection in ipairs(self.connections)do connection:
Disconnect()end for _,renderer in pairs(self.renderers)do renderer:Destroy()end
table.clear(self.connections)table.clear(self.renderers)end function session:
BindSelection(config,key)if self.filters then config.parent=self.filters end
self:SetOptions({[key]=table.clone(config.default or{})})local callback=config.
callback config.callback=function(value)if not self.alive then return end self:
SetOptions({[key]=value})if callback then callback(value)end end return config
end function session:_createItems(window,config)local parent,prefix=config.
parent,config.flag local function flag(key)return config.fieldFlags and config.
fieldFlags[key]or prefix..'_'..key end self._uiWindow=window local
onShaderStatus=options.OnShaderStatus or function()if self.alive and not self.
_shaderNotified then self._shaderNotified=true window:Notify({message=
'Shader unavailable; using Standard Chams.'})end end local previewGroup=config.
previewGroup or if config.previewParent then window:CreateGroup({parent=config.
previewParent,title='ESP Preview'})else nil if config.initial then self:
SetOptions(config.initial)end local controls,extras={},{}self.controls=controls
local building,pending=true,nil local function normalize(list)local result,seen=
{},{}for _,key in ipairs(list)do key=aliases[key]or key if not seen[key]then
seen[key]=true table.insert(result,key)end end return result end for _,key in
ipairs(config.options or{})do if not allowed[key]and not aliases[key]then table.
insert(extras,key)end end local initial=normalize(config.default or options.
Items)local archiveOptions=table.clone(config.options or{})for _,key in ipairs(
features)do if not table.find(archiveOptions,key)then table.insert(
archiveOptions,key)end end local archive local function publish(values,
fromArchive)if not self.alive then return end if building then pending=values
return end if fromArchive and table.find(values,'Box3D')and not table.find(
values,'Box2D')then controls.BoxStyle:Set('3D',true)end values=normalize(values)
local set,items=selected(values),{}for _,key in ipairs(features)do if set[key]
then table.insert(items,key)end if fromArchive then controls[key]:Set(set[key]==
true,false)end end for _,key in ipairs(extras)do if fromArchive then controls[
key]:Set(set[key]==true,false)end end if not fromArchive then archive:Set(values
,false)end self:SetOptions({Items=items})if config.callback then config.
callback(values)end end archive=window:CreateDropdown({parent=parent,text=
'ESP Items',flag=prefix,options=archiveOptions,default=config.default or options
.Items,multiple=true,persist=config.archive~=false,callback=function(value)
publish(value,true)end})archive.Row.Visible=false local function selections()if
building then return end local values={}for _,key in ipairs(features)do if
controls[key].Value then table.insert(values,key)end end for _,key in ipairs(
extras)do if controls[key].Value then table.insert(values,key)end end publish(
values,false)end local function updateStyle()local shader=options.ChamsStyle==
'Shader'for _,key in ipairs({'ShaderEffect','ShaderIntensity','ShaderSpeed'})do
if controls[key]then controls[key].Row.Visible=shader end end for _,key in
ipairs({'ChamsGlow','ChamsGlowSize'})do if controls[key]then controls[key].Row.
Visible=not shader end end end local function apply(patch)self:SetOptions(patch)
updateStyle()end local function dropdown(container,text,key,values)controls[key]
=window:CreateDropdown({parent=container,text=text,flag=flag(key),options=values
,default=options[key],callback=function(value)apply({[key]=value})end})end local 
function slider(container,text,key,low,high,step)controls[key]=window:
CreateSlider({parent=container,text=text,flag=flag(key),min=low,max=high,step=
step or 1,default=options[key],callback=function(value)apply({[key]=value})end})
end local function toggle(container,text,key,extra)controls[key]=window:
CreateToggle({parent=container,text=text,flag=flag(key),default=options[key],
callback=function(value)apply({[key]=value})end,options=extra})end local 
function channel(key,text,colorKey,alphaKey)return{id=key,text=text,flag=flag(
colorKey),default=options[colorKey],transparency=options[alphaKey],callback=
function(color,alpha)apply({[colorKey]=color,[alphaKey]=alpha})end}end for _,key
in ipairs(features)do local colors={colors={channel('Main',if key=='Chams'then
'Visible'else'Main',key..'Color',key..'Transparency')}}if key=='Box'then table.
insert(colors.colors,channel('Filled','Filled','FillColor','FillTransparency'))
end if key=='Chams'then table.insert(colors.colors,channel('Outline','Occluded',
'ChamsOutlineColor','ChamsOutlineTransparency'))end local extra if key=='Box'
then extra=function(container)dropdown(container,'Box Style','BoxStyle',{
'Cormers','Full','3D','Rounded','Glow'})toggle(container,'Box Filled',
'BoxFilled')end elseif key=='Name'then extra=function(container)dropdown(
container,'Name Source','NameSource',{'Display Name','Model Name'})end elseif
key=='Health'then extra=function(container)dropdown(container,'Health Mode',
'HealthMode',{'Bar','Text'})end elseif key=='Tracer'then extra=function(
container)dropdown(container,'Snapline Start','TracerFrom',{'Mouse','Center',
'Top','Bottom','TopLeft','Left','BottomLeft','TopRight','Right','BottomRight'})
end elseif key=='Chams'then extra=function(container)dropdown(container,'Style',
'ChamsStyle',{'Standard','Shader'})dropdown(container,'Effect','ShaderEffect',{
'Solid','Pulse','Scanline'})slider(container,'Intensity','ShaderIntensity',0,2,
0.05)slider(container,'Speed','ShaderSpeed',0,5,0.05)toggle(container,
'Chams Glow','ChamsGlow')slider(container,'Glow Size','ChamsGlowSize',1,5,0.05)
end elseif key=='Arrow'then extra=function(container)slider(container,
'Arrow Size','ArrowSize',5,20)slider(container,'Arrow Radius','ArrowRadius',1,
100)end end controls[key]=window:CreateToggle({parent=parent,text=if key==
'Tracer'then'Snap Line'else key,flag=flag('Item_'..key),default=table.find(
initial,key)~=nil,callback=selections,colorpicker=if config.singleColors and#
colors.colors==1 then colors.colors[1]else colors,options=extra})end controls.
Font=window:CreateDropdown({parent=parent,text='Drawing Font',flag=flag('Font'),
options={'UI','System','Plex','Monospace'},default=({[0]='UI',[1]='System',[2]=
'Plex',[3]='Monospace'})[options.Font],callback=function(value)apply({Font=({UI=
0,System=1,Plex=2,Monospace=3})[value]})end})for _,key in ipairs(extras)do
controls[key]=window:CreateToggle({parent=parent,text=key,flag=flag('Item_'..key
),default=table.find(initial,key)~=nil,callback=selections})end slider(config.
sizeParent or parent,'Name Size','NameSize',8,24)slider(config.sizeParent or
parent,'Text Size','TextSize',8,24)slider(config.sizeParent or parent,
'Line Thickness','Thickness',1,5)updateStyle()local filters=config.filterGroup
or if config.filterParent then window:CreateGroup({parent=config.filterParent,
title='ESP FILTERS'})else parent self.filters=filters toggle(filters,
'Limit Distance','LimitDistance',function(container)slider(container,
'Max Distance','MaxDistance',1,10000)end)toggle(filters,'Team Check','TeamCheck'
)toggle(filters,'Health Check','HealthCheck',function(container)slider(container
,'Min Health %','MinHealth',1,100)end)self.mountPreview=function()if self.
preview or not self.alive or not self.core or not previewGroup then return end
local http=game:GetService('HttpService')local layoutControl=window:CreateInput(
{parent=config.layoutParent or previewGroup,text='Saved Label Layout',flag=flag(
'LabelLayout_v1'),default=http:JSONEncode(options.Layout),maxLength=2048,
callback=function(value)local ok,layout=pcall(http.JSONDecode,http,value)if ok
then apply({Layout=layout})end end})layoutControl.Row.Visible=false self.preview
=self:Group(window,previewGroup):ESPPreview({runtime=self,services={Input=game:
GetService('UserInputService'),RunService=game:GetService('RunService'),Http=
http,Text=game:GetService('TextService')},getOptions=function()return self:
GetOptions()end,saveLayout=function(layout)apply({Layout=layout})layoutControl:
Set(http:JSONEncode(layout),false)end})end table.insert(self.connections,window.
Gui.Destroying:Connect(function()self:Destroy()end))building=false if config.
archive==false then selections()else publish(pending or archive.Value,true)end
self:SetOptions({OnShaderStatus=onShaderStatus})if self.core then self.
mountPreview()end self.archive=archive archive.Controller=self return archive
end function session:Attach(library)if not self.alive or self.renderer then
return end self.library=library or core self:Load()local initial=self:
GetOptions()initial.ItemsSet,initial.TargetsSet,initial.TracerTargetsSet=nil,nil
,nil local renderer,issue=self.library.new(initial)assert(renderer,issue)self.
renderer,self.renderers.Default=renderer,renderer self.styles.Default={}end
function session:Group(window,parent)return core.Group(window,parent,self)end
function session:CreateItems(window,config)return self:Group(window,config.
parent):ESP(config)end return session end end)()function ESP.newSession(initial)
local session=createSession(ESP)if initial then local patch=table.clone(initial)
for _,key in ipairs({'ItemsSet','TargetsSet','TracerTargetsSet','LayoutOrder'})
do patch[key]=nil end local ok,issue=session:SetOptions(patch)assert(ok,issue)
end return session end local Group={}Group.__index=Group function ESP.Group(
window,parent,session)assert(type(window)=='table'and type(window.CreateGroup)==
'function','A Moon window is required')local body=parent if type(parent)==
'table'and parent.title then body=window:CreateGroup(parent)end return
setmetatable({Window=window,Body=body,Session=session},Group)end function Group:
ESP(config)config=table.clone(config or{})if self.Session and self.Session.
archive then return self.Session.archive end config.parent=config.parent or self
.Body assert(config.parent and type(config.flag)=='string',
'ESP requires a group and a stable flag prefix')local session=self.Session or
config.session if not session then local renderer=assert(config.renderer,
'ESP requires a session or renderer')session=ESP.newSession(renderer:GetOptions(
))session.core,session.renderer,session.renderers.Default=ESP,renderer,renderer
session.styles.Default={}local setOptions=session.SetOptions function session:
SetOptions(patch)local ok,issue=setOptions(self,patch)if ok and config.onChanged
then config.onChanged(patch)end return ok,issue end end self.Body,self.Session=
config.parent,session session:_createItems(self.Window,config)return session.
archive end function Group:ESPPreview(config)config=config or{}local session=
self.Session or config.session local owner=session or config.renderer local
runtime=config.runtime or session or{alive=true,connections={}}local getOptions=
config.getOptions or(owner and function()return owner:GetOptions()end)assert(
getOptions,'ESPPreview requires a session, renderer or options callback')local
services=config.services or{Input=game:GetService('UserInputService'),RunService
=game:GetService('RunService'),Text=game:GetService('TextService'),Http=game:
GetService('HttpService')}local parent=config.parent or self.Body local
layoutControl local saveLayout=config.saveLayout if not saveLayout then assert(
owner and type(config.flag)=='string',
'Standalone ESPPreview requires a stable layout flag')local http=game:
GetService('HttpService')layoutControl=self.Window:CreateInput({parent=parent,
text='Saved Label Layout',flag=config.flag,default=http:JSONEncode(getOptions().
Layout),maxLength=2048,callback=function(value)local ok,layout=pcall(http.
JSONDecode,http,value)if ok and runtime.alive then owner:SetOptions({Layout=
layout})if self.Preview then self.Preview:Refresh()end end end})layoutControl.
Row.Visible=false saveLayout=function(layout)owner:SetOptions({Layout=layout})
layoutControl:Set(http:JSONEncode(layout),false)end end local controller=ESP.
CreatePreview(ESP,self.Window,runtime,services,getOptions,saveLayout,parent)
local destroy=controller.Destroy local connection function controller:Destroy()
if connection then connection:Disconnect()connection=nil end destroy(self)end
connection=self.Window.Gui.Destroying:Connect(function()controller:Destroy()end)
self.Preview=controller return controller end ESP.GroupControls=true return ESP