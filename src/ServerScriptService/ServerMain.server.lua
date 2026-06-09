local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService:WaitForChild("Services")
local ArenaService = require(Services.ArenaService)

ArenaService:Start()
