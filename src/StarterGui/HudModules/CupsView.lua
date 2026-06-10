local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))

local CupsView = {}
CupsView.__index = CupsView

function CupsView.new(root: Instance, uiFactory)
	local self = setmetatable({}, CupsView)

	self._uiFactory = uiFactory
	self._panel = uiFactory.createPanel(
		root,
		"CupsPanel",
		Vector2.new(1, 0),
		UDim2.new(1, -12, 0, 84),
		UDim2.new(0, 240, 0, 160)
	)
	uiFactory.createVerticalLayout(self._panel, 4)

	local title = uiFactory.createLabel("Title", self._panel, 15, true)
	title.Text = "Cups"

	self._rows = {}

	return self
end

function CupsView:update(playerStates)
	local usedRows = 0
	local sortedPlayers = Players:GetPlayers()
	table.sort(sortedPlayers, function(left, right)
		return left.UserId < right.UserId
	end)

	for _, player in ipairs(sortedPlayers) do
		usedRows += 1
		local row = self._rows[usedRows]
		if not row then
			row = self._uiFactory.createLabel(`Player{usedRows}`, self._panel, 14, false)
			self._rows[usedRows] = row
		end

		local state = playerStates[player.UserId]
		local cups = if state then state.cups else 0
		row.Visible = true
		row.Text = `{player.DisplayName}: {cups}/{GameConfig.Match.CupsToWin}`
	end

	for index = usedRows + 1, #self._rows do
		self._rows[index].Visible = false
	end
end

return CupsView
