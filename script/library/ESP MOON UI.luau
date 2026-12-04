-- Luau / Moon ESP test panel / Roblox client with Drawing and gethui.
-- Built by Olivia — https://discord.gg/ojailbreaks
local ESP = (function()
	-- ESP_CORE_BEGIN
-- Luau / Moon ESP / Roblox client with Drawing API.
-- Built by Olivia — https://discord.gg/ojailbreaks
-- Layout and reuse reference: constant pf.lua, Constant.cc, developed by axure.
-- Independent implementation: no PF module discovery, hooks, or game mutation.

local ESP = {}
local Renderer = {}
Renderer.__index = Renderer
local Entry = {}
Entry.__index = Entry

local ITEMS = { Box = true, Name = true, Distance = true, Health = true, Weapon = true,
	Skeleton = true, Chams = true, Arrow = true, Tracer = true }
local DEFAULT_ITEMS = { "Box", "Name", "Distance", "Health", "Weapon", "Skeleton", "Arrow" }
local EDGES = { {1,2}, {3,4}, {5,6}, {7,8}, {1,3}, {2,4}, {5,7}, {6,8}, {1,5}, {2,6}, {3,7}, {4,8} }
local CORNERS = { {-1,-1,-1}, {1,-1,-1}, {-1,1,-1}, {1,1,-1}, {-1,-1,1}, {1,-1,1}, {-1,1,1}, {1,1,1} }
local IDENTITY_FRAME = CFrame.new()
local HEAD_FRAME = CFrame.Angles(math.pi / 2, 0, 0)
local NUMBERS = {
	MaxDistance = {1, 100000}, NameSize = {8, 24}, TextSize = {8, 24}, Font = {0, 3},
	Thickness = {1, 5}, Transparency = {0, 1}, ChamsTransparency = {0, 1},
	ChamsOutlineTransparency = {0, 1}, ChamsGlowSize = {1, 5}, ArrowSize = {5, 20}, ArrowRadius = {1, 100},
	ArrowTransparency = {0, 1}, SkeletonTransparency = {0, 1},
	StateRate = {1, 60}, HealthSmoothing = {0, 40}, MinHealth = {1, 100},
	FillTransparency = {0, 1}, BoxTransparency = {0, 1}, NameTransparency = {0, 1},
	DistanceTransparency = {0, 1}, HealthTransparency = {0, 1}, TracerTransparency = {0, 1},
}
local STYLES = { Cormers = true, Full = true, ["3D"] = true, Rounded = true, Glow = true }
local STARTS = { Mouse = true, Center = true, Top = true, Bottom = true, TopLeft = true,
	Left = true, BottomLeft = true, TopRight = true, Right = true, BottomRight = true }
local LABELS = { "Name", "Weapon", "Distance", "Health" }
local SIDES = { Top = true, Bottom = true, Left = true, Right = true }
local DEFAULT_LAYOUT = {
	Name = { Side = "Top", Order = 1 }, Weapon = { Side = "Bottom", Order = 1 },
	Distance = { Side = "Bottom", Order = 2 }, Health = { Side = "Left", Order = 1 },
}

local function copyLayout(layout)
	if type(layout) ~= "table" then return nil end
	local result = {}
	for _, name in ipairs(LABELS) do
		local value = layout[name]
		if type(value) ~= "table" or not SIDES[value.Side] or type(value.Order) ~= "number"
			or value.Order ~= math.floor(value.Order) or value.Order < 1 or value.Order > 4 then return nil end
		result[name] = { Side = value.Side, Order = value.Order }
	end
	return result
end

local function layoutOrder(layout)
	local result = table.clone(LABELS)
	table.sort(result, function(a, b)
		local x, y = layout[a], layout[b]
		return x.Order < y.Order or (x.Order == y.Order and a < b)
	end)
	return result
end

-- Shared by the real renderer and the draggable preview. Rectangles are caller-owned.
function ESP.LayoutLabels(box, sizes, layout, result, order)
	local top, bottom, left, right = box.Top - 3, box.Bottom + 3, box.Left - 3, box.Right + 3
	for _, name in ipairs(order or layoutOrder(layout)) do
		local size, placement = sizes[name], layout[name]
		local rect = result[name]
		if not rect then rect = {}; result[name] = rect end
		rect.Visible = size ~= nil and size.X > 0 and size.Y > 0
		if not rect.Visible then continue end
		local width, height = size.X, size.Y
		local x, y
		if placement.Side == "Top" then
			x, y = (box.Left + box.Right - width) / 2, top - height
			top = y - 3
		elseif placement.Side == "Bottom" then
			x, y = (box.Left + box.Right - width) / 2, bottom
			bottom += height + 3
		elseif placement.Side == "Left" then
			x, y = left - width, (box.Top + box.Bottom - height) / 2
			left = x - 3
		else
			x, y = right, (box.Top + box.Bottom - height) / 2
			right += width + 3
		end
		rect.X, rect.Y, rect.Width, rect.Height = x, y, width, height
	end
	return result
end

function ESP.DefaultLayout()
	return copyLayout(DEFAULT_LAYOUT)
end

local function finite(value)
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

local function vectorFinite(value)
	return value ~= nil and finite(value.X) and finite(value.Y) and finite(value.Z)
end

local function colorValid(value)
	return typeof(value) == "Color3" and finite(value.R) and finite(value.G) and finite(value.B)
		and value.R >= 0 and value.R <= 1 and value.G >= 0 and value.G <= 1 and value.B >= 0 and value.B <= 1
end

local function names(value, allowed)
	if type(value) ~= "table" or #value > 64 then return nil end
	local array, set = {}, {}
	local count = 0
	for key, name in pairs(value) do
		count += 1
		if type(key) ~= "number" or key % 1 ~= 0 or key < 1 or key > #value
			or type(name) ~= "string" or name == "" or #name > 64 or (allowed and not allowed[name]) then
			return nil
		end
	end
	if count ~= #value then return nil end
	for _, name in ipairs(value) do
		if not set[name] then set[name] = true; table.insert(array, name) end
	end
	return array, set
end

local function copyOptions(previous, patch)
	if type(patch) ~= "table" then return nil, "Options must be a table" end
	local result = table.clone(previous)
	result.Colors = table.clone(previous.Colors)
	for key, value in pairs(patch) do
		if type(key) ~= "string" then return nil, "Option names must be strings" end
		if NUMBERS[key] then
			local limits = NUMBERS[key]
			if not finite(value) or value < limits[1] or value > limits[2]
				or (key == "Font" and value % 1 ~= 0) then
				return nil, "Invalid numeric option: " .. key
			end
			result[key] = value
		elseif key == "Targets" or key == "Items" or key == "TracerTargets" then
			local array, set = names(value, if key == "Items" then ITEMS else nil)
			if not array then return nil, "Invalid selection: " .. key end
			result[key], result[key .. "Set"] = array, set
		elseif key == "Colors" then
			if type(value) ~= "table" then return nil, "Colors must be a table" end
			for category, color in pairs(value) do
				if type(category) ~= "string" or #category > 64 or not colorValid(color) then
					return nil, "Invalid category color"
				end
				result.Colors[category] = color
			end
		elseif key == "TracerFrom" then
			if not STARTS[value] then
				return nil, "Invalid TracerFrom"
			end
			result[key] = value
		elseif key == "BoxStyle" then
			if not STYLES[value] then return nil, "Invalid BoxStyle" end
			result[key] = value
		elseif key == "HealthMode" then
			if value ~= "Bar" and value ~= "Text" then return nil, "Invalid HealthMode" end
			result[key] = value
		elseif key == "NameSource" then
			if value ~= "Display Name" and value ~= "Model Name" then return nil, "Invalid NameSource" end
			result[key] = value
		elseif key == "BoxFilled" or key == "LimitDistance" or key == "TeamCheck" or key == "HealthCheck" or key == "ChamsGlow" then
			if type(value) ~= "boolean" then return nil, "Invalid boolean option: " .. key end
			result[key] = value
		elseif key == "Layout" then
			local layout = copyLayout(value)
			if not layout then return nil, "Invalid label layout" end
			result.Layout, result.LayoutOrder = layout, layoutOrder(layout)
		elseif key:match("Color$") then
			if previous[key] == nil or not colorValid(value) then return nil, "Invalid component color: " .. key end
			result[key] = value
		else
			return nil, "Unknown option: " .. tostring(key)
		end
	end
	return result
end

local function defaultOptions()
	local result = {
		MaxDistance = 2000, NameSize = 14, TextSize = 14, Font = 0, Thickness = 1, Transparency = 0,
		ChamsColor = Color3.new(1, 1, 1), ChamsTransparency = 0.61,
		ChamsOutlineColor = Color3.new(), ChamsOutlineTransparency = 0.21, ChamsGlow = false, ChamsGlowSize = 1,
		SkeletonColor = Color3.new(1, 1, 1), SkeletonTransparency = 0,
		ArrowColor = Color3.new(1, 1, 1), ArrowTransparency = 0,
		ArrowSize = 10, ArrowRadius = 55, StateRate = 10, HealthSmoothing = 12, TracerFrom = "Bottom",
		BoxStyle = "Full", BoxFilled = false, NameSource = "Display Name", HealthMode = "Bar",
		LimitDistance = true, TeamCheck = false, HealthCheck = false, MinHealth = 1,
		FillColor = Color3.new(1, 1, 1), FillTransparency = 0.8,
		BoxColor = Color3.new(1, 1, 1), BoxTransparency = 0,
		NameColor = Color3.new(1, 1, 1), NameTransparency = 0,
		DistanceColor = Color3.new(1, 1, 1), DistanceTransparency = 0,
		HealthColor = Color3.fromRGB(100, 225, 125), HealthTransparency = 0,
		TracerColor = Color3.new(1, 1, 1), TracerTransparency = 0,
		Layout = copyLayout(DEFAULT_LAYOUT), LayoutOrder = layoutOrder(DEFAULT_LAYOUT),
		Colors = { Enemy = Color3.fromRGB(239, 110, 130), Team = Color3.fromRGB(100, 185, 245),
			Neutral = Color3.fromRGB(240, 210, 120), Default = Color3.fromRGB(137, 211, 235) },
	}
	result.Targets, result.TargetsSet = names({ "Enemy", "Neutral" })
	result.Items, result.ItemsSet = names(DEFAULT_ITEMS, ITEMS)
	result.TracerTargets, result.TracerTargetsSet = names({})
	return result
end

local function readable(value)
	if value == nil then return "" end
	local text = tostring(value):gsub("[%c]", " ")
	if #text > 16384 or utf8.len(text) == nil then return "" end
	local boundary = utf8.offset(text, 65)
	return if boundary then text:sub(1, boundary - 1) else text
end

local function validModel(model)
	return typeof(model) == "Instance" and (model:IsA("Model") or model:IsA("BasePart"))
end

local function validPlayer(player)
	return typeof(player) == "Instance" and player:IsA("Player")
end

-- Override these functions with dot syntax; dispatch always supplies one Player.
-- The optional second result selects a game-specific body for bounds/rig/chams.
function ESP.GetPosition(player)
	if not validPlayer(player) then return nil end
	local model = player.Character
	if not model then return nil end
	local root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart
	return if root and root:IsA("BasePart") then root.CFrame else nil, model
end

-- true = teammate, false = opponent, nil = no team information.
function ESP.TeamCheck(player)
	if not validPlayer(player) then return nil end
	local localPlayer = game:GetService("Players").LocalPlayer
	if not localPlayer or player.Neutral or localPlayer.Neutral or not player.Team or not localPlayer.Team then return nil end
	return player.Team == localPlayer.Team
end

function ESP.GetHealth(player)
	if not validPlayer(player) or not player.Character then return nil end
	local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then return humanoid.Health, humanoid.MaxHealth end
	return nil
end

function ESP.GetWeapon(player)
	if not validPlayer(player) or not player.Character then return nil end
	local tool = player.Character:FindFirstChildOfClass("Tool")
	return if tool then tool.Name else nil
end

local function removeDrawing(object)
	local remove = object.Remove or object.Destroy
	if type(remove) == "function" then remove(object) end
end

function Renderer:_error(issue)
	self._stats.Errors += 1
	self._stats.LastError = tostring(issue)
end

function Renderer:_set(record, key, value)
	if record.Values[key] ~= value then
		record.Object[key] = value
		record.Values[key] = value
		self._stats.PropertyWrites += 1
	end
end

function Entry:_object(key, kind)
	local record = self._objects[key]
	if record then return record end
	local owner = self._owner
	local object = owner._drawing.new(kind)
	-- Register ownership before assigning properties, so partial creation is reclaimable.
	record = { Object = object, Values = {}, Frame = -1 }
	self._objects[key] = record
	owner._stats.DrawingObjects += 1
	owner._stats.CreatedDrawings += 1
	owner:_set(record, "Visible", false)
	owner:_set(record, "ZIndex", if kind == "Text" then 4 else 2)
	return record
end

function Entry:_show(record, color, opacity)
	local owner = self._owner
	record.Frame = owner._frame
	owner:_set(record, "Color", color)
	owner:_set(record, "Transparency", (1 - owner._options.Transparency) * (opacity or 1))
	owner:_set(record, "Visible", true)
end

function Entry:_line(key, x0, y0, x1, y1, color, thickness, opacity)
	local owner = self._owner
	local width, height = owner._width, owner._height
	local dx, dy = x1 - x0, y1 - y0
	local low, high = 0, 1
	-- Liang–Barsky clipping avoids huge Drawing coordinates at screen edges.
	for axis = 1, 4 do
		local p, q
		if axis == 1 then p, q = -dx, x0
		elseif axis == 2 then p, q = dx, width - x0
		elseif axis == 3 then p, q = -dy, y0
		else p, q = dy, height - y0 end
		if p == 0 then
			if q < 0 then return end
		else
			local ratio = q / p
			if p < 0 then low = math.max(low, ratio) else high = math.min(high, ratio) end
			if low > high then return end
		end
	end
	local line = self:_object(key, "Line")
	owner:_set(line, "From", Vector2.new(x0 + dx * low, y0 + dy * low))
	owner:_set(line, "To", Vector2.new(x0 + dx * high, y0 + dy * high))
	owner:_set(line, "Thickness", thickness or owner._options.Thickness)
	self:_show(line, color, opacity)
end

function Entry:_square(key, x, y, width, height, color, filled, opacity, thickness)
	if width <= 0 or height <= 0 then return end
	local owner = self._owner
	local square = self:_object(key, "Square")
	owner:_set(square, "Position", Vector2.new(x, y))
	owner:_set(square, "Size", Vector2.new(width, height))
	owner:_set(square, "Filled", filled)
	owner:_set(square, "Thickness", thickness or owner._options.Thickness)
	self:_show(square, color, opacity)
end

function Entry:_text(key, value, x, y, color, size, opacity)
	if value == "" then return end
	local owner = self._owner
	local label = self:_object(key, "Text")
	owner:_set(label, "Text", value)
	owner:_set(label, "Size", size)
	owner:_set(label, "Font", owner._options.Font)
	owner:_set(label, "Center", true)
	owner:_set(label, "Outline", true)
	owner:_set(label, "OutlineColor", Color3.new(0, 0, 0))
	local bounds = label.Object.TextBounds
	local half = if bounds and finite(bounds.X) then math.min(bounds.X / 2, owner._width / 2) else 0
	owner:_set(label, "Position", Vector2.new(math.clamp(x, half, owner._width - half),
		math.clamp(y, 0, math.max(0, owner._height - size - 2))))
	self:_show(label, color, opacity)
end

function Entry:_finish()
	local owner = self._owner
	for _, record in pairs(self._objects) do
		if record.Frame ~= owner._frame then owner:_set(record, "Visible", false) end
	end
	for _, layers in pairs(self._chamParts or {}) do
		for _, record in ipairs(layers) do
			if record.Frame ~= owner._frame then owner:_set(record, "Visible", false) end
		end
	end
	if self._arrowLabel and self._arrowLabel.Frame ~= owner._frame then owner:_set(self._arrowLabel, "Visible", false) end
end

function Entry:_hide()
	for _, record in pairs(self._objects) do self._owner:_set(record, "Visible", false) end
	for _, layers in pairs(self._chamParts or {}) do
		for _, record in ipairs(layers) do self._owner:_set(record, "Visible", false) end
	end
	if self._arrowLabel then self._owner:_set(self._arrowLabel, "Visible", false) end
end

function Entry:_releaseChams()
	for part, layers in pairs(self._chamParts or {}) do
		for _, record in ipairs(layers) do record.Object:Destroy(); self._owner._stats.ChamsObjects -= 1 end
		self._chamParts[part] = nil
	end
end

function Entry:_releaseGraphics()
	local owner = self._owner
	for key, record in pairs(self._objects) do
		local ok, issue = pcall(removeDrawing, record.Object)
		if not ok then owner:_error(issue) end
		owner._stats.DrawingObjects -= 1
		owner._stats.RemovedDrawings += 1
		self._objects[key] = nil
	end
	self:_releaseChams()
	if self._arrowLabel then
		self._arrowLabel.Object:Destroy(); self._arrowLabel = nil; owner._stats.ArrowObjects -= 1
	end
end

function Entry:_disconnect()
	for _, connection in ipairs(self._connections) do
		connection:Disconnect()
		self._owner._stats.Connections -= 1
	end
	table.clear(self._connections)
end

function Entry:_connect(signal, callback)
	local connection = signal:Connect(callback)
	table.insert(self._connections, connection)
	self._owner._stats.Connections += 1
end

local function bodyPart(part, model)
	local ancestor = part.Parent
	while ancestor and ancestor ~= model do
		if ancestor:IsA("Accessory") or ancestor:IsA("Tool") then return false end
		ancestor = ancestor.Parent
	end
	return true
end

function Entry:_structure()
	self:_releaseChams()
	local model = self.Model
	table.clear(self._parts)
	table.clear(self._partSet)
	table.clear(self._bones)
	self._humanoid, self._tool = nil, nil
	if model:IsA("BasePart") then
		self._root = model
		self._parts[1], self._partSet[model] = model, true
	else
		local descendants = model:GetDescendants()
		for _, descendant in ipairs(descendants) do
			if descendant:IsA("BasePart") and bodyPart(descendant, model) then
				table.insert(self._parts, descendant)
				self._partSet[descendant] = true
			elseif descendant:IsA("Humanoid") and not self._humanoid then
				self._humanoid = descendant
			elseif descendant:IsA("Tool") and descendant.Parent == model then
				self._tool = descendant
			end
		end
		self._root = model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart or self._parts[1]
		if self._root and not self._partSet[self._root] then self._root = self._parts[1] end
		for _, descendant in ipairs(descendants) do
			if descendant:IsA("Motor6D") and self._partSet[descendant.Part0] and self._partSet[descendant.Part1] then
				table.insert(self._bones, { A = descendant.Part0, B = descendant.Part1, Key = "Skeleton:" .. (#self._bones + 1) })
			end
		end
	end
	self._dirty = false
	self._poseAt = -math.huge
end

function Entry:_bodyPartValid(part)
	if not part.Parent then return false end
	if not self._humanoid then return true end
	return vectorFinite(part.Position) and part.Size.Magnitude <= self._bodySizeLimit
		and (part.Position - self._root.Position).Magnitude <= self._bodyReach
end

function Entry:_bounds()
	local root = self._root
	if not root or not root.Parent then return false end
	local rootFrame = root.CFrame
	-- Scale from the median limb size, so a detached or oversized limb
	-- cannot expand its own acceptance radius. Generic non-rig models are unaffected.
	if self._humanoid then
		local dimensions = self._dimensions or {}; self._dimensions = dimensions
		table.clear(dimensions)
		for _, part in ipairs(self._parts) do
			if part.Parent and vectorFinite(part.Size) then table.insert(dimensions, part.Size.Magnitude) end
		end
		table.sort(dimensions)
		local median = dimensions[math.max(1, math.ceil(#dimensions / 2))] or root.Size.Magnitude
		self._bodyReach = math.max(root.Size.Magnitude * 3, median * 4)
		self._bodySizeLimit = math.max(root.Size.Magnitude * 2, median * 4)
	end
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	for _, part in ipairs(self._parts) do
		if self:_bodyPartValid(part) then
			local half = part.Size * 0.5
			for _, sign in ipairs(CORNERS) do
				local point = rootFrame:PointToObjectSpace(part.CFrame:PointToWorldSpace(
					Vector3.new(half.X * sign[1], half.Y * sign[2], half.Z * sign[3])))
				if not vectorFinite(point) then return false end
				minX, minY, minZ = math.min(minX, point.X), math.min(minY, point.Y), math.min(minZ, point.Z)
				maxX, maxY, maxZ = math.max(maxX, point.X), math.max(maxY, point.Y), math.max(maxZ, point.Z)
			end
		end
	end
	if minX == math.huge then return false end
	self._center = Vector3.new((minX + maxX) / 2, (minY + maxY) / 2, (minZ + maxZ) / 2)
	self._radius = Vector3.new(maxX - minX, maxY - minY, maxZ - minZ).Magnitude / 2
	for index, sign in ipairs(CORNERS) do
		self._corners[index] = Vector3.new(if sign[1] < 0 then minX else maxX,
			if sign[2] < 0 then minY else maxY, if sign[3] < 0 then minZ else maxZ)
	end
	return finite(self._radius)
end

function Entry:_refresh(now)
	if self._dirty then self:_structure() end
	local data
	if self.GetData then
		data = self.GetData(self.Model, self)
		if self.Deleted then return end
		if data ~= nil and type(data) ~= "table" then error("GetData must return a table or nil", 0) end
	end
	local humanoid = self._humanoid
	local health, maximum, weapon
	if self.Player then
		health, maximum = ESP.GetHealth(self.Player)
		weapon = ESP.GetWeapon(self.Player)
		self._teammate = ESP.TeamCheck(self.Player) == true
	else
		health, maximum = if humanoid then humanoid.Health else nil, if humanoid then humanoid.MaxHealth else nil
		weapon = if self._tool then self._tool.Name else nil
		self._teammate = self.Category == "Team"
	end
	if self.Deleted then return end
	if data and data.Health ~= nil then health = data.Health end
	if data and data.MaxHealth ~= nil then maximum = data.MaxHealth end
	self._healthValid = finite(health) and finite(maximum) and maximum > 0
	self._health = if self._healthValid then math.clamp(health, 0, maximum) else 0
	self._healthRatio = if self._healthValid then self._health / maximum else 0
	self._alive = if data and data.Alive ~= nil then data.Alive == true else not (finite(health) and health <= 0)
	self._name = readable(if data and data.Name ~= nil then data.Name else (self.Name or self.Model.Name))
	self._weapon = readable(if data and data.Weapon ~= nil then data.Weapon else weapon)
	self._modelName = readable(self.Model.Name)
	self._displayName = readable(if data and data.DisplayName ~= nil then data.DisplayName
		else (if self.Player then self.Player.DisplayName else self._name))
	self._boundsValid = self:_bounds()
	self._refreshAt = now + 1 / self._owner._options.StateRate
end

function Entry:SetModel(model)
	if self.Deleted then return false, "Entry is destroyed" end
	if not validModel(model) then return false, "Model must be a Model or BasePart" end
	local other = self._owner._models[model]
	if other and other ~= self then return false, "Model is already registered" end
	self:_hide()
	self:_disconnect()
	if self.Model then self._owner._models[self.Model] = nil end
	self.Model = model
	self._owner._models[model] = self
	self._dirty, self._boundsValid, self._refreshAt, self._displayHealth = true, false, -math.huge, nil
	self:_connect(model.DescendantAdded, function() self._dirty = true end)
	self:_connect(model.DescendantRemoving, function() self._dirty = true end)
	self:_connect(model.AncestryChanged, function()
		if not model:IsDescendantOf(self._owner._workspace) then self:_hide() end
		self._dirty = true
	end)
	self:_connect(model.Destroying, function() self:Destroy() end)
	return true
end

function Entry:Update(patch)
	if self.Deleted then return false, "Entry is destroyed" end
	if type(patch) ~= "table" then return false, "Entry patch must be a table" end
	local category = patch.Category or self.Category
	if type(category) ~= "string" or not self._owner._options.TargetsSet[category] then
		return false, "Category is not enabled"
	end
	if patch.GetData ~= nil and type(patch.GetData) ~= "function" then return false, "GetData must be a function" end
	if patch.Name ~= nil and type(patch.Name) ~= "string" then return false, "Name must be a string" end
	if patch.Player ~= nil and not validPlayer(patch.Player) then return false, "Player must be a Player" end
	if patch.Model ~= nil and patch.Model ~= self.Model then
		local ok, issue = self:SetModel(patch.Model)
		if not ok then return false, issue end
	end
	self.Category = category
	if patch.Player ~= nil then self.Player = patch.Player end
	if patch.Name ~= nil then self.Name = patch.Name end
	if patch.GetData ~= nil then self.GetData = patch.GetData end
	self._refreshAt = -math.huge
	return true
end

function Entry:Destroy()
	if self.Deleted then return end
	self.Deleted = true
	self:_disconnect()
	self:_releaseGraphics()
	local owner = self._owner
	if self.Model then owner._models[self.Model] = nil end
	local last = owner._entries[#owner._entries]
	owner._entries[self._index] = last
	if last then last._index = self._index end
	owner._entries[#owner._entries] = nil
	owner._stats.Entries -= 1
	table.clear(self._parts)
	table.clear(self._partSet)
	table.clear(self._bones)
	self.Model, self.Player, self._root, self._humanoid, self._tool = nil, nil, nil, nil, nil
end

function Renderer:Add(settings)
	if self.Deleted then return nil, "Renderer is destroyed" end
	if type(settings) == "table" and settings.Player ~= nil then
		if not validPlayer(settings.Player) then return nil, "Player must be a Player" end
		if settings.Model == nil then
			local ok, position, model = pcall(ESP.GetPosition, settings.Player)
			if not ok then return nil, "GetPosition failed: " .. tostring(position) end
			settings = table.clone(settings)
			settings.Model = model or settings.Player.Character
		end
	end
	if type(settings) ~= "table" or not validModel(settings.Model) then return nil, "Model must be a Model or BasePart" end
	local category = settings.Category or "Neutral"
	if type(category) ~= "string" or not self._options.TargetsSet[category] then return nil, "Category is not enabled" end
	if settings.GetData ~= nil and type(settings.GetData) ~= "function" then return nil, "GetData must be a function" end
	if settings.Name ~= nil and type(settings.Name) ~= "string" then return nil, "Name must be a string" end
	local existing = self._models[settings.Model]
	if existing then
		local ok, issue = existing:Update(settings)
		return if ok then existing else nil, issue
	end
	local entry = setmetatable({ _owner = self, Category = category, Name = settings.Name, Player = settings.Player, GetData = settings.GetData,
		_objects = {}, _connections = {}, _parts = {}, _partSet = {}, _bones = {}, _corners = {}, _cameraCorners = {},
		_labelSizes = {}, _labelRects = {}, _box = {},
		_index = #self._entries + 1, Deleted = false }, Entry)
	table.insert(self._entries, entry)
	self._stats.Entries += 1
	local ok, issue = pcall(entry.SetModel, entry, settings.Model)
	if not ok then entry:Destroy(); return nil, tostring(issue) end
	return entry
end

function Renderer:SetOptions(patch)
	if self.Deleted then return false, "Renderer is destroyed" end
	local options, issue = copyOptions(self._options, patch)
	if not options then return false, issue end
	self._options = options
	for index = #self._entries, 1, -1 do
		local entry = self._entries[index]
		if not options.TargetsSet[entry.Category] then
			entry:Destroy()
		else
			entry._refreshAt = -math.huge
			-- Retain disabled components for reuse; removing a target releases ownership.
			for key, record in pairs(entry._objects) do
				local component = key:match("^([^:]+)")
				if not options.ItemsSet[component] then
					self:_set(record, "Visible", false)
				end
			end
			if not options.ItemsSet.Chams then entry:_releaseChams() end
			if entry._arrowLabel and not options.ItemsSet.Arrow then self:_set(entry._arrowLabel, "Visible", false) end
		end
	end
	return true
end

function Renderer:_camera()
	local camera = self._workspace.CurrentCamera
	if not camera then return false end
	local viewport, frame = camera.ViewportSize, camera.CFrame
	if not finite(viewport.X) or not finite(viewport.Y) or viewport.X < 2 or viewport.Y < 2 then return false end
	self._width, self._height, self._cameraFrame = viewport.X, viewport.Y, frame
	self._cx, self._cy = viewport.X * 0.5, viewport.Y * 0.5
	-- Calibrate focal lengths through the engine; this also covers non-Vertical FOV modes.
	local calibration = camera:WorldToViewportPoint(frame:PointToWorldSpace(Vector3.new(1, 1, -1)))
	self._fx, self._fy = calibration.X - self._cx, self._cy - calibration.Y
	if not finite(self._fx) or not finite(self._fy) or self._fx <= 0 or self._fy <= 0 then return false end
	self._planeX = math.sqrt(self._fx * self._fx + self._cx * self._cx)
	self._planeY = math.sqrt(self._fy * self._fy + self._cy * self._cy)
	local ok, near = pcall(function() return math.abs(camera.NearPlaneZ) end)
	self._near = if ok and finite(near) then math.max(0.01, near) else 0.1
	return true
end

function Renderer:_project(x, y, depth)
	return self._cx + x * self._fx / depth, self._cy - y * self._fy / depth
end

function Entry:_projectBounds(rootFrame)
	local owner = self._owner
	local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
	for index = 1, 8 do
		local point = owner._cameraFrame:PointToObjectSpace(rootFrame:PointToWorldSpace(self._corners[index]))
		if not vectorFinite(point) then return nil end
		self._cameraCorners[index] = point
		if -point.Z >= owner._near then
			local x, y = owner:_project(point.X, point.Y, -point.Z)
			minX, minY, maxX, maxY = math.min(minX, x), math.min(minY, y), math.max(maxX, x), math.max(maxY, y)
		end
	end
	for _, edge in ipairs(EDGES) do
		local a, b = self._cameraCorners[edge[1]], self._cameraCorners[edge[2]]
		local da, db = -a.Z, -b.Z
		if (da < owner._near) ~= (db < owner._near) then
			local t = (owner._near - da) / (db - da)
			local x, y = owner:_project(a.X + (b.X - a.X) * t, a.Y + (b.Y - a.Y) * t, owner._near)
			minX, minY, maxX, maxY = math.min(minX, x), math.min(minY, y), math.max(maxX, x), math.max(maxY, y)
		end
	end
	if minX == math.huge or maxX < 0 or maxY < 0 or minX > owner._width or minY > owner._height then return nil end
	return math.clamp(minX, 0, owner._width), math.clamp(minY, 0, owner._height),
		math.clamp(maxX, 0, owner._width), math.clamp(maxY, 0, owner._height)
end

function Entry:_arrow(point, color)
	local owner, options = self._owner, self._owner._options
	if not options.ItemsSet.Arrow then return end
	-- Criminality's circular screen radius and rotated ▲ glyph.
	local dx, dy = point.X * owner._fx, -point.Y * owner._fy
	local length = math.sqrt(dx * dx + dy * dy)
	if length < 0.000001 then dx, dy, length = 0, 1, 1 end
	dx, dy = dx / length, dy / length
	local distance = math.min(owner._width, owner._height) * 0.5 * options.ArrowRadius / 100
	local x, y = owner._cx + dx * distance, owner._cy + dy * distance
	if not owner._arrowGui then
		owner._arrowGui = Instance.new("ScreenGui")
		owner._arrowGui.Name = game:GetService("HttpService"):GenerateGUID(false)
		owner._arrowGui.IgnoreGuiInset = true
		owner._arrowGui.ResetOnSpawn = false
		owner._arrowGui.DisplayOrder = 2147483646
		owner._arrowGui.Parent = gethui()
		owner._arrowOrigin = Instance.new("Frame")
		owner._arrowOrigin.Name = "ArrowOrigin"
		owner._arrowOrigin.BackgroundTransparency = 1
		owner._arrowOrigin.Size = UDim2.fromScale(1, 1)
		owner._arrowOrigin.Position = UDim2.fromOffset(0, 0)
		owner._arrowOrigin.Parent = owner._arrowGui
	end
	if not self._arrowLabel then
		self._arrowLabel = { Object = Instance.new("TextLabel"), Values = {}, Frame = -1 }
		local arrow = self._arrowLabel.Object
		arrow.Name, arrow.Text, arrow.BackgroundTransparency = "OffscreenArrow", "▲", 1
		arrow.TextStrokeTransparency, arrow.AnchorPoint = 0, Vector2.new(0.5, 0.5)
		arrow.TextScaled, arrow.Font = true, Enum.Font.GothamBold
		arrow.Parent = owner._arrowOrigin
		owner._stats.ArrowObjects += 1
	end
	local arrow = self._arrowLabel
	local origin = owner._arrowOrigin.AbsolutePosition
	owner:_set(arrow, "Position", UDim2.fromOffset(x - origin.X, y - origin.Y))
	owner:_set(arrow, "Size", UDim2.fromOffset(options.ArrowSize * 2, options.ArrowSize * 2))
	owner:_set(arrow, "Rotation", math.deg(math.atan2(dy, dx)) + 90)
	owner:_set(arrow, "TextColor3", options.ArrowColor)
	owner:_set(arrow, "TextTransparency", 1 - (1 - options.ArrowTransparency) * (1 - options.Transparency))
	owner:_set(arrow, "Visible", true)
	arrow.Frame = owner._frame
end

function Entry:_skeleton(rootFrame, distance, now, color)
	local owner = self._owner
	local rate = if distance < 300 then 60 else (if distance < 1000 then 30 else 15)
	if now >= self._poseAt then
		for _, bone in ipairs(self._bones) do
			if self:_bodyPartValid(bone.A) and self:_bodyPartValid(bone.B) then
				bone.From = self._root.CFrame:PointToObjectSpace(bone.A.Position)
				bone.To = self._root.CFrame:PointToObjectSpace(bone.B.Position)
			else bone.From, bone.To = nil, nil end
		end
		self._poseAt = now + 1 / rate
	end
	for _, bone in ipairs(self._bones) do
		if bone.From and bone.To and self:_bodyPartValid(bone.A) and self:_bodyPartValid(bone.B) then
			local a = owner._cameraFrame:PointToObjectSpace(rootFrame:PointToWorldSpace(bone.From))
			local b = owner._cameraFrame:PointToObjectSpace(rootFrame:PointToWorldSpace(bone.To))
			if not vectorFinite(a) or not vectorFinite(b) then continue end
			local ax, ay, da, bx, by, db = a.X, a.Y, -a.Z, b.X, b.Y, -b.Z
			if da < owner._near and db < owner._near then continue end
			if da < owner._near then
				local t = (owner._near - da) / (db - da)
				ax, ay, da = ax + (bx - ax) * t, ay + (by - ay) * t, owner._near
			elseif db < owner._near then
				local t = (owner._near - db) / (da - db)
				bx, by, db = bx + (ax - bx) * t, by + (ay - by) * t, owner._near
			end
			local x0, y0 = owner:_project(ax, ay, da)
			local x1, y1 = owner:_project(bx, by, db)
			self:_line(bone.Key, x0, y0, x1, y1, owner._options.SkeletonColor, nil, 1 - owner._options.SkeletonTransparency)
		end
	end
end

function Entry:_chams(rootFrame)
	local owner, options = self._owner, self._owner._options
	local root = self._root.CFrame
	if not owner._folder then
		owner._folder = Instance.new("Folder")
		owner._folder.Name = owner._binding
		owner._folder.Parent = owner._workspace
	end
	self._chamParts = self._chamParts or {}
	for _, part in ipairs(self._parts) do
		if not self:_bodyPartValid(part) or part.Name == "HumanoidRootPart" then continue end
		-- Move the adornment in its local frame; never move the source body.
		local offset = if rootFrame == root then IDENTITY_FRAME
			else part.CFrame:ToObjectSpace(rootFrame * root:ToObjectSpace(part.CFrame))
		local layers = self._chamParts[part]
		if not layers then
			layers = {}; self._chamParts[part] = layers
			for i = 1, 2 do
				local object = Instance.new(if part.Name == "Head" then "CylinderHandleAdornment" else "BoxHandleAdornment")
				local record = { Object = object, Values = {}, Frame = -1 }
				table.insert(layers, record); owner._stats.ChamsObjects += 1
				object.Visible = false
				object.AdornCullingMode = Enum.AdornCullingMode.Never
				object.Parent = owner._folder
			end
		end
		for i, record in ipairs(layers) do
			local outline = i == 1
			owner:_set(record, "Adornee", part)
			owner:_set(record, "ZIndex", if outline then -1 else 1)
			owner:_set(record, "AlwaysOnTop", not outline or options.ChamsGlow)
			owner:_set(record, "Color3", if outline then options.ChamsOutlineColor else options.ChamsColor)
			local alpha = if outline then options.ChamsOutlineTransparency / (if options.ChamsGlow then options.ChamsGlowSize else 1)
				else options.ChamsTransparency
			owner:_set(record, "Transparency", 1 - (1 - alpha) * (1 - options.Transparency))
			if part.Name == "Head" then
				local inset = if outline then 0.3 else 0.4
				owner:_set(record, "Height", math.max(0.01, part.Size.Y + 0.4 - inset))
				owner:_set(record, "Radius", math.max(0.01, part.Size.X / 2 - inset))
				owner:_set(record, "CFrame", offset * HEAD_FRAME)
			else
				owner:_set(record, "CFrame", offset)
				local offset = if outline then 0.1 else -0.1
				owner:_set(record, "Size", Vector3.new(math.max(0.01, part.Size.X + offset),
					math.max(0.01, part.Size.Y + offset), math.max(0.01, part.Size.Z + offset)))
			end
			owner:_set(record, "Visible", true)
			record.Frame = owner._frame
		end
	end
end

function Entry:_worldLine(key, a, b, color, opacity)
	local owner = self._owner
	local ax, ay, da, bx, by, db = a.X, a.Y, -a.Z, b.X, b.Y, -b.Z
	if da < owner._near and db < owner._near then return end
	if da < owner._near then
		local t = (owner._near - da) / (db - da)
		ax, ay, da = ax + (bx - ax) * t, ay + (by - ay) * t, owner._near
	elseif db < owner._near then
		local t = (owner._near - db) / (da - db)
		bx, by, db = bx + (ax - bx) * t, by + (ay - by) * t, owner._near
	end
	local x0, y0 = owner:_project(ax, ay, da)
	local x1, y1 = owner:_project(bx, by, db)
	self:_line(key, x0, y0, x1, y1, color, nil, opacity)
end

function Entry:_boxDraw(left, top, right, bottom)
	local options = self._owner._options
	local width, height, color = right - left, bottom - top, options.BoxColor
	local opacity, style = 1 - options.BoxTransparency, options.BoxStyle
	if options.BoxFilled then
		self:_square("Box:fill", left, top, width, height, options.FillColor, true, 1 - options.FillTransparency)
		self._owner:_set(self._objects["Box:fill"], "ZIndex", 1)
	end
	if style == "3D" then
		for index, edge in ipairs(EDGES) do
			self:_worldLine("Box:edge" .. index, self._cameraCorners[edge[1]], self._cameraCorners[edge[2]], color, opacity)
		end
	elseif style == "Cormers" then
		local span = math.min(width, height) * 0.25
		for index = 0, 3 do
			local x, y = if index % 2 == 0 then left else right, if index < 2 then top else bottom
			local dx, dy = if index % 2 == 0 then span else -span, if index < 2 then span else -span
			self:_line("Box:cornerX" .. index, x, y, x + dx, y, color, nil, opacity)
			self:_line("Box:cornerY" .. index, x, y, x, y + dy, color, nil, opacity)
		end
	elseif style == "Rounded" then
		local radius = math.min(8, width / 4, height / 4)
		self:_line("Box:top", left + radius, top, right - radius, top, color, nil, opacity)
		self:_line("Box:bottom", left + radius, bottom, right - radius, bottom, color, nil, opacity)
		self:_line("Box:left", left, top + radius, left, bottom - radius, color, nil, opacity)
		self:_line("Box:right", right, top + radius, right, bottom - radius, color, nil, opacity)
		for corner = 0, 3 do
			local cx = if corner == 0 or corner == 3 then right - radius else left + radius
			local cy = if corner < 2 then bottom - radius else top + radius
			for segment = 0, 5 do
				local a = (corner * 6 + segment) * math.pi / 12
				local b = a + math.pi / 12
				self:_line("Box:arc" .. (corner * 6 + segment), cx + math.cos(a) * radius, cy + math.sin(a) * radius,
					cx + math.cos(b) * radius, cy + math.sin(b) * radius, color, nil, opacity)
			end
		end
	else
		if style == "Glow" then
			for layer = 4, 1, -1 do
				self:_square("Box:glow" .. layer, left, top, width, height, color, false,
					opacity * 0.07, options.Thickness + layer * 2)
			end
		else
			self:_square("Box:outline", left, top, width, height, Color3.new(0, 0, 0), false,
				opacity, options.Thickness + 2)
		end
		self:_square("Box:main", left, top, width, height, color, false, opacity)
		-- Equal ZIndex lets a thicker black outline cover the colored stroke
		-- in renderers whose tie order differs between objects or reused styles.
		self._owner:_set(self._objects["Box:main"], "ZIndex", 3)
	end
end

function Entry:_measure(name, text, size)
	if text == "" then self._labelSizes[name] = nil; return end
	local owner = self._owner
	local record = self:_object(name .. ":label", "Text")
	owner:_set(record, "Text", text)
	owner:_set(record, "Size", size)
	owner:_set(record, "Font", owner._options.Font)
	local bounds = record.Object.TextBounds
	local width = if bounds and finite(bounds.X) then math.max(1, bounds.X) else #text * size * 0.6
	self._labelSizes[name] = Vector2.new(width, size + 2)
end

function Entry:_labelsDraw(left, top, right, bottom, distance, dt)
	local owner, options = self._owner, self._owner._options
	local items = options.ItemsSet
	local displayName = if options.NameSource == "Model Name" then self._modelName else self._displayName
	self:_measure("Name", if items.Name then displayName else "", options.NameSize)
	self:_measure("Weapon", if items.Weapon then self._weapon else "", options.TextSize)
	local rounded = math.floor(distance + 0.5)
	if rounded ~= self._distanceRounded then self._distanceRounded, self._distanceText = rounded, tostring(rounded) .. " studs" end
	self:_measure("Distance", if items.Distance then self._distanceText else "", options.TextSize)
	local health = items.Health and self._healthValid
	if health then
		local roundedHealth = math.floor(self._health + 0.5)
		if roundedHealth ~= self._healthRounded then self._healthRounded, self._healthText = roundedHealth, tostring(roundedHealth) end
	end
	if health and options.HealthMode == "Bar" then
		local side = options.Layout.Health.Side
		self._labelSizes.Health = if side == "Left" or side == "Right" then Vector2.new(3, bottom - top)
			else Vector2.new(right - left, 3)
	else self:_measure("Health", if health then self._healthText else "", options.TextSize) end
	local box = self._box
	box.Left, box.Top, box.Right, box.Bottom = left, top, right, bottom
	ESP.LayoutLabels(box, self._labelSizes, options.Layout, self._labelRects, options.LayoutOrder)
	for _, name in ipairs(LABELS) do
		local rect = self._labelRects[name]
		if not rect.Visible then continue end
		if name == "Health" and options.HealthMode == "Bar" then
			local gain = if options.HealthSmoothing == 0 then 1 else 1 - math.exp(-options.HealthSmoothing * dt)
			self._displayHealth = if self._displayHealth == nil then self._healthRatio
				else self._displayHealth + (self._healthRatio - self._displayHealth) * gain
			local ratio = math.clamp(self._displayHealth, 0, 1)
			local x, y = math.clamp(rect.X, 0, owner._width - rect.Width), math.clamp(rect.Y, 0, owner._height - rect.Height)
			local alpha = 1 - options.HealthTransparency
			self:_square("Health:back", x, y, rect.Width, rect.Height, Color3.new(0, 0, 0), true, alpha)
			if rect.Width == 3 then
				self:_square("Health:bar", x + 1, y + rect.Height * (1 - ratio), 1, rect.Height * ratio, options.HealthColor, true, alpha)
			else
				self:_square("Health:bar", x, y + 1, rect.Width * ratio, 1, options.HealthColor, true, alpha)
			end
		else
			local text = if name == "Name" then displayName else (if name == "Weapon" then self._weapon
				else (if name == "Health" then self._healthText else self._distanceText))
			local color = options[name .. "Color"] or options.Colors[self.Category] or options.Colors.Default
			local alpha = 1 - (options[name .. "Transparency"] or 0)
			self:_text(name .. ":label", text, rect.X + rect.Width / 2, rect.Y, color,
				if name == "Name" then options.NameSize else options.TextSize, alpha)
		end
	end
end

function Entry:_draw(now, dt)
	local owner, options = self._owner, self._owner._options
	local position
	if self.Player then
		local model
		position, model = ESP.GetPosition(self.Player)
		if self.Deleted then return end
		model = model or self.Player.Character
		if not validModel(model) then self:_hide(); return end
		if model ~= self.Model then
			local changed, issue = self:SetModel(model)
			if not changed then error(issue, 0) end
		end
		if typeof(position) ~= "CFrame" and typeof(position) ~= "Vector3" then self:_hide(); return end
		if not vectorFinite(if typeof(position) == "CFrame" then position.Position else position) then self:_hide(); return end
	end
	if not self.Model.Parent or not self.Model:IsDescendantOf(owner._workspace) then self:_hide(); return end
	if self._dirty or now >= self._refreshAt then self:_refresh(now) end
	if self.Deleted then return end
	if not self._alive or not self._boundsValid or not self._root or not self._root.Parent then self:_hide(); return end
	if (options.TeamCheck and self._teammate)
		or (options.HealthCheck and (not self._healthValid or self._healthRatio * 100 < options.MinHealth)) then
		self:_hide(); return
	end
	local rootFrame = self._root.CFrame
	if typeof(position) == "CFrame" then rootFrame = position
	elseif position then rootFrame = rootFrame + (position - rootFrame.Position) end
	local center = owner._cameraFrame:PointToObjectSpace(rootFrame:PointToWorldSpace(self._center))
	if not vectorFinite(center) then self:_hide(); return end
	local distanceSquared = center.X * center.X + center.Y * center.Y + center.Z * center.Z
	if options.LimitDistance and distanceSquared > options.MaxDistance * options.MaxDistance then self:_hide(); return end
	local color = options.Colors[self.Category] or options.Colors.Default
	local depth, radius = -center.Z, self._radius
	local outside = depth + radius < owner._near
		or math.abs(center.X) * owner._fx - depth * owner._cx > radius * owner._planeX
		or math.abs(center.Y) * owner._fy - depth * owner._cy > radius * owner._planeY
	local left, top, right, bottom
	if not outside then left, top, right, bottom = self:_projectBounds(rootFrame) end
	if not left or right <= left or bottom <= top then
		self:_arrow(center, color)
		self:_finish()
		return
	end
	owner._stats.VisibleEntries += 1
	local items, middle = options.ItemsSet, (left + right) * 0.5
	if items.Box then self:_boxDraw(left, top, right, bottom) end
	local distance = math.sqrt(distanceSquared)
	self:_labelsDraw(left, top, right, bottom, distance, dt)
	if items.Skeleton then self:_skeleton(rootFrame, distance, now, color) end
	if items.Chams then self:_chams(rootFrame) end
	if items.Tracer and options.TracerTargetsSet[self.Category] then
		local x, y = owner._cx, owner._cy
		local start = options.TracerFrom
		if start == "Top" or start == "TopLeft" or start == "TopRight" then y = 0
		elseif start == "Bottom" or start == "BottomLeft" or start == "BottomRight" then y = owner._height end
		if start == "Left" or start == "TopLeft" or start == "BottomLeft" then x = 0
		elseif start == "Right" or start == "TopRight" or start == "BottomRight" then x = owner._width end
		if start == "Mouse" then
			local mouse = owner._input:GetMouseLocation()
			x, y = mouse.X, mouse.Y
		end
		self:_line("Tracer:line", x, y, middle, bottom, options.TracerColor, nil, 1 - options.TracerTransparency)
	end
	self:_finish()
end

function Renderer:_step(dt)
	if self.Deleted then return end
	local started = os.clock()
	self._frame += 1
	self._stats.VisibleEntries = 0
	local ok, available = pcall(self._camera, self)
	if not ok then self:_error(available) end
	local now = os.clock()
	local delta = if finite(dt) then math.clamp(dt, 0, 1) else 0
	for index = #self._entries, 1, -1 do
		local entry = self._entries[index]
		if entry and not entry.Deleted then
			if ok and available then
				local drawn, issue = pcall(entry._draw, entry, now, delta)
				if not drawn then
					self:_error(issue)
					pcall(entry._hide, entry)
				end
			else pcall(entry._hide, entry) end
		end
	end
	local elapsed = (os.clock() - started) * 1000
	self._sampleIndex = self._sampleIndex % 120 + 1
	self._samples[self._sampleIndex] = elapsed
	self._stats.LastMs = elapsed
end

function Renderer:GetStats()
	local result = table.clone(self._stats)
	local samples, sum = table.clone(self._samples), 0
	for _, value in ipairs(samples) do sum += value end
	table.sort(samples)
	result.MeanMs = if #samples > 0 then sum / #samples else 0
	result.P95Ms = samples[math.max(1, math.ceil(#samples * 0.95))] or 0
	result.Samples = #samples
	result.Bindings = if self.Deleted then 0 else 1
	result.Folders = if self._folder then 1 else 0
	result.ScreenGuis = if self._arrowGui then 1 else 0
	return result
end

function Renderer:GetOptions()
	local options = table.clone(self._options)
	options.Colors = table.clone(options.Colors)
	options.Layout = copyLayout(options.Layout)
	options.LayoutOrder = table.clone(options.LayoutOrder)
	for _, key in ipairs({ "Targets", "Items", "TracerTargets" }) do
		options[key] = table.clone(options[key])
		options[key .. "Set"] = table.clone(options[key .. "Set"])
	end
	return options
end

function Renderer:Clear()
	for index = #self._entries, 1, -1 do self._entries[index]:Destroy() end
	if self._folder then self._folder:Destroy(); self._folder = nil end
	if self._arrowGui then self._arrowGui:Destroy(); self._arrowGui = nil; self._arrowOrigin = nil end
	self._stats.VisibleEntries = 0
end

function Renderer:Destroy()
	if self.Deleted then return end
	self.Deleted = true
	self._runService:UnbindFromRenderStep(self._binding)
	self:Clear()
	table.clear(self._samples)
end

function ESP.new(options)
	local settings, issue = copyOptions(defaultOptions(), options or {})
	if not settings then return nil, issue end
	if type(Drawing) ~= "table" or type(Drawing.new) ~= "function" then return nil, "Drawing API is required" end
	local probes = {}
	local supported, failure = pcall(function()
		for _, kind in ipairs({ "Line", "Square", "Text" }) do
			local probe = Drawing.new(kind)
			table.insert(probes, probe)
			probe.Visible = false
			probe.Transparency = 1
			if type(probe.Remove or probe.Destroy) ~= "function" then error("Drawing removal is unavailable", 0) end
		end
	end)
	for _, probe in ipairs(probes) do pcall(removeDrawing, probe) end
	if not supported then return nil, "Drawing initialization failed: " .. tostring(failure) end
	local self = setmetatable({ _options = settings, _entries = {}, _models = {}, _samples = {}, _sampleIndex = 0,
		_frame = 0, _drawing = Drawing, _workspace = game:GetService("Workspace"),
		_runService = game:GetService("RunService"), _input = game:GetService("UserInputService"),
		_binding = "MoonESP_" .. game:GetService("HttpService"):GenerateGUID(false), Deleted = false,
		_stats = { Entries = 0, VisibleEntries = 0, DrawingObjects = 0, ChamsObjects = 0, ArrowObjects = 0, Connections = 0,
			CreatedDrawings = 0, RemovedDrawings = 0, PropertyWrites = 0, Errors = 0, LastMs = 0, LastError = "" },
	}, Renderer)
	local bound, bindIssue = pcall(function()
		self._runService:BindToRenderStep(self._binding, Enum.RenderPriority.Camera.Value + 1, function(dt) self:_step(dt) end)
	end)
	if not bound then self.Deleted = true; return nil, "Render binding failed: " .. tostring(bindIssue) end
	return self
end

return ESP
-- ESP_CORE_END
end)()
local createMoonLibrary = function()
	-- MOON_CORE_BEGIN
local Theme={Colors=table.freeze({Background=Color3.fromRGB(22,24,28),Sidebar=
Color3.fromRGB(18,20,24),TabHover=Color3.fromRGB(31,34,40),TabSelected=Color3.
fromRGB(43,47,55),Group=Color3.fromRGB(28,31,36),Control=Color3.fromRGB(37,41,48
),Hover=Color3.fromRGB(47,52,61),Popover=Color3.fromRGB(30,33,39),Accent=Color3.
fromRGB(205,214,230),Text=Color3.fromRGB(235,239,245),TextSecondary=Color3.
fromRGB(176,186,201),TextMuted=Color3.fromRGB(133,145,163),Border=Color3.
fromRGB(47,53,63),Stroke=Color3.fromRGB(53,60,71),WindowBorder=Color3.fromRGB(61
,69,82),GroupBorder=Color3.fromRGB(44,49,59),Dropdown=Color3.fromRGB(34,38,45),
DropdownBorder=Color3.fromRGB(62,70,84),DropdownText=Color3.fromRGB(211,219,231)
,SliderTrack=Color3.fromRGB(58,65,77),ToggleOff=Color3.fromRGB(42,47,56),
ToggleOn=Color3.fromRGB(107,119,140),ToggleKnobOff=Color3.fromRGB(139,151,171),
ToggleKnobOn=Color3.fromRGB(244,247,252),Success=Color3.fromRGB(123,214,178),
Danger=Color3.fromRGB(245,139,154),HeaderAction=Color3.fromRGB(30,33,39),
HeaderActionHover=Color3.fromRGB(44,49,58),HeaderActionBorder=Color3.fromRGB(49,
55,65),DestroyActionHover=Color3.fromRGB(62,38,47),CheckerDark=Color3.fromRGB(49
,55,65),CheckerLight=Color3.fromRGB(87,96,111)}),Transparency=table.freeze({
Background=0,Sidebar=0,Group=0,Control=0,Dropdown=0,Container=1,Selected=0.88}),
Radius=table.freeze({Window=12,Group=9,Control=6,Dropdown=9,Option=5}),Sizes=
table.freeze({BaseWidth=1000,BaseHeight=720,UIScale=0.68,FontScale=1.8,
SidebarWidth=260,HeaderHeight=72,HeaderActionSize=30,HeaderActionGap=6,
ContentPaddingX=18,ContentPaddingTop=16,ContentPaddingBottom=24,ColumnGap=14,
GroupGap=14,GroupHeaderHeight=42,GroupPaddingX=18,GroupPaddingTop=8,
GroupPaddingBottom=10,ControlGap=6,ControlPaddingX=10,LabelHeight=24,LabelGap=8,
ButtonHeight=38,ColorRowHeight=36,TabHeight=46,ToggleRowHeight=44,ToggleWidth=42
,ToggleHeight=23,ToggleKnobSize=15,ToggleOptionsHeight=400,ColorButtonWidth=29,
ColorButtonHeight=22,ColorToggleGap=10,SliderTrackHeight=8,SliderHitHeight=30,
SliderFieldGap=4,SliderValueWidth=64,SliderValueHeight=26,SliderValueGap=10,
InlineFieldWidth=0.48,SliderDragPointSize=14,DropdownHeight=34,
DropdownVisibleOptions=5,DropdownScrollBar=2,InputHeight=34,LauncherSize=42,
PopoverGap=6,ViewportMargin=10}),Mobile=table.freeze({Breakpoint=768,
SidebarWidth=140,HeaderHeight=60,ContentPaddingX=13,ContentPaddingTop=15,
ContentPaddingBottom=24,ColumnGap=16,GroupGap=16,GroupHeaderHeight=43,
GroupPaddingX=16,GroupPaddingTop=12,GroupPaddingBottom=12,ControlGap=12,
ButtonHeight=36,ToggleRowHeight=40,ColorRowHeight=40,SliderHitHeight=32,
SliderFieldGap=4,SliderValueWidth=64,SliderValueHeight=26,SliderValueGap=10,
TabHeight=42,ToggleWidth=32,ToggleHeight=18,ToggleKnobSize=12,DropdownHeight=36,
InputHeight=36,WindowMarginX=12,WindowReservedHeight=104,MaxLogicalHeight=740}),
Motion=table.freeze({Fast=0.12,Enter=0.16,Exit=0.14,Window=0.2,ToastEnter=0.28,
ToastExit=0.22,ToastCollapse=0.16,SliderFollow=0.085,EasingStyle=Enum.
EasingStyle.Quad,EasingDirection=Enum.EasingDirection.Out}),Layers=table.freeze(
{Window=10,Settings=40,Options=40,Popover=50,Modal=70,Toast=90})}table.freeze(
Theme)local ThemeNames={'Default','Ember','Frost','Rose'}local DefaultTheme=
'Default'local LegacyThemes={Graphite='Default',['Ocean blue']='Frost',[
'Soft violet']='Default',Amethyst='Default',['Arctic cyan']='Frost'}local 
function themeName(name:any):any return if type(name)=='string'then LegacyThemes
[name]or name else name end local Palettes:{[string]:{[string]:Color3}}={Default
=Theme.Colors}for name,surfaces in{Ember={Background=Color3.fromRGB(28,23,21),
Sidebar=Color3.fromRGB(23,19,18),Group=Color3.fromRGB(36,29,25),Control=Color3.
fromRGB(48,38,31),Hover=Color3.fromRGB(63,47,36),Popover=Color3.fromRGB(38,30,26
),Accent=Color3.fromRGB(244,175,103),Text=Color3.fromRGB(248,237,224),
TextSecondary=Color3.fromRGB(202,178,155),TextMuted=Color3.fromRGB(161,137,117),
Success=Color3.fromRGB(167,208,143),Danger=Color3.fromRGB(247,139,126)},Default=
{Background=Color3.fromRGB(25,22,34),Sidebar=Color3.fromRGB(20,18,28),Group=
Color3.fromRGB(33,29,45),Control=Color3.fromRGB(43,37,59),Hover=Color3.fromRGB(
56,47,76),Popover=Color3.fromRGB(35,30,49),Accent=Color3.fromRGB(191,164,247),
Text=Color3.fromRGB(241,234,253),TextSecondary=Color3.fromRGB(190,178,214),
TextMuted=Color3.fromRGB(150,136,177),Success=Color3.fromRGB(138,215,183),Danger
=Color3.fromRGB(247,145,171)},Frost={Background=Color3.fromRGB(19,27,34),Sidebar
=Color3.fromRGB(16,23,29),Group=Color3.fromRGB(25,35,44),Control=Color3.fromRGB(
32,46,58),Hover=Color3.fromRGB(40,60,75),Popover=Color3.fromRGB(26,38,48),Accent
=Color3.fromRGB(137,211,235),Text=Color3.fromRGB(230,244,250),TextSecondary=
Color3.fromRGB(168,195,210),TextMuted=Color3.fromRGB(126,155,174),Success=Color3
.fromRGB(125,220,194),Danger=Color3.fromRGB(246,147,163)},Rose={Background=
Color3.fromRGB(31,22,28),Sidebar=Color3.fromRGB(25,18,23),Group=Color3.fromRGB(
41,28,36),Control=Color3.fromRGB(55,36,47),Hover=Color3.fromRGB(72,46,61),
Popover=Color3.fromRGB(44,29,38),Accent=Color3.fromRGB(239,160,189),Text=Color3.
fromRGB(252,233,241),TextSecondary=Color3.fromRGB(212,175,191),TextMuted=Color3.
fromRGB(174,135,153),Success=Color3.fromRGB(153,215,179),Danger=Color3.fromRGB(
251,138,157)}}do local colors=table.clone(Theme.Colors)for token,color in
surfaces do colors[token]=color end local background,accent=colors.Background,
colors.Accent colors.TabHover=colors.Sidebar:Lerp(accent,0.09)colors.TabSelected
=colors.Sidebar:Lerp(accent,0.19)colors.Border=background:Lerp(accent,0.19)
colors.Stroke=background:Lerp(accent,0.23)colors.WindowBorder=background:Lerp(
accent,0.27)colors.GroupBorder=colors.Group:Lerp(accent,0.14)colors.Dropdown=
colors.Control:Lerp(background,0.25)colors.DropdownBorder=colors.Control:Lerp(
accent,0.24)colors.DropdownText=colors.Text:Lerp(colors.TextSecondary,0.25)
colors.SliderTrack=colors.Control:Lerp(accent,0.19)colors.ToggleOff=colors.
Control colors.ToggleOn=background:Lerp(accent,0.58)colors.ToggleKnobOff=colors.
TextMuted colors.ToggleKnobOn=colors.Text colors.HeaderAction=colors.Group
colors.HeaderActionHover=colors.Hover colors.HeaderActionBorder=colors.Border
colors.DestroyActionHover=colors.Group:Lerp(colors.Danger,0.15)colors.
CheckerDark=colors.Control:Lerp(colors.TextSecondary,0.09)colors.CheckerLight=
colors.Control:Lerp(colors.TextSecondary,0.36)Palettes[name]=table.freeze(colors
)end local ColorProperties={BackgroundColor3=true,TextColor3=true,
PlaceholderColor3=true,ScrollBarImageColor3=true,Color=true}local function 
colorsFor(instance:Instance):{[string]:Color3}local current:Instance?=instance
while current do local name=current:GetAttribute('MoonTheme')if name and
Palettes[name]then return Palettes[name]end current=current.Parent end return
Palettes[DefaultTheme]end local function paint(instance:any,property:string,
value:Color3|string)if type(value)=='string'then instance:SetAttribute('Theme_'
..property,value)instance[property]=colorsFor(instance)[value]else instance:
SetAttribute('Theme_'..property,nil)instance[property]=value end end local 
function resolveGoals(instance:Instance,goals:{[string]:any}):{[string]:any}
local resolved=table.clone(goals)for key,value in goals do if ColorProperties[
key]then instance:SetAttribute('Theme_'..key,if type(value)=='string'then value
else nil)resolved[key]=if type(value)=='string'then colorsFor(instance)[value]
else value end end return resolved end local bindCreatedText:any local function 
create(className:string,properties:{[string]:any}?,children:{Instance}?):any
local instance:any=Instance.new(className)local ok,message=pcall(function()if
className=='TextLabel'or className=='TextButton'or className=='TextBox'then
instance.Font=Enum.Font.GothamMedium end if properties then for key,value in
properties do if key~='Parent'then if not ColorProperties[key]then instance[key]
=value end end end end if children then for _,child in children do child.Parent=
instance end end if properties and properties.Parent then instance.Parent=
properties.Parent end if properties then for key,value in properties do if
ColorProperties[key]then paint(instance,key,value)end end end end)if not ok then
instance:Destroy()error(tostring(message),2)end if bindCreatedText then
bindCreatedText(instance,className)end return instance end local Players=game:
GetService('Players')local UserInputService=game:GetService('UserInputService')
local RunService=game:GetService('RunService')local TweenService=game:
GetService('TweenService')local Library:any={}Library.__index=Library local
windows=setmetatable({},{__mode='k'})function Library:_ReleaseMouse()if self.
_mouseBinding then RunService:UnbindFromRenderStep(self._mouseBinding)self.
_mouseBinding=nil end local saved=self._mouseState self._mouseState=nil if not
saved then return end if UserInputService.MouseIconEnabled then UserInputService
.MouseIconEnabled=saved.IconEnabled end end function Library:_UpdateMouse()if
self._destroyed or self._destroying or not self._visible or not self.Gui or not
self.Gui.Parent or self.Gui.Enabled==false or not UserInputService.MouseEnabled
then self:_ReleaseMouse()return end if not self._mouseState then self.
_mouseState={IconEnabled=UserInputService.MouseIconEnabled}self._mouseBinding=
'MoonUI_Mouse_'..tostring(self)RunService:BindToRenderStep(self._mouseBinding,
Enum.RenderPriority.Last.Value+1,function()self:_UpdateMouse()end)end local
saved=self._mouseState if not UserInputService.MouseIconEnabled then saved.
IconEnabled=false end UserInputService.MouseBehavior=Enum.MouseBehavior.Default
UserInputService.MouseIconEnabled=true end local function translationOwner(
instance:Instance):any local current:Instance?=instance while current do if
windows[current]then return windows[current]end current=current.Parent end
return nil end function Library:_Translate(source:string):string if self.
Language~='\u{7b80}\u{4f53}\u{4e2d}\u{6587}'then return source end local
translations=self.Translations or{}for _,locale in{'zh-cn','zh'}do local catalog
=translations[locale]local value=if type(catalog)=='table'then catalog[source]
else nil if type(value)=='string'and value~=''then return value end end return
source end function Library:_BindLocale(instance:any,property:string,source:any)
self._localeBindings=self._localeBindings or setmetatable({},{__mode='k'})local
properties=self._localeBindings[instance]if not properties then properties={}
self._localeBindings[instance]=properties end local binding=properties[property]
if binding then binding.Source=source else binding={Source=source}properties[
property]=binding if instance:GetAttribute('LocaleExcluded')~=true then binding.
Connection=instance:GetPropertyChangedSignal(property):Connect(function()if
binding.Updating or self._destroyed or type(binding.Source)=='function'or
instance[property]==binding.Rendered then return end binding.Source=instance[
property]binding.Updating=true binding.Rendered=self:_Translate(binding.Source)
instance[property]=binding.Rendered binding.Updating=false end)binding.
Destroying=instance.Destroying:Connect(function()binding.Connection:Disconnect()
binding.Destroying:Disconnect()properties[property]=nil end)end end binding.
Updating=true binding.Rendered=if type(source)=='function'then source()else self
:_Translate(source)instance[property]=binding.Rendered binding.Updating=false
end function Library:_RefreshLocale()for instance,properties in self.
_localeBindings or{}do if instance.Parent then for property,binding in
properties do binding.Updating=true binding.Rendered=if type(binding.Source)==
'function'then binding.Source()else self:_Translate(binding.Source)instance[
property]=binding.Rendered binding.Updating=false end end end if self.ActiveTab
then self:_BindLocale(self.HeaderTitle,'Text',self.ActiveTab.Name)self:
_BindLocale(self.HeaderSubtitle,'Text',function()return self:_Translate(self.
Title)..' / '..self:_Translate(self.ActiveTab.Name)end)end end bindCreatedText=
function(instance:any,className:string)local owner=translationOwner(instance)if
not owner then return end local current=instance.Parent while current do if
current:GetAttribute('LocaleExcluded')then return end current=current.Parent end
if(className=='TextLabel'or className=='TextButton')and type(instance.Text)==
'string'and instance.Text~=''and instance.Name~='Username'and instance.Name~=
'Expiry'and instance.Name~='SelectedText'then owner:_BindLocale(instance,'Text',
instance.Text)elseif className=='TextBox'and type(instance.PlaceholderText)==
'string'and instance.PlaceholderText~=''then owner:_BindLocale(instance,
'PlaceholderText',instance.PlaceholderText)end end local function 
defaultLanguage(player:Player):string local ok,locale=pcall(function()return
player.LocaleId end)if ok and type(locale)=='string'and locale~=''then return if
string.lower(locale):match('^zh')then'\u{7b80}\u{4f53}\u{4e2d}\u{6587}'else
'English'end local serviceOK,localization=pcall(function()return game:
GetService('LocalizationService')end)if serviceOK and localization then for _,
property in{'RobloxLocaleId','SystemLocaleId'}do local readOK,value=pcall(
function()return(localization::any)[property]end)if readOK and type(value)==
'string'and value~=''then return if string.lower(value):match('^zh')then
'\u{7b80}\u{4f53}\u{4e2d}\u{6587}'else'English'end end end return'English'end
local function frame(name:string,parent:Instance,size:UDim2,position:UDim2?):
Frame return create('Frame',{Name=name,Parent=parent,Size=size,Position=position
or UDim2.new(),BackgroundTransparency=1,BorderSizePixel=0})end local function 
corner(parent:Instance,radius:number)return create('UICorner',{Parent=parent,
CornerRadius=UDim.new(0,radius)})end local function shadowLayers(parent:Instance
)for spread=8,1,-1 do local shadow=frame('ShadowLayer',parent,UDim2.new(1,-24+2*
spread,1,-24+2*spread),UDim2.fromOffset(12-spread,12-spread))shadow.
BackgroundColor3=Color3.new(0,0,0)local falloff=1-spread/9 shadow.
BackgroundTransparency=1-0.08*falloff*falloff corner(shadow,Theme.Radius.Window+
spread)end end local function checkerboard(parent:GuiObject,columns:number,rows:
number)paint(parent,'BackgroundColor3','CheckerDark')parent.
BackgroundTransparency=0 for y=0,rows-1 do for x=0,columns-1 do if(x+y)%2==0
then local tile=frame('Checker',parent,UDim2.fromScale(1/columns,1/rows),UDim2.
fromScale(x/columns,y/rows))paint(tile,'BackgroundColor3','CheckerLight')tile.
BackgroundTransparency=0 end end end end local function stroke(parent:Instance,
color:Color3|string)return create('UIStroke',{Parent=parent,Color=color,
Thickness=1,ApplyStrokeMode=Enum.ApplyStrokeMode.Border,BorderStrokePosition=
Enum.BorderStrokePosition.Inner})end local function label(parent:Instance,name:
string,text:string,size:number,color:Color3|string,dimensions:UDim2,position:
UDim2?):TextLabel return create('TextLabel',{Name=name,Parent=parent,Text=text,
Font=Enum.Font.GothamMedium,TextSize=size*Theme.Sizes.FontScale,TextColor3=color
,TextXAlignment=Enum.TextXAlignment.Left,BackgroundTransparency=1,
BorderSizePixel=0,Size=dimensions,Position=position or UDim2.new(),TextTruncate=
Enum.TextTruncate.AtEnd})end local function list(parent:Instance,gap:number,
direction:Enum.FillDirection?):UIListLayout return create('UIListLayout',{Parent
=parent,Padding=UDim.new(0,gap),FillDirection=direction or Enum.FillDirection.
Vertical,SortOrder=Enum.SortOrder.LayoutOrder,VerticalAlignment=Enum.
VerticalAlignment.Top})end function Library:_Connect(signal:any,callback:any):
RBXScriptConnection local connection=signal:Connect(callback)table.insert(self.
_connections,connection)return connection end
-- Screen-space bounds include the current window animation and UI scale.
function Library:GetWindowBounds():any
if self._destroyed or self._destroying then return nil end
return {Position=self.Window.AbsolutePosition,Size=self.Window.AbsoluteSize,
Scale=self.Scale.Scale*self.WindowAnimationScale.Scale,
Visible=self._visible==true and self.Gui.Enabled and self.WindowHost.Visible}
end
function Library:GetThemeColors():any
return table.clone(Palettes[self.ThemeName] or Palettes[DefaultTheme])
end
function Library:SetTheme(name:
string)name=themeName(name)assert(Palettes[name],'Unknown theme: '..tostring(
name))if self._destroyed then return end self.ThemeName=name self.Gui:
SetAttribute('MoonTheme',name)local function apply(instance:any)local bindings={
}for property in ColorProperties do local token=instance:GetAttribute('Theme_'..
property)if token then bindings[property]=token end end if next(bindings)then
local motion=self._motionGoals and self._motionGoals[instance]if motion then
local goals=table.clone(motion.Goals)for property,token in bindings do goals[
property]=token end self:_Animate(instance,motion.Duration,goals,motion.
Completed)else for property,token in bindings do paint(instance,property,token)
end end end end for _,component in self._components do for instance,tween in
component._tweens do local bound=false for property in ColorProperties do if
instance:GetAttribute('Theme_'..property)then bound=true break end end if bound
then tween:Cancel()tween:Destroy()component._tweens[instance]=nil local goals=
component._tweenGoals[instance]if goals then for property,value in resolveGoals(
instance,goals)do(instance::any)[property]=value end end end end end for _,
instance in self.Gui:GetDescendants()do apply(instance)end if self.ThemeDropdown
and self.ThemeDropdown.Value~=name then self.ThemeDropdown:Set(name,false)end if
self.AccountThemeDropdown and self.AccountThemeDropdown.Value~=name then self.
AccountThemeDropdown:Set(name,false)end self:_ConfigurationChanged()end function
Library:_ClampCenter(center:Vector2):Vector2 local rootSize=self.Root.
AbsoluteSize local half=self.WindowHost.AbsoluteSize/2 local margin=Theme.Sizes.
ViewportMargin return Vector2.new(math.clamp(center.X,math.min(half.X+margin,
rootSize.X/2),math.max(rootSize.X-half.X-margin,rootSize.X/2)),math.clamp(center
.Y,math.min(half.Y+margin,rootSize.Y/2),math.max(rootSize.Y-half.Y-margin,
rootSize.Y/2)))end function Library:SetVisible(visible:boolean,showLauncher:
boolean?)if self._destroyed then return end self._drag=nil self._launcherDrag=
nil self._launcherSuppressClick=false if not visible then if self._keyCapture
then self._keyCapture.Button.Text=self._keyCapture.Value self._keyCapture=nil
end self:_CloseToggleOptions(true)self:_CloseAccountSettings(true)self:
_CloseDropdown(true)self:_CancelSlider()self:_ClosePopup(false,true)end if self.
_destroyed or self._destroying then return end self.MobileLauncher.Visible=
showLauncher==true and not visible local changed=self._visible~=visible self.
_visible=visible self:_UpdateMouse()if not visible then self.PopoverLayer.
Visible=false self.ModalLayer.Visible=false end if not changed then return end
if visible then self.WindowHost.Visible=true elseif not self.WindowHost.Visible
then self.Window.GroupTransparency=1 self.WindowShadow.GroupTransparency=1 self.
WindowAnimationScale.Scale=0.96 return end self:_Animate(self.
WindowAnimationScale,Theme.Motion.Window,{Scale=visible and 1 or 0.96})self:
_Animate(self.WindowShadow,Theme.Motion.Window,{GroupTransparency=visible and 0
or 1})self:_Animate(self.Window,Theme.Motion.Window,{GroupTransparency=visible
and 0 or 1},function()if not self._visible then self.WindowHost.Visible=false
end end)end function Library:Toggle()self:SetVisible(not self._visible)end
function Library:_ClampLauncher(position:Vector2):Vector2 local viewport=self.
Root.AbsoluteSize local size=self.MobileLauncher.AbsoluteSize local maxX=math.
max(0,viewport.X-size.X)local maxY=math.max(0,viewport.Y-size.Y)local marginX=
math.min(Theme.Sizes.ViewportMargin,maxX/2)local marginY=math.min(Theme.Sizes.
ViewportMargin,maxY/2)return Vector2.new(math.clamp(position.X,marginX,maxX-
marginX),math.clamp(position.Y,marginY,maxY-marginY))end function Library:
_BindLauncher()local button=self.MobileLauncher local function matches(input:
InputObject,drag:any):boolean return input==drag.Input or(drag.Input.
UserInputType==Enum.UserInputType.MouseButton1 and input.UserInputType==Enum.
UserInputType.MouseMovement)end local function update(input:InputObject)local
drag=self._launcherDrag if not drag then return end local delta=Vector2.new(
input.Position.X,input.Position.Y)-drag.Origin if not drag.Moved and delta.
Magnitude<6 then return end drag.Moved=true self._launcherSuppressClick=true
local position=self:_ClampLauncher(drag.Position+delta)drag.Target=position end
self:_Connect(button.InputBegan,function(input:InputObject)if(self._launcherDrag
and not self._launcherDrag.Released)or not button.Visible or self._destroyed
then return end if input.UserInputType~=Enum.UserInputType.MouseButton1 and
input.UserInputType~=Enum.UserInputType.Touch then return end self.
_launcherSuppressClick=false local viewport=self.Root.AbsoluteSize local
position=button.Position local origin=Vector2.new(position.X.Scale*viewport.X+
position.X.Offset,position.Y.Scale*viewport.Y+position.Y.Offset)self.
_launcherDrag={Input=input,Origin=Vector2.new(input.Position.X,input.Position.Y)
,Position=origin,Current=origin,Target=origin,Moved=false}end)self:_Connect(
UserInputService.InputChanged,function(input:InputObject)local drag=self.
_launcherDrag if drag and not drag.Released and matches(input,drag)then update(
input)end end)self:_Connect(UserInputService.InputEnded,function(input:
InputObject)local drag=self._launcherDrag if drag and(input==drag.Input or(drag.
Input.UserInputType==Enum.UserInputType.MouseButton1 and input.UserInputType==
Enum.UserInputType.MouseButton1))then update(input)drag.Released=true end end)
self:_Connect(UserInputService.WindowFocusReleased,function()if self.
_launcherDrag then self._launcherSuppressClick=true self._launcherDrag=nil end
end)self:_Connect(button.Activated,function()if button.Visible and not self.
_destroyed and not self._launcherSuppressClick then self:SetVisible(true)end end
)self:_Connect(RunService.RenderStepped,function(delta:number)local drag=self.
_launcherDrag if not drag then return end if not drag.Moved then if drag.
Released then self._launcherDrag=nil end return end drag.Current=drag.Current:
Lerp(drag.Target,1-math.exp(-24*math.min(delta,0.1)))button.Position=UDim2.
fromOffset(drag.Current.X,drag.Current.Y)if drag.Released and(drag.Current-drag.
Target).Magnitude<0.05 then button.Position=UDim2.fromOffset(drag.Target.X,drag.
Target.Y)self._launcherDrag=nil end end)end function Library:_BindDrag(surface:
GuiObject,headerOnly:boolean)self:_Connect(surface.InputBegan,function(input:
InputObject)local kind=input.UserInputType if(self._drag and not self._drag.
Released)or(kind~=Enum.UserInputType.MouseButton1 and kind~=Enum.UserInputType.
Touch)then return end if not self._visible or self.ModalLayer.Visible then
return end local point=Vector2.new(input.Position.X,input.Position.Y)local
hostPos=self.WindowHost.AbsolutePosition local scale=self.Scale.Scale if
headerOnly then local right=hostPos.X+self.WindowHost.AbsoluteSize.X if point.Y>
hostPos.Y+(self.Compact and Theme.Mobile.HeaderHeight or Theme.Sizes.
HeaderHeight)*scale then return end local padding=(self.Compact and Theme.Mobile
or Theme.Sizes).ContentPaddingX local actionWidth=padding+2*Theme.Sizes.
HeaderActionSize+Theme.Sizes.HeaderActionGap if point.X>right-actionWidth*scale
then return end end self:_CloseToggleOptions(true)self:_CloseAccountSettings(
true)self:_CloseDropdown()local position=self.WindowHost.Position local rootSize
=self.Root.AbsoluteSize local center=Vector2.new(position.X.Scale*rootSize.X+
position.X.Offset,position.Y.Scale*rootSize.Y+position.Y.Offset)self._drag={
input=input,origin=point,center=center,current=center,target=center,Released=
false}end)self:_Connect(surface.InputChanged,function(input:InputObject)local
drag=self._drag if drag and not drag.Released and(input.UserInputType==Enum.
UserInputType.MouseMovement or input==drag.input)then drag.target=self:
_ClampCenter(drag.center+Vector2.new(input.Position.X,input.Position.Y)-drag.
origin)end end)end function Library:_BindInteractions()self:_BindDrag(self.
Window,true)self:_Connect(UserInputService.InputChanged,function(input:
InputObject)local drag=self._drag if drag and not drag.Released and(input==drag.
input or(drag.input.UserInputType==Enum.UserInputType.MouseButton1 and input.
UserInputType==Enum.UserInputType.MouseMovement))then drag.target=self:
_ClampCenter(drag.center+Vector2.new(input.Position.X,input.Position.Y)-drag.
origin)end end)self:_Connect(UserInputService.InputEnded,function(input:
InputObject)local drag=self._drag if drag and(input==drag.input or(input.
UserInputType==Enum.UserInputType.MouseButton1 and drag.input.UserInputType==
Enum.UserInputType.MouseButton1))then drag.Released=true end end)self:_Connect(
UserInputService.WindowFocusReleased,function()self._drag=nil end)self:_Connect(
RunService.RenderStepped,function(delta:number)local drag=self._drag if drag
then if not drag.Started then if(drag.target-drag.center).Magnitude<2 then if
drag.Released then self._drag=nil end return end drag.Started=true self._moved=
true end local nextPosition=drag.current:Lerp(drag.target,1-math.exp(-24*math.
min(delta,0.1)))drag.current=nextPosition self.WindowHost.Position=UDim2.
fromOffset(nextPosition.X,nextPosition.Y)if drag.Released and(nextPosition-drag.
target).Magnitude<0.05 then self.WindowHost.Position=UDim2.fromOffset(drag.
target.X,drag.target.Y)self._drag=nil end end end)self:_Connect(UserInputService
.InputBegan,function(input:InputObject,processed:boolean)if self._keyCapture or
self._keyCaptureInput==input or processed or UserInputService:GetFocusedTextBox(
)then return end if input.KeyCode==Enum.KeyCode.Escape and self._popup then self
:_ClosePopup(true)return end if input.KeyCode==Enum.KeyCode.Escape and self.
_toggleOptions and not self._openDropdown then self:_CloseToggleOptions()return
end if input.KeyCode==Enum.KeyCode.Escape and self._settingsOpen and not self.
_openDropdown then self:_CloseAccountSettings()return end if input.KeyCode==Enum
.KeyCode.Insert or input.KeyCode==Enum.KeyCode.Delete then self:Toggle()end end)
self:_BindLauncher()end function Library:CreateWindow(config:{title:string?,
subtitle:string?,theme:string?,gameName:string?,translations:any,configuration:
any}):any assert(type(config)=='table',
'CreateWindow expects a configuration table')local theme=if config.theme==nil or
config.theme==''then DefaultTheme else config.theme theme=themeName(theme)
assert(type(theme)=='string'and Palettes[theme]~=nil,'Unknown theme: '..
tostring(theme))assert(config.gameName==nil or(type(config.gameName)=='string'
and#config.gameName>0 and#config.gameName<=120),'gameName must be 1-120 bytes')
assert(config.translations==nil or type(config.translations)=='table',
'translations must be a table')local translations=config.translations or{}local
translationError=nil if config.translations==nil and config.gameName then local
ok,result=pcall(function()local encoded=config.gameName:gsub('([^%w_%-%.~])',
function(char)return string.format('%%%02X',string.byte(char))end)local source=
game:HttpGet(
[[https://raw.githubusercontent.com/454244513/Moon/main/script/library/translations/]]
..encoded..'.luau')local chunk,issue=loadstring(source)assert(chunk,issue)local
catalog=chunk()assert(type(catalog)=='table',
'Translation catalog must return a table')return catalog end)if ok then
translations=result else translationError=tostring(result)end end local title,
subtitle=config.title,config.subtitle assert(RunService:IsClient(),
'CreateWindow must run in a LocalScript on the client')local player=Players.
LocalPlayer assert(player,'LocalPlayer unavailable')assert(type(gethui)==
'function','gethui unavailable')local guiParent=gethui()assert(typeof(guiParent)
=='Instance','gethui must return an Instance')for _,child in guiParent:
GetChildren()do assert(not(child:IsA('ScreenGui')and(child:GetAttribute('MoonUI'
)==true or child.Name=='MoonUI')),
[[MoonUI already exists; destroy the old window before creating another]])end
local self:any=setmetatable({},Library)self._connections={}self._columns={}self.
_groups={}self._components={}self._visualTweens={}self._motionConnections={}self
._tabs={}self._toasts={}self._toastSerial=0 self._destroyed=false self._moved=
false self.Title=title or'Moon'self.Subtitle=subtitle or'UI LIBRARY / PREVIEW'
self.Player=player self.Translations=translations self.TranslationError=
translationError self.Language=defaultLanguage(player)self.TouchEnabled=
UserInputService.TouchEnabled self.Gui=create('ScreenGui',{Name=game:GetService(
'HttpService'):GenerateGUID(),ResetOnSpawn=false,IgnoreGuiInset=true,
DisplayOrder=2147483647,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})windows[self
.Gui]=self self.ThemeName=theme self.Gui:SetAttribute('MoonUI',true)self.Gui:
SetAttribute('MoonTheme',self.ThemeName)self.Gui:SetAttribute('MoonLanguage',
self.Language)self.Root=frame('Root',self.Gui,UDim2.fromScale(1,1))self.
WindowHost=frame('WindowHost',self.Root,UDim2.fromOffset(Theme.Sizes.BaseWidth,
Theme.Sizes.BaseHeight),UDim2.fromScale(0.5,0.5))self.WindowHost.AnchorPoint=
Vector2.new(0.5,0.5)self.WindowHost.ZIndex=Theme.Layers.Window self.WindowHost.
Visible=false self.Scale=create('UIScale',{Parent=self.WindowHost,Scale=Theme.
Sizes.UIScale})self.WindowVisual=frame('WindowVisual',self.WindowHost,UDim2.
fromScale(1,1),UDim2.fromScale(0.5,0.5))self.WindowVisual.AnchorPoint=Vector2.
new(0.5,0.5)self.WindowAnimationScale=create('UIScale',{Parent=self.WindowVisual
,Scale=0.96})self.WindowShadow=create('CanvasGroup',{Name='WindowShadow',Parent=
self.WindowVisual,Size=UDim2.new(1,24,1,24),Position=UDim2.fromOffset(-12,-10),
BackgroundTransparency=1,BorderSizePixel=0,GroupTransparency=1,ZIndex=1})
shadowLayers(self.WindowShadow)self.Window=create('CanvasGroup',{Name='Window',
Parent=self.WindowVisual,Size=UDim2.fromScale(1,1),Position=UDim2.fromScale(0.5,
0.5),AnchorPoint=Vector2.new(0.5,0.5),BorderSizePixel=0,GroupTransparency=1,
ZIndex=2})paint(self.Window,'BackgroundColor3','Background')self.Window.
BackgroundTransparency=Theme.Transparency.Background self.Window.Active=true
self.Window.ClipsDescendants=true corner(self.Window,Theme.Radius.Window)stroke(
self.Window,'WindowBorder')self.Sidebar=frame('Sidebar',self.Window,UDim2.new(0,
Theme.Sizes.SidebarWidth,1,0))paint(self.Sidebar,'BackgroundColor3','Sidebar')
self.Sidebar.BackgroundTransparency=Theme.Transparency.Sidebar corner(self.
Sidebar,Theme.Radius.Window)local mask=frame('SquareRightCorners',self.Sidebar,
UDim2.new(0,Theme.Radius.Window,1,0),UDim2.new(1,-Theme.Radius.Window,0,0))
paint(mask,'BackgroundColor3','Sidebar')mask.BackgroundTransparency=Theme.
Transparency.Sidebar local rule=frame('Divider',self.Sidebar,UDim2.new(0,1,1,0),
UDim2.new(1,-1,0,0))paint(rule,'BackgroundColor3','Border')rule.
BackgroundTransparency=0 self.Content=frame('Content',self.Window,UDim2.new(1,-
Theme.Sizes.SidebarWidth,1,0),UDim2.fromOffset(Theme.Sizes.SidebarWidth,0))for _
,name in{'Settings','Options','Popover','Modal','Toast'}do local layer=frame(
name..'Layer',self.Root,UDim2.fromScale(1,1))layer.ZIndex=Theme.Layers[name]
layer.Visible=false self[name..'Layer']=layer end self.MobileLauncher=create(
'TextButton',{Name='MobileLauncher',Parent=self.Root,Size=UDim2.fromOffset(Theme
.Sizes.LauncherSize,Theme.Sizes.LauncherSize),Position=UDim2.new(1,-20-Theme.
Sizes.LauncherSize,0,20),BackgroundColor3='HeaderAction',BackgroundTransparency=
0,BorderSizePixel=0,Text='Moon',Font=Enum.Font.GothamMedium,TextSize=8*Theme.
Sizes.FontScale,TextColor3='Text',AutoButtonColor=false,ZIndex=60,Visible=false}
)corner(self.MobileLauncher,7)stroke(self.MobileLauncher,'HeaderActionBorder')
self.Gui.Parent=guiParent self:_Connect(self.Gui.Destroying,function()self:
Destroy()end)self:_Connect(UserInputService:GetPropertyChangedSignal(
'MouseEnabled'),function()self:_UpdateMouse()end)self:_Connect(self.Gui:
GetPropertyChangedSignal('Enabled'),function()self:_UpdateMouse()end)self:
_BindInteractions()self:_InitAdvancedLayers()self:_Connect(self.Root:
GetPropertyChangedSignal('AbsoluteSize'),function()self:_ApplyLayout()end)self:
_ApplyLayout()self:SetVisible(not self.TouchEnabled,self.TouchEnabled)self:
_InitConfiguration(config.configuration)return self end function Library:
CreateSidebar(config:{parent:Instance?}):any assert(type(config)=='table',
'CreateSidebar expects a configuration table')local parent=config.parent assert(
not self._destroyed,'Window destroyed')if self.Navigation then return{
BrandHeader=self.BrandHeader,Navigation=self.Navigation,Account=self.Account}end
local target=parent or self.Sidebar assert(target==self.Sidebar,
'CreateSidebar expects window.Sidebar')self.BrandHeader=frame('BrandHeader',
target,UDim2.new(1,0,0,Theme.Sizes.HeaderHeight))self.BrandTitle=label(self.
BrandHeader,'Title',self.Title,14,'Text',UDim2.new(1,-48,0,30),UDim2.fromOffset(
24,10))self.BrandTitle.Font=Enum.Font.GothamMedium self.BrandSubtitle=label(self
.BrandHeader,'Subtitle',self.Subtitle,9,'TextMuted',UDim2.new(1,-48,0,20),UDim2.
fromOffset(24,42))local brandDivider=frame('BrandDivider',self.BrandHeader,UDim2
.new(1,0,0,1),UDim2.new(0,0,1,-1))paint(brandDivider,'BackgroundColor3','Border'
)brandDivider.BackgroundTransparency=0 self.Navigation=create('ScrollingFrame',{
Name='Navigation',Parent=target,Size=UDim2.new(1,0,1,-152),Position=UDim2.
fromOffset(0,76),BackgroundTransparency=1,BorderSizePixel=0,CanvasSize=UDim2.
new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=3,
ScrollBarImageColor3='Border',ScrollingDirection=Enum.ScrollingDirection.Y,
ClipsDescendants=true})self.NavigationPadding=create('UIPadding',{Parent=self.
Navigation,PaddingLeft=UDim.new(0,12),PaddingRight=UDim.new(0,12),PaddingTop=
UDim.new(0,10),PaddingBottom=UDim.new(0,10)})list(self.Navigation,4)self.Account
=frame('Account',target,UDim2.new(1,0,0,76),UDim2.fromScale(0,1))self.Account.
AnchorPoint=Vector2.new(0,1)local accountCard=frame('AccountCard',self.Account,
UDim2.new(1,-20,1,-12),UDim2.fromOffset(10,6))paint(accountCard,
'BackgroundColor3','Group')accountCard.BackgroundTransparency=0 corner(
accountCard,Theme.Radius.Group)stroke(accountCard,'GroupBorder')local line=
frame('Divider',self.Account,UDim2.new(1,0,0,1))paint(line,'BackgroundColor3',
'Border')line.BackgroundTransparency=0 self.Avatar=create('ImageLabel',{Name=
'Avatar',Parent=self.Account,Size=UDim2.fromOffset(35,35),Position=UDim2.
fromOffset(20,20),BackgroundColor3='Control',BackgroundTransparency=0,
BorderSizePixel=0,Image=string.format(
'rbxthumb://type=AvatarHeadShot&id=%d&w=150&h=150',self.Player.UserId),ScaleType
=Enum.ScaleType.Crop})create('UICorner',{Parent=self.Avatar,CornerRadius=UDim.
new(0.5,0)})self.AccountName=label(self.Account,'Username',self.Player.
DisplayName,12,'Text',UDim2.new(1,-80,0,24),UDim2.fromOffset(66,15))self.
AccountExpiry=label(self.Account,'Expiry','@'..self.Player.Name,10,'TextMuted',
UDim2.new(1,-80,0,20),UDim2.fromOffset(66,40))self.AccountButton=create(
'TextButton',{Name='AccountButton',Parent=self.Account,Size=UDim2.new(1,-20,1,-
12),Position=UDim2.fromOffset(10,6),BackgroundTransparency=1,Text='',
BorderSizePixel=0,AutoButtonColor=false,ZIndex=3})self:_Connect(self.
AccountButton.MouseEnter,function()self:_Animate(accountCard,Theme.Motion.Fast,{
BackgroundColor3='Hover'})end)self:_Connect(self.AccountButton.MouseLeave,
function()self:_Animate(accountCard,Theme.Motion.Fast,{BackgroundColor3='Group'}
)end)self:_Connect(self.AccountButton.Activated,function()if self._settingsOpen
then self:_CloseAccountSettings()else self:OpenAccountSettings()end end)self:
_BindDrag(self.BrandHeader,true)self:_ApplyLayout()return{BrandHeader=self.
BrandHeader,Navigation=self.Navigation,Account=self.Account}end function Library
:CreateContentArea(config:{parent:Instance?}):any assert(type(config)=='table',
'CreateContentArea expects a configuration table')local parent=config.parent
assert(not self._destroyed,'Window destroyed')if self.ContentScroll then return{
Header=self.Header,ContentScroll=self.ContentScroll}end local target=parent or
self.Content assert(target==self.Content,
'CreateContentArea expects window.Content')self.Header=frame('Header',target,
UDim2.new(1,0,0,Theme.Sizes.HeaderHeight))self.Header.Active=true self.
HeaderTitle=label(self.Header,'Title','Overview',14,'Text',UDim2.new(1,-220,1,0)
,UDim2.fromOffset(26,0))self.HeaderTitle.Font=Enum.Font.GothamMedium self.
HeaderSubtitle=label(self.Header,'Subtitle',self.Title..' / Overview',9,
'TextMuted',UDim2.new(1,-150,0,18),UDim2.fromOffset(18,39))local rule=frame(
'Divider',self.Header,UDim2.new(1,0,0,1),UDim2.new(0,0,1,-1))paint(rule,
'BackgroundColor3','Border')rule.BackgroundTransparency=0 local function 
headerButton(name:string,text:string,hover:string,hoverText:string):TextButton
local button=create('TextButton',{Name=name,Parent=self.Header,Size=UDim2.
fromOffset(Theme.Sizes.HeaderActionSize,Theme.Sizes.HeaderActionSize),
AnchorPoint=Vector2.new(1,0.5),BackgroundColor3='HeaderAction',
BackgroundTransparency=0,Text=text,TextColor3='TextSecondary',TextSize=10.5*
Theme.Sizes.FontScale,Font=Enum.Font.GothamMedium,BorderSizePixel=0,
AutoButtonColor=false})corner(button,Theme.Radius.Control)stroke(button,
'HeaderActionBorder').Transparency=0.8 self:_Connect(button.MouseEnter,function(
)self:_Animate(button,Theme.Motion.Fast,{BackgroundColor3=hover,TextColor3=
hoverText})end)self:_Connect(button.MouseLeave,function()self:_Animate(button,
Theme.Motion.Fast,{BackgroundColor3='HeaderAction',TextColor3='TextSecondary'})
end)return button end self.CloseButton=headerButton('CloseButton','\u{2212}',
'HeaderActionHover','Text')self.DestroyButton=headerButton('DestroyButton',
'\u{d7}','DestroyActionHover','Danger')local padding=(self.Compact and Theme.
Mobile or Theme.Sizes).ContentPaddingX self.CloseButton.Position=UDim2.new(1,-
padding-Theme.Sizes.HeaderActionSize-Theme.Sizes.HeaderActionGap,0.5,0)self.
DestroyButton.Position=UDim2.new(1,-padding,0.5,0)self:_Connect(self.CloseButton
.Activated,function()if not self._popup then self:SetVisible(false,true)end end)
self:_Connect(self.DestroyButton.Activated,function()if self._popup then return
end self:ShowPopup({title='Close Moon?',message=
[[This will destroy the interface and release its controls. Run the script again to reopen it.]]
,confirmCallback=function()self:Destroy()end})end)self.ContentScroll=create(
'ScrollingFrame',{Name='ContentScroll',Parent=target,Size=UDim2.new(1,0,1,-76),
Position=UDim2.fromOffset(0,76),BackgroundTransparency=1,BorderSizePixel=0,
CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,
ScrollBarThickness=5,ScrollBarImageColor3='Border',ScrollingDirection=Enum.
ScrollingDirection.Y,ClipsDescendants=true})create('UIPadding',{Parent=self.
ContentScroll,PaddingBottom=UDim.new(0,Theme.Sizes.ContentPaddingBottom)})self:
_Connect(self.ContentScroll:GetPropertyChangedSignal('CanvasPosition'),function(
)self:_CloseDropdown()end)self:_BindDrag(self.Header,true)self:_ApplyLayout()
return{Header=self.Header,ContentScroll=self.ContentScroll}end function Library:
CreateColumns(config:{parent:Instance?}):any assert(type(config)=='table',
'CreateColumns expects a configuration table')local parent=config.parent assert(
not self._destroyed,'Window destroyed')local target=parent or self.ContentScroll
assert(target and target:IsA('GuiObject'),
[[CreateContentArea must be called first, or provide a GuiObject parent]])for _,
record in self._columns do if record.Parent==target then return record end end
local columns=frame('Columns',target,UDim2.new(1,-52,0,0),UDim2.fromOffset(26,23
))columns.AutomaticSize=Enum.AutomaticSize.Y local layout=list(columns,Theme.
Sizes.ColumnGap,Enum.FillDirection.Horizontal)local main=frame('MainColumn',
columns,UDim2.new(0.5,-9.5,0,0))main.AutomaticSize=Enum.AutomaticSize.Y main.
LayoutOrder=1 local other=frame('OtherColumn',columns,UDim2.new(0.5,-9.5,0,0))
other.AutomaticSize=Enum.AutomaticSize.Y other.LayoutOrder=2 local mainLayout=
list(main,Theme.Sizes.GroupGap)local otherLayout=list(other,Theme.Sizes.GroupGap
)local record={Parent=target,Columns=columns,MainColumn=main,OtherColumn=other,
Layout=layout,MainLayout=mainLayout,OtherLayout=otherLayout}table.insert(self.
_columns,record)self:_ApplyLayout()return record end function Library:
_ApplyLayout()if self._destroyed then return end local viewport=self.Root.
AbsoluteSize if viewport.X<=0 or viewport.Y<=0 then return end if self.
_settingsOpen then self:_CloseAccountSettings(true)end self:_CloseToggleOptions(
true)self._launcherDrag=nil local launcherPosition=self.MobileLauncher.Position
local launcher=self:_ClampLauncher(Vector2.new(launcherPosition.X.Scale*viewport
.X+launcherPosition.X.Offset,launcherPosition.Y.Scale*viewport.Y+
launcherPosition.Y.Offset))self.MobileLauncher.Position=UDim2.fromOffset(
launcher.X,launcher.Y)self._drag=nil self:_CloseDropdown()self:_CancelSlider()
self.Compact=viewport.X<=Theme.Mobile.Breakpoint local dimensions=self.Compact
and Theme.Mobile or Theme.Sizes local scale=Theme.Sizes.UIScale local width=math
.min(Theme.Sizes.BaseWidth,(viewport.X-36)/scale)local height=math.min(Theme.
Sizes.BaseHeight,(viewport.Y-40)/scale)if self.Compact then width=(viewport.X-24
)/scale height=math.min(Theme.Mobile.MaxLogicalHeight,(viewport.Y-(viewport.Y<
420 and 24 or Theme.Mobile.WindowReservedHeight))/scale)end self.WindowHost.Size
=UDim2.fromOffset(math.max(1,width),math.max(1,height))self.Sidebar.Size=UDim2.
new(0,dimensions.SidebarWidth,1,0)self.Content.Size=UDim2.new(1,-dimensions.
SidebarWidth,1,0)self.Content.Position=UDim2.fromOffset(dimensions.SidebarWidth,
0)if self.BrandHeader then self.BrandHeader.Size=UDim2.new(1,0,0,dimensions.
HeaderHeight)self.BrandTitle.Position=UDim2.fromOffset(self.Compact and 4 or 24,
self.Compact and 17 or 10)self.BrandTitle.Size=UDim2.new(1,self.Compact and-8 or
-48,0,30)self.BrandTitle.TextSize=(self.Compact and 11 or 14)*Theme.Sizes.
FontScale self.BrandTitle.TextXAlignment=self.Compact and Enum.TextXAlignment.
Center or Enum.TextXAlignment.Left self.BrandSubtitle.Visible=not self.Compact
self.Navigation.Position=UDim2.fromOffset(0,dimensions.HeaderHeight)self.
Navigation.Size=UDim2.new(1,0,1,-dimensions.HeaderHeight-76)self.
NavigationPadding.PaddingLeft=UDim.new(0,self.Compact and 8 or 12)self.
NavigationPadding.PaddingRight=self.NavigationPadding.PaddingLeft self.Avatar.
Position=if self.Compact then UDim2.new(0.5,-17.5,0,20)else UDim2.fromOffset(20,
20)self.AccountName.Visible=not self.Compact self.AccountExpiry.Visible=not self
.Compact end if self.Header then self.Header.Size=UDim2.new(1,0,0,dimensions.
HeaderHeight)self.HeaderTitle.Position=UDim2.fromOffset(dimensions.
ContentPaddingX,self.Compact and 0 or 8)self.HeaderTitle.Size=UDim2.new(1,-(2*
dimensions.ContentPaddingX+2*Theme.Sizes.HeaderActionSize+Theme.Sizes.
HeaderActionGap),self.Compact and 1 or 0,self.Compact and 0 or 30)self.
HeaderSubtitle.Visible=not self.Compact self.HeaderSubtitle.Position=UDim2.
fromOffset(dimensions.ContentPaddingX,42)self.HeaderSubtitle.Size=UDim2.new(1,
self.HeaderTitle.Size.X.Offset,0,20)self.CloseButton.Position=UDim2.new(1,-
dimensions.ContentPaddingX-Theme.Sizes.HeaderActionSize-Theme.Sizes.
HeaderActionGap,0.5,0)self.DestroyButton.Position=UDim2.new(1,-dimensions.
ContentPaddingX,0.5,0)self.ContentScroll.Position=UDim2.fromOffset(0,dimensions.
HeaderHeight)self.ContentScroll.Size=UDim2.new(1,0,1,-dimensions.HeaderHeight)
for _,tab in self._tabs do tab.Fade.Position=UDim2.fromOffset(0,dimensions.
HeaderHeight)tab.Fade.Size=UDim2.new(1,0,1,-dimensions.HeaderHeight)tab.Button.
Size=UDim2.new(1,0,0,dimensions.TabHeight)tab.Label.Visible=true self:
_BindLocale(tab.Label,'Text',tab.Name)tab.Label.Position=self.Compact and UDim2.
fromOffset(6,0)or UDim2.fromOffset(17,0)tab.Label.Size=UDim2.new(1,self.Compact
and-12 or-30,1,0)tab.Label.TextSize=(self.Compact and 10 or 12)*Theme.Sizes.
FontScale tab.Label.TextXAlignment=self.Compact and Enum.TextXAlignment.Center
or Enum.TextXAlignment.Left end end self:_ResizeAdvancedLayers()for _,record in
self._columns do record.Columns.Position=UDim2.fromOffset(dimensions.
ContentPaddingX,dimensions.ContentPaddingTop)record.Columns.Size=UDim2.new(1,-2*
dimensions.ContentPaddingX,0,0)record.Layout.FillDirection=Enum.FillDirection.
Horizontal record.Layout.Padding=UDim.new(0,dimensions.ColumnGap)local
columnSize=UDim2.new(0.5,-dimensions.ColumnGap/2,0,0)record.MainColumn.Size=
columnSize record.OtherColumn.Size=columnSize record.MainLayout.Padding=UDim.
new(0,dimensions.GroupGap)record.OtherLayout.Padding=UDim.new(0,dimensions.
GroupGap)end for _,group in self._groups do if group.Frame.Parent then group.
Header.Size=UDim2.new(1,0,0,dimensions.GroupHeaderHeight)group.Padding.
PaddingLeft=UDim.new(0,dimensions.GroupPaddingX)group.Header.Title.Position=
UDim2.fromOffset(dimensions.GroupPaddingX,0)group.Header.Title.Size=UDim2.new(1,
-2*dimensions.GroupPaddingX,1,0)group.Padding.PaddingRight=UDim.new(0,dimensions
.GroupPaddingX)group.Padding.PaddingTop=UDim.new(0,dimensions.GroupPaddingTop)
group.Padding.PaddingBottom=UDim.new(0,dimensions.GroupPaddingBottom)group.
Layout.Padding=UDim.new(0,dimensions.ControlGap)end end for _,component in self.
_components do if not component._dead and component.Resize then component.
Resize()end end if self._moved then local center=self:_ClampCenter(self.
WindowHost.AbsolutePosition+self.WindowHost.AbsoluteSize/2-self.Root.
AbsolutePosition)self.WindowHost.Position=UDim2.fromOffset(center.X,center.Y)end
end local function invoke(callback:any,value:any,...:any)if callback then task.
spawn(callback,value,...)end end local function finite(value:any):boolean return
type(value)=='number'and value==value and math.abs(value)<math.huge end function
Library:_Component(row:Frame):any local owner=self local component:any={Row=row,
_dead=false,_connections={},_tweens={},_tweenGoals={}}function component:Connect
(signal:any,fn:any)local connection=signal:Connect(fn)table.insert(self.
_connections,connection)return connection end function component:Tween(instance:
Instance,duration:number,goals:{[string]:any},instant:boolean?)self._tweenGoals[
instance]=goals goals=resolveGoals(instance,goals)local previous=self._tweens[
instance]if previous then previous:Cancel()previous:Destroy()end self._tweens[
instance]=nil if instant then for key,value in goals do(instance::any)[key]=
value end else local tween=TweenService:Create(instance,TweenInfo.new(duration,
Theme.Motion.EasingStyle,Theme.Motion.EasingDirection),goals)self._tweens[
instance]=tween tween:Play()end end function component:Destroy()if self._dead
then return end self._dead=true if self.Colorpicker then self.Colorpicker:
Destroy()end if owner._keyCapture==self then owner._keyCapture=nil end if self.
OptionsPanel then if owner._toggleOptions==self or owner._closingToggleOptions==
self then owner:_CloseToggleOptions(true)end for _,child in owner._components do
if not child._dead and child.Row:IsDescendantOf(self.OptionsPanel)then child:
Destroy()end end owner:_CancelMotionTree(self.OptionsPanel)self.OptionsPanel:
Destroy()end if owner._openDropdown and owner._openDropdown.Owner==self then
owner:_CloseDropdown()end if owner._sliderDrag and owner._sliderDrag.Owner==self
then owner:_CancelSlider()end for _,connection in self._connections do
connection:Disconnect()end for _,tween in self._tweens do tween:Cancel()tween:
Destroy()end table.clear(self._connections)table.clear(self._tweens)table.clear(
self._tweenGoals)row:Destroy()end component:Connect(row.Destroying,function()
component:Destroy()end)table.insert(self._components,component)return component
end function Library:_Row(parent:Instance,name:string,height:number):Frame
assert(not self._destroyed,'Window destroyed')assert(parent:IsA('GuiObject')and(
parent:IsDescendantOf(self.Window)or(self.SettingsPanel and parent:
IsDescendantOf(self.SettingsPanel))or(self.OptionsLayer and parent:
IsDescendantOf(self.OptionsLayer))),'Control parent must belong to this window')
local row=frame(name,parent,UDim2.new(1,0,0,height))local order=parent:
GetAttribute('NextLayoutOrder')or 0 row.LayoutOrder=order parent:SetAttribute(
'NextLayoutOrder',order+1)return row end function Library:CreateGroup(config:{
parent:Instance,title:string}):Frame assert(type(config)=='table',
'CreateGroup expects a configuration table')local parent,titleText=config.parent
,config.title local group=self:_Row(parent,'Group',0)group:SetAttribute(
'ConfigScope',titleText)group.AutomaticSize=Enum.AutomaticSize.Y paint(group,
'BackgroundColor3','Group')group.BackgroundTransparency=Theme.Transparency.Group
corner(group,Theme.Radius.Group)stroke(group,'GroupBorder')list(group,0)local
dimensions=self.Compact and Theme.Mobile or Theme.Sizes local header=frame(
'Header',group,UDim2.new(1,0,0,dimensions.GroupHeaderHeight))header.LayoutOrder=
1 label(header,'Title',titleText,11,'TextSecondary',UDim2.new(1,-2*dimensions.
GroupPaddingX,1,0),UDim2.fromOffset(dimensions.GroupPaddingX,0))local divider=
frame('Divider',header,UDim2.new(1,0,0,1),UDim2.new(0,0,1,-1))paint(divider,
'BackgroundColor3','GroupBorder')divider.BackgroundTransparency=0.4 local body=
frame('Body',group,UDim2.new(1,0,0,0))body.LayoutOrder=2 body.AutomaticSize=Enum
.AutomaticSize.Y local padding=create('UIPadding',{Parent=body,PaddingLeft=UDim.
new(0,dimensions.GroupPaddingX),PaddingRight=UDim.new(0,dimensions.GroupPaddingX
),PaddingTop=UDim.new(0,dimensions.GroupPaddingTop),PaddingBottom=UDim.new(0,
dimensions.GroupPaddingBottom)})local bodyLayout=list(body,dimensions.ControlGap
)table.insert(self._groups,{Frame=group,Header=header,Padding=padding,Layout=
bodyLayout})return body end local function guiScale(instance:any):number local
scale=1 while instance and instance:IsA('GuiObject')do for _,child in instance:
GetChildren()do if child.ClassName=='UIScale'then scale*=child.Scale end end
instance=instance.Parent end return math.max(scale,0.001)end function Library:
_AttachTag(component:any,config:any)local text=config.tag if text==nil then
return end assert(type(text)=='string'and#text>0 and#text<=64,
'Control tag must be a string from 1 to 64 bytes')local row=component.Row local
caption=row:FindFirstChild('Label')assert(caption,'Control tag requires a title'
)local tag=label(row,'Tag',text,9,'Danger',UDim2.fromOffset(0,22))tag.
TextTruncate=Enum.TextTruncate.None tag.TextXAlignment=Enum.TextXAlignment.
Center tag.BackgroundTransparency=0.9 paint(tag,'BackgroundColor3','Danger')
corner(tag,4)component.Tag=tag local resize=component.Resize local resizing=
false component.Resize=function()if component._dead or resizing then return end
resizing=true local scale=guiScale(tag)local width=math.ceil(tag.TextBounds.X/
scale)+20 tag.Size=UDim2.fromOffset(width,22)if resize then resize()end local
size=caption.Size local available=math.max(0,caption.Parent.AbsoluteSize.X/scale
*size.X.Scale+size.X.Offset)tag.AnchorPoint=Vector2.new(0,0.5)tag.Position=UDim2
.new(caption.Position.X.Scale,caption.Position.X.Offset+math.min(caption.
TextBounds.X/scale,available)+8,caption.Position.Y.Scale+size.Y.Scale/2,caption.
Position.Y.Offset+size.Y.Offset/2)resizing=false end local function refresh()
component.Resize()end component:Connect(tag:GetPropertyChangedSignal(
'TextBounds'),refresh)component:Connect(tag:GetPropertyChangedSignal(
'AbsoluteSize'),refresh)component:Connect(caption:GetPropertyChangedSignal(
'TextBounds'),refresh)component:Connect(caption:GetPropertyChangedSignal(
'AbsoluteSize'),refresh)component.Resize()end function Library:_Describe(
component:any,config:any)local text=config.description if text==nil or text==''
then return end assert(type(text)=='string'and#text<=2048,
'Control description must be a string up to 2048 bytes')local row=component.Row
row.AutomaticSize=Enum.AutomaticSize.Y local originalSize=row.Size local body=
frame('ControlBody',row,originalSize)for _,child in row:GetChildren()do if child
~=body and child:IsA('GuiObject')then child.Parent=body end end local
description=label(row,'Description',text,10,'TextMuted',UDim2.new(1,0,0,0))
description.AutomaticSize=Enum.AutomaticSize.Y description.TextWrapped=true
description.TextTruncate=Enum.TextTruncate.None component.Description=
description local resize=component.Resize local resizing=false component.Resize=
function()if component._dead or resizing then return end resizing=true if resize
then resize()else row.Size=originalSize end local size=row.Size body.Size=UDim2.
new(1,0,size.Y.Scale,size.Y.Offset)description.Position=UDim2.new(0,0,size.Y.
Scale,size.Y.Offset+3)resizing=false end component.Resize()end
local validateColorpicker
function Library:
CreateToggle(config:{tag:string?,description:string?,flag:string?,persist:
boolean?,parent:Instance,text:string,default:boolean,callback:any,options:any,colorpicker:any?}):
any assert(type(config)=='table','CreateToggle expects a configuration table')
if config.colorpicker~=nil then validateColorpicker(config.colorpicker)end
local selfOwner=self local parent,text,defaultState,callback=config.parent,
config.text,config.default,config.callback assert(type(defaultState)=='boolean',
'Toggle default must be boolean')assert(callback==nil or type(callback)==
'function','Callback must be a function')assert(config.options==nil or config.
options==true or type(config.options)=='function',
'Toggle options must be true or a function')local row=self:_Row(parent,
'ToggleRow',Theme.Sizes.ToggleRowHeight)local caption=label(row,'Label',text,12,
'Text',UDim2.new(1,-55,1,0))local button=create('TextButton',{Name=
'ToggleButton',Parent=row,Size=UDim2.fromOffset(29,16),AnchorPoint=Vector2.new(1
,0.5),Position=UDim2.fromScale(1,0.5),BackgroundColor3='Control',BorderSizePixel
=0,Text='',AutoButtonColor=false})create('UICorner',{Parent=button,CornerRadius=
UDim.new(1,0)})local knob=frame('Knob',button,UDim2.fromOffset(10,10),UDim2.new(
0,3,0.5,0))knob.AnchorPoint=Vector2.new(0,0.5)paint(knob,'BackgroundColor3',
'ToggleKnobOff')knob.BackgroundTransparency=0 create('UICorner',{Parent=knob,
CornerRadius=UDim.new(1,0)})local component=self:_Component(row)component.Button
=button component.Knob=knob component.Value=defaultState local owner=self
function component:Set(value:boolean,notify:boolean?,instant:boolean?)assert(
type(value)=='boolean','Toggle value must be boolean')if self._dead then return
end local changed=self.Value~=value self.Value=value row:SetAttribute('Value',
value)local dimensions=owner.Compact and Theme.Mobile or Theme.Sizes self:Tween(
button,0.15,{BackgroundColor3=value and'ToggleOn'or'ToggleOff'},instant)self:
Tween(knob,0.15,{BackgroundColor3=value and'ToggleKnobOn'or'ToggleKnobOff',
Position=value and UDim2.new(1,-dimensions.ToggleKnobSize-4,0.5,0)or UDim2.new(0
,4,0.5,0)},instant)if changed and notify then selfOwner:_ControlChanged(
component)invoke(callback,value)end end component.Resize=function()local
dimensions=self.Compact and Theme.Mobile or Theme.Sizes row.Size=UDim2.new(1,0,0
,dimensions.ToggleRowHeight)button.Size=UDim2.fromOffset(dimensions.ToggleWidth,
dimensions.ToggleHeight)knob.Size=UDim2.fromOffset(dimensions.ToggleKnobSize,
dimensions.ToggleKnobSize)caption.Size=UDim2.new(1,-dimensions.ToggleWidth-(
component.OptionsButton and 46 or 13)-(component.Colorpicker and not component.Colorpicker._dead and 37 or 0)-(component.Tag and component.Tag.Size.X.
Offset+8 or 0),1,0)if component.OptionsButton then component.OptionsButton.
Position=UDim2.new(1,-dimensions.ToggleWidth-8-(component.Colorpicker and not component.Colorpicker._dead and 37 or 0),0.5,0)end component:Set(component
.Value,false,true)end component:Connect(button.Activated,function()component:
Set(not component.Value,true)end)component.Resize()self:_RegisterConfig(
component,config,'toggle')if config.options then self:_CreateToggleOptions(
component,config)component.Resize()end
if config.colorpicker then
	local pickerConfig=table.clone(config.colorpicker)
	pickerConfig.parent=row pickerConfig.text=text..'/Color'
	if config.persist==false then pickerConfig.persist=false end
	local ok,picker=pcall(function()return self:CreateColorpicker(pickerConfig)end)
	if not ok then component:Destroy()error(picker,0)end
	component.Colorpicker=picker
	picker.Row:FindFirstChild('Label').Visible=false
	picker.Row.AnchorPoint=Vector2.new(1,0.5)
	picker.Resize=function()
		local dimensions=self.Compact and Theme.Mobile or Theme.Sizes
		picker.Row.Size=UDim2.fromOffset(29,22)
		picker.Row.Position=UDim2.new(1,-dimensions.ToggleWidth-8,0.5,0)
	end
	picker.Resize()component.Resize()
end
self:_AttachTag(component,config)self:
_Describe(component,config)return component end function Library:
_CloseToggleOptions(instant:boolean?)local component=self._toggleOptions or(
instant and self._closingToggleOptions)if not component then return end self.
_toggleOptions=nil self._closingToggleOptions=component self:_CloseDropdown(true
)self:_CancelSlider()local panel=component.OptionsPanel local focused=
UserInputService:GetFocusedTextBox()if focused and focused:IsDescendantOf(panel)
then focused:ReleaseFocus()end component.OptionsButton:SetAttribute('Expanded',
false)local function finish()if self._closingToggleOptions==component then self.
_closingToggleOptions=nil end panel.Visible=false if not self._toggleOptions
then self.OptionsLayer.Visible=false end end if instant then self:
_CancelMotionTree(panel)panel.GroupTransparency=1 finish()else self:_Animate(
panel,Theme.Motion.Exit,{GroupTransparency=1,Position=panel.Position+UDim2.
fromOffset(0,6)},finish)end end function Library:_PositionToggleOptions(
component:any)local size,margin=self.Root.AbsoluteSize,Theme.Sizes.
ViewportMargin local height=Theme.Sizes.ToggleOptionsHeight local scale=math.
min(self.Scale.Scale,math.max(1,size.X-margin*2)/320,math.max(1,size.Y-margin*2)
/height)component.OptionsScale.Scale=scale component.OptionsPanel.Size=UDim2.
fromOffset(320,height)local position=component.OptionsButton.AbsolutePosition-
self.Root.AbsolutePosition local width=320*scale height*=scale local y=position.
Y+component.OptionsButton.AbsoluteSize.Y+6 if y+height>size.Y-margin then y=
position.Y-height-6 end component.OptionsPanel.Position=UDim2.fromOffset(math.
clamp(position.X+component.OptionsButton.AbsoluteSize.X-width,margin,math.max(
margin,size.X-width-margin)),math.clamp(y,margin,math.max(margin,size.Y-height-
margin)))end function Library:_OpenToggleOptions(component:any)if component.
_dead or self._destroyed or not self._visible or self._popup or self.ModalLayer.
Visible then return end if self._toggleOptions==component then self:
_CloseToggleOptions()return end self:_CloseToggleOptions(true)self:
_CloseAccountSettings(true)self:_CloseDropdown(true)self:_CancelSlider()self:
_PositionToggleOptions(component)self._toggleOptions=component self.OptionsLayer
.Visible=true component.OptionsPanel.Visible=true component.OptionsButton:
SetAttribute('Expanded',true)self:_EnterPopover(component.OptionsPanel)end
function Library:_CreateToggleOptions(component:any,config:any)if not self.
OptionsDismiss then self.OptionsDismiss=create('TextButton',{Name=
'DismissOptions',Parent=self.OptionsLayer,Size=UDim2.fromScale(1,1),Text='',
BackgroundTransparency=1,BorderSizePixel=0,AutoButtonColor=false,ZIndex=1})self:
_Connect(self.OptionsDismiss.Activated,function()self:_CloseToggleOptions()end)
end local button=create('TextButton',{Name='OptionsButton',Parent=component.Row,
Size=UDim2.fromOffset(26,26),AnchorPoint=Vector2.new(1,0.5),BackgroundColor3=
'Control',BackgroundTransparency=0.55,BorderSizePixel=0,Text='',AutoButtonColor=
false})corner(button,Theme.Radius.Control)local dots={}for index=1,3 do local dot=frame('Dot'
,button,UDim2.fromOffset(3,3),UDim2.new(0.5,(index-2)*6,0.5,0))dot.AnchorPoint=
Vector2.new(0,0)paint(dot,'BackgroundColor3','TextSecondary')dot.
BackgroundTransparency=0 create('UICorner',{Parent=dot,CornerRadius=UDim.new(1,0
)})dots[index]=dot end
-- Quantize in screen pixels: fractional column origins and UIScale otherwise
-- rasterize the same small circle with different widths or edge coverage.
local function layoutDots()
	if component._dead then return end
	local size, position = button.AbsoluteSize, button.AbsolutePosition
	if size.X <= 0 or size.Y <= 0 then return end
	local scale = math.min(size.X, size.Y) / 26
	local diameter = math.max(1, math.round(3 * scale))
	local step = math.max(diameter + 1, math.round(6 * scale))
	local centerX = math.round(position.X + (size.X - diameter) / 2)
	local top = math.round(position.Y + (size.Y - diameter) / 2)
	for index, dot in ipairs(dots) do
		dot.Size = UDim2.fromScale(diameter / size.X, diameter / size.Y)
		dot.Position = UDim2.fromScale((centerX + (index - 2) * step - position.X) / size.X,
			(top - position.Y) / size.Y)
	end
end
component:Connect(button:GetPropertyChangedSignal('AbsolutePosition'),layoutDots)
component:Connect(button:GetPropertyChangedSignal('AbsoluteSize'),layoutDots)
layoutDots()
component.OptionsButton=button self:_BindClickFeedback(component,button)
component:Connect(button.MouseEnter,function()component:Tween(button,0.12,{
BackgroundTransparency=0.1})end)component:Connect(button.MouseLeave,function()
component:Tween(button,0.16,{BackgroundTransparency=0.55})end)component:Connect(
button.Activated,function()self:_OpenToggleOptions(component)end)local panel=
create('CanvasGroup',{Name='ToggleOptions',Parent=self.OptionsLayer,Size=UDim2.
fromOffset(320,Theme.Sizes.ToggleOptionsHeight),BackgroundTransparency=1,
BorderSizePixel=0,ZIndex=2,GroupTransparency=1,Visible=false})component.
OptionsPanel=panel component.OptionsScale=create('UIScale',{Parent=panel,Scale=
self.Scale.Scale})panel:SetAttribute('ConfigScope',(component.ConfigKey or
config.text)..'/Options')if config.persist==false or(self.Configuration and not
component.ConfigKey)then panel:SetAttribute('ConfigExcluded',true)end local
surface=frame('Surface',panel,UDim2.fromScale(1,1))paint(surface,
'BackgroundColor3','Popover')surface.BackgroundTransparency=0 corner(surface,
Theme.Radius.Group)stroke(surface,'DropdownBorder')label(surface,'Title',config.
text,13,'Text',UDim2.new(1,-32,0,28),UDim2.fromOffset(16,12))local body=create(
'ScrollingFrame',{Name='OptionsContent',Parent=surface,Size=UDim2.new(1,-32,1,-
56),Position=UDim2.fromOffset(16,48),BackgroundTransparency=1,BorderSizePixel=0,
CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,
ScrollBarThickness=2,ScrollBarImageColor3='Border',ClipsDescendants=true})
component.Options=body list(body,8)create('UIPadding',{Parent=body,PaddingBottom
=UDim.new(0,8),PaddingRight=UDim.new(0,4)})if type(config.options)=='function'
then config.options(body)end end local function keyName(value:any):string if
typeof(value)=='EnumItem'and value.EnumType==Enum.KeyCode then value=value.Name
end assert(type(value)=='string','Keybind value must be a key name')if value==
'None'then return value end local ok,key=pcall(function()return Enum.KeyCode[
value]end)assert(ok and typeof(key)=='EnumItem'and key.EnumType==Enum.KeyCode
and key~=Enum.KeyCode.Unknown,'Unknown key name: '..value)return value end
function Library:CreateKeybind(config:{description:string?,parent:Instance,text:
string,default:any,flag:string?,persist:boolean?,callback:any}):any assert(type(
config)=='table','CreateKeybind expects a configuration table')local initial=
keyName(config.default)assert(config.callback==nil or type(config.callback)==
'function','Callback must be a function')local owner=self local row=self:_Row(
config.parent,'KeybindRow',Theme.Sizes.ToggleRowHeight)label(row,'Label',config.
text,12,'Text',UDim2.new(0.55,-8,1,0))local button=create('TextButton',{Name=
'KeyButton',Parent=row,Size=UDim2.new(0.45,0,0,32),Position=UDim2.fromScale(1,
0.5),AnchorPoint=Vector2.new(1,0.5),Text='',Font=Enum.Font.GothamMedium,TextSize
=11*Theme.Sizes.FontScale,TextColor3='DropdownText',BackgroundColor3='Dropdown',
BorderSizePixel=0,AutoButtonColor=false})corner(button,Theme.Radius.Control)
stroke(button,'DropdownBorder')local component=self:_Component(row)component.
Button=button component.Value=initial function component:Set(value:any,_notify:
boolean?)value=keyName(value)if self._dead then return end self.Value=value row:
SetAttribute('Value',value)button.Text=value if owner._keyCapture==self then
owner._keyCapture=nil end end component:Connect(button.Activated,function()if
owner._destroyed or not owner._visible or owner._popup then return end if owner.
_keyCapture then owner._keyCapture.Button.Text=owner._keyCapture.Value end owner
._keyCapture=component button.Text='...'end)component:Connect(UserInputService.
InputBegan,function(input:InputObject,processed:boolean)if component._dead then
return end if owner._keyCaptureInput==input then return end if owner._keyCapture
==component then owner._keyCaptureInput=input if input.KeyCode==Enum.KeyCode.
Unknown then return end if input.KeyCode==Enum.KeyCode.Escape then component:
Set(component.Value,false)elseif input.KeyCode==Enum.KeyCode.Backspace or input.
KeyCode==Enum.KeyCode.Delete then component:Set('None',false)owner:
_ControlChanged(component)else component:Set(input.KeyCode.Name,false)owner:
_ControlChanged(component)end return end if processed or owner._keyCapture or
not owner._visible or owner._popup or UserInputService:GetFocusedTextBox()then
return end if component.Value~='None'and input.KeyCode==Enum.KeyCode[component.
Value]then invoke(config.callback,component.Value)end end)component.Resize=
function()row.Size=UDim2.new(1,0,0,if owner.Compact then Theme.Mobile.
ToggleRowHeight else Theme.Sizes.ToggleRowHeight)end component:Set(initial,false
)self:_RegisterConfig(component,config,'keybind')self:_Describe(component,config
)return component end function Library:CreateStat(config:{parent:Instance,text:
string,default:number,prefix:string?,suffix:string?,compact:boolean?,display:
string?}):any assert(type(config)=='table',
'CreateStat expects a configuration table')assert(finite(config.default),
'Stat default must be finite')assert(config.prefix==nil or type(config.prefix)==
'string','Stat prefix must be a string')assert(config.suffix==nil or type(config
.suffix)=='string','Stat suffix must be a string')assert(config.display==nil or
config.display=='value'or config.display=='change',
'Stat display must be value or change')local row=self:_Row(config.parent,
'StatRow',if config.compact then 58 else 72)row.Size=UDim2.new(1,0,0,if config.
compact then 58 else 72)label(row,'Label',config.text,11,'TextSecondary',UDim2.
new(1,0,0,24))local valueLabel=label(row,'Value','',14,'Text',UDim2.new(0.7,0,0,
28),UDim2.fromOffset(0,26))local deltaLabel=label(row,'Change','',11,
'TextSecondary',UDim2.new(0.3,0,0,28),UDim2.new(0.7,0,0,26))deltaLabel.
TextXAlignment=Enum.TextXAlignment.Right deltaLabel.Visible=config.display~=
'value'local component=self:_Component(row)component.Value=config.default
component.Baseline=config.default component.Change=0 local function render()
valueLabel.Text=(config.prefix or'')..string.format('%.15g',component.Value)..(
config.suffix or'')deltaLabel.Text=string.format('%+.15g',component.Change)..(
config.suffix or'')paint(deltaLabel,'TextColor3',if component.Change<0 then
'Danger'elseif component.Change>0 then'Success'else'TextSecondary')end function
component:Set(value:number)assert(finite(value),'Stat value must be finite')if
self._dead then return end self.Value=value self.Change=value-self.Baseline
render()end function component:ResetBaseline(value:number?)value=if value==nil
then self.Value else value assert(finite(value),'Stat baseline must be finite')
if self._dead then return end self.Baseline=value self:Set(value)end render()
return component end function Library:_CancelSlider()local drag=self._sliderDrag
self._sliderDrag=nil if drag and not drag.Owner._dead then drag.Owner:
SetDragging(false)end end validateColorpicker=function(config:any)assert(
type(config)=='table','Colorpicker expects a configuration table')
if config.colors~=nil then
	assert(type(config.colors)=='table'and #config.colors>=1 and #config.colors<=8,'Colors requires 1 to 8 entries')
	assert(config.callback==nil or type(config.callback)=='function','Callback must be a function')
	assert(config.persist==nil or type(config.persist)=='boolean','Control persist must be boolean')
	local seen={}
	for key,definition in pairs(config.colors)do
		assert(type(key)=='number'and key%1==0 and key>=1 and key<=#config.colors,'Colors must be an array')
		assert(type(definition)=='table'and definition.colors==nil,'Invalid color definition')
		local id=definition.id
		assert(type(id)=='string'and #id>0 and #id<=64 and not seen[id],'Color IDs must be unique strings of 1 to 64 bytes')
		assert(definition.text==nil or(type(definition.text)=='string'and #definition.text>0),'Color text must be a nonempty string')
		seen[id]=true validateColorpicker(definition)
	end
	return
end
local color=
config.default assert(typeof(color)=='Color3','Colorpicker requires Color3')
assert(finite(color.R)and finite(color.G)and finite(color.B)and color.R>=0 and
color.R<=1 and color.G>=0 and color.G<=1 and color.B>=0 and color.B<=1,
'Colorpicker channels must be finite and within 0\u{2013}1')assert(config.
callback==nil or type(config.callback)=='function','Callback must be a function'
)local transparency=if config.transparency==nil then 0 else config.transparency
assert(finite(transparency)and transparency>=0 and transparency<=1,
'Transparency must be within 0\u{2013}1')end function Library:CreateSlider(
config:{tag:string?,description:string?,flag:string?,persist:boolean?,parent:
Instance,text:string,min:number,max:number,default:number,step:number?,suffix:
string?,valueLabels:{[number]:string}?,colorpicker:any?,callback:any}):any assert(
type(config)=='table','CreateSlider expects a configuration table')if config.
colorpicker~=nil then validateColorpicker(config.colorpicker)end local selfOwner
=self local parent,text,minimum,maximum,defaultValue,callback=config.parent,
config.text,config.min,config.max,config.default,config.callback assert(finite(
minimum)and finite(maximum)and minimum<maximum and finite(maximum-minimum),
'Slider requires finite min < max')assert(finite(defaultValue),
'Slider default must be finite')assert(callback==nil or type(callback)==
'function','Callback must be a function')local step=config.step local suffix=if
config.suffix==nil then''else config.suffix assert(type(suffix)=='string'and#
suffix<=64,'Slider suffix must be a string up to 64 bytes')assert(step==nil or(
finite(step)and step>0),'Slider step must be positive and finite')assert(step==
nil or(maximum-minimum)/step<=2^52,'Slider step is too small for its range')
local function snap(value:number):number value=math.clamp(value,minimum,maximum)
if step and value>minimum and value<maximum then value=math.clamp(minimum+math.
round((value-minimum)/step)*step,minimum,maximum)end return value end local 
function formatNumber(value:number):string return string.format('%.15g',value)
end assert(config.valueLabels==nil or type(config.valueLabels)=='table',
'Slider valueLabels must be a table')local valueLabels:{[string]:string}={}for
value,textLabel in config.valueLabels or{}do assert(finite(value)and value>=
minimum and value<=maximum,'Slider label value must be within min and max')
assert(type(textLabel)=='string'and#textLabel>0 and#textLabel<=64,
'Slider value label must be 1\u{2013}64 bytes')valueLabels[formatNumber(value)]=
textLabel end local function formatValue(value:number):string local mapped=
valueLabels[formatNumber(value)]return if mapped then selfOwner:_Translate(
mapped)else formatNumber(value)..suffix end local dimensions=self.Compact and
Theme.Mobile or Theme.Sizes local labelHeight=Theme.Sizes.LabelHeight local
fieldY=labelHeight+dimensions.SliderFieldGap local row=self:_Row(parent,
'SliderRow',fieldY+dimensions.SliderHitHeight)local sliderLabel=label(row,
'Label',text,12,'Text',UDim2.new(1,-dimensions.SliderValueWidth-8,0,labelHeight)
)local output=create('TextBox',{Name='ValueInput',ZIndex=2,Parent=row,Size=UDim2
.fromOffset(dimensions.SliderValueWidth,dimensions.SliderValueHeight),Position=
UDim2.new(1,0,0,fieldY),AnchorPoint=Vector2.new(1,0),Text='',ClearTextOnFocus=
false,MultiLine=false,TextColor3='DropdownText',TextSize=11*Theme.Sizes.
FontScale,Font=Enum.Font.GothamMedium,BackgroundColor3='Dropdown',
BackgroundTransparency=Theme.Transparency.Dropdown,BorderSizePixel=0,
TextXAlignment=Enum.TextXAlignment.Center,TextTruncate=Enum.TextTruncate.AtEnd,
ClipsDescendants=true})corner(output,Theme.Radius.Control)local outputStroke=
stroke(output,'DropdownBorder')create('UIPadding',{Parent=output,PaddingLeft=
UDim.new(0,4),PaddingRight=UDim.new(0,4)})local hit=create('TextButton',{Name=
'HitArea',Parent=row,Size=UDim2.new(1,-dimensions.SliderValueWidth-dimensions.
SliderValueGap,0,dimensions.SliderHitHeight),Position=UDim2.fromOffset(0,fieldY)
,BackgroundTransparency=1,Text='',BorderSizePixel=0,AutoButtonColor=false,Active
=true})local track=frame('Track',hit,UDim2.new(1,0,0,Theme.Sizes.
SliderTrackHeight),UDim2.fromScale(0,0.5))track.AnchorPoint=Vector2.new(0,0.5)
paint(track,'BackgroundColor3','SliderTrack')track.BackgroundTransparency=0
create('UICorner',{Parent=track,CornerRadius=UDim.new(1,0)})local fill=frame(
'Fill',track,UDim2.fromScale(0,1))paint(fill,'BackgroundColor3','Accent')fill.
BackgroundTransparency=0 fill.ClipsDescendants=true create('UICorner',{Parent=
fill,CornerRadius=UDim.new(1,0)})local point=create('CanvasGroup',{Name=
'DragPoint',Parent=track,Size=UDim2.fromOffset(30,30),Position=UDim2.fromScale(0
,0.5),AnchorPoint=Vector2.new(0.5,0.5),BackgroundTransparency=1,BorderSizePixel=
0,GroupTransparency=1,ZIndex=2})for index,diameter in{28,22,18,Theme.Sizes.
SliderDragPointSize}do local ring=frame(if index==4 then'Dot'else'Glow',point,
UDim2.fromOffset(diameter,diameter),UDim2.fromScale(0.5,0.5))ring.AnchorPoint=
Vector2.new(0.5,0.5)ring.BackgroundColor3=Color3.new(1,1,1)ring.
BackgroundTransparency=if index==4 then 0 else 0.98-index*0.04 create('UICorner'
,{Parent=ring,CornerRadius=UDim.new(0.5,0)})end local component=self:_Component(
row)component.HitArea=hit component.Track=track component.Fill=fill component.
ValueInput=output component.Value=snap(defaultValue)component.Step=step
component.Minimum,component.Maximum=minimum,maximum function component:Set(value
:number,notify:boolean?,instant:boolean?)assert(finite(value),
'Slider value must be finite')if self._dead then return end value=snap(value)
self.Value=value row:SetAttribute('Value',value)if not output:IsFocused()then
output.Text=formatValue(value)end self:Tween(fill,Theme.Motion.SliderFollow,{
Size=UDim2.fromScale((value-minimum)/(maximum-minimum),1)},instant)self:Tween(
point,Theme.Motion.SliderFollow,{Position=UDim2.fromScale((value-minimum)/(
maximum-minimum),0.5),GroupTransparency=if row:GetAttribute('Dragging')then 0
else 1},instant)if notify then selfOwner:_ControlChanged(component)invoke(
callback,value)end end function component:SetDragging(active:boolean)row:
SetAttribute('Dragging',active)self:Tween(point,Theme.Motion.Fast,{
GroupTransparency=active and 0 or 1,Position=UDim2.fromScale((self.Value-minimum
)/(maximum-minimum),0.5)})end local owner=self local function update(x:number)
local width=track.AbsoluteSize.X if width<=0 then return end component:Set(
minimum+math.clamp((x-track.AbsolutePosition.X)/width,0,1)*(maximum-minimum),
false)end component:Connect(hit.InputBegan,function(input:InputObject)if owner.
_sliderDrag or not owner._visible then return end if input.UserInputType~=Enum.
UserInputType.MouseButton1 and input.UserInputType~=Enum.UserInputType.Touch
then return end if output:IsFocused()then output:ReleaseFocus()end owner:
_CloseDropdown()owner._sliderDrag={Owner=component,Input=input}component:
SetDragging(true)update(input.Position.X)end)component:Connect(UserInputService.
InputChanged,function(input:InputObject)local drag=owner._sliderDrag if drag and
drag.Owner==component and(input==drag.Input or(drag.Input.UserInputType==Enum.
UserInputType.MouseButton1 and input.UserInputType==Enum.UserInputType.
MouseMovement))then update(input.Position.X)end end)component:Connect(
UserInputService.InputEnded,function(input:InputObject)local drag=owner.
_sliderDrag if drag and drag.Owner==component and(input==drag.Input or(input.
UserInputType==Enum.UserInputType.MouseButton1 and drag.Input.UserInputType==
Enum.UserInputType.MouseButton1))then if input.UserInputType==Enum.UserInputType
.Touch then update(input.Position.X)end owner._sliderDrag=nil component:
SetDragging(false)selfOwner:_ControlChanged(component)invoke(callback,component.
Value)end end)component:Connect(UserInputService.WindowFocusReleased,function()
if owner._sliderDrag and owner._sliderDrag.Owner==component then owner:
_CancelSlider()end end)component:Connect(hit.InputBegan,function(input:
InputObject)if input.KeyCode==Enum.KeyCode.Left or input.KeyCode==Enum.KeyCode.
Right then component:Set(component.Value+(input.KeyCode==Enum.KeyCode.Right and
1 or-1)*(step or(maximum-minimum)/100),true)end end)component.Resize=function()
local size=self.Compact and Theme.Mobile or Theme.Sizes local y=math.max(Theme.
Sizes.LabelHeight,size.SliderValueHeight)+size.SliderFieldGap-(size.
SliderHitHeight-Theme.Sizes.SliderTrackHeight)/2 row.Size=UDim2.new(1,0,0,y+size
.SliderHitHeight)hit.Size=UDim2.new(1,0,0,size.SliderHitHeight)hit.Position=
UDim2.fromOffset(0,y)output.Size=UDim2.fromOffset(size.SliderValueWidth,size.
SliderValueHeight)local colorWidth=if component.Colorpicker and not component.
Colorpicker._dead then 37 else 0 output.Position=UDim2.new(1,0,0,0)sliderLabel.
Size=UDim2.new(1,-size.SliderValueWidth-colorWidth-8-(component.Tag and
component.Tag.Size.X.Offset+8 or 0),0,Theme.Sizes.LabelHeight)end local
cancelEdit=false component:Connect(output.Focused,function()cancelEdit=false
output.TextTruncate=Enum.TextTruncate.None output.Text=formatNumber(component.
Value)output.CursorPosition=#output.Text+1 component:Tween(outputStroke,Theme.
Motion.Fast,{Color='Accent'})end)component:Connect(output.InputBegan,function(
input:InputObject)if input.KeyCode==Enum.KeyCode.Escape then cancelEdit=true
output:ReleaseFocus()end end)component:Connect(output.FocusLost,function(
_enterPressed:boolean,input:InputObject?)if component._dead then return end
output.TextTruncate=Enum.TextTruncate.AtEnd local cancelled=cancelEdit or(input
and input.KeyCode==Enum.KeyCode.Escape)cancelEdit=false local parsed=tonumber(
output.Text)if cancelled or#output.Text>32 or not finite(parsed)then output.Text
=formatValue(component.Value)component:Tween(outputStroke,Theme.Motion.Fast,{
Color=cancelled and'DropdownBorder'or'Danger'})return end local before=component
.Value component:Set(parsed::number,false)output.Text=formatValue(component.
Value)component:Tween(outputStroke,Theme.Motion.Fast,{Color='DropdownBorder'})if
component.Value~=before then selfOwner:_ControlChanged(component)invoke(callback
,component.Value)end end)component.Resize()component:Set(component.Value,false,
true)self:_BindLocale(output,'Text',function()return if output:IsFocused()then
formatNumber(component.Value)else formatValue(component.Value)end)self:
_RegisterConfig(component,config,'slider')if config.colorpicker then local
pickerConfig=table.clone(config.colorpicker)pickerConfig.parent=row pickerConfig
.text=text..'/Color'if config.persist==false then pickerConfig.persist=false end
local ok,picker=pcall(function()return self:CreateColorpicker(pickerConfig)end)
if not ok then for _,child in self._components do if not child._dead and child.
Row:IsDescendantOf(row)then child:Destroy()end end component:Destroy()error(
picker,0)end component.Colorpicker=picker picker.Row:FindFirstChild('Label').
Visible=false picker.Row.AnchorPoint=Vector2.new(1,0)picker.Resize=function()
local size=self.Compact and Theme.Mobile or Theme.Sizes picker.Row.Size=UDim2.
fromOffset(29,22)picker.Row.Position=UDim2.new(1,-size.SliderValueWidth-8,0,(
math.max(Theme.Sizes.LabelHeight,size.SliderValueHeight)-22)/2)end picker.
Resize()component.Resize()end self:_AttachTag(component,config)self:_Describe(
component,config)return component end function Library:_CloseDropdown(instant:
boolean?)local popover=self._openDropdown self._openDropdown=nil if popover then
for _,connection in popover.Connections do connection:Disconnect()end if popover
.Cleanup then popover.Cleanup()end popover.Owner.Trigger:SetAttribute('Expanded'
,false)popover.Layer=self.PopoverLayer self:_RetireView(popover,instant)end if
instant then self:_FinishClosingViews(self.PopoverLayer)end if self.PopoverLayer
and not popover and not next(self._closingViews or{})then self.PopoverLayer.
Visible=false end end function Library:_OpenDropdown(component:any)if self.
_popup or(self.ModalLayer and self.ModalLayer.Visible)then return end if self.
_openDropdown and self._openDropdown.Owner==component then self:_CloseDropdown()
return end self:_CloseDropdown(true)if component._dead or not self._visible then
return end local trigger=component.Trigger local rootPosition=self.Root.
AbsolutePosition local rootSize=self.Root.AbsoluteSize local bounds=trigger.
AbsolutePosition-rootPosition local scale=self.Scale.Scale local width=trigger.
AbsoluteSize.X local available=math.max(1,rootSize.Y-2*Theme.Sizes.
ViewportMargin)local optionHeight=self.Compact and Theme.Mobile.DropdownHeight
or Theme.Sizes.DropdownHeight local optionCount=#component.Options local
visibleOptions=math.min(optionCount,Theme.Sizes.DropdownVisibleOptions)local
canvasHeight=optionCount*optionHeight+math.max(0,optionCount-1)*2+8 local
logicalHeight=math.min(visibleOptions*optionHeight+math.max(0,visibleOptions-1)*
2+8,available/scale)local scrollable=canvasHeight>logicalHeight+0.5 local
dismiss=create('TextButton',{Name='DismissArea',Parent=self.PopoverLayer,Size=
UDim2.fromScale(1,1),BackgroundTransparency=1,BorderSizePixel=0,Text='',
AutoButtonColor=false,ZIndex=1})local host=create('CanvasGroup',{Name=
'PopoverHost',Parent=self.PopoverLayer,Size=UDim2.fromOffset(width/scale,
logicalHeight),BackgroundTransparency=1,BorderSizePixel=0})host.ZIndex=2 create(
'UIScale',{Parent=host,Scale=scale})local height=logicalHeight*scale local y=
bounds.Y+trigger.AbsoluteSize.Y+Theme.Sizes.PopoverGap if y+height>rootSize.Y-
Theme.Sizes.ViewportMargin then y=bounds.Y-height-Theme.Sizes.PopoverGap end
local margin=Theme.Sizes.ViewportMargin host.Position=UDim2.fromOffset(math.
clamp(bounds.X,margin,math.max(margin,rootSize.X-width-margin)),math.clamp(y,
margin,math.max(margin,rootSize.Y-height-margin)))local menu=create(
'ScrollingFrame',{Name='DropdownList',Parent=host,Size=UDim2.fromScale(1,1),
BackgroundColor3='Dropdown',BackgroundTransparency=Theme.Transparency.Dropdown,
BorderSizePixel=0,CanvasSize=UDim2.fromOffset(0,canvasHeight),
AutomaticCanvasSize=Enum.AutomaticSize.None,ScrollingEnabled=scrollable,
ScrollBarThickness=if scrollable then Theme.Sizes.DropdownScrollBar else 0,
ScrollBarImageColor3='TextSecondary',ScrollBarImageTransparency=0.2,
ScrollingDirection=Enum.ScrollingDirection.Y,ClipsDescendants=true})corner(menu,
Theme.Radius.Dropdown)stroke(menu,'DropdownBorder')create('UIPadding',{Parent=
menu,PaddingLeft=UDim.new(0,4),PaddingRight=UDim.new(0,if scrollable then 8 else
4),PaddingTop=UDim.new(0,4),PaddingBottom=UDim.new(0,4)})list(menu,2)local
connections={}local function connect(signal:any,fn:any)table.insert(connections,
signal:Connect(fn))end self._openDropdown={Owner=component,Host=host,Dismiss=
dismiss,Connections=connections}self.PopoverLayer.Visible=true trigger:
SetAttribute('Expanded',true)for index,option in component.Options do local
selected=if component.Multiple then table.find(component.Value,option)~=nil else
component.Value==option local button=create('TextButton',{Name='Option'..index,
Parent=menu,Size=UDim2.new(1,0,0,optionHeight),LayoutOrder=index,Text=option,
Font=Enum.Font.GothamMedium,TextSize=11*Theme.Sizes.FontScale,TextXAlignment=
Enum.TextXAlignment.Left,TextColor3=selected and'Accent'or'DropdownText',
BackgroundColor3='Accent',BackgroundTransparency=selected and 0.88 or 1,
BorderSizePixel=0,AutoButtonColor=false})corner(button,Theme.Radius.Option)
create('UIPadding',{Parent=button,PaddingLeft=UDim.new(0,11),PaddingRight=UDim.
new(0,11)})connect(button.Activated,function()if component.Multiple then local
values=table.clone(component.Value)local found=table.find(values,option)if found
then table.remove(values,found)else table.insert(values,option)end component:
Set(values,true)local active=table.find(component.Value,option)~=nil paint(
button,'TextColor3',active and'Accent'or'DropdownText')button.
BackgroundTransparency=active and 0.88 or 1 else component:Set(option,true)self:
_CloseDropdown()end end)connect(button.MouseEnter,function()if not(if component.
Multiple then table.find(component.Value,option)~=nil else component.Value==
option)then button.BackgroundTransparency=0.95 end end)connect(button.MouseLeave
,function()local active=if component.Multiple then table.find(component.Value,
option)~=nil else component.Value==option button.BackgroundTransparency=active
and 0.88 or 1 end)end connect(dismiss.Activated,function()self:_CloseDropdown()
end)connect(trigger:GetPropertyChangedSignal('AbsolutePosition'),function()self:
_CloseDropdown()end)connect(trigger:GetPropertyChangedSignal('AbsoluteSize'),
function()self:_CloseDropdown()end)connect(UserInputService.InputBegan,function(
input:InputObject)if input.KeyCode==Enum.KeyCode.Escape then self:
_CloseDropdown()end end)self:_EnterPopover(host)end function Library:
CreateDropdown(config:{description:string?,flag:string?,persist:boolean?,parent:
Instance,text:string,options:{string},default:(string|{string})?,multiple:
boolean?,callback:any}):any assert(type(config)=='table',
'CreateDropdown expects a configuration table')local selfOwner=self local parent
,text,options,defaultValue,callback=config.parent,config.text,config.options,
config.default,config.callback assert(type(options)=='table'and(#options>0 or
config.multiple==true)and#options<=100,'Dropdown requires 1 to 100 options')
local seen:{[string]:boolean}={}for _,option in options do assert(type(option)==
'string'and not seen[option],'Dropdown options must be unique strings')seen[
option]=true end local multiple=config.multiple==true local function normalize(
value:any):any if not multiple then assert(seen[value],
'Dropdown value must be an option')return value end assert(type(value)=='table',
'Multi dropdown requires an array')local chosen={}for key,option in value do
assert(type(key)=='number'and key%1==0 and key>=1 and key<=#value and seen[
option],'Invalid multi dropdown selection')chosen[option]=true end local ordered
={}for _,option in options do if chosen[option]then table.insert(ordered,option)
end end return ordered end local initial=normalize(if defaultValue==nil then(if
multiple then{}else options[1])else defaultValue)assert(callback==nil or type(
callback)=='function','Callback must be a function')local fieldY=Theme.Sizes.
LabelHeight+Theme.Sizes.LabelGap local row=self:_Row(parent,'DropdownRow',fieldY
+Theme.Sizes.InputHeight)label(row,'Label',text,12,'Text',UDim2.new(1-Theme.
Sizes.InlineFieldWidth,-10,1,0))local trigger=create('TextButton',{Name=
'Trigger',Parent=row,Size=UDim2.new(1,0,0,Theme.Sizes.InputHeight),Position=
UDim2.fromOffset(0,fieldY),BackgroundColor3='Dropdown',BackgroundTransparency=
Theme.Transparency.Dropdown,Text='',BorderSizePixel=0,AutoButtonColor=false,
AnchorPoint=Vector2.new(1,0.5)})corner(trigger,Theme.Radius.Control)stroke(
trigger,'DropdownBorder')local selected=label(trigger,'SelectedText',if multiple
then table.concat(initial,', ')else initial,11,'DropdownText',UDim2.new(1,-42,1,
0),UDim2.fromOffset(Theme.Sizes.ControlPaddingX,0))for index,angle in{45,-45}do
local arrow=frame('Arrow'..index,trigger,UDim2.fromOffset(6,1),UDim2.new(1,index
==1 and-16 or-12,0.5,1))arrow.AnchorPoint=Vector2.new(0.5,0.5)arrow.Rotation=
angle paint(arrow,'BackgroundColor3','TextMuted')arrow.BackgroundTransparency=0
end local component=self:_Component(row)component.Trigger=trigger component.
Options=table.clone(options)component.Multiple=multiple component.Value=initial
function component:Set(value:any,notify:boolean?)value=normalize(value)if self.
_dead then return end self.Value=value selfOwner:_BindLocale(selected,'Text',
function()local current=config.parent local localize=true while current do if
current:GetAttribute('LocaleExcluded')then localize=false break end current=
current.Parent end local function display(source)return if localize then
selfOwner:_Translate(source)else source end if not multiple then return display(
component.Value)end if#component.Value==0 then return display('None')end if#
component.Value>1 then if localize and next(selfOwner.Translations or{})then
return display('Various')end return table.concat(component.Value,', ')end return
display(component.Value[1])end)row:SetAttribute('Value',if multiple then table.
concat(value,',')else value)if notify then selfOwner:_ControlChanged(component)
invoke(callback,if multiple then table.clone(value)else value)end end function
component:Refresh(newOptions:{string},value:any?)assert(type(newOptions)==
'table'and(#newOptions>0 or multiple)and#newOptions<=100,
'Dropdown requires 1 to 100 options unless multiple')local nextSeen={}for _,
option in newOptions do assert(type(option)=='string'and not nextSeen[option],
'Dropdown options must be unique strings')nextSeen[option]=true end if selfOwner
._openDropdown and selfOwner._openDropdown.Owner==self then selfOwner:
_CloseDropdown(true)end self.Options=table.clone(newOptions)options,seen=self.
Options,nextSeen self:Set(if value~=nil then value else(if multiple then{}else
newOptions[1]),false)end component.Resize=function()local dimensions=self.
Compact and Theme.Mobile or Theme.Sizes trigger.Size=UDim2.new(Theme.Sizes.
InlineFieldWidth,0,0,dimensions.InputHeight)trigger.Position=UDim2.fromScale(1,
0.5)row.Size=UDim2.new(1,0,0,math.max(dimensions.InputHeight,dimensions.
ToggleRowHeight))end component:Connect(trigger.Activated,function()self:
_OpenDropdown(component)end)component:Set(initial,false)component.Resize()self:
_RegisterConfig(component,config,'dropdown')self:_Describe(component,config)
return component end function Library:_BindClickFeedback(component:any,button:
TextButton)local flash=frame('ClickFeedback',button,UDim2.fromScale(1,1))flash.
BackgroundColor3=Color3.new(1,1,1)flash.BackgroundTransparency=1 flash.ZIndex=3
corner(flash,Theme.Radius.Control)component:Connect(button.Activated,function()
if component._dead or self._popup or not self._visible then return end flash.
BackgroundTransparency=0.78 component:Tween(flash,0.22,{BackgroundTransparency=1
})end)end function Library:CreateButton(config:{description:string?,parent:
Instance,text:string,callback:any}):any assert(type(config)=='table',
'CreateButton expects a configuration table')local parent,text,callback=config.
parent,config.text,config.callback assert(callback==nil or type(callback)==
'function','Callback must be a function')local row=self:_Row(parent,'ButtonRow',
Theme.Sizes.ButtonHeight)local button=create('TextButton',{Name='Button',Parent=
row,Size=UDim2.fromScale(1,1),Text=text,Font=Enum.Font.GothamMedium,TextSize=11*
Theme.Sizes.FontScale,TextColor3='Text',BackgroundColor3='Control',
BorderSizePixel=0,AutoButtonColor=false})corner(button,Theme.Radius.Control)
stroke(button,'Border')local component=self:_Component(row)component.Button=
button self:_BindClickFeedback(component,button)component.Resize=function()row.
Size=UDim2.new(1,0,0,self.Compact and Theme.Mobile.ButtonHeight or Theme.Sizes.
ButtonHeight)end component.Resize()component:Connect(button.MouseEnter,function(
)component:Tween(button,Theme.Motion.Fast,{BackgroundColor3='Hover'})end)
component:Connect(button.MouseLeave,function()component:Tween(button,Theme.
Motion.Fast,{BackgroundColor3='Control'})end)component:Connect(button.Activated,
function()if not self._popup then invoke(callback,nil)end end)self:_Describe(
component,config)return component end function Library:CreateInput(config:{
description:string?,flag:string?,persist:boolean?,parent:Instance,text:string,
placeholder:string,default:string,maxLength:number?,callback:any}):any assert(
type(config)=='table','CreateInput expects a configuration table')local
selfOwner=self local parent,text,placeholder,defaultValue,callback=config.parent
,config.text,config.placeholder,config.default,config.callback local maxLength=
if config.maxLength==nil then 1024 else config.maxLength assert(finite(maxLength
)and maxLength%1==0 and maxLength>=1 and maxLength<=65536,
'Input maxLength must be an integer from 1 to 65536')assert(type(defaultValue)==
'string'and#defaultValue<=maxLength,'Input default exceeds maxLength')assert(
callback==nil or type(callback)=='function','Callback must be a function')local
fieldY=Theme.Sizes.LabelHeight+Theme.Sizes.LabelGap local row=self:_Row(parent,
'InputRow',fieldY+Theme.Sizes.InputHeight)label(row,'Label',text,12,'Text',UDim2
.new(1-Theme.Sizes.InlineFieldWidth,-10,1,0))local clip=frame('InputClip',row,
UDim2.new(Theme.Sizes.InlineFieldWidth,0,0,Theme.Sizes.InputHeight),UDim2.
fromScale(1,0.5))clip.AnchorPoint=Vector2.new(1,0.5)clip.ClipsDescendants=true
paint(clip,'BackgroundColor3','Dropdown')clip.BackgroundTransparency=Theme.
Transparency.Dropdown corner(clip,Theme.Radius.Control)local box=create(
'TextBox',{Name='TextBox',Parent=clip,Size=UDim2.fromScale(1,1),BackgroundColor3
='Dropdown',BackgroundTransparency=1,BorderSizePixel=0,Text=defaultValue,
PlaceholderText=placeholder,ClearTextOnFocus=false,MultiLine=false,TextWrapped=
false,TextTruncate=Enum.TextTruncate.AtEnd,ClipsDescendants=true,TextColor3=
'DropdownText',PlaceholderColor3='TextMuted',TextSize=11*Theme.Sizes.FontScale,
Font=Enum.Font.GothamMedium,TextXAlignment=Enum.TextXAlignment.Left})corner(box,
Theme.Radius.Control)local border=stroke(clip,'DropdownBorder')create(
'UIPadding',{Parent=box,PaddingLeft=UDim.new(0,Theme.Sizes.ControlPaddingX),
PaddingRight=UDim.new(0,Theme.Sizes.ControlPaddingX)})local component=self:
_Component(row)component.TextBox=box component.InputClip=clip component.Value=
defaultValue component.MaxLength=maxLength local committed=defaultValue function
component:Set(value:string,notify:boolean?)assert(type(value)=='string'and#value
<=maxLength,'Input value exceeds maxLength')if self._dead then return end self.
Value=value box.Text=value committed=value row:SetAttribute('Value',value)if
notify then selfOwner:_ControlChanged(component)invoke(callback,value)end end
component:Connect(box:GetPropertyChangedSignal('Text'),function()if#box.Text>
maxLength then box.Text=component.Value return end component.Value=box.Text row:
SetAttribute('Value',box.Text)end)component:Connect(box.Focused,function()box.
TextTruncate=Enum.TextTruncate.None component:Tween(border,Theme.Motion.Fast,{
Color='Accent'})end)component:Connect(box.FocusLost,function()box.TextTruncate=
Enum.TextTruncate.AtEnd component:Tween(border,Theme.Motion.Fast,{Color=
'DropdownBorder'})if component.Value~=committed then committed=component.Value
selfOwner:_ControlChanged(component)invoke(callback,committed)end end)component.
Resize=function()local dimensions=self.Compact and Theme.Mobile or Theme.Sizes
clip.Size=UDim2.new(Theme.Sizes.InlineFieldWidth,0,0,dimensions.InputHeight)clip
.Position=UDim2.fromScale(1,0.5)row.Size=UDim2.new(1,0,0,math.max(dimensions.
InputHeight,dimensions.ToggleRowHeight))end component:Set(defaultValue,false)
component.Resize()self:_RegisterConfig(component,config,'input')self:_Describe(
component,config)return component end function Library:CreateColorpicker(config: any): any
	assert(type(config) == 'table', 'CreateColorpicker expects a configuration table')
	validateColorpicker(config)
	local parent, text = config.parent, config.text
	local row = self:_Row(parent, 'ColorpickerRow', Theme.Sizes.ColorRowHeight)
	local colorLabel = label(row, 'Label', text, 12, 'Text', UDim2.new(1,-45,0,Theme.Sizes.LabelHeight))
	local trigger = create('TextButton', {Name='ColorButton', Parent=row, Size=UDim2.fromOffset(29,22),
		Position=UDim2.fromScale(1,0), AnchorPoint=Vector2.new(1,0), BackgroundColor3='Control',
		BorderSizePixel=0, Text='', AutoButtonColor=false})
	corner(trigger,5) stroke(trigger,'Border')
	local swatchBase = frame('SwatchBase',trigger,UDim2.new(1,-6,1,-6),UDim2.fromOffset(3,3))
	checkerboard(swatchBase,4,2) corner(swatchBase,3)
	local swatch = frame('Swatch',swatchBase,UDim2.fromScale(1,1)) corner(swatch,3)
	local component = self:_Component(row)
	component.Trigger = trigger
	self:_BindClickFeedback(component,trigger)
	local owner = self
	local multiple = config.colors ~= nil
	local function refresh()
		if component._dead then return end
		if multiple then
			local active = component.Colors[component.ActiveColor]
			component.Value, component.Transparency = active.Value, active.Transparency
			component.Hue, component.Saturation, component.Brightness = active.Hue, active.Saturation, active.Brightness
		end
		row:SetAttribute('Value',component.Value)
		row:SetAttribute('Transparency',component.Transparency)
		swatch.BackgroundColor3, swatch.BackgroundTransparency = component.Value, component.Transparency
		local popover = owner._openDropdown
		if popover and popover.Owner == component and popover.Refresh then popover.Refresh() end
	end
	local function initialize(channel, definition, id)
		channel.Value = definition.default
		channel.Transparency = definition.transparency or 0
		channel.Hue, channel.Saturation, channel.Brightness = channel.Value:ToHSV()
		local function changed(notify)
			refresh()
			if notify then
				owner:_ControlChanged(channel)
				invoke(definition.callback,channel.Value,channel.Transparency)
				if multiple then invoke(config.callback,channel.Value,channel.Transparency,id) end
			end
		end
		function channel:SetTransparency(value, notify)
			assert(finite(value) and value>=0 and value<=1,'Transparency must be within 0–1')
			if self._dead then return end
			self.Transparency=value changed(notify)
		end
		function channel:Set(value, notify, preserveHSV)
			assert(typeof(value)=='Color3','Colorpicker value must be Color3')
			assert(finite(value.R) and finite(value.G) and finite(value.B) and value.R>=0 and value.R<=1
				and value.G>=0 and value.G<=1 and value.B>=0 and value.B<=1,'Colorpicker channels must be finite and within 0–1')
			if self._dead then return end
			if not preserveHSV then
				local hue,saturation,brightness=value:ToHSV()
				if saturation>0 and brightness>0 then self.Hue=hue end
				if brightness>0 then self.Saturation=saturation end
				self.Brightness=brightness
			end
			self.Value=value changed(notify)
		end
	end
	if multiple then
		component.Colors, component.ColorOrder, component.ColorNames = {}, {}, {}
		component.ActiveColor = config.colors[1].id
		for _, definition in ipairs(config.colors) do
			local id = definition.id
			local channel = {_dead=false}
			component.Colors[id] = channel
			table.insert(component.ColorOrder,id)
			component.ColorNames[id] = definition.text or id
			initialize(channel,definition,id)
		end
		function component:Set(value,notify,preserveHSV)
			self.Colors[self.ActiveColor]:Set(value,notify,preserveHSV)
		end
		function component:SetTransparency(value,notify)
			self.Colors[self.ActiveColor]:SetTransparency(value,notify)
		end
		function component:SelectColor(id)
			assert(self.Colors[id]~=nil,'Unknown color ID')
			if self._dead or self.ActiveColor==id then return end
			local popover=owner._openDropdown
			if popover and popover.Owner==self and popover.EndColorEdit then popover.EndColorEdit() end
			self.ActiveColor=id refresh()
		end
		local destroy = component.Destroy
		function component:Destroy()
			if self._dead then return end
			for _, channel in pairs(self.Colors) do channel._dead=true end
			destroy(self)
		end
	else
		initialize(component,config)
	end
	component.Resize=function()
		row.Size=UDim2.new(1,0,0,self.Compact and Theme.Mobile.ColorRowHeight or Theme.Sizes.ColorRowHeight)
		colorLabel.Position=UDim2.new()
		colorLabel.Size=UDim2.new(1,-45,0,Theme.Sizes.LabelHeight)
	end
	component:Connect(trigger.Activated,function()self:_OpenColorpicker(component)end)
	refresh() component.Resize()
	local registered, issue = pcall(function()
		if multiple then
			for _, definition in ipairs(config.colors) do
				local childConfig=table.clone(definition)
				childConfig.parent=parent childConfig.text=text..'/'..definition.id
				childConfig.flag=definition.flag or (config.flag and config.flag..'/'..definition.id)
				if config.persist==false then childConfig.persist=false end
				self:_RegisterConfig(component.Colors[definition.id],childConfig,'color')
			end
		else self:_RegisterConfig(component,config,'color') end
	end)
	if not registered then component:Destroy() error(issue,0) end
	self:_Describe(component,config)
	return component
end
function Library:_OpenColorpicker(component:any)if self._popup or(self.
ModalLayer and self.ModalLayer.Visible)then return end if self._openDropdown and
self._openDropdown.Owner==component then self:_CloseDropdown()return end self:
_CloseDropdown(true)if component._dead or not self._visible then return end
local trigger=component.Trigger local margin=Theme.Sizes.ViewportMargin local
rootSize=self.Root.AbsoluteSize local tabHeight=component.Colors and 38 or 0 local function selected()return component.Colors and component.Colors[component.ActiveColor]or component end local width,height=296,362+tabHeight local scale=math.min(
self.Scale.Scale,math.max(1,rootSize.X-2*margin)/width,math.max(1,rootSize.Y-2*
margin)/height)local bounds=trigger.AbsolutePosition-self.Root.AbsolutePosition
local dismiss=create('TextButton',{Name='DismissArea',Parent=self.PopoverLayer,
Size=UDim2.fromScale(1,1),BackgroundTransparency=1,BorderSizePixel=0,Text='',
AutoButtonColor=false,ZIndex=1})local host=create('CanvasGroup',{Name=
'PopoverHost',Parent=self.PopoverLayer,Size=UDim2.fromOffset(width,height),
BackgroundTransparency=1,BorderSizePixel=0})host.ZIndex=2 create('UIScale',{
Parent=host,Scale=scale})local y=bounds.Y+trigger.AbsoluteSize.Y+6 if y+height*
scale>rootSize.Y-margin then y=bounds.Y-height*scale-6 end host.Position=UDim2.
fromOffset(math.clamp(bounds.X+trigger.AbsoluteSize.X-width*scale,margin,math.
max(margin,rootSize.X-width*scale-margin)),math.clamp(y,margin,math.max(margin,
rootSize.Y-height*scale-margin)))local panel=frame('ColorPicker',host,UDim2.
fromScale(1,1))paint(panel,'BackgroundColor3','Popover')panel.
BackgroundTransparency=0 corner(panel,Theme.Radius.Dropdown)stroke(panel,
'DropdownBorder')label(panel,'Title','Color picker',12,'Text',UDim2.fromOffset(
272,24),UDim2.fromOffset(12,8))local white=Color3.new(1,1,1)local black=Color3.
new(0,0,0)local function surface(name:string,position:UDim2,size:UDim2):
TextButton if position.Y.Offset>=178 then position=position+UDim2.fromOffset(0,tabHeight)end return create('TextButton',{Name=name,Parent=panel,Position=position,
Size=size,BackgroundColor3=white,BorderSizePixel=0,Text='',AutoButtonColor=false
})end local saturationValue=surface('SaturationValue',UDim2.fromOffset(12,36),
UDim2.fromOffset(272,130))corner(saturationValue,4)local saturation=frame(
'Saturation',saturationValue,UDim2.fromScale(1,1))saturation.BackgroundColor3=
white saturation.BackgroundTransparency=0 corner(saturation,4)create(
'UIGradient',{Parent=saturation,Color=ColorSequence.new(white,white),
Transparency=NumberSequence.new(0,1)})local shade=frame('ValueShade',
saturationValue,UDim2.fromScale(1,1))shade.BackgroundColor3=black shade.
BackgroundTransparency=0 corner(shade,4)create('UIGradient',{Parent=shade,
Rotation=90,Transparency=NumberSequence.new(1,0)})local cursor=frame('Cursor',
saturationValue,UDim2.fromOffset(10,10))cursor.AnchorPoint=Vector2.new(0.5,0.5)
cursor.BackgroundColor3=white cursor.BackgroundTransparency=0 cursor.ZIndex=3
create('UICorner',{Parent=cursor,CornerRadius=UDim.new(0.5,0)})stroke(cursor,
Color3.fromRGB(139,153,174))local hue=surface('Hue',UDim2.fromOffset(12,178),
UDim2.fromOffset(272,18))corner(hue,4)local hueKeys={}for index=0,6 do table.
insert(hueKeys,ColorSequenceKeypoint.new(index/6,Color3.fromHSV(index/6,1,1)))
end create('UIGradient',{Parent=hue,Color=ColorSequence.new(hueKeys)})local
hueCursor=frame('Cursor',hue,UDim2.new(0,3,1,4))hueCursor.AnchorPoint=Vector2.
new(0.5,0.5)hueCursor.BackgroundColor3=white hueCursor.BackgroundTransparency=0
corner(hueCursor,2)stroke(hueCursor,Color3.fromRGB(139,153,174))local
transparencyBar=surface('Transparency',UDim2.fromOffset(12,208),UDim2.
fromOffset(272,18))checkerboard(transparencyBar,34,2)corner(transparencyBar,4)
local transparencyColor=frame('Color',transparencyBar,UDim2.fromScale(1,1))
transparencyColor.BackgroundTransparency=0 corner(transparencyColor,4)create(
'UIGradient',{Parent=transparencyColor,Transparency=NumberSequence.new(0,1)})
local transparencyCursor=frame('Cursor',transparencyBar,UDim2.new(0,3,1,4))
transparencyCursor.AnchorPoint=Vector2.new(0.5,0.5)transparencyCursor.
BackgroundColor3=white transparencyCursor.BackgroundTransparency=0 corner(
transparencyCursor,2)stroke(transparencyCursor,Color3.fromRGB(139,153,174))local
indicators={[saturationValue]=cursor,[hue]=hueCursor,[transparencyBar]=
transparencyCursor}local indicatorScales={}local surfaceBorders={}for target,
indicator in indicators do indicator.ZIndex=3 indicatorScales[target]=create(
'UIScale',{Parent=indicator,Scale=1})surfaceBorders[target]=stroke(target,Color3
.fromRGB(139,153,174))surfaceBorders[target].Transparency=0.65 end local
previewBase=frame('PreviewBase',panel,UDim2.fromOffset(44,30),UDim2.fromOffset(
240,258+tabHeight))checkerboard(previewBase,4,3)corner(previewBase,4)local preview=frame(
'Preview',previewBase,UDim2.fromScale(1,1))corner(preview,4)stroke(previewBase,
'Border')local function field(name:string,x:number,y:number,fieldWidth:number):
TextBox local box=create('TextBox',{Name=name,Parent=panel,Position=UDim2.
fromOffset(x,y+tabHeight),Size=UDim2.fromOffset(fieldWidth,30),BackgroundColor3='Control',
BorderSizePixel=0,Font=Enum.Font.GothamMedium,TextSize=11*Theme.Sizes.FontScale,
TextColor3='Text',Text='',ClearTextOnFocus=false,TextXAlignment=Enum.
TextXAlignment.Left,TextWrapped=false,TextTruncate=Enum.TextTruncate.AtEnd,
ClipsDescendants=true})corner(box,4)stroke(box,'Border')create('UIPadding',{
Parent=box,PaddingLeft=UDim.new(0,6),PaddingRight=UDim.new(0,6)})return box end
label(panel,'HexLabel','HEX',10,'TextMuted',UDim2.fromOffset(96,20),UDim2.
fromOffset(12,234+tabHeight))label(panel,'TransparencyLabel','Transp. %',10,'TextMuted',
UDim2.fromOffset(108,20),UDim2.fromOffset(120,234+tabHeight))local hex=field('Hex',12,258,
96)local transparencyInput=field('TransparencyInput',120,258,68)local red,green,
blue=field('R',12,320,48),field('G',72,320,48),field('B',132,320,48)for index,
name in{'R','G','B'}do label(panel,name..'Label',name,10,'TextMuted',UDim2.
fromOffset(48,20),UDim2.fromOffset(12+(index-1)*60,296+tabHeight))end local connections={}
local function connect(signal:any,fn:any)table.insert(connections,signal:
Connect(fn))end local tabs={}
if component.Colors then
	local strip=create('ScrollingFrame',{Name='ColorTabs',Parent=panel,Position=UDim2.fromOffset(12,178),
		Size=UDim2.fromOffset(272,28),BackgroundTransparency=1,BorderSizePixel=0,
		CanvasSize=UDim2.new(),AutomaticCanvasSize=Enum.AutomaticSize.X,ScrollBarThickness=2,
		ScrollingDirection=Enum.ScrollingDirection.X,ClipsDescendants=true})
	create('UIListLayout',{Parent=strip,FillDirection=Enum.FillDirection.Horizontal,SortOrder=Enum.SortOrder.LayoutOrder,Padding=UDim.new(0,6)})
	local tabWidth=if #component.ColorOrder==1 then 272 else 133
	for index,id in ipairs(component.ColorOrder)do
		local button=create('TextButton',{Name='ColorTab'..index,Parent=strip,Size=UDim2.fromOffset(tabWidth,26),
			LayoutOrder=index,Text='',Font=Enum.Font.GothamMedium,
			TextSize=10*Theme.Sizes.FontScale,TextColor3='TextSecondary',BackgroundColor3='Control',
			BorderSizePixel=0,AutoButtonColor=false,TextXAlignment=Enum.TextXAlignment.Left,
			TextTruncate=Enum.TextTruncate.AtEnd})
		button:SetAttribute('ColorId',id)corner(button,4)
		local caption=label(button,'ColorName',component.ColorNames[id],10,'TextSecondary',UDim2.new(1,-32,1,0),UDim2.fromOffset(26,0))
		caption.TextTruncate=Enum.TextTruncate.AtEnd
		local swatch=frame('TabSwatch',button,UDim2.fromOffset(14,14),UDim2.new(0,6,0.5,0))
		swatch.AnchorPoint=Vector2.new(0,0.5)corner(swatch,3)
		tabs[id]={Button=button,Swatch=swatch,Label=caption}
		connect(button.Activated,function()component:SelectColor(id)end)
	end
end
local commitFields,skipFocusLost={},{}
local drag:any=nil local hovered:any=nil local function feedback
(target:any,active:boolean)self:_Animate(indicatorScales[target],0.12,{Scale=
active and 1.25 or 1})self:_Animate(surfaceBorders[target],0.12,{Transparency=
active and 0.1 or(hovered==target and 0.35 or 0.65)})end local function refresh(
instant:boolean?)for id,tab in pairs(tabs)do
	local color=component.Colors[id]
	local active=component.ActiveColor==id
	paint(tab.Button,'BackgroundColor3',active and 'Accent' or 'Control')
	paint(tab.Label,'TextColor3',active and 'Text' or 'TextSecondary')
	tab.Button.BackgroundTransparency=active and 0.7 or 0
	tab.Button:SetAttribute('Selected',active)
	tab.Swatch.BackgroundColor3=color.Value tab.Swatch.BackgroundTransparency=color.Transparency
end
local value=selected().Value saturationValue.BackgroundColor3=
Color3.fromHSV(selected().Hue,1,1)local positions={[cursor]=UDim2.fromScale(
selected().Saturation,1-selected().Brightness),[hueCursor]=UDim2.fromScale(
selected().Hue,0.5),[transparencyCursor]=UDim2.fromScale(selected().Transparency,
0.5)}for indicator,position in positions do if instant then indicator.Position=
position else self:_Animate(indicator,0.075,{Position=position})end end preview.
BackgroundColor3=value preview.BackgroundTransparency=selected().Transparency
transparencyColor.BackgroundColor3=value transparencyInput.Text=string.format(
'%.1f',selected().Transparency*100)hex.Text='#'..string.upper(value:ToHex())red.
Text=tostring(math.round(value.R*255))green.Text=tostring(math.round(value.G*255
))blue.Text=tostring(math.round(value.B*255))end self._openDropdown={Owner=
component,Host=host,Dismiss=dismiss,Connections=connections,Refresh=refresh,EndColorEdit=function()
	if drag then feedback(drag.Surface,false)drag=nil end
	local focused=UserInputService:GetFocusedTextBox()
	if focused and focused:IsDescendantOf(host)then
		if commitFields[focused]then commitFields[focused]()skipFocusLost[focused]=true end
		focused:ReleaseFocus()
	end
end,

Cleanup=function()drag=nil local focused=UserInputService:GetFocusedTextBox()if
focused and focused:IsDescendantOf(host)then focused:ReleaseFocus()end end}self.
PopoverLayer.Visible=true trigger:SetAttribute('Expanded',true)local function 
update(input:InputObject)if not drag then return end local target=drag.Surface
local size=target.AbsoluteSize if size.X<=0 or size.Y<=0 then return end local
position=target.AbsolutePosition local x=math.clamp((input.Position.X-position.X
)/size.X,0,1)if target==transparencyBar then selected():SetTransparency(x,x~=
selected().Transparency)return elseif target==hue then selected().Hue=x else
selected().Saturation=x selected().Brightness=1-math.clamp((input.Position.Y-
position.Y)/size.Y,0,1)end local value=Color3.fromHSV(selected().Hue,selected().Saturation,selected().Brightness)selected():Set(value,value~=selected().Value,true)
end for _,target in{saturationValue,hue,transparencyBar}do connect(target.
MouseEnter,function()hovered=target feedback(target,drag and drag.Surface==
target or false)end)connect(target.MouseLeave,function()if hovered==target then
hovered=nil end feedback(target,drag and drag.Surface==target or false)end)
connect(target.InputBegan,function(input:InputObject)if drag or(input.
UserInputType~=Enum.UserInputType.MouseButton1 and input.UserInputType~=Enum.
UserInputType.Touch)then return end local focused=UserInputService:
GetFocusedTextBox()if focused then focused:ReleaseFocus()end drag={Surface=
target,Input=input}feedback(target,true)update(input)end)end connect(
UserInputService.InputChanged,function(input:InputObject)if drag and(input==drag
.Input or(drag.Input.UserInputType==Enum.UserInputType.MouseButton1 and input.
UserInputType==Enum.UserInputType.MouseMovement))then update(input)end end)
connect(UserInputService.InputEnded,function(input:InputObject)if drag and(input
==drag.Input or(drag.Input.UserInputType==Enum.UserInputType.MouseButton1 and
input.UserInputType==Enum.UserInputType.MouseButton1))then update(input)
feedback(drag.Surface,false)drag=nil end end)connect(UserInputService.
WindowFocusReleased,function()if drag then feedback(drag.Surface,false)end drag=
nil end)commitFields[hex]=function()local text=string.match(hex.Text,
'^%s*(.-)%s*$')or''text=string.gsub(text,'^#','')if(#text==3 or#text==6)and
string.match(text,'^%x+$')then if#text==3 then text=string.gsub(text,'.','%0%0')
end local value=Color3.fromHex(text)selected():Set(value,value~=selected().Value)
end refresh()end local channels={red,green,blue}commitFields[transparencyInput]=function()local number=tonumber(transparencyInput.Text)if finite(
number)and number>=0 and number<=100 then local value=number/100 selected():SetTransparency(value,value~=selected().Transparency)end refresh()end for index,
box in channels do commitFields[box]=function()local number=tonumber(box.
Text)if finite(number)and number>=0 and number<=255 then local value=selected().Value local rgb={value.R,value.G,value.B}rgb[index]=math.round(number)/255 value
=Color3.new(rgb[1],rgb[2],rgb[3])selected():Set(value,value~=selected().Value)end
refresh()end end for box,commit in pairs(commitFields)do connect(box.FocusLost,function()if skipFocusLost[box]then skipFocusLost[box]=nil else commit()end end)end connect(dismiss.Activated,function()self:_CloseDropdown()end)
connect(trigger:GetPropertyChangedSignal('AbsolutePosition'),function()self:
_CloseDropdown()end)connect(UserInputService.InputBegan,function(input:
InputObject)if input.KeyCode==Enum.KeyCode.Escape then self:_CloseDropdown()end
end)refresh(true)self:_EnterPopover(host)end function Library:CreateDivider(
config:{parent:Instance}):Frame assert(type(config)=='table',
'CreateDivider expects a configuration table')local parent=config.parent local
row=self:_Row(parent,'DividerRow',1)local line=frame('Line',row,UDim2.new(1,0,0,
1))paint(line,'BackgroundColor3','Stroke')line.BackgroundTransparency=0 return
row end function Library:CreateText(config:{parent:Instance,text:string,color:
Color3?}):TextLabel assert(type(config)=='table',
'CreateText expects a configuration table')local parent,text,color=config.parent
,config.text,config.color local row=self:_Row(parent,'TextRow',0)row.
AutomaticSize=Enum.AutomaticSize.Y local textLabel=label(row,'Text',text,12,
color or'TextSecondary',UDim2.new(1,0,0,0))textLabel.AutomaticSize=Enum.
AutomaticSize.Y textLabel.TextWrapped=true textLabel.TextTruncate=Enum.
TextTruncate.None return textLabel end function Library:CreateTag(config:{parent
:Instance,text:string,color:Color3?}):TextLabel assert(type(config)=='table',
'CreateTag expects a configuration table')local parent,text,color=config.parent,
config.text,config.color local row=self:_Row(parent,'TagRow',22)local tag=label(
row,'Tag',text,9,color or'Accent',UDim2.new(0,0,0,22))tag.AutomaticSize=Enum.
AutomaticSize.X tag.TextXAlignment=Enum.TextXAlignment.Center tag.TextTruncate=
Enum.TextTruncate.None paint(tag,'BackgroundColor3',color or'Accent')tag.
BackgroundTransparency=0.9 create('UIPadding',{Parent=tag,PaddingLeft=UDim.new(0
,7),PaddingRight=UDim.new(0,7)})corner(tag,4)return tag end function Library:
_Animate(instance:Instance,duration:number,goals:{[string]:any},completed:(()->(
))?)if self._destroyed or self._destroying then return end self._motionGoals=
self._motionGoals or{}self._motionGoals[instance]={Goals=goals,Duration=duration
,Completed=completed}goals=resolveGoals(instance,goals)self._motionConnections=
self._motionConnections or{}local connection=self._motionConnections[instance]if
connection then connection:Disconnect()self._motionConnections[instance]=nil end
local previous=self._visualTweens[instance]if previous then previous:Cancel()
previous:Destroy()end local tween=TweenService:Create(instance,TweenInfo.new(
duration,Theme.Motion.EasingStyle,Theme.Motion.EasingDirection),goals)self.
_visualTweens[instance]=tween self._motionConnections[instance]=tween.Completed:
Connect(function(state)if self._visualTweens[instance]~=tween then return end
self._motionConnections[instance]:Disconnect()self._motionConnections[instance]=
nil self._visualTweens[instance]=nil self._motionGoals[instance]=nil tween:
Destroy()if state==Enum.PlaybackState.Completed and completed then completed()
end end)tween:Play()end function Library:_CancelMotionTree(root:Instance)local
remove={}for instance in self._visualTweens do if instance==root or instance:
IsDescendantOf(root)then table.insert(remove,instance)end end for _,instance in
remove do if self._motionGoals then self._motionGoals[instance]=nil end local
connection=self._motionConnections and self._motionConnections[instance]if
connection then connection:Disconnect()self._motionConnections[instance]=nil end
local tween=self._visualTweens[instance]tween:Cancel()tween:Destroy()self.
_visualTweens[instance]=nil end end function Library:_EnterPopover(host:
CanvasGroup)local destination=host.Position host.Position=destination+UDim2.
fromOffset(0,4)host.GroupTransparency=1 self:_Animate(host,Theme.Motion.Enter,{
Position=destination,GroupTransparency=0})end function Library:_FinishView(view:
any)if view.Finished then return end view.Finished=true if self._closingViews
then self._closingViews[view]=nil end self:_CancelMotionTree(view.Host)view.Host
:Destroy()local backdrop=view.Dimmer or view.Dismiss self:_CancelMotionTree(
backdrop)backdrop:Destroy()local active=if view.Dimmer then self._popup else
self._openDropdown local closing=false for other in self._closingViews or{}do if
other.Layer==view.Layer then closing=true break end end view.Layer.Visible=
active~=nil or closing if view.OnClosed and not self._destroyed and not self.
_destroying then view.OnClosed()end end function Library:_FinishClosingViews(
layer:Instance?)local views={}for view in self._closingViews or{}do if layer==
nil or view.Layer==layer then table.insert(views,view)end end for _,view in
views do self:_FinishView(view)end end function Library:_RetireView(view:any,
instant:boolean?)if instant then self:_FinishView(view)return end self.
_closingViews=self._closingViews or{}self._closingViews[view]=true if view.
Dimmer then self:_Animate(view.Dimmer,Theme.Motion.Exit,{BackgroundTransparency=
1})end self:_Animate(view.Host,Theme.Motion.Exit,{Position=view.Host.Position+
UDim2.fromOffset(0,6),GroupTransparency=1},function()self:_FinishView(view)end)
end function Library:SelectTab(tabName:string)assert(not self._destroyed,
'Window destroyed')local selected=nil for _,tab in self._tabs do if tab.Name==
tabName then selected=tab break end end assert(selected,'Unknown tab: '..tabName
)local changed=self.ActiveTab~=selected self:_CloseToggleOptions(true)self:
_CloseDropdown()self:_CancelSlider()local focused=UserInputService:
GetFocusedTextBox()if focused then focused:ReleaseFocus()end self.ContentScroll.
Visible=false for _,tab in self._tabs do local active=tab==selected tab.Page.
Visible=active tab.Fade.Visible=active self:_Animate(tab.Button,Theme.Motion.
Fast,{BackgroundColor3=active and'TabSelected'or'TabHover',
BackgroundTransparency=active and 0 or 1})self:_Animate(tab.Label,Theme.Motion.
Fast,{TextColor3=active and'Text'or'TextSecondary'})tab.Button:SetAttribute(
'Selected',active)end self.ActiveTab=selected self:_BindLocale(self.HeaderTitle,
'Text',tabName)self:_BindLocale(self.HeaderSubtitle,'Text',function()return self
:_Translate(self.Title)..' / '..self:_Translate(tabName)end)self.Gui:
SetAttribute('ActiveTab',tabName)if changed then selected.Fade.GroupTransparency
=1 self:_Animate(selected.Fade,Theme.Motion.Enter,{GroupTransparency=0})end end
function Library:AddTab(config:{name:string}):any assert(type(config)=='table',
'AddTab expects a configuration table')local tabName=config.name assert(type(
tabName)=='string'and#tabName>0 and#tabName<=60,'Tab name must be 1 to 60 bytes'
)for _,tab in self._tabs do assert(tab.Name~=tabName,'Duplicate tab: '..tabName)
end self:CreateSidebar({})self:CreateContentArea({})local button=create(
'TextButton',{Name=tabName..'Tab',Parent=self.Navigation,Size=UDim2.new(1,0,0,43
),Text='',BackgroundColor3='TabHover',BackgroundTransparency=1,BorderSizePixel=0
,AutoButtonColor=false,LayoutOrder=#self._tabs+1})corner(button,7)local
textLabel=label(button,'Label',tabName,12,'TextSecondary',UDim2.new(1,-30,1,0),
UDim2.fromOffset(17,0))local fade=create('CanvasGroup',{Name='PageTransition',
Parent=self.Content,Size=self.ContentScroll.Size,Position=self.ContentScroll.
Position,BackgroundTransparency=1,BorderSizePixel=0,AutomaticSize=Enum.
AutomaticSize.None,Visible=false})local page=create('ScrollingFrame',{Name=
tabName,Parent=fade,Size=UDim2.fromScale(1,1),Position=UDim2.new(),
BackgroundTransparency=1,BorderSizePixel=0,CanvasSize=UDim2.new(),
AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=5,
ScrollBarImageColor3='Border',ScrollingDirection=Enum.ScrollingDirection.Y,
ClipsDescendants=true,Visible=false})page:SetAttribute('ConfigScope',tabName)
create('UIPadding',{Parent=page,PaddingBottom=UDim.new(0,Theme.Sizes.
ContentPaddingBottom)})self:_Connect(page:GetPropertyChangedSignal(
'CanvasPosition'),function()self:_CloseDropdown()end)local body=create('Frame',{
Name='PageContent',Parent=page,BackgroundTransparency=1,BorderSizePixel=0,Size=
UDim2.new(1,0,0,0),AutomaticSize=Enum.AutomaticSize.Y})create('UIPadding',{Name=
'StrokeClearance',Parent=body,PaddingBottom=UDim.new(0,4)})local columns=self:
CreateColumns({parent=body})local tab={Name=tabName,Button=button,Label=
textLabel,Page=page,Fade=fade,MainColumn=columns.MainColumn,OtherColumn=columns.
OtherColumn,Columns=columns.Columns}table.insert(self._tabs,tab)self:_Connect(
button.Activated,function()if not self._popup then self:SelectTab(tabName)end
end)self:_Connect(button.MouseEnter,function()if self.ActiveTab~=tab then self:
_Animate(button,Theme.Motion.Fast,{BackgroundColor3='TabHover',
BackgroundTransparency=0})end end)self:_Connect(button.MouseLeave,function()
local active=self.ActiveTab==tab self:_Animate(button,Theme.Motion.Fast,{
BackgroundColor3=active and'TabSelected'or'TabHover',BackgroundTransparency=
active and 0 or 1})end)self:_ApplyLayout()if not self.ActiveTab then self:
SelectTab(tabName)else page.Visible=false end return tab end function Library:
SetLanguage(language:string)assert(language=='English'or language==
'\u{7b80}\u{4f53}\u{4e2d}\u{6587}','Unsupported language')if self._destroyed
then return end self.Language=language self:_RefreshLocale()self.Gui:
SetAttribute('MoonLanguage',language)for _,binding in self._settingsText or{}do
binding.Instance[binding.Property]=if language==
'\u{7b80}\u{4f53}\u{4e2d}\u{6587}'then binding.Chinese else binding.English end
for _,dropdown in pairs({self.LanguageDropdown,self.AccountLanguageDropdown})do
if dropdown.Value~=language then dropdown:Set(language,false)end end self:
_ConfigurationChanged()end local function profileName(value:any):boolean if
type(value)~='string'or#value==0 or#value>48 or not value:match('^[%w_%- ]+$')or
value:match('^%s')or value:match('%s$')then return false end local upper=string.
upper(value)return upper~='SETTINGS'and upper~='CON'and upper~='PRN'and upper~=
'AUX'and upper~='NUL'and not upper:match('^COM%d$')and not upper:match('^LPT%d$'
)end function Library:_ConfigRead(path:string):(any,string?)local state=self.
Configuration if not state or not state.IO then return nil,
'File storage is unavailable in this environment.'end local ok,result=pcall(
function()if not state.IO.isfile(path)and not state.IO.isfile(path..'.bak')then
return nil end local source=if state.IO.isfile(path)then state.IO.readfile(path)
else state.IO.readfile(path..'.bak')assert(type(source)=='string'and#source<=
1048576,'Configuration file is too large')local decoded,value=pcall(game:
GetService('HttpService').JSONDecode,game:GetService('HttpService'),source)if
decoded then return value end if state.IO.isfile(path..'.bak')then local backup=
state.IO.readfile(path..'.bak')assert(type(backup)=='string'and#backup<=1048576,
'Configuration backup is too large')return game:GetService('HttpService'):
JSONDecode(backup)end error(value)end)return if ok then result else nil,if ok
then nil else tostring(result)end function Library:_ConfigWrite(path:string,
value:any):(boolean,string?)local state=self.Configuration if not state or not
state.IO then return false,'File storage is unavailable in this environment.'end
local ok,result=pcall(function()local cursor=''for segment in state.Folder:
gmatch('[^/]+')do cursor=if cursor==''then segment else cursor..'/'..segment if
not state.IO.isfolder(cursor)then state.IO.makefolder(cursor)end end local
source=game:GetService('HttpService'):JSONEncode(value)assert(#source<=1048576,
'Configuration file is too large')local temporary=path..'.tmp'state.IO.
writefile(temporary,source)assert(state.IO.readfile(temporary)==source,
'Temporary configuration verification failed')if state.IO.isfile(path)then local
previous=state.IO.readfile(path)local valid=pcall(game:GetService('HttpService')
.JSONDecode,game:GetService('HttpService'),previous)if valid then state.IO.
writefile(path..'.bak',previous)assert(state.IO.readfile(path..'.bak')==previous
,'Configuration backup verification failed')end end state.IO.writefile(path,
source)assert(state.IO.readfile(path)==source,
'Configuration write verification failed')state.IO.delfile(temporary)end)return
ok,if ok then nil else tostring(result)end function Library:
_SaveConfigPreferences():(boolean,string?)local state=self.Configuration return
self:_ConfigWrite(state.Folder..'/settings.json',{version=1,selected=state.
Selected,automation={save=state.AutoSave,load=state.AutoLoad},profiles=state.
Profiles})end function Library:_SyncConfigurationUI()local state=self.
Configuration if not state then return end for _,dropdown in pairs({self.
AccountConfigDropdown,self.ConfigDropdown})do dropdown:Refresh(state.Profiles,
state.Selected)end local automation={}if state.AutoSave then table.insert(
automation,'Save')end if state.AutoLoad then table.insert(automation,'Load')end
for _,dropdown in pairs({self.AccountAutomation,self.ConfigAutomation})do
dropdown:Set(automation,false)end end function Library:_InitConfiguration(
options:any)options=options or{}assert(type(options)=='table',
'configuration must be a table')local name=options.fileName or'Default'assert(
profileName(name),'Invalid configuration fileName')local folder=options.
customFolder or options.folderName or('Moon/Configs/'..(self.Title:gsub(
'[^%w_%-]','_'))..'/'..tostring(game.PlaceId))assert(type(folder)=='string'and#
folder<=200 and folder:match('^[%w_/%- ]+$')and folder:sub(1,1)~='/'and folder:
sub(-1)~='/'and not folder:find('//',1,true),'Invalid configuration folderName')
for segment in folder:gmatch('[^/]+')do assert(profileName(segment),
'Invalid configuration folder segment')end local environment=getfenv()local io={
}for _,key in{'isfile','readfile','writefile','isfolder','makefolder','delfile'}
do if type(environment[key])~='function'then io=nil break end io[key]=
environment[key]end if io then io.listfiles=environment.listfiles end local
state={Folder=folder,Selected=name,Profiles={name},AutoSave=options.autoSave~=
false,AutoLoad=options.autoLoad~=false,IO=io,Controls={},Excluded={},Stored={},
Ready=false,Busy=false,Dirty=false,Suspended=false}self.Configuration=state if
io and type(io.listfiles)=='function'then local ok,files=pcall(io.listfiles,
folder)if ok and type(files)=='table'then for _,path in files do local profile=
if type(path)=='string'then path:match('([^/\\]+)%.json$')else nil if profile
and profile~='settings'and profileName(profile)and not table.find(state.Profiles
,profile)and#state.Profiles<100 then table.insert(state.Profiles,profile)end end
end end if io then local preferences,issue=self:_ConfigRead(folder..
'/settings.json')if issue then state.Error=issue state.Suspended=true elseif
preferences~=nil then local valid=type(preferences)=='table'and preferences.
version==1 and profileName(preferences.selected)and type(preferences.automation)
=='table'and type(preferences.automation.save)=='boolean'and type(preferences.
automation.load)=='boolean'and type(preferences.profiles)=='table'and#
preferences.profiles<=100 local seen={}if valid then for index,item in
preferences.profiles do if type(index)~='number'or index%1~=0 or index<1 or
index>#preferences.profiles or not profileName(item)or seen[item]then valid=
false break end seen[item]=true end end if valid and seen[preferences.selected]
then state.Selected,state.Profiles=preferences.selected,table.clone(preferences.
profiles)state.AutoSave,state.AutoLoad=preferences.automation.save,preferences.
automation.load else state.Error='Invalid configuration preferences'state.
Suspended=true end end end task.defer(function()if self._destroyed then return
end if state.AutoLoad and not state.Suspended and state.IO then local saved,
issue=self:_ConfigRead(state.Folder..'/'..state.Selected..'.json')if issue then
state.Error=issue state.Suspended=true elseif saved~=nil then local ok,failure=
self:LoadConfiguration(state.Selected)if not ok then state.Error=failure state.
Suspended=true end end end state.Ready=true self:_SyncConfigurationUI()if state.
Error then self:Notify({message=state.Error,duration=5})end end)end function
Library:_ControlChanged(component:any)if component.ConfigKey then self:
_ConfigurationChanged()end end function Library:_ConfigurationChanged()local
state=self.Configuration if not state or state.Busy or self._destroyed or not
state.Ready then return end state.Dirty=true if not state.AutoSave or state.
Suspended or not state.IO then return end if state.Timer then pcall(task.cancel,
state.Timer)end state.Timer=task.delay(0.65,function()state.Timer=nil if self.
_destroyed or not state.AutoSave or state.Suspended then return end local ok,
issue=self:SaveConfiguration()if not ok then state.Error=issue state.Suspended=
true self:Notify({message=tostring(issue),duration=5})end end)end function
Library:_ConfigValue(component:any):any local value=component.Value if component
.ConfigKind=='color'then return{color=value:ToHex(),transparency=component.
Transparency}end return if type(value)=='table'then table.clone(value)else value
end function Library:_ValidateConfigValue(component:any,value:any):boolean local
kind=component.ConfigKind if kind=='keybind'then local ok=pcall(keyName,value)
return ok end if kind=='toggle'then return type(value)=='boolean'end if kind==
'slider'then return finite(value)and value>=component.Minimum and value<=
component.Maximum end if kind=='input'then return type(value)=='string'and#value
<=(component.MaxLength or 1024)end if kind=='color'then return type(value)==
'table'and type(value.color)=='string'and#value.color==6 and value.color:match(
'^%x+$')~=nil and finite(value.transparency)and value.transparency>=0 and value.
transparency<=1 end if kind=='dropdown'then if not component.Multiple then
return table.find(component.Options,value)~=nil end if type(value)~='table'or#
value>#component.Options then return false end for key,item in value do if type(
key)~='number'or key%1~=0 or key<1 or key>#value or not table.find(component.
Options,item)then return false end end return true end return false end function
Library:_ApplyConfigValue(component:any,value:any)if component.ConfigKind==
'color'then component:SetTransparency(value.transparency,false)component:Set(
Color3.fromHex(value.color),true)else component:Set(value,true,true)end end
function Library:_RegisterConfig(component:any,config:any,kind:string)assert(
config.persist==nil or type(config.persist)=='boolean',
'Control persist must be boolean')local state=self.Configuration if not state
then return end local current=config.parent while current and current~=self.Gui
do if current:GetAttribute('ConfigExcluded')then return end current=current.
Parent end local key=config.flag if key==nil then local path={config.text}
current=config.parent while current and current~=self.Window do local scope=
current:GetAttribute('ConfigScope')if scope then table.insert(path,1,scope)end
current=current.Parent end key=table.concat(path,'/')end assert(type(key)==
'string'and#key>0 and#key<=256,'Configuration flag must be 1\u{2013}256 bytes')
assert(not state.Controls[key]or state.Controls[key]._dead,
'Duplicate configuration flag: '..key)assert(not state.Excluded[key]or state.
Excluded[key]._dead,'Duplicate configuration flag: '..key)if config.persist==
false then state.Controls[key]=nil state.Excluded[key]=component return end
state.Excluded[key]=nil component.ConfigKind,component.ConfigKey=kind,key state.
Controls[key]=component local originalSet=component.Set component.Set=function(
control:any,...:any)originalSet(control,...)if not control._dead then self:
_ControlChanged(control)end end if kind=='color'then local originalTransparency=
component.SetTransparency component.SetTransparency=function(control:any,...:any
)originalTransparency(control,...)if not control._dead then self:
_ControlChanged(control)end end end if state.AutoLoad and state.Stored[key]~=nil
then local saved=state.Stored[key]if saved.kind==kind and self:
_ValidateConfigValue(component,saved.value)then state.Busy=true self:
_ApplyConfigValue(component,saved.value)state.Busy=false else state.Suspended=
true state.Error='Invalid configuration value: '..key self:Notify({message=state
.Error,duration=5})end end end function Library:SaveConfiguration(name:string?):
(boolean,string?)local state=self.Configuration if not state then return false,
'Configuration is not initialized'end name=name or state.Selected if not
profileName(name)then return false,
'Use 1\u{2013}48 letters, digits, spaces, - or _ for a profile name.'end if not
table.find(state.Profiles,name)and#state.Profiles>=100 then return false,
'Maximum of 100 profiles reached'end local values=if state.StoredName==name then
table.clone(state.Stored)else{}for key,component in state.Excluded do if not
component._dead then values[key]=nil end end for key,component in state.Controls
do if not component._dead then values[key]={kind=component.ConfigKind,value=self
:_ConfigValue(component)}end end local ok,issue=self:_ConfigWrite(state.Folder..
'/'..name..'.json',{version=1,values=values,theme=self.ThemeName or DefaultTheme
,language=self.Language or'English'})if not ok then return false,issue end state
.Selected,state.Stored,state.Dirty,state.Suspended,state.StoredName=name,values,
false,false,name state.Error=nil if not table.find(state.Profiles,name)then
table.insert(state.Profiles,name)table.sort(state.Profiles)end local
preferencesOK,preferencesIssue=self:_SaveConfigPreferences()self:
_SyncConfigurationUI()return preferencesOK,preferencesIssue end function Library
:LoadConfiguration(name:string?):(boolean,string?)local state=self.Configuration
if not state then return false,'Configuration is not initialized'end name=name
or state.Selected if not profileName(name)then return false,
'Invalid profile name'end local saved,issue=self:_ConfigRead(state.Folder..'/'..
name..'.json')if not table.find(state.Profiles,name)and#state.Profiles>=100 then
return false,'Maximum of 100 profiles reached'end if issue then return false,
issue end if saved==nil then return false,'Profile does not exist: '..name end
if type(saved)~='table'or saved.version~=1 or type(saved.values)~='table'or not
Palettes[themeName(saved.theme)]or(saved.language~='English'and saved.language~=
'\u{7b80}\u{4f53}\u{4e2d}\u{6587}')then return false,
'Invalid configuration file'end local count=0 for key,entry in saved.values do
count+=1 if count>1000 or type(key)~='string'or#key>256 or type(entry)~='table'
or type(entry.kind)~='string'then return false,'Invalid configuration values'end
local component=state.Controls[key]if component and not component._dead and(
entry.kind~=component.ConfigKind or not self:_ValidateConfigValue(component,
entry.value))then return false,'Invalid configuration value: '..key end end if
state.Timer then pcall(task.cancel,state.Timer)state.Timer=nil end state.Busy=
true self:_CancelSlider()self:_CloseDropdown(true)local ok,failure=pcall(
function()self:SetTheme(saved.theme)self:SetLanguage(saved.language)for key,
component in state.Controls do if not component._dead and saved.values[key]then
self:_ApplyConfigValue(component,saved.values[key].value)end end end)state.Busy=
false if not ok then return false,tostring(failure)end state.Selected,state.
Stored,state.Dirty,state.Suspended,state.StoredName=name,saved.values,false,
false,name state.Error=nil if not table.find(state.Profiles,name)then table.
insert(state.Profiles,name)table.sort(state.Profiles)end self:
_SyncConfigurationUI()if state.Ready then return self:_SaveConfigPreferences()
end return true end function Library:DeleteConfiguration(name:string?):(boolean,
string?)local state=self.Configuration if not state or not state.IO then return
false,'File storage is unavailable in this environment.'end name=name or state.
Selected if not profileName(name)then return false,'Invalid profile name'end
local path=state.Folder..'/'..name..'.json'local ok,issue=pcall(function()
assert(state.IO.isfile(path),'Profile does not exist')state.IO.delfile(path)
assert(not state.IO.isfile(path),'Profile deletion failed')for _,suffix in{
'.bak','.tmp'}do if state.IO.isfile(path..suffix)then state.IO.delfile(path..
suffix)end end end)if not ok then return false,tostring(issue)end if state.Timer
then pcall(task.cancel,state.Timer)state.Timer=nil end local index=table.find(
state.Profiles,name)if index then table.remove(state.Profiles,index)end if#state
.Profiles==0 then state.Profiles={'Default'}end if state.Selected==name then
state.Selected=state.Profiles[1]state.Stored={}state.StoredName=nil state.Dirty=
false end self:_SyncConfigurationUI()return self:_SaveConfigPreferences()end
function Library:SetAutomation(options:{string}):(boolean,string?)local state=
self.Configuration if not state then return false,
'Configuration is not initialized'end for _,item in options do assert(item==
'Save'or item=='Load','Invalid automation option')end state.AutoSave,state.
AutoLoad=table.find(options,'Save')~=nil,table.find(options,'Load')~=nil if
state.Timer then pcall(task.cancel,state.Timer)state.Timer=nil end local ok,
issue=self:_SaveConfigPreferences()if ok and state.AutoSave and not state.
Suspended then self:_ConfigurationChanged()end self:_SyncConfigurationUI()return
ok,issue end function Library:_ConfigAction(action:string,name:string?)local
method=if action=='Save'then self.SaveConfiguration elseif action=='Load'then
self.LoadConfiguration else self.DeleteConfiguration local ok,issue=method(self,
name)self:Notify({message=if ok then action..': '..(name or self.Configuration.
Selected)else tostring(issue),duration=3})end function Library:Save(name:string?
):(boolean,string?)return self:SaveConfiguration(name)end function Library:Load(
name:string?):(boolean,string?)return self:LoadConfiguration(name)end function
Library:DeleteConfig(name:string?):(boolean,string?)return self:
DeleteConfiguration(name)end function Library:ListConfigs():{string}return if
self.Configuration then table.clone(self.Configuration.Profiles)else{}end
function Library:_SettingsText(instance:any,property:string,english:string,
chinese:string)local properties=self._localeBindings and self._localeBindings[
instance]local binding=properties and properties[property]if binding then if
binding.Connection then binding.Connection:Disconnect()end if binding.Destroying
then binding.Destroying:Disconnect()end properties[property]=nil end self.
_settingsText=self._settingsText or{}table.insert(self._settingsText,{Instance=
instance,Property=property,English=english,Chinese=chinese})instance[property]=
if self.Language=='\u{7b80}\u{4f53}\u{4e2d}\u{6587}'then chinese else english
end function Library:_CloseAccountSettings(instant:boolean?)if not self.
SettingsPanel then return end self._settingsOpen=false self:_CloseDropdown(true)
local focused=UserInputService:GetFocusedTextBox()if focused and focused:
IsDescendantOf(self.SettingsPanel)then focused:ReleaseFocus()end self.
AccountButton:SetAttribute('Expanded',false)if instant then self:
_CancelMotionTree(self.SettingsPanel)self.SettingsLayer.Visible=false self.
SettingsPanel.GroupTransparency=1 else self:_Animate(self.SettingsPanel,Theme.
Motion.Exit,{GroupTransparency=1,Position=self.SettingsPanel.Position+UDim2.
fromOffset(0,6)},function()if not self._settingsOpen then self.SettingsLayer.
Visible=false end end)end end function Library:_CreateProfileControls(parent:
Instance,account:boolean)local state=self.Configuration local selected=if state
then state.Selected else'Default'local name=self:CreateInput({parent=parent,text
='Name',placeholder='Profile name',default=selected,persist=false})local
profiles=self:CreateDropdown({parent=parent,text='Profile',options=if state then
state.Profiles else{'Default'},default=selected,persist=false,callback=function(
value)if not state then return end if state.Timer then pcall(task.cancel,state.
Timer)state.Timer=nil end state.Selected=value name:Set(value,false)if state.
AutoLoad then local ok,issue=self:LoadConfiguration(value)if not ok then state.
Suspended=true self:Notify({message=tostring(issue)})end else local ok,issue=
self:_SaveConfigPreferences()if not ok then self:Notify({message=tostring(issue)
})end end self:_SyncConfigurationUI()end})local automation={}if not state or
state.AutoSave then table.insert(automation,'Save')end if state and state.
AutoLoad then table.insert(automation,'Load')end local automate=self:
CreateDropdown({parent=parent,text='Automation',options={'Save','Load'},default=
automation,multiple=true,persist=false,callback=function(values)local ok,issue=
self:SetAutomation(values)if not ok then self:Notify({message=tostring(issue)})
end end})if account then self.AccountConfigName,self.AccountConfigDropdown,self.
AccountAutomation=name,profiles,automate else self.ConfigName,self.
ConfigDropdown,self.ConfigAutomation=name,profiles,automate end self:
_SettingsText(name.Row:FindFirstChild('Label'),'Text','Name','\u{540d}\u{79f0}')
self:_SettingsText(name.TextBox,'PlaceholderText','Profile name',
'\u{914d}\u{7f6e}\u{540d}\u{79f0}')self:_SettingsText(profiles.Row:
FindFirstChild('Label'),'Text','Profile','\u{9009}\u{62e9}\u{914d}\u{7f6e}')self
:_SettingsText(automate.Row:FindFirstChild('Label'),'Text','Automation',
'\u{81ea}\u{52a8}\u{5316}')local actions=self:_Row(parent,'ProfileActions',Theme
.Sizes.ButtonHeight)list(actions,8,Enum.FillDirection.Horizontal)for _,names in{
{'Save','\u{4fdd}\u{5b58}'},{'Load','\u{52a0}\u{8f7d}'},{'Delete',
'\u{5220}\u{9664}'}}do local action=self:CreateButton({parent=actions,text=names
[1],callback=function()self:_ConfigAction(names[1],if names[1]=='Save'then name.
Value else profiles.Value)end})self:_SettingsText(action.Button,'Text',names[1],
names[2])local resize=action.Resize action.Resize=function()resize()action.Row.
Size=UDim2.new(1/3,-16/3,0,action.Row.Size.Y.Offset)actions.Size=UDim2.new(1,0,0
,action.Row.Size.Y.Offset)end action.Resize()end end function Library:
_CreateAccountSettings()local dismiss=create('TextButton',{Name=
'DismissSettings',Parent=self.SettingsLayer,Size=UDim2.fromScale(1,1),Text='',
BackgroundTransparency=1,BorderSizePixel=0,AutoButtonColor=false,ZIndex=1})self.
SettingsPanel=create('CanvasGroup',{Name='AccountSettings',Parent=self.
SettingsLayer,Size=UDim2.fromOffset(400,492),BackgroundTransparency=1,
BorderSizePixel=0,ZIndex=2,GroupTransparency=1})self.SettingsPanel:SetAttribute(
'ConfigExcluded',true)self.SettingsPanel:SetAttribute('LocaleExcluded',true)self
.SettingsScale=create('UIScale',{Parent=self.SettingsPanel,Scale=Theme.Sizes.
UIScale})local surface=frame('Surface',self.SettingsPanel,UDim2.fromScale(1,1))
paint(surface,'BackgroundColor3','Popover')surface.BackgroundTransparency=0
corner(surface,Theme.Radius.Group)stroke(surface,'DropdownBorder')local heading=
label(surface,'Title','UI settings',13,'Text',UDim2.new(1,-32,0,28),UDim2.
fromOffset(16,12))self:_SettingsText(heading,'Text','UI settings',
'\u{754c}\u{9762}\u{8bbe}\u{7f6e}')local body=create('ScrollingFrame',{Name=
'SettingsContent',Parent=surface,Size=UDim2.new(1,-32,1,-56),Position=UDim2.
fromOffset(16,48),BackgroundTransparency=1,BorderSizePixel=0,CanvasSize=UDim2.
new(),AutomaticCanvasSize=Enum.AutomaticSize.Y,ScrollBarThickness=2,
ScrollBarImageColor3='Border',ClipsDescendants=true})list(body,8)create(
'UIPadding',{Parent=body,PaddingBottom=UDim.new(0,8),PaddingRight=UDim.new(0,4)}
)local function caption(control:any,english:string,chinese:string)self:
_SettingsText(control.Row:FindFirstChild('Label'),'Text',english,chinese)end
self.AccountThemeDropdown=self:CreateDropdown({parent=body,text='Theme',options=
ThemeNames,default=self.ThemeName or DefaultTheme,callback=function(name)self:
SetTheme(name)end})caption(self.AccountThemeDropdown,'Theme','\u{4e3b}\u{9898}')
self.AccountLanguageDropdown=self:CreateDropdown({parent=body,text='Language',
options={'English','\u{7b80}\u{4f53}\u{4e2d}\u{6587}'},default=self.Language or
'English',callback=function(language)self:SetLanguage(language)end})caption(self
.AccountLanguageDropdown,'Language','\u{8bed}\u{8a00}')self:CreateDivider({
parent=body})local configLabel=self:CreateText({parent=body,text='Configuration'
})self:_SettingsText(configLabel,'Text','Configuration','\u{914d}\u{7f6e}')self:
_CreateProfileControls(body,true)self:_Connect(dismiss.Activated,function()self:
_CloseAccountSettings()end)end function Library:OpenAccountSettings()if self.
_destroyed or not self._visible or self._popup or self.ModalLayer.Visible then
return end self:CreateSidebar({})if self._settingsOpen then return end self:
_CloseToggleOptions(true)if not self.SettingsPanel then self:
_CreateAccountSettings()end self:_CloseDropdown(true)self:_CancelSlider()local
size=self.Root.AbsoluteSize local margin=Theme.Sizes.ViewportMargin local scale=
math.min(self.Scale.Scale,math.max(1,size.X-margin*2)/400,math.max(1,size.Y-
margin*2)/492)self.SettingsScale.Scale=scale local position=self.AccountButton.
AbsolutePosition-self.Root.AbsolutePosition local width,height=400*scale,492*
scale self.SettingsPanel.Position=UDim2.fromOffset(math.clamp(position.X,margin,
math.max(margin,size.X-width-margin)),math.clamp(position.Y-height,margin,math.
max(margin,size.Y-height-margin)))self._settingsOpen=true self.SettingsLayer.
Visible=true self.AccountButton:SetAttribute('Expanded',true)self:_EnterPopover(
self.SettingsPanel)end function Library:CreateConfigurationPage(config:{}):any
assert(type(config)=='table',
'CreateConfigurationPage expects a configuration table')if self.
ConfigurationPage then return self.ConfigurationPage end local tab=self:AddTab({
name='Configuration'})tab.Page:SetAttribute('ConfigExcluded',true)tab.Page:
SetAttribute('LocaleExcluded',true)local profile=self:CreateGroup({parent=tab.
MainColumn,title='PROFILES'})self:_CreateProfileControls(profile,false)local
appearance=self:CreateGroup({parent=tab.OtherColumn,title='APPEARANCE'})self.
ThemeDropdown=self:CreateDropdown({parent=appearance,text='Theme',options=
ThemeNames,default=self.ThemeName or DefaultTheme,callback=function(name)self:
SetTheme(name)end})self.LanguageDropdown=self:CreateDropdown({parent=appearance,
text='Language',options={'English','\u{7b80}\u{4f53}\u{4e2d}\u{6587}'},default=
self.Language or'English',callback=function(language)self:SetLanguage(language)
end})self:CreateToggle({parent=appearance,text='Interface animations',default=
true})self:CreateDivider({parent=appearance})self:CreateTag({parent=appearance,
text='PREVIEW'})self:CreateText({parent=appearance,text=
[[Theme changes apply immediately. Language applies to account settings. Animation options remain previews.]]
})self.ConfigurationPage=tab return tab end function Library:_InitAdvancedLayers
()self.ToastHost=frame('ToastHost',self.ToastLayer,UDim2.new(0,315,1,-40),UDim2.
new(1,-20,0,20))self.ToastHost.AnchorPoint=Vector2.new(1,0)self.ToastScale=
create('UIScale',{Parent=self.ToastHost,Scale=Theme.Sizes.UIScale})list(self.
ToastHost,10)end function Library:_ResizeAdvancedLayers()if self.ToastHost then
self.ToastHost.Size=UDim2.new(0,math.min(315,math.max(1,(self.Root.AbsoluteSize.
X-40)/Theme.Sizes.UIScale)),1,-40)end if self._popup then self._popup.Host.Size=
UDim2.fromOffset(math.min(420,math.max(1,(self.Root.AbsoluteSize.X-32)/self.
Scale.Scale)),0)end end function Library:Notify(config:{title:string?,message:
string,duration:number?}):any assert(type(config)=='table',
'Notify expects a configuration table')local title,message,duration=config.title
,config.message,config.duration assert(not self._destroyed,'Window destroyed')
assert((title==nil or(type(title)=='string'and#title<=256))and type(message)==
'string'and#message<=2048,'Notification text too long')local hasTitle=title~=nil
and string.find(title,'%S')~=nil duration=duration or 4 assert(finite(duration)
and duration>=0,'Duration must be finite and nonnegative')duration=math.clamp(
duration,0.2,60)local count=0 local oldest=nil for item in self._toasts do count
+=1 if not oldest or item.Order<oldest.Order then oldest=item end end if count>=
4 and oldest then oldest:Destroy()end self._toastSerial+=1 local padding=if
hasTitle then 13 else 9 local minimumHeight=if hasTitle then math.ceil(22*Theme.
Sizes.FontScale+4+padding*2)else 22+padding*2 local slot=frame('ToastSlot',self.
ToastHost,UDim2.new(1,0,0,minimumHeight))slot.LayoutOrder=self._toastSerial
local toast=create('CanvasGroup',{Name='Toast',Parent=slot,Size=UDim2.new(1,24,0
,minimumHeight+24),Position=UDim2.fromOffset(4,-8),GroupTransparency=1,
BorderSizePixel=0})toast.BackgroundTransparency=1 local shadow=frame(
'ToastShadow',toast,UDim2.fromScale(1,1),UDim2.fromOffset(0,2))shadow.ZIndex=1
shadowLayers(shadow)local surface=frame('Surface',toast,UDim2.new(1,-24,1,-24),
UDim2.fromOffset(12,12))paint(surface,'BackgroundColor3','Popover')surface.
BackgroundTransparency=0.02 surface.ZIndex=2 corner(surface,Theme.Radius.Window)
stroke(surface,'WindowBorder')local copy=frame('Copy',toast,UDim2.new(1,-52,0,0)
,UDim2.fromOffset(26,12))copy.ZIndex=3 copy.AutomaticSize=Enum.AutomaticSize.Y
create('UIPadding',{Parent=copy,PaddingTop=UDim.new(0,padding),PaddingBottom=
UDim.new(0,padding)})list(copy,4)if hasTitle then local heading=label(copy,
'Title',title::string,12,'Text',UDim2.new(1,0,0,0))heading.LayoutOrder=1 heading
.AutomaticSize=Enum.AutomaticSize.Y heading.TextWrapped=true heading.
TextTruncate=Enum.TextTruncate.None end local body=label(copy,'Message',message,
if hasTitle then 10 else 11,if hasTitle then'TextSecondary'else'Text',if
hasTitle then UDim2.new(1,0,0,0)else UDim2.new(1,0,0,22))body.LayoutOrder=2 body
.AutomaticSize=if hasTitle then Enum.AutomaticSize.Y else Enum.AutomaticSize.
None body.TextWrapped=hasTitle body.TextTruncate=if hasTitle then Enum.
TextTruncate.None else Enum.TextTruncate.AtEnd local owner=self local item:any={
Order=self._toastSerial,Slot=slot,Frame=toast,_dead=false,_closing=false}local
enter=TweenService:Create(toast,TweenInfo.new(Theme.Motion.ToastEnter,Enum.
EasingStyle.Quint,Enum.EasingDirection.Out),{Position=UDim2.fromOffset(-12,-12),
GroupTransparency=0})local exit=TweenService:Create(toast,TweenInfo.new(Theme.
Motion.ToastExit,Enum.EasingStyle.Quad,Enum.EasingDirection.Out),{
GroupTransparency=1})local collapse:Tween?=nil local connections={}local timer:
thread?=nil local function resize()if item._dead or item._closing then return
end local scale=if owner.ToastScale then owner.ToastScale.Scale else Theme.Sizes
.UIScale local height=math.max(minimumHeight,copy.AbsoluteSize.Y/scale)slot.Size
=UDim2.new(1,0,0,height)toast.Size=UDim2.new(1,24,0,height+24)end table.insert(
connections,copy:GetPropertyChangedSignal('AbsoluteSize'):Connect(resize))
function item:Destroy()if self._dead then return end self._dead=true if timer
then pcall(task.cancel,timer)timer=nil end for _,connection in connections do
connection:Disconnect()end enter:Cancel()exit:Cancel()enter:Destroy()exit:
Destroy()if collapse then collapse:Cancel()collapse:Destroy()end slot:Destroy()
owner._toasts[self]=nil if not next(owner._toasts)then owner.ToastLayer.Visible=
false end end function item:Dismiss()if self._dead or self._closing then return
end self._closing=true if timer then pcall(task.cancel,timer)timer=nil end enter
:Cancel()exit:Play()end table.insert(connections,exit.Completed:Connect(function
(state)if state==Enum.PlaybackState.Completed then local scale=if owner.
ToastScale then owner.ToastScale.Scale else Theme.Sizes.UIScale local height=
slot.AbsoluteSize.Y/scale slot.AutomaticSize=Enum.AutomaticSize.None slot.Size=
UDim2.new(1,0,0,height)slot.ClipsDescendants=true toast.Visible=false collapse=
TweenService:Create(slot,TweenInfo.new(Theme.Motion.ToastCollapse,Enum.
EasingStyle.Quart,Enum.EasingDirection.Out),{Size=UDim2.new(1,0,0,0)})table.
insert(connections,collapse.Completed:Connect(function(collapseState)if
collapseState==Enum.PlaybackState.Completed then item:Destroy()end end))collapse
:Play()end end))self._toasts[item]=true self.ToastLayer.Visible=true enter:Play(
)timer=task.delay(duration+Theme.Motion.ToastEnter,function()timer=nil item:
Dismiss()end)return item end function Library:_ClosePopup(notifyCancel:boolean,
instant:boolean?,afterClose:any)local popup=self._popup if not popup then if
instant then self:_FinishClosingViews(self.ModalLayer)end return end self._popup
=nil for _,connection in popup.Connections do connection:Disconnect()end popup.
Layer=self.ModalLayer popup.OnClosed=function()invoke(if notifyCancel then popup
.Cancel else afterClose,nil)end self:_RetireView(popup,instant)end function
Library:ShowPopup(config:{title:string,message:string,confirmCallback:any,
cancelCallback:any}):any assert(type(config)=='table',
'ShowPopup expects a configuration table')local title,message,confirmCallback,
cancelCallback=config.title,config.message,config.confirmCallback,config.
cancelCallback assert(not self._destroyed,'Window destroyed')assert(type(title)
=='string'and type(message)=='string'and#title<=256 and#message<=2048,
'Popup text too long')assert(confirmCallback==nil or type(confirmCallback)==
'function','Confirm callback must be function')assert(cancelCallback==nil or
type(cancelCallback)=='function','Cancel callback must be function')self:
_CloseToggleOptions(true)self:_CloseAccountSettings(true)self:_ClosePopup(false,
true)if self._destroyed or self._destroying then return nil end self:
_CloseDropdown(true)self:_CancelSlider()self._drag=nil local focused=
UserInputService:GetFocusedTextBox()if focused then focused:ReleaseFocus()end
local dimmer=create('TextButton',{Name='Dimmer',Parent=self.ModalLayer,Size=
UDim2.fromScale(1,1),BackgroundColor3=Color3.new(),BackgroundTransparency=0.4,
BorderSizePixel=0,Text='',AutoButtonColor=false,ZIndex=1,Modal=true})local host=
create('CanvasGroup',{Name='DialogHost',Parent=self.ModalLayer,Size=UDim2.
fromOffset(math.min(420,(self.Root.AbsoluteSize.X-32)/self.Scale.Scale),0),
Position=UDim2.fromScale(0.5,0.5),BackgroundTransparency=1,BorderSizePixel=0})
host.AutomaticSize=Enum.AutomaticSize.Y host.AnchorPoint=Vector2.new(0.5,0.5)
host.ZIndex=2 create('UIScale',{Parent=host,Scale=self.Scale.Scale})local dialog
=create('TextButton',{Name='ConfirmDialog',Parent=host,Size=UDim2.new(1,0,0,0),
AutomaticSize=Enum.AutomaticSize.Y,Text='',AutoButtonColor=false,Selectable=
false,BorderSizePixel=0,Active=true})paint(dialog,'BackgroundColor3','Group')
dialog.BackgroundTransparency=0 corner(dialog,12)stroke(dialog,'DropdownBorder')
create('UIPadding',{Parent=dialog,PaddingTop=UDim.new(0,20),PaddingBottom=UDim.
new(0,20),PaddingLeft=UDim.new(0,22),PaddingRight=UDim.new(0,22)})list(dialog,14
)local heading=label(dialog,'Title',title,15,'Text',UDim2.new(1,0,0,0))heading.
AutomaticSize=Enum.AutomaticSize.Y heading.TextWrapped=true heading.TextTruncate
=Enum.TextTruncate.None heading.LayoutOrder=1 local body=label(dialog,'Message',
message,12,'TextSecondary',UDim2.new(1,0,0,0))body.AutomaticSize=Enum.
AutomaticSize.Y body.TextWrapped=true body.TextTruncate=Enum.TextTruncate.None
body.LayoutOrder=2 local actions=frame('Actions',dialog,UDim2.new(1,0,0,33))
actions.LayoutOrder=3 local cancel=create('TextButton',{Name='Cancel',Parent=
actions,Size=UDim2.new(0.5,-5,1,0),Text='Cancel',BackgroundColor3='Control',
TextColor3='TextSecondary',BorderSizePixel=0,Font=Enum.Font.GothamMedium,
TextSize=12*Theme.Sizes.FontScale})local confirm=create('TextButton',{Name=
'Confirm',Parent=actions,Position=UDim2.new(0.5,5,0,0),Size=UDim2.new(0.5,-5,1,0
),Text='Confirm',BackgroundColor3='Accent',TextColor3='Background',
BorderSizePixel=0,Font=Enum.Font.GothamMedium,TextSize=12*Theme.Sizes.FontScale}
)corner(cancel,6)corner(confirm,6)local connections={}local popup={Host=host,
Dimmer=dimmer,Connections=connections,Cancel=cancelCallback}self._popup=popup
self.ModalLayer.Visible=true dimmer.BackgroundTransparency=1 self:_Animate(
dimmer,Theme.Motion.Enter,{BackgroundTransparency=0.4})host.Position=UDim2.new(
0.5,0,0.5,8)host.GroupTransparency=1 self:_Animate(host,Theme.Motion.Enter,{
Position=UDim2.fromScale(0.5,0.5),GroupTransparency=0})table.insert(connections,
cancel.Activated:Connect(function()if self._popup==popup then self:_ClosePopup(
true)end end))table.insert(connections,dimmer.Activated:Connect(function()if
self._popup==popup then self:_ClosePopup(true)end end))table.insert(connections,
confirm.Activated:Connect(function()if self._popup==popup then self:_ClosePopup(
false,false,confirmCallback)end end))return{Close=function()if self._popup==
popup then self:_ClosePopup(false)end end}end function Library:Destroy()if self.
_destroyed or self._destroying then return end self._destroying=true self:
_ReleaseMouse()for _,properties in self._localeBindings or{}do for _,binding in
properties do if binding.Connection then binding.Connection:Disconnect()end if
binding.Destroying then binding.Destroying:Disconnect()end end end self.
_localeBindings=nil windows[self.Gui]=nil local configuration=self.Configuration
if configuration then if configuration.Timer then pcall(task.cancel,
configuration.Timer)configuration.Timer=nil end if configuration.Ready and
configuration.AutoSave and configuration.Dirty and not configuration.Suspended
then local ok,issue=self:SaveConfiguration()if not ok then configuration.Error=
issue end end end self:_CloseToggleOptions(true)self:_CloseAccountSettings(true)
self:_CloseDropdown(true)self:_CancelSlider()self:_ClosePopup(false,true)self:
_FinishClosingViews()local notices={}for notice in self._toasts do table.insert(
notices,notice)end for _,notice in notices do notice:Destroy()end for _,
connection in self._motionConnections or{}do connection:Disconnect()end for
instance,tween in self._visualTweens do tween:Cancel()tween:Destroy()self.
_visualTweens[instance]=nil end table.clear(self._motionConnections or{})table.
clear(self._motionGoals or{})self._destroyed=true self._drag=nil self.
_launcherDrag=nil for _,component in self._components do component:Destroy()end
table.clear(self._components)table.clear(self._groups)for _,connection in self.
_connections do connection:Disconnect()end table.clear(self._connections)table.
clear(self._columns)table.clear(self._tabs)self.Gui:Destroy()end return Library
-- MOON_CORE_END
end
local createLayoutPreview = (function()
	-- ESP_PREVIEW_BEGIN
-- Native GUI preview; placement uses the ESP library's public layout function.
return function(ESP, window, runtime, services, getOptions, saveLayout, parent)
	local input, runService = services.Input, services.RunService
	local palette = window:GetThemeColors()
	local bindings = {}
	local function themed(object, property, token)
		object[property] = palette[token]
		table.insert(bindings, {object, property, token})
		return object
	end
	local root = Instance.new("Frame")
	root.Name = "ESPPreviewRow"
	root.Size = UDim2.new(1, 0, 0, 378)
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Parent = parent
	local panel = Instance.new("Frame")
	panel.Name = "ESPPreview"
	panel.Size = UDim2.fromOffset(340, 378)
	panel.BackgroundTransparency = 1
	panel.BorderSizePixel = 0
	panel.Parent = root
	local function create(kind, properties, parent)
		local object = Instance.new(kind)
		for key, value in pairs(properties) do object[key] = value end
		object.Parent = parent
		return object
	end
	local scale = create("UIScale", { Scale = 1 }, panel)
	local effectiveScale = 1
	local canvas = create("Frame", { BackgroundColor3 = Color3.fromRGB(16, 21, 44), BorderSizePixel = 0,
		Position = UDim2.fromOffset(14, 0), Size = UDim2.fromOffset(312, 330), ClipsDescendants = true, ZIndex = 21 }, panel)
	create("UICorner", { CornerRadius = UDim.new(0, 10) }, canvas)
	themed(canvas, "BackgroundColor3", "Group")
	themed(create("UIStroke", { Thickness = 1 }, canvas), "Color", "GroupBorder")
	local reset = create("TextButton", { Name = "ResetLayout", Text = "Reset Layout", Font = Enum.Font.GothamMedium, TextSize = 20,
		TextColor3 = Color3.fromRGB(145, 170, 215), BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 338),
		Size = UDim2.fromOffset(312, 36), ZIndex = 21 }, panel)
	themed(reset, "TextColor3", "Accent")
	local box = { Left = 107, Top = 68, Right = 205, Bottom = 248 }
	local avatar = create("Frame", { Name = "Avatar", BackgroundTransparency = 1, Position = UDim2.fromOffset(108, 69),
		Size = UDim2.fromOffset(96, 177), ZIndex = 22 }, canvas)
	local function part(x, y, w, h, color)
		return create("Frame", { Position = UDim2.fromOffset(x * 1.45, y * 1.45), Size = UDim2.fromOffset(w * 1.45, h * 1.45),
			BackgroundColor3 = color, BorderSizePixel = 0, ZIndex = 22 }, avatar)
	end
	local head = part(24, 0, 20, 23, Color3.fromRGB(155, 135, 60))
	create("UICorner", { CornerRadius = UDim.new(0, 5) }, head)
	create("TextLabel", { Text = "•‿•", Font = Enum.Font.Gotham, TextSize = 22, TextColor3 = Color3.fromRGB(65, 59, 25),
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 23 }, head)
	part(17, 26, 34, 48, Color3.fromRGB(38, 85, 140))
	part(1, 27, 14, 46, Color3.fromRGB(140, 125, 57))
	part(53, 27, 14, 46, Color3.fromRGB(140, 125, 57))
	part(18, 76, 15, 46, Color3.fromRGB(80, 98, 65))
	part(35, 76, 15, 46, Color3.fromRGB(80, 98, 65))
	local visuals = create("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ZIndex = 23 }, canvas)
	local nameList = { "Name", "Weapon", "Distance", "Health" }
	local values = { Name = "Player", Weapon = "Tool", Distance = "24 studs", Health = "72" }
	local labels, rectangles, sizes = {}, {}, {}
	for _, name in ipairs(nameList) do
		local button = create("TextButton", { Name = name, Text = values[name], Font = Enum.Font.Code,
			TextSize = 21, TextColor3 = Color3.new(1, 1, 1), BackgroundColor3 = Color3.fromRGB(25, 48, 73),
			BackgroundTransparency = 0.45, BorderSizePixel = 0, AutoButtonColor = false, ZIndex = 25 }, canvas)
		themed(create("UIStroke", { Transparency = 0.5, Thickness = 1 }, button), "Color", "Accent")
		labels[name] = button
	end
	local dragging, activeInput, dead
	local healthFill = create("Frame", { Name = "HealthFill", BorderSizePixel = 0,
		ZIndex = 26, Visible = false }, labels.Health)
	local function connect(signal, callback)
		table.insert(runtime.connections, signal:Connect(callback))
	end
	local function line(x, y, xx, yy, color, thickness, alpha)
		local delta = Vector2.new(xx - x, yy - y)
		create("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(delta.Magnitude, thickness or 1), Rotation = math.deg(math.atan2(delta.Y, delta.X)),
			BackgroundColor3 = color, BackgroundTransparency = alpha or 0, BorderSizePixel = 0, ZIndex = 23 }, visuals)
	end
	local function redraw()
		if dead or not runtime.alive then return end
		local options = getOptions()
		healthFill.Visible = false
		for _, child in ipairs(visuals:GetChildren()) do child:Destroy() end
		local color, style = options.BoxColor, options.BoxStyle
		if options.ItemsSet.Box then
			local frame = create("Frame", { BackgroundColor3 = options.FillColor,
				BackgroundTransparency = if options.BoxFilled then options.FillTransparency else 1,
				Position = UDim2.fromOffset(box.Left, box.Top), Size = UDim2.fromOffset(box.Right - box.Left, box.Bottom - box.Top),
				BorderSizePixel = 0, ZIndex = 24 }, visuals)
			if style == "Cormers" then
				for i = 0, 3 do
					local x, y = if i % 2 == 0 then box.Left else box.Right, if i < 2 then box.Top else box.Bottom
					line(x, y, x + (if i % 2 == 0 then 16 else -16), y, color, options.Thickness, options.BoxTransparency)
					line(x, y, x, y + (if i < 2 then 16 else -16), color, options.Thickness, options.BoxTransparency)
				end
			else
				local stroke = create("UIStroke", { Color = color, Thickness = options.Thickness,
					Transparency = options.BoxTransparency, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, frame)
				if style == "Rounded" then create("UICorner", { CornerRadius = UDim.new(0, 8) }, frame) end
				if style == "Glow" then
					for i = 1, 4 do
						local glow = create("Frame", { Position = UDim2.fromOffset(box.Left - i, box.Top - i),
							Size = UDim2.fromOffset(box.Right - box.Left + i * 2, box.Bottom - box.Top + i * 2), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 23 }, visuals)
						create("UIStroke", { Color = color, Thickness = 2, Transparency = 0.88 }, glow)
					end
				elseif style == "3D" then
					line(box.Left + 10, box.Top - 10, box.Right + 10, box.Top - 10, color)
					line(box.Right + 10, box.Top - 10, box.Right + 10, box.Bottom - 10, color)
					line(box.Left, box.Top, box.Left + 10, box.Top - 10, color)
					line(box.Right, box.Top, box.Right + 10, box.Top - 10, color)
					line(box.Right, box.Bottom, box.Right + 10, box.Bottom - 10, color)
				end
			end
		end
		for _, name in ipairs(nameList) do
			local label = labels[name]
			local visible = options.ItemsSet[name] == true
			label.Visible = visible
			if visible then
				label.Text = if name == "Name" and options.NameSource == "Model Name" then "PlayerModel" else values[name]
				label.TextSize = math.max(20, (if name == "Name" then options.NameSize else options.TextSize) * 1.5)
				label.TextColor3 = options[name .. "Color"] or Color3.new(1, 1, 1)
				label.TextTransparency = options[name .. "Transparency"] or 0
				if name == "Health" and options.HealthMode == "Bar" then
					label.Text = ""
					label.BackgroundColor3 = palette.Control
					label.BackgroundTransparency = 0
					local side = options.Layout.Health.Side
					local vertical = side == "Left" or side == "Right"
					healthFill.Visible = true
					healthFill.BackgroundColor3 = options.HealthColor
					healthFill.BackgroundTransparency = options.HealthTransparency
					healthFill.Position = if vertical then UDim2.fromScale(0, 0.28) else UDim2.fromOffset(0, 0)
					healthFill.Size = if vertical then UDim2.fromScale(1, 0.72) else UDim2.fromScale(0.72, 1)
					sizes[name] = if side == "Left" or side == "Right" then Vector2.new(6, box.Bottom - box.Top) else Vector2.new(box.Right - box.Left, 6)
				else
					label.BackgroundColor3 = palette.Control
					label.BackgroundTransparency = 0.45
					local width = services.Text:GetTextSize(label.Text, label.TextSize, Enum.Font.Code, Vector2.new(280, 40)).X
					sizes[name] = Vector2.new(width + 6, label.TextSize + 5)
				end
			else sizes[name] = nil end
		end
		ESP.LayoutLabels(box, sizes, options.Layout, rectangles)
		for name, rect in pairs(rectangles) do
			if rect.Visible and name ~= dragging then
				labels[name].Position = UDim2.fromOffset(rect.X, rect.Y)
				labels[name].Size = UDim2.fromOffset(rect.Width, rect.Height)
			end
		end
	end
	for name, button in pairs(labels) do
		connect(button.InputBegan, function(event)
			if event.UserInputType == Enum.UserInputType.MouseButton1 or event.UserInputType == Enum.UserInputType.Touch then
				dragging, activeInput = name, event
			end
		end)
	end
	connect(input.InputChanged, function(event)
		if event.UserInputType ~= Enum.UserInputType.MouseMovement and event ~= activeInput then return end
		if dragging then
			local label = labels[dragging]
			local position = (Vector2.new(event.Position.X, event.Position.Y) - canvas.AbsolutePosition) / effectiveScale
			label.Position = UDim2.fromOffset(position.X - label.Size.X.Offset / 2, position.Y - label.Size.Y.Offset / 2)
		end
	end)
	connect(input.InputEnded, function(event)
		if event ~= activeInput and event.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		if dragging then
			local label = labels[dragging]
			local x, y = label.Position.X.Offset + label.Size.X.Offset / 2, label.Position.Y.Offset + label.Size.Y.Offset / 2
			local dx = (x - (box.Left + box.Right) / 2) / ((box.Right - box.Left) / 2)
			local dy = (y - (box.Top + box.Bottom) / 2) / ((box.Bottom - box.Top) / 2)
			local side = if math.abs(dx) > math.abs(dy) then (if dx < 0 then "Left" else "Right")
				else (if dy < 0 then "Top" else "Bottom")
			local layout = getOptions().Layout
			local ordered = {}
			for _, name in ipairs(nameList) do
				if name ~= dragging and layout[name].Side == side then table.insert(ordered, name) end
			end
			table.sort(ordered, function(a, b) return layout[a].Order < layout[b].Order end)
			local distance = if side == "Left" then box.Left - x else (if side == "Right" then x - box.Right
				else (if side == "Top" then box.Top - y else y - box.Bottom))
			local insertion = #ordered + 1
			for i, name in ipairs(ordered) do
				local rect = rectangles[name]
				if rect and rect.Visible then
					local other = if side == "Left" then box.Left - rect.X - rect.Width / 2
						else (if side == "Right" then rect.X + rect.Width / 2 - box.Right
						else (if side == "Top" then box.Top - rect.Y - rect.Height / 2 else rect.Y + rect.Height / 2 - box.Bottom))
					if distance < other then insertion = i; break end
				end
			end
			table.insert(ordered, insertion, dragging)
			local replacement = {}
			for _, name in ipairs(nameList) do replacement[name] = table.clone(layout[name]) end
			for i, name in ipairs(ordered) do replacement[name] = { Side = side, Order = i } end
			saveLayout(replacement)
		end
		dragging, activeInput = nil, nil
		redraw()
	end)
	connect(reset.Activated, function() saveLayout(ESP.DefaultLayout()); redraw() end)
	local lastTheme = window.ThemeName
	local function followWindow()
		local bounds = window:GetWindowBounds()
		panel.Visible = bounds ~= nil and bounds.Visible
		if bounds then
			-- The group inherits Moon's scale; only shrink the design to fit its body.
			local width = root.AbsoluteSize.X / bounds.Scale
			local fit = if width > 0 then math.min(1, width / 340) else 1
			scale.Scale = fit
			effectiveScale = bounds.Scale * fit
			root.Size = UDim2.new(1, 0, 0, 378 * fit)
		end
		if not panel.Visible then dragging, activeInput = nil, nil end
		if window.ThemeName ~= lastTheme then
			lastTheme = window.ThemeName
			palette = window:GetThemeColors()
			for _, binding in ipairs(bindings) do binding[1][binding[2]] = palette[binding[3]] end
			redraw()
		end
	end
	connect(runService.RenderStepped, function()
		if not runtime.alive or dead then return end
		followWindow()
	end)
	local controller = {}
	function controller:Refresh() if not dead and panel.Visible then redraw() end end
	function controller:Destroy() if dead then return end; dead = true; root:Destroy() end
	followWindow()
	redraw()
	return controller
end
-- ESP_PREVIEW_END
end)()

local gameName = "ESP MOON UI"
local env = getgenv()
local runtimeKey = "MoonUI_" .. gameName .. "_Runtime"
local previous = env[runtimeKey]
if previous and type(previous.Unload) == "function" then
	previous:Unload()
end
local runtime = { alive = true, connections = {}, players = {}, reconcilePending = false }
local consolePrint = if type(rconsoleprint) == "function" then rconsoleprint else nil
local function log(message)
	if consolePrint then
		pcall(consolePrint, "[Moon ESP] " .. tostring(message) .. "\n")
	end
end
if consolePrint and type(rconsolecreate) == "function" then
	pcall(rconsolecreate)
end
if consolePrint and type(rconsolesettitle) == "function" then
	pcall(rconsolesettitle, "Moon Console")
end

function runtime:Unload()
	if not self.alive then
		return
	end
	self.alive = false
	for _, connection in ipairs(self.connections) do
		connection:Disconnect()
	end
	table.clear(self.connections)
	for _, record in pairs(self.players) do
		for _, connection in ipairs(record.connections) do
			connection:Disconnect()
		end
	end
	table.clear(self.players)
	if self.preview then
		self.preview:Destroy()
		self.preview = nil
	end
	if self.renderer then
		self.renderer:Destroy()
		self.renderer = nil
	end
	if self.window then
		local window = self.window
		self.window = nil
		self.nativeDestroy(window)
	end
	if env[runtimeKey] == self then
		env[runtimeKey] = nil
	end
end
env[runtimeKey] = runtime

local ok, issue = xpcall(function()
	local services = {
		Players = game:GetService("Players"),
		Workspace = game:GetService("Workspace"),
		RunService = game:GetService("RunService"),
		Input = game:GetService("UserInputService"),
		Http = game:GetService("HttpService"),
		Text = game:GetService("TextService"),
	}
	local renderer, rendererIssue = ESP.new({
		Targets = { "Enemy", "Team", "Neutral" },
		TracerFrom = if services.Input.MouseEnabled then "Mouse" else "Center",
	})
	if not renderer then
		error(rendererIssue, 0)
	end
	runtime.renderer = renderer
	local library = createMoonLibrary()
	if not runtime.alive then
		return
	end
	local window = library:CreateWindow({
		title = "Moon",
		subtitle = gameName,
		gameName = gameName,
		configuration = { autoSave = true, autoLoad = false, fileName = gameName, customFolder = "Moon" },
	})
	runtime.window, runtime.nativeDestroy = window, window.Destroy
	window.Destroy = function()
		runtime:Unload()
	end
	table.insert(
		runtime.connections,
		window.Gui.Destroying:Connect(function()
			runtime:Unload()
		end)
	)
	local cachedOptions = renderer:GetOptions()
	local function apply(patch)
		if not runtime.alive then
			return
		end
		local changed, message = renderer:SetOptions(patch)
		if not changed then
			log(message)
			return
		end
		cachedOptions = renderer:GetOptions()
		runtime.reconcilePending = true
		if runtime.preview then
			runtime.preview:Refresh()
		end
	end
	local tab = window:AddTab({ name = "Visuals" })
	local visuals = window:CreateGroup({ parent = tab.MainColumn, title = "ESP" })
	local filters = window:CreateGroup({ parent = tab.MainColumn, title = "ESP FILTERS" })
	local previewGroup = window:CreateGroup({ parent = tab.OtherColumn, title = "ESP Preview" })
	local layoutGroup = window:CreateGroup({ parent = tab.OtherColumn, title = "LAYOUT" })
	local itemControls = {}
	local function selections()
		local result = {}
		for _, name in ipairs({ "Box", "Name", "Distance", "Health", "Tracer", "Weapon", "Skeleton", "Chams", "Arrow" }) do
			local control = itemControls[name]
			if control and control.Value then
				table.insert(result, name)
			end
		end
		apply({ Items = result })
	end
	local function colorToggle(name, text, colorKey, buildOptions, extraColors)
		local primary = {
			flag = "ESP_" .. colorKey,
			default = cachedOptions[colorKey],
			transparency = cachedOptions[name .. "Transparency"] or 0,
			callback = function(color, transparency)
				apply({ [colorKey] = color, [name .. "Transparency"] = transparency })
			end,
		}
		local picker = primary
		if extraColors then
			primary.id, primary.text = "Main", "Main"
			picker = { colors = { primary } }
			for _, color in ipairs(extraColors) do table.insert(picker.colors, color) end
		end
		itemControls[name] = window:CreateToggle({
			parent = visuals, text = text, flag = "ESP_Item_" .. name,
			default = cachedOptions.ItemsSet[name] == true, callback = selections,
			colorpicker = picker, options = buildOptions,
		})
	end
	colorToggle("Box", "Box", "BoxColor", function(parent)
		window:CreateDropdown({
			parent = parent,
			text = "Box Style",
			flag = "ESP_BoxStyle",
			options = { "Cormers", "Full", "3D", "Rounded", "Glow" },
			default = "Full",
			callback = function(value)
				apply({ BoxStyle = value })
			end,
		})
		window:CreateToggle({
			parent = parent,
			text = "Box Filled",
			flag = "ESP_BoxFilled",
			default = false,
			callback = function(value)
				apply({ BoxFilled = value })
			end,

		})
	end, {
		{ id = "Filled", text = "Filled", flag = "ESP_FillColor",
			default = cachedOptions.FillColor, transparency = cachedOptions.FillTransparency,
			callback = function(color, transparency)
				apply({ FillColor = color, FillTransparency = transparency })
			end },
	})
	colorToggle("Name", "Name", "NameColor", function(parent)
		window:CreateDropdown({
			parent = parent,
			text = "Name Source",
			flag = "ESP_NameSource",
			options = { "Display Name", "Model Name" },
			default = "Display Name",
			callback = function(value)
				apply({ NameSource = value })
			end,
		})
	end)
	colorToggle("Distance", "Distance", "DistanceColor")
	colorToggle("Health", "Health", "HealthColor", function(parent)
		window:CreateDropdown({
			parent = parent,
			text = "Health Mode",
			flag = "ESP_HealthMode",
			options = { "Bar", "Text" },
			default = "Bar",
			callback = function(value)
				apply({ HealthMode = value })
			end,
		})
	end)
	colorToggle("Tracer", "Snap Line", "TracerColor", function(parent)
		window:CreateDropdown({
			parent = parent,
			text = "Snapline Start",
			flag = "ESP_TracerFrom",
			options = {
				"Mouse",
				"Center",
				"Top",
				"Bottom",
				"TopLeft",
				"Left",
				"BottomLeft",
				"TopRight",
				"Right",
				"BottomRight",
			},
			default = cachedOptions.TracerFrom,
			callback = function(value)
				apply({ TracerFrom = value })
			end,
		})
	end)
	for _, name in ipairs({ "Weapon" }) do
		itemControls[name] = window:CreateToggle({
			parent = visuals,
			text = name,
			flag = "ESP_Item_" .. name,
			default = cachedOptions.ItemsSet[name] == true,
			callback = selections,
		})
	end
	colorToggle("Skeleton", "Skeleton", "SkeletonColor")
	colorToggle("Chams", "Chams", "ChamsColor", function(parent)
		window:CreateToggle({
			parent = parent,
			text = "Chams Glow",
			flag = "ESP_ChamsGlow",
			default = false,
			callback = function(value)
				apply({ ChamsGlow = value })
			end,
		})
		window:CreateSlider({
			parent = parent,
			text = "Glow Size",
			flag = "ESP_ChamsGlowSize",
			min = 1,
			max = 5,
			step = 0.05,
			default = 1,
			callback = function(value)
				apply({ ChamsGlowSize = value })
			end,
		})
	end, {
		{ id = "Outline", text = "Outline", flag = "ESP_ChamsOutlineColor",
			default = cachedOptions.ChamsOutlineColor, transparency = cachedOptions.ChamsOutlineTransparency,
			callback = function(color, alpha)
				apply({ ChamsOutlineColor = color, ChamsOutlineTransparency = alpha })
			end },
	})
	colorToggle("Arrow", "Arrow", "ArrowColor", function(parent)
		for _, definition in ipairs({
			{ "Arrow Size", "ArrowSize", 5, 20, 10 },
			{ "Arrow Radius", "ArrowRadius", 1, 100, 55 },
		}) do
			local key = definition[2]
			window:CreateSlider({
				parent = parent,
				text = definition[1],
				flag = "ESP_" .. key,
				min = definition[3],
				max = definition[4],
				step = 1,
				default = definition[5],
				callback = function(value)
					apply({ [key] = value })
				end,
			})
		end
	end)
	window:CreateDropdown({
		parent = filters,
		text = "ESP Targets",
		flag = "ESP_Targets",
		multiple = true,
		options = { "Enemy", "Team", "Neutral" },
		default = { "Enemy", "Team", "Neutral" },
		callback = function(value)
			apply({ Targets = value })
		end,
	})
	window:CreateDropdown({
		parent = filters,
		text = "Tracer Targets",
		flag = "ESP_TracerTargets",
		multiple = true,
		options = { "Enemy", "Team", "Neutral" },
		default = { "Enemy", "Team", "Neutral" },
		callback = function(value)
			apply({ TracerTargets = value })
		end,
	})
	apply({ TracerTargets = { "Enemy", "Team", "Neutral" } })
	window:CreateToggle({
		parent = filters,
		text = "Limit Distance",
		flag = "ESP_LimitDistance",
		default = true,
		callback = function(value)
			apply({ LimitDistance = value })
		end,
		options = function(parent)
			window:CreateSlider({
				parent = parent,
				text = "Max Distance",
				flag = "ESP_MaxDistance",
				min = 1,
				max = 10000,
				step = 1,
				default = 2000,
				suffix = " studs",
				callback = function(value)
					apply({ MaxDistance = value })
				end,
			})
		end,
	})
	window:CreateToggle({
		parent = filters,
		text = "Team Check",
		flag = "ESP_TeamCheck",
		default = false,
		callback = function(value)
			apply({ TeamCheck = value })
		end,
	})
	window:CreateToggle({
		parent = filters,
		text = "Health Check",
		flag = "ESP_HealthCheck",
		default = false,
		callback = function(value)
			apply({ HealthCheck = value })
		end,
		options = function(parent)
			window:CreateSlider({
				parent = parent,
				text = "Min Health %",
				flag = "ESP_MinHealth",
				min = 1,
				max = 100,
				step = 1,
				default = 1,
				suffix = "%",
				callback = function(value)
					apply({ MinHealth = value })
				end,
			})
		end,
	})
	local layoutControl
	local function loadLayout(value)
		local parsed, layout = pcall(services.Http.JSONDecode, services.Http, value)
		if parsed then
			apply({ Layout = layout })
		else
			log("Invalid saved label layout")
		end
	end
	layoutControl = window:CreateInput({
		parent = layoutGroup,
		text = "Saved Label Layout",
		flag = "ESP_LabelLayout_v1",
		placeholder = "Layout JSON",
		default = services.Http:JSONEncode(ESP.DefaultLayout()),
		maxLength = 2048,
		callback = loadLayout,
	})
	layoutControl.Row.Visible = false
	runtime.preview = createLayoutPreview(ESP, window, runtime, services, function()
		return cachedOptions
	end, function(layout)
		if not runtime.alive then
			return
		end
		apply({ Layout = layout })
		layoutControl:Set(services.Http:JSONEncode(layout), false)
	end, previewGroup)
	for _, definition in ipairs({
		{ "Name Size", "NameSize", 8, 24, 14 },
		{ "Text Size", "TextSize", 8, 24, 14 },
		{ "Line Thickness", "Thickness", 1, 5, 1 },
	}) do
		local key = definition[2]
		window:CreateSlider({
			parent = layoutGroup,
			text = definition[1],
			flag = "ESP_" .. key,
			min = definition[3],
			max = definition[4],
			step = 1,
			default = definition[5],
			callback = function(value)
				apply({ [key] = value })
			end,
		})
	end
	window:CreateDropdown({
		parent = layoutGroup,
		text = "Drawing Font",
		flag = "ESP_Font",
		options = { "UI", "System", "Plex", "Monospace" },
		default = "UI",
		callback = function(value)
			local fonts = { UI = 0, System = 1, Plex = 2, Monospace = 3 }
			apply({ Font = fonts[value] })
		end,
	})
	local timeStat =
		window:CreateStat({ parent = layoutGroup, text = "ESP Mean", default = 0, suffix = " ms", display = "value" })
	local p95Stat =
		window:CreateStat({ parent = layoutGroup, text = "ESP P95", default = 0, suffix = " ms", display = "value" })
	local objectStat =
		window:CreateStat({ parent = layoutGroup, text = "Drawing Objects", default = 0, display = "value" })
	local errorsText = window:CreateText({ parent = layoutGroup, text = "No Renderer Errors" })
	local localPlayer = services.Players.LocalPlayer
	local function category(player)
		local teammate = ESP.TeamCheck(player)
		return if teammate == nil then "Neutral" else (if teammate then "Team" else "Enemy")
	end
	local function reconcile(player, record)
		if not runtime.alive or player == localPlayer then
			return
		end
		local position, customModel = ESP.GetPosition(player)
		local model, group = customModel or player.Character, category(player)
		if
			not cachedOptions.TargetsSet[group]
			or not position
			or not model
			or not model:IsDescendantOf(services.Workspace)
		then
			if record.entry then
				record.entry:Destroy()
				record.entry = nil
			end
			return
		end
		if record.entry and record.entry.Deleted then
			record.entry = nil
		end
		if record.entry then
			local updated, message = record.entry:Update({ Model = model, Category = group, Name = player.DisplayName })
			if not updated then
				log(message)
			end
		else
			local entry, message =
				renderer:Add({ Player = player, Model = model, Category = group, Name = player.DisplayName })
			record.entry = entry
			if not entry then
				log(message)
			end
		end
	end
	local function removePlayer(player)
		local record = runtime.players[player]
		if not record then
			return
		end
		if record.entry then
			record.entry:Destroy()
		end
		for _, connection in ipairs(record.connections) do
			connection:Disconnect()
		end
		runtime.players[player] = nil
	end
	local function addPlayer(player)
		if player == localPlayer or runtime.players[player] or not runtime.alive then
			return
		end
		local record = { connections = {} }
		runtime.players[player] = record
		for _, signal in ipairs({
			player.CharacterAdded,
			player.CharacterRemoving,
			player:GetPropertyChangedSignal("Team"),
			player:GetPropertyChangedSignal("Neutral"),
		}) do
			table.insert(
				record.connections,
				signal:Connect(function()
					runtime.reconcilePending = true
				end)
			)
		end
		reconcile(player, record)
	end
	table.insert(runtime.connections, services.Players.PlayerAdded:Connect(addPlayer))
	table.insert(runtime.connections, services.Players.PlayerRemoving:Connect(removePlayer))
	for _, property in ipairs({ "Team", "Neutral" }) do
		table.insert(
			runtime.connections,
			localPlayer:GetPropertyChangedSignal(property):Connect(function()
				runtime.reconcilePending = true
			end)
		)
	end
	for _, player in ipairs(services.Players:GetPlayers()) do
		addPlayer(player)
	end
	local nextStats, nextReconcile = 0, 0
	table.insert(
		runtime.connections,
		services.RunService.RenderStepped:Connect(function()
			if not runtime.alive then
				return
			end
			local now = os.clock()
			if runtime.reconcilePending or now >= nextReconcile then
				runtime.reconcilePending = false
				nextReconcile = now + 0.5
				for player, record in pairs(runtime.players) do
					reconcile(player, record)
				end
			end
			if now >= nextStats then
				nextStats = now + 0.5
				local stats = renderer:GetStats()
				timeStat:Set(math.round(stats.MeanMs * 1000) / 1000)
				p95Stat:Set(math.round(stats.P95Ms * 1000) / 1000)
				objectStat:Set(stats.DrawingObjects)
				errorsText.Text = if stats.Errors == 0
					then "No Renderer Errors"
					else "Errors: " .. stats.Errors .. " — " .. stats.LastError
			end
		end)
	)
end, function(message)
	return debug.traceback(tostring(message), 2)
end)

if not ok then
	runtime:Unload()
	log(issue)
end
