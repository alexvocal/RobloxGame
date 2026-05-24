-- OsuRenderer : renderer de hit circles — étape 1 (pas de musique)
-- Horloge : os.clock(), sera remplacée par Sound.TimePosition à l'étape 2

local Players      = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService   = game:GetService("RunService")

local OsuConfig = require(game.ReplicatedStorage.Shared.OsuConfig)

local player    = Players.LocalPlayer
local playerGui = player.PlayerGui

-- ── BEATMAP hardcodée (format : {t=secondes, x=0-512, y=0-384}) ──────────
-- Remplacée par un vrai parser .osu à l'étape 4
local NOTES = {
	{ t = 2.0, x = 256, y = 192 },
	{ t = 2.8, x = 100, y = 100 },
	{ t = 3.6, x = 400, y = 280 },
	{ t = 4.4, x = 200, y = 300 },
	{ t = 5.2, x = 350, y = 150 },
	{ t = 6.0, x = 150, y = 200 },
	{ t = 6.8, x = 300, y = 250 },
	{ t = 7.6, x = 256, y = 100 },
	{ t = 8.4, x = 412, y = 192 },
	{ t = 9.2, x =  80, y = 300 },
}

-- ── HORLOGE ──────────────────────────────────────────────────────────────
-- À l'étape 2 : remplacer par sound.TimePosition
local gameStartTime = nil

local function getGameTime()
	if gameStartTime == nil then return 0 end
	return os.clock() - gameStartTime
end

-- ── CONVERSION COORDONNÉES osu! → écran ──────────────────────────────────
local function osuToScreen(ox, oy, screenSize)
	-- Playfield 4:3, centré, 80% de la hauteur disponible
	local scale   = math.min(screenSize.X / OsuConfig.PLAYFIELD.X,
	                         screenSize.Y / OsuConfig.PLAYFIELD.Y) * 0.80
	local offsetX = (screenSize.X - OsuConfig.PLAYFIELD.X * scale) / 2
	local offsetY = (screenSize.Y - OsuConfig.PLAYFIELD.Y * scale) / 2
	return Vector2.new(offsetX + ox * scale, offsetY + oy * scale)
end

-- ── CRÉATION DU GUI ───────────────────────────────────────────────────────
local screenGui = Instance.new("ScreenGui")
screenGui.Name            = "OsuGui"
screenGui.IgnoreGuiInset  = true
screenGui.ResetOnSpawn    = false
screenGui.ZIndexBehavior  = Enum.ZIndexBehavior.Sibling
screenGui.Parent          = playerGui

-- Fond noir
local bg = Instance.new("Frame", screenGui)
bg.Name                = "Background"
bg.Size                = UDim2.new(1, 0, 1, 0)
bg.BackgroundColor3    = Color3.fromRGB(18, 18, 28)
bg.BorderSizePixel     = 0

-- Conteneur des cercles (au-dessus du fond)
local circleLayer = Instance.new("Frame", screenGui)
circleLayer.Name               = "CircleLayer"
circleLayer.Size               = UDim2.new(1, 0, 1, 0)
circleLayer.BackgroundTransparency = 1

-- Score
local scoreLabel = Instance.new("TextLabel", screenGui)
scoreLabel.Name              = "Score"
scoreLabel.Size              = UDim2.new(0, 220, 0, 44)
scoreLabel.Position          = UDim2.new(1, -230, 0, 8)
scoreLabel.BackgroundTransparency = 1
scoreLabel.TextColor3        = Color3.new(1, 1, 1)
scoreLabel.TextSize          = 30
scoreLabel.Font              = Enum.Font.GothamBold
scoreLabel.Text              = "0"
scoreLabel.TextXAlignment    = Enum.TextXAlignment.Right

-- Combo
local comboLabel = Instance.new("TextLabel", screenGui)
comboLabel.Name              = "Combo"
comboLabel.Size              = UDim2.new(0, 160, 0, 50)
comboLabel.Position          = UDim2.new(0, 10, 1, -70)
comboLabel.BackgroundTransparency = 1
comboLabel.TextColor3        = Color3.new(1, 1, 1)
comboLabel.TextSize          = 38
comboLabel.Font              = Enum.Font.GothamBold
comboLabel.Text              = "0x"

-- Feedback (300 / 100 / 50 / MISS)
local feedbackLabel = Instance.new("TextLabel", screenGui)
feedbackLabel.Name              = "Feedback"
feedbackLabel.Size              = UDim2.new(0, 220, 0, 64)
feedbackLabel.Position          = UDim2.new(0.5, -110, 0.42, 0)
feedbackLabel.BackgroundTransparency = 1
feedbackLabel.TextColor3        = Color3.new(1, 1, 1)
feedbackLabel.TextSize          = 52
feedbackLabel.Font              = Enum.Font.GothamBold
feedbackLabel.Text              = ""
feedbackLabel.TextTransparency  = 1

-- ── STATE ─────────────────────────────────────────────────────────────────
local score       = 0
local combo       = 0
local noteIndex   = 1
local activeNotes = {}   -- { hitTime, hit, frame, approach }

-- ── FONCTIONS ─────────────────────────────────────────────────────────────

local function showFeedback(text, color)
	feedbackLabel.Text             = text
	feedbackLabel.TextColor3       = color
	feedbackLabel.TextTransparency = 0
	feedbackLabel.Position         = UDim2.new(0.5, -110, 0.42, 0)

	TweenService:Create(feedbackLabel, TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		TextTransparency = 1,
		Position         = UDim2.new(0.5, -110, 0.36, 0),
	}):Play()
end

local function addScore(judgment)
	local pts = OsuConfig.SCORE_VALUES[judgment] or 0
	if pts > 0 then
		combo += 1
		-- multiplicateur simplifié : +10% tous les 10 combo
		local multiplier = 1 + math.floor(combo / 10) * 0.1
		score += math.floor(pts * multiplier)
	else
		combo = 0
	end
	scoreLabel.Text = tostring(score)
	comboLabel.Text = combo .. "x"
end

local function destroyNote(noteData)
	if noteData.frame   then noteData.frame:Destroy()   end
	if noteData.approach then noteData.approach:Destroy() end
	noteData.frame    = nil
	noteData.approach = nil
end

local function spawnCircle(note, comboNum)
	local screenSize = screenGui.AbsoluteSize
	local pos        = osuToScreen(note.x, note.y, screenSize)
	local r          = OsuConfig.CIRCLE_SIZE / 2   -- rayon

	-- ── Cercle principal ──
	local frame = Instance.new("Frame", circleLayer)
	frame.Name               = "HitCircle"
	frame.Size               = UDim2.new(0, OsuConfig.CIRCLE_SIZE, 0, OsuConfig.CIRCLE_SIZE)
	frame.Position           = UDim2.new(0, pos.X - r, 0, pos.Y - r)
	frame.BackgroundColor3   = OsuConfig.COLORS.circle
	frame.BorderSizePixel    = 0
	frame.ZIndex             = 2

	local corner = Instance.new("UICorner", frame)
	corner.CornerRadius = UDim.new(1, 0)

	local stroke = Instance.new("UIStroke", frame)
	stroke.Color     = Color3.new(1, 1, 1)
	stroke.Thickness = 3

	local numLabel = Instance.new("TextLabel", frame)
	numLabel.Size                = UDim2.new(1, 0, 1, 0)
	numLabel.BackgroundTransparency = 1
	numLabel.Text                = tostring(comboNum)
	numLabel.TextColor3          = Color3.new(1, 1, 1)
	numLabel.TextSize            = 20
	numLabel.Font                = Enum.Font.GothamBold

	-- ── Approach ring ──
	local startR   = r * 3                          -- rayon initial (3× le cercle)
	local approach = Instance.new("Frame", circleLayer)
	approach.Name             = "ApproachRing"
	approach.Size             = UDim2.new(0, startR * 2, 0, startR * 2)
	approach.Position         = UDim2.new(0, pos.X - startR, 0, pos.Y - startR)
	approach.BackgroundTransparency = 1
	approach.BorderSizePixel  = 0
	approach.ZIndex           = 3

	local arcCorner = Instance.new("UICorner", approach)
	arcCorner.CornerRadius = UDim.new(1, 0)

	local arcStroke = Instance.new("UIStroke", approach)
	arcStroke.Color     = OsuConfig.COLORS.approach
	arcStroke.Thickness = 2

	-- Tween 1 : approach ring se rétracte jusqu'au cercle en AR_SECONDS
	-- Tween 2 : continue à rétrécir jusqu'à 0 (disparaît) sur la fenêtre 50ms
	-- → le bord du ring touche le cercle exactement au bon moment, puis traverse
	local tween1 = TweenService:Create(approach,
		TweenInfo.new(OsuConfig.AR_SECONDS, Enum.EasingStyle.Linear),
		{
			Size     = UDim2.new(0, OsuConfig.CIRCLE_SIZE, 0, OsuConfig.CIRCLE_SIZE),
			Position = UDim2.new(0, pos.X - r, 0, pos.Y - r),
		}
	)
	tween1.Completed:Connect(function()
		if approach and approach.Parent then
			TweenService:Create(approach,
				TweenInfo.new(OsuConfig.HIT_WINDOWS["50"], Enum.EasingStyle.Linear),
				{
					Size     = UDim2.new(0, 0, 0, 0),
					Position = UDim2.new(0, pos.X, 0, pos.Y),
				}
			):Play()
		end
	end)
	tween1:Play()

	-- ── Données de la note ──
	local noteData = {
		hitTime  = note.t,
		hit      = false,
		frame    = frame,
		approach = approach,
	}
	table.insert(activeNotes, noteData)

	-- ── Détection du clic ──
	frame.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 then return end
		if noteData.hit then return end

		local diff = math.abs(getGameTime() - note.t)
		noteData.hit = true
		destroyNote(noteData)

		if diff <= OsuConfig.HIT_WINDOWS["300"] then
			addScore("300")
			showFeedback("300", OsuConfig.COLORS.hit300)
		elseif diff <= OsuConfig.HIT_WINDOWS["100"] then
			addScore("100")
			showFeedback("100", OsuConfig.COLORS.hit100)
		elseif diff <= OsuConfig.HIT_WINDOWS["50"] then
			addScore("50")
			showFeedback("50", OsuConfig.COLORS.hit50)
		else
			addScore("miss")
			showFeedback("MISS", OsuConfig.COLORS.miss)
		end
	end)

	return noteData
end

-- ── BOUCLE PRINCIPALE ─────────────────────────────────────────────────────
local function startGame()
	gameStartTime = os.clock()
	noteIndex     = 1
	local comboCounter = 0

	RunService.Heartbeat:Connect(function()
		local t = getGameTime()

		-- Spawn les cercles quand l'heure approche (AR_SECONDS avant le hit)
		while noteIndex <= #NOTES
			and t >= NOTES[noteIndex].t - OsuConfig.AR_SECONDS
		do
			comboCounter += 1
			spawnCircle(NOTES[noteIndex], comboCounter)
			noteIndex += 1
		end

		-- Miss automatique : note dépassée de > 200ms sans clic
		for _, noteData in ipairs(activeNotes) do
			if not noteData.hit and t > noteData.hitTime + OsuConfig.HIT_WINDOWS["50"] then
				noteData.hit = true
				destroyNote(noteData)
				addScore("miss")
				showFeedback("MISS", OsuConfig.COLORS.miss)
			end
		end
	end)
end

-- Démarrage après 1 s (laisse le temps au GUI de s'initialiser)
task.wait(1)
startGame()
