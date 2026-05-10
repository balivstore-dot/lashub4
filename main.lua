local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local character = player.Character or player.CharacterAdded:Wait()
local humanoid = character:WaitForChild("Humanoid")

local MAX_POINTS = 10
local points = {}
local markers = {}
local isActive = false
local patrolThread = nil
local panelOpen = false

-- =====================
-- BUILD GUI
-- =====================

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "PatrolGui"
screenGui.ResetOnSpawn = false
screenGui.Parent = player.PlayerGui

-- TOGGLE BUTTON (draggable)
local toggleBtn = Instance.new("TextButton")
toggleBtn.Size = UDim2.new(0, 60, 0, 60)
toggleBtn.Position = UDim2.new(0, 20, 0.5, 0)
toggleBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 40)
toggleBtn.Text = "📍"
toggleBtn.TextScaled = true
toggleBtn.BorderSizePixel = 0
toggleBtn.ZIndex = 10
toggleBtn.Parent = screenGui
Instance.new("UICorner", toggleBtn).CornerRadius = UDim.new(1, 0)

-- MAIN PANEL
local frame = Instance.new("Frame")
frame.Size = UDim2.new(0, 220, 0, 250)
frame.Position = UDim2.new(0, 90, 0.5, 0)
frame.BackgroundColor3 = Color3.fromRGB(30, 30, 30)
frame.BorderSizePixel = 0
frame.Visible = false
frame.ZIndex = 5
frame.Parent = screenGui
Instance.new("UICorner", frame).CornerRadius = UDim.new(0, 10)

local label = Instance.new("TextLabel")
label.Size = UDim2.new(1, 0, 0, 45)
label.Position = UDim2.new(0, 0, 0, 5)
label.BackgroundTransparency = 1
label.Text = "Points: 0 / " .. MAX_POINTS
label.TextColor3 = Color3.new(1, 1, 1)
label.TextScaled = true
label.ZIndex = 6
label.Parent = frame

local function makeButton(text, yPos, color)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0.85, 0, 0, 55)
	btn.Position = UDim2.new(0.075, 0, 0, yPos)
	btn.BackgroundColor3 = color
	btn.Text = text
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.TextScaled = true
	btn.BorderSizePixel = 0
	btn.ZIndex = 6
	btn.Parent = frame
	Instance.new("UICorner", btn).CornerRadius = UDim.new(0, 8)
	return btn
end

local placeBtn = makeButton("Place Point", 55, Color3.fromRGB(70, 70, 200))
local startBtn = makeButton("Start", 120, Color3.fromRGB(200, 0, 0))
local clearBtn = makeButton("Reset Waypoints", 185, Color3.fromRGB(100, 100, 100))

-- =====================
-- DRAG LOGIC
-- =====================

local dragging = false
local dragStart, startPos
local dragMoved = false

toggleBtn.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragMoved = false
		dragStart = input.Position
		startPos = toggleBtn.Position
	end
end)

toggleBtn.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		dragging = false
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if dragging and (
		input.UserInputType == Enum.UserInputType.MouseMovement or
			input.UserInputType == Enum.UserInputType.Touch
		) then
		local delta = input.Position - dragStart
		if delta.Magnitude > 5 then
			dragMoved = true
		end
		toggleBtn.Position = UDim2.new(
			startPos.X.Scale,
			startPos.X.Offset + delta.X,
			startPos.Y.Scale,
			startPos.Y.Offset + delta.Y
		)
		if frame.Visible then
			frame.Position = UDim2.new(
				toggleBtn.Position.X.Scale,
				toggleBtn.Position.X.Offset + 70,
				toggleBtn.Position.Y.Scale,
				toggleBtn.Position.Y.Offset
			)
		end
	end
end)

-- =====================
-- PANEL ANIMATION
-- =====================

local function openPanel()
	panelOpen = true
	frame.Position = UDim2.new(
		toggleBtn.Position.X.Scale,
		toggleBtn.Position.X.Offset + 70,
		toggleBtn.Position.Y.Scale,
		toggleBtn.Position.Y.Offset
	)
	frame.Size = UDim2.new(0, 0, 0, 0)
	frame.Visible = true

	TweenService:Create(frame, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = UDim2.new(0, 220, 0, 250)
	}):Play()
end

local function closePanel()
	panelOpen = false
	local tween = TweenService:Create(frame, TweenInfo.new(0.1, Enum.EasingStyle.Back, Enum.EasingDirection.In), {
		Size = UDim2.new(0, 0, 0, 0)
	})
	tween:Play()
	tween.Completed:Connect(function()
		frame.Visible = false
	end)
end

toggleBtn.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		if not dragMoved then
			if panelOpen then
				closePanel()
			else
				openPanel()
			end
		end
	end
end)

-- =====================
-- FUNCTIONS
-- =====================

local function updateLabel()
	label.Text = "Points: " .. #points .. " / " .. MAX_POINTS
end

local function createMarker(position, index)
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(2, 2, 2)
	part.Position = position
	part.Anchored = true
	part.CanCollide = false
	part.BrickColor = BrickColor.new("Bright yellow")
	part.Material = Enum.Material.Neon
	part.Parent = workspace

	local billboard = Instance.new("BillboardGui", part)
	billboard.Size = UDim2.new(0, 50, 0, 50)
	billboard.AlwaysOnTop = true

	local txt = Instance.new("TextLabel", billboard)
	txt.Size = UDim2.new(1, 0, 1, 0)
	txt.Text = tostring(index)
	txt.TextColor3 = Color3.new(1, 1, 1)
	txt.BackgroundTransparency = 1
	txt.TextScaled = true

	return part
end

local function stopPatrol()
	if patrolThread then
		task.cancel(patrolThread)
		patrolThread = nil
	end
	isActive = false
	startBtn.Text = "Start"
	startBtn.BackgroundColor3 = Color3.fromRGB(200, 0, 0)
end

local function startPatrol()
	patrolThread = task.spawn(function()
		local i = 1
		while isActive do
			if #points == 0 then break end

			local target = points[i]
			local rootPart = character:WaitForChild("HumanoidRootPart")
			local startPos = rootPart.Position
			local distance = (startPos - target).Magnitude
			local steps = math.max(1, math.floor(distance / 0.7))

			for s = 1, steps do
				if not isActive then break end
				local alpha = s / steps
				local newPos = startPos:Lerp(target, alpha)
				rootPart.CFrame = CFrame.new(newPos)
				task.wait(0.05)
			end

			rootPart.CFrame = CFrame.new(target)
			task.wait(4)

			i = i + 1
			if i > #points then i = 1 end
		end
	end)
end

-- =====================
-- BUTTON LOGIC
-- =====================

placeBtn.MouseButton1Click:Connect(function()
	if #points >= MAX_POINTS then return end
	local position = character.HumanoidRootPart.Position
	table.insert(points, position)
	local marker = createMarker(position, #points)
	table.insert(markers, marker)
	updateLabel()
end)

startBtn.MouseButton1Click:Connect(function()
	if not isActive and #points < 3 then
		label.Text = "Need at least 3 points!"
		task.wait(2)
		updateLabel()
		return
	end

	isActive = not isActive

	if isActive then
		startBtn.Text = "Stop"
		startBtn.BackgroundColor3 = Color3.fromRGB(0, 200, 0)
		startPatrol()
	else
		stopPatrol()
	end
end)

clearBtn.MouseButton1Click:Connect(function()
	stopPatrol()
	points = {}
	for _, m in ipairs(markers) do m:Destroy() end
	markers = {}
	updateLabel()
end)

player.CharacterAdded:Connect(function(newChar)
	character = newChar
	humanoid = newChar:WaitForChild("Humanoid")
	stopPatrol()
end)