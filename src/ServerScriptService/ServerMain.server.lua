local ServerScriptService = game:GetService("ServerScriptService")

local Services = ServerScriptService:WaitForChild("Services")
local RemoteService = require(Services.RemoteService)
local ArenaService = require(Services.ArenaService)
local PlayerStateService = require(Services.PlayerStateService)
local RoundService = require(Services.RoundService)

RemoteService:Start()
PlayerStateService:Init(RemoteService)
RoundService:Init(ArenaService, PlayerStateService, RemoteService)

PlayerStateService:Start()
ArenaService:Start()
RoundService:Start()
