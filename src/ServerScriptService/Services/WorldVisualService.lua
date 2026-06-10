local Lighting = game:GetService("Lighting")

local WorldVisualService = {}

function WorldVisualService:Start()
	Lighting.GlobalShadows = false
	Lighting.Brightness = 2
	Lighting.EnvironmentDiffuseScale = 0
	Lighting.EnvironmentSpecularScale = 0
end

return WorldVisualService
