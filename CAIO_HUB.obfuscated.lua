--!strict
-- String literals are byte-encoded for light obfuscation; this is not encryption.
local function _s(bytes: {number}): string
	return string.char(table.unpack(bytes))
end


local MarketplaceService = game:GetService(_s({77,97,114,107,101,116,112,108,97,99,101,83,101,114,118,105,99,101}))
local Players = game:GetService(_s({80,108,97,121,101,114,115}))
local RunService = game:GetService(_s({82,117,110,83,101,114,118,105,99,101}))
local SoundService = game:GetService(_s({83,111,117,110,100,83,101,114,118,105,99,101}))
local TweenService = game:GetService(_s({84,119,101,101,110,83,101,114,118,105,99,101}))
local UserInputService = game:GetService(_s({85,115,101,114,73,110,112,117,116,83,101,114,118,105,99,101}))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild(_s({80,108,97,121,101,114,71,117,105})) :: PlayerGui


local ICON_ASSET_ID = 105546803308902
local SAVE_SOUND_ID = _s({114,98,120,97,115,115,101,116,105,100,58,47,47,49,51,56,53,54,55,54,49,52,49,50,53,57,50,52})
local TP_SOUND_ID = _s({114,98,120,97,115,115,101,116,105,100,58,47,47,57,56,51,51,52,55,50,49,55,57,52,49,51,48})
local SAVE_SOUND_VOLUME = 15
local TP_SOUND_VOLUME = 9

local STUD_PER_BLOCK = 4
local FORWARD_BLOCKS = 4.2
local FORWARD_OFFSET = CFrame.new(0, 0, -(FORWARD_BLOCKS * STUD_PER_BLOCK))

local DRAG_THRESHOLD_SQ = 36
local STARTUP_LOADING_DURATION = 35
local TP_LOADING_DURATION = 2.4
local GUI_NAME = _s({67,65,73,79,95,72,85,66,95,71,85,73})


local ICON_BASE_SIZE = 46
local ICON_IDLE_SWAY_DEG = 14
local DEFAULT_ICON_OFFSET = Vector2.new(40, 287)
local DEFAULT_MENU_OFFSET = Vector2.new(74, 176)

local function getArcadeFont(): Enum.Font
	local ok, font = pcall(function()
		return (Enum.Font :: any).Arcade
	end)
	if ok and typeof(font) == _s({69,110,117,109,73,116,101,109}) then
		return font :: Enum.Font
	end
	return Enum.Font.Code
end

local ARCADE_FONT = getArcadeFont()

local existingGui = playerGui:FindFirstChild(GUI_NAME)
if existingGui then
	existingGui:Destroy()
end

local gui = Instance.new(_s({83,99,114,101,101,110,71,117,105}))
gui.Name = GUI_NAME
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 999
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = playerGui


local audioGroup: SoundGroup? = nil
pcall(function()
	local existingGroup = SoundService:FindFirstChild(_s({67,65,73,79,95,72,85,66,95,71,114,111,117,112}))
	if existingGroup and existingGroup:IsA(_s({83,111,117,110,100,71,114,111,117,112})) then
		audioGroup = existingGroup
	else
		local g = Instance.new(_s({83,111,117,110,100,71,114,111,117,112}))
		g.Name = _s({67,65,73,79,95,72,85,66,95,71,114,111,117,112})
		g.Volume = 1
		g.Parent = SoundService
		audioGroup = g
	end
end)

local function makeSound(name: string, soundId: string, volume: number): Sound
	local s = Instance.new(_s({83,111,117,110,100}))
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

local saveSound = makeSound(_s({83,97,118,101,83,111,117,110,100}), SAVE_SOUND_ID, SAVE_SOUND_VOLUME)
local tpSound = makeSound(_s({84,112,83,111,117,110,100}), TP_SOUND_ID, TP_SOUND_VOLUME)

local function playSynced(sound: Sound, volume: number)
	pcall(function()
		sound:Stop()
		sound.TimePosition = 0
		sound.Volume = volume
		sound:Play()
	end)
end

local function resolveIconUri(): string
	local fallback = (_s({114,98,120,116,104,117,109,98,58,47,47,116,121,112,101,61,65,115,115,101,116,38,105,100,61,37,100,38,119,61,49,53,48,38,104,61,49,53,48})):format(ICON_ASSET_ID)
	local okInfo, info = pcall(function()
		return MarketplaceService:GetProductInfoAsync(ICON_ASSET_ID)
	end)
	if not okInfo then
		okInfo, info = pcall(function()
			return MarketplaceService:GetProductInfo(ICON_ASSET_ID)
		end)
	end
	if okInfo and type(info) == _s({116,97,98,108,101}) then
		local iconImageId = (info :: { IconImageAssetId: number? }).IconImageAssetId
		if type(iconImageId) == _s({110,117,109,98,101,114}) and iconImageId > 0 then
			return (_s({114,98,120,97,115,115,101,116,105,100,58,47,47,37,100})):format(iconImageId)
		end
	end
	return fallback
end

type DragMotionState = {
	Tilt: number,
	Active: boolean,
	BaseOffset: Vector2,
}

local function bindDrag(
	target: GuiObject,
	scaleObj: UIScale?,
	onHoldChange: ((boolean) -> ())?,
	onMoveEnd: ((Vector2) -> ())?,
	onTap: (() -> ())?
): DragMotionState
	local state: DragMotionState = {
		Tilt = 0,
		Active = false,
		BaseOffset = Vector2.new(target.Position.X.Offset, target.Position.Y.Offset),
	}
	local dragging = false
	local moved = false
	local dragStart = Vector2.zero
	local startPos = Vector2.zero
	local lastPos = Vector2.zero
	local activeInput: InputObject? = nil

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
			local viewport = if cam then cam.ViewportSize else Vector2.new(1280, 720)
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




type RingLoader = {
	Root: Frame,
	OuterRing: Frame,
	OuterStroke: UIStroke,
	MidRing: Frame,
	MidStroke: UIStroke,
	Icon: ImageLabel,
	BarFill: Frame,
	PctLabel: TextLabel,
	TimerLabel: TextLabel,
	MessageLabel: TextLabel?,
}

local function createRingLoader(name: string, zIndexBase: number, backgroundTransparency: number, messageText: string?): RingLoader
	local root = Instance.new(_s({70,114,97,109,101}))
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

	local outerRing = Instance.new(_s({70,114,97,109,101}))
	outerRing.AnchorPoint = Vector2.new(0.5, 0.5)
	outerRing.Size = UDim2.fromOffset(162, 162)
	outerRing.Position = UDim2.new(0.5, 0, 0.36, 0)
	outerRing.BackgroundTransparency = 1
	outerRing.ZIndex = zIndexBase + 2
	outerRing.Parent = root
	Instance.new(_s({85,73,67,111,114,110,101,114}), outerRing).CornerRadius = UDim.new(1, 0)
	local outerStroke = Instance.new(_s({85,73,83,116,114,111,107,101}), outerRing)
	outerStroke.Color = Color3.fromRGB(115, 135, 185)
	outerStroke.Thickness = 2.2

	local midRing = Instance.new(_s({70,114,97,109,101}))
	midRing.AnchorPoint = Vector2.new(0.5, 0.5)
	midRing.Size = UDim2.fromOffset(128, 128)
	midRing.Position = UDim2.new(0.5, 0, 0.36, 0)
	midRing.BackgroundTransparency = 1
	midRing.ZIndex = zIndexBase + 2
	midRing.Parent = root
	Instance.new(_s({85,73,67,111,114,110,101,114}), midRing).CornerRadius = UDim.new(1, 0)
	local midStroke = Instance.new(_s({85,73,83,116,114,111,107,101}), midRing)
	midStroke.Color = Color3.fromRGB(155, 185, 225)
	midStroke.Thickness = 1.8

	local icon = Instance.new(_s({73,109,97,103,101,76,97,98,101,108}))
	icon.Name = _s({76,111,97,100,73,99,111,110})
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Size = UDim2.fromOffset(90, 90)
	icon.Position = UDim2.new(0.5, 0, 0.36, 0)
	icon.BackgroundColor3 = Color3.fromRGB(18, 18, 22)
	icon.Image = resolvedIconUri
	icon.ScaleType = Enum.ScaleType.Fit
	icon.ZIndex = zIndexBase + 3
	icon.Parent = root
	Instance.new(_s({85,73,67,111,114,110,101,114}), icon).CornerRadius = UDim.new(1, 0)
	local iconStroke = Instance.new(_s({85,73,83,116,114,111,107,101}), icon)
	iconStroke.Color = Color3.fromRGB(130, 130, 150)
	iconStroke.Thickness = 2

	local barBg = Instance.new(_s({70,114,97,109,101}))
	barBg.AnchorPoint = Vector2.new(0.5, 0.5)
	barBg.Size = UDim2.new(0.72, 0, 0, 18)
	barBg.Position = UDim2.new(0.5, 0, 0.62, 0)
	barBg.BackgroundColor3 = Color3.fromRGB(22, 22, 26)
	barBg.BorderSizePixel = 0
	barBg.ClipsDescendants = true
	barBg.ZIndex = zIndexBase + 3
	barBg.Parent = root
	Instance.new(_s({85,73,67,111,114,110,101,114}), barBg).CornerRadius = UDim.new(1, 0)
	local barStroke = Instance.new(_s({85,73,83,116,114,111,107,101}), barBg)
	barStroke.Color = Color3.fromRGB(90, 90, 108)
	barStroke.Thickness = 1.2

	local barFill = Instance.new(_s({70,114,97,109,101}))
	barFill.Size = UDim2.new(0, 0, 1, 0)
	barFill.BackgroundColor3 = Color3.fromRGB(190, 190, 205)
	barFill.BorderSizePixel = 0
	barFill.ClipsDescendants = true
	barFill.ZIndex = zIndexBase + 4
	barFill.Parent = barBg
	Instance.new(_s({85,73,67,111,114,110,101,114}), barFill).CornerRadius = UDim.new(1, 0)

	local pctLabel = Instance.new(_s({84,101,120,116,76,97,98,101,108}))
	pctLabel.Size = UDim2.new(1, 0, 0, 30)
	pctLabel.Position = UDim2.new(0, 0, 0.67, 0)
	pctLabel.BackgroundTransparency = 1
	pctLabel.Text = _s({48,37})
	pctLabel.TextColor3 = Color3.fromRGB(235, 235, 242)
	pctLabel.Font = ARCADE_FONT
	pctLabel.TextSize = 22
	pctLabel.ZIndex = zIndexBase + 3
	pctLabel.Parent = root

	local timerLabel = Instance.new(_s({84,101,120,116,76,97,98,101,108}))
	timerLabel.Size = UDim2.new(1, 0, 0, 20)
	timerLabel.Position = UDim2.new(0, 0, 0.725, 0)
	timerLabel.BackgroundTransparency = 1
	timerLabel.Text = _s({48,46,48,115})
	timerLabel.TextColor3 = Color3.fromRGB(165, 165, 178)
	timerLabel.Font = ARCADE_FONT
	timerLabel.TextSize = 14
	timerLabel.ZIndex = zIndexBase + 3
	timerLabel.Parent = root

	local messageLabel: TextLabel? = nil
	if messageText then
		local lbl = Instance.new(_s({84,101,120,116,76,97,98,101,108}))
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

local function updateRingLoaderMotion(loader: RingLoader, dt: number, now: number)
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




local startupLoader = createRingLoader(_s({72,117,98,76,111,97,100,105,110,103,83,99,114,101,101,110}), 100, 0, nil)
startupLoader.Root.Visible = true
startupLoader.TimerLabel.Text = _s({51,53,46,48,115})




local tpLoader = createRingLoader(_s({84,112,83,97,118,101,100,76,111,97,100,105,110,103,83,99,114,101,101,110}), 150, 0, _s({84,101,108,101,112,111,114,116,105,110,103,32,121,111,117}))
tpLoader.TimerLabel.Text = _s({50,46,52,115})




local whiteFlash = Instance.new(_s({70,114,97,109,101}))
whiteFlash.Name = _s({84,112,87,104,105,116,101,70,108,97,115,104})
whiteFlash.Size = UDim2.fromScale(1, 1)
whiteFlash.Position = UDim2.fromScale(0, 0)
whiteFlash.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
whiteFlash.BackgroundTransparency = 1
whiteFlash.BorderSizePixel = 0
whiteFlash.Visible = false
whiteFlash.ZIndex = 200
whiteFlash.Parent = gui

local flashPulse = Instance.new(_s({70,114,97,109,101}))
flashPulse.Name = _s({84,112,70,108,97,115,104,80,117,108,115,101})
flashPulse.AnchorPoint = Vector2.new(0.5, 0.5)
flashPulse.Size = UDim2.fromScale(0.35, 0.35)
flashPulse.Position = UDim2.fromScale(0.5, 0.5)
flashPulse.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
flashPulse.BackgroundTransparency = 1
flashPulse.BorderSizePixel = 0
flashPulse.Visible = false
flashPulse.ZIndex = 201
flashPulse.Parent = gui
Instance.new(_s({85,73,67,111,114,110,101,114}), flashPulse).CornerRadius = UDim.new(1, 0)




local savedIconOffset = DEFAULT_ICON_OFFSET
local savedMenuOffset = DEFAULT_MENU_OFFSET

local iconBtn = Instance.new(_s({73,109,97,103,101,66,117,116,116,111,110}))
iconBtn.Name = _s({84,111,103,103,108,101,73,99,111,110})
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

Instance.new(_s({85,73,67,111,114,110,101,114}), iconBtn).CornerRadius = UDim.new(1, 0)
local iconStroke = Instance.new(_s({85,73,83,116,114,111,107,101}), iconBtn)
iconStroke.Color = Color3.fromRGB(115, 115, 132)
iconStroke.Thickness = 1.5

local iconScale = Instance.new(_s({85,73,83,99,97,108,101}))
iconScale.Scale = 1
iconScale.Parent = iconBtn

local iconPulseRing = Instance.new(_s({70,114,97,109,101}))
iconPulseRing.Name = _s({67,108,105,99,107,80,117,108,115,101,82,105,110,103})
iconPulseRing.AnchorPoint = Vector2.new(0.5, 0.5)
iconPulseRing.Size = UDim2.fromOffset(ICON_BASE_SIZE, ICON_BASE_SIZE)
iconPulseRing.Position = iconBtn.Position
iconPulseRing.BackgroundTransparency = 1
iconPulseRing.ZIndex = 19
iconPulseRing.Visible = false
iconPulseRing.Parent = gui
Instance.new(_s({85,73,67,111,114,110,101,114}), iconPulseRing).CornerRadius = UDim.new(1, 0)
local iconPulseStroke = Instance.new(_s({85,73,83,116,114,111,107,101}), iconPulseRing)
iconPulseStroke.Color = Color3.fromRGB(190, 175, 225)
iconPulseStroke.Thickness = 2
iconPulseStroke.Transparency = 0

local main = Instance.new(_s({70,114,97,109,101}))
main.Name = _s({77,97,105,110,70,114,97,109,101})
main.Size = UDim2.fromOffset(176, 168)
main.Position = UDim2.fromOffset(savedMenuOffset.X, savedMenuOffset.Y)
main.BackgroundColor3 = Color3.fromRGB(12, 12, 15)
main.BorderSizePixel = 0
main.Visible = false
main.ZIndex = 10
main.Parent = gui

Instance.new(_s({85,73,67,111,114,110,101,114}), main).CornerRadius = UDim.new(0, 10)
local mainStroke = Instance.new(_s({85,73,83,116,114,111,107,101}), main)
mainStroke.Color = Color3.fromRGB(92, 92, 108)
mainStroke.Thickness = 1.4

local mainScale = Instance.new(_s({85,73,83,99,97,108,101}))
mainScale.Scale = 1
mainScale.Parent = main

local mainDrag = bindDrag(main, nil, nil, function(finalOffset: Vector2)
	savedMenuOffset = finalOffset
end, nil)

local title = Instance.new(_s({84,101,120,116,76,97,98,101,108}))
title.Size = UDim2.new(1, -12, 0, 24)
title.Position = UDim2.fromOffset(6, 4)
title.BackgroundTransparency = 1
title.Text = _s({67,65,73,79,95,72,85,66})
title.TextColor3 = Color3.fromRGB(235, 235, 242)
title.Font = ARCADE_FONT
title.TextSize = 15
title.ZIndex = 11
title.Parent = main

local divider = Instance.new(_s({70,114,97,109,101}))
divider.Size = UDim2.new(1, -12, 0, 1)
divider.Position = UDim2.fromOffset(6, 29)
divider.BackgroundColor3 = Color3.fromRGB(70, 70, 84)
divider.BorderSizePixel = 0
divider.ZIndex = 11
divider.Parent = main

local coords = Instance.new(_s({84,101,120,116,76,97,98,101,108}))
coords.Size = UDim2.new(1, -12, 0, 20)
coords.Position = UDim2.fromOffset(6, 35)
coords.BackgroundColor3 = Color3.fromRGB(22, 22, 26)
coords.Text = _s({80,79,83,58,32,78,111,116,32,83,97,118,101,100})
coords.TextColor3 = Color3.fromRGB(210, 210, 220)
coords.Font = ARCADE_FONT
coords.TextSize = 10
coords.ZIndex = 11
coords.Parent = main
Instance.new(_s({85,73,67,111,114,110,101,114}), coords).CornerRadius = UDim.new(0, 5)
local coordsStroke = Instance.new(_s({85,73,83,116,114,111,107,101}), coords)
coordsStroke.Color = Color3.fromRGB(68, 68, 82)
coordsStroke.Thickness = 1

local pressTween = TweenInfo.new(0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local baseBg = Color3.fromRGB(24, 24, 29)
local hoverBg = Color3.fromRGB(34, 34, 41)
local activeBg = Color3.fromRGB(48, 48, 58)
local baseFg = Color3.fromRGB(238, 238, 244)

type MinimalButton = {
	Button: TextButton,
	BaseY: number,
	Phase: number,
}
local minimalButtons: { MinimalButton } = {}

local function makeButton(name: string, label: string, y: number, phase: number): (TextButton, MinimalButton)
	local btn = Instance.new(_s({84,101,120,116,66,117,116,116,111,110}))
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

	Instance.new(_s({85,73,67,111,114,110,101,114}), btn).CornerRadius = UDim.new(0, 7)
	local stroke = Instance.new(_s({85,73,83,116,114,111,107,101}), btn)
	stroke.Color = Color3.fromRGB(78, 78, 94)
	stroke.Thickness = 1

	local entry: MinimalButton = {
		Button = btn,
		BaseY = y,
		Phase = phase,
	}
	table.insert(minimalButtons, entry)

	local activeTween: Tween? = nil
	local function playBg(targetBg: Color3)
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
	return btn, entry
end

local savedCFrame: CFrame? = nil
local lockUntil = 0
local statusToken = 0
local iconHopUntil = 0
local iconHolding = false
local pulseToken = 0
local tpLoadingToken = 0
local flashToken = 0

local function getRoot(): BasePart?
	local char = player.Character
	if not char then
		return nil
	end
	local hum = char:FindFirstChildOfClass(_s({72,117,109,97,110,111,105,100}))
	if not hum or hum.Health <= 0 then
		return nil
	end
	local root = char:FindFirstChild(_s({72,117,109,97,110,111,105,100,82,111,111,116,80,97,114,116}))
	return if root and root:IsA(_s({66,97,115,101,80,97,114,116})) then root else nil
end

local function teleportCharacter(targetCFrame: CFrame): boolean
	local char = player.Character
	local root = getRoot()
	if not char or not root then
		return false
	end
	return pcall(function()
		char:PivotTo(targetCFrame)
	end)
end

local function showStatus(text: string, duration: number)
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

local function triggerIconHop(duration: number?)
	iconHopUntil = math.max(iconHopUntil, os.clock() + (duration or 0.34))
end

local function triggerIconClickPulse()
	pulseToken += 1
	local token = pulseToken
	iconPulseRing.Position = iconBtn.Position
	iconPulseRing.Size = UDim2.fromOffset(ICON_BASE_SIZE, ICON_BASE_SIZE)
	iconPulseStroke.Transparency = 0
	iconPulseRing.Visible = true

	local grow = TweenService:Create(
		iconPulseRing,
		TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = UDim2.fromOffset(ICON_BASE_SIZE + 28, ICON_BASE_SIZE + 28) }
	)
	local fade = TweenService:Create(
		iconPulseStroke,
		TweenInfo.new(0.36, Enum.EasingStyle.Quad, Enum.EasingDirectio
