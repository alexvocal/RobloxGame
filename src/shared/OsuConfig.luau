-- OsuConfig : paramètres globaux du clone osu!
-- Partagé client/serveur pour qu'on puisse étendre côté serveur plus tard

local OsuConfig = {}

-- Taille du playfield osu! (coordonnées internes, invariantes)
OsuConfig.PLAYFIELD = Vector2.new(512, 384)

-- Approach Rate : nombre de secondes avant le hit où le cercle apparaît
OsuConfig.AR_SECONDS = 1.2

-- Overall Difficulty : fenêtres de timing en secondes
OsuConfig.HIT_WINDOWS = {
	["300"] = 0.080,	-- ±80ms
	["100"] = 0.130,	-- ±130ms
	["50"]  = 0.200,	-- ±200ms
	-- au-delà = MISS
}

-- Taille d'un cercle en pixels (diamètre)
OsuConfig.CIRCLE_SIZE = 70

-- Couleurs
OsuConfig.COLORS = {
	circle    = Color3.fromRGB(255, 100, 150),
	approach  = Color3.fromRGB(255, 200, 220),
	hit300    = Color3.fromRGB(100, 200, 255),
	hit100    = Color3.fromRGB(100, 255, 100),
	hit50     = Color3.fromRGB(255, 200,  50),
	miss      = Color3.fromRGB(255,  50,  50),
}

-- Calcul de score (simplifié osu!standard)
-- points de base × multiplicateur combo
OsuConfig.SCORE_VALUES = {
	["300"] = 300,
	["100"] = 100,
	["50"]  =  50,
	miss    =   0,
}

return OsuConfig
