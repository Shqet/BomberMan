local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local RoundStates = require(Shared:WaitForChild("RoundStates"))

local RoundStatusView = {}
RoundStatusView.__index = RoundStatusView

local function formatSeconds(seconds: number): string
	seconds = math.max(0, math.floor(seconds))
	local minutes = math.floor(seconds / 60)
	local rest = seconds % 60
	return string.format("%d:%02d", minutes, rest)
end

function RoundStatusView.new(root: Instance, uiFactory)
	local self = setmetatable({}, RoundStatusView)

	self._panel = uiFactory.createPanel(
		root,
		"TopPanel",
		Vector2.new(0.5, 0),
		UDim2.new(0.5, 0, 0, 12),
		UDim2.new(0, 360, 0, 72)
	)
	uiFactory.createVerticalLayout(self._panel, 2)

	self._statusLabel = uiFactory.createLabel("Status", self._panel, 18, true)
	self._statusLabel.TextXAlignment = Enum.TextXAlignment.Center
	self._timerLabel = uiFactory.createLabel("Timer", self._panel, 24, true)
	self._timerLabel.TextXAlignment = Enum.TextXAlignment.Center

	return self
end

function RoundStatusView:update(latestRound, resultText: string?)
	local roundState = latestRound.state

	if resultText then
		self._statusLabel.Text = resultText
	else
		self._statusLabel.Text = roundState
	end

	local elapsed = os.clock() - latestRound.receivedAt
	local remainingSeconds = math.max(0, latestRound.remainingSeconds - elapsed)

	if roundState == RoundStates.Playing then
		self._timerLabel.Text = formatSeconds(remainingSeconds)
	elseif roundState == RoundStates.Countdown then
		self._timerLabel.Text = `Starting in {math.ceil(remainingSeconds)}`
	else
		self._timerLabel.Text = ""
	end
end

return RoundStatusView
