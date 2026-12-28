-- LocalScript: CAIO_HUB (No strict, no require, full English, 2.4s TP loading, extra flash & panel return)

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Main configuration
local ICON_ASSET_ID = 105546803308902
local SAVE_SOUND_ID = "rbxassetid://138567614125924"
local TP_SOUND_ID = "rbxassetid://98334721794130"
local SAVE_SOUND_VOLUME = 15
local TP_SOUND_VOLUME = 9

local STUD_PER_BLOCK = 4
local FORWARD_BLOCKS = 4.2
local FORWARD_OFFSET = CFrame.new(0, 0, -(FORWARD_BLOCKS * STUD_PER_BLOCK))

local DRAG_THRESHOLD_SQ = 36
local STARTUP_LOADING_DURATION = 35
local TP_LOADING_DURATION = 2.4
local GUI_NAME = "CAIO_HUB_GUI"

-- Icon and panel motion tuning
local ICON_BASE_SIZE = 46
local ICON_IDLE_SWAY_DEG = 14
local DEFAULT_ICON_OFFSET = Vector2.new(40, 287)
local DEFAULT_MENU_OFFSET = Vector2.new(74, 176)

local function getArcadeFont()
	local ok, font = pcall(function()
		return Enum.Font.Arcade
	end)
	if ok and typeof(font) == "EnumItem" then
		return font
	end
	return Enum.Font.Code
end

local ARCADE_FONT = getArcadeFont()

local existingGui = playerGui:FindFirstChild(GUI_NAME)
if existingGui then
	existingGui:Destroy()
end

local gui = Instance.new("ScreenGui")
gui.Name = GUI_NAME
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 999
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui

-- Safe AudioGroup
local audioGroup = nil
pcall(function()
	local existingGroup = SoundService:FindFirstChild("CAIO_HUB_Group")
	if existingGroup and existingGroup:IsA("SoundGroup") then
		audioGroup = existingGroup
	else
		local g = Instance.new("SoundGroup")
		g.Name = "CAIO_HUB_Group"
		g.Volume = 1
		g.Parent = SoundService
		audioGroup = g
	end
end)

local function makeSound(name, soundId, volume)
	local s = Instance.new("Sound")
	s.Name = name
	s.SoundId = soundId
	s.Volume = volume
	s.RollOffMaxDistance = 0
	if audioGroup then
		s.SoundGroup = audioGroup
	end
	s.Parent = gui
	return s
end

local saveSound = makeSound("SaveSound", SAVE_SOUND_ID, SAVE_SOUND_VOLUME)
local tpSound = makeSound("TpSound", TP_SOUND_ID, TP_SOUND_VOLUME)

local function playSynced(sound, volume)
	pcall(function()
		sound:Stop()
		sound.TimePosition = 0
		sound.Volume = volume
		sound:Play()
	end)
end

local function resolveIconUri()
	local fallback = ("rbxthumb://type=Asset&id=%d&w=150&h=150"):format(ICON_ASSET_ID)
	local okInfo, info = pcall(function()
		return MarketplaceService:GetProductInfoAsync(ICON_ASSET_ID)
	end)
	if not okInfo then
		okInfo, info = pcall(function()
			return MarketplaceService:GetProductInfo(ICON_ASSET_ID)
		end)
	end
	if okInfo and type(info) == "table" then
		local iconImageId = info.IconImageAssetId
		if type(iconImageId) == "number" and iconImageId > 0 then
			return ("rbxassetid://%d"):format(iconImageId)
		end
	end
	return fallback
end

local function bindDrag(target, scaleObj, onHoldChange, onMoveEnd, onTap)
	local state = {
		Tilt = 0,
		Active = false,
		BaseOffset = Vector2.new(target.Position.X.Offset, target.Position.Y.Offset),
	}
	local dragging = false
	local moved = false
	local dragStart = Vector2.zero
	local startPos = Vector2.zero
	local lastPos = Vector2.zero
	local activeInput = nil

	target.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			dragging = true
			moved = false
			state.Active = true
			activeInput = input
			dragStart = input.Position
			lastPos = input.Position
			startPos = state.BaseOffset
			if scaleObj then
				TweenService:Create(scaleObj, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1.12 }):Play()
			end
			if onHoldChange then
				onHoldChange(true)
			end
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if not dragging or input ~= activeInput then
			return
		end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseMovement or t == Enum.UserInputType.Touch then
			local delta = input.Position - dragStart
			local step = input.Position - lastPos
			lastPos = input.Position
			if not moved and (delta.X * delta.X + delta.Y * delta.Y) > DRAG_THRESHOLD_SQ then
				moved = true
			end
			local cam = workspace.CurrentCamera
			local viewport = cam and cam.ViewportSize or Vector2.new(1280, 720)
			local size = target.AbsoluteSize
			local nextX = math.clamp(startPos.X + delta.X, 0, math.max(0, viewport.X - size.X))
			local nextY = math.clamp(startPos.Y + delta.Y, 0, math.max(0, viewport.Y - size.Y))
			state.BaseOffset = Vector2.new(nextX, nextY)
			target.Position = UDim2.fromOffset(nextX, nextY)
			state.Tilt = math.clamp(step.X * 0.9, -24, 24)
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if dragging and input == activeInput then
			local shouldTap = not moved
			local finalOffset = state.BaseOffset
			dragging = false
			state.Active = false
			activeInput = nil
			if scaleObj then
				TweenService:Create(scaleObj, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			end
			if onHoldChange then
				onHoldChange(false)
			end
			if moved and onMoveEnd then
				onMoveEnd(finalOffset)
			end
			if shouldTap and onTap then
				onTap()
			end
		end
	end)

	return state
end

local resolvedIconUri = resolveIconUri()

-- ==========================================
-- SHARED RING LOADING BUILDER (STARTUP & TP)
-- ==========================================
local function createRingLoader(name, zIndexBase, backgroundTransparency, messageText)
	local root = Instance.new("Frame")
	root.Name = name
	root.Size = UDim2.fromScale(1, 1)
	root.Position = UDim2.fromScale(0, 0)
	root.BackgroundColor3 = Color3.fromRGB(10, 10, 13)
	root.BackgroundTransparency = backgroundTransparency
	root.BorderSizePixel = 0
	root.ClipsDescendants = true
	root.Visible = false
	root.ZIndex = zIndexBase
	root.Parent = gui

	local outerRing = Instance.new("Frame")
	outerRing.AnchorPoint = Vector2.new(0.5, 0.5)
	outerRing.Size = UDim2.fromOffset(162, 162)
	outerRing.Position = UDim2.new(0.5, 0, 0.36, 0)
	outerRing.BackgroundTransparency = 1
	outerRing.ZIndex = zIndexBase + 2
	outerRing.Parent = root
	Instance.new("UICorner", outerRing).CornerRadius = UDim.new(1, 0)
	local outerStroke = Instance.new("UIStroke", outerRing)
	outerStroke.Color = Color3.fromRGB(115, 135, 185)
	outerStroke.Thickness = 2.2

	local midRing = Instance.new("Frame")
	midRing.AnchorPoint = Vector2.new(0.5, 0.5)
	midRing.Size = UDim2.fromOffset(128, 128)
	midRing.Position = UDim2.new(0.5, 0, 0.36, 0)
	midRing.BackgroundTransparency = 1
	midRing.ZIndex = zIndexBase + 2
	midRing.Parent = root
	Instance.new("UICorner", midRing).CornerRadius = UDim.new(1, 0)
	local midStroke = Instance.new("UIStroke", midRing)
	midStroke.Color = Color3.fromRGB(155, 185, 225)
	midStroke.Thickness = 1.8

	local icon = Instance.new("ImageLabel")
	icon.Name = "LoadIcon"
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Size = UDim2.fromOffset(90, 90)
	icon.Position = UDim2.new(0.5, 0, 0.36, 0)
	icon.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
	icon.Image = resolvedIconUri
	icon.ScaleType = Enum.ScaleType.Fit
	icon.ZIndex = zIndexBase + 3
	icon.Parent = root
	Instance.new("UICorner", icon).CornerRadius = UDim.new(1, 0)
	local iconStroke = Instance.new("UIStroke", icon)
	iconStroke.Color = Color3.fromRGB(130, 130, 150)
	iconStroke.Thickness = 2

	local barBg = Instance.new("Frame")
	barBg.AnchorPoint = Vector2.new(0.5, 0.5)
	barBg.Size = UDim2.new(0.72, 0, 0, 18)
	barBg.Position = UDim2.new(0.5, 0, 0.62, 0)
	barBg.BackgroundColor3 = Color3.fromRGB(22, 22, 26)
	barBg.BorderSizePixel = 0
	barBg.ClipsDescendants = true
	barBg.ZIndex = zIndexBase + 3
	barBg.Parent = root
	Instance.new("UICorner", barBg).CornerRadius = UDim.new(1, 0)
	local barStroke = Instance.new("UIStroke", barBg)
	barStroke.Color = Color3.fromRGB(90, 90, 108)
	barStroke.Thickness = 1.2

	local barFill = Instance.new("Frame")
	barFill.Size = UDim2.new(0, 0, 1, 0)
	barFill.BackgroundColor3 = Color3.fromRGB(190, 190, 205)
	barFill.BorderSizePixel = 0
	barFill.ClipsDescendants = true
	barFill.ZIndex = zIndexBase + 4
	barFill.Parent = barBg
	Instance.new("UICorner", barFill).CornerRadius = UDim.new(1, 0)

	local pctLabel = Instance.new("TextLabel")
	pctLabel.Size = UDim2.new(1, 0, 0, 30)
	pctLabel.Position = UDim2.new(0, 0, 0.67, 0)
	pctLabel.BackgroundTransparency = 1
	pctLabel.Text = "0%"
	pctLabel.TextColor3 = Color3.fromRGB(235, 235, 242)
	pctLabel.Font = ARCADE_FONT
	pctLabel.TextSize = 22
	pctLabel.ZIndex = zIndexBase + 3
	pctLabel.Parent = root

	local timerLabel = Instance.new("TextLabel")
	timerLabel.Size = UDim2.new(1, 0, 0, 20)
	timerLabel.Position = UDim2.new(0, 0, 0.725, 0)
	timerLabel.BackgroundTransparency = 1
	timerLabel.Text = "0.0s"
	timerLabel.TextColor3 = Color3.fromRGB(165, 165, 178)
	timerLabel.Font = ARCADE_FONT
	timerLabel.TextSize = 14
	timerLabel.ZIndex = zIndexBase + 3
	timerLabel.Parent = root

	local messageLabel = nil
	if messageText then
		local lbl = Instance.new("TextLabel")
		lbl.Size = UDim2.new(1, 0, 0, 26)
		lbl.Position = UDim2.new(0, 0, 0.785, 0)
		lbl.BackgroundTransparency = 1
		lbl.Text = messageText
		lbl.TextColor3 = Color3.fromRGB(220, 224, 238)
		lbl.Font = ARCADE_FONT
		lbl.TextSize = 16
		lbl.ZIndex = zIndexBase + 3
		lbl.Parent = root
		messageLabel = lbl
	end

	return {
		Root = root,
		OuterRing = outerRing,
		OuterStroke = outerStroke,
		MidRing = midRing,
		MidStroke = midStroke,
		Icon = icon,
		BarFill = barFill,
		PctLabel = pctLabel,
		TimerLabel = timerLabel,
		MessageLabel = messageLabel,
	}
end

local function updateRingLoaderMotion(loader, dt, now)
	if not loader.Root.Visible then
		return
	end
	local ringPulse = math.sin(now * 5.2)
	loader.OuterRing.Rotation = (loader.OuterRing.Rotation + dt * 210) % 360
	loader.MidRing.Rotation = (loader.MidRing.Rotation - dt * 320) % 360
	loader.OuterRing.Size = UDim2.fromOffset(162 + ringPulse * 14, 162 + ringPulse * 14)
	loader.MidRing.Size = UDim2.fromOffset(128 - ringPulse * 10, 128 - ringPulse * 10)
	loader.OuterStroke.Transparency = 0.2 + (0.5 - ringPulse * 0.5) * 0.45
	loader.MidStroke.Transparency = 0.15 + (0.5 + ringPulse * 0.5) * 0.45

	loader.Icon.Rotation = (loader.Icon.Rotation + dt * 165) % 360
	loader.Icon.Position = UDim2.new(0.5, math.sin(now * 4.8) * 5, 0.36, math.cos(now * 4.0) * 3)
	loader.PctLabel.Rotation = math.sin(now * 6.0) * 2.5
	loader.TimerLabel.Rotation = math.cos(now * 5.0) * 1.8
	if loader.MessageLabel then
		loader.MessageLabel.Rotation = math.sin(now * 4.5) * 1.4
	end
end

-- ==========================================
-- STARTUP LOADING SCREEN (35s - SOLID BACKDROP, NO MESSAGES)
-- ==========================================
local startupLoader = createRingLoader("HubLoadingScreen", 100, 0, nil)
startupLoader.Root.Visible = true
startupLoader.TimerLabel.Text = "35.0s"

-- ==========================================
-- TP SAVED LOADING SCREEN (2.4s - SOLID BACKDROP, "Teleporting you")
-- ==========================================
local tpLoader = createRingLoader("TpSavedLoadingScreen", 150, 0, "Teleporting you")
tpLoader.TimerLabel.Text = "2.4s"

-- ==========================================
-- EXTRA FLASH + SHOCKWAVE OVERLAY (POST-TP)
-- ==========================================
local whiteFlash = Instance.new("Frame")
whiteFlash.Name = "TpWhiteFlash"
whiteFlash.Size = UDim2.fromScale(1, 1)
whiteFlash.Position = UDim2.fromScale(0, 0)
whiteFlash.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
whiteFlash.BackgroundTransparency = 1
whiteFlash.BorderSizePixel = 0
whiteFlash.Visible = false
whiteFlash.ZIndex = 200
whiteFlash.Parent = gui

local flashPulse = Instance.new("Frame")
flashPulse.Name = "TpFlashPulse"
flashPulse.AnchorPoint = Vector2.new(0.5, 0.5)
flashPulse.Size = UDim2.fromScale(0.2, 0.2)
flashPulse.Position = UDim2.fromScale(0.5, 0.5)
flashPulse.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
flashPulse.BackgroundTransparency = 1
flashPulse.BorderSizePixel = 0
flashPulse.Visible = false
flashPulse.ZIndex = 201
flashPulse.Parent = gui
Instance.new("UICorner", flashPulse).CornerRadius = UDim.new(1, 0)

local flashRing = Instance.new("Frame")
flashRing.Name = "TpFlashRing"
flashRing.AnchorPoint = Vector2.new(0.5, 0.5)
flashRing.Size = UDim2.fromScale(0.18, 0.18)
flashRing.Position = UDim2.fromScale(0.5, 0.5)
flashRing.BackgroundTransparency = 1
flashRing.Visible = false
flashRing.ZIndex = 202
flashRing.Parent = gui
Instance.new("UICorner", flashRing).CornerRadius = UDim.new(1, 0)
local flashRingStroke = Instance.new("UIStroke", flashRing)
flashRingStroke.Color = Color3.fromRGB(255, 255, 255)
flashRingStroke.Thickness = 6
flashRingStroke.Transparency = 0

-- ==========================================
-- FLOATING ICON + COMPACT HUB (SAVED POSITIONS)
-- ==========================================
local savedIconOffset = DEFAULT_ICON_OFFSET
local savedMenuOffset = DEFAULT_MENU_OFFSET

local iconBtn = Instance.new("ImageButton")
iconBtn.Name = "ToggleIcon"
iconBtn.AnchorPoint = Vector2.new(0.5, 0.5)
iconBtn.Size = UDim2.fromOffset(ICON_BASE_SIZE, ICON_BASE_SIZE)
iconBtn.Position = UDim2.fromOffset(savedIconOffset.X, savedIconOffset.Y)
iconBtn.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
iconBtn.Image = resolvedIconUri
iconBtn.ScaleType = Enum.ScaleType.Fit
iconBtn.ClipsDescendants = true
iconBtn.AutoButtonColor = false
iconBtn.Visible = false
iconBtn.ZIndex = 20
iconBtn.Parent = gui

Instance.new("UICorner", iconBtn).CornerRadius = UDim.new(1, 0)
local iconStroke = Instance.new("UIStroke", iconBtn)
iconStroke.Color = Color3.fromRGB(115, 115, 132)
iconStroke.Thickness = 1.5

local iconScale = Instance.new("UIScale")
iconScale.Scale = 1
iconScale.Parent = iconBtn

local iconPulseRing = Instance.new("Frame")
iconPulseRing.Name = "ClickPulseRing"
iconPulseRing.AnchorPoint = Vector2.new(0.5, 0.5)
iconPulseRing.Size = UDim2.fromOffset(ICON_BASE_SIZE, ICON_BASE_SIZE)
iconPulseRing.Position = iconBtn.Position
iconPulseRing.BackgroundTransparency = 1
iconPulseRing.ZIndex = 19
iconPulseRing.Visible = false
iconPulseRing.Parent = gui
Instance.new("UICorner", iconPulseRing).CornerRadius = UDim.new(1, 0)
local iconPulseStroke = Instance.new("UIStroke", iconPulseRing)
iconPulseStroke.Color = Color3.fromRGB(190, 175, 225)
iconPulseStroke.Thickness = 2
iconPulseStroke.Transparency = 0

local main = Instance.new("Frame")
main.Name = "MainFrame"
main.Size = UDim2.fromOffset(176, 168)
main.Position = UDim2.fromOffset(savedMenuOffset.X, savedMenuOffset.Y)
main.BackgroundColor3 = Color3.fromRGB(12, 12, 15)
main.BorderSizePixel = 0
main.Visible = false
main.ZIndex = 10
main.Parent = gui

Instance.new("UICorner", main).CornerRadius = UDim.new(0, 10)
local mainStroke = Instance.new("UIStroke", main)
mainStroke.Color = Color3.fromRGB(92, 92, 108)
mainStroke.Thickness = 1.4

local mainScale = Instance.new("UIScale")
mainScale.Scale = 1
mainScale.Parent = main

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -12, 0, 24)
title.Position = UDim2.fromOffset(6, 4)
title.BackgroundTransparency = 1
title.Text = "CAIO_HUB"
title.TextColor3 = Color3.fromRGB(235, 235, 242)
title.Font = ARCADE_FONT
title.TextSize = 15
title.ZIndex = 11
title.Parent = main

local divider = Instance.new("Frame")
divider.Size = UDim2.new(1, -12, 0, 1)
divider.Position = UDim2.fromOffset(6, 29)
divider.BackgroundColor3 = Color3.fromRGB(70, 70, 84)
divider.BorderSizePixel = 0
divider.ZIndex = 11
divider.Parent = main

local coords = Instance.new("TextLabel")
coords.Size = UDim2.new(1, -12, 0, 20)
coords.Position = UDim2.fromOffset(6, 35)
coords.BackgroundColor3 = Color3.fromRGB(22, 22, 26)
coords.Text = "POS: Not Saved"
coords.TextColor3 = Color3.fromRGB(210, 210, 220)
coords.Font = ARCADE_FONT
coords.TextSize = 10
coords.ZIndex = 11
coords.Parent = main
Instance.new("UICorner", coords).CornerRadius = UDim.new(0, 5)
local coordsStroke = Instance.new("UIStroke", coords)
coordsStroke.Color = Color3.fromRGB(68, 68, 82)
coordsStroke.Thickness = 1

local pressTween = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local baseBg = Color3.fromRGB(24, 24, 29)
local hoverBg = Color3.fromRGB(34, 34, 41)
local activeBg = Color3.fromRGB(48, 48, 58)
local baseFg = Color3.fromRGB(238, 238, 244)

local minimalButtons = {}

local function makeButton(name, label, y, phase)
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = UDim2.new(1, -12, 0, 32)
	btn.Position = UDim2.fromOffset(6, y)
	btn.BackgroundColor3 = baseBg
	btn.Text = label
	btn.TextColor3 = baseFg
	btn.Font = ARCADE_FONT
	btn.TextSize = 11
	btn.AutoButtonColor = false
	btn.ZIndex = 11
	btn.Parent = main

	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 7)
	local stroke = Instance.new("UIStroke", btn)
	stroke.Color = Color3.fromRGB(78, 78, 94)
	stroke.Thickness = 1

	table.insert(minimalButtons, { Button = btn, BaseY = y, Phase = phase })

	local activeTween = nil
	local function playBg(targetBg)
		if activeTween then
			activeTween:Cancel()
		end
		activeTween = TweenService:Create(btn, pressTween, { BackgroundColor3 = targetBg })
		activeTween:Play()
	end

	btn.MouseEnter:Connect(function()
		playBg(hoverBg)
	end)
	btn.MouseButton1Down:Connect(function()
		playBg(activeBg)
	end)
	local function resetStyle()
		playBg(baseBg)
	end
	btn.MouseButton1Up:Connect(resetStyle)
	btn.MouseLeave:Connect(resetStyle)
	return btn
end

local savedCFrame = nil
local lockUntil = 0
local statusToken = 0
local iconHopUntil = 0
local iconHolding = false
local pulseToken = 0
local tpLoadingToken = 0
local flashToken = 0

local function getRoot()
	local char = player.Character
	if not char then
		return nil
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then
		return nil
	end
	local root = char:FindFirstChild("HumanoidRootPart")
	return (root and root:IsA("BasePart")) and root or nil
end

local function teleportCharacter(targetCFrame)
	local char = player.Character
	if not char or not getRoot() then
		return false
	end
	return pcall(function()
		char:PivotTo(targetCFrame)
	end)
end

local function showStatus(text, duration)
	statusToken += 1
	local token = statusToken
	local previous = coords.Text
	coords.Text = text
	task.delay(duration, function()
		if gui.Parent and token == statusToken and coords.Text == text then
			coords.Text = previous
		end
	end)
end

local function triggerIconHop(duration)
	iconHopUntil = math.max(iconHopUntil, os.clock() + (duration or 0.34))
end

local function triggerIconClickPulse()
	pulseToken += 1
	local token = pulseToken
	iconPulseRing.Position = iconBtn.Position
	iconPulseRing.Size = UDim2.fromOffset(ICON_BASE_SIZE, ICON_BASE_SIZE)
	iconPulseStroke.Transparency = 0
	iconPulseRing.Visible = true

	local grow = TweenService:Create(iconPulseRing, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(ICON_BASE_SIZE + 28, ICON_BASE_SIZE + 28) })
	local fade = TweenService:Create(iconPulseStroke, TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Transparency = 1 })
	grow:Play()
	fade:Play()
	grow.Completed:Connect(function()
		if token == pulseToken then
			iconPulseRing.Visible = false
		end
	end)
end

local function clampOffset(offset, size)
	local cam = workspace.CurrentCamera
	local viewport = cam and cam.ViewportSize or Vector2.new(1280, 720)
	return Vector2.new(
		math.clamp(offset.X, 0, math.max(0, viewport.X - size.X)),
		math.clamp(offset.Y, 0, math.max(0, viewport.Y - size.Y))
	)
end

local mainDrag = nil
local iconDrag = nil

local function syncSavedIconPosition(applyToGui)
	local clamped = 
