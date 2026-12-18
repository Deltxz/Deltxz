--[[ Vênus - Rivals Hub (Lua) | interface mobile
     Toque na bolinha "Vênus" para abrir/fechar. Arraste a bolinha ou a barra de título para mover.
     Aimbot: ligado = trava na cabeça do inimigo mais próximo do centro da tela. ]]

local __ok, __err = xpcall(function()

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

if getgenv then
	if getgenv().KSNexusUnload then pcall(getgenv().KSNexusUnload) end
end

-- Configurações ---------------------------------------------------------
local Settings = {
	Aimbot = false,
	TeamCheck = true,
	WallCheck = true,
	ShowFOV = true,
	FOV = 150,      -- raio em pixels, a partir do centro da tela
	Smooth = 1,     -- 0.05 (suave) .. 1 (trava instantânea)
	Noclip = false,
	ESP = false,
}

-- Cores -----------------------------------------------------------------
local C = {
	Bg = Color3.fromRGB(16, 16, 20),
	Panel = Color3.fromRGB(24, 24, 30),
	Item = Color3.fromRGB(32, 32, 40),
	ItemHi = Color3.fromRGB(44, 44, 56),
	Accent = Color3.fromRGB(139, 92, 246),
	Off = Color3.fromRGB(62, 62, 74),
	Text = Color3.fromRGB(236, 236, 242),
	Dim = Color3.fromRGB(140, 140, 156),
	White = Color3.new(1, 1, 1),
}

local connections = {}
local function connect(signal, fn)
	local c = signal:Connect(fn)
	table.insert(connections, c)
	return c
end

local function tween(o, props, t, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t or 0.2, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function isPress(i)
	return i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseButton1
end

local function isMove(i)
	return i.UserInputType == Enum.UserInputType.Touch or i.UserInputType == Enum.UserInputType.MouseMovement
end

-- Parent da GUI ---------------------------------------------------------
local function getGuiParent()
	if gethui then
		local ok, h = pcall(gethui)
		if ok and h then return h end
	end
	local ok, core = pcall(function() return game:GetService("CoreGui") end)
	if ok and core then return core end
	return LocalPlayer:WaitForChild("PlayerGui")
end

local gui = Instance.new("ScreenGui")
gui.Name = "VenusHub"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = getGuiParent()
if gui.Parent == nil then
	gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
end

do -- diagnóstico de início: mostra no jogo onde a GUI foi parar
	local exName = "desconhecido"
	if identifyexecutor then
		local ok, n = pcall(identifyexecutor)
		if ok and n then exName = tostring(n) end
	end
	local msg = ("Executor: %s | gethui: %s | GUI em: %s"):format(exName, tostring(gethui ~= nil), tostring(gui.Parent))
	print("[Vênus] " .. msg)
	pcall(function()
		game:GetService("StarterGui"):SetCore("SendNotification", { Title = "Vênus iniciado", Text = msg, Duration = 8 })
	end)
end

local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props) do o[k] = v end
	o.Parent = parent
	return o
end

local function corner(o, r)
	new("UICorner", { CornerRadius = UDim.new(0, r or 8) }, o)
end

local function stroke(o, color, thickness, transparency)
	return new("UIStroke", { Color = color, Thickness = thickness or 1, Transparency = transparency or 0 }, o)
end

local function viewport()
	local cam = Workspace.CurrentCamera
	return cam and cam.ViewportSize or Vector2.new(800, 400)
end

local function clampFrame(f, minX, maxX, minY, maxY)
	local p = f.AbsolutePosition
	local nx, ny = math.clamp(p.X, minX, maxX), math.clamp(p.Y, minY, maxY)
	if nx ~= p.X or ny ~= p.Y then
		local pos = f.Position
		tween(f, { Position = UDim2.new(pos.X.Scale, pos.X.Offset + nx - p.X, pos.Y.Scale, pos.Y.Offset + ny - p.Y) }, 0.2)
	end
end

local function makeDraggable(handle, target, onEnd)
	local dragging, moved, startPos, startMouse = false, false, nil, nil
	connect(handle.InputBegan, function(i)
		if isPress(i) then
			dragging, moved = true, false
			startPos, startMouse = target.Position, i.Position
		end
	end)
	connect(UserInputService.InputChanged, function(i)
		if dragging and isMove(i) then
			local d = i.Position - startMouse
			if d.Magnitude > 6 then moved = true end
			if moved then
				target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X, startPos.Y.Scale, startPos.Y.Offset + d.Y)
			end
		end
	end)
	connect(UserInputService.InputEnded, function(i)
		if dragging and isPress(i) then
			dragging = false
			if onEnd then onEnd(moved) end
		end
	end)
end

-- Círculo do FOV --------------------------------------------------------
local fovCircle = new("Frame", {
	Name = "FOV", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
	Size = UDim2.fromOffset(Settings.FOV * 2, Settings.FOV * 2), Visible = false,
}, gui)
corner(fovCircle, 9999)
stroke(fovCircle, C.Accent, 1.5, 0.2)

-- Aviso rápido (toast) --------------------------------------------------
local toast = new("TextLabel", {
	BackgroundColor3 = C.Panel, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -60),
	Size = UDim2.fromOffset(0, 38), AutomaticSize = Enum.AutomaticSize.X, ZIndex = 20,
	Font = Enum.Font.GothamMedium, TextSize = 15, TextColor3 = C.Text, Text = "",
}, gui)
corner(toast, 19)
stroke(toast, C.Accent, 1.5)
new("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) }, toast)

local toastToken = 0
local function notify(msg)
	toastToken = toastToken + 1
	local mine = toastToken
	toast.Text = msg
	tween(toast, { Position = UDim2.new(0.5, 0, 0, 14) }, 0.35, Enum.EasingStyle.Back)
	task.delay(1.6, function()
		if mine == toastToken then
			tween(toast, { Position = UDim2.new(0.5, 0, 0, -60) }, 0.25)
		end
	end)
end

-- Janela principal ------------------------------------------------------
local HEADER_H, TAB_H = 48, 44

local main = new("Frame", {
	Name = "Main", BackgroundColor3 = C.Bg, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(440, 300),
	Visible = false,
}, gui)
corner(main, 16)
stroke(main, C.Accent, 1.5, 0.35)
local mainScale = new("UIScale", { Scale = 0.9 }, main)

local function layoutMain()
	local vp = viewport()
	main.Size = UDim2.fromOffset(math.min(vp.X * 0.92, 460), math.min(vp.Y * 0.8, 340))
end
layoutMain()
do
	local cam = Workspace.CurrentCamera
	if cam then connect(cam:GetPropertyChangedSignal("ViewportSize"), layoutMain) end
end

local header = new("Frame", {
	BackgroundColor3 = C.Panel, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, HEADER_H),
}, main)
corner(header, 16)
new("Frame", { -- cobre os cantos de baixo do cabeçalho, que devem ser retos
	BackgroundColor3 = C.Panel, BorderSizePixel = 0,
	Position = UDim2.new(0, 0, 1, -16), Size = UDim2.new(1, 0, 0, 16),
}, header)

new("TextLabel", {
	BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 0), Size = UDim2.new(1, -70, 1, 0),
	Font = Enum.Font.GothamBold, RichText = true, TextSize = 20, TextColor3 = C.Accent,
	Text = 'Vênus <font size="13" color="rgb(140,140,156)">Rivals</font>',
	TextXAlignment = Enum.TextXAlignment.Left,
}, header)

local closeBtn = new("TextButton", {
	BackgroundColor3 = C.Item, AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0),
	Size = UDim2.fromOffset(36, 36), Font = Enum.Font.GothamBold, Text = "×", TextSize = 22,
	TextColor3 = C.Dim, AutoButtonColor = false,
}, header)
corner(closeBtn, 18)

-- Abas (barra superior com indicador deslizante)
local TAB_COUNT = 4
local tabBar = new("Frame", {
	BackgroundTransparency = 1, Position = UDim2.fromOffset(0, HEADER_H), Size = UDim2.new(1, 0, 0, TAB_H),
}, main)
local indicator = new("Frame", {
	BackgroundColor3 = C.Accent, BorderSizePixel = 0, Size = UDim2.new(1 / TAB_COUNT, -16, 0, 3),
	Position = UDim2.new(0, 8, 1, -3),
}, tabBar)
corner(indicator, 2)

local pageHolder = new("Frame", {
	BackgroundTransparency = 1, ClipsDescendants = true,
	Position = UDim2.fromOffset(0, HEADER_H + TAB_H), Size = UDim2.new(1, 0, 1, -(HEADER_H + TAB_H)),
}, main)

local pages, tabButtons, order = {}, {}, {}
local currentPage = nil

local function showPage(name)
	if currentPage == name then return end
	local oldName = currentPage
	local dir = (oldName == nil or order[name] > order[oldName]) and 1 or -1
	currentPage = name

	for n, b in pairs(tabButtons) do
		tween(b, { TextColor3 = (n == name) and C.Text or C.Dim }, 0.2)
	end
	tween(indicator, { Position = UDim2.new((order[name] - 1) / TAB_COUNT, 8, 1, -3) }, 0.3, Enum.EasingStyle.Quint)

	if oldName then
		local old = pages[oldName]
		tween(old, { Position = UDim2.fromOffset(-dir * 40, 0) }, 0.18)
		task.delay(0.2, function()
			if currentPage ~= oldName then old.Visible = false end
		end)
	end
	local p = pages[name]
	p.Position = UDim2.fromOffset(dir * 40, 0)
	p.Visible = true
	tween(p, { Position = UDim2.new() }, 0.3, Enum.EasingStyle.Quint)
end

local function addPage(name)
	order[name] = #tabButtons + 1
	local idx = order[name]
	local btn = new("TextButton", {
		BackgroundTransparency = 1, Size = UDim2.new(1 / TAB_COUNT, 0, 1, -3),
		Position = UDim2.new((idx - 1) / TAB_COUNT, 0, 0, 0), Font = Enum.Font.GothamMedium,
		Text = name, TextSize = 15, TextColor3 = C.Dim, AutoButtonColor = false,
	}, tabBar)
	tabButtons[name] = btn

	local group = new("Frame", {
		BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false,
	}, pageHolder)
	local scroll = new("ScrollingFrame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 3,
		ScrollBarImageColor3 = C.Accent,
	}, group)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
	new("UIPadding", {
		PaddingTop = UDim.new(0, 10), PaddingLeft = UDim.new(0, 12),
		PaddingRight = UDim.new(0, 12), PaddingBottom = UDim.new(0, 14),
	}, scroll)
	pages[name] = group
	connect(btn.MouseButton1Click, function() showPage(name) end)
	return scroll
end

local function addToggle(page, label, key, onChange)
	local row = new("TextButton", {
		BackgroundColor3 = C.Item, Size = UDim2.new(1, 0, 0, 48), Text = "", AutoButtonColor = false,
	}, page)
	corner(row, 12)
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 0), Size = UDim2.new(1, -84, 1, 0),
		Font = Enum.Font.GothamMedium, Text = label, TextColor3 = C.Text, TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true,
	}, row)
	local pill = new("Frame", {
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 0), Size = UDim2.fromOffset(48, 26),
	}, row)
	corner(pill, 13)
	local knob = new("Frame", { BackgroundColor3 = C.White, Size = UDim2.fromOffset(20, 20) }, pill)
	corner(knob, 10)

	local function refresh(animate)
		local on = Settings[key]
		local pc = on and C.Accent or C.Off
		local kp = on and UDim2.fromOffset(25, 3) or UDim2.fromOffset(3, 3)
		if animate then
			tween(pill, { BackgroundColor3 = pc }, 0.22)
			tween(knob, { Position = kp }, 0.3, Enum.EasingStyle.Back)
		else
			pill.BackgroundColor3, knob.Position = pc, kp
		end
	end
	refresh(false)

	connect(row.MouseButton1Down, function() tween(row, { BackgroundColor3 = C.ItemHi }, 0.08) end)
	connect(row.MouseLeave, function() tween(row, { BackgroundColor3 = C.Item }, 0.15) end)
	connect(row.MouseButton1Click, function()
		tween(row, { BackgroundColor3 = C.Item }, 0.2)
		Settings[key] = not Settings[key]
		refresh(true)
		notify(label .. ": " .. (Settings[key] and "ON" or "OFF"))
		if onChange then onChange(Settings[key]) end
	end)
end

local function addSlider(page, label, key, min, max, step, fmt)
	local row = new("Frame", { BackgroundColor3 = C.Item, Size = UDim2.new(1, 0, 0, 64) }, page)
	corner(row, 12)
	new("TextLabel", {
		BackgroundTransparency = 1, Position = UDim2.fromOffset(14, 6), Size = UDim2.new(0.6, 0, 0, 22),
		Font = Enum.Font.GothamMedium, Text = label, TextColor3 = C.Text, TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, row)
	local valueLabel = new("TextLabel", {
		BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 6),
		Size = UDim2.new(0.3, 0, 0, 22), Font = Enum.Font.GothamBold, TextColor3 = C.Accent, TextSize = 15,
		TextXAlignment = Enum.TextXAlignment.Right,
	}, row)
	-- área de toque larga, com a barra fina no meio
	local hit = new("TextButton", {
		BackgroundTransparency = 1, Text = "", AutoButtonColor = false,
		Position = UDim2.fromOffset(14, 32), Size = UDim2.new(1, -28, 0, 28),
	}, row)
	local bar = new("Frame", {
		BackgroundColor3 = C.Off, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.new(1, 0, 0, 8),
	}, hit)
	corner(bar, 4)
	local fill = new("Frame", { BackgroundColor3 = C.Accent, Size = UDim2.fromScale(0, 1) }, bar)
	corner(fill, 4)
	local thumb = new("Frame", {
		BackgroundColor3 = C.White, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5),
		Size = UDim2.fromOffset(20, 20),
	}, bar)
	corner(thumb, 10)

	local function set(v)
		v = math.clamp(math.floor(v / step + 0.5) * step, min, max)
		Settings[key] = v
		local a = (v - min) / (max - min)
		fill.Size = UDim2.fromScale(a, 1)
		thumb.Position = UDim2.fromScale(a, 0.5)
		valueLabel.Text = fmt and fmt(v) or tostring(v)
	end
	set(Settings[key])

	local dragging = false
	local function fromInput(i)
		local a = math.clamp((i.Position.X - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
		set(min + (max - min) * a)
	end
	connect(hit.InputBegan, function(i)
		if isPress(i) then
			dragging = true
			page.ScrollingEnabled = false
			tween(thumb, { Size = UDim2.fromOffset(26, 26) }, 0.12)
			fromInput(i)
		end
	end)
	connect(UserInputService.InputChanged, function(i)
		if dragging and isMove(i) then fromInput(i) end
	end)
	connect(UserInputService.InputEnded, function(i)
		if dragging and isPress(i) then
			dragging = false
			page.ScrollingEnabled = true
			tween(thumb, { Size = UDim2.fromOffset(20, 20) }, 0.15)
		end
	end)
end

local function addButton(page, label, fn)
	local b = new("TextButton", {
		BackgroundColor3 = C.Accent, Size = UDim2.new(1, 0, 0, 48), Font = Enum.Font.GothamBold,
		Text = label, TextColor3 = C.White, TextSize = 15, AutoButtonColor = false,
	}, page)
	corner(b, 12)
	local s = new("UIScale", { Scale = 1 }, b)
	connect(b.MouseButton1Down, function() tween(s, { Scale = 0.96 }, 0.08) end)
	connect(b.MouseLeave, function() tween(s, { Scale = 1 }, 0.12) end)
	connect(b.MouseButton1Click, function()
		tween(s, { Scale = 1 }, 0.15, Enum.EasingStyle.Back)
		fn()
	end)
end

local function addNote(page, text)
	new("TextLabel", {
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), Font = Enum.Font.Gotham,
		Text = text, TextColor3 = C.Dim, TextSize = 13, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
	}, page)
end

-- Lógica: Aimbot --------------------------------------------------------
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function isEnemy(plr)
	if not Settings.TeamCheck then return true end
	if LocalPlayer.Team ~= nil and plr.Team == LocalPlayer.Team then return false end
	return true
end

local function visible(camera, head, char)
	local filter = { camera }
	if LocalPlayer.Character then table.insert(filter, LocalPlayer.Character) end
	rayParams.FilterDescendantsInstances = filter
	local origin = camera.CFrame.Position
	local hit = Workspace:Raycast(origin, head.Position - origin, rayParams)
	return hit == nil or hit.Instance:IsDescendantOf(char)
end

local function getTarget(camera)
	local center = camera.ViewportSize / 2
	local best, bestDist = nil, Settings.FOV
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer and isEnemy(plr) then
			local char = plr.Character
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local head = char and char:FindFirstChild("Head")
			if hum and head and hum.Health > 0 then
				local sp, onScreen = camera:WorldToViewportPoint(head.Position)
				if onScreen and sp.Z > 0 then
					local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
					if d < bestDist and (not Settings.WallCheck or visible(camera, head, char)) then
						best, bestDist = head, d
					end
				end
			end
		end
	end
	return best
end

connect(RunService.RenderStepped, function()
	local camera = Workspace.CurrentCamera
	if not camera then return end

	fovCircle.Visible = Settings.Aimbot and Settings.ShowFOV
	if fovCircle.Visible then
		local c = camera.ViewportSize / 2
		fovCircle.Position = UDim2.fromOffset(c.X, c.Y)
		fovCircle.Size = UDim2.fromOffset(Settings.FOV * 2, Settings.FOV * 2)
	end

	if Settings.Aimbot then
		local head = getTarget(camera)
		if head then
			local goal = CFrame.new(camera.CFrame.Position, head.Position)
			camera.CFrame = camera.CFrame:Lerp(goal, math.clamp(Settings.Smooth, 0.05, 1))
		end
	end
end)

-- Lógica: Noclip --------------------------------------------------------
local originalCollide = {}

local function restoreCollision()
	for part, was in pairs(originalCollide) do
		if part.Parent then part.CanCollide = was end
	end
	table.clear(originalCollide)
end

connect(RunService.Stepped, function()
	if not Settings.Noclip then return end
	local char = LocalPlayer.Character
	if not char then return end
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") and part.CanCollide then
			if originalCollide[part] == nil then originalCollide[part] = true end
			part.CanCollide = false
		end
	end
end)

-- Lógica: ESP (contorno nos inimigos) -----------------------------------
local ESP_NAME = "VenusESP"

local function clearESP()
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local h = char and char:FindFirstChild(ESP_NAME)
		if h then h:Destroy() end
	end
end

connect(RunService.Heartbeat, function()
	if not Settings.ESP then return end
	for _, plr in ipairs(Players:GetPlayers()) do
		if plr ~= LocalPlayer then
			local char = plr.Character
			if char then
				local h = char:FindFirstChild(ESP_NAME)
				local hum = char:FindFirstChildOfClass("Humanoid")
				local show = isEnemy(plr) and hum ~= nil and hum.Health > 0
				if show and not h then
					h = Instance.new("Highlight")
					h.Name = ESP_NAME
					h.Adornee = char
					h.FillTransparency = 1
					h.OutlineColor = Color3.fromRGB(255, 50, 50)
					h.OutlineTransparency = 0
					h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					h.Parent = char
				elseif not show and h then
					h:Destroy()
				end
			end
		end
	end
end)

-- Páginas ---------------------------------------------------------------
local pAim = addPage("Aimbot")
addToggle(pAim, "Aimbot na cabeça", "Aimbot")
addToggle(pAim, "Checar time", "TeamCheck")
addToggle(pAim, "Checar parede", "WallCheck")
addToggle(pAim, "Círculo FOV", "ShowFOV")
addSlider(pAim, "Tamanho do FOV", "FOV", 30, 500, 5, function(v) return v .. " px" end)
addSlider(pAim, "Suavização", "Smooth", 0.05, 1, 0.05, function(v)
	return v >= 1 and "Trava" or string.format("%.2f", v)
end)

local pVis = addPage("Visual")
addToggle(pVis, "ESP contorno", "ESP", function(on)
	if not on then clearESP() end
end)

local pMove = addPage("Movimento")
addToggle(pMove, "Noclip", "Noclip", function(on)
	if not on then restoreCollision() end
end)

local pMisc = addPage("Config")

local bubble -- definido abaixo
local function unload()
	Settings.Aimbot, Settings.Noclip, Settings.ESP = false, false, false
	restoreCollision()
	clearESP()
	for _, c in ipairs(connections) do c:Disconnect() end
	table.clear(connections)
