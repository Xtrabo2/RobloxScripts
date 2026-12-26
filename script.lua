--[[
	XTRAA V2 - Christmas Edition (single Lua script, built for Xeno)
	=========================================================================

	How to use in Xeno:
	  1. Put this file in the Xeno workspace folder, named XTRAA.lua. That is the
	     folder named "workspace" next to the Xeno program file. If you saved
	     settings before, XTRAA.cfg is in that folder.
	  2. Attach Xeno to Roblox and join a game.
	  3. Fast way: paste this one line in the Xeno editor and execute it:
	       loadstring(readfile("XTRAA.lua"))()
	     Or load this .lua file with the editor file button. Do not paste this whole
	     file by hand: it is about 310 KB and a big paste can fail or close the game.
	  4. The loading screen shows first while the window is built, then the window opens.
	  5. The GUI goes to gethui() so it stays hidden and out of PlayerGui.
	     Settings save to XTRAA.cfg through writefile/readfile.

	Controls:
	  Drag the header .... move the window
	  Right Shift ........ show or hide the XTRAA window (visuals keep running)
	                       Change it, and add keys for pages, in Keybinds.
	  - .................. collapse the window into the small floating bar
	  Click the floating bar ... restore the full window (drag it to move)
	  Square button ...... maximize to fill the screen, or restore the window
	  x .................. close XTRAA, stop every visual and restore lighting
	  What's New button .. open the Update History window (every release, newest first)

	Seventeen tabs in five collapsible sidebar groups: MAIN (Overview, Games), COMBAT
	(Aimbot & ESP, Trigger Bot), VISUALS (Tracers, Visuals, Hitbox, Players, World),
	UTILITIES (Misc, Extras) and OTHER (Interface, Settings, Notifications, Config
	Manager, Keybinds, Error Logs). Aimbot and ESP share one page.
	Notifications pop up bottom-right and keep a history. Config Manager stores named
	setups in XTRAA_Configs.cfg. Keybinds changes the window shortcuts and adds a key
	for every page. Error Logs lists errors and warnings in plain words. Hitbox edits
	player hitboxes only through the server script XTRAA_Hitbox.server.luau in your
	own experience; the client only draws the outlines and the live preview.
	Everything else is client-side: ESP, tracers, highlights, name tags, aimbot,
	trigger bot, player inspector, infinite ammo and world tweaks run only on your screen.

	Console API: getgenv().XTRAA (or _G.XTRAA)
	  :IsLoaded() :Show() :Hide() :ToggleVisible() :SelectTab("aimbotesp")
	  :IsEnabled() :SetEnabled(true) :Toggle()      -- ESP master toggle (legacy)
	  :SetFeature("worldFullbright", true) :GetState() :Notify("Message")
	  :IsMaximized() :SetMaximized(true)
	  :SelectPlayer("Name") :WatchPlayer("Name") :StopWatching()
	  :CopyConfig() :Save() :Reset() :Destroy()
]]

-- Early issue feed: errors and warnings recorded before the Error Log module starts.
-- V2.errorLog takes these entries over and becomes the live sink.
local ISSUE_BOOT = { entries = {}, sink = nil }

local function recordIssue(level, category, title, detail, hint)
	local issue = { level = level, category = category, title = title, detail = detail, hint = hint }
	local sink = ISSUE_BOOT.sink
	if sink then
		pcall(sink, issue)
		return
	end
	pcall(function()
		table.insert(ISSUE_BOOT.entries, issue)
		if #ISSUE_BOOT.entries > 40 then
			table.remove(ISSUE_BOOT.entries, 1)
		end
	end)
end

-- ============================================================================
-- Error guard: if anything fails, show the reason on screen and in the console
-- instead of stopping without a message.
-- ============================================================================
local function xtraaErrorScreen(message)
	local text = tostring(message or "Unknown error")
	pcall(recordIssue, "error", "Startup", "XTRAA stopped because of an error", text,
		"The script hit a problem it could not recover from. Run XTRAA again; if this repeats, copy the error text from the console for the developer.")
	pcall(function()
		warn("[XTRAA] " .. text)
	end)
	pcall(function()
		-- PlayerGui first: it is the most reliable place to show a report when the hidden
		-- executor container (gethui) or the protected GUI is the problem.
		local candidates = {}
		pcall(function()
			local players = game:GetService("Players")
			local localPlayer = players and players.LocalPlayer
			local playerGui = localPlayer and localPlayer:FindFirstChild("PlayerGui")
			if playerGui then
				table.insert(candidates, playerGui)
			end
		end)
		if type(gethui) == "function" then
			local okHidden, hidden = pcall(gethui)
			if okHidden and typeof(hidden) == "Instance" then
				table.insert(candidates, hidden)
			end
		end
		pcall(function()
			local core = game:GetService("CoreGui")
			if core then
				table.insert(candidates, core)
			end
		end)
		local gui = Instance.new("ScreenGui")
		gui.Name = "XTRAA_Error"
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 10000
		local box = Instance.new("Frame")
		box.Name = "Box"
		box.AnchorPoint = Vector2.new(0.5, 0.5)
		box.Position = UDim2.fromScale(0.5, 0.5)
		box.Size = UDim2.fromOffset(700, 240)
		box.BackgroundColor3 = Color3.fromRGB(26, 15, 22)
		box.BorderSizePixel = 0
		box.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 12)
		corner.Parent = box
		local title = Instance.new("TextLabel")
		title.Name = "Title"
		title.Text = "XTRAA V2 stopped because of an error"
		title.Font = Enum.Font.GothamBold
		title.TextSize = 16
		title.TextColor3 = Color3.fromRGB(253, 164, 175)
		title.TextXAlignment = Enum.TextXAlignment.Left
		title.BackgroundTransparency = 1
		title.Position = UDim2.fromOffset(20, 14)
		title.Size = UDim2.new(1, -40, 0, 24)
		title.Parent = box
		local body = Instance.new("TextLabel")
		body.Name = "Body"
		body.Text = text
		body.Font = Enum.Font.Gotham
		body.TextSize = 12
		body.TextWrapped = true
		body.TextColor3 = Color3.fromRGB(241, 245, 249)
		body.TextXAlignment = Enum.TextXAlignment.Left
		body.TextYAlignment = Enum.TextYAlignment.Top
		body.BackgroundTransparency = 1
		body.Position = UDim2.fromOffset(20, 46)
		body.Size = UDim2.new(1, -40, 1, -62)
		body.Parent = box
		-- Clear old XTRAA GUIs from every candidate first, so a half-built window cannot
		-- stay on screen behind the error report.
		for _, candidate in ipairs(candidates) do
			for _, child in ipairs(candidate:GetChildren()) do
				if child.Name == "XTRAA_UI" or child.Name == "XTRAA_Error" then
					child:Destroy()
				end
			end
		end
		for _, candidate in ipairs(candidates) do
			local attachOk = pcall(function()
				gui.Parent = candidate
			end)
			if attachOk and gui.Parent ~= nil then
				break
			end
		end
	end)
end

local ok, err = xpcall(function()
	print("[XTRAA] Script started. Building the interface...")

-- ============================================================================
-- Configuration
-- ============================================================================
local CONFIG = {
	Name = "XTRAA",
	Tag = "V2",
	Edition = "Christmas Edition",
	Version = "2.6.0",
	Subtitle = "The Ultimate Visualizing Client",
	LoadingSeconds = 7,          -- 5 to 10 seconds. With animations off it runs 2 s shorter (minimum 5).
	ConfigFile = "XTRAA.cfg",    -- Xeno workspace file for saved settings (writefile/readfile)
	ToggleKey = Enum.KeyCode.RightShift,
	FpsSamples = 26,             -- points on the live FPS graph
	ScreenEdge = 10,             -- gap kept between the window and the screen edge
}

-- ============================================================================
-- UPDATE HISTORY - edit this list to add future releases
-- ============================================================================
-- The "What's New" window reads this list. To add a new release:
--   1. Copy the first release block below and paste the copy above it.
--   2. Change version, date, name, summary and the notes.
--   3. Set CONFIG.Version above to the same version number.
--   4. Leave every older block as it is, so older release notes stay in the history.
--
-- Fields in one release block:
--   version      = "2.7.0"          -- shown as v2.7.0
--   date         = "2026-12-26"     -- YYYY-MM-DD, shown as December 26, 2026
--   name         = "Short title"    -- release title
--   summary      = "One sentence."  -- optional line under the title (or nil)
--   features     = { "..." }        -- New Features section   (nil or {} hides it)
--   improvements = { "..." }        -- Improvements section   (nil or {} hides it)
--   fixes        = { "..." }        -- Bug Fixes section      (nil or {} hides it)
--
-- The window sorts releases by date (newest first) and marks the newest one as
-- the latest release. One short line per note reads best.
CONFIG.UpdateHistory = {
	{
		version = "2.6.0",
		date = "2026-12-25",
		name = "Update History & What's New",
		summary = "Every XTRAA V2 release now has a home inside the client.",
		features = {
			"\"What's New\" button in the header, right next to the version number.",
			"Update History window with the newest release on top and older releases below.",
			"Each release card lists New Features, Improvements and Bug Fixes in their own group.",
			"Version number, release name and release date on every card; the latest release is marked LATEST.",
			"Smooth open and close animation, and a scrollable list that reaches every older update.",
		},
		improvements = {
			"Release notes live in one editable list (CONFIG.UpdateHistory) that keeps all older releases.",
			"Releases sort by date, so a new entry always lands on top as the latest release.",
			"Window follows the Christmas Edition: dark rounded panels, red accents, icy borders, subtle snowflakes.",
		},
	},
	{
		version = "2.5.0",
		date = "2026-12-25",
		name = "Sidebar & UI Organization",
		summary = "A calmer sidebar and page layouts shaped around each page's purpose.",
		features = {
			"Sidebar is split into five clickable groups: MAIN, COMBAT, VISUALS, UTILITIES and OTHER.",
			"Click a group heading to fold or open its pages; folded groups are saved in XTRAA.cfg.",
			"New page header: icon badge, title, subtitle, group tag and edition pill on every standard page.",
			"New layouts: 2 x 2 Misc grid, large Tracers preview stage, full-width World strip, two-column Lighting.",
		},
		improvements = {
			"Page list scrolls on its own, so rows never slide under the fixed XTRAA brand card.",
			"Smaller 16 px navigation icons and a separator line above the brand card.",
			"Smooth fold, open and marker animations; the sidebar keeps its layout at every window scale.",
			"Choosing a page inside a folded group opens that group first and scrolls its row into view.",
		},
	},
	{
		version = "2.4.0",
		date = "2026-12-25",
		name = "Extras & More Tools",
		summary = "A new Extras page with on-screen tools, combat helpers and local player movement.",
		features = {
			"Extras page with three cards: Visual Extras, Combat & Server and Local Player.",
			"Skeleton ESP, off-screen arrows and Item ESP for tools, items and drops.",
			"Custom crosshair with a size slider, hit markers and a kill feed.",
			"Aim Prediction (aim lead) with a lead time setting for moving targets.",
			"Trigger Bot can fire at players too, with burst shots and a burst pause setting.",
			"Walk Speed, Jump Power and Noclip for your character. Save Position, Teleport Back, Teleport to Nearest Player.",
			"Rejoin Server button that reuses the current Place ID and Job ID.",
		},
	},
	{
		version = "2.3.1",
		date = "2026-12-25",
		name = "ESP Position Fix",
		summary = "ESP markers now stay on the real character in round-based games.",
		improvements = {
			"ESP markers follow the current replicated character position on every frame.",
		},
		fixes = {
			"ESP no longer leaves markers at old positions when a round ends.",
			"Character references refresh after a respawn, so markers recover by themselves.",
			"Markers are removed when a character disappears and return when it loads again.",
			"Old round positions no longer carry over, so markers stop freezing and jumping.",
		},
	},
	{
		version = "2.3.0",
		date = "2026-12-25",
		name = "Trigger Bot & Fixes",
		summary = "Trigger Bot for NPC training bots, plus fixes for aimbot targeting and Infinite Ammo.",
		features = {
			"Trigger Bot page: enable switch, activation key, target area, delay, cooldown and max range.",
			"Line of Sight check, Players Allowed switch and a Trigger Status card with live target info.",
		},
		improvements = {
			"Infinite Ammo refills controller, attribute and text ammo on tools, your player and character.",
			"Server Sync (Developer) rewrites ammo numbers in your own gun remotes so the server stays full.",
		},
		fixes = {
			"Target Bots for the aimbot now picks only NPC bots and never locks onto teammates.",
			"Invalid targets are dropped at once, so aim tracking stops on the same frame.",
			"Infinite Ammo now works and turns off cleanly to give the game normal ammo control again.",
		},
	},
	{
		version = "2.2.1",
		date = "2026-12-24",
		name = "Aimbot & ESP Page",
		summary = "Aimbot and ESP share one page with two matching panels.",
		improvements = {
			"Aimbot panel on the left and ESP panel on the right, both 448 x 440.",
			"Every setting has its own icon, title, short description and aligned control.",
			"Aimbot & ESP is one sidebar button; Tracers, Visuals, Players, World and Games stay separate.",
		},
	},
	{
		version = "2.2.0",
		date = "2026-12-24",
		name = "Aim Assist",
		summary = "The Aimbot page became a working aim assist.",
		features = {
			"Enable switch, FOV circle, smoothness and maximum distance settings.",
			"Aim key, target part and toggle mode selectors (hold the key or press it once).",
			"Team check, wall check, FOV circle and target highlight switches.",
		},
		improvements = {
			"Every aim setting updates at once and saves to XTRAA.cfg with the rest of the configuration.",
		},
	},
	{
		version = "2.1.2",
		date = "2026-12-24",
		name = "Minimized Bar Fix",
		summary = "The small floating bar can now be moved like a normal window.",
		improvements = {
			"The bar follows the pointer smoothly while it moves.",
		},
		fixes = {
			"The minimized bar can be dragged from anywhere on the bar.",
			"A click without moving still restores the window, and a drag never restores or closes it.",
			"The bar stays inside the visible screen area while it moves.",
		},
	},
	{
		version = "2.1.1",
		date = "2026-12-24",
		name = "Sidebar & Games Tab",
		summary = "A Games tab of its own and a clearer sidebar order.",
		features = {
			"Games tab directly below Overview: current game, server details and saved games.",
		},
		improvements = {
			"Games and Overview sit under MAIN, feature pages under FEATURES, Interface and Settings under OTHER.",
			"Category labels, dividers and a recognizable icon for every tab.",
		},
	},
	{
		version = "2.1.0",
		date = "2026-12-24",
		name = "Christmas Edition",
		summary = "A complete Christmas visual makeover of XTRAA V2.",
		features = {
			"Christmas palette: deep red, evergreen, icy blue, silver and gold on dark charcoal panels.",
			"New XTRAA logo: angular X symbol with red and icy-blue gradient, silver highlights, matching wordmark.",
			"Overview dashboard: welcome banner, client information, quick stats, FPS graph and feature shortcuts.",
			"Christmas loading screen with a large logo, falling snow, progress bar and changing messages.",
			"Minimized mode folds the client into a small floating Christmas bar.",
		},
		improvements = {
			"Sidebar, panels, toggles, sliders and icons redesigned with rounded corners, frosted borders and snowflakes.",
			"Smooth hover, selected-tab and minimize animations across the window.",
		},
	},
	{
		version = "2.0.0",
		date = "2026-12-23",
		name = "XTRAA V2",
		summary = "XTRAA grows into a full client with a loading screen, sidebar pages and saved settings.",
		features = {
			"XTRAA V2 window with top bar, eight sidebar tabs and footer, built as one Lua script for Xeno.",
			"7-second loading screen with XTRAA logo, animated progress bar and changing loading messages.",
			"Overview dashboard, Player ESP, Tracers, Visuals, Players, World, Interface and Settings pages.",
			"ESP with names, distances and health bars; tracers, highlights, name tags and world tweaks.",
			"Settings save to XTRAA.cfg; console API getgenv().XTRAA for tabs, features and notifications.",
			"Draggable window with minimize, maximize and close buttons; Right Shift hides and shows the client.",
		},
		improvements = {
			"Smooth animations for buttons, tabs, toggles and panels; the interface scales to different screen sizes.",
		},
	},
	{
		version = "1.0.0",
		date = "2026-12-23",
		name = "XTRAA First Release",
		summary = "The first XTRAA build for Xeno.",
		features = {
			"First XTRAA script: a simple GUI that opens when you run it in Xeno.",
		},
	},
}

local SWATCHES = {
	{ Name = "Crimson", Hex = "E23A4E" },
	{ Name = "Ice", Hex = "7DD3FC" },
	{ Name = "Evergreen", Hex = "2FB57C" },
	{ Name = "Gold", Hex = "F2C464" },
	{ Name = "Silver", Hex = "D7E3F0" },
	{ Name = "Rose", Hex = "FB7185" },
}

-- Hitbox Editor presets and defaults (shared by the page, setState and the server sync).
local HITBOX_PRESETS = {
	{ id = "Default", width = 4, height = 6, depth = 2 },
	{ id = "Small", width = 2.5, height = 4, depth = 1.5 },
	{ id = "Medium", width = 5, height = 7, depth = 3 },
	{ id = "Large", width = 7, height = 10, depth = 4 },
}
local HITBOX_PRESET_IDS = { "Default", "Small", "Medium", "Large", "Custom" }
local HITBOX_LIMITS = { min = 1, max = 16, step = 0.5 }
-- Saved Hitbox Editor preferences. "Custom" is only a marker: it never overwrites sizes.
local HITBOX_DEFAULTS = {
	hitboxVisual = true,
	hitboxWidth = 4,
	hitboxHeight = 6,
	hitboxDepth = 2,
	hitboxPreset = "Default",
	hitboxColor = "E23A4E",
	hitboxTransparency = 60,
	hitboxOutline = true,
	hitboxOutlineColor = "D7E3F0",
	hitboxOutlineWidth = 2,
	hitboxShowNames = true,
	hitboxShowOriginal = true,
	hitboxShowAdjusted = true,
}

local THEMES = {
	Christmas = { Name = "Christmas", Desc = "Crimson + Icy Blue", Accent = "E23A4E", Accent2 = "7DD3FC" },
	Evergreen = { Name = "Evergreen", Desc = "Pine + Gold", Accent = "2FB57C", Accent2 = "F2C464" },
	Frost = { Name = "Frost", Desc = "Ice + Silver", Accent = "5BB8F2", Accent2 = "D7E3F0" },
	Crimson = { Name = "Crimson", Desc = "Deep Red + Gold", Accent = "C8243A", Accent2 = "F2C464" },
}
local THEME_ORDER = { "Christmas", "Evergreen", "Frost", "Crimson" }

-- ============================================================================
-- Services, shared environment and old-copy cleanup
-- ============================================================================
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local player = Players.LocalPlayer
if not player then
	-- Xeno can run the script a moment before the local player is ready; wait a few seconds for it.
	for _ = 1, 100 do
		if not pcall(task.wait, 0.1) then
			break
		end
		player = Players.LocalPlayer
		if player then
			break
		end
	end
end
if not player then
	error("[XTRAA] No LocalPlayer. Execute this script in Xeno while you are in a game.")
end

local sharedEnv = _G
if type(getgenv) == "function" then
	local ok, executorEnv = pcall(getgenv)
	if ok and type(executorEnv) == "table" then
		sharedEnv = executorEnv
	end
end

-- Running the script again in Xeno replaces the old GUI instead of stacking copies.
local previous = sharedEnv.XTRAA
if type(previous) == "table" and type(previous.Destroy) == "function" then
	pcall(previous.Destroy)
end

-- ============================================================================
-- Constants and static palette
-- ============================================================================
local FONT_BOLD = Enum.Font.GothamBold
local FONT_BLACK = Enum.Font.GothamBlack
local FONT_REGULAR = Enum.Font.Gotham
local LEFT = Enum.TextXAlignment.Left
local CENTER = Enum.TextXAlignment.Center
local RIGHT = Enum.TextXAlignment.Right

local W, H = 1160, 680
local HEADER_H = 78
local MINI_W, MINI_H = 250, 46
local FOOTER_H = 38
local PAGE_W, PAGE_H = 908, 540
local BODY_H = 486
local MAX_DISTANCE_LIMIT = 3000

local P = {
	WindowTop = Color3.fromRGB(19, 22, 30),
	WindowBottom = Color3.fromRGB(7, 9, 13),
	Card = Color3.fromRGB(15, 18, 26),
	CardTop = Color3.fromRGB(21, 25, 36),
	CardBottom = Color3.fromRGB(11, 14, 21),
	Tile = Color3.fromRGB(23, 27, 38),
	TileHover = Color3.fromRGB(34, 40, 54),
	Row = Color3.fromRGB(21, 25, 35),
	RowHover = Color3.fromRGB(32, 38, 52),
	Field = Color3.fromRGB(11, 14, 20),
	Footer = Color3.fromRGB(6, 8, 12),
	Text = Color3.fromRGB(238, 243, 249),
	Subtext = Color3.fromRGB(170, 182, 200),
	Muted = Color3.fromRGB(126, 139, 160),
	Faint = Color3.fromRGB(88, 100, 122),
	Border = Color3.fromRGB(206, 221, 238),
	TrackOff = Color3.fromRGB(38, 46, 62),
	Knob = Color3.fromRGB(246, 251, 255),
	Icon = Color3.fromRGB(255, 92, 106),
	Green = Color3.fromRGB(52, 211, 153),
	Amber = Color3.fromRGB(245, 190, 90),
	Red = Color3.fromRGB(244, 84, 96),
	Rose = Color3.fromRGB(251, 113, 133),
	RoseText = Color3.fromRGB(255, 178, 186),
	Black = Color3.fromRGB(0, 0, 0),
	Dark = Color3.fromRGB(7, 9, 13),
	Toast = Color3.fromRGB(14, 17, 24),
	White = Color3.fromRGB(255, 255, 255),
	-- Christmas palette
	Crimson = Color3.fromRGB(226, 58, 78),
	CrimsonDeep = Color3.fromRGB(150, 24, 42),
	Ice = Color3.fromRGB(125, 211, 252),
	IceDeep = Color3.fromRGB(56, 189, 248),
	Silver = Color3.fromRGB(203, 213, 225),
	Gold = Color3.fromRGB(242, 196, 100),
	Evergreen = Color3.fromRGB(34, 150, 104),
	Snow = Color3.fromRGB(228, 242, 255),
}

-- ============================================================================
-- State, defaults, saved configuration
-- ============================================================================
local function defaultState()
	return {
		-- Player ESP
		espEnabled = false,
		espPlayers = true,            -- include other players in ESP
		espBots = true,               -- include NPC bots in ESP
		boxStyle = "Full",            -- "Full" | "Corners" | "None"
		showName = true,
		showDistance = true,
		showHealthBar = true,
		showHealthPercent = true,
		teamColors = false,
		espColor = "7DD3FC",
		maxDistance = 1000,
		-- ESP extras
		espSkeleton = false,          -- bone lines on tracked characters
		espArrows = false,            -- screen edge arrows for characters out of view
		espItems = false,             -- items, tools and drops under Workspace
		-- On-screen feedback
		crosshairEnabled = false,     -- custom crosshair at the screen center
		crosshairSize = 10,           -- px (4..24)
		hitMarkersEnabled = false,    -- X mark and damage when a shot lands
		killFeedEnabled = false,      -- who died, top right
		-- Aimbot
		aimbotEnabled = false,
		aimPlayers = true,            -- aim at other players
		aimBots = true,               -- aim at NPC bots
		aimKey = "Mouse2",            -- "Mouse2" | "E" | "Q" | "LeftAlt"
		aimToggle = false,            -- false = hold the key, true = press once to switch
		aimPart = "Head",             -- "Head" | "Torso"
		aimPriority = "Crosshair",    -- "Crosshair" | "Distance" | "Health"
		aimTeamCheck = true,
		aimWallCheck = false,
		aimShowFov = true,
		aimHighlight = true,          -- box and glow on the player being aimed at
		aimFov = 160,                 -- FOV circle radius from the screen center in pixels (40..600)
		aimSmoothness = 50,           -- percent 0..95 (0 = instant)
		aimMaxDistance = 500,         -- studs
		aimLead = false,              -- Aim Prediction: lead a moving target
		aimLeadMs = 80,               -- milliseconds of target movement to lead
		-- Trigger Bot
		triggerEnabled = false,
		triggerKey = "T",             -- "None" | "F" | "G" | "T" | "LeftAlt" (hold to arm)
		triggerFov = 80,              -- target area radius from the screen center in pixels (20..400)
		triggerRange = 200,           -- studs (50..1000)
		triggerDelay = 150,           -- milliseconds a bot must stay in the area before the first shot
		triggerCooldown = 200,        -- milliseconds between trigger shots
		triggerLos = true,            -- true = fire only when the target is in clear line of sight
		triggerPlayers = false,       -- also fire at other players (team check applies)
		triggerBurst = 1,             -- shots per burst (1..5)
		triggerBurstPause = 0,        -- milliseconds to wait after a burst (0..1000)
		-- Tracers
		tracersEnabled = false,
		tracerStart = "Bottom",       -- "Center" | "Bottom" | "BottomLeft"
		tracerThickness = 2,
		tracerMaxRangeOnly = true,
		tracerFade = true,
		tracerColor = "E23A4E",
		tracersOff = {},              -- [userId] = true disables that player's tracer
		-- Visuals
		highlightsEnabled = false,
		highlightColor = "F2C464",
		highlightTransparency = 40,   -- percent 0..90
		highlightOutline = true,
		nameTagsEnabled = false,
		nameTagDistance = true,
		nameTagScale = 100,           -- percent 50..150
		-- World (client-side environment overrides)
		worldFullbright = false,
		worldClockEnabled = false,
		worldClockTime = 14,          -- 0..24 hours
		worldFovEnabled = false,
		worldFov = 70,                -- 60..120 degrees
		worldFogEnabled = false,
		worldFogStart = 100,          -- studs
		worldFogEnd = 1000,           -- studs
		-- Local player movement (your character only)
		moveWalkEnabled = false,      -- set your own walk speed
		moveWalkSpeed = 32,           -- studs per second (8..200)
		moveJumpEnabled = false,      -- set your own jump power
		moveJumpPower = 80,           -- 50..300
		moveNoclip = false,           -- walk through parts
		-- Misc
		infAmmo = false,              -- refill ammo counters on the local player's tools
		infAmmoSync = true,           -- developer test mode: rewrite ammo numbers in outgoing remotes
		-- Interface
		uiScale = 100,                -- percent 70..130
		animations = true,
		theme = "Christmas",
		startMinimized = false,
		welcomeToast = true,
		navCollapsed = "",             -- folded sidebar categories, e.g. "COMBAT,VISUALS"
		binds = { open = "RightShift" }, -- keyboard shortcuts (Keybinds page); open toggles the window
		-- Hitbox Editor (saved preferences; the server script owns what is applied)
		hitboxVisual = true,          -- draw the hitbox overlay on screen
		hitboxWidth = 4,              -- studs (1..16, step 0.5)
		hitboxHeight = 6,             -- studs (1..16, step 0.5)
		hitboxDepth = 2,              -- studs (1..16, step 0.5)
		hitboxPreset = "Default",     -- "Default" | "Small" | "Medium" | "Large" | "Custom"
		hitboxColor = "E23A4E",       -- adjusted hitbox fill and edges
		hitboxTransparency = 60,      -- fill transparency percent 0..90
		hitboxOutline = true,         -- outline around the adjusted hitbox
		hitboxOutlineColor = "D7E3F0",
		hitboxOutlineWidth = 2,       -- outline thickness in pixels 1..4
		hitboxShowNames = true,       -- player names next to the boxes
		hitboxShowOriginal = true,    -- original character boundaries
		hitboxShowAdjusted = true,    -- adjusted hitbox boundaries
		-- Sound effects (optional interface sounds)
		soundEnabled = true,          -- master switch for all interface sounds
		soundVolume = 60,             -- percent 0..100
		sound_click = true,           -- button clicks
		sound_tab = true,             -- tab switching
		sound_toggleOn = true,        -- toggle activation
		sound_toggleOff = true,       -- toggle deactivation
		sound_dropdown = true,        -- dropdown and color selections
		sound_menuOpen = true,        -- menus opening
		sound_menuClose = true,       -- menus closing
		sound_window = true,          -- minimize, restore and maximize
		sound_notify = true,          -- notifications
		sound_save = true,            -- settings saved
		sound_error = true,           -- error notifications
		sound_startup = true,         -- initial client startup
		sound_reveal = true,          -- logo reveal
		sound_complete = true,        -- loading complete
	}
end

local SAVE_KEYS = {
	"espEnabled", "espPlayers", "espBots", "boxStyle", "showName", "showDistance", "showHealthBar", "showHealthPercent",
	"teamColors", "espColor", "maxDistance",
	"espSkeleton", "espArrows", "espItems", "crosshairEnabled", "crosshairSize", "hitMarkersEnabled", "killFeedEnabled",
	"aimbotEnabled", "aimPlayers", "aimBots", "aimKey", "aimToggle", "aimPart", "aimPriority", "aimTeamCheck", "aimWallCheck",
	"aimShowFov", "aimHighlight", "aimFov", "aimSmoothness", "aimMaxDistance", "aimLead", "aimLeadMs",
	"triggerEnabled", "triggerKey", "triggerFov", "triggerRange", "triggerDelay", "triggerCooldown", "triggerLos",
	"triggerPlayers", "triggerBurst", "triggerBurstPause",
	"tracersEnabled", "tracerStart", "tracerThickness", "tracerMaxRangeOnly", "tracerFade",
	"tracerColor", "tracersOff",
	"highlightsEnabled", "highlightColor", "highlightTransparency", "highlightOutline",
	"nameTagsEnabled", "nameTagDistance", "nameTagScale",
	"worldFullbright", "worldClockEnabled", "worldClockTime", "worldFovEnabled", "worldFov",
	"worldFogEnabled", "worldFogStart", "worldFogEnd",
	"moveWalkEnabled", "moveWalkSpeed", "moveJumpEnabled", "moveJumpPower", "moveNoclip",
	"infAmmo", "infAmmoSync",
	"uiScale", "animations", "theme", "startMinimized", "welcomeToast", "navCollapsed",
	"soundEnabled", "soundVolume", "sound_click", "sound_tab", "sound_toggleOn", "sound_toggleOff",
	"sound_dropdown", "sound_menuOpen", "sound_menuClose", "sound_window",
	"sound_notify", "sound_save", "sound_error", "sound_startup", "sound_reveal", "sound_complete",
	"binds",
	"hitboxVisual", "hitboxWidth", "hitboxHeight", "hitboxDepth", "hitboxPreset", "hitboxColor",
	"hitboxTransparency", "hitboxOutline", "hitboxOutlineColor", "hitboxOutlineWidth",
	"hitboxShowNames", "hitboxShowOriginal", "hitboxShowAdjusted",
}

local BOOL_KEYS = {}
for _, key in ipairs({
	"espEnabled", "espPlayers", "espBots", "showName", "showDistance", "showHealthBar", "showHealthPercent", "teamColors",
	"aimbotEnabled", "aimPlayers", "aimBots", "aimToggle", "aimTeamCheck", "aimWallCheck", "aimShowFov", "aimHighlight",
	"triggerEnabled", "triggerLos", "triggerPlayers",
	"tracersEnabled", "tracerMaxRangeOnly", "tracerFade",
	"highlightsEnabled", "highlightOutline", "nameTagsEnabled", "nameTagDistance", "animations",
	"worldFullbright", "worldClockEnabled", "worldFovEnabled", "worldFogEnabled", "infAmmo", "infAmmoSync", "startMinimized", "welcomeToast",
	"espSkeleton", "espArrows", "espItems", "crosshairEnabled", "hitMarkersEnabled", "killFeedEnabled", "aimLead",
	"moveWalkEnabled", "moveJumpEnabled", "moveNoclip",
	"soundEnabled", "sound_click", "sound_tab", "sound_toggleOn", "sound_toggleOff",
	"sound_dropdown", "sound_menuOpen", "sound_menuClose", "sound_window",
	"sound_notify", "sound_save", "sound_error", "sound_startup", "sound_reveal", "sound_complete",
	"hitboxVisual", "hitboxOutline", "hitboxShowNames", "hitboxShowOriginal", "hitboxShowAdjusted",
}) do
	BOOL_KEYS[key] = true
end

local RANGE_KEYS = {
	maxDistance = { 100, 3000 },
	aimFov = { 40, 600 },
	aimSmoothness = { 0, 95 },
	aimMaxDistance = { 50, MAX_DISTANCE_LIMIT },
	triggerFov = { 20, 400 },
	triggerRange = { 50, 1000 },
	triggerDelay = { 0, 1000 },
	triggerCooldown = { 50, 1000 },
	tracerThickness = { 1, 6 },
	highlightTransparency = { 0, 90 },
	nameTagScale = { 50, 150 },
	uiScale = { 70, 130 },
	worldClockTime = { 0, 24 },
	worldFov = { 60, 120 },
	worldFogStart = { 0, 1000 },
	worldFogEnd = { 100, 5000 },
	crosshairSize = { 4, 24 },
	aimLeadMs = { 0, 300 },
	triggerBurst = { 1, 5 },
	triggerBurstPause = { 0, 1000 },
	moveWalkSpeed = { 8, 200 },
	moveJumpPower = { 50, 300 },
	soundVolume = { 0, 100 },
	-- A third number is the rounding step (hitbox sizes move in 0.5 stud steps).
	hitboxWidth = { 1, 16, 0.5 },
	hitboxHeight = { 1, 16, 0.5 },
	hitboxDepth = { 1, 16, 0.5 },
	hitboxTransparency = { 0, 90 },
	hitboxOutlineWidth = { 1, 4 },
}

local COLOR_KEYS = { espColor = true, tracerColor = true, highlightColor = true, hitboxColor = true, hitboxOutlineColor = true }

local ENUM_KEYS = {
	boxStyle = { "Full", "Corners", "None" },
	aimKey = { "Mouse2", "E", "Q", "LeftAlt" },
	aimPart = { "Head", "Torso" },
	aimPriority = { "Crosshair", "Distance", "Health" },
	triggerKey = { "None", "F", "G", "T", "LeftAlt" },
	tracerStart = { "Center", "Bottom", "BottomLeft" },
	hitboxPreset = HITBOX_PRESET_IDS,
	theme = THEME_ORDER,
}

local state = defaultState()

local function serializeState()
	local lines = { "xtraa=" .. CONFIG.Version }
	for _, key in ipairs(SAVE_KEYS) do
		local value = state[key]
		if key == "binds" then
			-- Shortcuts: "action:Key,action:Key" (actions sorted, empty shortcuts left out).
			local actionIds = {}
			if type(value) == "table" then
				for actionId, keyName in pairs(value) do
					if type(actionId) == "string" and type(keyName) == "string" and keyName ~= "" then
						table.insert(actionIds, actionId)
					end
				end
			end
			table.sort(actionIds)
			local pairsOut = {}
			for _, actionId in ipairs(actionIds) do
				table.insert(pairsOut, actionId .. ":" .. value[actionId])
			end
			table.insert(lines, "binds=" .. table.concat(pairsOut, ","))
		elseif type(value) == "table" then
			local ids = {}
			for id, off in pairs(value) do
				if off then
					table.insert(ids, tostring(id))
				end
			end
			table.sort(ids)
			table.insert(lines, key .. "=" .. table.concat(ids, ","))
		else
			table.insert(lines, key .. "=" .. tostring(value))
		end
	end
	return table.concat(lines, "\n")
end

local function parseState(text)
	local result = defaultState()
	if type(text) ~= "string" then
		return result
	end

	local swatchSet = {}
	for _, swatch in ipairs(SWATCHES) do
		swatchSet[swatch.Hex] = true
	end
	local enumSets = {}
	for key, list in pairs(ENUM_KEYS) do
		local set = {}
		for _, option in ipairs(list) do
			set[option] = true
		end
		enumSets[key] = set
	end

	for line in string.gmatch(text, "[^\r\n]+") do
		local key, value = string.match(line, "^([%w_]+)=(.*)$")
		if key then
			if BOOL_KEYS[key] then
				if value == "true" then
					result[key] = true
				elseif value == "false" then
					result[key] = false
				end
			elseif RANGE_KEYS[key] then
				local number = tonumber(value)
				if number then
					local bounds = RANGE_KEYS[key]
					local step = bounds[3] or 1
					result[key] = math.clamp(math.floor(number / step + 0.5) * step, bounds[1], bounds[2])
				end
			elseif COLOR_KEYS[key] then
				local upper = string.upper(value)
				if swatchSet[upper] then
					result[key] = upper
				end
			elseif ENUM_KEYS[key] then
				if enumSets[key][value] then
					result[key] = value
				end
			elseif key == "tracersOff" then
				local off = {}
				for idText in string.gmatch(value, "%d+") do
					off[tonumber(idText)] = true
				end
				result.tracersOff = off
			elseif key == "navCollapsed" then
				local kept = {}
				for name in string.gmatch(string.upper(value), "%u+") do
					if name == "MAIN" or name == "COMBAT" or name == "VISUALS" or name == "UTILITIES" or name == "OTHER" then
						table.insert(kept, name)
					end
				end
				result.navCollapsed = table.concat(kept, ",")
			elseif key == "binds" then
				-- A binds line replaces the defaults, so clearing every shortcut stays cleared.
				local parsed = {}
				for actionId, keyName in string.gmatch(value, "([%w_]+):([%w_]+)") do
					if #actionId <= 32 and #keyName <= 24 and parsed[actionId] == nil then
						parsed[actionId] = keyName
					end
				end
				result.binds = parsed
			end
		end
	end
	return result
end

local function readSavedText()
	if type(isfile) == "function" and type(readfile) == "function" then
		local ok, exists = pcall(isfile, CONFIG.ConfigFile)
		if ok and exists then
			local readOk, data = pcall(readfile, CONFIG.ConfigFile)
			if readOk and type(data) == "string" then
				return data
			end
		end
	end
	if type(sharedEnv.XTRAA_Config) == "string" then
		return sharedEnv.XTRAA_Config
	end
	if type(shared) == "table" and type(shared.XTRAA_Config) == "string" then
		return shared.XTRAA_Config
	end
	return nil
end

local function writeSavedText(data)
	sharedEnv.XTRAA_Config = data
	if type(shared) == "table" then
		shared.XTRAA_Config = data
	end
	if type(writefile) == "function" then
		local ok = pcall(writefile, CONFIG.ConfigFile, data)
		return ok and true or false
	end
	return false
end

do
	local savedText = readSavedText()
	if savedText then
		state = parseState(savedText)
	end
end

-- ============================================================================
-- Connections, runtime flags and small helpers
-- ============================================================================
local connections = {}
local destroyed = false
local loaded = false
local loadingActive = true
local guiVisible = true
local minimized = false
local currentHeight = H
local effectiveScale = 1
local windowOffset = Vector2.new(0, 0)
local currentTab = nil
local dirty = false
local lastSaveMessage = nil

local api = {}

local function track(connection)
	table.insert(connections, connection)
	return connection
end

local propertyWarnings = {}
local buildCounter = 0
local building = true
local function new(className, parent, properties)
	local object = Instance.new(className)
	if properties then
		for property, value in pairs(properties) do
			local setOk, problem = pcall(function()
				object[property] = value
			end)
			if not setOk then
				-- Never let one unsupported property stop the whole interface from building.
				local warnKey = className .. "." .. property
				if not propertyWarnings[warnKey] then
					propertyWarnings[warnKey] = true
					pcall(warn, "[XTRAA] Skipped unsupported property " .. warnKey .. ": " .. tostring(problem))
					recordIssue("warning", "Interface", "A window control setting was skipped", warnKey .. ": " .. tostring(problem), "Your executor does not support this control property. The rest of the window keeps working.")
				end
			end
		end
	end
	if parent ~= nil then
		object.Parent = parent
	end
	if building then
		-- Spread the first interface build over several frames so the client stays responsive
		-- and the loading screen can draw while the window is assembled. If this executor
		-- does not allow a yield here, build the rest in one go instead of failing.
		buildCounter = buildCounter + 1
		if buildCounter >= 40 then
			buildCounter = 0
			if not pcall(task.wait) then
				building = false
			end
		end
	end
	return object
end

local function addCorner(parent, radius)
	return new("UICorner", parent, { CornerRadius = UDim.new(0, radius) })
end

local function addStroke(parent, color, transparency, thickness)
	return new("UIStroke", parent, {
		Color = color or P.Border,
		Thickness = thickness or 1,
		Transparency = transparency or 0.9,
	})
end

local function colorPair(colorA, colorB)
	return ColorSequence.new(colorA, colorB)
end

local function animate(instance, duration, properties, style, direction)
	if duration <= 0 or not state.animations then
		for property, value in pairs(properties) do
			pcall(function()
				instance[property] = value
			end)
		end
		return nil
	end
	local info = TweenInfo.new(
		duration,
		style or Enum.EasingStyle.Quad,
		direction or Enum.EasingDirection.Out
	)
	local createOk, tween = pcall(function()
		return TweenService:Create(instance, info, properties)
	end)
	if createOk and tween then
		tween:Play()
		return tween
	end
	-- If the tween cannot be created, snap to the end value instead of stopping.
	for property, value in pairs(properties) do
		pcall(function()
			instance[property] = value
		end)
	end
	return nil
end

local function mixColor(a, b, t)
	return Color3.fromRGB(
		math.floor(a.R * 255 + (b.R - a.R) * 255 * t + 0.5),
		math.floor(a.G * 255 + (b.G - a.G) * 255 * t + 0.5),
		math.floor(a.B * 255 + (b.B - a.B) * 255 * t + 0.5)
	)
end

local function formatDistance(distance)
	if distance == math.huge or distance ~= distance then
		return "-- studs"
	end
	return tostring(math.floor(distance + 0.5)) .. " studs"
end

local function formatUptime(seconds)
	seconds = math.max(0, math.floor(seconds))
	local hours = math.floor(seconds / 3600)
	local minutes = math.floor((seconds % 3600) / 60)
	local secs = seconds % 60
	return string.format("%02d:%02d:%02d", hours, minutes, secs)
end

local function keyLabel(keyCode)
	local ok, name = pcall(function()
		return keyCode.Name
	end)
	if not ok or not name then
		return "Right Shift"
	end
	return (string.gsub(tostring(name), "(%l)(%u)", "%1 %2"))
end

-- ============================================================================
-- Forward declarations (filled in below; used by control callbacks)
-- ============================================================================
local setState
local selectTab
local markDirty
local saveSettings
local resetSettings
local applyStateToUi
local refreshStatusUi
local refreshPreview
local refreshTracerPreview
local refreshThemeButtons
local refreshNav
local refreshSaveStatus
local updateLayout
local refreshPlayerLists
local destroy
local enableAllVisuals
local applyTheme
-- V2 runtime: window maximise, world tweaks, player inspector and session info live on this table
local V2 = {}
V2.hexColors = {}

-- Hex colours come from a small fixed set of palettes, so each string is parsed once.
local function hexColor(hex)
	local cached = V2.hexColors[hex]
	if cached then
		return cached
	end
	local color = Color3.fromRGB(
		tonumber(string.sub(hex, 1, 2), 16) or 0,
		tonumber(string.sub(hex, 3, 4), 16) or 0,
		tonumber(string.sub(hex, 5, 6), 16) or 0
	)
	V2.hexColors[hex] = color
	return color
end

-- ============================================================================
-- Error log: errors and warnings in plain language (the Error Logs page reads this)
-- ============================================================================
V2.errorLog = (function()
	local entries = {}
	local MAX_ENTRIES = 80
	local nextId = 0
	local listeners = {}
	local log = { entries = entries, max = MAX_ENTRIES }

	local function dateText(format)
		local ok, value = pcall(function()
			return os.date(format)
		end)
		if ok and type(value) == "string" and value ~= "" then
			return value
		end
		return nil
	end

	local function nowSeconds()
		local ok, value = pcall(function()
			return os.time()
		end)
		if ok and type(value) == "number" then
			return value
		end
		return 0
	end

	local function changed()
		for _, fn in ipairs(listeners) do
			pcall(fn)
		end
	end

	-- add(issue) takes { level, category, title, detail, hint }. The newest entry sits at
	-- index 1. The same message repeated right after the last entry bumps a counter.
	function log.add(issue)
		if type(issue) ~= "table" then
			return nil
		end
		local level = issue.level == "warning" and "warning" or "error"
		local entry = {
			level = level,
			category = tostring(issue.category or "General"),
			title = tostring(issue.title or "Something went wrong"),
			detail = issue.detail ~= nil and tostring(issue.detail) or "",
			hint = issue.hint ~= nil and tostring(issue.hint) or "",
			at = nowSeconds(),
			stamp = dateText("%H:%M:%S") or "--:--:--",
			date = dateText("%Y-%m-%d %H:%M:%S") or "--",
			count = 1,
		}
		local previous = entries[1]
		if previous and previous.level == entry.level and previous.category == entry.category
			and previous.title == entry.title and previous.detail == entry.detail then
			previous.count = previous.count + 1
			previous.stamp = entry.stamp
			previous.date = entry.date
			previous.at = entry.at
			changed()
			return previous
		end
		nextId = nextId + 1
		entry.id = nextId
		table.insert(entries, 1, entry)
		while #entries > MAX_ENTRIES do
			table.remove(entries)
		end
		changed()
		return entry
	end

	function log.clear()
		if #entries == 0 then
			return
		end
		for index = #entries, 1, -1 do
			entries[index] = nil
		end
		changed()
	end

	function log.subscribe(fn)
		if type(fn) == "function" then
			table.insert(listeners, fn)
		end
	end

	function log.entryText(entry)
		local lines = {
			"[" .. tostring(entry.date) .. "] " .. string.upper(entry.level) .. "  " .. tostring(entry.category) .. "  -  " .. tostring(entry.title),
		}
		if entry.count and entry.count > 1 then
			table.insert(lines, "  Seen: " .. tostring(entry.count) .. " times")
		end
		if entry.detail ~= "" then
			table.insert(lines, "  Details: " .. tostring(entry.detail))
		end
		if entry.hint ~= "" then
			table.insert(lines, "  What it means: " .. tostring(entry.hint))
		end
		return table.concat(lines, "\n")
	end

	function log.reportText(list)
		local source = list or entries
		local errors, warnings = 0, 0
		for _, entry in ipairs(source) do
			if entry.level == "warning" then
				warnings = warnings + 1
			else
				errors = errors + 1
			end
		end
		local lines = {
			CONFIG.Name .. " " .. CONFIG.Tag .. " v" .. CONFIG.Version .. " - Error Log",
			"Saved: " .. (dateText("%Y-%m-%d %H:%M:%S") or "--"),
			tostring(#source) .. " entries: " .. tostring(errors) .. " errors, " .. tostring(warnings) .. " warnings",
			"",
		}
		-- Oldest first, so the report reads in time order.
		for index = #source, 1, -1 do
			local entry = source[index]
			table.insert(lines, log.entryText(entry))
			table.insert(lines, "")
		end
		return table.concat(lines, "\n")
	end

	function log.counts()
		local errors, warnings = 0, 0
		for _, entry in ipairs(entries) do
			if entry.level == "warning" then
				warnings = warnings + 1
			else
				errors = errors + 1
			end
		end
		return errors, warnings
	end

	-- Export: write XTRAA_ErrorLog.txt (when file access exists) and copy the report.
	function log.export()
		local text = log.reportText()
		local fileName = "XTRAA_ErrorLog.txt"
		local wrote = false
		if type(writefile) == "function" then
			wrote = pcall(writefile, fileName, text) and true or false
		end
		local copied = false
		if type(setclipboard) == "function" then
			copied = pcall(setclipboard, text) and true or false
		end
		return wrote, copied, fileName
	end

	-- Take over the early feed: anything logged before V2 existed lands here now.
	ISSUE_BOOT.sink = log.add
	for _, item in ipairs(ISSUE_BOOT.entries) do
		log.add(item)
	end
	ISSUE_BOOT.entries = {}

	return log
end)()

-- ============================================================================
-- Theme system
-- ============================================================================
local accentBinds = {}
local accent2Binds = {}
local accentGradients = {}
local themeRefreshers = {}
local allToggles = {}
local tracerRowToggles = {}

local theme = {
	Name = "Christmas",
	Accent = Color3.fromRGB(226, 58, 78),
	Accent2 = Color3.fromRGB(125, 211, 252),
	AccentDark = Color3.fromRGB(112, 26, 40),
	AccentSoft = Color3.fromRGB(255, 160, 172),
	AccentHover = Color3.fromRGB(238, 92, 110),
}

local function bindAccent(instance, property)
	table.insert(accentBinds, { instance = instance, property = property })
	instance[property] = theme.Accent
	return instance
end

local function bindAccent2(instance, property)
	table.insert(accent2Binds, { instance = instance, property = property })
	instance[property] = theme.Accent2
	return instance
end

local function addGradient(instance, kind, rotation)
	local gradient = new("UIGradient", instance, {
		Color = colorPair(theme.Accent, theme.Accent2),
		Rotation = rotation or 0,
	})
	table.insert(accentGradients, { gradient = gradient, kind = kind or "duo" })
	return gradient
end

local function bindIcon(parts, two)
	for _, part in ipairs(parts) do
		if two then
			bindAccent2(part.object, part.property)
		else
			bindAccent(part.object, part.property)
		end
	end
end

applyTheme = function()
	local definition = THEMES[state.theme] or THEMES.Christmas
	theme.Name = definition.Name
	theme.Accent = hexColor(definition.Accent)
	theme.Accent2 = hexColor(definition.Accent2)
	theme.AccentDark = mixColor(theme.Accent, Color3.fromRGB(12, 12, 18), 0.45)
	theme.AccentSoft = mixColor(theme.Accent, Color3.fromRGB(255, 255, 255), 0.35)
	theme.AccentHover = mixColor(theme.Accent, Color3.fromRGB(255, 255, 255), 0.16)

	for _, binding in ipairs(accentBinds) do
		binding.instance[binding.property] = theme.Accent
	end
	for _, binding in ipairs(accent2Binds) do
		binding.instance[binding.property] = theme.Accent2
	end
	for _, toggle in ipairs(allToggles) do
		toggle.Track.BackgroundColor3 = toggle.Value and theme.Accent or P.TrackOff
	end
	for _, toggle in ipairs(tracerRowToggles) do
		toggle.Track.BackgroundColor3 = toggle.Value and theme.Accent or P.TrackOff
	end
	for _, entry in ipairs(accentGradients) do
		local gradient = entry.gradient
		if entry.kind == "dark" then
			gradient.Color = colorPair(theme.Accent, theme.AccentDark)
		elseif entry.kind == "hero" then
			gradient.Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, mixColor(theme.Accent, Color3.fromRGB(10, 12, 18), 0.52)),
				ColorSequenceKeypoint.new(0.55, Color3.fromRGB(11, 14, 20)),
				ColorSequenceKeypoint.new(1, mixColor(theme.Accent2, Color3.fromRGB(10, 13, 20), 0.6)),
			})
		else
			gradient.Color = colorPair(theme.Accent, theme.Accent2)
		end
	end
	for _, refresher in ipairs(themeRefreshers) do
		refresher()
	end
end

-- ============================================================================
-- ScreenGui and parent selection (gethui, then protectors, then CoreGui, then PlayerGui)
-- ============================================================================
local screenGui = new("ScreenGui", nil, {
	Name = "XTRAA_UI",
	ResetOnSpawn = false,
	IgnoreGuiInset = true,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
	DisplayOrder = 9999,
	Enabled = true,
})

local function parentScreenGui(gui)
	-- Xeno provides gethui(). Use it first so the GUI stays out of PlayerGui.
	if type(gethui) == "function" then
		local ok, hidden = pcall(gethui)
		if ok and typeof(hidden) == "Instance" then
			local parentOk = pcall(function()
				gui.Parent = hidden
			end)
			if parentOk then
				return hidden
			end
		end
	end

	-- Fallback for executors without gethui(): PlayerGui still keeps the GUI above the game UI.
	if player then
		local playerGuiOk, playerGui = pcall(function()
			return player:WaitForChild("PlayerGui", 10)
		end)
		if playerGuiOk and playerGui then
			local parentOk = pcall(function()
				gui.Parent = playerGui
			end)
			if parentOk then
				return playerGui
			end
		end
	end

	-- Older executors may provide a GUI protector instead.
	if type(protectgui) == "function" then
		pcall(protectgui, gui)
	end
	if type(syn) == "table" then
		local protector = syn.protect_gui or syn.protectgui
		if type(protector) == "function" then
			pcall(protector, gui)
		end
	end
	if gui.Parent ~= nil then
		return gui.Parent
	end

	local coreOk, coreGui = pcall(function()
		return game:GetService("CoreGui")
	end)
	if coreOk and coreGui then
		local parentOk = pcall(function()
			gui.Parent = coreGui
		end)
		if parentOk then
			return coreGui
		end
	end

	return nil
end

local guiParent = parentScreenGui(screenGui)
if not guiParent then
	screenGui:Destroy()
	error("[XTRAA] Could not find a place to put the GUI.")
end

-- Remove stale XTRAA GUIs (and an old error report) left behind by an older or failed run.
-- The error report may sit in PlayerGui while the window sits in the executor container.
pcall(function()
	local places = { guiParent }
	pcall(function()
		local playerGui = player and player:FindFirstChild("PlayerGui")
		if playerGui and playerGui ~= guiParent then
			table.insert(places, playerGui)
		end
	end)
	for _, place in ipairs(places) do
		for _, child in ipairs(place:GetChildren()) do
			if child ~= screenGui and (child.Name == "XTRAA_UI" or child.Name == "XTRAA_Error") then
				child:Destroy()
			end
		end
	end
end)

-- ============================================================================
-- Small visual helpers
-- ============================================================================
local function frame(parent, name, x, y, width, height, color, radius, transparency, zindex)
	local object = new("Frame", parent, {
		Name = name,
		BackgroundColor3 = color or P.Card,
		BackgroundTransparency = transparency or 0,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(width, height),
		Active = false,
	})
	if radius and radius > 0 then
		addCorner(object, radius)
	end
	if zindex then
		object.ZIndex = zindex
	end
	return object
end

local function label(parent, name, value, x, y, width, height, textSize, color, bold, align)
	return new("TextLabel", parent, {
		Name = name,
		Text = value,
		Font = bold and FONT_BOLD or FONT_REGULAR,
		TextSize = textSize,
		TextColor3 = color or P.Text,
		TextXAlignment = align or LEFT,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(width, height),
		Active = false,
	})
end

local function divider(parent, name, x, y, width, transparency)
	return frame(parent, name, x, y, width, 1, P.Border, 0, transparency or 0.93)
end

-- Shared tooltip: one floating label that follows the hovered control.
do
	local tooltip = frame(screenGui, "Tooltip", 0, 0, 120, 20, P.Toast, 6, 0, 60)
	tooltip.Visible = false
	tooltip.Active = false
	addStroke(tooltip, P.Border, 0.78)
	local tooltipText = label(tooltip, "Text", "", 0, 0, 120, 20, 10, P.Text, true, CENTER)
	tooltipText.TextTruncate = Enum.TextTruncate.AtEnd

	local function hideTooltip()
		if tooltip.Visible then
			tooltip.Visible = false
		end
	end

	V2.hideTooltip = hideTooltip
	V2.attachTooltip = function(target, textOrFn, below)
		target.MouseEnter:Connect(function()
			if destroyed then
				return
			end
			local text = type(textOrFn) == "function" and textOrFn() or tostring(textOrFn or "")
			if text == "" then
				return
			end
			local width = math.ceil(#text * 6.4) + 18
			local pos = target.AbsolutePosition
			local size = target.AbsoluteSize
			local screen = screenGui.AbsoluteSize
			tooltipText.Text = text
			tooltip.Size = UDim2.fromOffset(width, 20)
			tooltipText.Size = UDim2.fromOffset(width - 8, 20)
			local cx = pos.X + size.X * 0.5
			local half = width * 0.5
			local minX = half + 6
			local maxX = screen.X - half - 6
			if maxX >= minX then
				cx = math.clamp(cx, minX, maxX)
			end
			if below then
				tooltip.AnchorPoint = Vector2.new(0.5, 0)
				tooltip.Position = UDim2.fromOffset(math.floor(cx), math.floor(pos.Y + size.Y + 6))
			else
				tooltip.AnchorPoint = Vector2.new(0.5, 1)
				tooltip.Position = UDim2.fromOffset(math.floor(cx), math.floor(pos.Y - 6))
			end
			tooltip.Visible = true
		end)
		target.MouseLeave:Connect(hideTooltip)
		target.MouseButton1Down:Connect(hideTooltip)
	end
end
-- ============================================================================
-- Full-screen visualization layers (behind the window)
-- ============================================================================
local tracerLayer = new("Frame", screenGui, {
	Name = "TracerLayer",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.fromScale(1, 1),
	Active = false,
})
local espLayer = new("Frame", screenGui, {
	Name = "ESPLayer",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.fromScale(1, 1),
	Active = false,
})
-- Hitbox Editor overlay: original and adjusted boundaries, drawn under the window.
V2.hitboxLayer = new("Frame", screenGui, {
	Name = "HitboxLayer",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.fromScale(1, 1),
	Active = false,
})
-- Aimbot FOV circle: a ring centered on the viewport, drawn under the XTRAA window.
V2.aimLayer = new("Frame", screenGui, {
	Name = "AimLayer",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.fromScale(1, 1),
	Active = false,
})
V2.aimCircle = new("Frame", V2.aimLayer, {
	Name = "AimFovCircle",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(1, 1),
	Visible = false,
	Active = false,
})
new("UICorner", V2.aimCircle, { CornerRadius = UDim.new(0.5, 0) })
V2.aimCircleStroke = new("UIStroke", V2.aimCircle, {
	Color = P.Ice,
	Thickness = 1.5,
	Transparency = 0.25,
})
bindAccent2(V2.aimCircleStroke, "Color")
-- Aim target highlight: box, corner brackets and tag over the player the aimbot is locked on.
V2.aimTargetBox = new("Frame", V2.aimLayer, {
	Name = "AimTargetBox",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.fromOffset(1, 1),
	Visible = false,
	Active = false,
})
new("UICorner", V2.aimTargetBox, { CornerRadius = UDim.new(0, 5) })
V2.aimTargetStroke = new("UIStroke", V2.aimTargetBox, {
	Color = P.Ice,
	Thickness = 2,
	Transparency = 0.05,
})
bindAccent2(V2.aimTargetStroke, "Color")
V2.aimTargetCorners = {}
do
	local cornerSize = 14
	for index = 1, 4 do
		local right = index == 2 or index == 4
		local bottom = index == 3 or index == 4
		local corner = new("Frame", V2.aimLayer, {
			Name = "AimTargetCorner" .. index,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(cornerSize, cornerSize),
			Visible = false,
			Active = false,
		})
		local horizontal = new("Frame", corner, {
			BackgroundColor3 = P.White,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, bottom and (cornerSize - 2) or 0),
			Size = UDim2.fromOffset(cornerSize, 2),
			Active = false,
		})
		local vertical = new("Frame", corner, {
			BackgroundColor3 = P.White,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(right and (cornerSize - 2) or 0, 0),
			Size = UDim2.fromOffset(2, cornerSize),
			Active = false,
		})
		bindAccent2(horizontal, "BackgroundColor3")
		bindAccent2(vertical, "BackgroundColor3")
		V2.aimTargetCorners[index] = { frame = corner, right = right, bottom = bottom }
	end
end
V2.aimTargetTag = new("TextLabel", V2.aimLayer, {
	Name = "AimTargetTag",
	Text = "TARGET",
	Font = FONT_BOLD,
	TextSize = 9,
	TextColor3 = P.White,
	TextXAlignment = CENTER,
	BackgroundColor3 = P.Crimson,
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.fromOffset(62, 16),
	Visible = false,
	Active = false,
	ZIndex = 2,
})
addCorner(V2.aimTargetTag, 8)
bindAccent(V2.aimTargetTag, "BackgroundColor3")
-- Trigger Bot indicator: a status pill and the target-area ring, drawn under the
-- XTRAA window so they stay on screen while the window is hidden.
V2.triggerCircle = new("Frame", V2.aimLayer, {
	Name = "TriggerAreaCircle",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(1, 1),
	Visible = false,
	Active = false,
	ZIndex = 3,
})
new("UICorner", V2.triggerCircle, { CornerRadius = UDim.new(0.5, 0) })
V2.triggerCircleStroke = new("UIStroke", V2.triggerCircle, {
	Color = P.Gold,
	Thickness = 1.4,
	Transparency = 0.35,
})
V2.triggerIndicator = new("Frame", V2.aimLayer, {
	Name = "TriggerIndicator",
	BackgroundColor3 = Color3.fromRGB(10, 13, 20),
	BackgroundTransparency = 0.1,
	BorderSizePixel = 0,
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 10),
	Size = UDim2.fromOffset(188, 28),
	Visible = false,
	Active = false,
	ZIndex = 4,
})
addCorner(V2.triggerIndicator, 14)
V2.triggerIndicatorStroke = addStroke(V2.triggerIndicator, P.Muted, 0.35, 1.3)
V2.triggerIndicatorDot = frame(V2.triggerIndicator, "Dot", 12, 9, 10, 10, P.Muted, 5)
V2.triggerIndicatorText = label(V2.triggerIndicator, "Text", "Trigger: Off", 30, 0, 148, 28, 10, P.Text, true)
-- Extras layer: skeleton lines, off-screen arrows, item boxes, crosshair, hit markers
-- and the kill feed. Drawn under the XTRAA window like the other overlays.
V2.extrasLayer = new("Frame", screenGui, {
	Name = "ExtrasLayer",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.fromScale(1, 1),
	Active = false,
})

-- ============================================================================
-- Sound effects: optional interface sounds from built-in Roblox sound files.
-- One Sound instance per effect; global and per-sound rate limits stop overlaps.
-- ============================================================================
V2.sounds = (function()
	local soundDefs = {
		{ key = "click", title = "Button Click", stateKey = "sound_click", id = "rbxasset://sounds/button.wav", speed = 1.35, volume = 0.5 },
		{ key = "tab", title = "Tab Switch", stateKey = "sound_tab", id = "rbxasset://sounds/clickfast.wav", speed = 1.15, volume = 0.38 },
		{ key = "toggleOn", title = "Toggle On", stateKey = "sound_toggleOn", id = "rbxasset://sounds/switch.wav", speed = 1.2, volume = 0.5 },
		{ key = "toggleOff", title = "Toggle Off", stateKey = "sound_toggleOff", id = "rbxasset://sounds/switch3.wav", speed = 0.95, volume = 0.42 },
		{ key = "dropdown", title = "Dropdown Select", stateKey = "sound_dropdown", id = "rbxasset://sounds/snap.wav", speed = 1.65, volume = 0.3 },
		{ key = "menuOpen", title = "Menu Open", stateKey = "sound_menuOpen", id = "rbxasset://sounds/action_jump.mp3", speed = 1.2, volume = 0.34 },
		{ key = "menuClose", title = "Menu Close", stateKey = "sound_menuClose", id = "rbxasset://sounds/action_jump_land.mp3", speed = 1.1, volume = 0.34 },
		{ key = "window", title = "Minimize & Restore", stateKey = "sound_window", id = "rbxasset://sounds/unsheath.wav", speed = 1.7, volume = 0.3 },
		{ key = "notify", title = "Notification", stateKey = "sound_notify", id = "rbxasset://sounds/electronicpingshort.wav", speed = 1.05, volume = 0.42 },
		{ key = "save", title = "Settings Saved", stateKey = "sound_save", id = "rbxasset://sounds/electronicpingshort.wav", speed = 1.45, volume = 0.38 },
		{ key = "error", title = "Error", stateKey = "sound_error", id = "rbxasset://sounds/hit.wav", speed = 0.8, volume = 0.42 },
		{ key = "startup", title = "Client Startup", stateKey = "sound_startup", id = "rbxasset://sounds/electronicpingshort.wav", speed = 0.85, volume = 0.4 },
		{ key = "reveal", title = "Logo Reveal", stateKey = "sound_reveal", id = "rbxasset://sounds/swoosh.wav", speed = 1.55, volume = 0.26 },
		{ key = "complete", title = "Loading Complete", stateKey = "sound_complete", id = "rbxasset://sounds/electronicpingshort.wav", speed = 1.25, volume = 0.36 },
	}
	local byKey = {}
	for _, def in ipairs(soundDefs) do
		byKey[def.key] = def
	end
	local instances = {}
	local lastPlayed = {}
	local REPEAT_GAP = 0.09    -- shortest gap before the same cue plays again
	local loadingCues = { startup = true, reveal = true, complete = true }
	local parent = screenGui

	local okService, service = pcall(function()
		return game:GetService("SoundService")
	end)
	if okService and service then
		parent = service
	end

	local function ensure(def)
		if instances[def.key] then
			return instances[def.key]
		end
		if destroyed then
			return nil
		end
		local sound
		local ok = pcall(function()
			sound = Instance.new("Sound")
			sound.Name = "XTRAA_Sound_" .. def.key
			sound.SoundId = def.id
			sound.Looped = false
			sound.PlaybackSpeed = def.speed
			sound.Volume = 0
			sound.Parent = parent
		end)
		if not ok or not sound then
			return nil
		end
		instances[def.key] = sound
		return sound
	end

	local function play(key, options)
		if destroyed then
			return false
		end
		local def = byKey[key]
		if not def then
			return false
		end
		local opts = type(options) == "table" and options or nil
		local preview = opts ~= nil and opts.preview == true
		if not preview then
			if not loaded and not loadingCues[key] then
				return false
			end
			if state.soundEnabled ~= true or state[def.stateKey] == false then
				return false
			end
		end
		local masterVolume = (tonumber(state.soundVolume) or 60) / 100
		if masterVolume <= 0 then
			return false
		end
		local now = os.clock()
		if lastPlayed[key] and now - lastPlayed[key] < REPEAT_GAP then
			return false
		end
		local sound = ensure(def)
		if not sound then
			return false
		end
		local speedMul = opts ~= nil and tonumber(opts.speed) or nil
		local ok = pcall(function()
			-- Single voice: stop every other effect so two sounds never overlap.
			for otherKey, other in pairs(instances) do
				if otherKey ~= key and other.IsPlaying then
					other:Stop()
				end
			end
			if sound.IsPlaying then
				sound:Stop()
			end
			sound.TimePosition = 0
			sound.PlaybackSpeed = def.speed * (speedMul or 1)
			sound.Volume = math.clamp(def.volume * masterVolume, 0, 1)
			sound:Play()
		end)
		if not ok then
			return false
		end
		lastPlayed[key] = now
		return true
	end

	local function destroyAll()
		for key, sound in pairs(instances) do
			pcall(function()
				sound:Stop()
				sound:Destroy()
			end)
			instances[key] = nil
		end
	end

	return {
		defs = soundDefs,
		play = play,
		destroy = function()
			destroyAll()
			lastPlayed = {}
		end,
	}
end)()

-- ============================================================================
-- Frame-built icons (no image assets)
-- ============================================================================
local function makeIcon(parent, kind, x, y, size, color, name)
	color = color or P.Icon
	local s = size
	local root = new("Frame", parent, {
		Name = name or ("Icon_" .. tostring(kind)),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(s, s),
		Active = false,
	})
	local parts = {}

	local function addPart(px, py, pw, ph, radius, tint)
		local part = new("Frame", root, {
			BackgroundColor3 = tint or color,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(px, py),
			Size = UDim2.fromOffset(pw, ph),
			Active = false,
		})
		if radius and radius > 0 then
			addCorner(part, radius)
		end
		table.insert(parts, { object = part, property = "BackgroundColor3" })
		return part
	end

	local function addRotated(cx, cy, pw, ph, rotation, radius, tint)
		local part = new("Frame", root, {
			BackgroundColor3 = tint or color,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(cx, cy),
			Size = UDim2.fromOffset(pw, ph),
			Rotation = rotation,
			Active = false,
		})
		if radius and radius > 0 then
			addCorner(part, radius)
		end
		table.insert(parts, { object = part, property = "BackgroundColor3" })
		return part
	end

	local function addRing(px, py, pw, ph, radius, thickness, tint)
		local part = new("Frame", root, {
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(px, py),
			Size = UDim2.fromOffset(pw, ph),
			Active = false,
		})
		addCorner(part, radius)
		local stroke = new("UIStroke", part, {
			Color = tint or color,
			Thickness = thickness or 1.8,
			Transparency = 0,
		})
		table.insert(parts, { object = stroke, property = "Color" })
		return part
	end

	if kind == "snowflake" then
		local thick = math.max(1.4, s * 0.09)
		for _, rotation in ipairs({ 0, 60, 120 }) do
			addRotated(s * 0.5, s * 0.5, thick, s * 0.92, rotation, thick / 2)
		end
		addRotated(s * 0.5, s * 0.5, thick * 1.6, thick * 1.6, 45, thick * 0.3)
	elseif kind == "gift" then
		addPart(s * 0.14, s * 0.4, s * 0.72, s * 0.5, s * 0.06)
		addPart(s * 0.08, s * 0.3, s * 0.84, s * 0.15, s * 0.05)
		addPart(s * 0.44, s * 0.3, s * 0.12, s * 0.6, s * 0.03, mixColor(color, Color3.fromRGB(255, 255, 255), 0.62))
		addRotated(s * 0.34, s * 0.21, s * 0.2, s * 0.12, 28, s * 0.05, mixColor(color, Color3.fromRGB(255, 255, 255), 0.5))
		addRotated(s * 0.66, s * 0.21, s * 0.2, s * 0.12, -28, s * 0.05, mixColor(color, Color3.fromRGB(255, 255, 255), 0.5))
	elseif kind == "tree" then
		addPart(s * 0.43, s * 0.84, s * 0.14, s * 0.14, s * 0.03)
		addRotated(s * 0.5, s * 0.62, s * 0.44, s * 0.44, 45, s * 0.06)
		addRotated(s * 0.5, s * 0.38, s * 0.32, s * 0.32, 45, s * 0.05)
		addRotated(s * 0.5, s * 0.1, s * 0.14, s * 0.14, 45, s * 0.02, mixColor(color, P.Gold, 0.75))
	elseif kind == "star" then
		addRotated(s * 0.5, s * 0.5, s * 0.74, s * 0.74, 45, s * 0.05)
		addRotated(s * 0.5, s * 0.5, s * 0.24, s * 0.24, 45, s * 0.03, mixColor(color, Color3.fromRGB(255, 255, 255), 0.72))
	elseif kind == "grid" then
		local gap = s * 0.12
		local q = (s - gap) / 2
		addPart(0, 0, q, q, q * 0.28)
		addPart(q + gap, 0, q, q, q * 0.28)
		addPart(0, q + gap, q, q, q * 0.28)
		addPart(q + gap, q + gap, q, q, q * 0.28)
	elseif kind == "person" then
		local d = s * 0.44
		addPart((s - d) / 2, 0, d, d, d / 2)
		local bw = s * 0.84
		local bh = s * 0.4
		addPart((s - bw) / 2, s * 0.55, bw, bh, bh / 2)
	elseif kind == "target" then
		addRing(0, 0, s, s, s / 2, 1.8)
		local d = s * 0.26
		addPart((s - d) / 2, (s - d) / 2, d, d, d / 2)
	elseif kind == "crosshair" then
		addRing(s * 0.1, s * 0.1, s * 0.8, s * 0.8, s * 0.4, 1.8)
		local thick = math.max(1.4, s * 0.09)
		local tick = s * 0.3
		addPart(s * 0.5 - thick * 0.5, 0, thick, tick, thick * 0.5)
		addPart(s * 0.5 - thick * 0.5, s - tick, thick, tick, thick * 0.5)
		addPart(0, s * 0.5 - thick * 0.5, tick, thick, thick * 0.5)
		addPart(s - tick, s * 0.5 - thick * 0.5, tick, thick, thick * 0.5)
		local dot = s * 0.14
		addPart((s - dot) / 2, (s - dot) / 2, dot, dot, dot / 2)
	elseif kind == "gamepad" then
		-- Controller body with two grips and dark cutouts for the D-pad and buttons.
		addPart(s * 0.06, s * 0.24, s * 0.88, s * 0.46, s * 0.2)
		addPart(s * 0.05, s * 0.44, s * 0.32, s * 0.46, s * 0.15)
		addPart(s * 0.63, s * 0.44, s * 0.32, s * 0.46, s * 0.15)
		local cut = Color3.fromRGB(10, 13, 20)
		local function cutout(px, py, pw, ph, radius)
			local piece = new("Frame", root, {
				BackgroundColor3 = cut,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(px, py),
				Size = UDim2.fromOffset(pw, ph),
				Active = false,
			})
			if radius and radius > 0 then
				addCorner(piece, radius)
			end
			return piece
		end
		cutout(s * 0.22, s * 0.445, s * 0.24, s * 0.055, s * 0.02)
		cutout(s * 0.3125, s * 0.355, s * 0.055, s * 0.235, s * 0.02)
		cutout(s * 0.64, s * 0.36, s * 0.085, s * 0.085, s * 0.04)
		cutout(s * 0.73, s * 0.46, s * 0.085, s * 0.085, s * 0.04)
	elseif kind == "eye" then
		addRing(0, s * 0.17, s, s * 0.66, s * 0.33, 1.8)
		local d = s * 0.3
		addPart((s - d) / 2, (s - d) / 2, d, d, d / 2)
	elseif kind == "users" then
		local back = mixColor(color, Color3.fromRGB(0, 0, 0), 0.3)
		local d = s * 0.34
		addPart(s * 0.04, s * 0.14, d, d, d / 2, back)
		addPart(0, s * 0.56, s * 0.58, s * 0.34, s * 0.17, back)
		local d2 = s * 0.42
		addPart(s * 0.5, s * 0.04, d2, d2, d2 / 2)
		addPart(s * 0.42, s * 0.52, s * 0.58, s * 0.4, s * 0.2)
	elseif kind == "globe" then
		addRing(0, 0, s, s, s / 2, 1.8)
		addPart((s - 1.6) / 2, s * 0.1, 1.6, s * 0.8, 0.8)
		addRing(s * 0.22, 0, s * 0.56, s, s * 0.28, 1.6)
	elseif kind == "window" then
		addRing(0, s * 0.1, s, s * 0.8, s * 0.14, 1.8)
		addPart(s * 0.16, s * 0.26, s * 0.68, 1.8, 0.9)
		local wd = s * 0.11
		addPart(s * 0.16, s * 0.44, wd, wd, wd / 2)
		addPart(s * 0.34, s * 0.44, wd, wd, wd / 2)
	elseif kind == "sliders" then
		local bh = math.max(2, s * 0.11)
		local rows = { 0.12, 0.45, 0.78 }
		local knobs = { 0.66, 0.28, 0.5 }
		for i = 1, 3 do
			addPart(0, s * rows[i], s, bh, bh / 2)
		end
		local d = s * 0.3
		for i = 1, 3 do
			addPart(knobs[i] * s - d / 2, s * rows[i] + bh / 2 - d / 2, d, d, d / 2)
		end
	elseif kind == "info" then
		addRing(0, 0, s, s, s / 2, 1.8)
		local d = s * 0.16
		addPart((s - d) / 2, s * 0.2, d, d, d / 2)
		local bw = s * 0.14
		addPart((s - bw) / 2, s * 0.44, bw, s * 0.3, bw / 2)
	elseif kind == "stats" then
		local bw = s * 0.2
		local gap = (s - bw * 3) / 2
		local heights = { 0.45, 0.95, 0.68 }
		for i = 1, 3 do
			local h = s * heights[i]
			addPart((i - 1) * (bw + gap), s - h, bw, h, bw * 0.3)
		end
	elseif kind == "palette" then
		local d = s * 0.54
		addPart(0, s * 0.26, d, d, d / 2, color)
		addPart(s * 0.23, s * 0.2, d, d, d / 2, mixColor(color, P.Ice, 0.6))
		addPart(s * 0.46, s * 0.26, d, d, d / 2, mixColor(color, Color3.fromRGB(255, 255, 255), 0.5))
	elseif kind == "tag" then
		addRing(s * 0.04, s * 0.25, s * 0.92, s * 0.5, s * 0.16, 1.8)
		local d = s * 0.18
		addPart((s - d) / 2, (s - d) / 2, d, d, d / 2)
	elseif kind == "save" then
		addRing(s * 0.05, s * 0.05, s * 0.9, s * 0.9, s * 0.16, 1.8)
		addPart(s * 0.3, s * 0.52, s * 0.4, s * 0.24, 1.5)
	elseif kind == "tracer" then
		addRotated(s * 0.36, s * 0.6, s * 0.78, math.max(2, s * 0.11), -32, math.max(1, s * 0.055))
		addRotated(s * 0.74, s * 0.24, s * 0.26, s * 0.26, 0, s * 0.13)
	elseif kind == "crown" then
		local bw = s * 0.15
		addPart(s * 0.12, s * 0.68, s * 0.76, s * 0.2, s * 0.08)
		addPart(s * 0.16, s * 0.36, bw, s * 0.36, bw / 2)
		addPart(s * 0.425, s * 0.16, bw, s * 0.56, bw / 2)
		addPart(s * 0.69, s * 0.36, bw, s * 0.36, bw / 2)
		local td = s * 0.2
		addRotated(s * 0.235, s * 0.3, td, td, 45, 2)
		addRotated(s * 0.5, s * 0.1, td, td, 45, 2)
		addRotated(s * 0.765, s * 0.3, td, td, 45, 2)
	elseif kind == "rocket" then
		addRotated(s * 0.5, s * 0.5, s * 0.36, s * 0.7, 40, s * 0.18)
		addRotated(s * 0.147, s * 0.517, s * 0.14, s * 0.24, 40, s * 0.06)
		addRotated(s * 0.547, s * 0.851, s * 0.14, s * 0.24, 40, s * 0.06)
		addRotated(s * 0.204, s * 0.852, s * 0.13, s * 0.16, 40, s * 0.06, mixColor(color, P.Gold, 0.65))
	elseif kind == "wifi" then
		addRing(s * 0.08, s * 0.14, s * 0.84, s * 0.84, s * 0.42, math.max(1.6, s * 0.11))
		addRing(s * 0.27, s * 0.33, s * 0.46, s * 0.46, s * 0.23, math.max(1.6, s * 0.11))
		addPart(s * 0.41, s * 0.47, s * 0.18, s * 0.18, s * 0.09)
	elseif kind == "bolt" then
		addRotated(s * 0.56, s * 0.28, s * 0.2, s * 0.52, 28, s * 0.05)
		addRotated(s * 0.44, s * 0.72, s * 0.2, s * 0.52, 28, s * 0.05)
		addPart(s * 0.28, s * 0.42, s * 0.44, s * 0.16, s * 0.04)
	elseif kind == "clock" then
		addRing(s * 0.07, s * 0.07, s * 0.86, s * 0.86, s * 0.43, math.max(1.6, s * 0.12))
		addPart(s * 0.44, s * 0.25, s * 0.12, s * 0.32, s * 0.06)
		addPart(s * 0.44, s * 0.44, s * 0.3, s * 0.12, s * 0.06)
	elseif kind == "cube" then
		addPart(s * 0.18, s * 0.3, s * 0.64, s * 0.6, s * 0.08)
		addRotated(s * 0.5, s * 0.26, s * 0.34, s * 0.34, 45, s * 0.07)
	elseif kind == "speaker" then
		addPart(s * 0.06, s * 0.38, s * 0.22, s * 0.24, s * 0.04)
		addRotated(s * 0.4, s * 0.5, s * 0.36, s * 0.36, 45, s * 0.05)
		addRing(s * 0.58, s * 0.26, s * 0.36, s * 0.48, s * 0.18, math.max(1.4, s * 0.08))
	elseif kind == "arrowRight" then
		local shaft = math.max(1.4, s * 0.14)
		addPart(s * 0.12, s * 0.5 - shaft * 0.5, s * 0.64, shaft, shaft * 0.5)
		addRotated(s * 0.66, s * 0.31, s * 0.36, shaft, 45, shaft * 0.5)
		addRotated(s * 0.66, s * 0.69, s * 0.36, shaft, -45, shaft * 0.5)
	elseif kind == "bell" then
		addPart(s * 0.2, s * 0.2, s * 0.6, s * 0.5, s * 0.14)
		addPart(s * 0.42, s * 0.08, s * 0.16, s * 0.16, s * 0.08)
		addPart(s * 0.1, s * 0.68, s * 0.8, s * 0.12, s * 0.06)
		addPart(s * 0.4, s * 0.84, s * 0.2, s * 0.14, s * 0.07)
	elseif kind == "alert" then
		addRing(0, 0, s, s, s / 2, 1.8)
		addPart(s * 0.43, s * 0.2, s * 0.14, s * 0.38, s * 0.07)
		addPart(s * 0.4, s * 0.64, s * 0.2, s * 0.2, s * 0.1)
	elseif kind == "check" then
		addRing(0, 0, s, s, s / 2, 1.8)
		addRotated(s * 0.36, s * 0.53, s * 0.2, s * 0.36, -40, s * 0.05)
		addRotated(s * 0.62, s * 0.46, s * 0.2, s * 0.5, 42, s * 0.05)
	elseif kind == "folder" then
		addPart(s * 0.06, s * 0.2, s * 0.38, s * 0.18, s * 0.05)
		addRing(s * 0.05, s * 0.3, s * 0.9, s * 0.54, s * 0.1, 1.8)
		addPart(s * 0.22, s * 0.5, s * 0.56, s * 0.07, s * 0.035)
	elseif kind == "keyboard" then
		addRing(s * 0.02, s * 0.2, s * 0.96, s * 0.6, s * 0.12, 1.7)
		local kd = s * 0.1
		addPart(s * 0.16, s * 0.35, kd, kd, kd * 0.3)
		addPart(s * 0.34, s * 0.35, kd, kd, kd * 0.3)
		addPart(s * 0.52, s * 0.35, kd, kd, kd * 0.3)
		addPart(s * 0.7, s * 0.35, kd, kd, kd * 0.3)
		addPart(s * 0.26, s * 0.57, s * 0.48, s * 0.09, s * 0.045)
	elseif kind == "search" then
		addRing(s * 0.06, s * 0.06, s * 0.6, s * 0.6, s * 0.3, math.max(1.6, s * 0.12))
		addRotated(s * 0.75, s * 0.75, s * 0.38, math.max(1.8, s * 0.13), -45, s * 0.05)
	else
		addRotated(s * 0.5, s * 0.5, s * 0.68, s * 0.68, 45, s * 0.08)
	end

	return root, parts
end

local function setIconColor(parts, color)
	for _, part in ipairs(parts) do
		part.object[part.property] = color
	end
end

-- ============================================================================
-- Notification Center: live toast cards (bottom-right stack) and history.
-- notify(message, accentColor, soundKey) keeps the old signature; alert() adds
-- typed notifications with a title. History feeds the Notifications page.
-- ============================================================================
V2.notifyCenter = (function()
	local KINDS = {
		success = { label = "Success", icon = "check", color = P.Green, sound = "notify", bind = 0 },
		warning = { label = "Warning", icon = "alert", color = P.Amber, sound = "notify", bind = 0 },
		error = { label = "Error", icon = "alert", color = P.Red, sound = "error", bind = 0 },
		update = { label = "Update", icon = "spark", color = nil, sound = "notify", bind = 1 },
		saved = { label = "Saved", icon = "save", color = nil, sound = "save", bind = 2 },
		info = { label = "Notice", icon = "info", color = nil, sound = "notify", bind = 2 },
	}
	local KIND_ORDER = { "success", "warning", "error", "update", "saved", "info" }
	local TOAST_W = 304
	local GAP = 8
	local MAX_VISIBLE = 4
	local MAX_ENTRIES = 60
	local holders = {}
	local entries = {}
	local listeners = {}
	local unread = 0
	local nextId = 0
	local center = { entries = entries, max = MAX_ENTRIES, kinds = KINDS, kindOrder = KIND_ORDER }
	center.onUnread = nil
	center.onOpen = nil

	local stack = frame(screenGui, "NotifyStack", 0, 0, 1, 1, P.Black, 0, 1, 70)
	stack.AnchorPoint = Vector2.new(1, 1)
	stack.Position = UDim2.new(1, -10, 1, -10)
	stack.Active = false

	local function kindInfo(kind)
		return KINDS[kind] or KINDS.info
	end

	local function resolvedColor(kind)
		local info = kindInfo(kind)
		if info.color then
			return info.color
		end
		return info.bind == 1 and theme.Accent or theme.Accent2
	end

	local function timeStamp()
		local ok, value = pcall(function()
			return os.date("%H:%M:%S")
		end)
		if ok and type(value) == "string" then
			return value
		end
		return "--:--:--"
	end

	local function changed()
		for _, fn in ipairs(listeners) do
			pcall(fn)
		end
	end

	local function setUnread(value)
		unread = math.max(0, value)
		if center.onUnread then
			center.onUnread(unread)
		end
	end

	local function fadeHolder(holder, hidden, duration)
		animate(holder.card, duration, { BackgroundTransparency = hidden and 1 or 0.04 })
		animate(holder.stroke, duration, { Transparency = hidden and 1 or 0.8 })
		animate(holder.bar, duration, { BackgroundTransparency = hidden and 1 or 0.1 })
		animate(holder.badge, duration, { BackgroundTransparency = hidden and 1 or 0.8 })
		animate(holder.badgeStroke, duration, { Transparency = hidden and 1 or 0.5 })
		for _, part in ipairs(holder.iconParts) do
			if part.property == "Color" then
				animate(part.object, duration, { Transparency = hidden and 1 or 0 })
			else
				animate(part.object, duration, { BackgroundTransparency = hidden and 1 or 0 })
			end
		end
		if holder.title then
			animate(holder.title, duration, { TextTransparency = hidden and 1 or 0 })
		end
		animate(holder.message, duration, { TextTransparency = hidden and 1 or 0 })
	end

	local function makeHolder(entry)
		local info = kindInfo(entry.kind)
		local titled = entry.title ~= nil and entry.title ~= ""
		local height = titled and 64 or 52
		local card = new("TextButton", stack, {
			Name = "Toast",
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			Active = true,
			BorderSizePixel = 0,
			BackgroundColor3 = P.Toast,
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(1, 1),
			Position = UDim2.fromOffset(26, 0),
			Size = UDim2.fromOffset(TOAST_W, height),
			ClipsDescendants = true,
		})
		addCorner(card, 12)
		local stroke = addStroke(card, P.Border, 1, 1)
		local bar = frame(card, "Bar", 0, 0, 3, height, P.White, 0, 1, 2)
		local badgeY = titled and 10 or math.floor((height - 28) / 2)
		local badge = frame(card, "Badge", 12, badgeY, 28, 28, P.White, 14, 1, 2)
		local badgeStroke = addStroke(badge, P.White, 1, 1.1)
		local _, iconParts = makeIcon(badge, info.icon, 8, 8, 12, P.White)
		-- Cards live for a few seconds: take the theme colour now (history rows re-render on theme change).
		local color = resolvedColor(entry.kind)
		bar.BackgroundColor3 = color
		badge.BackgroundColor3 = color
		badgeStroke.Color = color
		setIconColor(iconParts, color)
		local titleLabel = nil
		if titled then
			titleLabel = label(card, "Title", entry.title, 48, 7, TOAST_W - 62, 15, 11, P.Text, true, LEFT)
			titleLabel.TextTruncate = Enum.TextTruncate.AtEnd
			titleLabel.TextTransparency = 1
		end
		local messageLabel = label(card, "Message", entry.message, 48, titled and 22 or 0, TOAST_W - 62, titled and 34 or 52, titled and 10 or 11, titled and P.Subtext or P.Text, not titled, LEFT)
		messageLabel.TextWrapped = true
		messageLabel.TextTruncate = Enum.TextTruncate.AtEnd
		if titled then
			messageLabel.TextYAlignment = Enum.TextYAlignment.Top
		end
		messageLabel.TextTransparency = 1
		local holder = {
			card = card,
			stroke = stroke,
			bar = bar,
			badge = badge,
			badgeStroke = badgeStroke,
			iconParts = iconParts,
			title = titleLabel,
			message = messageLabel,
			height = height,
			offset = 0,
			token = 0,
			leaving = false,
		}
		card.Activated:Connect(function()
			if destroyed or holder.leaving then
				return
			end
			if center.onOpen then
				center.onOpen(entry)
			end
		end)
		card.MouseEnter:Connect(function()
			if destroyed or holder.leaving then
				return
			end
			animate(stroke, 0.12, { Color = P.White, Transparency = 0.55 })
		end)
		card.MouseLeave:Connect(function()
			if destroyed or holder.leaving then
				return
			end
			animate(stroke, 0.12, { Color = P.Border, Transparency = 0.8 })
		end)
		return holder
	end

	local function place(holder, slideX, duration)
		local target = UDim2.fromOffset(slideX or 0, -holder.offset)
		if duration and duration > 0 then
			animate(holder.card, duration, { Position = target })
		else
			holder.card.Position = target
		end
	end

	local function layout(duration)
		local offset = 0
		for _, holder in ipairs(holders) do
			holder.offset = offset
			offset = offset + holder.height + GAP
			place(holder, 0, duration)
		end
	end

	local function removeHolder(holder)
		for index, item in ipairs(holders) do
			if item == holder then
				table.remove(holders, index)
				break
			end
		end
		if holder.card and holder.card.Parent then
			holder.card:Destroy()
		end
		layout(0.18)
	end

	local function dismiss(holder, duration)
		if holder.leaving then
			return
		end
		holder.leaving = true
		holder.token = holder.token + 1
		duration = duration or 0.2
		animate(holder.card, duration, { Position = UDim2.fromOffset(26, -holder.offset) })
		fadeHolder(holder, true, duration)
		if state.animations and duration > 0 then
			task.delay(duration + 0.02, function()
				if destroyed then
					return
				end
				removeHolder(holder)
			end)
		else
			removeHolder(holder)
		end
	end

	local function showToast(entry, hold)
		if destroyed then
			return
		end
		local holder = makeHolder(entry)
		table.insert(holders, 1, holder)
		while #holders > MAX_VISIBLE do
			local oldest = holders[#holders]
			holders[#holders] = nil
			if oldest.card and oldest.card.Parent then
				oldest.card:Destroy()
			end
		end
		-- The newest card sits at the bottom; older cards move up one slot.
		local offset = 0
		for _, item in ipairs(holders) do
			item.offset = offset
			offset = offset + item.height + GAP
			if item ~= holder then
				place(item, 0, state.animations and 0.18 or 0)
			end
		end
		holder.card.Position = UDim2.fromOffset(26, 0)
		fadeHolder(holder, true, 0)
		local duration = state.animations and 0.22 or 0
		animate(holder.card, duration, { Position = UDim2.fromOffset(0, 0) })
		fadeHolder(holder, false, duration)
		local token = holder.token
		task.delay(hold or 2.2, function()
			if destroyed or holder.token ~= token then
				return
			end
			dismiss(holder, 0.2)
		end)
	end

	-- push(kind, title, message, options) records the alert and pops a card.
	-- options: sound (cue name or false), hold (seconds), silent (no card), record (false = no history).
	function center.push(kind, title, message, options)
		if destroyed then
			return nil
		end
		local opts = type(options) == "table" and options or {}
		kind = KINDS[kind] and kind or "info"
		local text = message == nil and "" or tostring(message)
		if text == "" and title == nil then
			text = CONFIG.Name
		end
		local displayTitle = title ~= nil and tostring(title) or nil
		if displayTitle == "" then
			displayTitle = nil
		end
		nextId = nextId + 1
		local entry = {
			id = nextId,
			kind = kind,
			title = displayTitle,
			message = text,
			at = V2.clockSeconds or 0,
			stamp = timeStamp(),
		}
		if opts.record ~= false then
			table.insert(entries, 1, entry)
			while #entries > MAX_ENTRIES do
				table.remove(entries)
			end
			if currentTab ~= "notifications" then
				setUnread(unread + 1)
			end
			changed()
		end
		local cue = opts.sound
		if cue == nil then
			cue = kindInfo(kind).sound
		end
		if cue ~= false and cue ~= nil and V2.sounds then
			V2.sounds.play(cue)
		end
		if not opts.silent then
			showToast(entry, opts.hold or 2.2)
		end
		return entry
	end

	function center.alert(kind, title, message, options)
		return center.push(kind, title, message, options)
	end

	function center.clear()
		for index = #entries, 1, -1 do
			entries[index] = nil
		end
		setUnread(0)
		changed()
		local snapshot = {}
		for index = 1, #holders do
			snapshot[index] = holders[index]
		end
		for _, holder in ipairs(snapshot) do
			dismiss(holder, 0.16)
		end
	end

	function center.markRead()
		if unread ~= 0 then
			setUnread(0)
		end
	end

	function center.subscribe(fn)
		if type(fn) == "function" then
			table.insert(listeners, fn)
		end
	end

	function center.unreadCount()
		return unread
	end

	function center.kindInfo(kind)
		return kindInfo(kind)
	end

	function center.kindColor(kind)
		return resolvedColor(kind)
	end

	function center.counts()
		local result = { total = #entries, success = 0, warning = 0, error = 0, update = 0, saved = 0, info = 0 }
		for _, entry in ipairs(entries) do
			local key = KINDS[entry.kind] and entry.kind or "info"
			result[key] = result[key] + 1
		end
		return result
	end

	-- destroy() drops every visible card at once (used when XTRAA closes).
	function center.destroy()
		for index = #holders, 1, -1 do
			local holder = holders[index]
			holders[index] = nil
			holder.token = holder.token + 1
			holder.leaving = true
			if holder.card and holder.card.Parent then
				holder.card:Destroy()
			end
		end
		for index = #listeners, 1, -1 do
			listeners[index] = nil
		end
	end

	return center
end)()

-- notify(message, accentColor, soundKey) keeps the old call style for every existing caller.
local function notify(message, accentColor, soundKey)
	if destroyed then
		return
	end
	local kind = "info"
	if typeof(accentColor) == "Color3" then
		if accentColor.R == P.Red.R and accentColor.G == P.Red.G and accentColor.B == P.Red.B then
			kind = "error"
		elseif accentColor.R == P.Amber.R and accentColor.G == P.Amber.G and accentColor.B == P.Amber.B then
			kind = "warning"
		elseif accentColor.R == P.Green.R and accentColor.G == P.Green.G and accentColor.B == P.Green.B then
			kind = "success"
		end
	end
	if soundKey == "save" then
		kind = "saved"
	elseif soundKey == "error" then
		kind = "error"
	end
	local sound = soundKey
	if soundKey == false then
		sound = false
	elseif sound == nil then
		sound = kind == "error" and "error" or (kind == "saved" and "save" or "notify")
	end
	local text = message
	if text == nil or text == "" then
		text = CONFIG.Name
	end
	V2.notifyCenter.push(kind, nil, tostring(text), { sound = sound })
end
V2.alert = V2.notifyCenter.alert

-- ============================================================================
-- Keybind Manager: window shortcuts and page shortcuts (saved in XTRAA.cfg)
-- ============================================================================
V2.keybinds = (function()
	local WINDOW_DEFS = {
		{ id = "open", title = "Open GUI", desc = "Show the window, or hide it when it is open" },
		{ id = "close", title = "Close GUI", desc = "Hide the window; XTRAA keeps running" },
		{ id = "minimize", title = "Minimize GUI", desc = "Collapse into the small floating bar" },
		{ id = "restore", title = "Restore GUI", desc = "Bring the full window back" },
	}
	local DEFAULT_BINDS = { open = "RightShift" }
	local DIGITS = { One = "1", Two = "2", Three = "3", Four = "4", Five = "5", Six = "6", Seven = "7", Eight = "8", Nine = "9", Zero = "0" }
	local binds = {}
	local listeners = {}
	local kb = { defs = WINDOW_DEFS, defaults = DEFAULT_BINDS, capture = nil }
	kb.onCapture = nil
	kb.perform = nil

	local function cleanKey(name)
		if type(name) ~= "string" then
			return nil
		end
		if #name == 0 or #name > 24 or not string.match(name, "^[%w_]+$") then
			return nil
		end
		return name
	end

	local function actionExists(actionId)
		if type(actionId) ~= "string" then
			return false
		end
		for _, def in ipairs(WINDOW_DEFS) do
			if def.id == actionId then
				return true
			end
		end
		if string.sub(actionId, 1, 4) == "nav_" then
			local pageId = string.sub(actionId, 5)
			return #pageId > 0 and #pageId <= 28 and string.match(pageId, "^[%w_]+$") ~= nil
		end
		return false
	end

	local function notifyChanged(event)
		for _, fn in ipairs(listeners) do
			pcall(fn, event)
		end
	end

	local function writeState()
		local copy = {}
		for actionId, keyName in pairs(binds) do
			copy[actionId] = keyName
		end
		state.binds = copy
	end

	local function finishChange(kind, title, message, event, hold)
		writeState()
		if saveSettings then
			saveSettings(true)
		end
		notifyChanged(event)
		if V2.alert then
			V2.alert(kind, title, message, { hold = hold })
		end
	end

	function kb.reload()
		binds = {}
		local saved = type(state.binds) == "table" and state.binds or {}
		local names = {}
		for actionId in pairs(saved) do
			if actionExists(actionId) then
				table.insert(names, actionId)
			end
		end
		table.sort(names)
		local used = {}
		for _, actionId in ipairs(names) do
			local keyName = cleanKey(saved[actionId])
			if keyName and not used[keyName] then
				binds[actionId] = keyName
				used[keyName] = true
			end
		end
		writeState()
		kb.capture = nil
		notifyChanged({ type = "reload" })
	end

	function kb.actions()
		local list = {}
		for _, def in ipairs(WINDOW_DEFS) do
			list[#list + 1] = { id = def.id, title = def.title, desc = def.desc, group = "window" }
		end
		if V2.nav and V2.nav.list then
			for _, def in ipairs(V2.nav.list()) do
				list[#list + 1] = { id = "nav_" .. def.id, title = "Open " .. tostring(def.labelText or def.id), desc = "Jump to the " .. tostring(def.labelText or def.id) .. " page", group = "nav", page = def.id }
			end
		end
		return list
	end

	function kb.titleFor(actionId)
		for _, def in ipairs(WINDOW_DEFS) do
			if def.id == actionId then
				return def.title
			end
		end
		local pageId = string.sub(tostring(actionId), 5)
		local pageName = (V2.nav and V2.nav.pageLabel and V2.nav.pageLabel(pageId)) or pageId
		return "Open " .. tostring(pageName)
	end

	function kb.keyText(keyName)
		if keyName == nil or keyName == "" then
			return "Not set"
		end
		if DIGITS[keyName] then
			return DIGITS[keyName]
		end
		return (string.gsub(tostring(keyName), "(%l)(%u)", "%1 %2"))
	end

	function kb.get(actionId)
		return binds[actionId]
	end

	function kb.conflict(actionId, keyName)
		if not keyName or keyName == "" then
			return nil
		end
		for other, bound in pairs(binds) do
			if other ~= actionId and bound == keyName then
				return other
			end
		end
		return nil
	end

	function kb.assign(actionId, keyName)
		if not actionExists(actionId) then
			return false, "invalid"
		end
		local clean = cleanKey(keyName)
		if not clean then
			return false, "invalid"
		end
		local other = kb.conflict(actionId, clean)
		if other then
			return false, other
		end
		binds[actionId] = clean
		finishChange("success", "Shortcut updated", kb.titleFor(actionId) .. " is now " .. kb.keyText(clean) .. ".", { type = "assign", action = actionId, key = clean })
		return true
	end

	function kb.clear(actionId)
		if not actionExists(actionId) or binds[actionId] == nil then
			return false
		end
		binds[actionId] = nil
		finishChange("info", "Shortcut removed", kb.titleFor(actionId) .. " has no key now.", { type = "clear", action = actionId })
		return true
	end

	function kb.reset()
		binds = {}
		for actionId, keyName in pairs(DEFAULT_BINDS) do
			binds[actionId] = keyName
		end
		kb.capture = nil
		finishChange("saved", "Shortcuts reset", "Window and page shortcuts are back to their defaults.", { type = "reset" })
		if V2.logEvent then
			V2.logEvent("Shortcut defaults restored", "change")
		end
		return true
	end

	function kb.beginCapture(actionId)
		if not actionExists(actionId) then
			return false
		end
		kb.capture = { action = actionId }
		if kb.onCapture then
			kb.onCapture()
		end
		return true
	end

	function kb.cancelCapture()
		if kb.capture == nil then
			return
		end
		kb.capture = nil
		if kb.onCapture then
			kb.onCapture()
		end
	end

	function kb.subscribe(fn)
		if type(fn) == "function" then
			table.insert(listeners, fn)
		end
	end

	function kb.actionExists(actionId)
		return actionExists(actionId)
	end

	-- handleInput runs on every UserInputService.InputBegan. It returns true when the
	-- key belonged to a shortcut (or to capture mode), so other handlers leave it alone.
	function kb.handleInput(input, gameProcessed)
		if destroyed or input == nil then
			return false
		end
		local capture = kb.capture
		if capture then
			local uiType = input.UserInputType
			if uiType == Enum.UserInputType.MouseButton1 or uiType == Enum.UserInputType.MouseButton2 or uiType == Enum.UserInputType.MouseButton3 or uiType == Enum.UserInputType.MouseMovement then
				-- Mouse clicks stay free, so the Change Key / Cancel buttons still work.
				return false
			end
			if uiType ~= Enum.UserInputType.Keyboard and input.KeyCode == nil then
				return false
			end
			if gameProcessed then
				return true
			end
			local name = input.KeyCode and input.KeyCode.Name or nil
			if not name or name == "Unknown" then
				return true
			end
			if name == "Escape" then
				kb.cancelCapture()
				return true
			end
			-- The aimbot and Trigger Bot keys also listen to the keyboard: do not shadow them.
			local reserved = nil
			if name == state.aimKey then
				reserved = "the Aimbot activation key"
			elseif name == state.triggerKey then
				reserved = "the Trigger Bot activation key"
			end
			if reserved then
				local keyName = kb.keyText(name)
				if V2.alert then
					V2.alert("warning", "Shortcut not changed", keyName .. " is set as " .. reserved .. ". Pick another key or Esc to cancel.")
				end
				if V2.errorLog then
					V2.errorLog.add({ level = "warning", category = "Keybinds", title = "A shortcut key is used by another feature", detail = keyName .. " -> " .. reserved, hint = "Each shortcut needs its own key. Pick another key, or change the aimbot or trigger key first." })
				end
				return true
			end
			if name == "Backspace" or name == "Delete" then
				kb.capture = nil
				kb.clear(capture.action)
				if kb.onCapture then
					kb.onCapture()
				end
				return true
			end
			local ok, result = kb.assign(capture.action, name)
			if ok then
				kb.capture = nil
				if kb.onCapture then
					kb.onCapture()
				end
				return true
			end
			if result ~= "invalid" then
				local keyName = kb.keyText(name)
				local text = keyName .. " is already used by " .. kb.titleFor(result) .. ". Press another key or Esc to cancel."
				if V2.alert then
					V2.alert("warning", "Shortcut not changed", text)
				end
				if V2.errorLog then
					V2.errorLog.add({ level = "warning", category = "Keybinds", title = "A shortcut key was already in use", detail = keyName .. " -> " .. kb.titleFor(result), hint = "Each shortcut needs its own key. Pick another key, or clear the other shortcut first." })
				end
			end
			return true
		end
		if gameProcessed then
			return false
		end
		local name = input.KeyCode and input.KeyCode.Name or nil
		if not name or name == "Unknown" then
			return false
		end
		for actionId, bound in pairs(binds) do
			if bound == name then
				if kb.perform then
					kb.perform(actionId)
				end
				return true
			end
		end
		return false
	end

	kb.reload()
	return kb
end)()

-- ============================================================================
-- Configuration Manager: named setups stored in XTRAA_Configs.cfg
-- Only writes XTRAA_Configs.cfg and export files named XTRAA_Export_<name>.cfg.
-- ============================================================================
V2.configs = (function()
	local FILE_NAME = "XTRAA_Configs.cfg"
	local EXPORT_PREFIX = "XTRAA_Export_"
	local MAX_NAME = 24
	local profiles = {}
	local active = nil
	local fileOk = true
	local loadedFromFile = false
	local listeners = {}
	local cfg = { fileName = FILE_NAME }

	local function dateText(format)
		local ok, value = pcall(function()
			return os.date(format)
		end)
		if ok and type(value) == "string" and value ~= "" then
			return value
		end
		return nil
	end

	local function stampNow()
		return dateText("%Y-%m-%d %H:%M") or "Session start"
	end

	local function sanitizeName(text)
		local name = tostring(text or "")
		name = (string.gsub(name, "[^%w %-_%.%+]", " "))
		name = (string.gsub(name, "%s+", " "))
		name = string.match(name, "^%s*(.-)%s*$") or ""
		if #name > MAX_NAME then
			name = string.sub(name, 1, MAX_NAME)
			name = string.match(name, "^(.-)%s*$") or name
		end
		return name
	end

	local function readTextFile(name)
		if type(isfile) == "function" and type(readfile) == "function" then
			local ok, exists = pcall(isfile, name)
			if ok and exists then
				local readOk, data = pcall(readfile, name)
				if readOk and type(data) == "string" then
					return data
				end
			end
		end
		return nil
	end

	local function writeTextFile(name, data)
		if type(writefile) == "function" then
			local ok = pcall(writefile, name, data)
			return ok and true or false
		end
		return false
	end

	local knownKeys = { xtraa = true }
	for _, key in ipairs(SAVE_KEYS) do
		knownKeys[key] = true
	end

	-- cleanConfigText keeps only recognised "key=value" lines. It returns the number of
	-- setting lines (everything except the version line) and the cleaned text.
	local function cleanConfigText(text)
		local kept = {}
		local settings = 0
		local hasVersion = false
		for line in string.gmatch(tostring(text or ""), "[^\r\n]+") do
			local key = string.match(line, "^([%w_]+)=.*$")
			if key and knownKeys[key] then
				if key == "xtraa" then
					if not hasVersion then
						hasVersion = true
						table.insert(kept, line)
					end
				else
					settings = settings + 1
					table.insert(kept, line)
				end
			end
		end
		return settings, table.concat(kept, "\n")
	end

	local function find(name)
		for index, profile in ipairs(profiles) do
			if profile.name == name then
				return profile, index
			end
		end
		return nil, nil
	end

	local function uniqueName(base)
		local root = sanitizeName(base)
		if root == "" then
			root = "Configuration"
		end
		if not find(root) then
			return root
		end
		for number = 2, 999 do
			local suffix = " " .. tostring(number)
			local trimmed = string.sub(root, 1, MAX_NAME - #suffix)
			trimmed = string.match(trimmed, "^(.-)%s*$") or trimmed
			local candidate = trimmed .. suffix
			if not find(candidate) then
				return candidate
			end
		end
		return "Configuration"
	end

	local function changed()
		for _, fn in ipairs(listeners) do
			pcall(fn)
		end
	end

	local function persist()
		local out = { "xtraa_configs=1", "active=" .. tostring(active or "") }
		for _, profile in ipairs(profiles) do
			table.insert(out, "[profile]")
			table.insert(out, "name=" .. profile.name)
			table.insert(out, "created=" .. profile.created)
			table.insert(out, "updated=" .. profile.updated)
			table.insert(out, "data=" .. (string.gsub(profile.data or "", "\n", "|")))
		end
		fileOk = writeTextFile(FILE_NAME, table.concat(out, "\n"))
		return fileOk
	end

	local function loadFromFile()
		profiles = {}
		active = nil
		local text = readTextFile(FILE_NAME)
		loadedFromFile = text ~= nil
		if text then
			local current = nil
			for line in string.gmatch(text, "[^\r\n]+") do
				if line == "[profile]" then
					current = { name = "", created = stampNow(), updated = stampNow(), data = "" }
					table.insert(profiles, current)
				elseif current then
					local key, value = string.match(line, "^([%w_]+)=(.*)$")
					if key == "name" then
						current.name = sanitizeName(value)
					elseif key == "created" then
						current.created = value
					elseif key == "updated" then
						current.updated = value
					elseif key == "data" then
						current.data = (string.gsub(value, "|", "\n"))
					end
				else
					local key, value = string.match(line, "^([%w_]+)=(.*)$")
					if key == "active" then
						active = sanitizeName(value)
					end
				end
			end
		end
		local seen = {}
		for index = #profiles, 1, -1 do
			local profile = profiles[index]
			local settings, clean = cleanConfigText(profile.data)
			if profile.name == "" or seen[profile.name] or settings == 0 then
				table.remove(profiles, index)
			else
				seen[profile.name] = true
				profile.data = clean
			end
		end
		if #profiles == 0 then
			profiles = { { name = "Default", created = stampNow(), updated = stampNow(), data = serializeState() } }
			active = "Default"
			loadedFromFile = false
		end
		if not active or not seen[active] then
			active = profiles[1].name
		end
	end

	function cfg.list()
		return profiles
	end

	function cfg.activeName()
		return active
	end

	function cfg.get(name)
		return (find(name))
	end

	function cfg.subscribe(fn)
		if type(fn) == "function" then
			table.insert(listeners, fn)
		end
	end

	function cfg.info()
		return {
			count = #profiles,
			active = active,
			fileName = FILE_NAME,
			hasFiles = type(writefile) == "function",
			loadedFromFile = loadedFromFile,
			fileOk = fileOk,
		}
	end

	function cfg.uniqueName(base)
		return uniqueName(base)
	end

	function cfg.settingCount(name)
		local profile = find(name)
		if not profile then
			return 0
		end
		local count = 0
		for line in string.gmatch(profile.data or "", "[^\r\n]+") do
			local key = string.match(line, "^([%w_]+)=")
			if key and key ~= "xtraa" then
				count = count + 1
			end
		end
		return count
	end

	-- new(name): a new configuration with the current settings becomes active.
	function cfg.new(name)
		local clean = sanitizeName(name)
		if clean == "" then
			return false, "empty"
		end
		if find(clean) then
			return false, "exists"
		end
		local profile = { name = clean, created = stampNow(), updated = stampNow(), data = serializeState() }
		table.insert(profiles, profile)
		active = clean
		persist()
		changed()
		return true, clean
	end

	function cfg.rename(oldName, newName)
		local profile = find(oldName)
		if not profile then
			return false, "missing"
		end
		local clean = sanitizeName(newName)
		if clean == "" then
			return false, "empty"
		end
		if clean == oldName then
			return true, clean
		end
		if find(clean) then
			return false, "exists"
		end
		profile.name = clean
		if active == oldName then
			active = clean
		end
		persist()
		changed()
		return true, clean
	end

	function cfg.duplicate(name)
		local profile, index = find(name)
		if not profile then
			return false, "missing"
		end
		local newName = uniqueName(profile.name .. " Copy")
		local copy = { name = newName, created = stampNow(), updated = stampNow(), data = profile.data }
		table.insert(profiles, (index or #profiles) + 1, copy)
		persist()
		changed()
		return true, newName
	end

	-- delete(name): removing the active configuration activates the first remaining one.
	function cfg.delete(name)
		if #profiles <= 1 then
			return false, "last"
		end
		local profile, index = find(name)
		if not profile then
			return false, "missing"
		end
		table.remove(profiles, index)
		local switched = nil
		if active == name then
			active = profiles[1].name
			switched = active
			state = parseState(profiles[1].data)
			if applyStateToUi then
				applyStateToUi()
			end
			if saveSettings then
				saveSettings(true)
			else
				persist()
			end
		else
			persist()
		end
		changed()
		return true, switched
	end

	-- save(name): the current settings are stored in that configuration, which becomes active.
	function cfg.save(name)
		local profile = find(name)
		if not profile then
			return false, "missing"
		end
		active = profile.name
		if saveSettings then
			saveSettings(true)
		else
			profile.data = serializeState()
			profile.updated = stampNow()
			persist()
		end
		changed()
		return true, profile.name
	end

	-- load(name): apply a configuration and make it active.
	function cfg.load(name)
		local profile = find(name)
		if not profile then
			return false, "missing"
		end
		state = parseState(profile.data)
		active = profile.name
		if applyStateToUi then
			applyStateToUi()
		end
		if saveSettings then
			saveSettings(true)
		else
			persist()
		end
		changed()
		return true, profile.name
	end

	-- syncActive runs after every settings save: the active configuration follows the state.
	function cfg.syncActive()
		local profile = find(active)
		if not profile then
			return
		end
		local data = serializeState()
		if profile.data ~= data then
			profile.data = data
			profile.updated = stampNow()
		end
		persist()
		changed()
	end

	local function slug(name)
		local clean = string.gsub(tostring(name or "Config"), "[^%w_%-]", "_")
		clean = string.gsub(clean, "_+", "_")
		clean = string.gsub(clean, "^_+", "")
		clean = string.gsub(clean, "_+$", "")
		if clean == "" then
			clean = "Config"
		end
		return clean
	end

	function cfg.exportText(name)
		local profile = find(name)
		if not profile then
			return nil
		end
		local lines = {
			"# XTRAA V2 configuration export",
			"# name: " .. profile.name,
			"# created: " .. profile.created,
			"# updated: " .. profile.updated,
			"# exported: " .. (dateText("%Y-%m-%d %H:%M:%S") or stampNow()),
		}
		table.insert(lines, profile.data or "")
		return table.concat(lines, "\n")
	end

	-- export(name): write XTRAA_Export_<slug>.cfg and copy the same text.
	function cfg.export(name)
		local profile = find(name)
		if not profile then
			return false, "missing"
		end
		local text = cfg.exportText(name)
		local fileName = EXPORT_PREFIX .. slug(profile.name) .. ".cfg"
		local wrote = writeTextFile(fileName, text)
		local copied = false
		if type(setclipboard) == "function" then
			copied = pcall(setclipboard, text) and true or false
		end
		return true, fileName, wrote, copied, text
	end

	function cfg.importText(text)
		local raw = tostring(text or "")
		local headerName = nil
		for line in string.gmatch(raw, "[^\r\n]+") do
			local found = string.match(line, "^#%s*name:%s*(.-)%s*$")
			if found and found ~= "" then
				headerName = found
				break
			end
		end
		local settings, clean = cleanConfigText(raw)
		if settings == 0 then
			return false, "invalid"
		end
		local name = uniqueName(headerName or "Imported Config")
		local profile = { name = name, created = stampNow(), updated = stampNow(), data = clean }
		table.insert(profiles, profile)
		persist()
		changed()
		return true, name
	end

	loadFromFile()
	return cfg
end)()

-- ============================================================================
-- Hitbox Editor client (V2.hitbox)
-- The client draws the live preview and the on-screen outlines only. Every
-- change to a character is done by the server script XTRAA_Hitbox.server.luau
-- (ServerScriptService, own experience or private test session). When that
-- service is missing or not authorized, the Hitbox page stays locked and
-- nothing here touches a character in a game you do not control.
-- ============================================================================
V2.hitbox = (function()
	local SERVICE_NAME = "XTRAA_Hitbox"
	local EVENT_NAME = "XTRAA_HitboxChanged"
	local hb = {
		connected = false,
		authorized = false,
		reason = "Not checked yet",
		lastError = nil,
		note = "",
		version = nil,
		studio = false,
		privateServer = false,
		players = {},
		state = { enabled = false, width = 4, height = 6, depth = 2, preset = "Default", revision = 0 },
		revision = 0,
		applyToggle = nil,
	}
	local listeners = {}
	local remote = nil
	local eventConn = nil
	local wiredEvent = nil
	local storageConn = nil
	local started = false
	local quiet = false

	local function changed()
		for _, fn in ipairs(listeners) do
			pcall(fn)
		end
	end

	function hb.subscribe(fn)
		table.insert(listeners, fn)
	end

	function hb.presetList()
		return HITBOX_PRESETS
	end

	function hb.presetNamed(id)
		for _, preset in ipairs(HITBOX_PRESETS) do
			if preset.id == id then
				return preset
			end
		end
		return nil
	end

	local function getStorage()
		local ok, storage = pcall(function()
			return game:GetService("ReplicatedStorage")
		end)
		if ok then
			return storage
		end
		return nil
	end

	local function wire()
		local storage = getStorage()
		if storage == nil then
			return
		end
		local okRemote, foundRemote = pcall(function()
			return storage:FindFirstChild(SERVICE_NAME)
		end)
		if okRemote and foundRemote ~= nil and foundRemote ~= remote then
			remote = foundRemote
		end
		if wiredEvent == nil then
			local okEvent, foundEvent = pcall(function()
				return storage:FindFirstChild(EVENT_NAME)
			end)
			if okEvent and foundEvent ~= nil then
				wiredEvent = foundEvent
				pcall(function()
					eventConn = foundEvent.OnClientEvent:Connect(function(payload)
						if destroyed then
							return
						end
						hb.receive(payload)
					end)
				end)
			end
		end
		if storageConn == nil then
			pcall(function()
				storageConn = storage.ChildAdded:Connect(function(child)
					if destroyed then
						return
					end
					if child.Name == SERVICE_NAME or child.Name == EVENT_NAME then
						wire()
						if child.Name == SERVICE_NAME then
							hb.refresh()
						end
					end
				end)
			end)
		end
	end

	local function resetLocked(reason)
		hb.connected = false
		hb.authorized = false
		hb.reason = reason
		hb.players = {}
		hb.state.enabled = false
		if hb.applyToggle then
			hb.applyToggle:Set(false, true)
		end
	end

	function hb.applyStatus(resp)
		if type(resp) ~= "table" then
			hb.connected = remote ~= nil
			hb.authorized = false
			hb.reason = "The hitbox server sent an unexpected reply."
			return
		end
		hb.version = resp.version
		hb.studio = resp.studio == true
		hb.privateServer = resp.privateServer == true
		if resp.authorized ~= true then
			hb.connected = true
			hb.authorized = false
			hb.reason = tostring(resp.reason or "The hitbox server did not authorize this session.")
			hb.players = {}
			hb.state.enabled = false
			if hb.applyToggle then
				hb.applyToggle:Set(false, true)
			end
			return
		end
		hb.connected = true
		hb.authorized = true
		hb.reason = ""
		if resp.ok ~= true then
			-- Authorized, but that one change was refused (bad sizes, unknown player...).
			hb.lastError = tostring(resp.reason or "The hitbox server refused that change.")
			return
		end
		hb.lastError = nil
		hb.note = tostring(resp.accessNote or "")
		local server = resp.state
		if type(server) == "table" then
			hb.state = {
				enabled = server.enabled == true,
				width = tonumber(server.width) or HITBOX_DEFAULTS.hitboxWidth,
				height = tonumber(server.height) or HITBOX_DEFAULTS.hitboxHeight,
				depth = tonumber(server.depth) or HITBOX_DEFAULTS.hitboxDepth,
				preset = tostring(server.preset or "Default"),
				revision = tonumber(server.revision) or 0,
			}
		end
		if type(resp.players) == "table" then
			hb.players = resp.players
		end
		hb.revision = hb.state.revision
		if hb.applyToggle then
			hb.applyToggle:Set(hb.state.enabled == true, true)
		end
	end

	function hb.receive(payload)
		if destroyed then
			return
		end
		hb.applyStatus(payload)
		changed()
	end

	function hb.refresh()
		if destroyed then
			return false
		end
		wire()
		if remote == nil then
			resetLocked("The server script XTRAA_Hitbox.server.luau is not running in this place.")
			changed()
			return false
		end
		local ok, resp = pcall(function()
			return remote:InvokeServer("status")
		end)
		if not ok then
			resetLocked("The hitbox server did not answer.")
			changed()
			return false
		end
		hb.applyStatus(resp)
		changed()
		return hb.authorized
	end

	function hb.request(action, payload)
		if destroyed then
			return false
		end
		wire()
		if remote == nil then
			hb.refresh()
			return false
		end
		local ok, resp = pcall(function()
			return remote:InvokeServer(action, payload)
		end)
		if not ok then
			resetLocked("The hitbox server did not answer.")
			changed()
			return false
		end
		hb.applyStatus(resp)
		changed()
		return hb.authorized and type(resp) == "table" and resp.ok == true
	end

	-- pushConfig sends the saved editor sizes to the server (Apply and the player
	-- selection stay server-owned and are never sent from here).
	function hb.pushConfig()
		if quiet or destroyed or not hb.authorized then
			return
		end
		hb.request("setConfig", {
			width = state.hitboxWidth,
			height = state.hitboxHeight,
			depth = state.hitboxDepth,
			preset = state.hitboxPreset,
		})
	end

	function hb.onStateChanged(key)
		if destroyed then
			return
		end
		if key == "hitboxPreset" then
			local dims = hb.presetNamed(state.hitboxPreset)
			if dims then
				state.hitboxWidth = dims.width
				state.hitboxHeight = dims.height
				state.hitboxDepth = dims.depth
				for _, dimKey in ipairs({ "hitboxWidth", "hitboxHeight", "hitboxDepth" }) do
					local stepper = V2.reg.steppersByKey[dimKey]
					if stepper then
						stepper:Set(state[dimKey], true)
					end
				end
				hb.pushConfig()
			end
		elseif key == "hitboxWidth" or key == "hitboxHeight" or key == "hitboxDepth" then
			-- A manual size change makes the preset Custom, or matches a preset again.
			local matched = "Custom"
			for _, preset in ipairs(HITBOX_PRESETS) do
				if preset.width == state.hitboxWidth and preset.height == state.hitboxHeight and preset.depth == state.hitboxDepth then
					matched = preset.id
					break
				end
			end
			if state.hitboxPreset ~= matched then
				state.hitboxPreset = matched
				local segmented = V2.reg.segmentsByKey.hitboxPreset
				if segmented then
					segmented:Set(matched, true)
				end
			end
			hb.pushConfig()
		end
		changed()
	end

	function hb.syncFromState()
		-- After a loaded configuration or a reset: refresh the page and, when the server
		-- is connected, send the editor sizes (Apply and the selection stay server-owned).
		-- The sizes decide the preset label, so a saved file with an old label stays true.
		local matched = "Custom"
		for _, preset in ipairs(HITBOX_PRESETS) do
			if preset.width == state.hitboxWidth and preset.height == state.hitboxHeight and preset.depth == state.hitboxDepth then
				matched = preset.id
				break
			end
		end
		if state.hitboxPreset ~= matched then
			state.hitboxPreset = matched
			local segmented = V2.reg.segmentsByKey.hitboxPreset
			if segmented then
				segmented:Set(matched, true)
			end
		end
		changed()
		hb.pushConfig()
	end

	function hb.setApplyToggle(toggle)
		hb.applyToggle = toggle
		if toggle then
			toggle:Set(hb.authorized and hb.state.enabled == true, true)
		end
	end

	function hb.onApplyToggle(value)
		if destroyed then
			return
		end
		value = value == true
		if not hb.authorized then
			if hb.applyToggle then
				hb.applyToggle:Set(false, true)
			end
			V2.alert("warning", "Hitbox server locked", tostring(hb.reason or "The hitbox service is not authorized in this place."))
			return
		end
		local ok = hb.request("setConfig", { enabled = value })
		if ok then
			if V2.logEvent then
				V2.logEvent(value and "Hitboxes applied to selected players" or "Hitboxes removed from selected players", "change")
			end
			V2.alert(value and "success" or "info", value and "Hitboxes applied" or "Hitboxes removed",
				value and "Every selected player now has the edited hitbox." or "Selected characters are back to their original hitbox.")
		else
			if hb.applyToggle then
				hb.applyToggle:Set(hb.authorized and hb.state.enabled == true, true)
			end
			if hb.authorized then
				V2.alert("warning", "Hitbox change refused", tostring(hb.lastError or "Try again."))
			end
		end
	end

	function hb.setSelected(userId, value)
		if destroyed then
			return
		end
		local ok = hb.request("select", { userId = userId, selected = value == true })
		if not ok and hb.authorized then
			V2.alert("warning", "Player not selected", tostring(hb.lastError or "Try again."))
		end
	end

	function hb.setAll(value)
		if destroyed then
			return
		end
		local ok = hb.request("select", value and { selectAll = true } or { selectNone = true })
		if not ok and hb.authorized then
			V2.alert("warning", "Selection not changed", tostring(hb.lastError or "Try again."))
		end
	end

	function hb.resetServer(showAlert)
		if destroyed or not hb.authorized then
			return
		end
		local ok = hb.request("reset")
		if showAlert then
			if ok then
				V2.alert("success", "Hitbox settings reset", "The Default preset is back and every edited hitbox was removed.")
			elseif hb.authorized then
				V2.alert("warning", "Reset refused", tostring(hb.lastError or "Try again."))
			end
		end
	end

	function hb.resetAll()
		if destroyed then
			return
		end
		quiet = true
		for key, value in pairs(HITBOX_DEFAULTS) do
			if state[key] ~= value then
				setState(key, value, { silent = true })
			end
		end
		quiet = false
		markDirty()
		changed()
		if hb.authorized then
			hb.resetServer(true)
		else
			V2.alert("success", "Hitbox settings reset", "Default preset, colors and switches are back.")
		end
		if V2.logEvent then
			V2.logEvent("Hitbox settings reset to defaults", "change")
		end
	end

	function hb.start()
		if started or destroyed then
			return
		end
		started = true
		wire()
		task.spawn(function()
			if destroyed then
				return
			end
			hb.refresh()
		end)
	end

	function hb.destroy()
		if eventConn then
			pcall(function()
				eventConn:Disconnect()
			end)
			eventConn = nil
		end
		if storageConn then
			pcall(function()
				storageConn:Disconnect()
			end)
			storageConn = nil
		end
	end

	return hb
end)()

-- The XTRAA Christmas mark: a sharp angular X with a metallic rim, an icy arm, a crimson arm and a chrome core.
local function makeLogoX(parent, size, x, y, name)
	local root = new("Frame", parent, {
		Name = name or "XtraaLogo",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x or 0, y or 0),
		Size = UDim2.fromOffset(size, size),
		Active = false,
	})
	local c = size * 0.5
	local barW = math.max(3, math.floor(size * 0.235 + 0.5))
	local barH = math.floor(size * 1.02 + 0.5)
	local cornerSize = math.max(1, math.floor(size * 0.055 + 0.5))

	for index, data in ipairs({
		{ name = "GlowRed", color = P.Crimson, alpha = 0.86, px = 0.7, py = 0.7 },
		{ name = "GlowIce", color = P.IceDeep, alpha = 0.88, px = 1.3, py = 0.7 },
	}) do
		local glow = new("Frame", root, {
			Name = data.name,
			BackgroundColor3 = data.color,
			BackgroundTransparency = data.alpha,
			BorderSizePixel = 0,
			Active = false,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(c * data.px, c * data.py),
			Size = UDim2.fromOffset(math.floor(size * 0.96 + 0.5), math.floor(size * 0.96 + 0.5)),
		})
		addCorner(glow, math.floor(size * 0.5 + 0.5))
	end
	for _, angle in ipairs({ 42, -42 }) do
		local rim = new("Frame", root, {
			Name = "Rim",
			BackgroundColor3 = Color3.fromRGB(3, 5, 9),
			BackgroundTransparency = 0.16,
			BorderSizePixel = 0,
			Active = false,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(c + math.max(1, size * 0.02), c + math.max(2, size * 0.04)),
			Size = UDim2.fromOffset(barW + math.max(2, math.floor(size * 0.055 + 0.5)), barH + math.max(1, math.floor(size * 0.02 + 0.5))),
			Rotation = angle,
		})
		addCorner(rim, cornerSize + 1)
	end
	for index, angle in ipairs({ 42, -42 }) do
		local bar = new("Frame", root, {
			Name = index == 1 and "ArmIce" or "ArmRed",
			BackgroundColor3 = P.White,
			BorderSizePixel = 0,
			Active = false,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(c, c),
			Size = UDim2.fromOffset(barW, barH),
			Rotation = angle,
		})
		addCorner(bar, cornerSize)
		if index == 1 then
			new("UIGradient", bar, {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(242, 251, 255)),
					ColorSequenceKeypoint.new(0.5, P.Ice),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(32, 108, 188)),
				}),
				Rotation = 0,
			})
		else
			new("UIGradient", bar, {
				Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 154, 164)),
					ColorSequenceKeypoint.new(0.5, P.Crimson),
					ColorSequenceKeypoint.new(1, Color3.fromRGB(122, 14, 32)),
				}),
				Rotation = 0,
			})
		end
		local bevel = new("Frame", root, {
			Name = "Bevel",
			BackgroundColor3 = P.White,
			BackgroundTransparency = 0.34,
			BorderSizePixel = 0,
			Active = false,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(c - barW * 0.26, c - math.max(1, size * 0.01)),
			Size = UDim2.fromOffset(math.max(1, math.floor(barW * 0.17 + 0.5)), math.floor(barH * 0.84 + 0.5)),
			Rotation = angle,
		})
		addCorner(bevel, math.max(1, math.floor(cornerSize * 0.5)))
		local shade = new("Frame", root, {
			Name = "Shade",
			BackgroundColor3 = Color3.fromRGB(4, 6, 12),
			BackgroundTransparency = 0.58,
			BorderSizePixel = 0,
			Active = false,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(c + barW * 0.36, c + math.max(1, size * 0.02)),
			Size = UDim2.fromOffset(math.max(1, math.floor(barW * 0.17 + 0.5)), math.floor(barH * 0.8 + 0.5)),
			Rotation = angle,
		})
		addCorner(shade, math.max(1, math.floor(cornerSize * 0.5)))
	end
	local core = new("Frame", root, {
		Name = "Core",
		BackgroundColor3 = P.White,
		BorderSizePixel = 0,
		Active = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(c, c),
		Size = UDim2.fromOffset(math.max(2, math.floor(size * 0.2 + 0.5)), math.max(2, math.floor(size * 0.2 + 0.5))),
		Rotation = 45,
	})
	addCorner(core, math.max(1, math.floor(size * 0.035 + 0.5)))
	new("UIGradient", core, {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, P.White),
			ColorSequenceKeypoint.new(0.55, P.Silver),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(138, 156, 178)),
		}),
		Rotation = 45,
	})
	return root
end

-- The XTRAA V2 wordmark: metallic silver letters with a crimson-to-ice V2 tag and a thin glowing underline.
local function makeWordmark(parent, x, y, scale, name)
	scale = scale or 1
	local root = new("Frame", parent, {
		Name = name or "Wordmark",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(math.floor(150 * scale + 0.5), math.floor(46 * scale + 0.5)),
		Active = false,
	})
	local word = label(root, "Word", CONFIG.Name, 0, 0, math.floor(112 * scale + 0.5), math.floor(38 * scale + 0.5), math.floor(27 * scale + 0.5), P.White, true)
	word.Font = FONT_BLACK
	local wordGradient = new("UIGradient", word, {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.42, Color3.fromRGB(214, 226, 240)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(0.72, Color3.fromRGB(190, 206, 226)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(232, 240, 250)),
		}),
		Rotation = 0,
	})
	new("UIStroke", word, {
		Color = Color3.fromRGB(6, 8, 13),
		Thickness = math.max(1, scale * 1.3),
		Transparency = 0.2,
	})
	local tag = label(root, "Tag", CONFIG.Tag, math.floor(97 * scale + 0.5), math.floor(5 * scale + 0.5), math.floor(52 * scale + 0.5), math.floor(30 * scale + 0.5), math.floor(21 * scale + 0.5), P.White, true)
	tag.Font = FONT_BLACK
	new("UIGradient", tag, {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 140, 150)),
			ColorSequenceKeypoint.new(0.45, Color3.fromRGB(226, 58, 78)),
			ColorSequenceKeypoint.new(0.8, Color3.fromRGB(255, 122, 134)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(125, 211, 252)),
		}),
		Rotation = 0,
	})
	new("UIStroke", tag, {
		Color = Color3.fromRGB(6, 8, 13),
		Thickness = math.max(1, scale * 1.1),
		Transparency = 0.25,
	})
	local underline = new("Frame", root, {
		Name = "Underline",
		BackgroundColor3 = P.White,
		BorderSizePixel = 0,
		Active = false,
		Position = UDim2.fromOffset(math.floor(1 * scale + 0.5), math.floor(37 * scale + 0.5)),
		Size = UDim2.fromOffset(math.floor(122 * scale + 0.5), math.max(1, math.floor(2 * scale + 0.5))),
	})
	new("UIGradient", underline, {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(226, 58, 78)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(125, 211, 252)),
		}),
		Rotation = 0,
	})
	return { root = root, word = word, tag = tag, wordGradient = wordGradient }
end

-- ============================================================================
-- Control builders
-- ============================================================================
local function makeToggle(parent, x, y, value, onChange, name, registry)
	local button = new("TextButton", parent, {
		Name = name or "Toggle",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Active = true,
		Position = UDim2.fromOffset(x - 4, y - 4),
		Size = UDim2.fromOffset(52, 32),
	})
	local track = frame(button, "Track", 4, 4, 44, 24, P.TrackOff, 12)
	local trackStroke = addStroke(track, P.Border, 0.88)
	local knob = frame(track, "Knob", 3, 3, 18, 18, P.Knob, 9)
	local knobStroke = addStroke(knob, P.Silver, 0.45, 1)

	local toggle = {
		Value = value == true,
		OnChanged = onChange,
		Button = button,
		Track = track,
		Knob = knob,
	}

	function toggle:Refresh(withAnim)
		local duration = (withAnim and state.animations) and 0.16 or 0
		animate(track, duration, {
			BackgroundColor3 = self.Value and theme.Accent or P.TrackOff,
		})
		animate(knob, duration, {
			Position = self.Value and UDim2.fromOffset(23, 3) or UDim2.fromOffset(3, 3),
		})
	end

	function toggle:Set(newValue, silent)
		newValue = newValue == true
		if self.Value == newValue then
			return
		end
		self.Value = newValue
		self:Refresh(true)
		if not silent and self.OnChanged then
			self.OnChanged(newValue)
		end
		if not silent and V2.sounds then
			V2.sounds.play(newValue and "toggleOn" or "toggleOff")
		end
	end

	button.Activated:Connect(function()
		if destroyed then
			return
		end
		toggle:Set(not toggle.Value)
	end)
	button.MouseEnter:Connect(function()
		if destroyed then
			return
		end
		trackStroke.Transparency = 0.5
		knobStroke.Transparency = 0.15
	end)
	button.MouseLeave:Connect(function()
		if destroyed then
			return
		end
		trackStroke.Transparency = 0.88
		knobStroke.Transparency = 0.45
	end)

	toggle:Refresh(false)
	table.insert(registry or allToggles, toggle)
	return toggle
end

local function makeSegmented(parent, x, y, width, height, options, value, onChange, textSize, name)
	local holder = frame(parent, name or "Segmented", x, y, width, height, P.Field, 9)
	addStroke(holder, P.Border, 0.9)
	local count = #options
	local gap = 3
	local buttonWidth = (width - 8 - gap * (count - 1)) / count

	local segmented = {
		Value = value,
		OnChanged = onChange,
		Buttons = {},
	}

	for index, option in ipairs(options) do
		local optionValue = type(option) == "table" and option.value or option
		local optionLabel = type(option) == "table" and option.label or tostring(option)
		local button = new("TextButton", holder, {
			Name = "Option_" .. tostring(optionValue),
			Text = optionLabel,
			Font = FONT_BOLD,
			TextSize = textSize or 10,
			AutoButtonColor = false,
			Selectable = false,
			Active = true,
			BorderSizePixel = 0,
			BackgroundColor3 = P.Tile,
			TextColor3 = P.Subtext,
			Position = UDim2.fromOffset(4 + (index - 1) * (buttonWidth + gap), 4),
			Size = UDim2.fromOffset(buttonWidth, height - 8),
		})
		addCorner(button, 6)
		table.insert(segmented.Buttons, { value = optionValue, button = button })

		button.Activated:Connect(function()
			if destroyed then
				return
			end
			if segmented.Value ~= optionValue then
				segmented:Set(optionValue)
				if V2.sounds then
					V2.sounds.play("click")
				end
			end
		end)
		button.MouseEnter:Connect(function()
			if destroyed or segmented.Value == optionValue then
				return
			end
			animate(button, 0.12, { BackgroundColor3 = P.TileHover })
		end)
		button.MouseLeave:Connect(function()
			if destroyed or segmented.Value == optionValue then
				return
			end
			animate(button, 0.12, { BackgroundColor3 = P.Tile })
		end)
	end

	function segmented:Refresh()
		for _, entry in ipairs(self.Buttons) do
			local active = entry.value == self.Value
			entry.button.BackgroundColor3 = active and theme.Accent or P.Tile
			entry.button.TextColor3 = active and P.White or P.Subtext
		end
	end

	function segmented:Set(newValue, silent)
		if self.Value == newValue then
			return
		end
		self.Value = newValue
		self:Refresh()
		if not silent and self.OnChanged then
			self.OnChanged(newValue)
		end
	end

	segmented:Refresh()
	table.insert(themeRefreshers, function()
		segmented:Refresh()
	end)
	return segmented
end

local function makeStepper(parent, x, y, width, height, options)
	local holder = frame(parent, options.name or "Stepper", x, y, width, height, P.Field, 9)
	addStroke(holder, P.Border, 0.9)
	local buttonWidth = 30

	local stepper

	local function arrowButton(buttonName, textValue, px, atLimit)
		local button = new("TextButton", holder, {
			Name = buttonName,
			Text = textValue,
			Font = FONT_BOLD,
			TextSize = 16,
			TextColor3 = P.Subtext,
			AutoButtonColor = false,
			Selectable = false,
			Active = true,
			BorderSizePixel = 0,
			BackgroundColor3 = P.TileHover,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(px, 2),
			Size = UDim2.fromOffset(buttonWidth, height - 4),
		})
		addCorner(button, 7)
		button.MouseEnter:Connect(function()
			if destroyed or atLimit() then
				return
			end
			animate(button, 0.1, { BackgroundTransparency = 0, TextColor3 = P.Text })
		end)
		button.MouseLeave:Connect(function()
			if destroyed then
				return
			end
			animate(button, 0.1, { BackgroundColor3 = P.TileHover, BackgroundTransparency = 1 })
			button.TextColor3 = atLimit() and P.Faint or P.Subtext
		end)
		button.MouseButton1Down:Connect(function()
			if destroyed or atLimit() then
				return
			end
			animate(button, 0.06, { BackgroundColor3 = P.Tile, BackgroundTransparency = 0 })
		end)
		button.MouseButton1Up:Connect(function()
			if destroyed then
				return
			end
			animate(button, 0.1, { BackgroundColor3 = P.TileHover })
		end)
		return button
	end

	local minus = arrowButton("Down", "-", 2, function()
		return stepper ~= nil and stepper.Value <= stepper.Min
	end)
	local plus = arrowButton("Up", "+", width - buttonWidth - 2, function()
		return stepper ~= nil and stepper.Value >= stepper.Max
	end)
	local valueLabel = label(holder, "Value", "", buttonWidth, 0, width - buttonWidth * 2, height, 11, P.Text, true, CENTER)

	stepper = {
		Value = options.value,
		Min = options.min,
		Max = options.max,
		Step = options.step,
		Format = options.format or tostring,
		OnChanged = options.onChange,
		Minus = minus,
		Plus = plus,
		Label = valueLabel,
	}

	function stepper:Refresh()
		self.Label.Text = self.Format(self.Value)
		local atMin = self.Value <= self.Min
		local atMax = self.Value >= self.Max
		self.Minus.TextColor3 = atMin and P.Faint or P.Subtext
		self.Plus.TextColor3 = atMax and P.Faint or P.Subtext
		if atMin then
			self.Minus.BackgroundColor3 = P.TileHover
			self.Minus.BackgroundTransparency = 1
		end
		if atMax then
			self.Plus.BackgroundColor3 = P.TileHover
			self.Plus.BackgroundTransparency = 1
		end
	end

	function stepper:Set(newValue, silent)
		local steps = math.floor((newValue - self.Min) / self.Step + 0.5)
		local snapped = math.clamp(self.Min + steps * self.Step, self.Min, self.Max)
		if self.Value == snapped then
			return
		end
		self.Value = snapped
		self:Refresh()
		if not silent and self.OnChanged then
			self.OnChanged(snapped)
		end
	end

	local function bump(direction)
		if destroyed then
			return
		end
		local previous = stepper.Value
		stepper:Set(stepper.Value + direction * stepper.Step)
		if stepper.Value ~= previous and V2.sounds then
			V2.sounds.play("click", { speed = 1.08 })
		end
	end

	minus.Activated:Connect(function()
		bump(-1)
	end)
	plus.Activated:Connect(function()
		bump(1)
	end)

	stepper:Refresh()
	return stepper
end

local function makeSwatches(parent, x, y, value, onChange, name)
	local swatchSize, gap = 26, 8
	local count = #SWATCHES
	local width = count * swatchSize + (count - 1) * gap
	local holder = frame(parent, name or "Swatches", x, y, width, swatchSize, P.Field, 0, 1)

	local swatches = {
		Value = value,
		OnChanged = onChange,
		Buttons = {},
	}

	for index, swatch in ipairs(SWATCHES) do
		local button = new("TextButton", holder, {
			Name = "Swatch_" .. swatch.Name,
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			Active = true,
			BorderSizePixel = 0,
			BackgroundColor3 = hexColor(swatch.Hex),
			Position = UDim2.fromOffset((index - 1) * (swatchSize + gap), 0),
			Size = UDim2.fromOffset(swatchSize, swatchSize),
		})
		addCorner(button, 8)
		local stroke = addStroke(button, P.Border, 0.85)
		table.insert(swatches.Buttons, { hex = swatch.Hex, button = button, stroke = stroke })

		button.Activated:Connect(function()
			if destroyed then
				return
			end
			if swatches.Value ~= swatch.Hex then
				swatches:Set(swatch.Hex)
				if V2.sounds then
					V2.sounds.play("dropdown")
				end
			end
		end)
		button.MouseEnter:Connect(function()
			if destroyed then
				return
			end
			if swatches.Value ~= swatch.Hex then
				stroke.Color = P.White
				stroke.Transparency = 0.45
			end
		end)
		button.MouseLeave:Connect(function()
			if destroyed then
				return
			end
			if swatches.Value ~= swatch.Hex then
				stroke.Color = P.Border
				stroke.Transparency = 0.85
			end
		end)
		V2.attachTooltip(button, swatch.Name, true)
	end

	function swatches:Refresh()
		for _, entry in ipairs(self.Buttons) do
			local selected = entry.hex == self.Value
			entry.stroke.Color = selected and P.White or P.Border
			entry.stroke.Transparency = selected and 0 or 0.85
			entry.stroke.Thickness = selected and 2 or 1
		end
	end

	function swatches:Set(newValue, silent)
		if self.Value == newValue then
			return
		end
		self.Value = newValue
		self:Refresh()
		if not silent and self.OnChanged then
			self.OnChanged(newValue)
		end
	end

	swatches:Refresh()
	return swatches
end

local function makeButton(parent, x, y, width, height, textValue, style, onClick, name, clickSound)
	local primary = style == "primary"
	local danger = style == "danger"
	local button = new("TextButton", parent, {
		Name = name or ("Button_" .. textValue),
		Text = textValue,
		Font = FONT_BOLD,
		TextSize = 12,
		AutoButtonColor = false,
		Selectable = false,
		Active = true,
		BorderSizePixel = 0,
		TextColor3 = primary and P.White or (danger and P.RoseText or P.Text),
		BackgroundColor3 = primary and theme.Accent or P.Tile,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(width, height),
	})
	addCorner(button, 10)
	local stroke = addStroke(
		button,
		primary and mixColor(theme.Accent, Color3.fromRGB(255, 255, 255), 0.45) or (danger and P.Rose or P.Border),
		primary and 0.55 or (danger and 0.65 or 0.9)
	)

	local info = { button = button, primary = primary, danger = danger, stroke = stroke, hovered = false, pressed = false }

	function info:Refresh()
		if not self.primary then
			return
		end
		if self.pressed then
			self.button.BackgroundColor3 = mixColor(theme.Accent, Color3.fromRGB(0, 0, 0), 0.14)
		else
			self.button.BackgroundColor3 = self.hovered and theme.AccentHover or theme.Accent
		end
		self.stroke.Color = mixColor(theme.Accent, Color3.fromRGB(255, 255, 255), 0.45)
	end

	function info:SetPressed(down)
		self.pressed = down
		animate(button, 0.06, { TextTransparency = down and 0.25 or 0 })
		if self.primary then
			self:Refresh()
			return
		end
		if down then
			animate(button, 0.06, { BackgroundColor3 = self.danger and Color3.fromRGB(42, 19, 29) or P.Field })
		else
			local hoverColor = self.danger and Color3.fromRGB(58, 28, 40) or P.TileHover
			animate(button, 0.1, { BackgroundColor3 = self.hovered and hoverColor or P.Tile })
		end
	end

	button.MouseEnter:Connect(function()
		if destroyed then
			return
		end
		info.hovered = true
		if primary then
			info:Refresh()
		elseif danger then
			animate(button, 0.12, { BackgroundColor3 = Color3.fromRGB(58, 28, 40) })
		else
			animate(button, 0.12, { BackgroundColor3 = P.TileHover })
		end
	end)
	button.MouseLeave:Connect(function()
		if destroyed then
			return
		end
		info.hovered = false
		if info.pressed then
			info.pressed = false
			animate(button, 0.1, { TextTransparency = 0 })
		end
		if primary then
			info:Refresh()
		else
			animate(button, 0.12, { BackgroundColor3 = P.Tile })
		end
	end)
	button.MouseButton1Down:Connect(function()
		if destroyed then
			return
		end
		info:SetPressed(true)
	end)
	button.MouseButton1Up:Connect(function()
		if destroyed then
			return
		end
		info:SetPressed(false)
	end)
	button.Activated:Connect(function()
		if destroyed then
			return
		end
		if clickSound ~= false and V2.sounds then
			V2.sounds.play(clickSound or "click")
		end
		if onClick then
			onClick()
		end
	end)

	if primary then
		table.insert(themeRefreshers, function()
			info:Refresh()
		end)
	end
	return button
end

local function makeCard(parent, name, x, y, width, height, titleValue, iconKind)
	local card = frame(parent, name, x, y, width, height, P.Card, 16)
	new("UIGradient", card, {
		Color = colorPair(P.CardTop, P.CardBottom),
		Rotation = 90,
	})
	addStroke(card, P.Border, 0.9)
	if titleValue then
		local _, titleParts = makeIcon(card, iconKind or "spark", 16, 12, 17, P.Icon)
		bindIcon(titleParts, false)
		label(card, "Title", titleValue, 39, 9, width - 110, 23, 13, P.Text, true)
	end
	return card
end

-- Compact text button for dense rows (Config Manager, Keybinds, Error Logs).
V2.smallButtons = {}
V2.makeSmallButton = function(parent, x, y, width, height, textValue, style, onClick, name, clickSound)
	local primary = style == "primary"
	local danger = style == "danger"
	local button = new("TextButton", parent, {
		Name = name or ("Button_" .. textValue),
		Text = textValue,
		Font = FONT_BOLD,
		TextSize = 9,
		AutoButtonColor = false,
		Selectable = false,
		Active = true,
		BorderSizePixel = 0,
		TextColor3 = primary and P.White or (danger and P.RoseText or P.Text),
		BackgroundColor3 = primary and theme.Accent or P.Tile,
		BackgroundTransparency = primary and 0 or 0.25,
		Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(width, height),
	})
	addCorner(button, 8)
	local stroke = addStroke(
		button,
		primary and mixColor(theme.Accent, Color3.fromRGB(255, 255, 255), 0.45) or (danger and P.Rose or P.Border),
		primary and 0.55 or (danger and 0.7 or 0.88)
	)
	local info = { hovered = false, pressed = false }

	local function rest()
		button.BackgroundColor3 = primary and theme.Accent or P.Tile
		button.BackgroundTransparency = primary and 0 or 0.25
		stroke.Color = primary and mixColor(theme.Accent, Color3.fromRGB(255, 255, 255), 0.45) or (danger and P.Rose or P.Border)
		stroke.Transparency = primary and 0.55 or (danger and 0.7 or 0.88)
	end
	local function hover()
		if primary then
			button.BackgroundColor3 = theme.AccentHover
			button.BackgroundTransparency = 0
			stroke.Transparency = 0.35
		elseif danger then
			button.BackgroundColor3 = Color3.fromRGB(56, 26, 38)
			button.BackgroundTransparency = 0.05
			stroke.Transparency = 0.45
		else
			button.BackgroundColor3 = P.TileHover
			button.BackgroundTransparency = 0
			stroke.Color = P.White
			stroke.Transparency = 0.6
		end
	end
	local function press()
		if primary then
			button.BackgroundColor3 = mixColor(theme.Accent, Color3.fromRGB(0, 0, 0), 0.16)
		elseif danger then
			button.BackgroundColor3 = Color3.fromRGB(40, 16, 26)
		else
			button.BackgroundColor3 = P.Field
		end
		button.BackgroundTransparency = 0.02
	end

	button.MouseEnter:Connect(function()
		if destroyed then
			return
		end
		info.hovered = true
		local duration = state.animations and 0.12 or 0
		if primary then
			animate(button, duration, { BackgroundColor3 = theme.AccentHover, BackgroundTransparency = 0 })
			animate(stroke, duration, { Transparency = 0.35 })
		elseif danger then
			animate(button, duration, { BackgroundColor3 = Color3.fromRGB(56, 26, 38), BackgroundTransparency = 0.05 })
			animate(stroke, duration, { Transparency = 0.45 })
		else
			animate(button, duration, { BackgroundColor3 = P.TileHover, BackgroundTransparency = 0 })
			animate(stroke, duration, { Color = P.White, Transparency = 0.6 })
		end
	end)
	button.MouseLeave:Connect(function()
		if destroyed then
			return
		end
		info.hovered = false
		info.pressed = false
		rest()
	end)
	button.MouseButton1Down:Connect(function()
		if destroyed then
			return
		end
		info.pressed = true
		press()
	end)
	button.MouseButton1Up:Connect(function()
		if destroyed then
			return
		end
		info.pressed = false
		if info.hovered then
			hover()
		else
			rest()
		end
	end)
	button.Activated:Connect(function()
		if destroyed then
			return
		end
		if clickSound ~= false and V2.sounds then
			V2.sounds.play(clickSound or "click")
		end
		if onClick then
			onClick()
		end
	end)
	-- Drop buttons that were destroyed with their rows (dynamic lists rebuild often).
	for index = #V2.smallButtons, 1, -1 do
		if V2.smallButtons[index].button.Parent == nil then
			table.remove(V2.smallButtons, index)
		end
	end
	table.insert(V2.smallButtons, { info = info, hover = hover, rest = rest, button = button })
	return button
end

table.insert(themeRefreshers, function()
	for index = #V2.smallButtons, 1, -1 do
		local entry = V2.smallButtons[index]
		if entry.button.Parent == nil then
			table.remove(V2.smallButtons, index)
		elseif entry.info.hovered then
			entry.hover()
		else
			entry.rest()
		end
	end
end)

-- ============================================================================
-- Loading screen (own closure: keeps the main chunk under the 200-local limit)
-- ============================================================================
local revealApp
local finishLoading

V2.build = (function()
	local order = { "boot", "shell", "dashboard", "pages", "hooks", "ready" }
	local milestones = { 4, 16, 34, 60, 80, 100 }
	local messages = {
		"Starting XTRAA core...",
		"Building window shell...",
		"Preparing dashboard and live status...",
		"Loading modules and tools...",
		"Connecting runtime hooks...",
		"Finalizing interface...",
	}
	local indexByKey = {}
	for index, key in ipairs(order) do
		indexByKey[key] = index
	end
	local build = {}
	build.stage = 0
	build.total = #order
	build.milestones = milestones
	build.messages = messages
	function build.advance(key)
		local index = indexByKey[key]
		if index and index > build.stage then
			build.stage = index
		end
	end
	function build.isReady()
		return build.stage >= #order
	end
	function build.stageMessage()
		return messages[math.min(build.stage + 1, #messages)]
	end
	function build.stageNumber()
		return math.min(build.stage + 1, #order)
	end
	return build
end)()

local LOADING = (function()
	local DW, DH = 1280, 720
	local currentDefinition = THEMES[state.theme] or THEMES.Christmas
	local loadAccent = hexColor(currentDefinition.Accent)
	local loadAccent2 = hexColor(currentDefinition.Accent2)
	local loadingDuration = CONFIG.LoadingSeconds
	if not state.animations then
		loadingDuration = math.max(5, CONFIG.LoadingSeconds - 2)
	end
	local FINISH_TIME = 0.95
	local REVEAL_DONE = 2.05

	local function softGlow(parent, name, cx, cy, diameter, color, alpha, zindex)
		local outerSize = math.floor(diameter + 0.5)
		local outer = frame(parent, name .. "_Outer", math.floor(cx - outerSize / 2), math.floor(cy - outerSize / 2), outerSize, outerSize, color, math.floor(outerSize / 2), math.clamp(alpha + 0.05, 0, 0.98), zindex)
		local midSize = math.floor(diameter * 0.7 + 0.5)
		local mid = frame(parent, name .. "_Mid", math.floor(cx - midSize / 2), math.floor(cy - midSize / 2), midSize, midSize, color, math.floor(midSize / 2), math.clamp(alpha, 0, 0.97), zindex)
		local innerSize = math.floor(diameter * 0.44 + 0.5)
		frame(parent, name .. "_Core", math.floor(cx - innerSize / 2), math.floor(cy - innerSize / 2), innerSize, innerSize, color, math.floor(innerSize / 2), math.clamp(alpha - 0.07, 0, 0.95), zindex)
		return outer, mid
	end

	local loadingScreen = new("Frame", screenGui, {
		Name = "LoadingScreen",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		Active = true,
		ZIndex = 100,
	})
	new("Frame", loadingScreen, {
		Name = "Backdrop",
		BackgroundColor3 = Color3.fromRGB(4, 5, 9),
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		Active = false,
	})
	local scene = new("Frame", loadingScreen, {
		Name = "Scene",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(DW, DH),
		Active = false,
	})
	local sceneScale = new("UIScale", scene, { Scale = 1 })

	local sky = frame(scene, "Sky", 0, 0, DW, DH, Color3.fromRGB(7, 9, 17), 0, 0, 1)
	new("UIGradient", sky, {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(6, 9, 18)),
			ColorSequenceKeypoint.new(0.42, Color3.fromRGB(15, 11, 21)),
			ColorSequenceKeypoint.new(0.72, Color3.fromRGB(30, 12, 20)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(5, 7, 12)),
		}),
		Rotation = 90,
	})

	local ambientGlows = {}
	local function ambient(name, cx, cy, diameter, color, alpha, phase)
		local outer = softGlow(scene, name, cx, cy, diameter, color, alpha, 2)
		table.insert(ambientGlows, { frame = outer, base = outer.BackgroundTransparency, phase = phase })
		return outer
	end
	ambient("GlowCrimsonLeft", 170, 560, 760, loadAccent, 0.9, 0.0)
	ambient("GlowIceRight", 1100, 320, 780, loadAccent2, 0.9, 1.4)
	ambient("GlowCrimsonTop", 640, 40, 660, Color3.fromRGB(150, 24, 42), 0.93, 2.6)
	ambient("GlowIceLeft", 220, 80, 500, loadAccent2, 0.94, 3.5)

	local auroras = {}
	local function addAurora(name, x, y, width, height, rotation, color, peakAlpha)
		local ribbon = frame(scene, name, x, y, width, height, color, math.floor(height / 2), 0, 2)
		new("UIGradient", ribbon, {
			Color = ColorSequence.new(color, color),
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.45, peakAlpha),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Rotation = 90,
		})
		ribbon.Rotation = rotation
		table.insert(auroras, { frame = ribbon, baseX = x, baseY = y, phase = (#auroras) * 1.6 })
	end
	addAurora("AuroraIceA", -150, 70, 840, 120, -10, Color3.fromRGB(56, 189, 248), 0.84)
	addAurora("AuroraIceB", 770, 128, 640, 96, 14, Color3.fromRGB(125, 211, 252), 0.88)
	addAurora("AuroraCrimson", 190, 306, 760, 90, -7, loadAccent, 0.9)

	local stars = {}
	for index = 1, 44 do
		local sx = math.random(26, DW - 26)
		local sy = math.random(14, 438)
		local size = (index % 5 == 0) and 2 or 1
		local tint = (index % 3 == 0) and Color3.fromRGB(156, 199, 238) or Color3.fromRGB(228, 242, 255)
		local star = frame(scene, "Star" .. index, sx, sy, size, size, tint, 0, 0.35 + math.random() * 0.45, 1)
		table.insert(stars, { frame = star, base = star.BackgroundTransparency, phase = math.random() * 6.283, twinkle = (index % 4 == 0) })
	end

	local moonHalo = softGlow(scene, "MoonHalo", 1054, 118, 250, loadAccent2, 0.9, 2)
	local moonHaloBase = tonumber(moonHalo.BackgroundTransparency) or 0.95
	local moonBody = frame(scene, "Moon", 1010, 74, 88, 88, Color3.fromRGB(232, 242, 252), 44, 0.04, 3)
	new("UIGradient", moonBody, {
		Color = ColorSequence.new(Color3.fromRGB(248, 252, 255), Color3.fromRGB(158, 196, 232)),
		Rotation = 55,
	})
	frame(moonBody, "CraterA", 18, 22, 18, 18, Color3.fromRGB(176, 205, 232), 9, 0.35, 4)
	frame(moonBody, "CraterB", 46, 44, 13, 13, Color3.fromRGB(170, 200, 228), 6, 0.4, 4)
	frame(moonBody, "CraterC", 26, 56, 10, 10, Color3.fromRGB(182, 210, 236), 5, 0.45, 4)
	frame(moonBody, "CraterD", 52, 18, 8, 8, Color3.fromRGB(190, 216, 240), 4, 0.5, 4)
	local cloudA = frame(scene, "CloudA", 880, 142, 300, 26, Color3.fromRGB(12, 16, 28), 13, 0.42, 4)
	cloudA.Rotation = -3
	local cloudB = frame(scene, "CloudB", 990, 96, 220, 20, Color3.fromRGB(13, 17, 30), 10, 0.5, 4)
	cloudB.Rotation = 4

	local ridgeA = frame(scene, "RidgeFar", -160, 556, 860, 320, Color3.fromRGB(11, 18, 32), 160, 0.04, 2)
	ridgeA.Rotation = 9
	local ridgeB = frame(scene, "RidgeFar2", 560, 568, 980, 340, Color3.fromRGB(12, 20, 35), 170, 0.04, 2)
	ridgeB.Rotation = -8
	frame(scene, "RidgeSnowA", 30, 578, 420, 9, Color3.fromRGB(150, 190, 226), 5, 0.76, 3).Rotation = 9
	frame(scene, "RidgeSnowB", 826, 598, 430, 9, Color3.fromRGB(150, 190, 226), 5, 0.78, 3).Rotation = -8

	local function addPine(cx, baseY, height, width, tint, snowTint)
		local tree = new("Frame", scene, {
			Name = "Pine",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(cx, baseY),
			Size = UDim2.fromOffset(0, 0),
			Active = false,
			ZIndex = 4,
		})
		frame(tree, "Trunk", -5, -46, 10, 54, Color3.fromRGB(9, 12, 19), 3, 0.05, 4)
		for layer = 1, 4 do
			local step = (layer - 1) / 3
			local visualWidth = width * (1 - step * 0.56)
			local side = math.max(12, math.floor(visualWidth * 0.72))
			local centerY = -26 - (layer - 1) * (height * 0.24) - side * 0.5
			local tier = frame(tree, "Tier" .. layer, -side / 2, math.floor(centerY - side / 2), side, side, tint, math.floor(side * 0.12), 0.02, 5)
			tier.Rotation = 45
			local snowSide = math.floor(side * 0.56)
			local snow = frame(tree, "Snow" .. layer, -snowSide / 2 - side * 0.16, math.floor(centerY - snowSide / 2 - side * 0.16), snowSide, snowSide, snowTint, math.floor(snowSide * 0.12), 0.74, 6)
			snow.Rotation = 45
		end
		return tree
	end
	local pineDeepA = Color3.fromRGB(9, 24, 34)
	local pineDeepB = Color3.fromRGB(11, 28, 40)
	local pineSnow = Color3.fromRGB(125, 165, 204)
	addPine(66, 650, 440, 200, pineDeepA, pineSnow)
	addPine(186, 640, 330, 150, pineDeepB, pineSnow)
	addPine(10, 612, 290, 130, pineDeepA, pineSnow)
	addPine(1216, 650, 430, 195, pineDeepB, pineSnow)
	addPine(1112, 636, 310, 140, pineDeepA, pineSnow)
	addPine(1272, 610, 280, 120, pineDeepB, pineSnow)

	local cabin = new("Frame", scene, {
		Name = "Cabin",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(0, 0),
		Active = false,
		ZIndex = 7,
	})
	frame(scene, "CabinMound", 148, 536, 330, 150, Color3.fromRGB(28, 46, 68), 75, 0.12, 6)
	softGlow(cabin, "CabinGlow", 296, 500, 240, loadAccent, 0.9, 6)
	local cabinWall = frame(cabin, "Wall", 212, 470, 168, 92, Color3.fromRGB(42, 23, 27), 5, 0.02, 7)
	new("UIGradient", cabinWall, { Color = ColorSequence.new(Color3.fromRGB(46, 24, 28), Color3.fromRGB(18, 11, 15)), Rotation = 90 })
	frame(cabin, "LogLineA", 212, 490, 168, 2, Color3.fromRGB(15, 9, 12), 0, 0.55, 8)
	frame(cabin, "LogLineB", 212, 514, 168, 2, Color3.fromRGB(15, 9, 12), 0, 0.55, 8)
	frame(cabin, "LogLineC", 212, 538, 168, 2, Color3.fromRGB(15, 9, 12), 0, 0.55, 8)
	local roofLeft = frame(cabin, "RoofLeft", 190, 440, 122, 22, Color3.fromRGB(217, 232, 247), 11, 0.08, 8)
	roofLeft.Rotation = -24
	local roofRight = frame(cabin, "RoofRight", 280, 440, 122, 22, Color3.fromRGB(207, 224, 242), 11, 0.08, 8)
	roofRight.Rotation = 24
	frame(cabin, "RoofPeak", 288, 424, 16, 16, Color3.fromRGB(228, 240, 251), 8, 0.08, 9)
	frame(cabin, "Chimney", 338, 402, 18, 52, Color3.fromRGB(27, 16, 20), 3, 0.03, 6)
	frame(cabin, "ChimneySnow", 334, 396, 26, 9, Color3.fromRGB(220, 235, 250), 4, 0.1, 9)
	softGlow(cabin, "WindowGlowL", 250, 512, 92, loadAccent, 0.88, 8)
	softGlow(cabin, "WindowGlowR", 344, 512, 92, loadAccent, 0.88, 8)
	local winL = frame(cabin, "WindowL", 236, 498, 28, 28, Color3.fromRGB(255, 190, 120), 3, 0.03, 9)
	new("UIGradient", winL, { Color = ColorSequence.new(Color3.fromRGB(255, 226, 166), Color3.fromRGB(226, 72, 62)), Rotation = 90 })
	frame(winL, "BarH", 0, 13, 28, 2, Color3.fromRGB(36, 18, 20), 0, 0.15, 10)
	frame(winL, "BarV", 13, 0, 2, 28, Color3.fromRGB(36, 18, 20), 0, 0.15, 10)
	local winR = frame(cabin, "WindowR", 330, 498, 28, 28, Color3.fromRGB(255, 190, 120), 3, 0.03, 9)
	new("UIGradient", winR, { Color = ColorSequence.new(Color3.fromRGB(255, 226, 166), Color3.fromRGB(226, 72, 62)), Rotation = 90 })
	frame(winR, "BarH", 0, 13, 28, 2, Color3.fromRGB(36, 18, 20), 0, 0.15, 10)
	frame(winR, "BarV", 13, 0, 2, 28, Color3.fromRGB(36, 18, 20), 0, 0.15, 10)
	frame(cabin, "Door", 292, 514, 22, 48, Color3.fromRGB(21, 12, 14), 3, 0.04, 9)
	local lightTints = { loadAccent, Color3.fromRGB(242, 196, 100), loadAccent2 }
	for index = 1, 12 do
		frame(cabin, "Bulb" .. index, 210 + (index - 1) * 14, 467 + ((index % 2 == 0) and 2 or 0), 5, 5, lightTints[(index % 3) + 1], 2, 0.18, 10)
	end

	local snowman = new("Frame", scene, {
		Name = "Snowman",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(0, 0),
		Active = false,
		ZIndex = 9,
	})
	frame(snowman, "Shadow", 1088, 578, 92, 15, Color3.fromRGB(5, 9, 16), 7, 0.5, 8)
	local body = frame(snowman, "Body", 1089, 507, 86, 86, Color3.fromRGB(207, 224, 240), 43, 0.05, 9)
	new("UIGradient", body, { Color = ColorSequence.new(Color3.fromRGB(230, 240, 250), Color3.fromRGB(127, 155, 187)), Rotation = 90 })
	local middle = frame(snowman, "Middle", 1101, 461, 62, 62, Color3.fromRGB(214, 229, 243), 31, 0.04, 9)
	new("UIGradient", middle, { Color = ColorSequence.new(Color3.fromRGB(234, 243, 252), Color3.fromRGB(136, 163, 194)), Rotation = 90 })
	local head = frame(snowman, "Head", 1109, 421, 46, 46, Color3.fromRGB(222, 235, 247), 23, 0.03, 9)
	new("UIGradient", head, { Color = ColorSequence.new(Color3.fromRGB(240, 247, 255), Color3.fromRGB(146, 172, 202)), Rotation = 90 })
	local armL = frame(snowman, "ArmL", 1074, 460, 42, 3, Color3.fromRGB(42, 31, 26), 1, 0.05, 8)
	armL.Rotation = 22
	local armR = frame(snowman, "ArmR", 1150, 454, 42, 3, Color3.fromRGB(42, 31, 26), 1, 0.05, 8)
	armR.Rotation = -26
	local scarf = frame(snowman, "Scarf", 1104, 456, 56, 12, Color3.fromRGB(210, 43, 65), 5, 0.02, 11)
	scarf.Rotation = -4
	local scarfTail = frame(snowman, "ScarfTail", 1150, 462, 12, 36, Color3.fromRGB(176, 30, 52), 5, 0.02, 11)
	scarfTail.Rotation = -7
	frame(snowman, "HatBrim", 1104, 413, 56, 8, Color3.fromRGB(13, 16, 24), 4, 0, 12)
	frame(snowman, "HatTop", 1114, 381, 36, 34, Color3.fromRGB(18, 21, 31), 5, 0, 12)
	frame(snowman, "HatBand", 1114, 406, 36, 7, Color3.fromRGB(210, 43, 65), 2, 0, 13)
	frame(snowman, "EyeL", 1121, 436, 4, 4, Color3.fromRGB(13, 16, 24), 2, 0, 13)
	frame(snowman, "EyeR", 1138, 436, 4, 4, Color3.fromRGB(13, 16, 24), 2, 0, 13)
	local nose = frame(snowman, "Nose", 1142, 442, 18, 5, Color3.fromRGB(240, 138, 75), 2, 0.04, 13)
	nose.Rotation = 10
	frame(snowman, "ButtonA", 1129, 478, 5, 5, Color3.fromRGB(22, 27, 38), 2, 0, 13)
	frame(snowman, "ButtonB", 1129, 494, 5, 5, Color3.fromRGB(22, 27, 38), 2, 0, 13)
	frame(snowman, "ButtonC", 1129, 511, 5, 5, Color3.fromRGB(22, 27, 38), 2, 0, 13)

	local driftBack = frame(scene, "DriftBack", -140, 598, 1560, 280, Color3.fromRGB(20, 34, 54), 140, 0, 7)
	new("UIGradient", driftBack, { Color = ColorSequence.new(Color3.fromRGB(28, 47, 72), Color3.fromRGB(9, 15, 26)), Rotation = 90 })
	frame(scene, "DriftRimA", 80, 600, 380, 8, Color3.fromRGB(186, 216, 242), 4, 0.7, 8).Rotation = -1.5
	frame(scene, "DriftRimB", 760, 603, 420, 8, Color3.fromRGB(176, 208, 236), 4, 0.74, 8).Rotation = 1.2
	local driftFront = frame(scene, "DriftFront", -180, 656, 1640, 230, Color3.fromRGB(12, 22, 38), 115, 0, 12)
	new("UIGradient", driftFront, { Color = ColorSequence.new(Color3.fromRGB(20, 35, 56), Color3.fromRGB(6, 10, 18)), Rotation = 90 })
	frame(scene, "DriftRimC", 200, 658, 460, 7, Color3.fromRGB(142, 176, 210), 3, 0.8, 13).Rotation = -1.2
	frame(scene, "DriftRimD", 960, 662, 320, 7, Color3.fromRGB(142, 176, 210), 3, 0.82, 13).Rotation = 1.4

	local vigTop = frame(scene, "VignetteTop", 0, 0, DW, 170, Color3.fromRGB(4, 5, 10), 0, 0, 16)
	new("UIGradient", vigTop, {
		Color = ColorSequence.new(Color3.fromRGB(4, 5, 10), Color3.fromRGB(4, 5, 10)),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) }),
		Rotation = 90,
	})
	local vigBottom = frame(scene, "VignetteBottom", 0, 430, DW, 290, Color3.fromRGB(3, 4, 8), 0, 0, 17)
	new("UIGradient", vigBottom, {
		Color = ColorSequence.new(Color3.fromRGB(3, 4, 8), Color3.fromRGB(3, 4, 8)),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.55, 0.6), NumberSequenceKeypoint.new(1, 0.16) }),
		Rotation = 90,
	})
	local vigLeft = frame(scene, "VignetteLeft", 0, 0, 220, DH, Color3.fromRGB(3, 5, 10), 0, 0, 16)
	new("UIGradient", vigLeft, {
		Color = ColorSequence.new(Color3.fromRGB(3, 5, 10), Color3.fromRGB(3, 5, 10)),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1) }),
		Rotation = 0,
	})
	local vigRight = frame(scene, "VignetteRight", DW - 220, 0, 220, DH, Color3.fromRGB(3, 5, 10), 0, 0, 16)
	new("UIGradient", vigRight, {
		Color = ColorSequence.new(Color3.fromRGB(3, 5, 10), Color3.fromRGB(3, 5, 10)),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.4) }),
		Rotation = 0,
	})

	local snowLayer = new("Frame", scene, {
		Name = "SnowFall",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(DW, DH),
		Active = false,
		ZIndex = 15,
	})
	local snow = {}
	local function addSnowDots(count, sizeMin, sizeMax, speedMin, speedMax, alphaMin, alphaMax, palette, swayAmount)
		for index = 1, count do
			local px = math.random(0, DW)
			local py = math.random(0, DH)
			local size = math.max(1, math.floor(sizeMin + math.random() * (sizeMax - sizeMin) + 0.5))
			local color = palette[(index % #palette) + 1]
			local dot = frame(snowLayer, "SnowDot", px, py, size, size, color, math.floor(size / 2), 0.5, 16)
			table.insert(snow, {
				frame = dot, icon = false, x = px, y = py,
				vx = (math.random() - 0.5) * swayAmount,
				vy = speedMin + math.random() * (speedMax - speedMin),
				sway = 0.6 + math.random() * 1.1,
				phase = math.random() * 6.283,
				base = alphaMin + math.random() * (alphaMax - alphaMin),
			})
			dot.BackgroundTransparency = snow[#snow].base
		end
	end
	addSnowDots(34, 1, 2, 16, 30, 0.4, 0.72, { P.Snow, Color3.fromRGB(156, 199, 238) }, 10)
	addSnowDots(28, 2, 3, 38, 62, 0.28, 0.5, { P.Snow, P.Ice }, 18)
	for index = 1, 12 do
		local flakeSize = 10 + (index % 4) * 3
		local px = math.random(0, DW)
		local py = math.random(0, DH)
		local flake = makeIcon(snowLayer, "snowflake", px, py, flakeSize, (index % 2 == 0) and Color3.fromRGB(160, 200, 234) or Color3.fromRGB(116, 152, 190), "SnowFlake" .. index)
		flake.AnchorPoint = Vector2.new(0.5, 0.5)
		flake.ZIndex = 16
		table.insert(snow, {
			frame = flake, icon = true, x = px, y = py,
			vx = (math.random() - 0.5) * 24,
			vy = 66 + math.random() * 44,
			spin = ((index % 2 == 0) and -1 or 1) * (14 + math.random() * 16),
			sway = 0.6 + math.random() * 0.9,
			phase = math.random() * 6.283,
			base = 0.5,
		})
	end

	local hudLayer = new("Frame", loadingScreen, {
		Name = "HudOverlay",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		Active = false,
		ZIndex = 3,
	})
	local hudBars = {}
	local function hudPiece(name, anchorX, anchorY, offsetX, offsetY, width, height)
		local piece = new("Frame", hudLayer, {
			Name = name,
			BackgroundColor3 = (anchorX == anchorY) and loadAccent or loadAccent2,
			BackgroundTransparency = 0.22,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(anchorX, anchorY),
			Position = UDim2.new(anchorX, offsetX, anchorY, offsetY),
			Size = UDim2.fromOffset(width, height),
			Active = false,
			ZIndex = 4,
		})
		addCorner(piece, math.min(2, math.floor(math.min(width, height) / 2)))
		table.insert(hudBars, { frame = piece, base = 0.22, phase = (#hudBars) * 0.8 })
	end
	hudPiece("HudTL_H", 0, 0, 24, 24, 176, 3)
	hudPiece("HudTL_V", 0, 0, 24, 24, 3, 112)
	hudPiece("HudTR_H", 1, 0, -24, 24, 176, 3)
	hudPiece("HudTR_V", 1, 0, -24, 24, 3, 112)
	hudPiece("HudBL_H", 0, 1, 24, -24, 176, 3)
	hudPiece("HudBL_V", 0, 1, 24, -24, 3, 112)
	hudPiece("HudBR_H", 1, 1, -24, -24, 176, 3)
	hudPiece("HudBR_V", 1, 1, -24, -24, 3, 112)
	local function hudDot(name, anchorX, anchorY, offsetX, offsetY, color)
		local dot = new("Frame", hudLayer, {
			Name = name,
			BackgroundColor3 = color,
			BackgroundTransparency = 0.15,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(anchorX, anchorY),
			Position = UDim2.new(anchorX, offsetX, anchorY, offsetY),
			Size = UDim2.fromOffset(8, 8),
			Active = false,
			ZIndex = 5,
		})
		addCorner(dot, 2)
	end
	hudDot("HudTL_Dot", 0, 0, 20, 20, loadAccent)
	hudDot("HudTR_Dot", 1, 0, -20, 20, loadAccent2)
	hudDot("HudBL_Dot", 0, 1, 20, -20, loadAccent2)
	hudDot("HudBR_Dot", 1, 1, -20, -20, loadAccent)
	local hudFlakes = {}
	local hudFlakeSpecs = {
		{ ax = 0, ay = 0, ox = 70, oy = 48, size = 20, phase = 0.0 },
		{ ax = 1, ay = 0, ox = -70, oy = 48, size = 16, phase = 1.3 },
		{ ax = 0, ay = 1, ox = 70, oy = -48, size = 16, phase = 2.5 },
		{ ax = 1, ay = 1, ox = -70, oy = -48, size = 20, phase = 3.6 },
	}
	for index, spec in ipairs(hudFlakeSpecs) do
		local flake = makeIcon(hudLayer, "snowflake", 0, 0, spec.size, Color3.fromRGB(74, 98, 128), "HudFlake" .. index)
		flake.AnchorPoint = Vector2.new(spec.ax, spec.ay)
		flake.Position = UDim2.new(spec.ax, spec.ox, spec.ay, spec.oy)
		flake.ZIndex = 5
		table.insert(hudFlakes, { frame = flake, phase = spec.phase, baseRot = (index % 2 == 0) and 12 or -8 })
	end

	local content = new("Frame", loadingScreen, {
		Name = "LoadingContent",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(DW, DH),
		Active = false,
		ZIndex = 5,
	})
	local contentScale = new("UIScale", content, { Scale = 1 })

	local logoHolder = new("Frame", content, {
		Name = "Logo",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(508, 66),
		Size = UDim2.fromOffset(264, 264),
		Active = false,
	})
	local logoScale = new("UIScale", logoHolder, { Scale = 1 })
	local bloomRoot = new("Frame", logoHolder, {
		Name = "LogoBloom",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(0, 0),
		Active = false,
	})
	softGlow(bloomRoot, "BloomRed", 118, 146, 320, loadAccent, 0.84)
	softGlow(bloomRoot, "BloomIce", 152, 118, 300, loadAccent2, 0.86)
	local bloomLevels = {}
	for _, child in ipairs(bloomRoot:GetChildren()) do
		if child.ClassName == "Frame" then
			table.insert(bloomLevels, { frame = child, base = tonumber(child.BackgroundTransparency) or 0, phase = (#bloomLevels) * 1.1 })
		end
	end
	local logoMark = makeLogoX(logoHolder, 264, 0, 0, "LoadLogoMark")
	local hatRoot = new("Frame", logoHolder, {
		Name = "SantaHat",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(0, 0),
		Active = false,
		ZIndex = 4,
	})
	local hatCone = frame(hatRoot, "HatCone", 138, -34, 80, 88, Color3.fromRGB(214, 48, 70), 30, 0.02, 4)
	hatCone.Rotation = 16
	new("UIGradient", hatCone, { Color = ColorSequence.new(Color3.fromRGB(242, 86, 108), Color3.fromRGB(152, 20, 42)), Rotation = 90 })
	local hatFold = frame(hatRoot, "HatFold", 196, -24, 38, 42, Color3.fromRGB(198, 38, 60), 18, 0.02, 4)
	hatFold.Rotation = 42
	local hatBrim = frame(hatRoot, "HatBrim", 146, 20, 112, 22, Color3.fromRGB(240, 247, 255), 11, 0.02, 5)
	hatBrim.Rotation = -20
	addStroke(hatBrim, Color3.fromRGB(150, 180, 210), 0.55, 1)
	local hatPom = frame(hatRoot, "HatPom", 222, 22, 32, 32, Color3.fromRGB(242, 248, 255), 16, 0.02, 6)
	new("UIGradient", hatPom, { Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(190, 212, 234)), Rotation = 90 })
	addStroke(hatPom, Color3.fromRGB(150, 180, 210), 0.6, 1)

	local sweepClip = new("Frame", logoHolder, {
		Name = "SweepClip",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(-10, -10),
		Size = UDim2.fromOffset(284, 284),
		Active = false,
		ClipsDescendants = true,
		ZIndex = 8,
	})
	local sweepBar = frame(sweepClip, "SweepBar", -420, -70, 64, 420, P.White, 30, 1, 9)
	sweepBar.Rotation = 24
	new("UIGradient", sweepBar, {
		Color = ColorSequence.new(P.White, P.White),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Rotation = 0,
	})
	local function placeSweep(progress)
		if progress == nil then
			sweepBar.Position = UDim2.fromOffset(-420, -70)
			sweepBar.BackgroundTransparency = 1
			return
		end
		sweepBar.BackgroundTransparency = 0
		sweepBar.Position = UDim2.fromOffset(math.floor(-470 + progress * 850), -70)
	end
	placeSweep(nil)

	local wordmark = makeWordmark(content, 456, 348, 2.45, "LoadWordmark")
	local editionLabel = label(content, "Edition", CONFIG.Edition, 460, 462, 360, 26, 21, P.White, true, CENTER)
	editionLabel.Font = FONT_BLACK
	new("UIGradient", editionLabel, {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 122, 136)),
			ColorSequenceKeypoint.new(0.35, Color3.fromRGB(226, 58, 78)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(234, 243, 252)),
			ColorSequenceKeypoint.new(0.78, Color3.fromRGB(168, 218, 250)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(125, 211, 252)),
		}),
		Rotation = 0,
	})
	new("UIStroke", editionLabel, { Color = Color3.fromRGB(6, 8, 14), Thickness = 2, Transparency = 0.25 })

	local plate = frame(content, "ProgressPlate", 238, 496, 804, 100, Color3.fromRGB(10, 14, 22), 20, 0.34, 3)
	new("UIGradient", plate, { Color = ColorSequence.new(Color3.fromRGB(23, 34, 50), Color3.fromRGB(7, 10, 17)), Rotation = 90 })
	addStroke(plate, loadAccent2, 0.82, 1.2)
	local plateLine = frame(plate, "Hairline", 26, 0, 752, 2, P.White, 1, 0.7, 4)
	new("UIGradient", plateLine, {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, loadAccent),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, loadAccent2),
		}),
		Rotation = 0,
	})
	local fillGlow = frame(plate, "FillGlow", 30, 13, 0, 36, loadAccent, 18, 0.86, 2)
	local barTrack = frame(plate, "ProgressBar", 30, 22, 650, 18, Color3.fromRGB(8, 11, 18), 9, 0.12, 3)
	addStroke(barTrack, loadAccent2, 0.55, 1.1)
	frame(barTrack, "TrackShine", 4, 1, 642, 1, P.White, 0, 0.86, 4)
	local fill = frame(barTrack, "ProgressFill", 0, 0, 0, 18, Color3.fromRGB(226, 58, 78), 9, 0, 5)
	fill.ClipsDescendants = true
	new("UIGradient", fill, {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 116, 134)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(226, 58, 78)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 158, 170)),
		}),
		Rotation = 0,
	})
	local fillShine = frame(fill, "FillShine", -140, 0, 96, 18, P.White, 0, 0, 6)
	fillShine.Rotation = 20
	new("UIGradient", fillShine, {
		Color = ColorSequence.new(P.White, P.White),
		Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.5, 0.5),
			NumberSequenceKeypoint.new(1, 1),
		}),
		Rotation = 0,
	})
	local fillTip = frame(barTrack, "ProgressTip", -40, -3, 24, 24, P.White, 12, 0.28, 7)
	addStroke(fillTip, loadAccent2, 0.35, 1.2)
	local percentLabel = label(plate, "Percent", "0%", 692, 12, 84, 36, 22, P.White, true, RIGHT)
	percentLabel.Font = FONT_BLACK
	new("UIStroke", percentLabel, { Color = Color3.fromRGB(5, 7, 12), Thickness = 2, Transparency = 0.3 })

	local spinner = new("Frame", plate, {
		Name = "Spinner",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(30, 55),
		Size = UDim2.fromOffset(18, 18),
		Active = false,
		ZIndex = 4,
	})
	local spinnerDots = {}
	for index = 1, 8 do
		local angle = (index - 1) / 8 * 6.2831853
		local dot = frame(spinner, "Dot" .. index, math.floor(9 + math.cos(angle) * 6 - 2 + 0.5), math.floor(9 + math.sin(angle) * 6 - 2 + 0.5), 4, 4, ((index % 2) == 0) and P.Ice or P.White, 2, 0.35 + 0.06 * (index - 1), 5)
		table.insert(spinnerDots, dot)
	end
	local statusLabel = label(plate, "Status", "Initializing Client...", 56, 54, 380, 20, 13, Color3.fromRGB(204, 218, 236), true, LEFT)
	local stageLabel = label(plate, "Stage", "STAGE 1 / " .. tostring(V2.build.total), 600, 56, 172, 18, 10, Color3.fromRGB(108, 126, 152), true, RIGHT)
	local messageLabel = label(content, "Message", V2.build.stageMessage(), 290, 606, 700, 20, 12, Color3.fromRGB(176, 196, 220), false, CENTER)

	local footerRoot = new("Frame", content, {
		Name = "LoadingFooter",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(DW, DH),
		Active = false,
	})
	label(footerRoot, "Version", "Version " .. CONFIG.Version, 403, 676, 130, 18, 12, Color3.fromRGB(190, 204, 224), true, RIGHT)
	frame(footerRoot, "SepA", 546, 680, 1, 12, P.Border, 0, 0.8)
	label(footerRoot, "Product", CONFIG.Name .. " " .. CONFIG.Tag, 560, 676, 112, 18, 12, Color3.fromRGB(190, 204, 224), true, CENTER)
	frame(footerRoot, "SepB", 682, 680, 1, 12, P.Border, 0, 0.8)
	label(footerRoot, "EditionFoot", CONFIG.Edition, 696, 676, 180, 18, 12, Color3.fromRGB(255, 132, 146), true, LEFT)

	local revealEntries = {}
	local function addRevealTree(root, startAt, duration)
		local nodes = { root }
		for _, node in ipairs(root:GetDescendants()) do
			table.insert(nodes, node)
		end
		for _, node in ipairs(nodes) do
			local className = node.ClassName
			if className == "TextLabel" then
				table.insert(revealEntries, { obj = node, prop = "TextTransparency", base = tonumber(node.TextTransparency) or 0, startAt = startAt, duration = duration })
			elseif className == "UIStroke" then
				table.insert(revealEntries, { obj = node, prop = "Transparency", base = tonumber(node.Transparency) or 0, startAt = startAt, duration = duration })
			elseif className == "Frame" or className == "TextButton" then
				table.insert(revealEntries, { obj = node, prop = "BackgroundTransparency", base = tonumber(node.BackgroundTransparency) or 0, startAt = startAt, duration = duration })
			end
		end
	end
	addRevealTree(scene, 0.0, 1.05)
	addRevealTree(hudLayer, 0.10, 0.95)
	addRevealTree(bloomRoot, 0.0, 1.2)
	addRevealTree(logoMark, 0.12, 0.95)
	addRevealTree(hatRoot, 0.62, 0.7)
	addRevealTree(wordmark.root, 0.60, 0.72)
	addRevealTree(editionLabel, 0.82, 0.62)
	addRevealTree(plate, 0.92, 0.62)
	addRevealTree(footerRoot, 1.12, 0.52)

	local bloomFrameSet = {}
	if state.animations then
		for _, entry in ipairs(bloomLevels) do
			bloomFrameSet[entry.frame] = true
		end
	end
	local fadeEntries = {}
	for _, node in ipairs(loadingScreen:GetDescendants()) do
		if node ~= sweepClip and node ~= sweepBar and not bloomFrameSet[node] then
			local className = node.ClassName
			if className == "TextLabel" then
				table.insert(fadeEntries, { obj = node, prop = "TextTransparency", base = tonumber(node.TextTransparency) or 0 })
			elseif className == "UIStroke" then
				table.insert(fadeEntries, { obj = node, prop = "Transparency", base = tonumber(node.Transparency) or 0 })
			elseif className == "Frame" or className == "TextButton" then
				table.insert(fadeEntries, { obj = node, prop = "BackgroundTransparency", base = tonumber(node.BackgroundTransparency) or 0 })
			end
		end
	end

	local loadingElapsed = 0
	local progressShown = 0
	local lastStage = -1
	local stageElapsed = 0
	local lastMessage = V2.build.stageMessage()
	local messageFade = 0
	local lastPercentShown = -1
	local lastStageShown = -1
	local readyAt = nil
	local readyBase = 0
	local finishingActive = false
	local transitionElapsed = 0
	local viewportX, viewportY = -1, -1
	local loadingConn = nil
	local revealDone = false
	local revealPlayed = false
	local shownStage = 1
	local released = false
	local STAGE_CUTS = { 0.09, 0.20, 0.36, 0.58, 0.84 }

	local function resize(vx, vy)
		if released then
			return
		end
		vx = tonumber(vx) or 0
		vy = tonumber(vy) or 0
		if vx <= 0 or vy <= 0 then
			return
		end
		if vx == viewportX and vy == viewportY then
			return
		end
		viewportX, viewportY = vx, vy
		sceneScale.Scale = math.clamp(math.max(vx / DW, vy / DH), 0.25, 4)
		contentScale.Scale = math.clamp(math.min(vx / DW, vy / DH), 0.2, 2.6)
	end
	resize(screenGui.AbsoluteSize.X, screenGui.AbsoluteSize.Y)

	local function applyReveal(time)
		for _, entry in ipairs(revealEntries) do
			local p = math.clamp((time - entry.startAt) / entry.duration, 0, 1)
			local eased = p * p * (3 - 2 * p)
			entry.obj[entry.prop] = math.clamp(entry.base + (1 - entry.base) * (1 - eased), 0, 1)
		end
	end

	local function stopLoading()
		finishingActive = false
		loadingActive = false
		if loadingConn then
			loadingConn:Disconnect()
			loadingConn = nil
		end
		if released then
			return
		end
		released = true
		loadingScreen.Visible = false
		loadingScreen:Destroy()
		revealEntries = {}
		fadeEntries = {}
		for index = #bloomLevels, 1, -1 do
			bloomLevels[index] = nil
		end
		for index = #snow, 1, -1 do
			snow[index] = nil
		end
	end

	local function beginFinish()
		finishingActive = true
		transitionElapsed = 0
		progressShown = 100
		lastPercentShown = 100
		percentLabel.Text = "100%"
		fill.Size = UDim2.fromOffset(650, 18)
		fillGlow.Size = UDim2.fromOffset(650, 36)
		fillTip.Position = UDim2.fromOffset(638, -3)
		fillTip.Visible = true
		fillShine.Position = UDim2.fromOffset(600, 0)
		statusLabel.Text = "Initialization complete"
		stageLabel.Text = "READY"
		messageLabel.Text = "Launching " .. CONFIG.Name .. " " .. CONFIG.Tag .. "..."
		messageLabel.TextTransparency = 0
		messageFade = 0
		if state.animations then
			placeSweep(0)
		else
			placeSweep(nil)
		end
		for _, entry in ipairs(fadeEntries) do
			entry.base = tonumber(entry.obj[entry.prop]) or 0
		end
	end

	local function updateFinish(dt)
		transitionElapsed = transitionElapsed + dt
		local t = transitionElapsed
		local anim = state.animations == true
		local flare = math.clamp(1 - t / 0.55, 0, 1)
		local flareEase = flare * flare * (3 - 2 * flare)
		if anim then
			logoScale.Scale = 1 + 0.05 * flareEase
			logoHolder.Position = UDim2.fromOffset(508, math.floor(66 - 4 * flareEase))
			if t < 0.62 then
				placeSweep(t / 0.62)
			else
				placeSweep(nil)
			end
			for index, entry in ipairs(snow) do
				entry.y = entry.y + entry.vy * dt
				if entry.y > DH + 20 then
					entry.y = entry.y - DH - 40
				end
				entry.frame.Position = UDim2.fromOffset(math.floor(entry.x), math.floor(entry.y))
			end
			for index, dot in ipairs(spinnerDots) do
				dot.BackgroundTransparency = 0.12
			end
		end
		local fade = math.clamp((t - 0.16) / (FINISH_TIME - 0.16), 0, 1)
		local eased = fade * fade * (3 - 2 * fade)
		for _, entry in ipairs(fadeEntries) do
			entry.obj[entry.prop] = math.clamp(entry.base + (1 - entry.base) * eased, 0, 1)
		end
		if anim then
			-- Logo bloom pulses brighter first, then fades with the rest of the screen.
			for _, entry in ipairs(bloomLevels) do
				local glow = math.clamp(entry.base - 0.18 * flareEase + math.sin(t * 3.0 + entry.phase) * 0.03, 0.3, 0.96)
				entry.frame.BackgroundTransparency = math.clamp(glow + (1 - glow) * eased, 0, 1)
			end
		end
		if t >= FINISH_TIME then
			stopLoading()
		end
	end

	local function updateLoading(dt)
		if destroyed then
			return
		end
		dt = tonumber(dt) or 0
		if dt < 0 then
			dt = 0
		end
		if dt > 0.25 then
			dt = 0.25
		end
		local viewport = screenGui.AbsoluteSize
		resize(viewport.X, viewport.Y)
		if finishingActive then
			updateFinish(dt)
			return
		end
		if not loadingActive then
			return
		end

		loadingElapsed = loadingElapsed + dt
		local t = loadingElapsed
		local anim = state.animations == true
		if not revealPlayed and t >= 0.45 then
			revealPlayed = true
			if V2.sounds then
				V2.sounds.play("reveal")
			end
		end
		local build = V2.build
		if build.stage ~= lastStage then
			lastStage = build.stage
			stageElapsed = 0
		else
			stageElapsed = stageElapsed + dt
		end

		local milestones = build.milestones
		local stage = build.stage
		local readyNow = build.isReady()
		local rawTarget
		local wantedMessage
		if readyNow then
			if readyAt == nil then
				readyAt = loadingElapsed
				readyBase = math.clamp(progressShown, 0, 99)
			end
			local ratio = math.clamp(loadingElapsed / loadingDuration, 0, 1)
			local paced = ratio * ratio * (3 - 2 * ratio)
			rawTarget = readyBase + (100 - readyBase) * paced
			-- All build stages are done: replay them in order along the paced bar.
			local pacedIndex = 0
			for index = 1, #STAGE_CUTS do
				if ratio >= STAGE_CUTS[index] then
					pacedIndex = index
				end
			end
			shownStage = math.max(shownStage, pacedIndex + 1)
			wantedMessage = build.messages[shownStage] or build.stageMessage()
		else
			local fromPct = stage == 0 and 0 or milestones[stage]
			local toPct = milestones[stage + 1] or 100
			rawTarget = fromPct + (toPct - fromPct) * 0.93 * (1 - math.exp(-stageElapsed / 1.65))
			shownStage = math.max(shownStage, build.stageNumber())
			wantedMessage = build.stageMessage()
		end
		if rawTarget < progressShown then
			rawTarget = progressShown
		end
		progressShown = math.clamp(progressShown + (rawTarget - progressShown) * (1 - math.exp(-dt * 5.2)), 0, 100)
		local barWidth = math.floor(650 * (progressShown / 100) + 0.5)
		fill.Size = UDim2.fromOffset(barWidth, 18)
		fillGlow.Size = UDim2.fromOffset(barWidth, 36)
		fillTip.Position = UDim2.fromOffset(barWidth - 12, -3)
		fillTip.Visible = barWidth > 8
		fillGlow.BackgroundTransparency = math.clamp(0.84 + math.sin(t * 3.2) * 0.05, 0.7, 0.95)
		if anim then
			fillShine.Position = UDim2.fromOffset(math.floor(-130 + ((t * 0.45) % 1) * (barWidth + 180)), 0)
		end

		local percent = math.min(99, math.floor(progressShown + 0.0001))
		if percent ~= lastPercentShown then
			lastPercentShown = percent
			percentLabel.Text = tostring(percent) .. "%"
		end
		if shownStage ~= lastStageShown then
			lastStageShown = shownStage
			stageLabel.Text = "STAGE " .. tostring(shownStage) .. " / " .. tostring(build.total)
		end
		if wantedMessage ~= lastMessage then
			lastMessage = wantedMessage
			messageLabel.Text = wantedMessage
			messageFade = anim and 1 or 0
		end

		if anim then
			if not revealDone then
				if t >= REVEAL_DONE then
					applyReveal(REVEAL_DONE)
					revealDone = true
				else
					applyReveal(t)
				end
			end
			local mr = math.clamp((t - 1.05) / 0.5, 0, 1)
			local msgAlpha = 1 - (mr * mr * (3 - 2 * mr))
			if messageFade > 0 then
				messageFade = math.max(0, messageFade - dt / 0.28)
				msgAlpha = math.max(msgAlpha, 0.32 * messageFade * messageFade)
			end
			messageLabel.TextTransparency = msgAlpha

			local lr = math.clamp((t - 0.06) / 1.0, 0, 1)
			local le = lr * lr * (3 - 2 * lr)
			local floatY = 0
			local tilt = -5 * (1 - le)
			local bob = 0.84 + 0.16 * le
			if t > REVEAL_DONE then
				floatY = math.sin(t * 1.5) * 4
				bob = 1 + math.sin(t * 1.5 + 1.0) * 0.012
				tilt = 0
			end
			logoHolder.Rotation = tilt
			logoHolder.Position = UDim2.fromOffset(508, math.floor(66 + (1 - le) * 14 + floatY))
			logoScale.Scale = bob
			local wr = math.clamp((t - 0.60) / 0.72, 0, 1)
			local we = wr * wr * (3 - 2 * wr)
			wordmark.root.Position = UDim2.fromOffset(456, 348 + math.floor((1 - we) * 14))
			local sweepP = (t - 0.95) / 0.85
			if sweepP > 0 and sweepP < 1 then
				placeSweep(sweepP)
			else
				placeSweep(nil)
			end

			if t >= REVEAL_DONE then
				wordmark.wordGradient.Offset = Vector2.new(0.12 * math.sin(t * 0.9), 0)
				for _, entry in ipairs(bloomLevels) do
					entry.frame.BackgroundTransparency = math.clamp(entry.base + math.sin(t * 2.2 + entry.phase) * 0.05, 0.4, 0.965)
				end
				for _, entry in ipairs(hudBars) do
					entry.frame.BackgroundTransparency = math.clamp(entry.base + math.sin(t * 1.8 + entry.phase) * 0.08, 0.08, 0.5)
				end
				for _, entry in ipairs(hudFlakes) do
					entry.frame.Rotation = entry.baseRot + math.sin(t * 0.6 + entry.phase) * 24
				end
				for _, entry in ipairs(auroras) do
					entry.frame.Position = UDim2.fromOffset(entry.baseX + math.floor(math.sin(t * 0.22 + entry.phase) * 22), entry.baseY)
				end
				moonHalo.BackgroundTransparency = math.clamp(moonHaloBase + math.sin(t * 1.3) * 0.03, 0.86, 0.97)
				for _, entry in ipairs(ambientGlows) do
					entry.frame.BackgroundTransparency = math.clamp(entry.base + math.sin(t * 1.1 + entry.phase) * 0.03, 0.78, 0.97)
				end
				for _, star in ipairs(stars) do
					if star.twinkle then
						star.frame.BackgroundTransparency = math.clamp(star.base + math.sin(t * 2.4 + star.phase) * 0.25, 0.1, 0.9)
					end
				end
			end

			for _, entry in ipairs(snow) do
				entry.x = entry.x + (entry.vx + math.sin(t * entry.sway + entry.phase) * 12) * dt
				if entry.x < -20 then
					entry.x = entry.x + DW + 40
				elseif entry.x > DW + 20 then
					entry.x = entry.x - DW - 40
				end
				entry.y = entry.y + entry.vy * dt
				if entry.y > DH + 20 then
					entry.y = entry.y - DH - 40
				end
				entry.frame.Position = UDim2.fromOffset(math.floor(entry.x), math.floor(entry.y))
				if entry.icon then
					entry.frame.Rotation = (entry.frame.Rotation + entry.spin * dt) % 360
				else
					entry.frame.BackgroundTransparency = math.clamp(entry.base + 0.12 * math.sin(t * 1.7 + entry.phase), 0.08, 0.9)
				end
			end

			local lead = ((t * 1.4) % 1) * 8
			for index, dot in ipairs(spinnerDots) do
				local distance = (lead - index) % 8
				local bright = 1 - math.min(1, distance / 4.5)
				dot.BackgroundTransparency = math.clamp(1 - (0.22 + 0.78 * bright), 0, 1)
			end
		end

		if readyNow and loadingElapsed >= loadingDuration then
			local pacedStart = math.max(loadingDuration, readyAt or loadingDuration)
			if progressShown >= 99.2 or loadingElapsed - pacedStart >= 1.4 then
				finishLoading()
			end
		end
	end

	if state.animations then
		applyReveal(0)
		logoScale.Scale = 0.84
		logoHolder.Rotation = -5
		logoHolder.Position = UDim2.fromOffset(508, 80)
		wordmark.root.Position = UDim2.fromOffset(456, 362)
		messageLabel.TextTransparency = 1
	else
		revealDone = true
		for index, dot in ipairs(spinnerDots) do
			dot.BackgroundTransparency = math.clamp(0.28 + 0.07 * (index - 1), 0, 0.9)
		end
	end

	loadingConn = RunService.RenderStepped:Connect(function(dt)
		if destroyed then
			return
		end
		if loadingActive or finishingActive then
			updateLoading(dt)
		end
	end)
	track(loadingConn)

	return {
		duration = loadingDuration,
		resize = resize,
		beginFinish = beginFinish,
		stop = stopLoading,
	}
end)()

V2.build.advance("boot")
if V2.sounds then
	V2.sounds.play("startup")
end

print("[XTRAA] Loading screen is up. Building the window...")

-- ============================================================================
-- Main window shell (own closure: keeps the main chunk under the 200-local limit)
-- ============================================================================
local SHELL = (function()
local appHolder = new("Frame", screenGui, {
	Name = "AppHolder",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	AnchorPoint = Vector2.new(0.5, 0.5),
	Position = UDim2.fromScale(0.5, 0.5),
	Size = UDim2.fromOffset(W, H),
	Active = false,
	Visible = false,
})
local uiScale = new("UIScale", appHolder, { Scale = 1 })

local appShadow = new("Frame", appHolder, {
	Name = "Shadow",
	BackgroundColor3 = P.Black,
	BackgroundTransparency = 0.5,
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(-8, 6),
	Size = UDim2.new(1, 16, 1, 12),
	Active = false,
})
addCorner(appShadow, 24)

local appRoot = new("Frame", appHolder, {
	Name = "App",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.fromScale(1, 1),
	Active = false,
})

local window = new("Frame", appRoot, {
	Name = "Window",
	BackgroundColor3 = P.WindowBottom,
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.fromScale(1, 1),
	ClipsDescendants = true,
	Active = true,
})
V2.windowCorner = addCorner(window, 20)
new("UIGradient", window, {
	Color = colorPair(P.WindowTop, P.WindowBottom),
	Rotation = 90,
})
addStroke(window, P.Border, 0.78, 1.2)

-- Soft Christmas lighting behind the panels (dark red on the left, icy blue on the right).
frame(window, "GlowWarm", -160, -190, 460, 460, P.Crimson, 230, 0.93)
frame(window, "GlowIcy", 760, -210, 500, 500, P.IceDeep, 250, 0.94)
frame(window, "GlowEvergreen", -140, 470, 380, 380, P.Evergreen, 190, 0.96)

-- Window snow: subtle falling dots and a few snowflakes above the panels (never blocks clicks).
local snowLayer = new("Frame", window, {
	Name = "SnowLayer",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.fromScale(1, 1),
	Active = false,
	ZIndex = 40,
})
snowLayer.ClipsDescendants = true
local snowParts = {}
for index = 1, 12 do
	local size = 2 + math.floor(math.random() * 4)
	local dot = frame(
		snowLayer, "SnowDot" .. index, 0, 0, size, size,
		(index % 3 == 0) and P.White or P.Snow, math.floor(size / 2),
		0.35 + math.random() * 0.32, 41
	)
	dot.AnchorPoint = Vector2.new(0.5, 0.5)
	table.insert(snowParts, {
		frame = dot,
		x = math.random(),
		y = math.random(),
		vx = (math.random() - 0.5) * 0.014,
		vy = 0.03 + math.random() * 0.05,
		sway = 0.5 + math.random() * 0.8,
		phase = math.random() * 6.283,
		base = 0.4 + math.random() * 0.28,
	})
end
for index = 1, 3 do
	local flake = makeIcon(
		snowLayer, "snowflake", 0, 0, 9 + index * 2,
		(index % 2 == 0) and Color3.fromRGB(150, 190, 224) or Color3.fromRGB(104, 138, 172),
		"WindowSnowflake" .. index
	)
	flake.AnchorPoint = Vector2.new(0.5, 0.5)
	flake.ZIndex = 41
	table.insert(snowParts, {
		frame = flake,
		x = 0.12 + index * 0.21,
		y = (index * 0.27) % 1,
		vx = 0.006,
		vy = 0.026 + index * 0.005,
		sway = 0.6 + index * 0.1,
		phase = index * 1.3,
		shift = 0,
		base = 0.7,
		spin = 10 + index * 4,
		icon = true,
	})
end
V2.snowTick = function(dt, t)
	if not appHolder.Visible or not state.animations or V2.minimized then
		return
	end
	local snowW = V2.snowW or W
	local snowH = V2.snowH or H
	for _, p in ipairs(snowParts) do
		p.y = p.y + p.vy * dt
		if p.y > 1.03 then
			p.y = -0.03
		end
		p.x = (p.x + (p.vx + math.sin(t * p.sway + p.phase) * 0.006) * dt) % 1
		if p.x < 0 then
			p.x = p.x + 1
		end
		local f = p.frame
		f.Position = UDim2.fromOffset(p.x * snowW, p.y * snowH)
		if p.icon then
			f.Rotation = (f.Rotation + p.spin * dt) % 360
		else
			f.BackgroundTransparency = math.clamp(p.base + 0.14 * math.sin(t * 1.5 + p.phase), 0.08, 0.9)
		end
	end
end

-- Header ---------------------------------------------------------------------
local header = new("Frame", window, {
	Name = "Header",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.new(1, 0, 0, HEADER_H),
	Active = false,
})

local topStrip = frame(header, "TopStrip", 20, 0, W - 40, 2, P.White, 1)
topStrip.Size = UDim2.new(1, -40, 0, 2)
addGradient(topStrip, "duo", 0)

makeLogoX(header, 46, 16, 16, "HeaderLogo")
makeWordmark(header, 72, 10, 1.1, "HeaderWordmark")
label(header, "Subtitle", CONFIG.Subtitle .. "  \u{2022}  " .. CONFIG.Edition, 73, 53, 370, 14, 10, P.Subtext, false)

local headerDrag = new("Frame", header, {
	Name = "DragArea",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.new(1, -388, 0, 70),
	Active = true,
})

local statusPill = frame(header, "StatusPill", 0, 18, 248, 42, P.Tile, 12, 0.25)
statusPill.AnchorPoint = Vector2.new(1, 0)
statusPill.Position = UDim2.new(1, -140, 0, 18)
addStroke(statusPill, P.Border, 0.84)
	local headerDotHalo = frame(statusPill, "DotHalo", 12, 14, 14, 14, P.Green, 7, 0.84)
	local headerDot = frame(statusPill, "Dot", 15, 17, 8, 8, P.Green, 4)
label(statusPill, "StatusLabel", "Client Status", 35, 5, 100, 14, 10, P.Muted, false)
	local headerStatusValue = label(statusPill, "StatusValue", "Ready", 35, 19, 100, 18, 12, P.Green, true)
frame(statusPill, "VDiv", 138, 9, 1, 24, P.Border, 0, 0.9)
label(statusPill, "VersionLabel", "Version", 152, 5, 84, 14, 10, P.Muted, false)
label(statusPill, "VersionValue", "v" .. CONFIG.Version, 152, 19, 84, 18, 12, P.Text, true)

local maximizeButton = new("TextButton", header, {
	Name = "Maximize",
	Text = "\u{25A1}",
	Font = FONT_BOLD,
	TextSize = 17,
	TextColor3 = P.Subtext,
	AutoButtonColor = false,
	Selectable = false,
	Active = true,
	BorderSizePixel = 0,
	BackgroundColor3 = P.TileHover,
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -96, 0, 23),
	Size = UDim2.fromOffset(32, 32),
})
addCorner(maximizeButton, 9)
addStroke(maximizeButton, P.Border, 0.84)

local minimizeButton = new("TextButton", header, {
	Name = "Minimize",
	Text = "-",
	Font = FONT_BOLD,
	TextSize = 18,
	TextColor3 = P.Subtext,
	AutoButtonColor = false,
	Selectable = false,
	Active = true,
	BorderSizePixel = 0,
	BackgroundColor3 = P.TileHover,
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -56, 0, 23),
	Size = UDim2.fromOffset(32, 32),
})
addCorner(minimizeButton, 9)
addStroke(minimizeButton, P.Border, 0.84)

local closeButton = new("TextButton", header, {
	Name = "Close",
	Text = "\u{00D7}",
	Font = FONT_BOLD,
	TextSize = 20,
	TextColor3 = P.Subtext,
	AutoButtonColor = false,
	Selectable = false,
	Active = true,
	BorderSizePixel = 0,
	BackgroundColor3 = Color3.fromRGB(126, 26, 44),
	BackgroundTransparency = 1,
	AnchorPoint = Vector2.new(1, 0),
	Position = UDim2.new(1, -16, 0, 23),
	Size = UDim2.fromOffset(32, 32),
})
addCorner(closeButton, 9)
addStroke(closeButton, P.Border, 0.84)

local headerLine = divider(header, "HeaderLine", 0, HEADER_H - 1, W, 0.93)
headerLine.Size = UDim2.new(1, 0, 0, 1)

-- Body area (sidebar, content, footer) ----------------------------------------
local bodyArea = new("Frame", window, {
	Name = "BodyArea",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(0, HEADER_H),
	Size = UDim2.new(1, 0, 1, -HEADER_H),
	Active = false,
})

-- Footer ----------------------------------------------------------------------
local footer = new("Frame", bodyArea, {
	Name = "Footer",
	BackgroundColor3 = P.Footer,
	BackgroundTransparency = 0.35,
	BorderSizePixel = 0,
	Position = UDim2.new(0, 0, 1, -FOOTER_H),
	Size = UDim2.new(1, 0, 0, FOOTER_H),
	Active = false,
})
local footerLine = divider(footer, "FooterLine", 0, 0, W, 0.93)
footerLine.Size = UDim2.new(1, 0, 0, 1)
makeLogoX(footer, 18, 16, 10, "FooterLogo")
label(footer, "FooterName", CONFIG.Name .. " " .. CONFIG.Tag, 40, 9, 80, 20, 11, P.Text, true)
frame(footer, "FooterSep", 112, 11, 1, 16, P.Border, 0, 0.82)
label(footer, "FooterNote", "Premium Client  \u{2022}  " .. CONFIG.Edition, 124, 9, 320, 20, 11, P.Muted, false)
local footerRight = label(footer, "FooterRight", "Visualize  \u{2022}  Dominate  \u{2022}  " .. CONFIG.Name, 0, 9, 260, 20, 11, P.Subtext, false, RIGHT)
footerRight.AnchorPoint = Vector2.new(1, 0)
footerRight.Position = UDim2.new(1, -18, 0, 9)
bindAccent2(footerRight, "TextColor3")

-- Sidebar ---------------------------------------------------------------------
local sidebar = frame(bodyArea, "Sidebar", 14, 10, 210, 540, Color3.fromRGB(14, 17, 25), 18)
addStroke(sidebar, P.Border, 0.84)
new("UIGradient", sidebar, {
	Color = colorPair(Color3.fromRGB(21, 25, 36), Color3.fromRGB(9, 11, 17)),
	Rotation = 90,
})
local sideStrip = frame(sidebar, "TopStrip", 18, 0, 174, 2, P.White, 1)
addGradient(sideStrip, "duo", 0)
local navMarker = frame(sidebar, "NavMarker", 4, 17, 3, 22, P.White, 1.5, 0, 5)
addGradient(navMarker, "duo", 90)

-- Sidebar navigation: every page sits in one collapsible category. The five groups
-- match the page types, so the list can grow without crowding the brand card.
local NAV_DEFS = {
	{ id = "overview", labelText = "Overview", icon = "grid", group = "MAIN" },
	{ id = "games", labelText = "Games", icon = "gamepad", group = "MAIN" },
	{ id = "aimbotesp", labelText = "Aimbot & ESP", icon = "crosshair", group = "COMBAT" },
	{ id = "triggerbot", labelText = "Trigger Bot", icon = "target", group = "COMBAT" },
	{ id = "tracers", labelText = "Tracers", icon = "tracer", group = "VISUALS" },
	{ id = "visuals", labelText = "Visuals", icon = "eye", group = "VISUALS" },
	{ id = "hitbox", labelText = "Hitbox", icon = "cube", group = "VISUALS" },
	{ id = "players", labelText = "Players", icon = "users", group = "VISUALS" },
	{ id = "world", labelText = "World", icon = "globe", group = "VISUALS" },
	{ id = "misc", labelText = "Misc", icon = "gift", group = "UTILITIES" },
	{ id = "extras", labelText = "Extras", icon = "spark", group = "UTILITIES" },
	{ id = "interface", labelText = "Interface", icon = "window", group = "OTHER" },
	{ id = "settings", labelText = "Settings", icon = "sliders", group = "OTHER" },
	{ id = "notifications", labelText = "Notifications", icon = "bell", group = "OTHER", badge = "notifications" },
	{ id = "configs", labelText = "Config Manager", icon = "folder", group = "OTHER" },
	{ id = "keybinds", labelText = "Keybinds", icon = "keyboard", group = "OTHER" },
	{ id = "errors", labelText = "Error Logs", icon = "alert", group = "OTHER" },
}
local navItems = {}

do
	local NAV_GROUPS = {
		{ id = "MAIN" },
		{ id = "COMBAT" },
		{ id = "VISUALS" },
		{ id = "UTILITIES" },
		{ id = "OTHER" },
	}
	local NAV_ITEM_H, NAV_ITEM_PITCH = 30, 32
	local NAV_CAT_H, NAV_GROUP_GAP, NAV_TOP = 24, 6, 4
	local NAV_SCROLL_H = 412

	-- The navigation list scrolls on its own, so any number of pages fits above the
	-- brand card. The brand card is a direct child of the sidebar and never moves.
	local navScroll = new("ScrollingFrame", sidebar, {
		Name = "NavScroll",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 8),
		Size = UDim2.fromOffset(210, NAV_SCROLL_H),
		CanvasSize = UDim2.fromOffset(0, 0),
		CanvasPosition = Vector2.new(0, 0),
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = theme.AccentSoft,
		ScrollBarImageTransparency = 0.4,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollingEnabled = true,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		ClipsDescendants = true,
		Active = true,
		Selectable = false,
	})
	navMarker.Parent = navScroll
	-- Thin line that separates the scrolling list from the fixed brand card.
	frame(sidebar, "NavSep", 16, 423, 178, 1, P.Border, 0, 0.8)
	table.insert(themeRefreshers, function()
		navScroll.ScrollBarImageColor3 = theme.AccentSoft
	end)

	local function collapsedSet()
		local text = "," .. tostring(state.navCollapsed or "") .. ","
		local set = {}
		for _, group in ipairs(NAV_GROUPS) do
			if string.find(text, "," .. group.id .. ",", 1, true) ~= nil then
				set[group.id] = true
			end
		end
		return set
	end

	local function buildLayout()
		local collapsed = collapsedSet()
		local y = NAV_TOP
		local positions, catPositions = {}, {}
		for _, group in ipairs(NAV_GROUPS) do
			catPositions[group.id] = y
			y = y + NAV_CAT_H + 2
			if not collapsed[group.id] then
				for _, def in ipairs(NAV_DEFS) do
					if def.group == group.id then
						positions[def.id] = y
						y = y + NAV_ITEM_PITCH
					end
				end
			end
			y = y + NAV_GROUP_GAP
		end
		return positions, catPositions, y
	end

	local navLayoutSig = nil
	local applyNavLayout
	local refreshNavCore

	-- Category headings: a small uppercase name, a thin line and a chevron. A click
	-- folds or unfolds the pages below; the rows slide with a short animation.
	for _, group in ipairs(NAV_GROUPS) do
		local button = new("TextButton", navScroll, {
			Name = "NavCat_" .. group.id,
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			Active = true,
			BorderSizePixel = 0,
			BackgroundColor3 = P.Tile,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(10, 0),
			Size = UDim2.fromOffset(190, NAV_CAT_H),
		})
		addCorner(button, 8)
		local nameLabel = label(button, "Label", group.id, 10, 0, 82, NAV_CAT_H, 9, P.Faint, true)
		local line = frame(button, "Line", 96, math.floor(NAV_CAT_H * 0.5), 68, 1, P.Border, 0, 0.94)
		local chevron = label(button, "Chevron", "\u{25BE}", 166, 0, 18, NAV_CAT_H, 11, P.Faint, true, CENTER)
		local cat = { id = group.id, button = button, label = nameLabel, line = line, chevron = chevron, hovered = false }
		navItems["cat_" .. group.id] = cat
		button.Activated:Connect(function()
			if destroyed then
				return
			end
			V2.nav.toggleGroup(group.id)
		end)
		button.MouseEnter:Connect(function()
			if destroyed then
				return
			end
			cat.hovered = true
			animate(button, 0.12, { BackgroundTransparency = 0.72 })
			refreshNavCore(false)
		end)
		button.MouseLeave:Connect(function()
			if destroyed then
				return
			end
			cat.hovered = false
			animate(button, 0.12, { BackgroundTransparency = 1 })
			refreshNavCore(false)
		end)
	end

	-- Page buttons: compact rows with a small icon and a 12 pt label.
	for _, def in ipairs(NAV_DEFS) do
		local button = new("TextButton", navScroll, {
			Name = "Nav_" .. def.id,
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			Active = true,
			BorderSizePixel = 0,
			BackgroundColor3 = P.White,
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(12, 0),
			Size = UDim2.fromOffset(186, NAV_ITEM_H),
			Visible = false,
		})
		addCorner(button, 10)
		local gradient = new("UIGradient", button, {
			Color = colorPair(theme.Accent, theme.AccentDark),
			Rotation = 0,
		})
		table.insert(accentGradients, { gradient = gradient, kind = "dark" })
		local _, iconParts = makeIcon(button, def.icon, 13, 7, 16, P.Icon)
		local textLabel = label(button, "Label", def.labelText, 38, 0, def.badge and 116 or 138, NAV_ITEM_H, 12, P.Subtext, true)
		local badge, badgeText = nil, nil
		if def.badge then
			-- Unread counter (Notifications row). Hidden while it is zero.
			badge = frame(button, "NavBadge", 158, 7, 22, 16, P.White, 8, 0, 3)
			bindAccent(badge, "BackgroundColor3")
			badgeText = label(badge, "BadgeText", "", 0, 0, 22, 16, 9, P.White, true, CENTER)
			badge.Visible = false
		end
		local item = {
			id = def.id,
			group = def.group,
			button = button,
			iconParts = iconParts,
			label = textLabel,
			badge = badge,
			badgeText = badgeText,
			hovered = false,
			y = 0,
		}
		navItems[def.id] = item
		button.Activated:Connect(function()
			if destroyed then
				return
			end
			selectTab(def.id)
		end)
		button.MouseEnter:Connect(function()
			if destroyed then
				return
			end
			item.hovered = true
			if currentTab ~= def.id then
				animate(button, 0.14, { BackgroundTransparency = 0.88 })
				item.label.TextColor3 = P.Text
				setIconColor(item.iconParts, P.Text)
			end
		end)
		button.MouseLeave:Connect(function()
			if destroyed then
				return
			end
			item.hovered = false
			if currentTab ~= def.id then
				animate(button, 0.14, { BackgroundTransparency = 1 })
				item.label.TextColor3 = P.Subtext
				setIconColor(item.iconParts, theme.AccentSoft)
			end
		end)
	end

	-- Unread counter on the Notifications row.
	local function refreshNotifyBadge(count)
		local item = navItems["notifications"]
		if item == nil or item.badge == nil then
			return
		end
		item.badgeText.Text = count > 9 and "9+" or tostring(count)
		item.badge.Visible = count > 0
	end
	V2.notifyCenter.onUnread = refreshNotifyBadge
	refreshNotifyBadge(V2.notifyCenter.unreadCount())

	-- Scroll the list only when the selected page is outside the visible part.
	local function revealActive(smooth)
		local item = currentTab and navItems[currentTab] or nil
		if item == nil or item.button.Visible ~= true then
			return
		end
		local scrollY = 0
		local posOk, pos = pcall(function()
			return navScroll.CanvasPosition.Y
		end)
		if posOk and type(pos) == "number" then
			scrollY = pos
		end
		local top = item.y
		local bottom = item.y + NAV_ITEM_H
		local target = nil
		if top - 6 < scrollY then
			target = math.max(0, top - 8)
		elseif bottom + 6 > scrollY + NAV_SCROLL_H then
			target = bottom + 8 - NAV_SCROLL_H
		end
		if target == nil then
			return
		end
		if smooth and state.animations then
			animate(navScroll, 0.2, { CanvasPosition = Vector2.new(0, target) })
		else
			navScroll.CanvasPosition = Vector2.new(0, target)
		end
	end

	refreshNavCore = function(smooth)
		local collapsed = collapsedSet()
		local activeItem = nil
		local activeGroup = nil
		for _, def in ipairs(NAV_DEFS) do
			local item = navItems[def.id]
			if currentTab == def.id then
				activeItem = item
				activeGroup = def.group
				item.button.BackgroundTransparency = 0
				item.label.TextColor3 = P.White
				setIconColor(item.iconParts, P.White)
			else
				item.button.BackgroundTransparency = item.hovered and 0.88 or 1
				item.label.TextColor3 = item.hovered and P.Text or P.Subtext
				setIconColor(item.iconParts, item.hovered and P.Text or theme.AccentSoft)
			end
		end
		for _, group in ipairs(NAV_GROUPS) do
			local cat = navItems["cat_" .. group.id]
			local open = not collapsed[group.id]
			cat.chevron.Text = open and "\u{25BE}" or "\u{25B8}"
			if activeGroup == group.id then
				-- The selected page: bright when open, accent tint when folded away.
				cat.label.TextColor3 = open and P.Text or theme.AccentSoft
				cat.chevron.TextColor3 = open and P.Subtext or theme.AccentSoft
			else
				cat.label.TextColor3 = cat.hovered and P.Subtext or P.Faint
				cat.chevron.TextColor3 = cat.hovered and P.Subtext or P.Faint
			end
		end
		if activeItem == nil or activeItem.button.Visible ~= true then
			if navMarker.Visible ~= false then
				navMarker.Visible = false
			end
			return
		end
		navMarker.Visible = true
		local target = UDim2.fromOffset(4, activeItem.y + 4)
		if smooth ~= false and state.animations then
			animate(navMarker, 0.22, { Position = target }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		else
			navMarker.Position = target
		end
		if smooth ~= false then
			revealActive(true)
		end
	end

	applyNavLayout = function(smooth)
		local positions, catPositions, total = buildLayout()
		local collapsed = collapsedSet()
		local duration = (smooth and state.animations) and 0.2 or 0
		for _, group in ipairs(NAV_GROUPS) do
			local cat = navItems["cat_" .. group.id]
			local target = UDim2.fromOffset(10, catPositions[group.id])
			if duration > 0 then
				animate(cat.button, duration, { Position = target })
			else
				cat.button.Position = target
			end
		end
		for _, def in ipairs(NAV_DEFS) do
			local item = navItems[def.id]
			local foldedY = catPositions[def.group] + NAV_CAT_H + 2
			local open = not collapsed[def.group]
			item.y = positions[def.id] or foldedY
			if open then
				if item.button.Visible ~= true then
					-- Unfolding: start at the folded spot so the row slides into place.
					item.button.Position = UDim2.fromOffset(12, foldedY)
					item.button.Visible = true
				end
				local target = UDim2.fromOffset(12, item.y)
				if duration > 0 then
					animate(item.button, duration, { Position = target })
				else
					item.button.Position = target
				end
			else
				item.button.Visible = false
				item.button.Position = UDim2.fromOffset(12, foldedY)
			end
		end
		if duration > 0 then
			animate(navScroll, duration, { CanvasSize = UDim2.fromOffset(0, total) })
		else
			navScroll.CanvasSize = UDim2.fromOffset(0, total)
		end
		navLayoutSig = tostring(state.navCollapsed or "")
		refreshNavCore(smooth)
	end

	-- One helper builds the folded id string. A group id flips that group; an open id
	-- opens that group and leaves the other groups as they are.
	local function foldedString(flipId, openId)
		local collapsed = collapsedSet()
		local ids = {}
		for _, group in ipairs(NAV_GROUPS) do
			local folded = collapsed[group.id] == true
			if group.id == flipId then
				folded = not folded
			elseif group.id == openId then
				folded = false
			end
			if folded then
				table.insert(ids, group.id)
			end
		end
		return table.concat(ids, ",")
	end

	-- setState refreshes the sidebar for "navCollapsed" (see the setState branch).
	V2.nav = {
		toggleGroup = function(groupId)
			if destroyed then
				return
			end
			setState("navCollapsed", foldedString(groupId, nil))
		end,
		-- Sidebar label of a page, used by the Recent Activity log.
		pageLabel = function(tabId)
			for _, def in ipairs(NAV_DEFS) do
				if def.id == tabId then
					return def.labelText or tabId
				end
			end
			return tabId
		end,
		-- Page list for the Keybind Manager.
		list = function()
			return NAV_DEFS
		end,
		-- A page inside a folded category opens that category first.
		ensureVisible = function(tabId)
			local item = navItems[tabId]
			if item == nil or collapsedSet()[item.group] ~= true then
				return
			end
			setState("navCollapsed", foldedString(nil, item.group))
		end,
	}

	refreshNav = function(smooth)
		local sig = tostring(state.navCollapsed or "")
		if sig ~= navLayoutSig then
			-- The folded categories changed (click, API or Reset): move the rows first.
			applyNavLayout(smooth ~= false)
			return
		end
		refreshNavCore(smooth)
	end

	applyNavLayout(false)
end

table.insert(themeRefreshers, function()
	refreshNav()
end)

local brandCard = frame(sidebar, "BrandCard", 12, 430, 186, 98, P.Tile, 14, 0.15)
addStroke(brandCard, P.Border, 0.84)
new("UIGradient", brandCard, {
	Color = colorPair(Color3.fromRGB(30, 22, 30), Color3.fromRGB(13, 18, 27)),
	Rotation = 90,
})
makeLogoX(brandCard, 26, 11, 11, "BrandLogo")
label(brandCard, "Name", CONFIG.Name .. " " .. CONFIG.Tag, 45, 8, 102, 20, 12, P.Text, true)
label(brandCard, "Tagline", CONFIG.Edition, 45, 24, 106, 14, 9, P.Gold, true)
makeIcon(brandCard, "snowflake", 162, 12, 13, Color3.fromRGB(116, 152, 190), "BrandFlake")
frame(brandCard, "Div", 13, 50, 160, 1, P.Border, 0, 0.88)
	local sideStatusHalo = frame(brandCard, "StatusHalo", 12, 62, 14, 14, P.Green, 7, 0.84)
	local sideStatusDot = frame(brandCard, "StatusDot", 15, 65, 8, 8, P.Green, 4)
local sideStatusLabel = label(brandCard, "Status", "Status: Ready", 32, 60, 140, 18, 10, P.Subtext, true)

-- Content container -----------------------------------------------------------
local content = frame(bodyArea, "Content", 238, 10, PAGE_W, PAGE_H, P.Card, 0, 1)

-- Minimized floating bar -------------------------------------------------------
local miniBar = new("Frame", appHolder, {
	Name = "MiniBar",
	BackgroundColor3 = Color3.fromRGB(10, 13, 19),
	BackgroundTransparency = 0.03,
	BorderSizePixel = 0,
	Position = UDim2.fromOffset(0, 0),
	Size = UDim2.fromOffset(MINI_W, MINI_H),
	Active = true,
	Visible = false,
})
addCorner(miniBar, 23)
new("UIGradient", miniBar, {
	Color = colorPair(Color3.fromRGB(24, 30, 42), Color3.fromRGB(20, 12, 16)),
	Rotation = 0,
})
new("UIStroke", miniBar, { Color = P.Ice, Thickness = 1.3, Transparency = 0.3 })
local miniRing = new("Frame", miniBar, {
	Name = "WarmRing",
	BackgroundTransparency = 1,
	BorderSizePixel = 0,
	Active = false,
	Position = UDim2.fromOffset(2, 2),
	Size = UDim2.new(1, -4, 1, -4),
})
addCorner(miniRing, 21)
new("UIStroke", miniRing, { Color = P.Crimson, Thickness = 1, Transparency = 0.6 })
makeLogoX(miniBar, 28, 9, 9, "MiniLogo")
label(miniBar, "Name", CONFIG.Name, 43, 8, 52, 18, 13, P.Text, true)
local miniTag = label(miniBar, "Tag", CONFIG.Tag, 92, 8, 26, 18, 13, P.White, true)
addGradient(miniTag, "duo", 0)
frame(miniBar, "Divider", 120, 13, 1, 20, P.Border, 0, 0.82)
local miniHalo = frame(miniBar, "DotHalo", 130, 12, 14, 14, P.Green, 7, 0.82)
local miniDot = frame(miniBar, "Dot", 133, 15, 8, 8, P.Green, 4)
local miniStatus = label(miniBar, "Status", "Ready", 148, 13, 46, 20, 10, P.Green, true)
makeIcon(miniBar, "snowflake", 222, 16, 14, Color3.fromRGB(112, 148, 186), "MiniFlake")
local miniUIScale = new("UIScale", miniBar, { Scale = 1 })

return {
	holder = appHolder,
	scale = uiScale,
	shadow = appShadow,
	root = appRoot,
	drag = headerDrag,
	maximize = maximizeButton,
	minimize = minimizeButton,
	close = closeButton,
	-- "What's New" button: sits against the status pill (version number), right of the header.
	-- Built inside an IIFE so it adds no top-level local (the local budget stays at 195).
	whatsNew = (function()
		local button = new("TextButton", header, {
			Name = "Button_whatsNew",
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			Active = true,
			BorderSizePixel = 0,
			BackgroundColor3 = P.Tile,
			BackgroundTransparency = 0.25,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -396, 0, 18),
			Size = UDim2.fromOffset(112, 42),
			ZIndex = 2,
		})
		addCorner(button, 12)
		local stroke = addStroke(button, P.Border, 0.84)
		local _, parts = makeIcon(button, "spark", 14, 14, 14, P.Icon)
		bindIcon(parts, false)
		label(button, "Label", "What's New", 33, 0, 72, 42, 11, P.Text, true)
		button.MouseEnter:Connect(function()
			if destroyed then
				return
			end
			animate(button, 0.12, { BackgroundColor3 = P.TileHover, BackgroundTransparency = 0.05 })
			animate(stroke, 0.12, { Color = theme.Accent, Transparency = 0.4 })
		end)
		button.MouseLeave:Connect(function()
			if destroyed then
				return
			end
			animate(button, 0.12, { BackgroundColor3 = P.Tile, BackgroundTransparency = 0.25 })
			animate(stroke, 0.12, { Color = P.Border, Transparency = 0.84 })
		end)
		return button
	end)(),
			body = bodyArea,
		status = sideStatusLabel,
		statusDot = sideStatusDot,
		statusHalo = sideStatusHalo,
		headerStatus = headerStatusValue,
		headerDot = headerDot,
		headerHalo = headerDotHalo,
		content = content,
	mini = miniBar,
	miniScale = miniUIScale,
	miniStatus = miniStatus,
	miniDot = miniDot,
	miniHalo = miniHalo,
	navMarker = navMarker,
}
end)()

V2.build.advance("shell")

-- ============================================================================
-- UI registries filled by the page builders (kept on V2 to stay under the local limit)
-- ============================================================================
-- Widget handles that start empty (tracerCountLabel, emptyTracers,
-- emptyTracersHint, tracerListFrame, saveStatusLabel, themeNameLabel,
-- tracerPreviewLine, tracerPreviewDot, recentLabel, lastListSignature) are
-- added by the page builders; dashboard runtime handles live on V2.overview.
V2.reg = {
	pages = {},
	togglesByKey = {},
	segmentsByKey = {},
	steppersByKey = {},
	swatchesByKey = {},
	extraControls = {},
	themeButtons = {},
	aboutValues = {},
	preview = { parts = {}, summaryLabels = {} },
	espRows = {},
	tracerRows = {},
}
V2.inspector = { fields = {} }
V2.inspectRows = {}
V2.worldUi = {}
V2.ammoUi = {}
V2.triggerUi = {}
V2.extrasUi = {}
V2.ammoDefault = 999
V2.sessionValues = {}

local function createPage(id)
	local page = new("Frame", SHELL.content, {
		Name = "Page_" .. id,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(PAGE_W, PAGE_H),
		Visible = false,
		Active = false,
	})
	V2.reg.pages[id] = page
	return page
end

-- Every page has its own header: a small accent badge with the page icon, the title,
-- a one-line subtitle, a short accent line and a tag that shows the sidebar category.
-- The Christmas Edition pill stays on the right of every page.
local function createStandardPage(id, titleValue, subtitleValue, iconKind, tagText)
	local page = createPage(id)
	local badge = frame(page, "PageBadge", 0, 5, 38, 38, P.Tile, 12)
	local badgeGradient = new("UIGradient", badge, {
		Color = colorPair(theme.Accent, theme.AccentDark),
		Rotation = 40,
	})
	table.insert(accentGradients, { gradient = badgeGradient, kind = "dark" })
	local badgeStroke = addStroke(badge, P.Border, 0.6, 1.2)
	bindAccent(badgeStroke, "Color")
	makeIcon(badge, iconKind or "spark", 9, 9, 20, P.White)
	label(page, "PageTitle", titleValue, 48, 2, 560, 28, 22, P.Text, true)
	label(page, "PageSubtitle", subtitleValue, 49, 30, 560, 16, 11, P.Subtext, false)
	local accentLine = frame(page, "PageAccentLine", 49, 50, 46, 2, P.White, 1)
	addGradient(accentLine, "duo", 0)
	if tagText then
		label(page, "PageTag", tagText, PAGE_W - 290, 10, 130, 16, 9, P.Faint, true, RIGHT)
	end
	local pill = frame(page, "PagePill", PAGE_W - 150, 5, 148, 26, P.Tile, 13, 0.2)
	addStroke(pill, P.Gold, 0.55, 1)
	label(pill, "Label", CONFIG.Edition, 0, 0, 148, 26, 9, P.Gold, true, CENTER)
	local body = frame(page, "Body", 0, 54, PAGE_W, BODY_H, P.Card, 0, 1)
	return page, body
end

local function addToggleRow(card, key, rowY, titleText, descText, cardWidth)
	-- Text boxes stop before the toggle so narrow cards (380 px) do not overflow.
	local titleWidth = math.max(120, cardWidth - 96)
	local descWidth = math.max(120, cardWidth - 116)
	label(card, "Label_" .. key, titleText, 16, rowY, titleWidth, 15, 12, P.Text, true)
	label(card, "Desc_" .. key, descText, 16, rowY + 15, descWidth, 14, 10, P.Muted, false)
	local toggle = makeToggle(card, cardWidth - 60, rowY + 2, state[key], function(value)
		setState(key, value)
	end, "Toggle_" .. key)
	V2.reg.togglesByKey[key] = toggle
	return toggle
end
-- ============================================================================
-- Overview page: premium Christmas dashboard
-- Welcome banner, four live status cards, Latest Update (read from
-- CONFIG.UpdateHistory), Quick Actions, Recent Activity and the About panel.
-- ============================================================================
do
	local page = createPage("overview")

	local HERO_H = 96
	local MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }

	local function truncateLabel(lbl)
		lbl.TextTruncate = Enum.TextTruncate.AtEnd
		return lbl
	end

	-- Soften snowflake icon parts (frames only) so they read as a background mark.
	local function fadeIcon(parts, transparency)
		for _, part in ipairs(parts) do
			if part.property == "BackgroundColor3" then
				part.object.BackgroundTransparency = transparency
			end
		end
	end

	local function toneMark(instance, property, tone)
		if tone == 1 then
			bindAccent(instance, property)
		elseif tone == 2 then
			bindAccent2(instance, property)
		else
			instance[property] = P.Green
		end
		return instance
	end

	local function fmtDate(text)
		local year, month, day = string.match(tostring(text or ""), "^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
		if year and MONTHS[tonumber(month) or 0] then
			return MONTHS[tonumber(month)] .. " " .. tostring(tonumber(day)) .. ", " .. year
		end
		if tostring(text or "") ~= "" then
			return tostring(text)
		end
		return "Date not set"
	end

	-- Newest release of CONFIG.UpdateHistory (same source as the What's New window).
	-- A new release block pasted at the top of the list shows here with no other edits.
	local function latestRelease()
		local best, bestKey = nil, nil
		for _, release in ipairs(CONFIG.UpdateHistory or {}) do
			if type(release) == "table" then
				local key = string.match(tostring(release.date or ""), "^%d%d%d%d%-%d%d%-%d%d$") or "0000-00-00"
				if best == nil or key > bestKey then
					best, bestKey = release, key
				end
			end
		end
		return best
	end

	-- ========================================================================
	-- 1. Welcome banner: winter night scene, title, version badge, What's New?
	-- ========================================================================
	local hero = frame(page, "Hero", 0, 0, PAGE_W, HERO_H, Color3.fromRGB(10, 20, 38), 18)
	hero.ClipsDescendants = true
	new("UIGradient", hero, {
		Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(15, 30, 56)),
			ColorSequenceKeypoint.new(0.55, Color3.fromRGB(9, 17, 32)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(6, 9, 16)),
		}),
		Rotation = 14,
	})
	addStroke(hero, P.Border, 0.72, 1.2)
	local heroWarm = frame(hero, "HeroGlowWarm", -90, -110, 260, 260, P.White, 130, 0.9)
	bindAccent(heroWarm, "BackgroundColor3")
	local heroCool = frame(hero, "HeroGlowCool", 470, -150, 340, 340, P.White, 170, 0.9)
	bindAccent2(heroCool, "BackgroundColor3")

	-- Winter night scenery: moon, pine silhouettes, Christmas tree, snowflakes.
	frame(hero, "HeroMoonHalo", 578, -26, 96, 96, Color3.fromRGB(168, 204, 240), 48, 0.88)
	frame(hero, "HeroMoon", 594, -10, 64, 64, Color3.fromRGB(214, 231, 249), 32, 0.2)
	local heroPines = {
		{ x = 338, y = 70, size = 24, color = Color3.fromRGB(15, 30, 48) },
		{ x = 368, y = 60, size = 34, color = Color3.fromRGB(12, 25, 41) },
		{ x = 404, y = 72, size = 20, color = Color3.fromRGB(18, 34, 54) },
		{ x = 436, y = 62, size = 32, color = Color3.fromRGB(13, 27, 44) },
		{ x = 470, y = 72, size = 22, color = Color3.fromRGB(18, 34, 54) },
		{ x = 500, y = 66, size = 28, color = Color3.fromRGB(14, 29, 46) },
		{ x = 676, y = 66, size = 28, color = Color3.fromRGB(14, 29, 46) },
		{ x = 706, y = 72, size = 22, color = Color3.fromRGB(18, 34, 54) },
		{ x = 728, y = 68, size = 26, color = Color3.fromRGB(13, 27, 44) },
	}
	for index, pine in ipairs(heroPines) do
		makeIcon(hero, "tree", pine.x, pine.y, pine.size, pine.color, "HeroPine" .. index)
	end
	local treeGlow = frame(hero, "HeroTreeGlow", 592, 30, 74, 74, P.White, 37, 0.86)
	bindAccent(treeGlow, "BackgroundColor3")
	makeIcon(hero, "tree", 604, 40, 52, Color3.fromRGB(22, 92, 74), "HeroTree")
	local heroLights = {
		{ x = 622, y = 60, size = 5, color = P.Crimson },
		{ x = 636, y = 68, size = 4, color = P.Gold },
		{ x = 612, y = 70, size = 4, color = P.Crimson },
		{ x = 628, y = 78, size = 5, color = P.Crimson },
		{ x = 642, y = 82, size = 4, color = P.Gold },
	}
	for index, spec in ipairs(heroLights) do
		frame(hero, "HeroLight" .. index, spec.x, spec.y, spec.size, spec.size, spec.color, spec.size / 2, 0.1)
	end
	local heroFlakes = {
		{ x = 332, y = 10, size = 13 },
		{ x = 492, y = 8, size = 10 },
		{ x = 560, y = 62, size = 12 },
		{ x = 668, y = 22, size = 9 },
		{ x = 874, y = 70, size = 11 },
		{ x = 520, y = 80, size = 8 },
	}
	for index, spec in ipairs(heroFlakes) do
		local _, flakeParts = makeIcon(hero, "snowflake", spec.x, spec.y, spec.size, Color3.fromRGB(120, 162, 200), "HeroFlake" .. index)
		fadeIcon(flakeParts, 0.42)
	end

	-- Title block on the left.
	local heroBarGlow = frame(hero, "HeroBarGlow", 12, 16, 12, 62, P.White, 6, 0.86)
	bindAccent(heroBarGlow, "BackgroundColor3")
	local heroBar = frame(hero, "HeroAccentBar", 16, 18, 4, 58, P.White, 2)
	bindAccent(heroBar, "BackgroundColor3")
	local welcomeWord = label(hero, "Welcome", "Welcome", 30, 6, 148, 36, 28, P.White, true)
	welcomeWord.Font = FONT_BLACK
	local welcomeBack = label(hero, "WelcomeAccent", "Back!", 178, 6, 110, 36, 28, P.White, true)
	welcomeBack.Font = FONT_BLACK
	bindAccent(welcomeBack, "TextColor3")
	label(hero, "WelcomeSub", "Enjoy your time with XTRAA V2", 31, 44, 300, 16, 11, P.Subtext, false)
	local editionPill = frame(hero, "HeroEdition", 31, 65, 124, 17, P.Tile, 8, 0.3)
	addStroke(editionPill, P.Gold, 0.6, 1)
	label(editionPill, "Text", CONFIG.Edition, 0, 0, 124, 17, 9, P.Gold, true, CENTER)

	-- Version badge and What's New? button on the right.
	local whatsNewBtn = new("TextButton", hero, {
		Name = "Button_overviewWhatsNew",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Active = true,
		BorderSizePixel = 0,
		BackgroundColor3 = P.Tile,
		BackgroundTransparency = 0.12,
		Position = UDim2.fromOffset(PAGE_W - 16 - 110, 31),
		Size = UDim2.fromOffset(110, 34),
	})
	addCorner(whatsNewBtn, 12)
	local whatsNewStroke = addStroke(whatsNewBtn, P.Border, 0.84, 1.1)
	local _, whatsNewIcon = makeIcon(whatsNewBtn, "info", 11, 11, 12, P.Icon, "Icon")
	bindIcon(whatsNewIcon, true)
	label(whatsNewBtn, "Label", "What's New?", 27, 0, 78, 34, 10, P.Text, true)
	whatsNewBtn.MouseEnter:Connect(function()
		if not destroyed then
			animate(whatsNewBtn, 0.12, { BackgroundColor3 = P.TileHover, BackgroundTransparency = 0.04 })
			animate(whatsNewStroke, 0.12, { Color = theme.Accent, Transparency = 0.4 })
		end
	end)
	whatsNewBtn.MouseLeave:Connect(function()
		if not destroyed then
			animate(whatsNewBtn, 0.12, { BackgroundColor3 = P.Tile, BackgroundTransparency = 0.12 })
			animate(whatsNewStroke, 0.12, { Color = P.Border, Transparency = 0.84 })
		end
	end)
	whatsNewBtn.Activated:Connect(function()
		if not destroyed and V2.changelog and V2.changelog.open then
			V2.changelog.open()
		end
	end)
	local versionBadge = frame(hero, "VersionBadge", PAGE_W - 16 - 110 - 8 - 92, 33, 92, 30, P.White, 15, 0.78)
	bindAccent(versionBadge, "BackgroundColor3")
	local versionStroke = addStroke(versionBadge, P.Border, 0.84, 1.1)
	bindAccent(versionStroke, "Color")
	versionStroke.Transparency = 0.45
	bindAccent2(frame(versionBadge, "Dot", 12, 12, 6, 6, P.White, 3), "BackgroundColor3")
	label(versionBadge, "Label", "v" .. CONFIG.Version, 0, 0, 92, 30, 12, P.White, true, CENTER)

	-- Subtle falling snow inside the banner, driven by the window snow tick.
	local heroSnow = {}
	local heroSnowSpecs = {
		{ x = 60, y = 0.1, size = 2, speed = 0.05, sway = 0.9, drift = 5, phase = 0.4 },
		{ x = 130, y = 0.7, size = 3, speed = 0.07, sway = 0.7, drift = 7, phase = 1.8 },
		{ x = 250, y = 0.4, size = 2, speed = 0.06, sway = 1.1, drift = 6, phase = 3.0 },
		{ x = 360, y = 0.8, size = 3, speed = 0.045, sway = 0.8, drift = 6, phase = 4.2 },
		{ x = 450, y = 0.2, size = 2, speed = 0.08, sway = 1.0, drift = 5, phase = 5.1 },
		{ x = 540, y = 0.55, size = 3, speed = 0.055, sway = 0.6, drift = 8, phase = 0.9 },
		{ x = 620, y = 0.15, size = 2, speed = 0.065, sway = 0.9, drift = 5, phase = 2.4 },
		{ x = 760, y = 0.6, size = 3, speed = 0.05, sway = 0.8, drift = 7, phase = 3.7 },
		{ x = 860, y = 0.3, size = 2, speed = 0.075, sway = 1.2, drift = 4, phase = 5.6 },
	}
	for index, spec in ipairs(heroSnowSpecs) do
		local baseAlpha = 0.4 + (index % 3) * 0.1
		local dot = frame(hero, "HeroSnow" .. index, spec.x, spec.y * HERO_H, spec.size, spec.size, P.Snow, math.floor(spec.size / 2 + 0.5), baseAlpha)
		table.insert(heroSnow, {
			frame = dot,
			x = spec.x,
			y = spec.y,
			speed = spec.speed,
			sway = spec.sway,
			drift = spec.drift,
			phase = spec.phase,
			base = baseAlpha,
		})
	end
	local heroSnowTime = 0
	local baseSnowTick = V2.snowTick
	V2.snowTick = function(dt, t)
		if baseSnowTick then
			baseSnowTick(dt, t)
		end
		if destroyed or not state.animations or V2.minimized or not SHELL.holder.Visible or not page.Visible then
			return
		end
		heroSnowTime = heroSnowTime + dt
		for _, flake in ipairs(heroSnow) do
			flake.y = flake.y + flake.speed * dt
			if flake.y > 1.04 then
				flake.y = -0.04
			end
			local f = flake.frame
			f.Position = UDim2.fromOffset(flake.x + math.sin(heroSnowTime * flake.sway + flake.phase) * flake.drift, flake.y * HERO_H)
			f.BackgroundTransparency = math.clamp(flake.base + 0.15 * math.sin(heroSnowTime * 1.6 + flake.phase), 0.2, 0.85)
		end
	end

	-- ========================================================================
	-- 2. Status cards: Client Status, Performance, Ping, Current Game.
	--    Every value comes from live client data (no fixed numbers).
	-- ========================================================================
	local statusCards = {}
	local statusDefs = {
		{ key = "client", titleText = "Client Status", icon = "rocket", tone = 1, valueText = "Ready", hintText = "All systems online" },
		{ key = "performance", titleText = "Performance", icon = "stats", tone = 2, valueText = "-- FPS", hintText = "Measuring..." },
		{ key = "ping", titleText = "Ping", icon = "wifi", tone = 1, valueText = "--", hintText = "Checking connection..." },
		{ key = "game", titleText = "Current Game", icon = "gamepad", tone = 2, valueText = "Loading...", hintText = "Reading game details..." },
	}
	local STATUS_Y, STATUS_W, STATUS_H, STATUS_GAP = 104, 219, 62, 10
	for index, def in ipairs(statusDefs) do
		local warm = def.tone == 1
		local card = frame(page, "StatusCard_" .. def.key, (index - 1) * (STATUS_W + STATUS_GAP), STATUS_Y, STATUS_W, STATUS_H, P.Card, 14)
		card.ClipsDescendants = true
		new("UIGradient", card, {
			Color = colorPair(warm and Color3.fromRGB(46, 17, 25) or Color3.fromRGB(14, 28, 46), warm and Color3.fromRGB(15, 12, 18) or Color3.fromRGB(9, 13, 21)),
			Rotation = 90,
		})
		local stroke = addStroke(card, P.Border, 0.84, 1.2)
		if warm then
			bindAccent(stroke, "Color")
		else
			bindAccent2(stroke, "Color")
		end
		stroke.Transparency = 0.5
		local glow = frame(card, "Glow", -24, -36, 112, 112, P.White, 56, 0.9)
		if warm then
			bindAccent(glow, "BackgroundColor3")
		else
			bindAccent2(glow, "BackgroundColor3")
		end
		local _, iconParts = makeIcon(card, def.icon, 14, 15, 30, P.Icon, "Icon")
		if warm then
			bindIcon(iconParts, false)
		else
			bindIcon(iconParts, true)
		end
		local _, flakeParts = makeIcon(card, "snowflake", STATUS_W - 30, 7, 20, Color3.fromRGB(120, 162, 200), "Flake")
		fadeIcon(flakeParts, 0.55)
		label(card, "Title", def.titleText, 54, 8, STATUS_W - 84, 14, 10, P.Subtext, false)
		local value = truncateLabel(label(card, "Value", def.valueText, 54, 21, STATUS_W - 66, 22, 16, P.Text, true))
		local hint = truncateLabel(label(card, "Hint", def.hintText, 54, 43, STATUS_W - 66, 13, 9, P.Muted, false))
		statusCards[def.key] = { frame = card, value = value, hint = hint, stroke = stroke }
	end
	local clientDot = frame(statusCards.client.frame, "ReadyDot", 102, 29, 7, 7, P.Green, 3.5)

	-- ========================================================================
	-- 3. Latest Update: the newest entry of CONFIG.UpdateHistory (the same list
	--    that feeds the What's New window, so adding a release block is enough).
	-- ========================================================================
	local LU_W, LU_H = 572, 282
	local latestPanel = frame(page, "LatestUpdate", 0, 174, LU_W, LU_H, P.Card, 16)
	latestPanel.ClipsDescendants = true
	new("UIGradient", latestPanel, {
		Color = colorPair(P.CardTop, P.CardBottom),
		Rotation = 90,
	})
	addStroke(latestPanel, P.Border, 0.82, 1.2)
	local latestWarm = frame(latestPanel, "GlowWarm", -130, 110, 300, 300, P.White, 150, 0.93)
	bindAccent(latestWarm, "BackgroundColor3")
	local latestCool = frame(latestPanel, "GlowCool", 372, -110, 310, 310, P.White, 155, 0.9)
	bindAccent2(latestCool, "BackgroundColor3")

	local _, starParts = makeIcon(latestPanel, "star", 16, 10, 15, P.Icon, "LatestIcon")
	bindIcon(starParts, false)
	label(latestPanel, "Title", "Latest Update", 37, 7, 200, 22, 14, P.Text, true)
	-- NEW pill sits beside the heading so the top-right corner stays clear for the changelog button.
	local newPill = frame(latestPanel, "NewPill", 154, 8, 46, 20, P.White, 10)
	bindAccent(newPill, "BackgroundColor3")
	newPill.BackgroundTransparency = 0.1
	addStroke(newPill, P.White, 0.72, 1)
	label(newPill, "Text", "NEW", 0, 0, 46, 20, 9, P.White, true, CENTER)

	local latest = latestRelease()
	local latestVersion = label(latestPanel, "Version", "v" .. tostring(latest and latest.version or CONFIG.Version), 16, 36, 62, 20, 15, P.White, true)
	bindAccent(latestVersion, "TextColor3")
	label(latestPanel, "Sep", "\u{2014}", 78, 38, 14, 18, 11, P.Faint, false)
	truncateLabel(label(latestPanel, "Date", fmtDate(latest and latest.date), 92, 38, 180, 18, 11, P.Subtext, false))
	truncateLabel(label(latestPanel, "ReleaseName", tostring(latest and latest.name or "No releases yet"), 16, 56, 336, 18, 12, P.Text, true))
	local summaryLabel = label(latestPanel, "Summary", latest and type(latest.summary) == "string" and latest.summary or "", 16, 75, 336, 26, 10, P.Subtext, false)
	summaryLabel.TextWrapped = true
	summaryLabel.TextYAlignment = Enum.TextYAlignment.Top

	-- New Features / Improvements / Bug Fixes for the newest release (up to two
	-- notes each; "+N more" points to the full changelog).
	local sectionSpecs = {
		{ key = "features", title = "NEW FEATURES", tone = 0 },
		{ key = "improvements", title = "IMPROVEMENTS", tone = 2 },
		{ key = "fixes", title = "BUG FIXES", tone = 1 },
	}
	-- Notes wrap to two lines; with three sections on one release the cap drops
	-- to one note each so the list always ends above the artwork along the bottom.
	local sectionCount = 0
	for _, spec in ipairs(sectionSpecs) do
		local items = latest and latest[spec.key]
		if type(items) == "table" and #items > 0 then
			sectionCount = sectionCount + 1
		end
	end
	local maxBullets = sectionCount >= 3 and 1 or 2
	local NOTE_CHARS_PER_LINE = 56
	local sy = 104
	for _, spec in ipairs(sectionSpecs) do
		local items = latest and latest[spec.key]
		if type(items) == "table" and #items > 0 then
			toneMark(frame(latestPanel, "Section_" .. spec.key .. "Mark", 16, sy + 4, 6, 6, P.White, 3), "BackgroundColor3", spec.tone)
			toneMark(label(latestPanel, "Section_" .. spec.key, spec.title, 26, sy, 200, 13, 9, P.White, true), "TextColor3", spec.tone)
			local extra = #items - maxBullets
			if extra > 0 then
				label(latestPanel, "Section_" .. spec.key .. "More", "+" .. tostring(extra) .. " more", 236, sy, 116, 13, 9, P.Faint, false, RIGHT)
			end
			sy = sy + 14
			for itemIndex = 1, math.min(#items, maxBullets) do
				local noteText = tostring(items[itemIndex])
				local noteHeight = math.ceil(#noteText / NOTE_CHARS_PER_LINE) > 1 and 25 or 13
				frame(latestPanel, "Section_" .. spec.key .. "Dot" .. itemIndex, 23, sy + 4, 4, 4, P.Faint, 2)
				local note = label(latestPanel, "Section_" .. spec.key .. "Note" .. itemIndex, noteText, 31, sy, 321, noteHeight, 10, P.Subtext, false)
				note.TextWrapped = true
				note.TextTruncate = Enum.TextTruncate.AtEnd
				sy = sy + noteHeight + 1
			end
			sy = sy + 3
		end
	end

	-- Snowy night artwork on the right side of the panel (custom X logo kept).
	local latestLogoGlow = frame(latestPanel, "LatestLogoGlow", 410, 82, 124, 124, P.White, 62, 0.86)
	bindAccent(latestLogoGlow, "BackgroundColor3")
	local latestLogoGlowIce = frame(latestPanel, "LatestLogoGlowIce", 452, 118, 84, 84, P.White, 42, 0.88)
	bindAccent2(latestLogoGlowIce, "BackgroundColor3")
	local artworkPines = {
		{ x = 362, y = 186, size = 38, color = Color3.fromRGB(15, 33, 50) },
		{ x = 392, y = 200, size = 24, color = Color3.fromRGB(20, 41, 60) },
		{ x = 514, y = 190, size = 34, color = Color3.fromRGB(15, 33, 50) },
		{ x = 538, y = 204, size = 22, color = Color3.fromRGB(20, 41, 60) },
		{ x = 486, y = 206, size = 22, color = Color3.fromRGB(18, 37, 55) },
	}
	for index, pine in ipairs(artworkPines) do
		makeIcon(latestPanel, "tree", pine.x, pine.y, pine.size, pine.color, "LatestPine" .. index)
	end
	frame(latestPanel, "LatestSnowHill", 352, 214, 210, 44, Color3.fromRGB(186, 212, 238), 22, 0.82)
	frame(latestPanel, "LatestSnowHillSmall", 496, 228, 84, 30, Color3.fromRGB(166, 196, 228), 15, 0.84)
	makeLogoX(latestPanel, 90, 422, 92, "LatestLogo")
	local artFlakes = {
		{ x = 380, y = 66, size = 22 },
		{ x = 534, y = 82, size = 14 },
		{ x = 552, y = 136, size = 10 },
		{ x = 356, y = 122, size = 9 },
	}
	for index, spec in ipairs(artFlakes) do
		local _, flakeParts = makeIcon(latestPanel, "snowflake", spec.x, spec.y, spec.size, Color3.fromRGB(120, 162, 200), "LatestFlake" .. index)
		fadeIcon(flakeParts, 0.38)
	end
	local artSparks = {
		{ x = 494, y = 70, size = 4, color = P.Snow },
		{ x = 540, y = 158, size = 3, color = P.Gold },
		{ x = 372, y = 172, size = 3, color = P.Snow },
		{ x = 506, y = 216, size = 4, color = P.Crimson },
	}
	for index, spec in ipairs(artSparks) do
		local spark = frame(latestPanel, "LatestSpark" .. index, spec.x, spec.y, spec.size, spec.size, spec.color, spec.size / 2, 0.25)
		spark.Rotation = 45
	end

	-- Compact button in the top-right corner, on the heading row. It opens the same
	-- Update History window. On hover a crimson-to-ice wash fades in over the tile,
	-- the border brightens and the arrow slides 2 px right. Built in a closure so
	-- its helpers add no locals to this page block.
	local changelogButton = (function()
		local button = new("TextButton", latestPanel, {
			Name = "Button_viewChangelog",
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			Active = true,
			BorderSizePixel = 0,
			BackgroundColor3 = P.Tile,
			BackgroundTransparency = 0.2,
			Position = UDim2.fromOffset(LU_W - 16 - 156, 6),
			Size = UDim2.fromOffset(156, 24),
		})
		addCorner(button, 8)
		local stroke = addStroke(button, P.Border, 0.84, 1)
		local wash = frame(button, "HoverWash", 0, 0, 156, 24, P.White, 8, 1, 1)
		addGradient(wash, "duo", 0)
		local text = label(button, "Label", "View Full Changelog", 10, 0, 120, 24, 10, P.Text, true)
		local arrow, arrowParts = makeIcon(button, "arrowRight", 134, 7, 10, P.Icon, "Arrow")
		bindIcon(arrowParts, true)

		local hovered, pressed = false, false
		local function paint()
			local hot = hovered or pressed
			animate(wash, 0.16, { BackgroundTransparency = pressed and 0.74 or (hot and 0.84 or 1) })
			animate(button, 0.16, { BackgroundTransparency = pressed and 0.02 or (hot and 0.06 or 0.2) })
			animate(stroke, 0.16, { Color = hot and P.White or P.Border, Transparency = hot and 0.45 or 0.84 })
			animate(text, 0.16, { TextColor3 = hot and P.White or P.Text })
			animate(arrow, 0.16, { Position = UDim2.fromOffset(hot and 136 or 134, 7) })
		end

		button.MouseEnter:Connect(function()
			if destroyed then
				return
			end
			hovered = true
			paint()
		end)
		button.MouseLeave:Connect(function()
			if destroyed then
				return
			end
			hovered = false
			pressed = false
			paint()
		end)
		button.MouseButton1Down:Connect(function()
			if destroyed then
				return
			end
			pressed = true
			paint()
		end)
		button.MouseButton1Up:Connect(function()
			if destroyed then
				return
			end
			pressed = false
			paint()
		end)
		button.Activated:Connect(function()
			if destroyed then
				return
			end
			if V2.sounds then
				V2.sounds.play("click")
			end
			if V2.changelog and V2.changelog.open then
				V2.changelog.open()
			end
		end)
		return button
	end)()

	-- ========================================================================
	-- 4. Quick Actions: navigation shortcuts (open the matching page).
	-- ========================================================================
	local QA_X, QA_Y, QA_W, QA_H = 582, 174, 326, 158
	local quickPanel = frame(page, "QuickActions", QA_X, QA_Y, QA_W, QA_H, P.Card, 16)
	quickPanel.ClipsDescendants = true
	new("UIGradient", quickPanel, {
		Color = colorPair(P.CardTop, P.CardBottom),
		Rotation = 90,
	})
	addStroke(quickPanel, P.Border, 0.82, 1.2)
	local quickCool = frame(quickPanel, "GlowCool", 196, -130, 280, 280, P.White, 140, 0.92)
	bindAccent2(quickCool, "BackgroundColor3")
	local _, boltParts = makeIcon(quickPanel, "bolt", 13, 10, 15, P.Icon, "QuickIcon")
	bindIcon(boltParts, false)
	label(quickPanel, "Title", "Quick Actions", 34, 6, 200, 22, 14, P.Text, true)

	local quickActions = {
		{ tab = "aimbotesp", titleText = "Aimbot & ESP", icon = "crosshair" },
		{ tab = "triggerbot", titleText = "Trigger Bot", icon = "bolt" },
		{ tab = "tracers", titleText = "Tracers", icon = "tracer" },
		{ tab = "visuals", titleText = "Visuals", icon = "eye" },
		{ tab = "players", titleText = "Players", icon = "users" },
		{ tab = "misc", titleText = "Misc", icon = "cube" },
	}
	for index, def in ipairs(quickActions) do
		local col = (index - 1) % 3
		local row = math.floor((index - 1) / 3)
		local btn = new("TextButton", quickPanel, {
			Name = "QuickAction_" .. def.tab,
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			Active = true,
			BorderSizePixel = 0,
			BackgroundColor3 = P.Tile,
			BackgroundTransparency = 0.15,
			Position = UDim2.fromOffset(12 + col * 103, 36 + row * 58),
			Size = UDim2.fromOffset(95, 52),
		})
		addCorner(btn, 10)
		local btnStroke = addStroke(btn, P.Border, 0.88, 1)
		local _, iconParts = makeIcon(btn, def.icon, 39, 8, 16, P.Icon, "Icon")
		bindIcon(iconParts, false)
		local btnTitle = label(btn, "Title", def.titleText, 2, 29, 91, 16, 9, P.Subtext, true, CENTER)
		btn.MouseEnter:Connect(function()
			if not destroyed then
				animate(btn, 0.12, { BackgroundColor3 = P.TileHover, BackgroundTransparency = 0.02 })
				animate(btnStroke, 0.12, { Color = theme.Accent, Transparency = 0.25 })
				animate(btnTitle, 0.12, { TextColor3 = P.White })
			end
		end)
		btn.MouseLeave:Connect(function()
			if not destroyed then
				animate(btn, 0.12, { BackgroundColor3 = P.Tile, BackgroundTransparency = 0.15 })
				animate(btnStroke, 0.12, { Color = P.Border, Transparency = 0.88 })
				animate(btnTitle, 0.12, { TextColor3 = P.Subtext })
			end
		end)
		btn.Activated:Connect(function()
			if not destroyed then
				selectTab(def.tab)
			end
		end)
	end

	-- ========================================================================
	-- 5. Recent Activity: real client events with a clear button.
	-- ========================================================================
	local RA_X, RA_Y, RA_W, RA_H = 582, 340, 326, 116
	local ACTIVITY_ROW_H = 22
	local activityPanel = frame(page, "RecentActivity", RA_X, RA_Y, RA_W, RA_H, P.Card, 16)
	activityPanel.ClipsDescendants = true
	new("UIGradient", activityPanel, {
		Color = colorPair(P.CardTop, P.CardBottom),
		Rotation = 90,
	})
	addStroke(activityPanel, P.Border, 0.82, 1.2)
	local activityWarm = frame(activityPanel, "GlowWarm", -110, -150, 260, 260, P.White, 130, 0.94)
	bindAccent(activityWarm, "BackgroundColor3")
	local _, clockParts = makeIcon(activityPanel, "clock", 13, 10, 15, P.Icon, "ActivityIcon")
	bindIcon(clockParts, false)
	label(activityPanel, "Title", "Recent Activity", 34, 6, 180, 22, 14, P.Text, true)
	local clearBtn = new("TextButton", activityPanel, {
		Name = "Button_clearActivity",
		Text = "Clear",
		Font = FONT_BOLD,
		TextSize = 9,
		TextColor3 = P.Subtext,
		AutoButtonColor = false,
		Selectable = false,
		Active = true,
		BorderSizePixel = 0,
		BackgroundColor3 = P.Tile,
		BackgroundTransparency = 0.1,
		Position = UDim2.fromOffset(RA_W - 10 - 50, 7),
		Size = UDim2.fromOffset(50, 20),
	})
	addCorner(clearBtn, 10)
	addStroke(clearBtn, P.Border, 0.86, 1)
	clearBtn.MouseEnter:Connect(function()
		if not destroyed then
			animate(clearBtn, 0.12, { BackgroundColor3 = P.TileHover, TextColor3 = P.White })
		end
	end)
	clearBtn.MouseLeave:Connect(function()
		if not destroyed then
			animate(clearBtn, 0.12, { BackgroundColor3 = P.Tile, TextColor3 = P.Subtext })
		end
	end)
	local activityList = new("ScrollingFrame", activityPanel, {
		Name = "ActivityList",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.fromOffset(0, 0),
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = P.Border,
		ScrollBarImageTransparency = 0.6,
		AutomaticCanvasSize = Enum.AutomaticSize.None,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Position = UDim2.fromOffset(10, 34),
		Size = UDim2.fromOffset(306, 72),
	})
	local activityEmpty = label(activityPanel, "ActivityEmpty", "No recent activity yet.", 16, 58, 294, 18, 10, P.Muted, false, CENTER)
	local activityRows = {}

	-- ========================================================================
	-- 6. About XTRAA: full-width brand panel with logo, status and tagline.
	-- ========================================================================
	local ABOUT_H = 72
	local about = frame(page, "AboutXtraa", 0, 464, PAGE_W, ABOUT_H, P.Card, 16)
	about.ClipsDescendants = true
	new("UIGradient", about, {
		Color = colorPair(P.CardTop, P.CardBottom),
		Rotation = 90,
	})
	addStroke(about, P.Border, 0.82, 1.2)
	local aboutWarm = frame(about, "GlowWarm", -100, -130, 280, 280, P.White, 140, 0.93)
	bindAccent(aboutWarm, "BackgroundColor3")
	local aboutCool = frame(about, "GlowCool", 690, -120, 300, 300, P.White, 150, 0.92)
	bindAccent2(aboutCool, "BackgroundColor3")
	makeLogoX(about, 42, 16, 15, "AboutLogo")
	label(about, "AboutTag", "ABOUT XTRAA", 68, 8, 200, 13, 9, P.Muted, true)
	label(about, "AboutBrand", CONFIG.Name .. " " .. CONFIG.Tag .. "  \u{2013}", 68, 21, 100, 22, 15, P.White, true)
	local aboutEdition = label(about, "AboutEdition", CONFIG.Edition, 170, 21, 180, 22, 15, P.White, true)
	bindAccent(aboutEdition, "TextColor3")
	label(about, "AboutDesc", "A powerful and clean Roblox client.", 68, 44, 260, 14, 10, P.Muted, false)

	label(about, "AboutStatusTag", "CLIENT STATUS", 350, 10, 140, 13, 9, P.Muted, true)
	local aboutStatusDot = frame(about, "AboutStatusDot", 350, 35, 7, 7, P.Green, 3.5)
	local aboutStatusValue = label(about, "AboutStatusValue", "Ready", 361, 26, 120, 18, 12, P.Green, true)
	local aboutStatusSub = label(about, "AboutStatusSub", "All systems online", 361, 44, 140, 12, 9, P.Muted, false)
	frame(about, "AboutDiv1", 512, 14, 1, 44, P.Border, 0, 0.86)
	label(about, "AboutTagline1", "Built for better gameplay.", 528, 20, 178, 15, 10, P.Subtext, false, CENTER)
	label(about, "AboutTagline2", "Enjoy the holidays!", 528, 36, 178, 15, 10, P.Subtext, false, CENTER)
	frame(about, "AboutDiv2", 720, 14, 1, 44, P.Border, 0, 0.86)
	local aboutFlakes = {
		{ x = 738, y = 12, size = 20 },
		{ x = 764, y = 40, size = 12 },
		{ x = 792, y = 10, size = 16 },
		{ x = 824, y = 38, size = 10 },
		{ x = 856, y = 12, size = 22 },
		{ x = 884, y = 42, size = 9 },
	}
	for index, spec in ipairs(aboutFlakes) do
		local _, flakeParts = makeIcon(about, "snowflake", spec.x, spec.y, spec.size, Color3.fromRGB(120, 162, 200), "AboutFlake" .. index)
		fadeIcon(flakeParts, 0.42)
	end

	-- ========================================================================
	-- Live data for the dashboard: clock, activity log and status helpers.
	-- ========================================================================
	V2.activity = { entries = {}, max = 30 }
	V2.clockSeconds = V2.clockSeconds or 0
	local lastPingCheck = -1

	local function toneColor(tone)
		if tone == "ok" then
			return P.Green
		elseif tone == "nav" then
			return P.Ice
		end
		return theme.Accent
	end

	local function agoText(at)
		local diff = math.max(0, math.floor((V2.clockSeconds or 0) - (tonumber(at) or 0)))
		if diff < 5 then
			return "Just now"
		elseif diff < 60 then
			return tostring(diff) .. "s ago"
		elseif diff < 3600 then
			return tostring(math.floor(diff / 60)) .. "m ago"
		end
		return tostring(math.floor(diff / 3600)) .. "h ago"
	end

	local function renderActivity()
		for _, row in ipairs(activityRows) do
			row.frame:Destroy()
		end
		table.clear(activityRows)
		local entries = V2.activity.entries
		for index, entry in ipairs(entries) do
			local rowFrame = frame(activityList, "ActivityRow_" .. index, 0, (index - 1) * ACTIVITY_ROW_H, 300, ACTIVITY_ROW_H, P.Card, 0, 1)
			local dot = frame(rowFrame, "Dot", 6, 8, 6, 6, P.White, 3)
			dot.BackgroundColor3 = toneColor(entry.tone)
			truncateLabel(label(rowFrame, "Text", tostring(entry.text), 18, 0, 184, ACTIVITY_ROW_H, 10, P.Subtext, false))
			local timeLabel = label(rowFrame, "Time", agoText(entry.at), 206, 0, 74, ACTIVITY_ROW_H, 9, P.Faint, false, RIGHT)
			table.insert(activityRows, { frame = rowFrame, dot = dot, time = timeLabel, tone = entry.tone })
		end
		activityList.CanvasSize = UDim2.fromOffset(0, #entries * ACTIVITY_ROW_H)
		activityList.CanvasPosition = Vector2.new(0, 0)
		activityEmpty.Visible = #entries == 0
	end

	local function refreshClientStatus()
		local visualsOn = state.highlightsEnabled or state.nameTagsEnabled
		local worldOn = V2.worldActive and V2.worldActive() or false
		local active = state.espEnabled or state.tracersEnabled or visualsOn or worldOn or state.aimbotEnabled or state.triggerEnabled or state.infAmmo
		local tone = active and P.Ice or P.Green
		local valueText = active and "Active" or "Ready"
		local hintText = active and "Features running now" or "All systems online"
		for _, entry in ipairs({
			{ value = statusCards.client.value, hint = statusCards.client.hint, dot = clientDot },
			{ value = aboutStatusValue, hint = aboutStatusSub, dot = aboutStatusDot },
		}) do
			if entry.value then
				entry.value.Text = valueText
				entry.value.TextColor3 = tone
			end
			if entry.hint then
				entry.hint.Text = hintText
			end
			if entry.dot then
				entry.dot.BackgroundColor3 = tone
			end
		end
		for _, row in ipairs(activityRows) do
			row.dot.BackgroundColor3 = toneColor(row.tone)
		end
	end

	-- Network ping from the Roblox client; "--" when the API gives no value.
	local function refreshPing()
		local ok, value = pcall(function()
			return player:GetNetworkPing()
		end)
		local ms = nil
		if ok and type(value) == "number" and value > 0 then
			ms = math.floor(value * 1000 + 0.5)
		end
		local pingValue = statusCards.ping.value
		local pingHint = statusCards.ping.hint
		if ms then
			pingValue.Text = tostring(ms) .. " MS"
			if ms < 100 then
				pingHint.Text = "Stable Connection"
			elseif ms < 250 then
				pingHint.Text = "Fair Connection"
			else
				pingHint.Text = "High Latency"
			end
		else
			pingValue.Text = "--"
			pingHint.Text = "Ping not available"
		end
	end

	V2.logEvent = function(text, tone)
		if destroyed or type(text) ~= "string" or text == "" then
			return
		end
		local entries = V2.activity.entries
		table.insert(entries, 1, { text = text, tone = tone or "info", at = V2.clockSeconds or 0 })
		while #entries > V2.activity.max do
			table.remove(entries)
		end
		renderActivity()
	end

	V2.overview = {
		refreshStatus = refreshClientStatus,
		setFps = function(rounded, raw, seed)
			if seed then
				-- The 60 FPS seed at load is not a measurement: keep "Measuring..." until real frames arrive.
				return
			end
			local value = statusCards.performance.value
			local hint = statusCards.performance.hint
			value.Text = tostring(rounded) .. " FPS"
			local ms
			if type(raw) == "number" and raw > 0 then
				ms = 1000 / raw
			else
				ms = 1000 / math.max(1, rounded)
			end
			hint.Text = string.format("~ %d ms", math.max(1, math.floor(ms + 0.5)))
		end,
		onGame = function(nameText, fetched, hasPlace)
			local value = statusCards.game.value
			local hint = statusCards.game.hint
			if fetched then
				value.Text = tostring(nameText)
				hint.Text = "In Experience"
			elseif hasPlace then
				value.Text = "Loading..."
				hint.Text = "Reading game details..."
			else
				value.Text = tostring(nameText)
				hint.Text = "No game data"
			end
		end,
		tick = function(seconds)
			if destroyed then
				return
			end
			local entries = V2.activity.entries
			for index, row in ipairs(activityRows) do
				local entry = entries[index]
				if entry and row.time then
					row.time.Text = agoText(entry.at)
				end
			end
			if page.Visible and (lastPingCheck < 0 or seconds - lastPingCheck >= 0.99) then
				lastPingCheck = seconds
				refreshPing()
			end
		end,
	}
	clearBtn.Activated:Connect(function()
		if destroyed then
			return
		end
		if V2.sounds then
			V2.sounds.play("click")
		end
		V2.activity.entries = {}
		renderActivity()
	end)
	renderActivity()
	refreshClientStatus()
	refreshPing()
end

V2.build.advance("dashboard")

-- ============================================================================
-- Games page (current game info and saved games)
-- ============================================================================
do
	local _, body = createStandardPage("games", "Games", "Your current game, this server's details and a quick list of games you save.", "gamepad", "MAIN")

	local gameCard = makeCard(body, "Card_CurrentGame", 0, 0, 516, 270, "Current Game", "gamepad")
	local banner = frame(gameCard, "GameBanner", 16, 42, 484, 64, P.Row, 12)
	addStroke(banner, P.Border, 0.92)
	local bannerIcon = frame(banner, "GameIcon", 12, 10, 44, 44, P.White, 11, 0.86)
	bindAccent(bannerIcon, "BackgroundColor3")
	makeIcon(bannerIcon, "gamepad", 10, 10, 24, P.White)
	local livePill = frame(banner, "LivePill", 420, 21, 52, 22, P.Tile, 11, 0.2)
	addStroke(livePill, P.Green, 0.72)
	frame(livePill, "Dot", 9, 8, 6, 6, P.Green, 3)
	label(livePill, "Text", "Live", 18, 0, 32, 22, 9, P.Green, true, CENTER)

	V2.gamesUi = {}
	V2.gamesUi.name = label(banner, "GameName", "Loading game...", 68, 9, 344, 24, 15, P.Text, true)
	V2.gamesUi.name.TextTruncate = Enum.TextTruncate.AtEnd
	V2.gamesUi.creator = label(banner, "Creator", "by Unknown", 68, 34, 344, 16, 10, P.Muted, false)
	V2.gamesUi.creator.TextTruncate = Enum.TextTruncate.AtEnd

	local fieldDefs = {
		{ key = "placeId", titleText = "Place ID", x = 16, y = 116, width = 220 },
		{ key = "players", titleText = "Players in Server", x = 262, y = 116, width = 238 },
	}
	for _, def in ipairs(fieldDefs) do
		label(gameCard, "FieldTitle_" .. def.key, def.titleText, def.x, def.y, def.width, 14, 10, P.Muted, false)
		local valueLabel = label(gameCard, "FieldValue_" .. def.key, "--", def.x, def.y + 15, def.width, 18, 13, P.Text, true)
		valueLabel.TextTruncate = Enum.TextTruncate.AtEnd
		V2.gamesUi[def.key] = valueLabel
	end
	label(gameCard, "FieldTitle_jobId", "Job ID", 16, 160, 220, 14, 10, P.Muted, false)
	V2.gamesUi.jobId = label(gameCard, "FieldValue_jobId", "--", 16, 175, 484, 18, 12, P.Text, true)
	V2.gamesUi.jobId.TextTruncate = Enum.TextTruncate.AtEnd
	divider(gameCard, "Div1", 16, 204, 484, 0.93)
	makeButton(gameCard, 16, 216, 234, 38, "Copy Job ID", "primary", function()
		V2.copyJobId()
	end, "Button_copyJobId")
	makeButton(gameCard, 266, 216, 234, 38, "Copy Place ID", "secondary", function()
		V2.copyPlaceId()
	end, "Button_copyPlaceId")

	local savedCard = makeCard(body, "Card_SavedGames", 0, 280, 516, 206, "Saved Games", "save")
	label(savedCard, "Hint", "Keep the places you play for quick copies", 16, 36, 300, 16, 10, P.Muted, false)
	makeButton(savedCard, 344, 32, 156, 28, "Save Current Game", "secondary", function()
		V2.saveCurrentGame()
	end, "Button_saveCurrentGame")
	V2.gamesUi.rows = {}
	V2.gamesUi.listFrame = new("ScrollingFrame", savedCard, {
		Name = "SavedGameList",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 70),
		Size = UDim2.fromOffset(492, 124),
		CanvasSize = UDim2.fromOffset(0, 0),
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = theme.AccentSoft,
		ScrollBarImageTransparency = 0.35,
		Active = true,
		ClipsDescendants = true,
	})
	V2.gamesUi.empty = label(savedCard, "EmptyTitle", "No saved games yet", 24, 104, 468, 20, 12, P.Subtext, true, CENTER)
	V2.gamesUi.emptyHint = label(savedCard, "EmptyHint", "Press Save Current Game to keep this place here.", 24, 126, 468, 16, 10, P.Muted, false, CENTER)

	local detailsCard = makeCard(body, "Card_ServerDetails", 528, 0, 380, 486, "Server Details", "info")
	label(detailsCard, "Sub", "This server, live on your client", 16, 33, 340, 14, 10, P.Muted, false)
	local rowDefs = {
		{ key = "player", titleText = "Your Player" },
		{ key = "team", titleText = "Your Team" },
		{ key = "uptime", titleText = "Server Uptime" },
		{ key = "maxPlayers", titleText = "Max Players" },
	}
	for index, def in ipairs(rowDefs) do
		local ry = 56 + (index - 1) * 46
		local tile = frame(detailsCard, "GameRow_" .. def.key, 16, ry, 348, 40, P.Row, 9)
		addStroke(tile, P.Border, 0.94)
		label(tile, "Title", def.titleText, 12, 11, 140, 18, 11, P.Subtext, false)
		local valueLabel = label(tile, "Value", "--", 140, 11, 196, 18, 11, P.Text, true, RIGHT)
		valueLabel.TextTruncate = Enum.TextTruncate.AtEnd
		V2.gamesUi[def.key] = valueLabel
	end
	divider(detailsCard, "Div1", 16, 246, 348, 0.93)
	label(detailsCard, "HowTag", "HOW IT WORKS", 16, 258, 200, 14, 9, P.Muted, true)
	local howText = label(detailsCard, "HowText", "This tab shows the game you are in and keeps a short list of places you save. It only reads game details on your client. Game details refresh while XTRAA is open.", 16, 276, 348, 96, 10, P.Muted, false)
	howText.TextWrapped = true
	makeButton(detailsCard, 16, 390, 348, 42, "Copy Server Info", "secondary", function()
		V2.copyServerInfo()
	end, "Button_copyServerInfo")
	label(detailsCard, "FootHint", "Saved games are stored in XTRAA_Games.cfg when file access is on.", 16, 446, 348, 16, 10, P.Faint, false, CENTER)
end

-- ============================================================================
-- Aimbot & ESP page: keyed on "aimbotesp", two equal panels side by side.
-- Left panel: Aimbot controls. Right panel: ESP controls.
-- ============================================================================
do
	local page = createPage("aimbotesp")
	local menuOwners = {}
	local activeSlider = nil
	local dragInput = nil
	local ROW_X, ROW_Y0, ROW_W, ROW_H, ROW_PITCH = 12, 50, 424, 33, 35
	local SLIDER_W, SLIDER_PAD, SLIDER_TRAVEL = 134, 7, 120

	local function closeOtherMenus(current)
		for _, owner in ipairs(menuOwners) do
			if owner ~= current and owner.IsOpen then
				owner:CloseMenu()
			end
		end
	end

	local function rowY(index)
		return ROW_Y0 + (index - 1) * ROW_PITCH
	end

	-- Transparent click catcher behind the open menus: a click anywhere on the page closes them.
	local backdrop = new("TextButton", page, {
		Name = "MenuBackdrop",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Active = true,
		BorderSizePixel = 0,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(PAGE_W, PAGE_H),
		Visible = false,
		ZIndex = 39,
	})
	local function refreshBackdrop()
		local anyOpen = false
		for _, owner in ipairs(menuOwners) do
			if owner.IsOpen then
				anyOpen = true
				break
			end
		end
		if backdrop.Visible ~= anyOpen then
			backdrop.Visible = anyOpen
		end
	end
	local function closeAllMenus()
		for _, owner in ipairs(menuOwners) do
			owner:CloseMenu()
		end
		refreshBackdrop()
	end
	backdrop.Activated:Connect(function()
		if not destroyed then
			closeAllMenus()
		end
	end)
	-- selectTab closes open menus through this hook when another tab opens.
	V2.closeMenus = closeAllMenus

	-- Pointer X on a slider holder -> value. The 7 px end caps hold the knob.
	local function sliderFromPointer(slider, pointerX)
		local absX = slider.Holder.AbsolutePosition.X
		local sizeX = slider.Holder.AbsoluteSize.X
		if sizeX <= 0 then
			return
		end
		local designX = ((pointerX - absX) / sizeX) * SLIDER_W
		local fraction = math.clamp((designX - SLIDER_PAD) / SLIDER_TRAVEL, 0, 1)
		slider:Set(slider.Min + fraction * (slider.Max - slider.Min))
	end

	-- ========================================================================
	-- Hero banner: emblem, title, subtitle and Christmas artwork
	-- ========================================================================
	local hero = frame(page, "Hero", 0, 0, PAGE_W, 92, Color3.fromRGB(22, 15, 24), 18)
	hero.ClipsDescendants = true
	local heroGradient = new("UIGradient", hero, {
		Color = colorPair(theme.Accent, theme.Accent2),
		Rotation = 20,
	})
	table.insert(accentGradients, { gradient = heroGradient, kind = "hero" })
	local heroStroke = new("UIStroke", hero, { Thickness = 1.5, Transparency = 0.5, Color = P.Ice })
	bindAccent2(heroStroke, "Color")
	local heroGlow1 = frame(hero, "Glow1", -70, -110, 250, 250, P.White, 125, 0.86)
	bindAccent(heroGlow1, "BackgroundColor3")
	local heroGlow2 = frame(hero, "Glow2", 660, -90, 240, 240, P.White, 120, 0.88)
	bindAccent2(heroGlow2, "BackgroundColor3")

	local emblem = frame(hero, "Emblem", 22, 18, 56, 56, P.Tile, 28, 0.25)
	local emblemStroke = addStroke(emblem, P.Ice, 0.35, 1.6)
	bindAccent(emblemStroke, "Color")
	local _, emblemParts = makeIcon(emblem, "crosshair", 12, 12, 32, P.Icon, "EmblemIcon")
	bindIcon(emblemParts, false)
	label(hero, "Title", "Aimbot & ESP", 92, 14, 380, 38, 27, P.Text, true)
	label(hero, "Subtitle", "Enhance your aim and visibility with powerful features.", 93, 53, 430, 18, 12, P.Subtext, false)

	-- Christmas artwork on the right of the banner: snowflakes, gifts and trees.
	makeIcon(hero, "snowflake", 604, 14, 26, Color3.fromRGB(120, 162, 200), "HeroFlakeA")
	makeIcon(hero, "snowflake", 748, 58, 15, Color3.fromRGB(150, 170, 200), "HeroFlakeB")
	makeIcon(hero, "snowflake", 526, 56, 12, Color3.fromRGB(96, 128, 160), "HeroFlakeC")
	makeIcon(hero, "tree", 846, 22, 46, Color3.fromRGB(46, 122, 96), "HeroTreeA")
	makeIcon(hero, "tree", 824, 44, 34, Color3.fromRGB(64, 148, 118), "HeroTreeB")
	makeIcon(hero, "gift", 742, 46, 36, Color3.fromRGB(190, 40, 58), "HeroGiftA")
	makeIcon(hero, "gift", 786, 58, 26, Color3.fromRGB(228, 72, 90), "HeroGiftB")
	local spark1 = frame(hero, "Spark1", 590, 70, 6, 6, P.Snow, 2, 0.2)
	spark1.Rotation = 45
	local spark2 = frame(hero, "Spark2", 800, 22, 5, 5, P.Gold, 2, 0.25)
	spark2.Rotation = 45
	local spark3 = frame(hero, "Spark3", 566, 30, 4, 4, P.Snow, 2, 0.25)
	spark3.Rotation = 45

	-- ========================================================================
	-- Controls: neon enable pill, dropdown, color picker and slider
	-- ========================================================================
	local function makeEnablePill(panel, x, y, value, onChange, name)
		local button = new("TextButton", panel, {
			Name = name,
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			Active = true,
			BorderSizePixel = 0,
			BackgroundColor3 = P.Tile,
			BackgroundTransparency = 0.15,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(88, 26),
		})
		addCorner(button, 13)
		local stroke = addStroke(button, P.Border, 0.9)
		local dot = frame(button, "Dot", 12, 9, 8, 8, P.Muted, 4)
		local text = label(button, "Text", "Disabled", 26, 0, 58, 26, 10, P.Subtext, true)

		local pill = {
			Value = value == true,
			OnChanged = onChange,
			Button = button,
			Stroke = stroke,
			Dot = dot,
			Text = text,
			Hovered = false,
		}

		function pill:Refresh()
			local on = self.Value
			local hovered = self.Hovered
			self.Button.BackgroundColor3 = on and P.Green or P.Tile
			self.Button.BackgroundTransparency = on and (hovered and 0.68 or 0.8) or (hovered and 0.02 or 0.15)
			self.Stroke.Color = on and P.Green or P.Border
			self.Stroke.Transparency = on and (hovered and 0.15 or 0.4) or (hovered and 0.5 or 0.9)
			self.Dot.BackgroundColor3 = on and P.Green or P.Muted
			self.Text.Text = on and "Enabled" or "Disabled"
			self.Text.TextColor3 = on and P.Green or (hovered and P.Text or P.Subtext)
		end

		function pill:Set(newValue, silent)
			newValue = newValue == true
			if self.Value == newValue then
				return
			end
			self.Value = newValue
			self:Refresh()
			if not silent and self.OnChanged then
				self.OnChanged(newValue)
			end
			if not silent and V2.sounds then
				V2.sounds.play(newValue and "toggleOn" or "toggleOff")
			end
		end

		button.Activated:Connect(function()
			if destroyed then
				return
			end
			pill:Set(not pill.Value)
		end)
		button.MouseEnter:Connect(function()
			if destroyed then
				return
			end
			pill.Hovered = true
			pill:Refresh()
		end)
		button.MouseLeave:Connect(function()
			if destroyed then
				return
			end
			pill.Hovered = false
			pill:Refresh()
		end)
		pill:Refresh()
		return pill
	end

	local function makeDropdown(parent, x, y, width, height, options, value, onChange, name, menuX, menuY, menuWidth)
		local button = new("TextButton", parent, {
			Name = name,
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			Active = true,
			BorderSizePixel = 0,
			BackgroundColor3 = P.Field,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(width, height),
		})
		addCorner(button, 8)
		local stroke = addStroke(button, P.Border, 0.86)
		local valueLabel = label(button, "Value", "", 10, 0, width - 26, height, 11, P.Text, true)
		label(button, "Chevron", "\u{25BE}", width - 22, 0, 16, height, 10, P.Subtext, true, CENTER)

		local itemHeight = 26
		local menu = frame(page, name .. "_Menu", menuX, menuY, menuWidth, #options * itemHeight + 8, P.Field, 10, 0, 40)
		local menuStroke = addStroke(menu, P.Ice, 0.5, 1.1)
		bindAccent2(menuStroke, "Color")
		menu.Visible = false

		local dropdown = {
			Value = value,
			OnChanged = onChange,
			Menu = menu,
			Button = button,
			Stroke = stroke,
			Label = valueLabel,
			IsOpen = false,
			Entries = {},
		}
		for index, option in ipairs(options) do
			local optionButton = new("TextButton", menu, {
				Name = "Choice_" .. tostring(option.value),
				Text = "",
				AutoButtonColor = false,
				Selectable = false,
				Active = true,
				BorderSizePixel = 0,
				BackgroundColor3 = P.TileHover,
				BackgroundTransparency = 1,
				Position = UDim2.fromOffset(4, 4 + (index - 1) * itemHeight),
				Size = UDim2.fromOffset(menuWidth - 8, itemHeight - 2),
			})
			addCorner(optionButton, 7)
			local optionLabel = label(optionButton, "Text", option.label, 8, 0, menuWidth - 24, itemHeight - 2, 11, P.Subtext, true)
			table.insert(dropdown.Entries, { value = option.value, button = optionButton, label = optionLabel })
			optionButton.Activated:Connect(function()
				if destroyed then
					return
				end
				local changed = dropdown.Value ~= option.value
				dropdown:CloseMenu(true)
				dropdown:Set(option.value)
				if V2.sounds then
					V2.sounds.play(changed and "dropdown" or "menuClose")
				end
			end)
			optionButton.MouseEnter:Connect(function()
				if destroyed or dropdown.Value == option.value then
					return
				end
				optionButton.BackgroundTransparency = 0
				optionLabel.TextColor3 = P.Text
			end)
			optionButton.MouseLeave:Connect(function()
				if destroyed then
					return
				end
				dropdown:Refresh()
			end)
		end

		function dropdown:Refresh()
			local currentText = tostring(self.Value)
			for _, entry in ipairs(self.Entries) do
				local active = entry.value == self.Value
				entry.button.BackgroundTransparency = active and 0.15 or 1
				entry.label.TextColor3 = active and P.White or P.Subtext
				if active then
					currentText = entry.label.Text
				end
			end
			self.Label.Text = currentText
		end

		function dropdown:CloseMenu(silent)
			if self.IsOpen then
				self.IsOpen = false
				self.Menu.Visible = false
				self.Stroke.Transparency = 0.86
				if not silent and V2.sounds then
					V2.sounds.play("menuClose")
				end
			end
			refreshBackdrop()
		end

		function dropdown:OpenMenu()
			closeOtherMenus(self)
			self.IsOpen = true
			self.Menu.Visible = true
			self.Stroke.Transparency = 0.25
			refreshBackdrop()
			if V2.sounds then
				V2.sounds.play("menuOpen")
			end
		end

		function dropdown:Set(newValue, silent)
			if self.Value == newValue then
				return
			end
			self.Value = newValue
			self:Refresh()
			if not silent and self.OnChanged then
				self.OnChanged(newValue)
			end
		end

		button.Activated:Connect(function()
			if destroyed then
				return
			end
			if dropdown.IsOpen then
				dropdown:CloseMenu()
			else
				dropdown:OpenMenu()
			end
		end)
		button.MouseEnter:Connect(function()
			if destroyed or dropdown.IsOpen then
				return
			end
			stroke.Transparency = 0.5
		end)
		button.MouseLeave:Connect(function()
			if destroyed or dropdown.IsOpen then
				return
			end
			stroke.Transparency = 0.86
		end)

		dropdown:Refresh()
		table.insert(menuOwners, dropdown)
		return dropdown
	end

	local function makeColorPicker(parent, x, y, value, onChange, name, menuX, menuY, menuWidth)
		local button = new("TextButton", parent, {
			Name = name,
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			Active = true,
			BorderSizePixel = 0,
			BackgroundColor3 = P.Field,
			Position = UDim2.fromOffset(x, y),
			Size = UDim2.fromOffset(46, 28),
		})
		addCorner(button, 8)
		local stroke = addStroke(button, P.Border, 0.86)
		local chip = frame(button, "Chip", 8, 4, 30, 20, hexColor(value), 6)
		addStroke(chip, P.White, 0.45, 1)

		local swatchSize = 24
		local menu = frame(page, name .. "_Menu", menuX, menuY, menuWidth, swatchSize + 16, P.Field, 10, 0, 40)
		local menuStroke = addStroke(menu, P.Ice, 0.5, 1.1)
		bindAccent2(menuStroke, "Color")
		menu.Visible = false

		local picker = {
			Value = value,
			OnChanged = onChange,
			Menu = menu,
			Button = button,
			Stroke = stroke,
			Chip = chip,
			IsOpen = false,
			Entries = {},
		}
		for index, swatch in ipairs(SWATCHES) do
			local swatchButton = new("TextButton", menu, {
				Name = "Choice_" .. swatch.Hex,
				Text = "",
				AutoButtonColor = false,
				Selectable = false,
				Active = true,
				BorderSizePixel = 0,
				BackgroundColor3 = hexColor(swatch.Hex),
				Position = UDim2.fromOffset(8 + (index - 1) * (swatchSize + 6), 8),
				Size = UDim2.fromOffset(swatchSize, swatchSize),
			})
			addCorner(swatchButton, 7)
			local swatchStroke = addStroke(swatchButton, P.Border, 0.75, 1)
			table.insert(picker.Entries, { hex = swatch.Hex, button = swatchButton, stroke = swatchStroke })
			swatchButton.Activated:Connect(function()
				if destroyed then
					return
				end
				local changed = picker.Value ~= swatch.Hex
				picker:CloseMenu(true)
				picker:Set(swatch.Hex)
				if V2.sounds then
					V2.sounds.play(changed and "dropdown" or "menuClose")
				end
			end)
			swatchButton.MouseEnter:Connect(function()
				if destroyed or picker.Value == swatch.Hex then
					return
				end
				swatchStroke.Color = P.White
				swatchStroke.Transparency = 0.15
			end)
			swatchButton.MouseLeave:Connect(function()
				if destroyed then
					return
				end
				picker:Refresh()
			end)
			V2.attachTooltip(swatchButton, swatch.Name, true)
		end

		function picker:Refresh()
			self.Chip.BackgroundColor3 = hexColor(self.Value)
			for _, entry in ipairs(self.Entries) do
				local active = entry.hex == self.Value
				entry.stroke.Color = active and P.White or P.Border
				entry.stroke.Transparency = active and 0 or 0.75
				entry.stroke.Thickness = active and 2 or 1
			end
		end

		function picker:CloseMenu(silent)
			if self.IsOpen then
				self.IsOpen = false
				self.Menu.Visible = false
				self.Stroke.Transparency = 0.86
				if not silent and V2.sounds then
					V2.sounds.play("menuClose")
				end
			end
			refreshBackdrop()
		end

		function picker:OpenMenu()
			closeOtherMenus(self)
			self.IsOpen = true
			self.Menu.Visible = true
			self.Stroke.Transparency = 0.25
			refreshBackdrop()
			if V2.sounds then
				V2.sounds.play("menuOpen")
			end
		end

		function picker:Set(newValue, silent)
			if self.Value == newValue then
				return
			end
			self.Value = newValue
			self:Refresh()
			if not silent and self.OnChanged then
				self.OnChanged(newValue)
			end
		end

		button.Activated:Connect(function()
			if destroyed then
				return
			end
			if picker.IsOpen then
				picker:CloseMenu()
			else
				picker:OpenMenu()
			end
		end)
		button.MouseEnter:Connect(function()
			if destroyed or picker.IsOpen then
				return
			end
			stroke.Transparency = 0.5
		end)
		button.MouseLeave:Connect(function()
			if destroyed or picker.IsOpen then
				return
			end
			stroke.Transparency = 0.86
		end)

		V2.attachTooltip(button, "Pick a color", false)
		picker:Refresh()
		table.insert(menuOwners, picker)
		return picker
	end

	local function makeSlider(parent, x, y, valueLabel, opts, value, onChange, name)
		local holder = frame(parent, name, x, y, SLIDER_W, 30, P.Field, 0, 1)
		holder.Active = true
		local track = frame(holder, "Track", SLIDER_PAD, 13, SLIDER_TRAVEL, 4, P.TrackOff, 2)
		local trackStroke = addStroke(track, P.Border, 0.94)
		local fill = frame(holder, "Fill", SLIDER_PAD, 13, 0, 4, P.White, 2)
		bindAccent(fill, "BackgroundColor3")
		local knob = frame(holder, "Knob", SLIDER_PAD, 8, 14, 14, P.Knob, 7)
		local knobStroke = addStroke(knob, P.Silver, 0.3, 1)

		local slider = {
			Value = value,
			Min = opts.min,
			Max = opts.max,
			Step = opts.step,
			Format = opts.format or tostring,
			OnChanged = onChange,
			Holder = holder,
			Fill = fill,
			Knob = knob,
			Label = valueLabel,
		}

		function slider:Refresh()
			local fraction = (self.Value - self.Min) / (self.Max - self.Min)
			fraction = math.clamp(fraction, 0, 1)
			self.Fill.Size = UDim2.fromOffset(fraction * SLIDER_TRAVEL, 4)
			self.Knob.Position = UDim2.fromOffset(SLIDER_PAD + fraction * SLIDER_TRAVEL - 7, 8)
			if self.Label then
				self.Label.Text = self.Format(self.Value)
			end
		end

		function slider:Set(newValue, silent)
			local steps = math.floor((newValue - self.Min) / self.Step + 0.5)
			local snapped = math.clamp(self.Min + steps * self.Step, self.Min, self.Max)
			if self.Value == snapped then
				return
			end
			self.Value = snapped
			self:Refresh()
			if not silent and self.OnChanged then
				self.OnChanged(snapped)
			end
		end

		holder.MouseEnter:Connect(function()
			if destroyed then
				return
			end
			trackStroke.Transparency = 0.7
			knobStroke.Color = P.White
			knobStroke.Transparency = 0.15
		end)
		holder.MouseLeave:Connect(function()
			if destroyed then
				return
			end
			trackStroke.Transparency = 0.94
			knobStroke.Color = P.Silver
			knobStroke.Transparency = 0.3
		end)
		holder.InputBegan:Connect(function(input)
			if destroyed then
				return
			end
			local inputType = input.UserInputType
			if inputType ~= Enum.UserInputType.MouseButton1 and inputType ~= Enum.UserInputType.Touch then
				return
			end
			activeSlider = slider
			dragInput = input
			sliderFromPointer(slider, input.Position.X)
		end)

		slider:Refresh()
		return slider
	end

	-- ========================================================================
	-- Panel header: icon tile, title, snowflake, subtitle and Enabled pill
	-- ========================================================================
	local function makePanel(name, x, iconKind, titleText, subText, toggleKey, flakeX)
		local panel = frame(page, name, x, 100, 448, 440, P.Card, 18)
		new("UIGradient", panel, {
			Color = colorPair(Color3.fromRGB(19, 23, 34), Color3.fromRGB(9, 12, 18)),
			Rotation = 90,
		})
		local stroke = addStroke(panel, P.Ice, 0.55, 1.3)
		bindAccent2(stroke, "Color")

		local tile = frame(panel, "IconTile", 14, 11, 36, 36, P.Tile, 12, 0.1)
		local tileStroke = addStroke(tile, P.Ice, 0.55, 1)
		bindAccent(tileStroke, "Color")
		local _, iconParts = makeIcon(tile, iconKind, 8, 8, 20, P.Icon, "PanelIcon")
		bindIcon(iconParts, false)

		label(panel, "Title", titleText, 60, 10, 170, 22, 16, P.Text, true)
		makeIcon(panel, "snowflake", flakeX, 15, 14, Color3.fromRGB(140, 190, 235), "TitleFlake")
		label(panel, "Sub", subText, 60, 32, 260, 14, 10, P.Muted, false)

		local pill = makeEnablePill(panel, 448 - 30 - 88, 15, state[toggleKey], function(value)
			setState(toggleKey, value)
		end, "Toggle_" .. toggleKey)
		V2.reg.togglesByKey[toggleKey] = pill

		local chevronLeft = frame(panel, "ChevronL", 423, 22, 8, 2, P.Subtext, 1, 0.2)
		chevronLeft.Rotation = -45
		local chevronRight = frame(panel, "ChevronR", 427, 22, 8, 2, P.Subtext, 1, 0.2)
		chevronRight.Rotation = 45
		return panel
	end

	-- ========================================================================
	-- Settings row: icon badge, title, short description and the control
	-- ========================================================================
	local function makeRow(panel, index, key, titleText, descText, iconKind)
		local row = frame(panel, "Row_" .. key, ROW_X, rowY(index), ROW_W, ROW_H, P.Row, 10)
		addStroke(row, P.Border, 0.95)
		local badge = frame(row, "IconBadge", 8, 5, 24, 24, P.Tile, 12, 0.1)
		addStroke(badge, P.Border, 0.9)
		local _, iconParts = makeIcon(badge, iconKind, 6, 6, 12, P.Icon)
		bindIcon(iconParts, false)
		label(row, "Label_" .. key, titleText, 40, 2, 158, 16, 12, P.Text, true)
		label(row, "Desc_" .. key, descText, 40, 16, 158, 14, 10, P.Muted, false)
		return row
	end

	local function addRowToggle(panel, index, key, titleText, descText, iconKind)
		local row = makeRow(panel, index, key, titleText, descText, iconKind)
		V2.reg.togglesByKey[key] = makeToggle(row, ROW_W - 56, 4, state[key], function(value)
			setState(key, value)
		end, "Toggle_" .. key)
	end

	local function addRowDropdown(panel, panelX, index, key, titleText, descText, iconKind, options)
		local row = makeRow(panel, index, key, titleText, descText, iconKind)
		local buttonX, buttonY, buttonW, buttonH = ROW_W - 110, 2, 100, 28
		local menuWidth = 112
		local menuX = panelX + ROW_X + buttonX + buttonW - menuWidth
		local menuY = 100 + rowY(index) + buttonY + buttonH + 3
		V2.reg.segmentsByKey[key] = makeDropdown(row, buttonX, buttonY, buttonW, buttonH, options, state[key], function(value)
			setState(key, value)
		end, "Dropdown_" .. key, menuX, menuY, menuWidth)
	end

	local function addRowColor(panel, panelX, index, key, titleText, descText, iconKind, secondary)
		local row = makeRow(panel, index, key, titleText, descText, iconKind)
		local buttonX, buttonY = ROW_W - 56, 2
		local menuWidth = 16 + #SWATCHES * 24 + (#SWATCHES - 1) * 6
		local menuX = panelX + ROW_X + buttonX + 46 - menuWidth
		local menuY = 100 + rowY(index) + buttonY + 28 + 3
		local picker = makeColorPicker(row, buttonX, buttonY, state[key], function(value)
			setState(key, value)
		end, "Color_" .. key, menuX, menuY, menuWidth)
		if secondary then
			-- The Visuals page keeps the main swatch row for this key; this picker follows it.
			table.insert(V2.reg.extraControls, { key = key, control = picker })
		else
			V2.reg.swatchesByKey[key] = picker
		end
	end

	local function addRowSlider(panel, index, key, titleText, descText, iconKind, options, secondary)
		local row = makeRow(panel, index, key, titleText, descText, iconKind)
		local boxW, boxH = 68, 24
		local boxX = ROW_W - boxW - 10
		local box = frame(row, "SliderBox_" .. key, boxX, 4, boxW, boxH, P.Field, 8)
		addStroke(box, P.Border, 0.88)
		local valueLabel = label(box, "Value_" .. key, options.format(state[key]), 0, 0, boxW, boxH, 10, P.Text, true, CENTER)
		local slider = makeSlider(row, 200, 1, valueLabel, options, state[key], function(value)
			setState(key, value)
		end, "Slider_" .. key)
		if secondary then
			table.insert(V2.reg.extraControls, { key = key, control = slider })
		else
			V2.reg.steppersByKey[key] = slider
		end
		return slider
	end

	-- ========================================================================
	-- Left panel: Aimbot
	-- ========================================================================
	local aimPanel = makePanel("Panel_Aimbot", 0, "crosshair", "Aimbot", "Aim assist with smooth targeting.", "aimbotEnabled", 124)
	addRowDropdown(aimPanel, 0, 1, "aimKey", "Aim Key", "Hold this key to aim", "target", {
		{ value = "Mouse2", label = "RMB" },
		{ value = "E", label = "E" },
		{ value = "Q", label = "Q" },
		{ value = "LeftAlt", label = "L Alt" },
	})
	addRowDropdown(aimPanel, 0, 2, "aimPart", "Target Part", "Body part to aim at", "person", {
		{ value = "Head", label = "Head" },
		{ value = "Torso", label = "Torso" },
	})
	addRowDropdown(aimPanel, 0, 3, "aimToggle", "Toggle Mode", "Choose how to toggle", "sliders", {
		{ value = false, label = "Hold" },
		{ value = true, label = "Toggle" },
	})
	addRowToggle(aimPanel, 4, "aimPlayers", "Target Players", "Aim at other players", "users")
	addRowToggle(aimPanel, 5, "aimBots", "Target Bots", "Aim at NPCs and bots", "gamepad")
	addRowToggle(aimPanel, 6, "aimTeamCheck", "Team Check", "Don't aim at teammates", "users")
	addRowToggle(aimPanel, 7, "aimWallCheck", "Wall Check", "Only aim if visible", "eye")
	addRowSlider(aimPanel, 8, "aimFov", "Field of View", "Adjust aim range", "crosshair", {
		min = 40,
		max = 600,
		step = 10,
		format = function(v)
			return tostring(v) .. "\u{00B0}"
		end,
	})
	addRowSlider(aimPanel, 9, "aimSmoothness", "Smoothness", "Smooth aim movement", "stats", {
		min = 0,
		max = 95,
		step = 5,
		format = function(v)
			return tostring(v) .. "%"
		end,
	})
	addRowSlider(aimPanel, 10, "aimMaxDistance", "Max Distance", "Maximum aim distance", "globe", {
		min = 50,
		max = MAX_DISTANCE_LIMIT,
		step = 50,
		format = function(v)
			return tostring(v) .. " studs"
		end,
	})
	addRowToggle(aimPanel, 11, "aimShowFov", "Draw FOV Circle", "Show aim range circle", "target")

	-- ========================================================================
	-- Right panel: ESP
	-- ========================================================================
	local espPanel = makePanel("Panel_ESP", 460, "eye", "ESP", "See players, bots and important info.", "espEnabled", 100)
	addRowDropdown(espPanel, 460, 1, "boxStyle", "Box Style", "Choose box style", "grid", {
		{ value = "Full", label = "2D Box" },
		{ value = "Corners", label = "Corners" },
		{ value = "None", label = "None" },
	})
	addRowColor(espPanel, 460, 2, "espColor", "Box Color", "Select the look", "palette", false)
	addRowToggle(espPanel, 3, "espPlayers", "Show Players", "ESP boxes and labels for players", "users")
	addRowToggle(espPanel, 4, "espBots", "Show Bots", "ESP boxes and labels for bots", "gamepad")
	addRowToggle(espPanel, 5, "showName", "Show Names", "Display player names", "tag")
	addRowToggle(espPanel, 6, "showDistance", "Show Distance", "Show distance to players", "target")
	addRowToggle(espPanel, 7, "showHealthBar", "Show Health", "Display player health", "stats")
	addRowToggle(espPanel, 8, "teamColors", "Show Team", "Color by team", "users")
	addRowColor(espPanel, 460, 9, "highlightColor", "Highlight Color", "Player highlight color", "palette", true)
	addRowSlider(espPanel, 10, "highlightTransparency", "Transparency", "Adjust visibility", "eye", {
		min = 0,
		max = 90,
		step = 10,
		format = function(v)
			return tostring(v) .. "%"
		end,
	}, true)
	addRowSlider(espPanel, 11, "maxDistance", "Max Display Distance", "Maximum distance to show ESP", "globe", {
		min = 100,
		max = MAX_DISTANCE_LIMIT,
		step = 100,
		format = function(v)
			return tostring(v) .. " studs"
		end,
	}, false)

	-- Slider dragging: a press jumps to that value, then the knob follows the pointer.
	track(UserInputService.InputChanged:Connect(function(input)
		if destroyed or not activeSlider or not dragInput then
			return
		end
		local sameInput = input == dragInput
		local mouseDrag = dragInput.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement
		if sameInput or mouseDrag then
			sliderFromPointer(activeSlider, input.Position.X)
		end
	end))
	track(UserInputService.InputEnded:Connect(function(input)
		if not activeSlider or not dragInput then
			return
		end
		local endsDrag = input == dragInput
		if not endsDrag and dragInput.UserInputType == Enum.UserInputType.MouseButton1 then
			endsDrag = input.UserInputType == Enum.UserInputType.MouseButton1
		end
		if endsDrag then
			activeSlider = nil
			dragInput = nil
		end
	end))
end

-- ============================================================================
-- Trigger Bot page: automatic fire at eligible targets (NPC bots and, when allowed,
-- other players)
-- ============================================================================
do
	local _, body = createStandardPage("triggerbot", "Trigger Bot", "Automatic fire at targets in your target area: NPC bots, and other players when allowed.", "target", "COMBAT")

	-- Left card: Trigger Bot controls.
	local triggerCard = makeCard(body, "Card_Trigger", 0, 0, 516, 486, "Trigger Bot", "target")
	addToggleRow(triggerCard, "triggerEnabled", 42, "Enable Trigger Bot", "Fire when a target enters the target area", 516)
	divider(triggerCard, "Div1", 16, 80, 484, 0.93)
	label(triggerCard, "KeyLabel", "Activation Key", 16, 88, 180, 17, 12, P.Text, true)
	label(triggerCard, "KeyDesc", "Hold this key to arm Trigger Bot", 16, 105, 250, 14, 10, P.Muted, false)
	V2.reg.segmentsByKey.triggerKey = makeSegmented(triggerCard, 266, 90, 234, 30, {
		{ value = "None", label = "Always" },
		{ value = "F", label = "F" },
		{ value = "G", label = "G" },
		{ value = "T", label = "T" },
		{ value = "LeftAlt", label = "L Alt" },
	}, state.triggerKey, function(value)
		setState("triggerKey", value)
	end, 10, "Segmented_triggerKey")
	divider(triggerCard, "Div2", 16, 132, 484, 0.93)
	label(triggerCard, "AreaLabel", "Target Area", 16, 140, 180, 17, 12, P.Text, true)
	label(triggerCard, "AreaDesc", "Radius around the crosshair in pixels", 16, 157, 250, 14, 10, P.Muted, false)
	V2.reg.steppersByKey.triggerFov = makeStepper(triggerCard, 324, 142, 176, 30, {
		min = 20,
		max = 400,
		step = 10,
		value = state.triggerFov,
		format = function(v)
			return tostring(v) .. " px"
		end,
		onChange = function(value)
			setState("triggerFov", value)
		end,
		name = "Stepper_triggerFov",
	})
	label(triggerCard, "DelayLabel", "Activation Delay", 16, 180, 180, 17, 12, P.Text, true)
	label(triggerCard, "DelayDesc", "Time on a target before the first shot", 16, 197, 250, 14, 10, P.Muted, false)
	V2.reg.steppersByKey.triggerDelay = makeStepper(triggerCard, 324, 182, 176, 30, {
		min = 0,
		max = 1000,
		step = 50,
		value = state.triggerDelay,
		format = function(v)
			return string.format("%.2f s", v / 1000)
		end,
		onChange = function(value)
			setState("triggerDelay", value)
		end,
		name = "Stepper_triggerDelay",
	})
	label(triggerCard, "CoolLabel", "Cooldown", 16, 220, 180, 17, 12, P.Text, true)
	label(triggerCard, "CoolDesc", "Time between trigger shots", 16, 237, 250, 14, 10, P.Muted, false)
	V2.reg.steppersByKey.triggerCooldown = makeStepper(triggerCard, 324, 222, 176, 30, {
		min = 50,
		max = 1000,
		step = 50,
		value = state.triggerCooldown,
		format = function(v)
			return string.format("%.2f s", v / 1000)
		end,
		onChange = function(value)
			setState("triggerCooldown", value)
		end,
		name = "Stepper_triggerCooldown",
	})
	label(triggerCard, "RangeLabel", "Max Range", 16, 260, 180, 17, 12, P.Text, true)
	label(triggerCard, "RangeDesc", "Farthest target the trigger can pick", 16, 277, 250, 14, 10, P.Muted, false)
	V2.reg.steppersByKey.triggerRange = makeStepper(triggerCard, 324, 262, 176, 30, {
		min = 50,
		max = 1000,
		step = 50,
		value = state.triggerRange,
		format = function(v)
			return tostring(v) .. " studs"
		end,
		onChange = function(value)
			setState("triggerRange", value)
		end,
		name = "Stepper_triggerRange",
	})
	divider(triggerCard, "Div3", 16, 302, 484, 0.93)
	addToggleRow(triggerCard, "triggerLos", 310, "Line of Sight", "Only fire when the target is visible (no wall in the way)", 516)
	addToggleRow(triggerCard, "triggerPlayers", 348, "Players Allowed", "Also fire at other players (team check applies)", 516)
	divider(triggerCard, "Div4", 16, 386, 484, 0.93)
	local howText = label(triggerCard, "HowText", "Trigger Bot calls Tool:Activate() on your equipped tool when an eligible target stays in the target area for the activation delay. Bots are always allowed; other players only with Players Allowed, and teammates are skipped while the Aimbot team check is on. A target behind a wall is skipped when Line of Sight is on.", 16, 394, 484, 44, 10, P.Muted, false)
	howText.TextWrapped = true
	label(triggerCard, "Hint", "The pill at the top of your screen shows when Trigger Bot is active.", 16, 444, 484, 16, 10, P.Faint, false, CENTER)

	-- Right card: live state for the Trigger Bot.
	local statusCard = makeCard(body, "Card_TriggerStatus", 528, 0, 380, 486, "Trigger Status", "stats")
	label(statusCard, "Sub", "Live state on your client", 16, 33, 340, 14, 10, P.Muted, false)
	local rowDefs = {
		{ key = "state", titleText = "State" },
		{ key = "target", titleText = "Target" },
		{ key = "distance", titleText = "Distance" },
		{ key = "shots", titleText = "Shots Fired" },
	}
	for index, def in ipairs(rowDefs) do
		local ry = 56 + (index - 1) * 46
		local tile = frame(statusCard, "TriggerRow_" .. def.key, 16, ry, 348, 40, P.Row, 9)
		addStroke(tile, P.Border, 0.94)
		label(tile, "Title", def.titleText, 12, 11, 140, 18, 11, P.Subtext, false)
		local value = label(tile, "Value", def.key == "state" and "Off" or "--", 146, 11, 190, 18, 11, P.Text, true, RIGHT)
		value.TextTruncate = Enum.TextTruncate.AtEnd
		V2.triggerUi[def.key] = { value = value }
	end
	divider(statusCard, "Div1", 16, 248, 348, 0.93)
	label(statusCard, "BurstTag", "BURST FIRE", 16, 258, 200, 14, 9, P.Muted, true)
	label(statusCard, "BurstLabel", "Burst Shots", 16, 280, 164, 17, 12, P.Text, true)
	label(statusCard, "BurstDesc", "Shots in one burst, 1 to 5", 16, 297, 164, 14, 10, P.Muted, false)
	V2.reg.steppersByKey.triggerBurst = makeStepper(statusCard, 188, 282, 176, 30, {
		min = 1,
		max = 5,
		step = 1,
		value = state.triggerBurst,
		format = function(v)
			return v == 1 and "1 shot" or (tostring(v) .. " shots")
		end,
		onChange = function(value)
			setState("triggerBurst", value)
		end,
		name = "Stepper_triggerBurst",
	})
	label(statusCard, "PauseLabel", "Burst Pause", 16, 322, 164, 17, 12, P.Text, true)
	label(statusCard, "PauseDesc", "Extra wait after a burst", 16, 339, 164, 14, 10, P.Muted, false)
	V2.reg.steppersByKey.triggerBurstPause = makeStepper(statusCard, 188, 324, 176, 30, {
		min = 0,
		max = 1000,
		step = 50,
		value = state.triggerBurstPause,
		format = function(v)
			return string.format("%.2f s", v / 1000)
		end,
		onChange = function(value)
			setState("triggerBurstPause", value)
		end,
		name = "Stepper_triggerBurstPause",
	})
	divider(statusCard, "Div2", 16, 368, 348, 0.93)
	local noteText = label(statusCard, "NoteText", "While Trigger Bot is on and its key is held, it fires your equipped tool at the closest eligible target inside the target area: every cooldown between shots, then the burst pause. Players follow the Aimbot team check. Shots Fired resets when Trigger Bot turns off.", 16, 376, 348, 44, 10, P.Muted, false)
	noteText.TextWrapped = true
	label(statusCard, "Hint", "Bots, and players when Players Allowed is on.", 16, 444, 348, 16, 10, P.Faint, false, CENTER)
end

-- ============================================================================
-- Tracers page
-- ============================================================================
do
	local _, body = createStandardPage("tracers", "Tracers", "Draw lines from a fixed point on your screen toward highlighted players.", "tracer", "VISUALS")

	-- Top row: a large preview stage on the left and the per-player switch list on the right.
	local previewCard = makeCard(body, "Card_TracerPreview", 0, 0, 516, 262, "Live Preview", "tracer")
	local previewFrame = frame(previewCard, "Preview", 16, 44, 484, 150, P.Dark, 10)
	addStroke(previewFrame, P.Border, 0.9)
	previewFrame.ClipsDescendants = true
	label(previewFrame, "PreviewTag", "PREVIEW", 12, 8, 80, 12, 9, P.Faint, true)
	label(previewFrame, "TargetTag", "TARGET", 404, 8, 68, 12, 9, P.Faint, true, RIGHT)
	frame(previewFrame, "GridH", 0, 75, 484, 1, P.Border, 0, 0.95)
	frame(previewFrame, "GridV", 242, 0, 1, 150, P.Border, 0, 0.95)
	V2.reg.tracerPreviewStart = frame(previewFrame, "StartDot", 0, 0, 9, 9, P.White, 4.5, 0, 0)
	V2.reg.tracerPreviewStart.AnchorPoint = Vector2.new(0.5, 0.5)
	V2.reg.tracerPreviewLine = frame(previewFrame, "Line", 0, 0, 10, state.tracerThickness, P.White, 0, 0, 0)
	V2.reg.tracerPreviewLine.AnchorPoint = Vector2.new(0.5, 0.5)
	V2.reg.tracerPreviewDot = frame(previewFrame, "EndDot", 0, 0, 7, 7, P.White, 3.5, 0, 0)
	V2.reg.tracerPreviewDot.AnchorPoint = Vector2.new(0.5, 0.5)
	label(previewCard, "PreviewNote", "The stage follows your start point, line color and thickness.", 16, 204, 484, 16, 10, P.Muted, false)
	label(previewCard, "Hint", "Every line ends at the on-screen position of its target.", 16, 226, 484, 16, 10, P.Faint, false, CENTER)

	local playersCard = makeCard(body, "Card_PlayerTracers", 528, 0, 380, 262, "Player Tracers", "target")
	local countPill = frame(playersCard, "CountPill", 300, 10, 64, 22, P.White, 11, 0.84)
	bindAccent(countPill, "BackgroundColor3")
	V2.reg.tracerCountLabel = label(countPill, "Count", "0 / 0 on", 0, 0, 64, 22, 10, P.Text, true, CENTER)
	label(playersCard, "Sub", "Turn tracers on or off for each player", 16, 33, 340, 14, 10, P.Muted, false)
	V2.reg.tracerListFrame = new("ScrollingFrame", playersCard, {
		Name = "TracerList",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 54),
		Size = UDim2.fromOffset(356, 196),
		CanvasSize = UDim2.fromOffset(0, 0),
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = theme.AccentSoft,
		ScrollBarImageTransparency = 0.35,
		Active = true,
		ClipsDescendants = true,
	})
	V2.reg.emptyTracers = label(playersCard, "EmptyTitle", "No other players found", 24, 122, 332, 20, 12, P.Subtext, true, CENTER)
	V2.reg.emptyTracersHint = label(playersCard, "EmptyHint", "Each other player in the server gets a tracer switch here.", 24, 146, 332, 34, 10, P.Muted, false, CENTER)
	V2.reg.emptyTracersHint.TextWrapped = true

	-- Bottom row: compact appearance controls and the line color card.
	local controls = makeCard(body, "Card_TracerControls", 0, 272, 448, 214, "Tracer Controls", "sliders")
	addToggleRow(controls, "tracersEnabled", 42, "Enable Tracers", "Draw lines from a fixed start point to each player", 448)
	divider(controls, "Div1", 16, 80, 416, 0.93)
	label(controls, "StartLabel", "Start Position", 16, 88, 160, 17, 12, P.Text, true)
	label(controls, "StartDesc", "Where the lines begin", 16, 105, 160, 14, 10, P.Muted, false)
	V2.reg.segmentsByKey.tracerStart = makeSegmented(controls, 198, 86, 234, 30, {
		{ value = "Center", label = "Center" },
		{ value = "Bottom", label = "Bottom" },
		{ value = "BottomLeft", label = "Bottom Left" },
	}, state.tracerStart, function(value)
		setState("tracerStart", value)
	end, 10, "Segmented_tracerStart")
	divider(controls, "Div2", 16, 122, 416, 0.93)
	label(controls, "ThickLabel", "Line Thickness", 16, 130, 160, 17, 12, P.Text, true)
	label(controls, "ThickDesc", "Width of every line in pixels", 16, 147, 180, 14, 10, P.Muted, false)
	V2.reg.steppersByKey.tracerThickness = makeStepper(controls, 252, 128, 180, 30, {
		min = 1,
		max = 6,
		step = 1,
		value = state.tracerThickness,
		format = function(v)
			return tostring(v) .. " px"
		end,
		onChange = function(value)
			setState("tracerThickness", value)
		end,
		name = "Stepper_tracerThickness",
	})
	divider(controls, "Div3", 16, 164, 416, 0.93)
	V2.reg.togglesByKey.tracerMaxRangeOnly = makeToggle(controls, 172, 174, state.tracerMaxRangeOnly, function(value)
		setState("tracerMaxRangeOnly", value)
	end, "Toggle_tracerMaxRangeOnly")
	label(controls, "Label_tracerMaxRangeOnly", "Max Range Only", 16, 180, 148, 17, 12, P.Text, true)
	V2.reg.togglesByKey.tracerFade = makeToggle(controls, 388, 174, state.tracerFade, function(value)
		setState("tracerFade", value)
	end, "Toggle_tracerFade")
	label(controls, "Label_tracerFade", "Fade With Distance", 232, 180, 148, 17, 12, P.Text, true)

	local colorCard = makeCard(body, "Card_TracerColor", 460, 272, 448, 214, "Tracer Color", "palette")
	label(colorCard, "ColorLabel", "Line Color", 16, 42, 180, 17, 12, P.Text, true)
	label(colorCard, "ColorDesc", "Applies to every tracer line", 16, 59, 220, 14, 10, P.Muted, false)
	V2.reg.swatchesByKey.tracerColor = makeSwatches(colorCard, 236, 42, state.tracerColor, function(value)
		setState("tracerColor", value)
	end, "Swatches_tracerColor")
	V2.reg.tracerColorBar = frame(colorCard, "ColorBar", 16, 86, 416, 34, hexColor(state.tracerColor), 9)
	addStroke(V2.reg.tracerColorBar, P.Border, 0.85)
	V2.reg.tracerColorTag = label(V2.reg.tracerColorBar, "BarTag", "CURRENT LINE COLOR", 12, 0, 180, 34, 9, P.Dark, true)
	V2.reg.tracerColorHex = label(V2.reg.tracerColorBar, "Hex", "#" .. tostring(state.tracerColor), 240, 0, 164, 34, 11, P.Dark, true, RIGHT)
	label(colorCard, "ColorNote", "The color applies to the stage preview and every tracer line at once.", 16, 130, 416, 28, 10, P.Muted, false)
	label(colorCard, "Hint", "Tap a swatch to change the line color.", 16, 172, 416, 16, 10, P.Faint, false, CENTER)
end

-- ============================================================================
-- Visuals page
-- ============================================================================
do
	local _, body = createStandardPage("visuals", "Visuals", "Highlights, name tags and a live preview of your visual settings.", "eye", "VISUALS")

	local highlightCard = makeCard(body, "Card_Highlighting", 0, 0, 516, 214, "Player Highlighting", "palette")
	addToggleRow(highlightCard, "highlightsEnabled", 42, "Enable Highlights", "Glowing Highlight object around each player", 516)
	divider(highlightCard, "Div1", 16, 82, 484, 0.93)
	label(highlightCard, "ColorLabel", "Highlight Color", 16, 90, 180, 17, 12, P.Text, true)
	label(highlightCard, "ColorDesc", "Fill and outline color", 16, 107, 220, 14, 10, P.Muted, false)
	V2.reg.swatchesByKey.highlightColor = makeSwatches(highlightCard, 304, 91, state.highlightColor, function(value)
		setState("highlightColor", value)
	end, "Swatches_highlightColor")
	label(highlightCard, "TransLabel", "Fill Transparency", 16, 128, 180, 17, 12, P.Text, true)
	label(highlightCard, "TransDesc", "0% solid fill, 90% nearly clear", 16, 145, 240, 14, 10, P.Muted, false)
	V2.reg.steppersByKey.highlightTransparency = makeStepper(highlightCard, 324, 130, 176, 30, {
		min = 0,
		max = 90,
		step = 10,
		value = state.highlightTransparency,
		format = function(v)
			return tostring(v) .. "%"
		end,
		onChange = function(value)
			setState("highlightTransparency", value)
		end,
		name = "Stepper_highlightTransparency",
	})
	addToggleRow(highlightCard, "highlightOutline", 168, "Highlight Outline", "Bright edge around the highlight fill", 516)

	local labelsCard = makeCard(body, "Card_WorldLabels", 0, 224, 516, 158, "World Labels", "tag")
	addToggleRow(labelsCard, "nameTagsEnabled", 42, "Player Name Tags", "Show a name tag above each character", 516)
	addToggleRow(labelsCard, "nameTagDistance", 76, "Distance Labels", "Add distance in studs under name tags", 516)
	label(labelsCard, "ScaleLabel", "Label Scale", 16, 110, 180, 17, 12, P.Text, true)
	label(labelsCard, "ScaleDesc", "Size of name tags in the world", 16, 127, 250, 14, 10, P.Muted, false)
	V2.reg.steppersByKey.nameTagScale = makeStepper(labelsCard, 324, 112, 176, 30, {
		min = 50,
		max = 150,
		step = 10,
		value = state.nameTagScale,
		format = function(v)
			return tostring(v) .. "%"
		end,
		onChange = function(value)
			setState("nameTagScale", value)
		end,
		name = "Stepper_nameTagScale",
	})

	local actionsCard = frame(body, "Card_QuickActions", 0, 392, 516, 94, P.Card, 14)
	addStroke(actionsCard, P.Border, 0.92)
	label(actionsCard, "SectionTag", "QUICK ACTIONS", 16, 11, 200, 14, 9, P.Muted, true)
	makeButton(actionsCard, 16, 32, 234, 42, "Enable All Visuals", "primary", function()
		enableAllVisuals(true)
	end, "Button_enableAll")
	makeButton(actionsCard, 266, 32, 234, 42, "Disable All Visuals", "secondary", function()
		enableAllVisuals(false)
	end, "Button_disableAll")

	-- Live preview
	local previewCard = makeCard(body, "Card_LivePreview", 528, 0, 380, 486, "Live Preview", "eye")
	label(previewCard, "LiveTag", "Updates live", 380 - 16 - 96, 13, 96, 16, 10, P.Muted, false, RIGHT)

	local view = frame(previewCard, "Viewport", 14, 44, 352, 286, P.Dark, 12)
	addStroke(view, P.Border, 0.9)
	view.ClipsDescendants = true
	new("UIGradient", view, {
		Color = colorPair(Color3.fromRGB(16, 22, 40), Color3.fromRGB(8, 10, 19)),
		Rotation = 90,
	})
	for i = 1, 4 do
		frame(view, "GridV_" .. i, i * 70, 0, 1, 286, P.Border, 0, 0.95)
		frame(view, "GridH_" .. i, 0, i * 57, 352, 1, P.Border, 0, 0.95)
	end

	local glow = frame(view, "HighlightGlow", 100, 36, 152, 236, P.White, 20, 0.6)
	local glowStroke = addStroke(glow, P.White, 0.2, 2)

	local bodyColor = Color3.fromRGB(70, 84, 116)
	V2.reg.preview.baseColor = bodyColor
	V2.reg.preview.parts = {
		frame(view, "Head", 156, 56, 40, 40, bodyColor, 12),
		frame(view, "Torso", 144, 102, 64, 76, bodyColor, 9),
		frame(view, "ArmL", 120, 104, 20, 72, bodyColor, 7),
		frame(view, "ArmR", 212, 104, 20, 72, bodyColor, 7),
		frame(view, "LegL", 146, 182, 28, 70, bodyColor, 8),
		frame(view, "LegR", 178, 182, 28, 70, bodyColor, 8),
	}
	V2.reg.preview.glow = glow
	V2.reg.preview.glowStroke = glowStroke

	local boxFull = frame(view, "BoxFull", 108, 44, 136, 220, P.White, 0, 1)
	V2.reg.preview.boxStroke = addStroke(boxFull, P.White, 0.05, 2)
	V2.reg.preview.boxFull = boxFull
	V2.reg.preview.corners = {}
	for index = 1, 4 do
		local right = index == 2 or index == 4
		local bottom = index == 3 or index == 4
		local cx = right and 228 or 108
		local cy = bottom and 248 or 44
		local corner = frame(view, "Corner_" .. index, cx, cy, 16, 16, P.White, 0, 1)
		local hbar = frame(corner, "H", right and 2 or 0, bottom and 14 or 0, 14, 2, P.White, 0, 0, 0)
		local vbar = frame(corner, "V", right and 14 or 0, bottom and 2 or 0, 2, 14, P.White, 0, 0, 0)
		V2.reg.preview.corners[index] = { frame = corner, bars = { hbar, vbar } }
	end

	V2.reg.preview.name = label(view, "SampleName", "Nova", 66, 19, 220, 18, 12, P.White, true, CENTER)
	V2.reg.preview.name.TextStrokeTransparency = 0.4
	V2.reg.preview.name.TextStrokeColor3 = P.Black
	V2.reg.preview.dist = label(view, "SampleDistance", "125 studs", 116, 266, 120, 16, 10, P.Subtext, false, CENTER)
	V2.reg.preview.dist.TextStrokeTransparency = 0.4
	V2.reg.preview.dist.TextStrokeColor3 = P.Black

	local healthBg = frame(view, "HealthBg", 96, 44, 6, 220, Color3.fromRGB(8, 10, 16), 3, 0.12)
	addStroke(healthBg, P.Border, 0.8)
	local healthFill = new("Frame", healthBg, {
		Name = "HealthFill",
		BackgroundColor3 = P.Green,
		BorderSizePixel = 0,
		Active = false,
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 0, 1, 0),
		Size = UDim2.new(1, 0, 0.78, 0),
	})
	addCorner(healthFill, 3)
	V2.reg.preview.healthBg = healthBg
	V2.reg.preview.healthText = label(view, "HealthText", "78%", 14, 242, 64, 16, 10, P.Text, true, RIGHT)
	V2.reg.preview.healthText.TextStrokeTransparency = 0.4
	V2.reg.preview.healthText.TextStrokeColor3 = P.Black

	local summaryKeys = { "espEnabled", "highlightsEnabled", "nameTagsEnabled", "tracersEnabled" }
	local summaryTitles = { "ESP Overlay", "Player Highlights", "Name Tags", "Tracer Lines" }
	V2.reg.preview.summaryKeys = summaryKeys
	for index = 1, 4 do
		local sy = 346 + (index - 1) * 30
		label(previewCard, "SummaryTitle_" .. index, summaryTitles[index], 18, sy, 190, 22, 11, P.Subtext, false)
		V2.reg.preview.summaryLabels[index] = label(previewCard, "SummaryValue_" .. index, "Hidden", 222, sy, 140, 22, 11, P.Muted, true, RIGHT)
	end
end

-- ============================================================================
-- Players page (live inspector, clipboard copy and camera watch)
-- ============================================================================
do
	local _, body = createStandardPage("players", "Players", "Live details for every other player, with clipboard copy and camera watch.", "users", "VISUALS")

	-- Compact player list on the left, wide inspector on the right.
	local card = makeCard(body, "Card_Inspector", 392, 0, 516, 486, "Player Inspector", "users")
	local avatar = frame(card, "Avatar", 16, 44, 64, 64, P.White, 14)
	addGradient(avatar, "hero", 35)
	V2.inspector.initial = label(avatar, "Initial", "?", 0, 0, 64, 64, 26, P.White, true, CENTER)
	V2.inspector.name = label(card, "DisplayName", "No player selected", 92, 44, 310, 24, 16, P.Text, true)
	V2.inspector.name.TextTruncate = Enum.TextTruncate.AtEnd
	V2.inspector.sub = label(card, "Sub", "Pick a player from the list", 92, 70, 310, 16, 11, P.Muted, false)
	V2.inspector.sub.TextTruncate = Enum.TextTruncate.AtEnd
	V2.inspector.status = label(card, "Status", "Idle", 414, 46, 86, 24, 11, P.Subtext, true, CENTER)
	divider(card, "DivTop", 16, 120, 484, 0.93)

	local fieldDefs = {
		{ key = "userId", titleText = "User ID", x = 16, y = 132, width = 220 },
		{ key = "team", titleText = "Team", x = 262, y = 132, width = 238 },
		{ key = "health", titleText = "Health", x = 16, y = 180, width = 220 },
		{ key = "distance", titleText = "Distance", x = 262, y = 180, width = 238 },
		{ key = "position", titleText = "Position", x = 16, y = 228, width = 220 },
		{ key = "walkSpeed", titleText = "Walk Speed", x = 262, y = 228, width = 238 },
	}
	for _, def in ipairs(fieldDefs) do
		label(card, "FieldTitle_" .. def.key, def.titleText, def.x, def.y, def.width, 14, 10, P.Muted, false)
		local fieldValue = label(card, "FieldValue_" .. def.key, "--", def.x, def.y + 15, def.width, 18, 13, P.Text, true)
		fieldValue.TextTruncate = Enum.TextTruncate.AtEnd
		V2.inspector.fields[def.key] = fieldValue
	end
	divider(card, "DivBottom", 16, 286, 484, 0.93)
	label(card, "ActionsTag", "ACTIONS", 16, 294, 200, 14, 9, P.Muted, true)

	makeButton(card, 16, 312, 234, 40, "Copy Username", "secondary", function()
		local target = V2.inspectedPlayer()
		if target then
			V2.copyToClipboard(target.Name, "Username")
		end
	end, "Button_copyUsername")
	makeButton(card, 266, 312, 234, 40, "Copy User ID", "secondary", function()
		local target = V2.inspectedPlayer()
		if target then
			V2.copyToClipboard(tostring(target.UserId), "User ID")
		end
	end, "Button_copyUserId")
	V2.watchButton = makeButton(card, 16, 360, 234, 40, "Watch Player", "primary", function()
		local target = V2.inspectedPlayer()
		if not target then
			return
		end
		if V2.watch and V2.watch.userId == target.UserId then
			V2.stopWatching(false)
		else
			V2.startWatching(target)
		end
	end, "Button_watch")
	makeButton(card, 266, 360, 234, 40, "Copy Info", "secondary", function()
		local target = V2.inspectedPlayer()
		if target then
			V2.copyToClipboard(V2.inspectorInfoText(target), "Player info")
		end
	end, "Button_copyInfo")
	V2.inspector.hint = label(card, "Hint", "", 16, 414, 484, 40, 10, P.Muted, false)
	V2.inspector.hint.TextWrapped = true

	local listCard = makeCard(body, "Card_PlayerList", 0, 0, 380, 486, "Player List", "person")
	local countPill = frame(listCard, "CountPill", 320, 10, 44, 22, P.White, 11, 0.84)
	bindAccent(countPill, "BackgroundColor3")
	V2.inspectCount = label(countPill, "Count", "0", 0, 0, 44, 22, 10, P.Text, true, CENTER)
	label(listCard, "Sub", "Tap a player to inspect them", 16, 33, 340, 14, 10, P.Muted, false)
	V2.inspectList = new("ScrollingFrame", listCard, {
		Name = "InspectList",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 54),
		Size = UDim2.fromOffset(356, 420),
		CanvasSize = UDim2.fromOffset(0, 0),
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = theme.AccentSoft,
		ScrollBarImageTransparency = 0.35,
		Active = true,
		ClipsDescendants = true,
	})
	V2.emptyInspect = label(listCard, "EmptyTitle", "No other players found", 24, 224, 332, 20, 12, P.Subtext, true, CENTER)
	V2.emptyInspectHint = label(listCard, "EmptyHint", "Other players in the server appear here.", 24, 248, 332, 34, 10, P.Muted, false, CENTER)
	V2.emptyInspectHint.TextWrapped = true
end

-- ============================================================================
-- World page (client-side lighting, clock, field of view and fog)
-- ============================================================================
do
	local _, body = createStandardPage("world", "World", "Client-side lighting, clock, field of view and fog. Only your screen changes.", "globe", "VISUALS")

	-- Top strip: four live override readouts, a short note and the restore button.
	local statusCard = makeCard(body, "Card_WorldStatus", 0, 0, 908, 176, "World Overrides", "stats")
	local rowDefs = {
		{ key = "fullbright", titleText = "Fullbright" },
		{ key = "clock", titleText = "Clock Time" },
		{ key = "fov", titleText = "Field of View" },
		{ key = "fog", titleText = "Fog Range" },
	}
	for index, def in ipairs(rowDefs) do
		local tile = frame(statusCard, "WorldRow_" .. def.key, 16 + (index - 1) * 222, 40, 210, 46, P.Row, 10)
		addStroke(tile, P.Border, 0.94)
		label(tile, "Title", def.titleText, 12, 14, 88, 18, 11, P.Subtext, false)
		local value = label(tile, "Value", "Off", 100, 14, 98, 18, 11, P.Text, true, RIGHT)
		value.TextTruncate = Enum.TextTruncate.AtEnd
		V2.worldUi[def.key] = { value = value }
	end
	label(statusCard, "HowTag", "HOW IT WORKS", 16, 94, 200, 14, 9, P.Muted, true)
	local howText = label(statusCard, "HowText", "World tweaks change Lighting and your camera on this client only. The server and other players are not affected. Turn an override off or close XTRAA to put the original values back.", 16, 110, 640, 28, 10, P.Muted, false)
	howText.TextWrapped = true
	howText.TextTruncate = Enum.TextTruncate.AtEnd
	makeButton(statusCard, 700, 96, 192, 40, "Restore World Defaults", "secondary", function()
		for _, key in ipairs({ "worldFullbright", "worldClockEnabled", "worldFovEnabled", "worldFogEnabled" }) do
			setState(key, false)
		end
		V2.applyWorld()
		V2.refreshWorldUi()
		notify("World overrides restored.", theme.Accent2)
	end, "Button_restoreWorld")
	label(statusCard, "Hint", "Overrides re-apply when the game changes the lighting.", 16, 150, 876, 14, 10, P.Faint, false, CENTER)

	-- Bottom row: a two-column Lighting card and a narrow Fog card.
	local lightingCard = makeCard(body, "Card_Lighting", 0, 188, 590, 298, "Lighting", "globe")
	local lightColA = frame(lightingCard, "ColA", 0, 0, 291, 298, P.White, 0, 1)
	local lightColB = frame(lightingCard, "ColB", 296, 0, 292, 298, P.White, 0, 1)
	addToggleRow(lightColA, "worldFullbright", 46, "Fullbright", "Bright light, no shadows", 291)
	divider(lightColA, "DivA1", 16, 86, 259, 0.93)
	addToggleRow(lightColA, "worldClockEnabled", 96, "Clock Override", "Set your local time of day", 291)
	divider(lightColA, "DivA2", 16, 136, 259, 0.93)
	label(lightColA, "ClockLabel", "Clock Time", 16, 146, 240, 17, 12, P.Text, true)
	label(lightColA, "ClockDesc", "Hour of the day, 0 to 24", 16, 163, 240, 14, 10, P.Muted, false)
	V2.reg.steppersByKey.worldClockTime = makeStepper(lightColA, 16, 180, 259, 32, {
		min = 0,
		max = 24,
		step = 1,
		value = state.worldClockTime,
		format = function(v)
			return string.format("%02d:00", v)
		end,
		onChange = function(value)
			setState("worldClockTime", value)
		end,
		name = "Stepper_worldClockTime",
	})
	label(lightColA, "ClockHint", "The clock override changes the hour you see on your screen only.", 16, 234, 259, 34, 10, P.Faint, false)
	addToggleRow(lightColB, "worldFovEnabled", 46, "Field of View Override", "How wide your camera sees", 292)
	divider(lightColB, "DivB1", 16, 86, 260, 0.93)
	label(lightColB, "FovLabel", "Field of View", 16, 106, 240, 17, 12, P.Text, true)
	label(lightColB, "FovDesc", "Degrees, 60 to 120", 16, 123, 240, 14, 10, P.Muted, false)
	V2.reg.steppersByKey.worldFov = makeStepper(lightColB, 16, 140, 260, 32, {
		min = 60,
		max = 120,
		step = 5,
		value = state.worldFov,
		format = function(v)
			return tostring(v) .. "\u{00B0}"
		end,
		onChange = function(value)
			setState("worldFov", value)
		end,
		name = "Stepper_worldFov",
	})
	label(lightColB, "FovHint", "Field of view changes only your camera. Turn the override off to restore the normal view.", 16, 234, 260, 34, 10, P.Faint, false)

	local fogCard = makeCard(body, "Card_Fog", 602, 188, 306, 298, "Fog", "eye")
	addToggleRow(fogCard, "worldFogEnabled", 44, "Fog Override", "How far you can see through fog", 306)
	divider(fogCard, "Div1", 16, 84, 274, 0.93)
	label(fogCard, "StartLabel", "Fog Start", 16, 94, 240, 17, 12, P.Text, true)
	label(fogCard, "StartDesc", "Distance where fog begins", 16, 111, 240, 14, 10, P.Muted, false)
	V2.reg.steppersByKey.worldFogStart = makeStepper(fogCard, 16, 130, 274, 32, {
		min = 0,
		max = 1000,
		step = 50,
		value = state.worldFogStart,
		format = function(v)
			return tostring(v) .. " studs"
		end,
		onChange = function(value)
			setState("worldFogStart", value)
		end,
		name = "Stepper_worldFogStart",
	})
	label(fogCard, "EndLabel", "Fog End", 16, 172, 240, 17, 12, P.Text, true)
	label(fogCard, "EndDesc", "Distance where fog hides everything", 16, 189, 240, 14, 10, P.Muted, false)
	V2.reg.steppersByKey.worldFogEnd = makeStepper(fogCard, 16, 208, 274, 32, {
		min = 100,
		max = 5000,
		step = 100,
		value = state.worldFogEnd,
		format = function(v)
			return tostring(v) .. " studs"
		end,
		onChange = function(value)
			setState("worldFogEnd", value)
		end,
		name = "Stepper_worldFogEnd",
	})
	label(fogCard, "Hint", "Fog End is always applied at least 100 studs after Fog Start.", 16, 256, 274, 28, 10, P.Muted, false, CENTER)
end

-- ============================================================================
-- Misc page (extra player tools that run on this client)
-- ============================================================================
do
	local _, body = createStandardPage("misc", "Misc", "Extra player tools like infinite ammo. Only your client changes.", "gift", "UTILITIES")

	-- Clean 2 x 2 grid of utility cards: switches, live status, refill facts and notes.
	local ammoCard = makeCard(body, "Card_Ammo", 0, 0, 448, 236, "Infinite Ammo", "crosshair")
	addToggleRow(ammoCard, "infAmmo", 42, "Infinite Ammo", "Puts ammo counters back at their cap", 448)
	addToggleRow(ammoCard, "infAmmoSync", 76, "Server Sync (Developer)", "Sends the cap in your own gun remotes so the server stays full", 448)
	divider(ammoCard, "Div1", 16, 112, 416, 0.93)
	label(ammoCard, "HowTag", "HOW IT WORKS", 16, 122, 200, 14, 9, P.Muted, true)
	local howText = label(ammoCard, "HowText", "While Infinite Ammo is on, XTRAA checks your equipped tool, your backpack tools and your player many times a second. A low counter is set back to its cap on the same frame.", 16, 138, 416, 44, 10, P.Muted, false)
	howText.TextWrapped = true
	howText.TextTruncate = Enum.TextTruncate.AtEnd
	label(ammoCard, "Hint", "Nothing is written to your game files or to the server.", 16, 204, 416, 16, 10, P.Faint, false, CENTER)

	local statusCard = makeCard(body, "Card_AmmoStatus", 460, 0, 448, 236, "Ammo Status", "stats")
	label(statusCard, "Sub", "Live values on your client", 16, 33, 300, 14, 10, P.Muted, false)
	local rowDefs = {
		{ key = "status", titleText = "Infinite Ammo" },
		{ key = "sync", titleText = "Server Sync" },
		{ key = "tool", titleText = "Equipped Tool" },
		{ key = "counters", titleText = "Ammo Counters" },
		{ key = "refills", titleText = "Refills" },
	}
	for index, def in ipairs(rowDefs) do
		local ry = 52 + (index - 1) * 34
		local tile = frame(statusCard, "AmmoRow_" .. def.key, 16, ry, 416, 30, P.Row, 9)
		addStroke(tile, P.Border, 0.94)
		label(tile, "Title", def.titleText, 12, 6, 128, 18, 11, P.Subtext, false)
		local value = label(tile, "Value", "Off", 146, 6, 258, 18, 11, P.Text, true, RIGHT)
		value.TextTruncate = Enum.TextTruncate.AtEnd
		V2.ammoUi[def.key] = { value = value }
	end

	local refillCard = makeCard(body, "Card_AmmoRefill", 0, 250, 448, 236, "What It Refills", "info")
	local refillDefs = {
		{ titleText = "Tool values", text = "Values (IntValue, NumberValue, StringValue) inside your tools: Ammo, Clip, Mag, Bullets, ReserveAmmo and Tool.Ammo.Value." },
		{ titleText = "Tool and character attributes", text = "Attributes on your tools, their parts, your character, its parts and its Humanoid: Ammo, AmmoCount, AmmoInMag, Clip, Reserve." },
		{ titleText = "Player values and attributes", text = "Player attributes and values in your player, its folders, leaderstats and PlayerGui. Text ammo like 30/90 fills to 90/90." },
		{ titleText = "Caps", text = "MaxAmmo, Max_Ammo, AmmoMax, ClipSize, MaxClip, MagSize, MagCapacity, MaxReserve and more. A counter with no cap fills to " .. tostring(V2.ammoDefault) .. "." },
	}
	for index, def in ipairs(refillDefs) do
		local ry = 40 + (index - 1) * 47
		local title = label(refillCard, "RefillTitle_" .. index, def.titleText, 16, ry, 416, 14, 11, P.Subtext, true)
		title.TextTruncate = Enum.TextTruncate.AtEnd
		local text = label(refillCard, "RefillText_" .. index, def.text, 16, ry + 14, 416, 28, 10, P.Muted, false)
		text.TextWrapped = true
		text.TextTruncate = Enum.TextTruncate.AtEnd
	end

	local notesCard = makeCard(body, "Card_AmmoNotes", 460, 250, 448, 236, "Good To Know", "gift")
	local knowText = label(notesCard, "KnowText", "Server Sync (Developer) is a test mode for your own place: it rewrites ammo numbers in your outgoing FireServer calls to the cap, so the server gets full ammo too. It needs a cap value to know the number.", 16, 40, 416, 44, 10, P.Muted, false)
	knowText.TextWrapped = true
	knowText.TextTruncate = Enum.TextTruncate.AtEnd
	local tipText = label(notesCard, "TipText", "Turning the switch off stops the refill and the remote rewrite at once, so the game owns ammo again.", 16, 92, 416, 28, 10, P.Muted, false)
	tipText.TextWrapped = true
	tipText.TextTruncate = Enum.TextTruncate.AtEnd
	divider(notesCard, "Div1", 16, 126, 416, 0.93)
	label(notesCard, "FoundTag", "COUNTERS FOUND", 16, 134, 200, 14, 9, P.Muted, true)
	local foundList = label(notesCard, "FoundList", "Counters found appear here while the switch is on.", 16, 150, 416, 26, 10, P.Muted, false)
	foundList.TextWrapped = true
	foundList.TextTruncate = Enum.TextTruncate.AtEnd
	V2.ammoUi.foundList = foundList
	local syncNote = label(notesCard, "SyncNote", "Server Sync counts the remote calls it changed. It needs a cap value such as MaxAmmo or ClipSize.", 16, 180, 416, 26, 10, P.Muted, false)
	syncNote.TextWrapped = true
	syncNote.TextTruncate = Enum.TextTruncate.AtEnd
	label(notesCard, "Hint", "Ammo with no cap fills to " .. tostring(V2.ammoDefault) .. ".", 16, 210, 416, 16, 10, P.Faint, false, CENTER)
end

-- ============================================================================
-- Extras page (skeleton, arrows, item ESP, crosshair, feedback, aim lead, movement)
-- ============================================================================
do
	local _, body = createStandardPage("extras", "Extras", "Bonus tools: skeleton, arrows, item ESP, crosshair, hit markers, aim lead and movement.", "spark", "UTILITIES")

	-- Left card: screen extras.
	local visualCard = makeCard(body, "Card_VisualExtras", 0, 0, 296, 486, "Visual Extras", "eye")
	addToggleRow(visualCard, "espSkeleton", 42, "Skeleton ESP", "Bone lines on tracked bodies", 296)
	addToggleRow(visualCard, "espArrows", 76, "Off-screen Arrows", "Edge arrows to targets out of view", 296)
	addToggleRow(visualCard, "espItems", 110, "Item ESP", "Boxes on tools, items and drops", 296)
	addToggleRow(visualCard, "crosshairEnabled", 144, "Custom Crosshair", "Dot and ticks at screen center", 296)
	label(visualCard, "CrossLabel", "Crosshair Size", 16, 186, 264, 17, 12, P.Text, true)
	label(visualCard, "CrossDesc", "Length of each tick in pixels", 16, 203, 264, 14, 10, P.Muted, false)
	V2.reg.steppersByKey.crosshairSize = makeStepper(visualCard, 16, 220, 176, 30, {
		min = 4,
		max = 24,
		step = 2,
		value = state.crosshairSize,
		format = function(v)
			return tostring(v) .. " px"
		end,
		onChange = function(value)
			setState("crosshairSize", value)
		end,
		name = "Stepper_crosshairSize",
	})
	addToggleRow(visualCard, "hitMarkersEnabled", 260, "Hit Markers", "Flash and damage when a shot lands", 296)
	addToggleRow(visualCard, "killFeedEnabled", 294, "Kill Feed", "Shows who died on the right side", 296)
	label(visualCard, "Hint", "Drawn on your screen only.", 16, 444, 264, 16, 10, P.Faint, false, CENTER)

	-- Middle card: Aim Prediction and a server rejoin button.
	local combatCard = makeCard(body, "Card_CombatExtras", 306, 0, 296, 486, "Combat & Server", "crosshair")
	addToggleRow(combatCard, "aimLead", 42, "Aim Prediction", "Lead a moving target by its speed", 296)
	label(combatCard, "LeadLabel", "Lead Time", 16, 78, 264, 17, 12, P.Text, true)
	label(combatCard, "LeadDesc", "Target movement to lead, in milliseconds", 16, 95, 264, 14, 10, P.Muted, false)
	V2.reg.steppersByKey.aimLeadMs = makeStepper(combatCard, 16, 112, 176, 30, {
		min = 0,
		max = 300,
		step = 10,
		value = state.aimLeadMs,
		format = function(v)
			return tostring(v) .. " ms"
		end,
		onChange = function(value)
			setState("aimLeadMs", value)
		end,
		name = "Stepper_aimLeadMs",
	})
	divider(combatCard, "Div1", 16, 152, 264, 0.93)
	local leadText = label(combatCard, "LeadText", "Aim Prediction moves the aim point ahead of a moving target: position + speed x lead time. It reads the target part's current speed every frame, so a target that turns or stops is followed at once.", 16, 160, 264, 72, 10, P.Muted, false)
	leadText.TextWrapped = true
	divider(combatCard, "Div2", 16, 240, 264, 0.93)
	label(combatCard, "ServerTag", "SERVER", 16, 248, 200, 14, 9, P.Muted, true)
	makeButton(combatCard, 16, 266, 264, 36, "Rejoin Server", "secondary", function()
		if V2.rejoinServer then
			V2.rejoinServer()
		end
	end, "Button_rejoinServer")
	local rejoinStatus = label(combatCard, "RejoinStatus", "", 16, 308, 264, 30, 10, P.Muted, false)
	rejoinStatus.TextWrapped = true
	V2.extrasUi.rejoinStatus = rejoinStatus
	label(combatCard, "Hint", "Rejoin uses the current Place ID and Job ID.", 16, 444, 264, 16, 10, P.Faint, false, CENTER)

	-- Right card: local player movement and position tools.
	local moveCard = makeCard(body, "Card_LocalPlayer", 612, 0, 296, 486, "Local Player", "person")
	addToggleRow(moveCard, "moveWalkEnabled", 42, "Walk Speed", "Set your own walk speed", 296)
	label(moveCard, "WalkLabel", "Walk Speed", 16, 78, 264, 17, 12, P.Text, true)
	label(moveCard, "WalkDesc", "Studs per second, 8 to 200", 16, 95, 264, 14, 10, P.Muted, false)
	V2.reg.steppersByKey.moveWalkSpeed = makeStepper(moveCard, 16, 112, 176, 30, {
		min = 8,
		max = 200,
		step = 4,
		value = state.moveWalkSpeed,
		format = function(v)
			return tostring(v) .. " studs"
		end,
		onChange = function(value)
			setState("moveWalkSpeed", value)
		end,
		name = "Stepper_moveWalkSpeed",
	})
	addToggleRow(moveCard, "moveJumpEnabled", 152, "Jump Power", "Set your own jump power", 296)
	label(moveCard, "JumpLabel", "Jump Power", 16, 188, 264, 17, 12, P.Text, true)
	label(moveCard, "JumpDesc", "Jump power, 50 to 300", 16, 205, 264, 14, 10, P.Muted, false)
	V2.reg.steppersByKey.moveJumpPower = makeStepper(moveCard, 16, 222, 176, 30, {
		min = 50,
		max = 300,
		step = 10,
		value = state.moveJumpPower,
		format = function(v)
			return tostring(v) .. " power"
		end,
		onChange = function(value)
			setState("moveJumpPower", value)
		end,
		name = "Stepper_moveJumpPower",
	})
	addToggleRow(moveCard, "moveNoclip", 260, "Noclip", "Walk through walls and parts", 296)
	divider(moveCard, "Div1", 16, 302, 264, 0.93)
	label(moveCard, "PosTag", "POSITION", 16, 310, 200, 14, 9, P.Muted, true)
	makeButton(moveCard, 16, 328, 128, 34, "Save Position", "secondary", function()
		if V2.savePosition then
			V2.savePosition()
		end
	end, "Button_savePos")
	makeButton(moveCard, 152, 328, 128, 34, "Teleport Back", "secondary", function()
		if V2.teleportSaved then
			V2.teleportSaved()
		end
	end, "Button_teleportPos")
	makeButton(moveCard, 16, 368, 264, 34, "Teleport to Nearest Player", "secondary", function()
		if V2.teleportNearestPlayer then
			V2.teleportNearestPlayer()
		end
	end, "Button_teleportPlayer")
	local savedLabel = label(moveCard, "SavedPos", "No saved position yet.", 16, 408, 264, 30, 10, P.Muted, false)
	savedLabel.TextWrapped = true
	V2.extrasUi.savedPosLabel = savedLabel
	label(moveCard, "Hint", "Your character only. Best in your own place.", 16, 444, 264, 16, 10, P.Faint, false, CENTER)
end

-- ============================================================================
-- Interface page (scale, motion, themes and window preferences)
-- ============================================================================
do
	local _, body = createStandardPage("interface", "Interface", "UI scale, animations, themes and window preferences.", "window", "OTHER")

	local interfaceCard = makeCard(body, "Card_Interface", 0, 0, 516, 142, "Interface", "sliders")
	label(interfaceCard, "ScaleLabel", "UI Scale", 16, 44, 180, 17, 12, P.Text, true)
	label(interfaceCard, "ScaleDesc", "Scale of the XTRAA window (auto-fits small screens)", 16, 61, 280, 14, 10, P.Muted, false)
	V2.reg.steppersByKey.uiScale = makeStepper(interfaceCard, 324, 46, 176, 30, {
		min = 70,
		max = 130,
		step = 5,
		value = state.uiScale,
		format = function(v)
			return tostring(v) .. "%"
		end,
		onChange = function(value)
			setState("uiScale", value)
		end,
		name = "Stepper_uiScale",
	})
	divider(interfaceCard, "Div1", 16, 84, 484, 0.93)
	addToggleRow(interfaceCard, "animations", 92, "Animations", "Smooth transitions, fades and loading effects", 516)

	local themeCard = makeCard(body, "Card_Theme", 0, 152, 516, 160, "Theme", "palette")
	V2.reg.themeNameLabel = label(themeCard, "ThemeCurrent", theme.Name, 516 - 16 - 150, 13, 150, 16, 10, P.Muted, false, RIGHT)
	for index, themeKey in ipairs(THEME_ORDER) do
		local definition = THEMES[themeKey]
		local column = (index - 1) % 2
		local row = math.floor((index - 1) / 2)
		local bx = 16 + column * 248
		local by = 44 + row * 52
		local button = new("TextButton", themeCard, {
			Name = "Theme_" .. themeKey,
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			Active = true,
			BorderSizePixel = 0,
			BackgroundColor3 = P.Tile,
			Position = UDim2.fromOffset(bx, by),
			Size = UDim2.fromOffset(236, 44),
		})
		addCorner(button, 10)
		local stroke = addStroke(button, P.Border, 0.9)
		frame(button, "Dot1", 12, 17, 10, 10, hexColor(definition.Accent), 5)
		frame(button, "Dot2", 26, 17, 10, 10, hexColor(definition.Accent2), 5)
		local nameLabel = label(button, "Name", definition.Name, 46, 5, 140, 17, 12, P.Text, true)
		label(button, "Desc", definition.Desc, 46, 22, 140, 14, 10, P.Muted, false)
		local check = frame(button, "Selected", 212, 18, 8, 8, P.White, 4, 1)
		bindAccent(check, "BackgroundColor3")
		V2.reg.themeButtons[themeKey] = { button = button, stroke = stroke, check = check, name = nameLabel }
		button.Activated:Connect(function()
			if not destroyed then
				setState("theme", themeKey)
				if V2.sounds then
					V2.sounds.play("click")
				end
			end
		end)
		button.MouseEnter:Connect(function()
			if not destroyed and state.theme ~= themeKey then
				animate(button, 0.12, { BackgroundColor3 = P.TileHover })
			end
		end)
		button.MouseLeave:Connect(function()
			if not destroyed and state.theme ~= themeKey then
				animate(button, 0.12, { BackgroundColor3 = P.Tile })
			end
		end)
	end

	local windowCard = makeCard(body, "Card_WindowPreferences", 0, 322, 516, 164, "Window Preferences", "window")
	addToggleRow(windowCard, "startMinimized", 40, "Start Minimized", "Open in the compact title bar after loading", 516)
	addToggleRow(windowCard, "welcomeToast", 74, "Welcome Message", "Show a toast when loading finishes", 516)
	divider(windowCard, "Div1", 16, 112, 484, 0.93)
	label(windowCard, "PositionLabel", "Window Position", 16, 125, 200, 17, 12, P.Text, true)
	makeButton(windowCard, 300, 118, 200, 32, "Reset Position", "secondary", function()
		if V2.maximized then
			V2.setMaximized(false, true)
		end
		windowOffset = Vector2.new(0, 0)
		updateLayout()
		notify("Window position reset.", theme.Accent2)
	end, "Button_resetPosition")

	local aboutCard = makeCard(body, "Card_About", 528, 0, 380, 486, nil)
	makeLogoX(aboutCard, 68, 156, 20, "AboutLogo")
	local aboutName = label(aboutCard, "AboutName", CONFIG.Name .. " " .. CONFIG.Tag, 40, 94, 300, 32, 23, P.White, true, CENTER)
	aboutName.Font = FONT_BLACK
	addGradient(aboutName, "duo", 0)
	label(aboutCard, "AboutSub", CONFIG.Edition .. "  \u{2022}  Client Visualization Suite", 40, 126, 300, 16, 10, P.Gold, true, CENTER)
	local aboutText = label(aboutCard, "AboutText", "A client-side visual suite built for the Xeno executor. Track players with ESP, tracers and highlights, inspect players and tweak world lighting. Everything runs on your client only.", 34, 150, 312, 70, 11, P.Subtext, false, CENTER)
	aboutText.TextWrapped = true
	divider(aboutCard, "Div1", 24, 224, 332, 0.93)
	local aboutRows = {
		{ key = "version", titleText = "Version", value = "v" .. CONFIG.Version },
		{ key = "theme", titleText = "Theme", value = THEMES[state.theme] and THEMES[state.theme].Name or "Christmas" },
		{ key = "scale", titleText = "UI Scale", value = state.uiScale .. "%" },
		{ key = "shortcut", titleText = "Show / Hide", value = V2.keybinds.keyText(V2.keybinds.get("open")) },
		{ key = "move", titleText = "Move Window", value = "Drag header" },
	}
	for index, def in ipairs(aboutRows) do
		local ry = 236 + (index - 1) * 28
		label(aboutCard, "RowLabel_" .. index, def.titleText, 24, ry, 140, 22, 11, P.Muted, false)
		V2.reg.aboutValues[def.key] = label(aboutCard, "RowValue_" .. index, def.value, 190, ry, 166, 22, 11, P.Text, true, RIGHT)
		if index < #aboutRows then
			divider(aboutCard, "RowLine_" .. index, 24, ry + 24, 332, 0.95)
		end
	end
	V2.keybinds.subscribe(function()
		if V2.reg.aboutValues.shortcut then
			V2.reg.aboutValues.shortcut.Text = V2.keybinds.keyText(V2.keybinds.get("open"))
		end
	end)
	makeButton(aboutCard, 90, 404, 200, 42, "Close XTRAA", "danger", function()
		destroy()
	end, "Button_closeApp")
	label(aboutCard, "AboutHint", "Run the script again in Xeno to reopen XTRAA.", 40, 456, 300, 16, 10, P.Muted, false, CENTER)
end

-- ============================================================================
-- Settings page (configuration and session details)
-- ============================================================================
do
	local _, body = createStandardPage("settings", "Settings", "Save or reset preferences and check the executor environment.", "sliders", "OTHER")
	-- Settings scrolls vertically so the Sound Effects section has its own space below the existing cards.
	local scroll = new("ScrollingFrame", body, {
		Name = "SettingsScroll",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(PAGE_W, BODY_H),
		CanvasSize = UDim2.fromOffset(0, 860),
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = theme.AccentSoft,
		ScrollBarImageTransparency = 0.35,
		Active = true,
		ScrollingEnabled = true,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		ClipsDescendants = true,
	})
	body = scroll

	local configCard = makeCard(body, "Card_Configuration", 0, 0, 516, 214, "Configuration", "save")
	V2.reg.saveStatusLabel = label(configCard, "SaveStatus", "All changes saved.", 16, 42, 484, 16, 10, P.Green, false)
	makeButton(configCard, 16, 68, 236, 40, "Save Settings", "primary", function()
		saveSettings(false)
	end, "Button_save", "save")
	makeButton(configCard, 264, 68, 236, 40, "Reset Settings", "danger", function()
		resetSettings()
	end, "Button_reset")
	makeButton(configCard, 16, 116, 236, 36, "Copy Config", "secondary", function()
		V2.copyToClipboard(serializeState(), "Config")
	end, "Button_copyConfig")
	makeButton(configCard, 264, 116, 236, 36, "Copy Session Info", "secondary", function()
		V2.copyToClipboard(V2.sessionSummaryText(), "Session info")
	end, "Button_copySession")
	local infoText = label(configCard, "Info", "Save writes " .. CONFIG.ConfigFile .. " in the Xeno workspace folder when writefile is available. Without file access, settings last for this session only.", 16, 160, 484, 42, 10, P.Muted, false)
	infoText.TextWrapped = true

	local keysCard = makeCard(body, "Card_Keybinds", 0, 224, 516, 262, "Controls & API", "info")
	local keyRows = {
		{ key = V2.keybinds.keyText(V2.keybinds.get("open")), value = "Show or hide the window" },
		{ key = "Header drag", value = "Move the window" },
		{ key = "- button", value = "Collapse into the floating bar" },
		{ key = "Floating bar", value = "Click to restore, drag to move" },
		{ key = "Square button", value = "Maximize or restore the window" },
		{ key = "x button", value = "Close XTRAA and stop all visuals" },
		{ key = "Console API", value = "getgenv().XTRAA" },
	}
	for index, def in ipairs(keyRows) do
		local ry = 41 + (index - 1) * 31
		local tile = frame(keysCard, "KeyRow_" .. index, 12, ry, 492, 28, P.Row, 9)
		addStroke(tile, P.Border, 0.92)
		local keyNameLabel = label(tile, "Key", def.key, 12, 5, 160, 18, 10, P.Text, true)
		if index == 1 then
			V2.reg.settingsBindKey = keyNameLabel
		end
		label(tile, "Value", def.value, 180, 5, 300, 18, 10, P.Subtext, false, RIGHT)
	end
	V2.keybinds.subscribe(function()
		if V2.reg.settingsBindKey then
			V2.reg.settingsBindKey.Text = V2.keybinds.keyText(V2.keybinds.get("open"))
		end
	end)

	local sessionCard = makeCard(body, "Card_Session", 528, 0, 380, 486, "Session", "info")
	local sessionRows = {
		{ key = "apis", titleText = "Executor APIs" },
		{ key = "parent", titleText = "GUI Parent" },
		{ key = "config", titleText = "Config File" },
		{ key = "saveMode", titleText = "Save Mode" },
		{ key = "loadTime", titleText = "Loading Time" },
		{ key = "api", titleText = "Console API" },
	}
	for index, def in ipairs(sessionRows) do
		local ry = 46 + (index - 1) * 44
		local tile = frame(sessionCard, "SessionRow_" .. def.key, 14, ry, 352, 40, P.Row, 9)
		addStroke(tile, P.Border, 0.94)
		label(tile, "Title", def.titleText, 12, 11, 110, 18, 11, P.Subtext, false)
		local sessionValue = label(tile, "Value", "--", 126, 11, 214, 18, 11, P.Text, true, RIGHT)
		sessionValue.TextTruncate = Enum.TextTruncate.AtEnd
		V2.sessionValues[def.key] = sessionValue
	end
	divider(sessionCard, "Div1", 16, 322, 348, 0.93)
	local sessionText = label(sessionCard, "SessionText", "This list shows what the executor exposes right now. Re-run the script after switching executors to refresh it.", 16, 336, 348, 70, 10, P.Muted, false)
	sessionText.TextWrapped = true
	label(sessionCard, "Build", CONFIG.Name .. " " .. CONFIG.Tag .. "  \u{2022}  " .. CONFIG.Edition .. "  \u{2022}  v" .. CONFIG.Version, 16, 442, 348, 16, 10, P.Faint, false, CENTER)

	-- Sound Effects: master switch, volume, per-sound toggles with preview buttons.
	local soundCard = makeCard(body, "Card_SoundEffects", 0, 496, 908, 352, "Sound Effects", "speaker")
	addToggleRow(soundCard, "soundEnabled", 44, "Master Sound", "Play interface sounds", 448)
	frame(soundCard, "DividerV", 460, 42, 1, 40, P.Border, 0, 0.9)
	label(soundCard, "VolumeLabel", "Volume", 476, 44, 140, 15, 12, P.Text, true)
	label(soundCard, "VolumeDesc", "Sound level for every effect", 476, 59, 156, 14, 10, P.Muted, false)

	local volumeControl = { Value = state.soundVolume, Min = 0, Max = 100, Step = 5 }
	local volHolder = frame(soundCard, "SoundVolume", 640, 46, 184, 30, P.Field, 9)
	addStroke(volHolder, P.Border, 0.9)
	volHolder.Active = true
	local volTrack = frame(volHolder, "Track", 16, 13, 152, 4, P.TrackOff, 2)
	addStroke(volTrack, P.Border, 0.94)
	local volFill = frame(volHolder, "Fill", 16, 13, 0, 4, P.White, 2)
	bindAccent(volFill, "BackgroundColor3")
	local volKnob = frame(volHolder, "Knob", 16, 8, 14, 14, P.Knob, 7)
	addStroke(volKnob, P.Silver, 0.3, 1)
	local volValueBox = frame(soundCard, "SoundVolumeValue", 836, 46, 56, 30, P.Field, 9)
	addStroke(volValueBox, P.Border, 0.88)
	local volValueLabel = label(volValueBox, "Value", tostring(state.soundVolume) .. "%", 0, 0, 56, 30, 11, P.Text, true, CENTER)
	volumeControl.Fill = volFill
	volumeControl.Knob = volKnob
	volumeControl.Label = volValueLabel

	function volumeControl:Refresh()
		local fraction = math.clamp((self.Value - self.Min) / (self.Max - self.Min), 0, 1)
		self.Fill.Size = UDim2.fromOffset(fraction * 152, 4)
		self.Knob.Position = UDim2.fromOffset(16 + fraction * 152 - 7, 8)
		self.Label.Text = tostring(self.Value) .. "%"
	end

	function volumeControl:Set(newValue, silent)
		local steps = math.floor((newValue - self.Min) / self.Step + 0.5)
		local snapped = math.clamp(self.Min + steps * self.Step, self.Min, self.Max)
		if self.Value == snapped then
			return
		end
		self.Value = snapped
		self:Refresh()
		if not silent and self.OnChanged then
			self.OnChanged(snapped)
		end
	end

	volumeControl.OnChanged = function(value)
		setState("soundVolume", value)
	end
	volumeControl:Refresh()
	V2.reg.steppersByKey.soundVolume = volumeControl

	local volumeDragging = false
	local volumeInput = nil
	local function volumeFromPointer(pointerX)
		local absX = volHolder.AbsolutePosition.X
		local sizeX = volHolder.AbsoluteSize.X
		if sizeX <= 0 then
			return
		end
		local designX = ((pointerX - absX) / sizeX) * 184
		local fraction = math.clamp((designX - 16) / 152, 0, 1)
		volumeControl:Set(fraction * 100)
	end
	volHolder.InputBegan:Connect(function(input)
		if destroyed then
			return
		end
		local inputType = input.UserInputType
		if inputType ~= Enum.UserInputType.MouseButton1 and inputType ~= Enum.UserInputType.Touch then
			return
		end
		volumeDragging = true
		volumeInput = input
		volumeFromPointer(input.Position.X)
	end)
	track(UserInputService.InputChanged:Connect(function(input)
		if destroyed or not volumeDragging or not volumeInput then
			return
		end
		local sameInput = input == volumeInput
		local mouseDrag = volumeInput.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseMovement
		if sameInput or mouseDrag then
			volumeFromPointer(input.Position.X)
		end
	end))
	track(UserInputService.InputEnded:Connect(function(input)
		if not volumeDragging or not volumeInput then
			return
		end
		local endsDrag = input == volumeInput
		if not endsDrag and volumeInput.UserInputType == Enum.UserInputType.MouseButton1 then
			endsDrag = input.UserInputType == Enum.UserInputType.MouseButton1
		end
		if endsDrag then
			volumeDragging = false
			volumeInput = nil
			if V2.sounds then
				V2.sounds.play("click", { preview = true })
			end
		end
	end))

	divider(soundCard, "Div1", 16, 86, 876, 0.93)

	for index, def in ipairs(V2.sounds.defs) do
		local col = (index - 1) % 3
		local row = math.floor((index - 1) / 3)
		local rowFrame = frame(soundCard, "SoundRow_" .. def.key, 16 + col * 296, 96 + row * 38, 284, 32, P.Row, 9)
		addStroke(rowFrame, P.Border, 0.94)
		local nameLabel = label(rowFrame, "Name", def.title, 10, 0, 146, 32, 11, P.Text, true)
		nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
		makeButton(rowFrame, 162, 4, 54, 24, "Play", "secondary", function()
			if V2.sounds then
				V2.sounds.play(def.key, { preview = true })
			end
		end, "Button_preview_" .. def.key, false)
		V2.reg.togglesByKey[def.stateKey] = makeToggle(rowFrame, 230, 4, state[def.stateKey] == true, function(value)
			setState(def.stateKey, value)
		end, "Toggle_" .. def.stateKey)
	end

	divider(soundCard, "Div2", 16, 292, 876, 0.93)
	makeButton(soundCard, 16, 302, 200, 34, "Restore Default Sounds", "secondary", function()
		state.soundEnabled = true
		local masterToggle = V2.reg.togglesByKey.soundEnabled
		if masterToggle then
			masterToggle:Set(true, true)
		end
		for _, def in ipairs(V2.sounds.defs) do
			state[def.stateKey] = true
			local toggle = V2.reg.togglesByKey[def.stateKey]
			if toggle then
				toggle:Set(true, true)
			end
		end
		state.soundVolume = 60
		volumeControl:Set(60, true)
		markDirty()
		refreshSaveStatus()
		if loaded then
			notify("Sounds restored to defaults.", theme.Accent2, "save")
		end
	end, "Button_resetSounds", "save")
	label(soundCard, "SoundHint", "Built-in Roblox sounds. Play previews any sound; sound settings save with your configuration.", 232, 311, 660, 16, 10, P.Muted, false)
end

-- ============================================================================
-- Notifications page: history, counts and Clear All for the Notification Center
-- ============================================================================
do
	local _, body = createStandardPage("notifications", "Notifications", "Every alert from this session: updates, saves, warnings and errors.", "bell", "OTHER")
	local center = V2.notifyCenter
	local renderHistory

	-- Left: summary card with counts, Clear All and sound notes.
	local summaryCard = makeCard(body, "Card_NotifySummary", 0, 0, 272, 486, "Notification Center", "bell")
	summaryCard.ClipsDescendants = true
	local halo = frame(summaryCard, "HeroGlow", 126, 30, 210, 210, P.White, 105, 0.93)
	bindAccent2(halo, "BackgroundColor3")
	local heroBadge = frame(summaryCard, "HeroBadge", 16, 46, 58, 58, P.Tile, 18, 0.05)
	addStroke(heroBadge, P.Border, 0.7, 1.2)
	local _, heroIcon = makeIcon(heroBadge, "bell", 15, 15, 28, P.Ice, "HeroIcon")
	bindIcon(heroIcon, true)
	local totalLabel = label(summaryCard, "TotalCount", "0", 86, 40, 170, 42, 30, P.Text, true)
	totalLabel.Font = FONT_BLACK
	label(summaryCard, "TotalHint", "Alerts this session", 88, 82, 170, 16, 10, P.Muted, false)

	local statDefs = {
		{ kind = "success", title = "Success" },
		{ kind = "warning", title = "Warnings" },
		{ kind = "error", title = "Errors" },
		{ kind = "update", title = "Updates" },
	}
	local statValues = {}
	for index, def in ipairs(statDefs) do
		local col = (index - 1) % 2
		local row = math.floor((index - 1) / 2)
		local tile = frame(summaryCard, "Stat_" .. def.kind, 16 + col * 124, 122 + row * 50, 116, 42, P.Row, 10)
		addStroke(tile, P.Border, 0.93)
		frame(tile, "Dot", 10, 17, 8, 8, center.kindColor(def.kind), 4)
		label(tile, "Title", def.title, 24, 4, 84, 14, 9, P.Muted, false)
		statValues[def.kind] = label(tile, "Value", "0", 24, 17, 84, 20, 14, P.Text, true)
	end

	makeButton(summaryCard, 16, 234, 240, 38, "Clear All Notifications", "danger", function()
		if destroyed then
			return
		end
		center.clear()
		V2.alert("info", "Notifications cleared", "The notification history is empty.", { record = false, sound = false })
		if V2.logEvent then
			V2.logEvent("Notifications cleared", "change")
		end
	end, "Button_clearNotifications")

	divider(summaryCard, "SoundDiv", 16, 286, 240, 0.9)
	label(summaryCard, "SoundTitle", "Alert Sounds", 16, 296, 240, 16, 10, P.Text, true)
	local soundText = label(summaryCard, "SoundText", "Pop-ups use the Notification sound. Error alerts use the Error sound, and saved alerts use the Save sound. Change or mute them in Settings \u{203A} Sound Effects.", 16, 316, 240, 82, 10, P.Muted, false)
	soundText.TextWrapped = true
	local noteText = label(summaryCard, "NoteText", "History keeps the newest 60 alerts. Clear All removes the list and closes open pop-ups.", 16, 414, 240, 54, 9, P.Faint, false)
	noteText.TextWrapped = true

	-- Right: filter chips, count and the history list.
	local historyCard = makeCard(body, "Card_NotificationHistory", 284, 0, 624, 486, "History", "clock")
	local countLabel = label(historyCard, "HistoryCount", "0 alerts", 624 - 16 - 180, 12, 180, 16, 9, P.Muted, false, RIGHT)
	local filter = "all"
	makeSegmented(historyCard, 16, 42, 592, 30, {
		{ value = "all", label = "All" },
		{ value = "success", label = "Success" },
		{ value = "warning", label = "Warning" },
		{ value = "error", label = "Error" },
		{ value = "update", label = "Update" },
		{ value = "saved", label = "Saved" },
		{ value = "info", label = "Notice" },
	}, "all", function(value)
		filter = value
		renderHistory()
	end, 9, "Segmented_notifyFilter")

	local list = new("ScrollingFrame", historyCard, {
		Name = "NotifyList",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 82),
		Size = UDim2.fromOffset(600, 392),
		CanvasSize = UDim2.fromOffset(0, 0),
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = theme.AccentSoft,
		ScrollBarImageTransparency = 0.4,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollingEnabled = true,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		ClipsDescendants = true,
		Active = true,
		Selectable = false,
	})
	table.insert(themeRefreshers, function()
		list.ScrollBarImageColor3 = theme.AccentSoft
	end)
	local emptyTitle = label(historyCard, "NotifyEmptyTitle", "No notifications yet", 40, 226, 544, 24, 14, P.Subtext, true, CENTER)
	local emptyHint = label(historyCard, "NotifyEmptyHint", "Alerts appear here the moment they pop up.", 40, 252, 544, 18, 10, P.Muted, false, CENTER)

	renderHistory = function()
		if destroyed then
			return
		end
		for _, child in ipairs(list:GetChildren()) do
			child:Destroy()
		end
		local counts = center.counts()
		totalLabel.Text = tostring(counts.total)
		for _, def in ipairs(statDefs) do
			statValues[def.kind].Text = tostring(counts[def.kind] or 0)
		end
		local shown, rowIndex = 0, 0
		for _, entry in ipairs(center.entries) do
			if filter == "all" or entry.kind == filter then
				shown = shown + 1
				rowIndex = rowIndex + 1
				local info = center.kindInfo(entry.kind)
				local color = center.kindColor(entry.kind)
				local row = frame(list, "NotifyRow_" .. tostring(rowIndex), 4, (rowIndex - 1) * 62, 590, 56, P.Row, 10)
				addStroke(row, P.Border, 0.94)
				local badge = frame(row, "Badge", 12, 15, 26, 26, color, 13, 0.82)
				addStroke(badge, color, 0.5, 1)
				makeIcon(badge, info.icon, 7, 7, 12, color)
				local headlineLabel = label(row, "Headline", entry.title or entry.message, 46, entry.title and 9 or 18, 400, 16, 11, P.Text, true)
				headlineLabel.TextTruncate = Enum.TextTruncate.AtEnd
				if entry.title then
					local detailLabel = label(row, "Detail", entry.message, 46, 26, 400, 15, 10, P.Subtext, false)
					detailLabel.TextTruncate = Enum.TextTruncate.AtEnd
				end
				label(row, "Kind", info.label, 456, 9, 122, 15, 9, color, true, RIGHT)
				label(row, "Time", entry.stamp or "", 456, 28, 122, 14, 9, P.Faint, false, RIGHT)
			end
		end
		list.CanvasSize = UDim2.fromOffset(0, rowIndex * 62)
		list.CanvasPosition = Vector2.new(0, 0)
		if rowIndex == 0 then
			if counts.total == 0 then
				emptyTitle.Text = "No notifications yet"
				emptyHint.Text = "Alerts appear here the moment they pop up."
			else
				emptyTitle.Text = "Nothing in this filter"
				emptyHint.Text = "Choose All to see every notification again."
			end
			emptyTitle.Visible = true
			emptyHint.Visible = true
		else
			emptyTitle.Visible = false
			emptyHint.Visible = false
		end
		if filter == "all" then
			countLabel.Text = tostring(counts.total) .. (counts.total == 1 and " alert" or " alerts")
		else
			countLabel.Text = tostring(shown) .. " of " .. tostring(counts.total)
		end
	end

	center.subscribe(renderHistory)
	table.insert(themeRefreshers, renderHistory)
	renderHistory()
end

-- ============================================================================
-- Configuration Manager page: create, rename, save, load, duplicate, export, import
-- ============================================================================
do
	local _, body = createStandardPage("configs", "Configuration Manager", "Named setups for your settings and keybinds. XTRAA only writes its own files.", "folder", "OTHER")
	local cfg = V2.configs
	local renderConfigs, openEditor, closeEditor, confirmEditor

	-- Left column: active configuration and storage notes.
	local activeCard = makeCard(body, "Card_ActiveConfig", 0, 0, 280, 200, "Active Configuration", "folder")
	activeCard.ClipsDescendants = true
	local activeGlow = frame(activeCard, "Glow", 150, -60, 210, 210, P.White, 105, 0.93)
	bindAccent2(activeGlow, "BackgroundColor3")
	local activePill = frame(activeCard, "ActivePill", 16, 44, 62, 20, P.White, 10, 0.12, 2)
	bindAccent(activePill, "BackgroundColor3")
	addStroke(activePill, P.White, 0.72, 1)
	label(activePill, "Text", "ACTIVE", 0, 0, 62, 20, 8, P.White, true, CENTER)
	local activeName = label(activeCard, "ActiveName", "--", 16, 70, 248, 28, 17, P.Text, true)
	activeName.TextTruncate = Enum.TextTruncate.AtEnd
	local activeMeta = label(activeCard, "ActiveMeta", "Updated --", 16, 100, 248, 14, 9, P.Muted, false)
	local activeCount = label(activeCard, "ActiveCount", "0 configurations", 16, 116, 248, 14, 9, P.Faint, false)
	makeButton(activeCard, 16, 144, 248, 38, "New Configuration", "primary", function()
		openEditor("create")
	end, "Button_newConfig")

	local storageCard = makeCard(body, "Card_ConfigStorage", 0, 210, 280, 276, "How It Works", "info")
	local storageFile = label(storageCard, "StorageFile", "File: XTRAA_Configs.cfg", 16, 42, 248, 14, 10, P.Text, true)
	local storageNote = label(storageCard, "StorageNote", "", 16, 60, 248, 30, 9, P.Muted, false)
	storageNote.TextWrapped = true
	local infoLines = {
		"Each configuration stores your interface preferences, themes, feature settings and keybinds.",
		"Load applies a configuration at once. Save stores your current settings in that configuration.",
		"Export writes XTRAA_Export_<name>.cfg and copies the text. Import accepts an exported file or exported text.",
	}
	for index, text in ipairs(infoLines) do
		local line = label(storageCard, "InfoLine_" .. index, text, 16, 96 + (index - 1) * 40, 248, 38, 9, P.Subtext, false)
		line.TextWrapped = true
	end
	local trustText = label(storageCard, "TrustText", "XTRAA only writes XTRAA.cfg, XTRAA_Configs.cfg, XTRAA_ErrorLog.txt and XTRAA_Export_* files. It never touches other files.", 16, 218, 248, 46, 9, P.Faint, false)
	trustText.TextWrapped = true

	-- Right: the configuration list with an inline editor bar above it.
	local listCard = makeCard(body, "Card_ConfigList", 292, 0, 616, 486, "Configurations", "save")
	local listCount = label(listCard, "ListCount", "", 356, 12, 160, 16, 9, P.Muted, false, RIGHT)
	V2.makeSmallButton(listCard, 532, 8, 68, 24, "Import", "secondary", function()
		openEditor("import")
	end, "Button_importConfig")

	local editorMode, editorTarget = nil, nil
	local editor = frame(listCard, "ConfigEditor", 12, 40, 592, 64, P.Tile, 12, 0.2)
	editor.Visible = false
	addStroke(editor, P.Border, 0.86, 1)
	local editorTitle = label(editor, "EditorTitle", "", 12, 7, 320, 14, 9, P.Subtext, true)
	local editorInput = new("TextBox", editor, {
		Name = "EditorInput",
		Text = "",
		PlaceholderText = "Configuration name",
		Font = FONT_BOLD,
		TextSize = 11,
		TextColor3 = P.Text,
		PlaceholderColor3 = P.Faint,
		ClearTextOnFocus = false,
		MultiLine = false,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextWrapped = false,
		BackgroundColor3 = P.Field,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 24),
		Size = UDim2.fromOffset(400, 30),
		Active = true,
	})
	addCorner(editorInput, 8)
	addStroke(editorInput, P.Border, 0.86, 1)
	local editorHint = label(editor, "EditorHint", "", 12, 58, 410, 14, 9, P.Muted, false)
	local editorOk = V2.makeSmallButton(editor, 424, 24, 72, 30, "Create", "primary", function()
		confirmEditor()
	end, "Button_editorConfirm")
	V2.makeSmallButton(editor, 504, 24, 76, 30, "Cancel", "secondary", function()
		closeEditor()
	end, "Button_editorCancel")

	local listScroll = new("ScrollingFrame", listCard, {
		Name = "ConfigList",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 112),
		Size = UDim2.fromOffset(592, 362),
		CanvasSize = UDim2.fromOffset(0, 0),
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = theme.AccentSoft,
		ScrollBarImageTransparency = 0.4,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollingEnabled = true,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		ClipsDescendants = true,
		Active = true,
		Selectable = false,
	})
	table.insert(themeRefreshers, function()
		listScroll.ScrollBarImageColor3 = theme.AccentSoft
	end)

	local function applyEditorLayout()
		local importMode = editorMode == "import"
		local editorHeight = importMode and 96 or 64
		editor.Size = UDim2.fromOffset(592, editorHeight)
		editorInput.Size = UDim2.fromOffset(400, importMode and 54 or 30)
		editorInput.TextYAlignment = importMode and Enum.TextYAlignment.Top or Enum.TextYAlignment.Center
		editorInput.TextWrapped = importMode
		editorHint.Position = UDim2.fromOffset(12, importMode and 80 or 58)
		editor.Visible = editorMode ~= nil
		local top = editor.Visible and (40 + editorHeight + 8) or 40
		listScroll.Position = UDim2.fromOffset(12, top)
		listScroll.Size = UDim2.fromOffset(592, 486 - top - 12)
	end

	local function setEditorHint(text, bad)
		editorHint.Text = text
		editorHint.TextColor3 = bad and P.RoseText or P.Muted
	end

	closeEditor = function()
		editorMode = nil
		editorTarget = nil
		editorInput.Text = ""
		setEditorHint("", false)
		applyEditorLayout()
	end

	openEditor = function(mode, target)
		if destroyed then
			return
		end
		editorMode = mode
		editorTarget = target or nil
		editorInput.Text = ""
		editorInput.MultiLine = mode == "import"
		if mode == "create" then
			editorTitle.Text = "New configuration name"
			editorInput.PlaceholderText = "My Configuration"
			editorInput.Text = cfg.uniqueName("My Configuration")
			editorOk.Text = "Create"
			setEditorHint("Letters, numbers, spaces, dashes and dots (up to 24 characters).", false)
		elseif mode == "rename" then
			editorTitle.Text = "Rename \"" .. tostring(target) .. "\""
			editorInput.PlaceholderText = "Configuration name"
			editorInput.Text = tostring(target or "")
			editorOk.Text = "Rename"
			setEditorHint("Letters, numbers, spaces, dashes and dots (up to 24 characters).", false)
		elseif mode == "import" then
			editorTitle.Text = "Import a configuration"
			editorInput.PlaceholderText = "Paste exported configuration text here..."
			editorOk.Text = "Import"
			setEditorHint("Paste export text or the contents of an XTRAA_Export file. Nothing else is imported.", false)
		end
		applyEditorLayout()
		pcall(function()
			editorInput:CaptureFocus()
		end)
	end

	confirmEditor = function()
		if destroyed or editorMode == nil then
			return
		end
		local text = tostring(editorInput.Text or "")
		if editorMode == "create" then
			local ok, result = cfg.new(text)
			if ok then
				closeEditor()
				if V2.logEvent then
					V2.logEvent("Created configuration " .. result, "change")
				end
				V2.alert("success", "Configuration created", "'" .. result .. "' was created from your current settings.")
			elseif result == "empty" then
				setEditorHint("Enter a name for the configuration.", true)
			else
				setEditorHint("That name is already in use. Pick another name.", true)
			end
		elseif editorMode == "rename" then
			local target = editorTarget
			local ok, result = cfg.rename(target, text)
			if ok and result == target then
				-- Same name: nothing changed, so no toast and no log entry.
				closeEditor()
			elseif ok then
				closeEditor()
				if V2.logEvent then
					V2.logEvent("Renamed configuration to " .. result, "change")
				end
				V2.alert("success", "Configuration renamed", "The configuration is now called '" .. result .. "'.")
			elseif result == "empty" then
				setEditorHint("Enter a new name for the configuration.", true)
			elseif result == "exists" then
				setEditorHint("Another configuration already uses that name.", true)
			else
				setEditorHint("That configuration no longer exists.", true)
			end
		elseif editorMode == "import" then
			local ok, result = cfg.importText(text)
			if ok then
				closeEditor()
				if V2.logEvent then
					V2.logEvent("Imported configuration " .. result, "change")
				end
				V2.alert("success", "Configuration imported", "'" .. result .. "' was added. Use Load to apply it.")
			else
				setEditorHint("That text is not an XTRAA configuration. Paste a full exported file or export text.", true)
				V2.alert("warning", "Import failed", "That text is not an XTRAA configuration. Paste a full exported file or export text.")
				if V2.errorLog then
					V2.errorLog.add({ level = "warning", category = "Configs", title = "A configuration import was rejected", detail = "The pasted text has no recognised XTRAA settings.", hint = "Paste the full text of an XTRAA_Export file, including its setting lines, then try again." })
				end
			end
		end
	end

	local function loadConfig(name)
		local ok, result = cfg.load(name)
		if ok then
			if V2.logEvent then
				V2.logEvent("Loaded configuration " .. result, "change")
			end
			V2.alert("success", "Configuration loaded", "'" .. result .. "' is now active.")
		end
	end

	local function saveConfig(name)
		local ok, result = cfg.save(name)
		if ok then
			if V2.logEvent then
				V2.logEvent("Saved configuration " .. result, "change")
			end
			V2.alert("saved", "Configuration saved", "Your current settings are stored in '" .. result .. "'.")
		end
	end

	local function duplicateConfig(name)
		local ok, result = cfg.duplicate(name)
		if ok then
			if V2.logEvent then
				V2.logEvent("Duplicated configuration " .. name, "change")
			end
			V2.alert("success", "Configuration duplicated", "Created '" .. result .. "' from '" .. name .. "'.")
		end
	end

	local function exportConfig(name)
		local ok, fileName, wrote, copied = cfg.export(name)
		if not ok then
			return
		end
		local message
		if wrote and copied then
			message = "Saved to " .. fileName .. " and copied to the clipboard."
		elseif wrote then
			message = "Saved to " .. fileName .. ". Clipboard is not available in this executor."
		elseif copied then
			message = "Copied to the clipboard. No file access, so no file was written."
		else
			message = "Export failed: this executor has no file access and no clipboard."
		end
		if wrote or copied then
			V2.alert("saved", "Configuration exported", message)
		else
			V2.alert("warning", "Export failed", message)
			if V2.errorLog then
				V2.errorLog.add({ level = "warning", category = "Configs", title = "A configuration could not be exported", detail = "writefile and setclipboard are both unavailable.", hint = "Your executor blocks file and clipboard access. Copy the configuration with Copy Config in Settings instead." })
			end
		end
	end

	local function deleteConfig(name)
		local ok, switched = cfg.delete(name)
		if ok then
			if V2.logEvent then
				V2.logEvent("Deleted configuration " .. name, "change")
			end
			local message = "'" .. name .. "' was removed."
			if switched then
				message = message .. " '" .. switched .. "' is now active."
			end
			V2.alert("success", "Configuration deleted", message)
		elseif switched == "last" then
			V2.alert("warning", "Cannot delete the last configuration", "Keep at least one configuration so your settings always have a home.")
		end
	end

	renderConfigs = function()
		if destroyed then
			return
		end
		for _, child in ipairs(listScroll:GetChildren()) do
			child:Destroy()
		end
		local info = cfg.info()
		local profiles = cfg.list()
		local activeNameNow = cfg.activeName()
		local activeProfile = cfg.get(activeNameNow)
		activeName.Text = tostring(activeNameNow or "--")
		activeMeta.Text = "Updated " .. tostring(activeProfile and activeProfile.updated or "--")
		activeCount.Text = tostring(#profiles) .. (#profiles == 1 and " configuration" or " configurations")
		if info.hasFiles then
			storageFile.Text = "File: " .. info.fileName
			storageNote.Text = info.fileOk and "Stored in the Xeno workspace folder. Export files are written there too." or "The file could not be written. Changes stay for this session."
		else
			storageFile.Text = "Session only (no file access)"
			storageNote.Text = "This executor has no writefile. Configurations last until the game closes."
		end
		listCount.Text = tostring(#profiles) .. " saved"
		for index, profile in ipairs(profiles) do
			local isActive = profile.name == activeNameNow
			local row = frame(listScroll, "ConfigRow_" .. tostring(index), 0, (index - 1) * 98, 592, 88, P.Row, 12)
			addStroke(row, isActive and theme.Accent or P.Border, isActive and 0.4 or 0.93, 1)
			if isActive then
				frame(row, "ActiveStrip", 0, 12, 3, 64, theme.Accent, 1.5, 0, 2)
			end
			local nameLabel = label(row, "Name", profile.name, 14, 8, 250, 20, 13, P.Text, true)
			nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
			if isActive then
				local activeBadge = frame(row, "ActiveBadge", 388, 10, 56, 18, theme.Accent, 9, 0.12, 2)
				addStroke(activeBadge, P.White, 0.72, 1)
				label(activeBadge, "Text", "ACTIVE", 0, 0, 56, 18, 8, P.White, true, CENTER)
			end
			local createdLabel = label(row, "Created", "Created " .. tostring(profile.created or "--"), 14, 32, 240, 13, 9, P.Muted, false)
			createdLabel.TextTruncate = Enum.TextTruncate.AtEnd
			local updatedLabel = label(row, "Updated", "Updated " .. tostring(profile.updated or "--"), 14, 47, 240, 13, 9, P.Muted, false)
			updatedLabel.TextTruncate = Enum.TextTruncate.AtEnd
			label(row, "SettingCount", tostring(cfg.settingCount(profile.name)) .. " settings", 14, 63, 240, 13, 9, P.Faint, false)

			V2.makeSmallButton(row, 452, 7, 62, 22, "Load", "primary", function()
				loadConfig(profile.name)
			end, "Button_loadConfig_" .. tostring(index))
			V2.makeSmallButton(row, 520, 7, 62, 22, "Save", "secondary", function()
				saveConfig(profile.name)
			end, "Button_saveConfig_" .. tostring(index))
			V2.makeSmallButton(row, 452, 33, 62, 22, "Rename", "secondary", function()
				openEditor("rename", profile.name)
			end, "Button_renameConfig_" .. tostring(index))
			V2.makeSmallButton(row, 520, 33, 62, 22, "Duplicate", "secondary", function()
				duplicateConfig(profile.name)
			end, "Button_duplicateConfig_" .. tostring(index))
			V2.makeSmallButton(row, 452, 59, 62, 22, "Export", "secondary", function()
				exportConfig(profile.name)
			end, "Button_exportConfig_" .. tostring(index))
			V2.makeSmallButton(row, 520, 59, 62, 22, "Delete", "danger", function()
				deleteConfig(profile.name)
			end, "Button_deleteConfig_" .. tostring(index))
		end
		listScroll.CanvasSize = UDim2.fromOffset(0, #profiles * 98)
	end

	cfg.subscribe(renderConfigs)
	-- Rows take the theme accent directly, so a theme change rebuilds them with the new colour.
	table.insert(themeRefreshers, renderConfigs)
	applyEditorLayout()
	renderConfigs()
end

-- ============================================================================
-- Keybind Manager page: window shortcuts (left) and page shortcuts (right)
-- ============================================================================
do
	local _, body = createStandardPage("keybinds", "Keybind Manager", "Choose your own keys for the window and for every page. Conflicting keys are blocked.", "keyboard", "OTHER")
	local kb = V2.keybinds
	local rowSets = {}
	local refreshRows, toggleCapture, flashRow
	local statusLabel
	local flashToken = 0
	local flashing = false
	local flashAction = nil

	-- Left: the four window shortcuts with descriptions.
	local windowCard = makeCard(body, "Card_WindowShortcuts", 0, 0, 320, 486, "Window Shortcuts", "keyboard")
	local windowSub = label(windowCard, "WindowSub", "Press Change Key, then press the key you want. Esc cancels the capture; Backspace or Delete clears the shortcut.", 16, 38, 288, 30, 9, P.Muted, false)
	windowSub.TextWrapped = true

	for index, def in ipairs(kb.defs) do
		local tile = frame(windowCard, "KeybindRow_" .. def.id, 12, 72 + (index - 1) * 78, 296, 70, P.Row, 11)
		addStroke(tile, P.Border, 0.93)
		label(tile, "Title", def.title, 12, 8, 158, 16, 11, P.Text, true)
		local descLabel = label(tile, "Desc", def.desc, 12, 24, 154, 28, 9, P.Muted, false)
		descLabel.TextWrapped = true
		descLabel.TextTruncate = Enum.TextTruncate.AtEnd
		local chip = frame(tile, "KeyChip", 178, 8, 106, 24, P.Field, 8)
		local chipStroke = addStroke(chip, P.Border, 0.86, 1)
		local chipLabel = label(chip, "Key", "Not set", 2, 0, 102, 24, 10, P.Text, true, CENTER)
		chipLabel.TextTruncate = Enum.TextTruncate.AtEnd
		local button = V2.makeSmallButton(tile, 178, 38, 106, 24, "Change Key", "secondary", function()
			toggleCapture(def.id)
		end, "Button_bind_" .. def.id)
		rowSets[def.id] = { chip = chip, chipStroke = chipStroke, chipLabel = chipLabel, button = button }
	end

	divider(windowCard, "WindowDiv", 16, 388, 288, 0.9)
	makeButton(windowCard, 16, 398, 288, 36, "Reset Shortcut Defaults", "danger", function()
		if destroyed then
			return
		end
		kb.reset()
	end, "Button_resetKeybinds")
	local windowHint = label(windowCard, "WindowHint", "Open GUI keeps the classic Right Shift show / hide toggle by default. Each change saves to XTRAA.cfg at once.", 16, 440, 288, 32, 9, P.Faint, false, CENTER)
	windowHint.TextWrapped = true

	-- Right: one row per page.
	local pageCard = makeCard(body, "Card_PageShortcuts", 332, 0, 576, 486, "Page Shortcuts", "grid")
	label(pageCard, "PageSub", "Open any page from the keyboard. No page shortcut is set by default.", 16, 37, 350, 14, 9, P.Muted, false)
	statusLabel = label(pageCard, "CaptureStatus", "", 372, 33, 188, 20, 9, P.Text, true, RIGHT)
	statusLabel.TextTruncate = Enum.TextTruncate.AtEnd
	local navScroll = new("ScrollingFrame", pageCard, {
		Name = "PageShortcutList",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 58),
		Size = UDim2.fromOffset(552, 416),
		CanvasSize = UDim2.fromOffset(0, 0),
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = theme.AccentSoft,
		ScrollBarImageTransparency = 0.4,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollingEnabled = true,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		ClipsDescendants = true,
		Active = true,
		Selectable = false,
	})
	table.insert(themeRefreshers, function()
		navScroll.ScrollBarImageColor3 = theme.AccentSoft
	end)
	local navIndex = 0
	for _, action in ipairs(kb.actions()) do
		if action.group == "nav" then
			navIndex = navIndex + 1
			local row = frame(navScroll, "PageBindRow_" .. action.page, 0, (navIndex - 1) * 50, 540, 44, P.Row, 10)
			addStroke(row, P.Border, 0.93)
			local marker = frame(row, "Marker", 13, 16, 12, 12, P.White, 3, 0.85, 1)
			marker.Rotation = 45
			bindAccent2(marker, "BackgroundColor3")
			local titleLabel = label(row, "Title", action.title, 36, 0, 280, 44, 11, P.Text, true)
			titleLabel.TextTruncate = Enum.TextTruncate.AtEnd
			local chip = frame(row, "KeyChip", 326, 10, 106, 24, P.Field, 8)
			local chipStroke = addStroke(chip, P.Border, 0.86, 1)
			local chipLabel = label(chip, "Key", "Not set", 2, 0, 102, 24, 10, P.Text, true, CENTER)
			chipLabel.TextTruncate = Enum.TextTruncate.AtEnd
			local button = V2.makeSmallButton(row, 440, 10, 90, 24, "Change Key", "secondary", function()
				toggleCapture(action.id)
			end, "Button_pageBind_" .. action.page)
			rowSets[action.id] = { chip = chip, chipStroke = chipStroke, chipLabel = chipLabel, button = button }
		end
	end
	navScroll.CanvasSize = UDim2.fromOffset(0, navIndex * 50)

	toggleCapture = function(actionId)
		if destroyed then
			return
		end
		local capture = kb.capture
		if capture and capture.action == actionId then
			kb.cancelCapture()
		else
			kb.beginCapture(actionId)
		end
	end

	refreshRows = function()
		if destroyed then
			return
		end
		local capture = kb.capture
		for actionId, row in pairs(rowSets) do
			local keyName = kb.get(actionId)
			local capturing = capture ~= nil and capture.action == actionId
			row.chipLabel.Text = capturing and "Press a key..." or kb.keyText(keyName)
			row.chipLabel.TextColor3 = capturing and P.White or (keyName and P.Text or P.Faint)
			row.chipStroke.Color = capturing and P.White or P.Border
			row.chipStroke.Transparency = capturing and 0.25 or 0.86
			row.chip.BackgroundColor3 = capturing and P.TileHover or P.Field
			row.button.Text = capturing and "Cancel" or "Change Key"
		end
		if capture then
			flashing = false
			flashAction = nil
			statusLabel.Text = "Listening: " .. kb.titleFor(capture.action)
			statusLabel.TextColor3 = P.Ice
		elseif flashing then
			-- Keep the green confirmation on the changed row until its timer ends.
			if flashAction and rowSets[flashAction] then
				local row = rowSets[flashAction]
				row.chip.BackgroundColor3 = Color3.fromRGB(26, 54, 46)
				row.chipStroke.Color = P.Green
				row.chipStroke.Transparency = 0.35
			end
		else
			statusLabel.Text = ""
			statusLabel.TextColor3 = P.Muted
		end
	end

	flashRow = function(row, actionId, text)
		flashing = true
		flashAction = actionId
		flashToken = flashToken + 1
		local token = flashToken
		statusLabel.Text = text
		statusLabel.TextColor3 = P.Green
		if row then
			row.chip.BackgroundColor3 = Color3.fromRGB(26, 54, 46)
			row.chipStroke.Color = P.Green
			row.chipStroke.Transparency = 0.35
		end
		task.delay(1.6, function()
			if destroyed or flashToken ~= token then
				return
			end
			flashing = false
			flashAction = nil
			refreshRows()
		end)
	end

	kb.onCapture = refreshRows
	kb.subscribe(function(event)
		if destroyed or event == nil then
			return
		end
		if event.type == "assign" then
			refreshRows()
			local row = rowSets[event.action]
			if row then
				row.chipLabel.Text = kb.keyText(event.key)
				row.chipLabel.TextColor3 = P.Text
			end
			flashRow(row, event.action, "Saved: " .. kb.titleFor(event.action) .. " = " .. kb.keyText(event.key))
		elseif event.type == "clear" then
			refreshRows()
			local row = rowSets[event.action]
			if row then
				row.chipLabel.Text = kb.keyText(kb.get(event.action))
				row.chipLabel.TextColor3 = P.Faint
			end
			flashRow(row, event.action, "Saved: " .. kb.titleFor(event.action) .. " cleared")
		elseif event.type == "reset" then
			refreshRows()
			flashRow(rowSets["open"], "open", "Defaults restored")
		else
			refreshRows()
		end
	end)
	refreshRows()
end

-- ============================================================================
-- Error Logs page: errors and warnings in plain words, with search and export
-- ============================================================================
do
	local _, body = createStandardPage("errors", "Error Logs", "Errors and warnings in plain words, with details you can copy or save.", "alert", "OTHER")
	local log = V2.errorLog
	local renderErrors, copyReport, exportLogs, clearLogs
	local filter, query = "all", ""

	-- Toolbar: search box, severity filter and three actions.
	local toolbar = makeCard(body, "Card_ErrorToolbar", 0, 0, 908, 62, nil)
	makeIcon(toolbar, "search", 16, 22, 16, P.Faint, "SearchIcon")
	local searchBox = new("TextBox", toolbar, {
		Name = "ErrorSearch",
		Text = "",
		PlaceholderText = "Search logs: title, text, category...",
		Font = FONT_REGULAR,
		TextSize = 11,
		TextColor3 = P.Text,
		PlaceholderColor3 = P.Faint,
		ClearTextOnFocus = false,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		BackgroundColor3 = P.Field,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(40, 16),
		Size = UDim2.fromOffset(286, 30),
		Active = true,
	})
	addCorner(searchBox, 9)
	addStroke(searchBox, P.Border, 0.86, 1)
	makeSegmented(toolbar, 338, 17, 194, 28, {
		{ value = "all", label = "All" },
		{ value = "errors", label = "Errors" },
		{ value = "warnings", label = "Warnings" },
	}, "all", function(value)
		filter = value
		renderErrors()
	end, 9, "Segmented_errorFilter")
	V2.makeSmallButton(toolbar, 546, 15, 110, 32, "Copy Report", "secondary", function()
		copyReport()
	end, "Button_copyErrors")
	V2.makeSmallButton(toolbar, 664, 15, 110, 32, "Export Logs", "secondary", function()
		exportLogs()
	end, "Button_exportErrors")
	V2.makeSmallButton(toolbar, 782, 15, 110, 32, "Clear Logs", "danger", function()
		clearLogs()
	end, "Button_clearErrors")

	-- List: newest first, each row in plain words with Copy.
	local listCard = makeCard(body, "Card_ErrorLogs", 0, 72, 908, 414, "Log History", "alert")
	local orderLabel = label(listCard, "OrderLabel", "Newest first", 590, 13, 90, 16, 9, P.Faint, false, RIGHT)
	local countPill = frame(listCard, "CountPill", 692, 10, 200, 20, P.Tile, 10, 0.2, 2)
	addStroke(countPill, P.Border, 0.86, 1)
	local countLabel = label(countPill, "CountText", "0 entries", 0, 0, 200, 20, 9, P.Subtext, true, CENTER)
	local scroll = new("ScrollingFrame", listCard, {
		Name = "ErrorList",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 40),
		Size = UDim2.fromOffset(884, 362),
		CanvasSize = UDim2.fromOffset(0, 0),
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = theme.AccentSoft,
		ScrollBarImageTransparency = 0.4,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollingEnabled = true,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		ClipsDescendants = true,
		Active = true,
		Selectable = false,
	})
	table.insert(themeRefreshers, function()
		scroll.ScrollBarImageColor3 = theme.AccentSoft
	end)
	local emptyTitle = label(listCard, "ErrorEmptyTitle", "No errors or warnings", 40, 180, 828, 24, 14, P.Subtext, true, CENTER)
	local emptyHint = label(listCard, "ErrorEmptyHint", "XTRAA has not logged any problems this session.", 40, 206, 828, 18, 10, P.Muted, false, CENTER)

	local function matches(entry, needle)
		if filter == "errors" and entry.level ~= "error" then
			return false
		end
		if filter == "warnings" and entry.level ~= "warning" then
			return false
		end
		if needle == "" then
			return true
		end
		local haystack = string.lower(tostring(entry.title or "") .. " " .. tostring(entry.detail or "") .. " " .. tostring(entry.hint or "") .. " " .. tostring(entry.category or "") .. " " .. tostring(entry.level or ""))
		return string.find(haystack, needle, 1, true) ~= nil
	end

	renderErrors = function()
		if destroyed then
			return
		end
		for _, child in ipairs(scroll:GetChildren()) do
			child:Destroy()
		end
		local needle = string.lower(string.match(tostring(query or ""), "^%s*(.-)%s*$") or "")
		local errors, warnings = log.counts()
		local shown, rowIndex = 0, 0
		for _, entry in ipairs(log.entries) do
			if matches(entry, needle) then
				shown = shown + 1
				rowIndex = rowIndex + 1
				local isWarning = entry.level == "warning"
				local color = isWarning and P.Amber or P.Red
				local levelText = isWarning and "WARNING" or "ERROR"
				if entry.count and entry.count > 1 then
					levelText = levelText .. "  x" .. tostring(entry.count)
				end
				local row = frame(scroll, "LogRow_" .. tostring(rowIndex), 0, (rowIndex - 1) * 82, 872, 74, P.Row, 10)
				addStroke(row, P.Border, 0.93)
				frame(row, "SeverityBar", 0, 10, 3, 54, color, 1.5, 0, 2)
				local badge = frame(row, "SeverityBadge", 12, 10, 26, 26, color, 13, 0.82, 2)
				addStroke(badge, color, 0.5, 1)
				makeIcon(badge, "alert", 7, 7, 12, color)
				label(row, "Level", levelText, 48, 8, 82, 14, 9, color, true)
				local categoryPill = frame(row, "CategoryPill", 132, 7, 110, 17, P.Tile, 8, 0.15, 2)
				addStroke(categoryPill, P.Border, 0.88, 1)
				local categoryLabel = label(categoryPill, "Category", entry.category, 2, 0, 106, 17, 8, P.Subtext, true, CENTER)
				categoryLabel.TextTruncate = Enum.TextTruncate.AtEnd
				local titleLabel = label(row, "Title", entry.title, 48, 25, 596, 15, 11, P.Text, true)
				titleLabel.TextTruncate = Enum.TextTruncate.AtEnd
				local detailText = entry.detail ~= "" and ("Details: " .. entry.detail) or ""
				local detailLabel = label(row, "Detail", detailText, 48, 40, 596, 13, 9, P.Subtext, false)
				detailLabel.TextTruncate = Enum.TextTruncate.AtEnd
				local hintLabel = label(row, "Hint", entry.hint, 48, 54, 596, 13, 9, P.Muted, false)
				hintLabel.TextTruncate = Enum.TextTruncate.AtEnd
				V2.makeSmallButton(row, 790, 9, 68, 22, "Copy", "secondary", function()
					V2.copyToClipboard(log.entryText(entry), "Log entry")
				end, "Button_copyLog_" .. tostring(rowIndex))
				label(row, "Time", entry.stamp or "", 660, 46, 198, 14, 9, P.Faint, false, RIGHT)
			end
		end
		scroll.CanvasSize = UDim2.fromOffset(0, rowIndex * 82)
		scroll.CanvasPosition = Vector2.new(0, 0)
		if rowIndex == 0 then
			if #log.entries == 0 then
				emptyTitle.Text = "No errors or warnings"
				emptyHint.Text = "XTRAA has not logged any problems this session."
			else
				emptyTitle.Text = "No matching logs"
				emptyHint.Text = "Try another search or choose All."
			end
			emptyTitle.Visible = true
			emptyHint.Visible = true
		else
			emptyTitle.Visible = false
			emptyHint.Visible = false
		end
		if shown == #log.entries then
			countLabel.Text = tostring(#log.entries) .. (#log.entries == 1 and " entry  \u{2022}  " or " entries  \u{2022}  ") .. tostring(errors) .. " errors, " .. tostring(warnings) .. " warnings"
		else
			countLabel.Text = tostring(shown) .. " of " .. tostring(#log.entries) .. " entries shown"
		end
	end

	copyReport = function()
		if destroyed then
			return
		end
		if #log.entries == 0 then
			V2.alert("warning", "Nothing to copy", "The error log is empty.")
			return
		end
		V2.copyToClipboard(log.reportText(), "Error report")
	end

	exportLogs = function()
		if destroyed then
			return
		end
		if #log.entries == 0 then
			V2.alert("warning", "Nothing to export", "The error log is empty.")
			return
		end
		local wrote, copied, fileName = log.export()
		local message
		if wrote and copied then
			message = "Saved to " .. fileName .. " and copied to the clipboard."
		elseif wrote then
			message = "Saved to " .. fileName .. "."
		elseif copied then
			message = "Copied to the clipboard. No file access, so no file was written."
		else
			message = "Export failed: this executor has no file access and no clipboard."
		end
		if wrote or copied then
			V2.alert("saved", "Error log exported", message)
		else
			V2.alert("warning", "Export failed", message)
		end
	end

	clearLogs = function()
		if destroyed then
			return
		end
		if #log.entries == 0 then
			V2.alert("info", "The log is already empty", "There is nothing to clear.", { record = false, sound = false })
			return
		end
		log.clear()
		if V2.logEvent then
			V2.logEvent("Error logs cleared", "change")
		end
		V2.alert("info", "Error logs cleared", "The error and warning list is empty.", { record = false, sound = false })
	end

	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		if destroyed then
			return
		end
		query = tostring(searchBox.Text or "")
		renderErrors()
	end)
	log.subscribe(renderErrors)
	table.insert(themeRefreshers, renderErrors)
	renderErrors()
end

-- ============================================================================
-- Hitbox Editor page: presets, sizes, colors, player selection and live preview
-- ============================================================================
do
	local _, body = createStandardPage("hitbox", "Hitbox Editor", "Edit player hitboxes in your own test session with presets, colors and a live preview.", "cube", "VISUALS")
	local hb = V2.hitbox
	local refreshPreview, renderPlayers

	local function studText(value)
		value = tonumber(value) or 0
		if math.abs(value - math.floor(value + 0.5)) < 0.01 then
			return tostring(math.floor(value + 0.5))
		end
		return string.format("%.1f", value)
	end
	local function sizeFormat(value)
		return studText(value) .. " studs"
	end
	local function percentFormat(value)
		return tostring(value) .. "%"
	end
	local function pixelFormat(value)
		return tostring(value) .. " px"
	end

	-- Toolbar: server authorization status, Check Server, Apply and Reset Defaults.
	local toolbar = makeCard(body, "Card_HitboxServer", 0, 0, 908, 62, nil)
	local statusDot = frame(toolbar, "StatusDot", 16, 26, 10, 10, P.Amber, 5)
	local serverTitle = label(toolbar, "ServerTitle", "Hitbox Server: Not Connected", 34, 8, 420, 18, 12, P.Text, true)
	local serverDetail = label(toolbar, "ServerDetail", "", 34, 26, 424, 30, 9, P.Muted, false)
	serverDetail.TextWrapped = true
	local applyLabel = label(toolbar, "ApplyLabel", "Apply Hitboxes", 470, 10, 180, 16, 11, P.Text, true)
	local applyDesc = label(toolbar, "ApplyDesc", "Edited hitbox on selected players", 470, 27, 186, 24, 9, P.Muted, false)
	applyDesc.TextWrapped = true
	local applyToggle = makeToggle(toolbar, 660, 15, false, function(value)
		if destroyed then
			return
		end
		hb.onApplyToggle(value)
	end, "Toggle_hitboxApply")
	V2.hitbox.setApplyToggle(applyToggle)
	V2.makeSmallButton(toolbar, 722, 15, 78, 32, "Check Server", "secondary", function()
		if destroyed then
			return
		end
		local ok = hb.refresh()
		if ok then
			V2.alert("success", "Hitbox server connected", tostring(hb.note or "Authorized") .. ". Hitbox changes are applied by the server.")
			if V2.logEvent then
				V2.logEvent("Hitbox server connected", "ok")
			end
		else
			V2.alert("warning", "Hitbox server locked", tostring(hb.reason or "The hitbox service is not available in this place."))
		end
	end, "Button_hitboxRetry")
	V2.makeSmallButton(toolbar, 806, 15, 86, 32, "Reset Defaults", "danger", function()
		if destroyed then
			return
		end
		hb.resetAll()
	end, "Button_hitboxReset")

	-- Left: sizes, transparency, outline and reset.
	local settingsCard = makeCard(body, "Card_HitboxSettings", 0, 70, 300, 416, "Hitbox Settings", "cube")
	label(settingsCard, "Label_hitboxVisual", "Show Hitbox Overlay", 16, 40, 205, 16, 12, P.Text, true)
	label(settingsCard, "Desc_hitboxVisual", "Enable hitbox visualization on screen", 16, 56, 205, 14, 9, P.Muted, false)
	V2.reg.togglesByKey.hitboxVisual = makeToggle(settingsCard, 234, 42, state.hitboxVisual, function(value)
		setState("hitboxVisual", value)
	end, "Toggle_hitboxVisual")
	divider(settingsCard, "Div1", 16, 80, 268, 0.9)

	local sizeRows = {
		{ key = "hitboxWidth", titleText = "Width", desc = "Left to right, in studs", y = 90 },
		{ key = "hitboxHeight", titleText = "Height", desc = "Bottom to top, in studs", y = 130 },
		{ key = "hitboxDepth", titleText = "Depth", desc = "Front to back, in studs", y = 170 },
	}
	for _, row in ipairs(sizeRows) do
		label(settingsCard, "Label_" .. row.key, row.titleText, 16, row.y, 104, 15, 11, P.Text, true)
		local descLabel = label(settingsCard, "Desc_" .. row.key, row.desc, 16, row.y + 16, 104, 22, 9, P.Muted, false)
		descLabel.TextWrapped = true
		V2.reg.steppersByKey[row.key] = makeStepper(settingsCard, 126, row.y + 2, 158, 30, {
			min = HITBOX_LIMITS.min,
			max = HITBOX_LIMITS.max,
			step = HITBOX_LIMITS.step,
			value = state[row.key],
			format = sizeFormat,
			onChange = function(value)
				setState(row.key, value)
			end,
			name = "Stepper_" .. row.key,
		})
	end
	divider(settingsCard, "Div2", 16, 212, 268, 0.9)

	label(settingsCard, "Label_hitboxTransparency", "Transparency", 16, 220, 104, 15, 11, P.Text, true)
	local transDesc = label(settingsCard, "Desc_hitboxTransparency", "0% solid fill, 90% nearly clear", 16, 236, 104, 24, 9, P.Muted, false)
	transDesc.TextWrapped = true
	V2.reg.steppersByKey.hitboxTransparency = makeStepper(settingsCard, 126, 222, 158, 30, {
		min = 0,
		max = 90,
		step = 10,
		value = state.hitboxTransparency,
		format = percentFormat,
		onChange = function(value)
			setState("hitboxTransparency", value)
		end,
		name = "Stepper_hitboxTransparency",
	})
	divider(settingsCard, "Div3", 16, 264, 268, 0.9)

	label(settingsCard, "Label_hitboxOutline", "Outline", 16, 272, 205, 15, 12, P.Text, true)
	label(settingsCard, "Desc_hitboxOutline", "Bright edge around the adjusted hitbox", 16, 288, 205, 14, 9, P.Muted, false)
	V2.reg.togglesByKey.hitboxOutline = makeToggle(settingsCard, 234, 274, state.hitboxOutline, function(value)
		setState("hitboxOutline", value)
	end, "Toggle_hitboxOutline")
	label(settingsCard, "Label_hitboxOutlineWidth", "Outline Width", 16, 310, 104, 15, 11, P.Text, true)
	label(settingsCard, "Desc_hitboxOutlineWidth", "In pixels", 16, 326, 104, 13, 9, P.Muted, false)
	V2.reg.steppersByKey.hitboxOutlineWidth = makeStepper(settingsCard, 126, 312, 158, 30, {
		min = 1,
		max = 4,
		step = 1,
		value = state.hitboxOutlineWidth,
		format = pixelFormat,
		onChange = function(value)
			setState("hitboxOutlineWidth", value)
		end,
		name = "Stepper_hitboxOutlineWidth",
	})
	makeButton(settingsCard, 16, 356, 268, 36, "Reset to Default Settings", "danger", function()
		if destroyed then
			return
		end
		hb.resetAll()
	end, "Button_hitboxResetDefaults")
	label(settingsCard, "Hint", "Sizes use 0.5 stud steps.", 16, 398, 268, 12, 9, P.Faint, false, CENTER)

	-- Middle: colors, presets and the three boundary switches.
	local styleCard = makeCard(body, "Card_HitboxAppearance", 308, 70, 288, 416, "Colors & Presets", "palette")
	label(styleCard, "ColorLabel", "Hitbox Color", 16, 40, 200, 15, 11, P.Text, true)
	label(styleCard, "ColorDesc", "Fill and edge color of the adjusted hitbox", 16, 55, 256, 12, 9, P.Muted, false)
	V2.reg.swatchesByKey.hitboxColor = makeSwatches(styleCard, 16, 72, state.hitboxColor, function(value)
		setState("hitboxColor", value)
	end, "Swatches_hitboxColor")
	local colorBar = frame(styleCard, "HitboxColorBar", 16, 104, 256, 28, hexColor(state.hitboxColor), 8)
	addStroke(colorBar, P.Border, 0.85)
	label(colorBar, "BarTag", "HITBOX COLOR", 10, 0, 140, 28, 8, P.Dark, true)
	local colorHex = label(colorBar, "Hex", "#" .. tostring(state.hitboxColor), 150, 0, 96, 28, 10, P.Dark, true, RIGHT)
	label(styleCard, "OutlineColorLabel", "Outline Color", 16, 140, 200, 15, 11, P.Text, true)
	label(styleCard, "OutlineColorDesc", "Edge color when the outline is on", 16, 155, 256, 12, 9, P.Muted, false)
	V2.reg.swatchesByKey.hitboxOutlineColor = makeSwatches(styleCard, 16, 172, state.hitboxOutlineColor, function(value)
		setState("hitboxOutlineColor", value)
	end, "Swatches_hitboxOutlineColor")
	divider(styleCard, "Div1", 16, 204, 256, 0.9)

	label(styleCard, "PresetLabel", "Presets", 16, 212, 100, 15, 11, P.Text, true)
	label(styleCard, "PresetHint", "Tap to fill the sizes", 116, 214, 156, 13, 9, P.Muted, false, RIGHT)
	V2.reg.segmentsByKey.hitboxPreset = makeSegmented(styleCard, 16, 232, 256, 30, {
		{ value = "Default", label = "Default" },
		{ value = "Small", label = "Small" },
		{ value = "Medium", label = "Medium" },
		{ value = "Large", label = "Large" },
		{ value = "Custom", label = "Custom" },
	}, state.hitboxPreset, function(value)
		setState("hitboxPreset", value)
	end, 9, "Segmented_hitboxPreset")
	local presetDims = label(styleCard, "PresetDims", "", 16, 268, 256, 15, 10, P.Subtext, true, CENTER)
	divider(styleCard, "Div2", 16, 290, 256, 0.9)

	local boundaryRows = {
		{ key = "hitboxShowNames", titleText = "Display Player Names", desc = "Name beside each hitbox", y = 298, toggleY = 300 },
		{ key = "hitboxShowOriginal", titleText = "Original Boundaries", desc = "Outline of the real character parts", y = 332, toggleY = 334 },
		{ key = "hitboxShowAdjusted", titleText = "Adjusted Boundaries", desc = "Outline of the edited hitbox size", y = 366, toggleY = 368 },
	}
	for _, row in ipairs(boundaryRows) do
		label(styleCard, "Label_" .. row.key, row.titleText, 16, row.y, 200, 15, 11, P.Text, true)
		label(styleCard, "Desc_" .. row.key, row.desc, 16, row.y + 16, 200, 12, 9, P.Muted, false)
		V2.reg.togglesByKey[row.key] = makeToggle(styleCard, 222, row.toggleY, state[row.key], function(value)
			setState(row.key, value)
		end, "Toggle_" .. row.key)
	end

	-- Right: live preview stage, dimension readout and the player list.
	local previewCard = makeCard(body, "Card_HitboxPreview", 604, 70, 304, 416, "Live Preview", "eye")
	local stage = frame(previewCard, "PreviewStage", 16, 42, 272, 156, P.Dark, 12)
	addStroke(stage, P.Border, 0.9)
	stage.ClipsDescendants = true
	new("UIGradient", stage, {
		Color = colorPair(Color3.fromRGB(16, 22, 40), Color3.fromRGB(8, 10, 19)),
		Rotation = 90,
	})
	frame(stage, "GridV", 136, 0, 1, 156, P.Border, 0, 0.95)
	frame(stage, "GridH", 0, 78, 272, 1, P.Border, 0, 0.95)
	local depthTag = label(stage, "PreviewDepthTag", "DEPTH 2", 8, 6, 100, 12, 8, P.Faint, true)
	local sizeTag = label(stage, "PreviewSizeTag", "W 4  H 6", 160, 6, 104, 12, 8, P.Faint, true, RIGHT)
	local bodyColor = Color3.fromRGB(70, 84, 116)
	local previewBody = frame(stage, "PreviewBody", 0, 0, 20, 30, bodyColor, 4)
	local previewHead = frame(stage, "PreviewHead", 0, 0, 11, 11, bodyColor, 6)
	local previewOriginal = frame(stage, "PreviewOriginal", 0, 0, 40, 60, P.White, 4, 1)
	local originalStroke = addStroke(previewOriginal, P.Silver, 0.35, 1.4)
	local previewDepth = frame(stage, "PreviewDepth", 0, 0, 20, 30, hexColor(state.hitboxColor), 4, 0.8)
	local previewAdjusted = frame(stage, "PreviewAdjusted", 0, 0, 20, 30, hexColor(state.hitboxColor), 4, 0.6)
	local adjustedStroke = addStroke(previewAdjusted, hexColor(state.hitboxOutlineColor), 0.05, state.hitboxOutlineWidth or 2)
	V2.reg.hitboxPreview = {
		stage = stage,
		body = previewBody,
		head = previewHead,
		original = previewOriginal,
		originalStroke = originalStroke,
		depth = previewDepth,
		adjusted = previewAdjusted,
		adjustedStroke = adjustedStroke,
		depthTag = depthTag,
		sizeTag = sizeTag,
	}
	local previewDims = label(previewCard, "PreviewDims", "", 16, 204, 272, 15, 10, P.Subtext, true, CENTER)
	divider(previewCard, "Div1", 16, 224, 272, 0.9)

	label(previewCard, "PlayersTitle", "Players", 16, 232, 76, 15, 11, P.Text, true)
	local playerCount = label(previewCard, "HitboxPlayerCount", "Locked", 92, 234, 108, 13, 9, P.Muted, false)
	V2.makeSmallButton(previewCard, 204, 230, 38, 22, "All", "secondary", function()
		if destroyed then
			return
		end
		hb.setAll(true)
	end, "Button_hitboxSelectAll")
	V2.makeSmallButton(previewCard, 246, 230, 42, 22, "None", "secondary", function()
		if destroyed then
			return
		end
		hb.setAll(false)
	end, "Button_hitboxSelectNone")
	local playerList = new("ScrollingFrame", previewCard, {
		Name = "HitboxPlayerList",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 258),
		Size = UDim2.fromOffset(280, 128),
		CanvasSize = UDim2.fromOffset(0, 0),
		ScrollBarThickness = 3,
		ScrollBarImageColor3 = theme.AccentSoft,
		ScrollBarImageTransparency = 0.4,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollingEnabled = true,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		ClipsDescendants = true,
		Active = true,
		Selectable = false,
	})
	table.insert(themeRefreshers, function()
		playerList.ScrollBarImageColor3 = theme.AccentSoft
	end)
	local emptyTitle = label(previewCard, "HitboxPlayerEmpty", "Server locked", 24, 300, 256, 16, 11, P.Subtext, true, CENTER)
	local emptyHint = label(previewCard, "HitboxPlayerEmptyHint", "", 24, 318, 256, 36, 9, P.Muted, false, CENTER)
	emptyHint.TextWrapped = true
	label(previewCard, "PreviewHint", "Original edges are thin; adjusted edges use your color.", 16, 394, 272, 14, 9, P.Faint, false, CENTER)

	-- Live preview: the stage follows size, color, transparency, outline and switches.
	refreshPreview = function()
		local preview = V2.reg.hitboxPreview
		if not preview then
			return
		end
		local width = math.max(tonumber(state.hitboxWidth) or 4, 0.5)
		local height = math.max(tonumber(state.hitboxHeight) or 6, 0.5)
		local depth = math.max(tonumber(state.hitboxDepth) or 2, 0.5)
		local scale = math.min(170 / math.max(width, 4), 112 / math.max(height, 5.5), 15)
		scale = math.max(scale, 4)
		local cx, cy = 136, 80
		local bodyW, bodyH = 2.0 * scale, 3.0 * scale
		preview.body.Size = UDim2.fromOffset(bodyW, bodyH)
		preview.body.Position = UDim2.fromOffset(cx - bodyW / 2, cy - bodyH / 2)
		local headSize = 1.1 * scale
		preview.head.Size = UDim2.fromOffset(headSize, headSize)
		preview.head.Position = UDim2.fromOffset(cx - headSize / 2, cy - bodyH / 2 - headSize + 0.15 * scale)
		preview.original.Size = UDim2.fromOffset(4 * scale, 6 * scale)
		preview.original.Position = UDim2.fromOffset(cx - 2 * scale, cy - 3 * scale)
		preview.original.Visible = state.hitboxShowOriginal == true
		local fillColor = hexColor(state.hitboxColor)
		local fillTransparency = math.clamp((tonumber(state.hitboxTransparency) or 0) / 100, 0, 0.9)
		local boxW, boxH = width * scale, height * scale
		local offset = math.clamp(depth * scale * 0.45, 2, 22)
		preview.depth.Size = UDim2.fromOffset(boxW, boxH)
		preview.depth.Position = UDim2.fromOffset(cx - boxW / 2 + offset, cy - boxH / 2 - offset * 0.72)
		preview.depth.BackgroundColor3 = fillColor
		preview.depth.BackgroundTransparency = math.min(0.96, fillTransparency + 0.28)
		preview.depth.Visible = state.hitboxShowAdjusted == true
		preview.adjusted.Size = UDim2.fromOffset(boxW, boxH)
		preview.adjusted.Position = UDim2.fromOffset(cx - boxW / 2, cy - boxH / 2)
		preview.adjusted.BackgroundColor3 = fillColor
		preview.adjusted.BackgroundTransparency = fillTransparency
		preview.adjusted.Visible = state.hitboxShowAdjusted == true
		preview.adjustedStroke.Color = hexColor(state.hitboxOutlineColor)
		preview.adjustedStroke.Thickness = tonumber(state.hitboxOutlineWidth) or 2
		preview.adjustedStroke.Transparency = state.hitboxOutline and 0.05 or 1
		preview.depthTag.Text = "DEPTH " .. studText(depth)
		preview.sizeTag.Text = "W " .. studText(width) .. "  H " .. studText(height)
	end

	-- Player list: rebuilt only when the server list or a selection changes.
	local playerRows = {}
	local lastPlayerSignature = nil
	renderPlayers = function()
		if destroyed then
			return
		end
		local list = hb.players or {}
		local signature = hb.authorized and "on" or "off"
		if not hb.authorized then
			signature = signature .. "|" .. tostring(hb.reason or "")
		else
			for _, entry in ipairs(list) do
				signature = signature .. "|" .. tostring(entry.userId) .. (entry.selected and "s" or "-") .. (entry.modified and "m" or "-") .. (entry.hasCharacter and "c" or "-")
			end
		end
		if signature == lastPlayerSignature then
			-- Same list: snap the row switches back to the server value (a refused request).
			for _, row in pairs(playerRows) do
				row.toggle:Set(row.selected == true, true)
			end
			return
		end
		lastPlayerSignature = signature
		for _, row in pairs(playerRows) do
			pcall(function()
				row.row:Destroy()
			end)
		end
		playerRows = {}
		if not hb.authorized then
			playerList.CanvasSize = UDim2.fromOffset(0, 0)
			playerCount.Text = "Locked"
			emptyTitle.Text = hb.connected and "Server locked" or "Server not connected"
			if hb.connected then
				emptyHint.Text = tostring(hb.reason or "This session is not authorized.") .. " Hitbox changes stay locked."
			else
				emptyHint.Text = "Add XTRAA_Hitbox.server.luau (Script) to ServerScriptService of your own experience, then press Check Server."
			end
			emptyTitle.Visible = true
			emptyHint.Visible = true
			return
		end
		local index = 0
		for _, entry in ipairs(list) do
			local userId = tonumber(entry.userId) or 0
			index = index + 1
			local row = frame(playerList, "HbPlayerRow_" .. tostring(userId), 0, (index - 1) * 46, 272, 42, P.Row, 9)
			addStroke(row, P.Border, 0.93)
			local toggle = makeToggle(row, 6, 11, entry.selected == true, function(value)
				if destroyed then
					return
				end
				hb.setSelected(userId, value)
			end, "Toggle_hbPlayer_" .. tostring(userId))
			local nameLabel = label(row, "Name", tostring(entry.displayName or entry.name or ("Player " .. tostring(userId))), 58, 5, 150, 15, 11, P.Text, true)
			nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
			local modified = entry.modified == true
			local statusText = "Not modified"
			if modified then
				statusText = "Modified hitbox"
			elseif entry.selected == true then
				statusText = entry.hasCharacter and "Selected - waiting for apply" or "Selected - no character yet"
			elseif entry.hasCharacter ~= true then
				statusText = "No character yet"
			end
			label(row, "Status", statusText, 58, 21, 160, 12, 9, modified and P.Green or P.Muted, false)
			if modified then
				local tag = frame(row, "ModifiedTag", 204, 11, 62, 18, P.Green, 9, 0.84)
				label(tag, "Tag", "MODIFIED", 0, 0, 62, 18, 8, P.White, true, CENTER)
			end
			playerRows[userId] = { row = row, toggle = toggle, selected = entry.selected == true }
		end
		playerList.CanvasSize = UDim2.fromOffset(0, index * 46)
		playerCount.Text = string.format("%d %s", index, index == 1 and "player" or "players")
		if index == 0 then
			emptyTitle.Text = "No players found"
			emptyHint.Text = "Players in this session appear here. Join with a test player to select them."
			emptyTitle.Visible = true
			emptyHint.Visible = true
		else
			emptyTitle.Visible = false
			emptyHint.Visible = false
		end
	end

	local function refreshServerBanner()
		local authorized = hb.authorized
		statusDot.BackgroundColor3 = authorized and P.Green or (hb.connected and P.Red or P.Amber)
		if authorized then
			serverTitle.Text = "Hitbox Server: Authorized"
			serverTitle.TextColor3 = P.Text
			local count = #(hb.players or {})
			serverDetail.Text = string.format("%s. %d %s in this session. The server applies the edited hitbox to selected players.",
				hb.note ~= "" and hb.note or "Authorized", count, count == 1 and "player" or "players")
		elseif hb.connected then
			serverTitle.Text = "Hitbox Server: Locked"
			serverTitle.TextColor3 = P.RoseText
			serverDetail.Text = tostring(hb.reason or "This session is not authorized.") .. " Hitbox changes stay locked."
		else
			serverTitle.Text = "Hitbox Server: Not Connected"
			serverTitle.TextColor3 = P.Text
			serverDetail.Text = "Add XTRAA_Hitbox.server.luau (Script) to ServerScriptService of your own experience, then press Check Server."
		end
		applyLabel.TextColor3 = authorized and P.Text or P.Muted
		applyDesc.TextColor3 = authorized and P.Muted or P.Faint
		if hb.applyToggle then
			hb.applyToggle:Set(authorized and hb.state.enabled == true, true)
		end
	end

	local function refreshHitboxUi()
		if destroyed then
			return
		end
		refreshServerBanner()
		colorBar.BackgroundColor3 = hexColor(state.hitboxColor)
		colorHex.Text = "#" .. tostring(state.hitboxColor)
		local dimsText = studText(state.hitboxWidth) .. " x " .. studText(state.hitboxHeight) .. " x " .. studText(state.hitboxDepth) .. " studs"
		presetDims.Text = dimsText
		previewDims.Text = dimsText .. "  \u{2022}  " .. tostring(state.hitboxPreset) .. " preset"
		refreshPreview()
		renderPlayers()
	end

	hb.subscribe(refreshHitboxUi)
	table.insert(themeRefreshers, refreshHitboxUi)
	refreshHitboxUi()
end

V2.build.advance("pages")

-- ============================================================================
-- Update History window ("What's New")
-- A modal over the whole client window, built from CONFIG.UpdateHistory.
-- ============================================================================
do
	local renderWindow = SHELL.body.Parent
	local PANEL_W, PANEL_H = 884, 618
	local CENTER_OPEN = UDim2.fromScale(0.5, 0.5)
	local CENTER_START = UDim2.new(0.5, 0, 0.5, 24)
	local CARD_X, CARD_W = 34, 806
	local CARD_TEXT_X, CARD_TEXT_W = 34, 756
	local LINE_H, CHARS_PER_LINE = 15, 112
	local MONTHS = { "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December" }

	local overlay = frame(renderWindow, "ChangelogOverlay", 0, 0, W, H, P.Black, 0, 1, 60)
	overlay.Size = UDim2.fromScale(1, 1)  -- fills the window in normal and maximized mode
	overlay.Visible = false
	overlay.Active = true

	-- Click on the dim area to close the window.
	local dim = new("TextButton", overlay, {
		Name = "ChangelogDim",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Active = true,
		BorderSizePixel = 0,
		BackgroundColor3 = P.Black,
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromScale(1, 1),
		ZIndex = 1,
	})

	local panel = frame(overlay, "ChangelogPanel", 0, 0, PANEL_W, PANEL_H, P.WindowBottom, 20, 0, 2)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = CENTER_OPEN
	panel.Active = true
	panel.ClipsDescendants = true
	new("UIGradient", panel, {
		Color = colorPair(P.CardTop, P.WindowBottom),
		Rotation = 90,
	})
	addStroke(panel, P.Ice, 0.6, 1.3)
	frame(panel, "GlowWarm", -150, -170, 380, 380, P.Crimson, 190, 0.93)
	frame(panel, "GlowIcy", PANEL_W - 230, -200, 440, 440, P.IceDeep, 220, 0.94)
	local panelScale = new("UIScale", panel, { Scale = 1 })

	-- Header: badge, title, subtitle, subtle snowflakes, current version pill and close button.
	local headBadge = frame(panel, "HeadBadge", 22, 22, 40, 40, P.Tile, 12)
	local badgeGradient = new("UIGradient", headBadge, {
		Color = colorPair(theme.Accent, theme.AccentDark),
		Rotation = 40,
	})
	table.insert(accentGradients, { gradient = badgeGradient, kind = "dark" })
	bindAccent(addStroke(headBadge, P.Border, 0.6, 1.2), "Color")
	makeIcon(headBadge, "spark", 10, 10, 20, P.White)

	local heading = label(panel, "Title", "What's New", 74, 12, 320, 32, 24, P.White, true)
	heading.Font = FONT_BLACK
	addGradient(heading, "duo", 0)
	label(panel, "Subtitle", "Update history  \u{2022}  " .. CONFIG.Name .. " " .. CONFIG.Tag .. "  \u{2022}  " .. CONFIG.Edition, 76, 45, 420, 16, 11, P.Muted, false)

	makeIcon(panel, "snowflake", 544, 14, 22, Color3.fromRGB(120, 162, 200), "ChangelogFlakeA")
	makeIcon(panel, "snowflake", 590, 46, 12, Color3.fromRGB(96, 128, 160), "ChangelogFlakeB")
	makeIcon(panel, "snowflake", 516, 50, 9, Color3.fromRGB(96, 128, 160), "ChangelogFlakeC")

	local versionPill = frame(panel, "CurrentVersion", PANEL_W - 244, 25, 180, 32, P.Tile, 16, 0.2)
	addStroke(versionPill, P.Border, 0.84)
	bindAccent(frame(versionPill, "Dot", 12, 12, 8, 8, P.White, 4), "BackgroundColor3")
	label(versionPill, "Label", "Current version  v" .. CONFIG.Version, 26, 0, 146, 32, 10, P.Text, true)

	local closeX = new("TextButton", panel, {
		Name = "Button_changelogClose",
		Text = "\u{00D7}",
		Font = FONT_BOLD,
		TextSize = 20,
		TextColor3 = P.Subtext,
		AutoButtonColor = false,
		Selectable = false,
		Active = true,
		BorderSizePixel = 0,
		BackgroundColor3 = Color3.fromRGB(126, 26, 44),
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(PANEL_W - 54, 25),
		Size = UDim2.fromOffset(32, 32),
	})
	addCorner(closeX, 9)
	addStroke(closeX, P.Border, 0.84)

	divider(panel, "HeadLine", 18, 82, PANEL_W - 36, 0.93)

	-- Scroll list: the release cards are stacked on the canvas, newest on top.
	local listTop, listBottom = 90, 556
	local list = new("ScrollingFrame", panel, {
		Name = "ChangeList",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(16, listTop),
		Size = UDim2.fromOffset(PANEL_W - 32, listBottom - listTop),
		CanvasSize = UDim2.fromOffset(0, 0),
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = theme.AccentSoft,
		ScrollBarImageTransparency = 0.3,
		Active = true,
		ScrollingEnabled = true,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		ClipsDescendants = true,
	})

	-- Footer: hint, release count and a Close button.
	divider(panel, "FootLine", 18, 562, PANEL_W - 36, 0.93)
	label(panel, "FootHint", "Newest release first. Scroll down to read older updates.", 22, 578, 420, 16, 10, P.Muted, false)
	local countLabel = label(panel, "ReleaseCount", "", PANEL_W - 372, 578, 220, 16, 10, P.Faint, true, RIGHT)

	local sectionSpecs = {
		{ key = "features", title = "NEW FEATURES", tone = 1 },
		{ key = "improvements", title = "IMPROVEMENTS", tone = 2 },
		{ key = "fixes", title = "BUG FIXES", tone = 0 },
	}

	local function paintTone(instance, property, tone)
		if tone == 1 then
			bindAccent(instance, property)
		elseif tone == 2 then
			bindAccent2(instance, property)
		else
			instance[property] = P.Green
		end
		return instance
	end

	local function dateKey(release)
		local text = tostring(release.date or "")
		if string.match(text, "^%d%d%d%d%-%d%d%-%d%d$") then
			return text
		end
		return "0000-00-00"
	end

	local function formatDate(value)
		local text = tostring(value or "")
		local year, month, day = string.match(text, "^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
		local monthName = year and MONTHS[tonumber(month) or 0] or nil
		if monthName then
			return monthName .. " " .. tostring(tonumber(day)) .. ", " .. year
		end
		if text ~= "" then
			return text
		end
		return "Date not set"
	end

	local function noteLines(text)
		local length = #tostring(text)
		if length <= CHARS_PER_LINE then
			return 1
		end
		return math.ceil(length / CHARS_PER_LINE)
	end

	local function sortedReleases()
		local ordered = {}
		for index, release in ipairs(CONFIG.UpdateHistory or {}) do
			if type(release) == "table" then
				table.insert(ordered, { release = release, index = index })
			end
		end
		table.sort(ordered, function(a, b)
			local ka, kb = dateKey(a.release), dateKey(b.release)
			if ka == kb then
				return a.index < b.index
			end
			return ka > kb
		end)
		return ordered
	end

	local function releaseSections(release)
		local sections = {}
		for _, spec in ipairs(sectionSpecs) do
			local items = release[spec.key]
			if type(items) == "table" and #items > 0 then
				table.insert(sections, { spec = spec, items = items })
			end
		end
		return sections
	end

	local function measureRelease(release, sections)
		local y = 38
		if type(release.summary) == "string" and release.summary ~= "" then
			y = y + 20
		end
		for _, section in ipairs(sections) do
			y = y + 18
			for _, item in ipairs(section.items) do
				y = y + noteLines(item) * LINE_H + 4
			end
			y = y + 8
		end
		return y + 4
	end

	local function drawRelease(release, sections, isLatest, position)
		local height = measureRelease(release, sections)
		local card = frame(list, "ReleaseCard_" .. position, CARD_X, 0, CARD_W, height, P.Card, 14)
		card.ClipsDescendants = true
		new("UIGradient", card, {
			Color = colorPair(P.CardTop, P.CardBottom),
			Rotation = 90,
		})
		local cardStroke = addStroke(card, P.Border, 0.9)
		if isLatest then
			paintTone(cardStroke, "Color", 1)
			cardStroke.Transparency = 0.4
			cardStroke.Thickness = 1.4
			addGradient(frame(card, "LatestStrip", 0, 0, CARD_W, 3, P.White, 0), "duo", 0)
		end

		-- Top row: version chip, release name, LATEST pill and date.
		local versionText = "v" .. tostring(release.version or "?")
		local chipW = math.max(58, 18 + #versionText * 9)
		local chip = frame(card, "VersionChip", 16, 11, chipW, 24, P.Tile, 8)
		if isLatest then
			paintTone(chip, "BackgroundColor3", 1)
			chip.BackgroundTransparency = 0.78
			paintTone(addStroke(chip, P.Border, 0.86), "Color", 1).Transparency = 0.45
		else
			addStroke(chip, P.Border, 0.86)
		end
		label(chip, "Text", versionText, 0, 0, chipW, 24, 13, P.Text, true, CENTER)

		local rightEdge = CARD_W - 16
		local dateLabel = label(card, "Date", formatDate(release.date), rightEdge - 130, 15, 130, 18, 11, P.Muted, false, RIGHT)
		dateLabel.TextTruncate = Enum.TextTruncate.AtEnd
		if isLatest then
			local latestPill = frame(card, "LatestPill", rightEdge - 130 - 8 - 72, 13, 72, 20, P.White, 10)
			paintTone(latestPill, "BackgroundColor3", 1)
			latestPill.BackgroundTransparency = 0.08
			addStroke(latestPill, P.White, 0.65)
			label(latestPill, "Text", "LATEST", 0, 0, 72, 20, 9, P.White, true, CENTER)
		end
		local nameX = 16 + chipW + 10
		local nameRight = isLatest and (rightEdge - 130 - 8 - 72 - 8) or (rightEdge - 130 - 10)
		local nameLabel = label(card, "ReleaseName", tostring(release.name or "Update"), nameX, 13, math.max(80, nameRight - nameX), 20, 14, P.Text, true)
		nameLabel.TextTruncate = Enum.TextTruncate.AtEnd

		local y = 38
		local summaryText = type(release.summary) == "string" and release.summary or ""
		if summaryText ~= "" then
			local summaryLabel = label(card, "Summary", summaryText, 16, y, CARD_W - 32, 16, 11, P.Subtext, false)
			summaryLabel.TextTruncate = Enum.TextTruncate.AtEnd
			y = y + 20
		end

		for _, section in ipairs(sections) do
			local spec = section.spec
			local tagName = "Section_" .. spec.key
			paintTone(frame(card, tagName .. "Mark", 16, y + 4, 7, 7, P.White, 2), "BackgroundColor3", spec.tone)
			paintTone(label(card, tagName, spec.title, 30, y, 80, 14, 9, P.White, true), "TextColor3", spec.tone)
			frame(card, tagName .. "Line", 112, y + 7, CARD_W - 16 - 112, 1, P.Border, 0, 0.94)
			y = y + 18
			for itemIndex, item in ipairs(section.items) do
				local lines = noteLines(item)
				frame(card, tagName .. "Dot" .. itemIndex, 22, y + 5, 5, 5, P.Faint, 2.5)
				local note = label(card, tagName .. "Note" .. itemIndex, tostring(item), CARD_TEXT_X, y, CARD_TEXT_W, lines * LINE_H + 2, 11, P.Subtext, false)
				note.TextWrapped = true
				note.TextTruncate = Enum.TextTruncate.AtEnd
				y = y + lines * LINE_H + 4
			end
			y = y + 8
		end
		return card, height
	end

	local function refreshChangelog()
		if destroyed then
			return
		end
		for _, child in ipairs(list:GetChildren()) do
			child:Destroy()
		end
		local ordered = sortedReleases()
		local cursor = 6
		local nodeYs = {}
		for index, entry in ipairs(ordered) do
			local release = entry.release
			local card, height = drawRelease(release, releaseSections(release), index == 1, index)
			card.Position = UDim2.fromOffset(CARD_X, cursor)
			table.insert(nodeYs, cursor + 27)
			cursor = cursor + height + 12
		end
		list.CanvasSize = UDim2.fromOffset(0, math.max(cursor, list.Size.Y.Offset + 1))

		-- Timeline rail on the left edge of the list, with one node per release.
		if #nodeYs >= 2 then
			frame(list, "TimelineRail", 12, nodeYs[1], 2, nodeYs[#nodeYs] - nodeYs[1], P.Border, 1, 0.86)
		end
		for index, nodeY in ipairs(nodeYs) do
			local isLatest = index == 1
			if isLatest then
				paintTone(frame(list, "TimelineGlow", 2, nodeY - 11, 22, 22, P.White, 11, 0.84), "BackgroundColor3", 1)
			end
			local node = frame(list, "TimelineNode_" .. index, 6, nodeY - 7, 14, 14, P.Card, 7)
			local nodeStroke = addStroke(node, P.Border, isLatest and 0.2 or 0.85)
			local core = frame(node, "Core", 4, 4, 6, 6, P.Faint, 3)
			if isLatest then
				paintTone(nodeStroke, "Color", 1)
				nodeStroke.Thickness = 1.6
				paintTone(core, "BackgroundColor3", 1)
			end
		end
		countLabel.Text = tostring(#ordered) .. (#ordered == 1 and " release in history" or " releases in history")
	end

	local openToken = 0
	local isOpen = false

	local function openChangelog()
		if destroyed or isOpen or not loaded then
			return
		end
		isOpen = true
		openToken = openToken + 1
		overlay.Visible = true
		list.CanvasPosition = Vector2.new(0, 0)
		if V2.sounds then
			V2.sounds.play("menuOpen")
		end
		if V2.closeMenus then
			V2.closeMenus()
		end
		if state.animations then
			dim.BackgroundTransparency = 1
			panelScale.Scale = 0.92
			panel.Position = CENTER_START
		end
		animate(dim, 0.2, { BackgroundTransparency = 0.42 })
		animate(panel, 0.22, { Position = CENTER_OPEN })
		animate(panelScale, 0.26, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	end

	local function closeChangelog(instant)
		if destroyed or not isOpen then
			return
		end
		isOpen = false
		openToken = openToken + 1
		if not instant and V2.sounds then
			V2.sounds.play("menuClose")
		end
		local token = openToken
		local duration = (state.animations and not instant) and 0.16 or 0
		animate(dim, duration, { BackgroundTransparency = 1 })
		animate(panel, duration, { Position = CENTER_START })
		animate(panelScale, duration, { Scale = 0.94 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		if duration > 0 then
			task.delay(duration + 0.02, function()
				if destroyed or openToken ~= token or isOpen then
					return
				end
				overlay.Visible = false
			end)
		else
			overlay.Visible = false
		end
	end

	-- Used by setMinimized: folds the What's New window away together with the full window.
	V2.changelog = {
		open = openChangelog,
		close = closeChangelog,
	}

	track(dim.Activated:Connect(function()
		if not destroyed then
			closeChangelog()
		end
	end))
	track(closeX.Activated:Connect(function()
		if not destroyed then
			closeChangelog()
		end
	end))
	if SHELL.whatsNew then
		track(SHELL.whatsNew.Activated:Connect(function()
			if not destroyed then
				openChangelog()
			end
		end))
	end
	closeX.MouseEnter:Connect(function()
		if not destroyed then
			animate(closeX, 0.12, { BackgroundColor3 = Color3.fromRGB(126, 26, 44), BackgroundTransparency = 0, TextColor3 = P.RoseText })
		end
	end)
	closeX.MouseLeave:Connect(function()
		if not destroyed then
			animate(closeX, 0.12, { BackgroundTransparency = 1, TextColor3 = P.Subtext })
		end
	end)
	V2.attachTooltip(closeX, "Close update history", true)
	makeButton(panel, PANEL_W - 140, 570, 118, 34, "Close", "secondary", function()
		closeChangelog()
	end, "Button_changelogDone", false)

	refreshChangelog()
end

building = false
print("[XTRAA] Window built. Starting the loading screen.")

-- ============================================================================
-- Runtime section (own closure: keeps the main chunk under the 200-local limit)
-- Loading hand-off, layout, visuals, render loop, console API and startup.
-- ============================================================================
local function runRuntime()

-- ============================================================================
-- Loading hand-off: show the window once the loading bar is full
-- ============================================================================
local loadedSeconds = 0
local updateFps
local refreshBotCharacters

revealApp = function()
	SHELL.holder.Visible = guiVisible
end

finishLoading = function()
	if not loadingActive then
		return
	end
	loadingActive = false
	loaded = true
	loadedSeconds = 0
	V2.clockSeconds = 0
	if V2.sounds then
		V2.sounds.play("complete")
	end
	revealApp()
	if state.animations and LOADING.beginFinish then
		LOADING.beginFinish()
		SHELL.scale.Scale = effectiveScale * 0.972
		animate(SHELL.scale, 0.6, { Scale = effectiveScale }, Enum.Quint, Enum.Out)
	else
		LOADING.stop()
	end
	local openKeyLabel = (V2.keybinds and V2.keybinds.keyText(V2.keybinds.get("open"))) or keyLabel(CONFIG.ToggleKey)
	pcall(print, "[XTRAA] Loaded. Press " .. openKeyLabel .. " to show or hide the window.")

	refreshStatusUi()
	refreshPreview()
	refreshTracerPreview()
	refreshPlayerLists(true)
	refreshBotCharacters()
	if V2.hitbox and V2.hitbox.start then
		-- Connect to the hitbox server service when it runs in this place.
		V2.hitbox.start()
	end
	if updateFps then
		updateFps(60, true)
	end
	if V2.logEvent then
		V2.logEvent("Client loaded successfully", "ok")
	end
	-- Startup alerts: the welcome toast follows the Welcome Message switch; the update alert
	-- always joins the notification history (as a card only while welcome pop-ups are on).
	task.delay(state.animations and 0.6 or 0.05, function()
		if destroyed then
			return
		end
		if state.welcomeToast then
			notify(CONFIG.Name .. " " .. CONFIG.Tag .. " loaded.", theme.Accent2, false)
		end
		local newestName, newestVersion, newestSummary, newestDate = nil, nil, nil, nil
		for _, release in ipairs(CONFIG.UpdateHistory or {}) do
			local stamp = tostring(release.date or "")
			if newestDate == nil or stamp > newestDate then
				newestDate = stamp
				newestName = release.name
				newestVersion = release.version
				newestSummary = release.summary
			end
		end
		if V2.notifyCenter and newestName then
			V2.notifyCenter.push("update", "v" .. tostring(newestVersion or CONFIG.Version) .. "  \u{2022}  " .. tostring(newestName), tostring(newestSummary or "Open What's New for the full release notes."), { sound = false, hold = 2.2, silent = not state.welcomeToast })
		end
	end)
end

-- ============================================================================
-- Layout: window scale, clamping, minimise, visibility, dragging, keybind
-- ============================================================================
local function applyWindowPosition()
	SHELL.holder.Position = UDim2.new(0.5, windowOffset.X, 0.5, windowOffset.Y)
end

local function clampOffset(offset)
	local viewport = screenGui.AbsoluteSize
	if viewport.X <= 0 or viewport.Y <= 0 then
		return Vector2.new(0, 0)
	end
	local halfW = (minimized and MINI_W or W) * effectiveScale * 0.5
	local halfH = currentHeight * effectiveScale * 0.5
	local maxX = math.max(0, viewport.X * 0.5 - halfW - CONFIG.ScreenEdge)
	local maxY = math.max(0, viewport.Y * 0.5 - halfH - CONFIG.ScreenEdge)
	return Vector2.new(math.clamp(offset.X, -maxX, maxX), math.clamp(offset.Y, -maxY, maxY))
end

	local function setMinimized(value, silent)
		if destroyed then
			return
		end
		if V2.hideTooltip then
			V2.hideTooltip()
		end
		value = value == true
		if value and V2.keybinds and V2.keybinds.cancelCapture then
			-- Leaving the window stops any shortcut capture, so keys typed elsewhere stay free.
			V2.keybinds.cancelCapture()
		end
		if value and V2.changelog then
		-- The What's New window belongs to the full window: close it when minimizing.
		V2.changelog.close(true)
	end
	if value and V2.maximized then
		V2.setMaximized(false, true)
	end
	if minimized == value then
		return
	end
	V2.finishDrag()
	V2.finishMiniDrag()
	minimized = value
	V2.minimized = value
	currentHeight = minimized and MINI_H or H
	SHELL.body.Visible = not minimized
	SHELL.minimize.Text = minimized and "+" or "-"
	if not silent and V2.sounds then
		V2.sounds.play("window", { speed = minimized and 0.88 or 1.12 })
	end
	updateLayout()
	if minimized then
		-- Pop the small floating bar in.
		if state.animations then
			SHELL.miniScale.Scale = 0.7
			SHELL.mini.BackgroundTransparency = 1
			animate(SHELL.miniScale, 0.24, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
			animate(SHELL.mini, 0.2, { BackgroundTransparency = 0.03 })
		else
			SHELL.miniScale.Scale = 1
			SHELL.mini.BackgroundTransparency = 0.03
		end
	elseif state.animations then
		-- Soft pop when the full window returns.
		SHELL.scale.Scale = effectiveScale * 0.92
		animate(SHELL.scale, 0.2, { Scale = effectiveScale })
	end
	if not silent and not minimized then
		notify("Window restored.", theme.Accent2, false)
	end
end

updateLayout = function()
	local viewport = screenGui.AbsoluteSize
	if viewport.X <= 0 or viewport.Y <= 0 then
		return
	end

	LOADING.resize(viewport.X, viewport.Y)

	if minimized and not V2.maximized then
		-- The window is collapsed into the small floating bar.
		local miniFit = math.min((viewport.X - 20) / MINI_W, (viewport.Y - 20) / MINI_H)
		local wantedMini = state.uiScale / 100
		effectiveScale = math.max(0.2, math.min(miniFit * wantedMini, 1.15))
		SHELL.scale.Scale = effectiveScale
		SHELL.holder.Size = UDim2.fromOffset(MINI_W, MINI_H)
		SHELL.root.Visible = false
		SHELL.shadow.Visible = false
		SHELL.mini.Visible = true
		V2.snowW = W
		V2.snowH = H
		windowOffset = clampOffset(windowOffset)
		applyWindowPosition()
		return
	end

	if V2.maximized then
		-- Fill the whole screen: use the largest scale where the 1160x680 layout fits, stretch
		-- the shell to the viewport and centre the fixed-size content in the spare space.
		local maxScale = math.max(0.2, math.min(viewport.X / W, viewport.Y / H))
		effectiveScale = maxScale
		SHELL.scale.Scale = effectiveScale
		local logicalW = viewport.X / effectiveScale
		local logicalH = viewport.Y / effectiveScale
		SHELL.holder.Size = UDim2.fromOffset(logicalW, logicalH)
		SHELL.holder.Position = UDim2.fromOffset(viewport.X * 0.5, viewport.Y * 0.5)
		SHELL.root.Visible = true
		SHELL.shadow.Visible = false
		SHELL.mini.Visible = false
		V2.snowW = logicalW
		V2.snowH = logicalH
		V2.windowCorner.CornerRadius = UDim.new(0, 0)
		SHELL.content.Position = UDim2.fromOffset(238 + (logicalW - W) * 0.5, 10 + (logicalH - H) * 0.5)
		return
	end

	SHELL.root.Visible = true
	SHELL.shadow.Visible = true
	SHELL.mini.Visible = false
	V2.snowW = W
	V2.snowH = H
	V2.windowCorner.CornerRadius = UDim.new(0, 20)
	SHELL.content.Position = UDim2.fromOffset(238, 10)

	local fit = math.min((viewport.X - 20) / W, (viewport.Y - 20) / currentHeight)
	local wanted = state.uiScale / 100

	effectiveScale = math.max(0.2, math.min(fit, wanted))
	SHELL.scale.Scale = effectiveScale
	SHELL.holder.Size = UDim2.fromOffset(W, currentHeight)
	windowOffset = clampOffset(windowOffset)
	applyWindowPosition()
end

V2.setMaximized = function(value, silent)
	if destroyed then
		return
	end
	value = value == true
	if V2.maximized == value then
		return
	end
	if value and minimized then
		setMinimized(false, true)
	end
	V2.maximized = value
	SHELL.maximize.Text = V2.maximized and "\u{25A3}" or "\u{25A1}"
	if not silent and V2.sounds then
		V2.sounds.play("window", { speed = V2.maximized and 0.85 or 1.15 })
	end
	if V2.maximized and not minimized then
		V2.finishDrag()
	end
	updateLayout()
	if not silent then
		notify(V2.maximized and "Window maximized." or "Window restored.", theme.Accent2, false)
	end
end

track(SHELL.maximize.Activated:Connect(function()
	if not destroyed then
		V2.setMaximized(not V2.maximized)
	end
end))

track(SHELL.minimize.Activated:Connect(function()
	if not destroyed then
		setMinimized(not minimized)
	end
end))

	local function setGuiVisible(value)
		guiVisible = value == true
		if not guiVisible and V2.keybinds and V2.keybinds.cancelCapture then
			-- A hidden window must never keep listening for a new shortcut key.
			V2.keybinds.cancelCapture()
		end
		if V2.hideTooltip then
			V2.hideTooltip()
		end
		if loaded then
			SHELL.holder.Visible = guiVisible
		end
	end

local function toggleGuiVisibility()
	if destroyed or not loaded then
		return
	end
	setGuiVisible(not guiVisible)
end

-- Header button hover ----------------------------------------------------------
local function bindHeaderButton(button, hoverBackground, hoverTextColor)
	local normalTextColor = button.TextColor3
	button.MouseEnter:Connect(function()
		if destroyed then
			return
		end
		animate(button, 0.12, {
			BackgroundColor3 = hoverBackground,
			BackgroundTransparency = 0,
			TextColor3 = hoverTextColor,
		})
	end)
	button.MouseLeave:Connect(function()
		if destroyed then
			return
		end
		animate(button, 0.12, {
			BackgroundTransparency = 1,
			TextColor3 = normalTextColor,
		})
	end)
end

bindHeaderButton(SHELL.maximize, P.TileHover, P.Text)
bindHeaderButton(SHELL.minimize, P.TileHover, P.Text)
bindHeaderButton(SHELL.close, Color3.fromRGB(126, 26, 44), P.RoseText)
V2.attachTooltip(SHELL.maximize, function()
	return V2.maximized and "Restore window" or "Maximize window"
end, true)
V2.attachTooltip(SHELL.minimize, "Minimize to floating bar", true)
V2.attachTooltip(SHELL.close, "Close XTRAA", true)

track(SHELL.close.Activated:Connect(function()
	if not destroyed then
		destroy()
	end
end))

-- Dragging (mouse and touch) ---------------------------------------------------
-- The full window drags by its header. The minimized bar drags from anywhere on the bar.
-- Both drags share one mouse/touch move handler, and only one drag can be active at a time.
local dragging = false
local dragInput = nil
local dragConnection = nil
local dragStartPointer = Vector2.new(0, 0)
local dragStartOffset = Vector2.new(0, 0)

V2.finishDrag = function()
	dragging = false
	dragInput = nil
	if dragConnection then
		dragConnection:Disconnect()
		dragConnection = nil
	end
end

local function updateDrag(pointerPosition)
	if not dragging then
		return
	end
	local delta = pointerPosition - dragStartPointer
	windowOffset = clampOffset(dragStartOffset + Vector2.new(delta.X, delta.Y))
	applyWindowPosition()
end

-- Minimized bar drag state. A press on the bar starts a press; moving more than
-- CLICK_SLOP pixels turns it into a move. Releasing without moving restores the window.
local CLICK_SLOP = 6
V2.miniDrag = { active = false, input = nil, conn = nil, moved = false }

V2.finishMiniDrag = function()
	local drag = V2.miniDrag
	drag.active = false
	drag.input = nil
	if drag.conn then
		drag.conn:Disconnect()
		drag.conn = nil
	end
end

local function updateMiniDrag(pointerPosition)
	local drag = V2.miniDrag
	if not drag.active then
		return
	end
	if not drag.moved then
		local delta = pointerPosition - drag.startPointer
		if math.abs(delta.X) <= CLICK_SLOP and math.abs(delta.Y) <= CLICK_SLOP then
			return
		end
		-- The press became a drag. Move from this point, so the bar does not jump by
		-- the first few pixels of movement.
		drag.moved = true
		drag.startPointer = pointerPosition
		drag.startOffset = windowOffset
		return
	end
	local delta = pointerPosition - drag.startPointer
	windowOffset = clampOffset(drag.startOffset + Vector2.new(delta.X, delta.Y))
	applyWindowPosition()
end

local function endMiniDrag(inputState)
	local drag = V2.miniDrag
	if not drag.active then
		return
	end
	local wasMoved = drag.moved
	V2.finishMiniDrag()
	if inputState == Enum.UserInputState.End and not wasMoved and minimized and not destroyed then
		setMinimized(false)
	end
end

track(SHELL.drag.InputBegan:Connect(function(input)
	if destroyed or V2.maximized then
		return
	end
	local inputType = input.UserInputType
	if inputType ~= Enum.UserInputType.MouseButton1 and inputType ~= Enum.UserInputType.Touch then
		return
	end
	V2.finishMiniDrag()
	if dragConnection then
		dragConnection:Disconnect()
		dragConnection = nil
	end
	dragging = true
	dragInput = input
	dragStartPointer = input.Position
	dragStartOffset = windowOffset

	local thisInput = input
	dragConnection = thisInput.Changed:Connect(function()
		if not dragging or dragInput ~= thisInput then
			return
		end
		local inputState = thisInput.UserInputState
		if inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
			V2.finishDrag()
		end
	end)
end))

track(SHELL.mini.InputBegan:Connect(function(input)
	if destroyed or not minimized then
		return
	end
	local inputType = input.UserInputType
	if inputType ~= Enum.UserInputType.MouseButton1 and inputType ~= Enum.UserInputType.Touch then
		return
	end
	V2.finishDrag()
	V2.finishMiniDrag()
	local drag = V2.miniDrag
	drag.active = true
	drag.input = input
	drag.moved = false
	drag.startPointer = input.Position
	drag.startOffset = windowOffset
	local thisInput = input
	drag.conn = thisInput.Changed:Connect(function()
		if not drag.active or drag.input ~= thisInput then
			return
		end
		local inputState = thisInput.UserInputState
		if inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
			endMiniDrag(inputState)
		end
	end)
end))

track(UserInputService.InputChanged:Connect(function(input)
	if destroyed then
		return
	end
	local inputType = input.UserInputType
	-- A drag follows MouseMovement only when it started with the left mouse button, and
	-- follows touch movement only from the touch that started the drag.
	if dragging then
		if dragInput.UserInputType == Enum.UserInputType.MouseButton1 and inputType == Enum.UserInputType.MouseMovement then
			updateDrag(input.Position)
		elseif inputType == Enum.UserInputType.Touch and input == dragInput then
			updateDrag(input.Position)
		end
	end
	local miniDrag = V2.miniDrag
	if miniDrag.active then
		if miniDrag.input.UserInputType == Enum.UserInputType.MouseButton1 and inputType == Enum.UserInputType.MouseMovement then
			updateMiniDrag(input.Position)
		elseif inputType == Enum.UserInputType.Touch and input == miniDrag.input then
			updateMiniDrag(input.Position)
		end
	end
end))

track(UserInputService.InputEnded:Connect(function(input)
	if dragging and input == dragInput then
		V2.finishDrag()
	end
	if V2.miniDrag.active and input == V2.miniDrag.input then
		endMiniDrag(input.UserInputState)
	end
end))

track(UserInputService.WindowFocusReleased:Connect(function()
	if dragging then
		V2.finishDrag()
	end
	if V2.miniDrag.active then
		V2.finishMiniDrag()
	end
end))

-- Keybind Manager: window shortcuts (Open, Close, Minimize, Restore) and page shortcuts.
V2.keybinds.perform = function(actionId)
	if destroyed then
		return
	end
	if actionId == "open" then
		-- Open GUI keeps the classic toggle: it shows the window when hidden and hides it when open.
		toggleGuiVisibility()
	elseif actionId == "close" then
		if guiVisible then
			setGuiVisible(false)
		end
	elseif actionId == "minimize" then
		if not minimized then
			setMinimized(true)
		end
	elseif actionId == "restore" then
		if minimized then
			setMinimized(false)
		end
		if not guiVisible then
			setGuiVisible(true)
		end
	elseif string.sub(actionId, 1, 4) == "nav_" then
		if minimized then
			setMinimized(false)
		end
		if not guiVisible then
			setGuiVisible(true)
		end
		selectTab(string.sub(actionId, 5))
	end
end

-- Clicking a pop-up card opens the Notifications page.
V2.notifyCenter.onOpen = function()
	if destroyed then
		return
	end
	if minimized then
		setMinimized(false)
	end
	if not guiVisible then
		setGuiVisible(true)
	end
	selectTab("notifications")
end

track(UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if destroyed or not loaded then
		return
	end
	V2.keybinds.handleInput(input, gameProcessed)
end))

track(screenGui:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	updateLayout()
end))
-- ============================================================================
-- World overrides: client-side Lighting and camera tweaks
-- ============================================================================
-- Each override owns only its own properties. The current values are saved when the override
-- turns on and written back when it turns off, so lighting that XTRAA does not touch keeps
-- running its own day/night cycle or round changes.
V2.worldOrder = { "fullbright", "clock", "fog", "fov" }
V2.worldGroups = {
	fullbright = {
		flag = "worldFullbright",
		target = "lighting",
		props = {
			{ prop = "Brightness", value = function() return 3 end },
			{ prop = "Ambient", value = function() return Color3.fromRGB(190, 190, 190) end },
			{ prop = "OutdoorAmbient", value = function() return Color3.fromRGB(190, 190, 190) end },
			{ prop = "GlobalShadows", value = function() return false end },
			{ prop = "EnvironmentDiffuseScale", value = function() return 0 end },
			{ prop = "EnvironmentSpecularScale", value = function() return 0 end },
		},
	},
	clock = {
		flag = "worldClockEnabled",
		target = "lighting",
		props = {
			{ prop = "ClockTime", value = function() return state.worldClockTime end },
		},
	},
	fog = {
		flag = "worldFogEnabled",
		target = "lighting",
		props = {
			{ prop = "FogStart", value = function() return state.worldFogStart end },
			{ prop = "FogEnd", value = function() return math.max(state.worldFogEnd, state.worldFogStart + 100) end },
		},
	},
	fov = {
		flag = "worldFovEnabled",
		target = "camera",
		props = {
			{ prop = "FieldOfView", value = function() return state.worldFov end },
		},
	},
}
V2.worldSaved = {}

function V2.worldTarget(group)
	if group.target == "camera" then
		return Workspace.CurrentCamera
	end
	return game:GetService("Lighting")
end

function V2.worldActive()
	return state.worldFullbright == true or state.worldClockEnabled == true or state.worldFovEnabled == true or state.worldFogEnabled == true
end

function V2.putWorldValue(instance, property, value)
	if instance and value ~= nil then
		pcall(function()
			instance[property] = value
		end)
	end
end

V2.syncWorldGroup = function(key)
	local group = V2.worldGroups[key]
	if not group then
		return
	end
	local target = V2.worldTarget(group)
	if not target then
		return
	end
	local saved = V2.worldSaved[key]
	if state[group.flag] then
		if not saved then
			saved = {}
			V2.worldSaved[key] = saved
		end
		for _, def in ipairs(group.props) do
			if saved[def.prop] == nil then
				local ok, current = pcall(function()
					return target[def.prop]
				end)
				if ok then
					saved[def.prop] = current
				end
			end
			local want = def.value()
			local okNow, now = pcall(function()
				return target[def.prop]
			end)
			-- Writing the same value again makes the engine redo lighting and camera work
			-- every half second, so only write real changes.
			if not okNow or now ~= want then
				V2.putWorldValue(target, def.prop, want)
			end
		end
	elseif saved then
		for _, def in ipairs(group.props) do
			if saved[def.prop] ~= nil then
				V2.putWorldValue(target, def.prop, saved[def.prop])
			end
		end
		V2.worldSaved[key] = nil
	end
end

V2.applyWorld = function()
	if destroyed then
		return
	end
	for _, key in ipairs(V2.worldOrder) do
		V2.syncWorldGroup(key)
	end
end

V2.restoreWorld = function()
	local lighting, camera = nil, nil
	pcall(function()
		lighting = game:GetService("Lighting")
	end)
	pcall(function()
		camera = Workspace.CurrentCamera
	end)
	for _, key in ipairs(V2.worldOrder) do
		local group = V2.worldGroups[key]
		local saved = V2.worldSaved[key]
		if group and saved then
			local target = group.target == "camera" and camera or lighting
			if target then
				for prop, value in pairs(saved) do
					V2.putWorldValue(target, prop, value)
				end
			end
			V2.worldSaved[key] = nil
		end
	end
end

V2.refreshWorldUi = function()
	if not V2.worldUi.fullbright then
		return
	end
	local function setRow(entry, value, on)
		if entry.value.Text ~= value then
			entry.value.Text = value
		end
		local color = on and theme.AccentSoft or P.Subtext
		if entry.value.TextColor3 ~= color then
			entry.value.TextColor3 = color
		end
	end
	setRow(V2.worldUi.fullbright, state.worldFullbright and "On" or "Off", state.worldFullbright)
	setRow(V2.worldUi.clock, state.worldClockEnabled and string.format("%02d:00", state.worldClockTime) or "Default", state.worldClockEnabled)
	setRow(V2.worldUi.fov, state.worldFovEnabled and (tostring(state.worldFov) .. "\u{00B0}") or "Default", state.worldFovEnabled)
	local fogText = "Default"
	if state.worldFogEnabled then
		fogText = tostring(state.worldFogStart) .. " - " .. tostring(math.max(state.worldFogEnd, state.worldFogStart + 100))
	end
	setRow(V2.worldUi.fog, fogText, state.worldFogEnabled)
end

-- ============================================================================
-- Infinite Ammo: refill ammo counters on the local player's tools
-- ============================================================================
-- Games keep ammo in different places. XTRAA looks at the counters on your side:
--   * number and text attributes on your tools, the parts inside your tools, your
--     player, your character, its parts and its Humanoid (Ammo, AmmoCount, AmmoInMag);
--   * IntValue, NumberValue and StringValue objects inside your tools, your player,
--     its folders, leaderstats, your character and your PlayerGui (Clip, Magazine,
--     Mag, Bullets, ReserveAmmo, "30/90");
--   * a generic value or attribute such as Value, Count or Max inside an ammo-named
--     folder (Tool.Ammo.Value, Tool.Ammo.Max).
-- A matching cap (MaxAmmo, ClipSize, MagCapacity, ReserveMax and so on) sets the
-- refill target. Names are compared without spaces or underscores, so Max_Ammo
-- matches Ammo. Without a cap the counter fills up to V2.ammoDefault. A text pair
-- like "30/90" fills its first number up to the second.
do
	-- Cap names per ammo family. An entry with "word" is tried first when the counter
	-- name holds that word, so ReserveAmmo finds MaxReserve before the generic MaxAmmo
	-- that belongs to the magazine. The last entry has no word.
	local AMMO_CAPS = {
		{ word = "reserve", names = { "maxreserve", "reservemax", "reservesize", "reservecapacity", "maxreserveammo", "reserveammomax" } },
		{ word = "clip", names = { "maxclip", "clipmax", "clipsize", "clipcapacity", "maxclipsize" } },
		{ word = "mag", names = { "maxmagazine", "magazinemax", "magazinesize", "magazinecapacity", "maxmag", "magmax", "magsize", "magcapacity" } },
		{ word = "bullet", names = { "maxbullets", "bulletsmax" } },
		{ word = "round", names = { "maxrounds", "roundsmax" } },
		{ word = "shell", names = { "maxshells", "shellsmax" } },
		{ names = { "maxammo", "ammomax", "ammocapacity", "maxammocapacity", "ammomaxcount", "maxammocount", "ammosize", "maxammosize", "capacity", "maxcapacity" } },
	}
	-- Words that name an ammo family. "ammo" and "ammunition" count as one family.
	local AMMO_WORDS = {
		"ammo", "ammunition", "clip", "magazine", "bullet", "reserve", "shell",
		"projectile", "rocket", "arrow", "dart",
	}
	-- Words that mark a name as something other than an ammo counter.
	local AMMO_BLOCKED = {
		"damage", "recoil", "spread", "delay", "time", "speed", "rate", "sound", "drop", "pickup",
		"price", "cost", "type", "index", "mode", "infinite", "unlimited", "enable", "toggle", "per",
		"reload", "icon", "image", "decal", "anim", "texture", "frame", "color", "volume", "pitch", "font",
		"cooldown", "recharge", "regen", "interval", "timer", "wait", "countdown", "duration",
		"radius", "range", "force", "power", "explosion", "blast", "velocity",
		"chance", "percent", "mult", "bonus", "level", "tier", "stage",
		"height", "width", "scale", "angle", "rotation", "offset", "position",
	}
	-- Generic leaf names take their meaning from an ammo-named parent, such as
	-- Tool.Ammo.Value or Tool.Ammo.Max.
	local AMMO_GENERIC_COUNT = {
		value = true, values = true, count = true, counter = true, current = true, amount = true,
		left = true, total = true, number = true, num = true, remaining = true, cur = true, amt = true,
	}
	local AMMO_GENERIC_MAX = {
		max = true, maximum = true, capacity = true, size = true, limit = true, cap = true,
	}

	-- Lower-case name without spaces, underscores, dashes or dots, so "Max_Ammo",
	-- "max ammo" and "MaxAmmo" all become "maxammo".
	local function ammoKey(name)
		local key = string.lower(name)
		key = string.gsub(key, "[%s_%-%.]", "")
		return key
	end

	local function ammoNameKind(name)
		-- "max" = a cap name, "count" = an ammo counter, nil = not ammo
		local key = ammoKey(name)
		local looksAmmo = false
		for _, word in ipairs(AMMO_WORDS) do
			if string.find(key, word, 1, true) then
				looksAmmo = true
				break
			end
		end
		if not looksAmmo then
			-- "mag" and "round" are short words that can sit inside other words.
			if key == "mag" or key == "mags" or string.sub(key, -3) == "mag" then
				looksAmmo = true
			elseif string.sub(key, 1, 3) == "mag"
				and (string.find(key, "value", 1, true) or string.find(key, "count", 1, true)
					or string.find(key, "left", 1, true) or string.find(key, "current", 1, true)
					or string.find(key, "amount", 1, true) or string.find(key, "total", 1, true)
					or string.find(key, "max", 1, true) or string.find(key, "size", 1, true)
					or string.find(key, "capacit", 1, true)) then
				looksAmmo = true
			elseif string.sub(key, 1, 5) == "round" or string.sub(key, -6) == "rounds" then
				looksAmmo = true
			end
		end
		if not looksAmmo then
			return nil
		end
		-- Names about how the gun shoots or looks, not about how much ammo is left.
		for _, word in ipairs(AMMO_BLOCKED) do
			if string.find(key, word, 1, true) then
				return nil
			end
		end
		if string.sub(key, -2) == "id" then
			return nil
		end
		if string.find(key, "max", 1, true) or string.find(key, "size", 1, true) or string.find(key, "capacit", 1, true)
			or string.find(key, "limit", 1, true) or string.find(key, "cap", 1, true) then
			return "max"
		end
		return "count"
	end

	-- Names of the ammo families a name talks about: "ReserveAmmo" = reserve + ammo.
	local function ammoFamilies(key)
		local set = {}
		for _, word in ipairs(AMMO_WORDS) do
			if string.find(key, word, 1, true) then
				set[word == "ammunition" and "ammo" or word] = true
			end
		end
		-- "mag" is also the short form of magazine: it counts at the start or the end.
		if not set.mag and (string.sub(key, 1, 3) == "mag" or string.sub(key, -3) == "mag") then
			set.mag = true
		end
		return set
	end

	-- A cap fits a counter when the two share a family and the cap adds no family the
	-- counter does not name: MaxRockets fits RocketAmmo, MaxReserve does not fit Ammo.
	-- A cap that only says "ammo" (AmmoLimit, AmmoCap) fits any ammo counter.
	-- Returns the shared family count, or nil.
	local function capFitsCounter(capKey, counterKey)
		local capSet = ammoFamilies(capKey)
		local countSet = ammoFamilies(counterKey)
		local shared = 0
		for family in pairs(capSet) do
			if family == "ammo" then
				shared += 1
			elseif countSet[family] then
				shared += 1
			else
				return nil
			end
		end
		if shared == 0 then
			return nil
		end
		return shared
	end

	local function ammoMaxCandidates(lower)
		local list = {}
		local seen = {}
		local function add(name)
			if #name > 0 and not seen[name] then
				seen[name] = true
				table.insert(list, name)
			end
		end
		local function addNames(names)
			for _, name in ipairs(names) do
				add(name)
			end
		end
		-- Caps of the counter's own family come first.
		for _, entry in ipairs(AMMO_CAPS) do
			if entry.word and string.find(lower, entry.word, 1, true) then
				addNames(entry.names)
			end
		end
		-- Caps built from the counter's own name.
		add("max" .. lower)
		add(lower .. "max")
		add(lower .. "size")
		add(lower .. "capacity")
		for _, suffix in ipairs({ "value", "count", "amount", "current", "left", "inmag", "inclip" }) do
			if string.sub(lower, -#suffix) == suffix then
				local stem = string.sub(lower, 1, #lower - #suffix)
				if #stem >= 3 then
					add("max" .. stem)
					add(stem .. "max")
					add(stem .. "size")
					add(stem .. "capacity")
				end
			end
		end
		-- Any other known cap as a last resort: generic caps first, then family caps.
		for _, entry in ipairs(AMMO_CAPS) do
			if not entry.word then
				addNames(entry.names)
			end
		end
		for _, entry in ipairs(AMMO_CAPS) do
			if entry.word then
				addNames(entry.names)
			end
		end
		return list
	end

	local function ammoTargetFor(key, maxByKey, maxList)
		for _, candidate in ipairs(ammoMaxCandidates(key)) do
			local number = maxByKey[candidate]
			if type(number) == "number" and number > 0 then
				return math.floor(number)
			end
		end
		-- A cap with a name the list does not know, such as "AmmoLimit" or
		-- "BulletsCap", still caps the counter when both name the same family.
		if maxList then
			local bestTarget, bestScore = nil, 0
			for _, cap in ipairs(maxList) do
				local score = capFitsCounter(cap.key, key)
				if score and score > bestScore then
					bestTarget, bestScore = cap.value, score
				end
			end
			if bestTarget then
				return math.floor(bestTarget)
			end
		end
		return V2.ammoDefault
	end

	-- Text ammo comes as a plain number ("30") or as a pair ("30/90", spaces allowed).
	-- A plain number fills to the cap. In a pair the first number fills up to the second.
	local function ammoTextWanted(text, target)
		if #text > 24 then
			return nil
		end
		local lead, first, sep, second, tail = string.match(text, "^(%s*)(%d+)(%s*[/|:]%s*)(%d+)(%s*)$")
		if first then
			local current, maximum = tonumber(first), tonumber(second)
			if current and maximum and current < maximum then
				return lead .. second .. sep .. second .. tail
			end
			return nil
		end
		local head, number, rest = string.match(text, "^(%s*)(%d+)(%s*)$")
		if number then
			local current = tonumber(number)
			if current and current < target then
				return head .. tostring(target) .. rest
			end
		end
		return nil
	end

	-- Ammo-named parents of an object, such as the "Ammo" folder in Tool.Ammo.Value.
	local function ammoContexts(object, container)
		local keys = {}
		local node = object.Parent
		local depth = 0
		while node ~= nil and depth < 2 do
			if ammoNameKind(node.Name) then
				local key = ammoKey(node.Name)
				if keys[1] ~= key then
					table.insert(keys, key)
				end
			end
			if node == container then
				break
			end
			node = node.Parent
			depth += 1
		end
		if #keys == 0 and container ~= nil and ammoNameKind(container.Name) then
			table.insert(keys, ammoKey(container.Name))
		end
		return keys
	end

	-- The ammo family key and kind of one value or attribute. A generic name borrows
	-- both from an ammo-named parent ("Ammo.Value", "Ammo.Max").
	local function ammoEntryKey(name, contexts)
		local kind = ammoNameKind(name)
		if kind then
			return ammoKey(name), kind
		end
		if #contexts > 0 then
			local key = ammoKey(name)
			if AMMO_GENERIC_COUNT[key] then
				return contexts[1], "count"
			elseif AMMO_GENERIC_MAX[key] then
				return contexts[1] .. "max", "max"
			end
		end
		return nil, nil
	end

	-- "shared" is an optional cap pool: { byKey = {}, list = {} }. Pass the same pool to
	-- several calls (a tool and its parts, a character and its Humanoid) so a cap on one
	-- object also caps a counter on another object in the same group.
	local function addCounterEntries(entries, container, attrs, items, shared)
		local maxByKey = shared and shared.byKey or {}
		local maxList = shared and shared.list or {}
		local candidates = {}
		local function noteMax(key, value)
			if type(value) == "number" and value > 0 and maxByKey[key] == nil then
				maxByKey[key] = value
				table.insert(maxList, { key = key, value = value })
			end
		end
		if attrs then
			local contexts = ammoContexts(container, container)
			for name, value in pairs(attrs) do
				local key, kind = ammoEntryKey(name, contexts)
				if kind == "max" then
					noteMax(key, value)
				elseif kind == "count" then
					if type(value) == "number" then
						table.insert(candidates, { kind = "attr", object = container, name = name, key = key })
					elseif type(value) == "string" then
						table.insert(candidates, { kind = "attrtext", object = container, name = name, key = key })
					end
				end
			end
		end
		if items then
			for _, item in ipairs(items) do
				local class = item.ClassName
				local isNumber = class == "IntValue" or class == "NumberValue"
				local isText = class == "StringValue"
				if isNumber or isText then
					local key, kind = ammoEntryKey(item.Name, ammoContexts(item, container))
					if kind == "max" then
						if isNumber then
							local ok, value = pcall(function()
								return item.Value
							end)
							if ok then
								noteMax(key, value)
							end
						end
					elseif kind == "count" then
						table.insert(candidates, { kind = isNumber and "value" or "text", object = item, name = nil, key = key })
					end
				end
			end
		end
		for _, candidate in ipairs(candidates) do
			table.insert(entries, {
				kind = candidate.kind,
				object = candidate.object,
				name = candidate.name,
				key = candidate.key,
				target = ammoTargetFor(candidate.key, maxByKey, maxList),
			})
		end
	end

	local ammo = {
		entries = {},
		found = 0,
		foundText = "",
		refills = 0,
		equippedName = "None",
		equippedTool = nil,
		backpack = nil,
		backpackCount = 0,
		checkAccumulator = 0,
		scanAccumulator = 1,
		warned = false,
		syncInstalled = false,
		syncAvailable = false,
		syncActive = false,
		syncRewrites = 0,
	}

	V2.ammoScan = function()
		local entries = {}
		ammo.equippedName = "None"
		ammo.equippedTool = nil
		ammo.backpack = nil
		ammo.backpackCount = 0
		local player = Players.LocalPlayer
		if player then
			local ok, problem = pcall(function()
				local character = player.Character
				local equipped = nil
				if character then
					equipped = character:FindFirstChildOfClass("Tool")
				end
				ammo.equippedTool = equipped
				local tools = {}
				if equipped then
					table.insert(tools, equipped)
					ammo.equippedName = equipped.Name
				end
				local backpack = player:FindFirstChildOfClass("Backpack")
				if backpack then
					local kids = backpack:GetChildren()
					ammo.backpack = backpack
					ammo.backpackCount = #kids
					for _, item in ipairs(kids) do
						if item:IsA("Tool") then
							table.insert(tools, item)
						end
					end
				end
				local function attrsOf(container)
					local okAttrs, attrs = pcall(function()
						return container:GetAttributes()
					end)
					if okAttrs and type(attrs) == "table" and next(attrs) ~= nil then
						return attrs
					end
					return nil
				end
				local function isValueClass(class)
					return class == "IntValue" or class == "NumberValue" or class == "StringValue"
				end
				local function addItems(list, container, deep, limit)
					if deep then
						local source = container:GetDescendants()
						local cap = limit or 400
						for index, item in ipairs(source) do
							if index > cap then
								break
							end
							if isValueClass(item.ClassName) then
								table.insert(list, item)
							end
						end
					else
						for _, item in ipairs(container:GetChildren()) do
							if isValueClass(item.ClassName) then
								table.insert(list, item)
							end
						end
					end
				end
				local function valueItems(container, deep, limit)
					local list = {}
					addItems(list, container, deep, limit)
					return list
				end
				-- Bounded walk of a container: stops at the limit, so a big tree such as a
				-- PlayerGui is never expanded into one giant descendants list.
				local function addTreeItems(list, root, limit)
					local queue = { root }
					local head = 1
					local visited = 0
					while head <= #queue and visited < limit do
						local node = queue[head]
						head += 1
						for _, child in ipairs(node:GetChildren()) do
							visited += 1
							if visited > limit then
								break
							end
							if isValueClass(child.ClassName) then
								table.insert(list, child)
							else
								table.insert(queue, child)
							end
						end
					end
					return visited
				end
				-- Attributes on the parts and models inside a tool, such as Tool.Handle.
				local function addDescendantAttrs(container, limit, caps)
					local count = 0
					for _, item in ipairs(container:GetDescendants()) do
						if count >= limit then
							break
						end
						if not isValueClass(item.ClassName) then
							count += 1
							local attrs = attrsOf(item)
							if attrs then
								addCounterEntries(entries, item, attrs, nil, caps)
							end
						end
					end
				end
				for _, tool in ipairs(tools) do
					local toolCaps = { byKey = {}, list = {} }
					addCounterEntries(entries, tool, attrsOf(tool), valueItems(tool, true), toolCaps)
					addDescendantAttrs(tool, 120, toolCaps)
				end
				if backpack then
					addCounterEntries(entries, backpack, attrsOf(backpack), valueItems(backpack, false, 60))
				end
				local playerItems = valueItems(player, false)
				local leaderstats = player:FindFirstChild("leaderstats")
				if leaderstats then
					addItems(playerItems, leaderstats, true, 200)
				end
				-- Some games keep ammo in a small folder under the player, such as Stats or Values.
				for _, child in ipairs(player:GetChildren()) do
					local class = child.ClassName
					if (class == "Folder" or class == "Configuration") and child.Name ~= "leaderstats" then
						addItems(playerItems, child, true, 200)
					end
				end
				-- A HUD may keep ammo in a value under PlayerGui, such as an Ammo StringValue.
				-- Each ScreenGui gets its own small budget, so one big GUI cannot hide the HUD.
				local playerGui = player:FindFirstChildOfClass("PlayerGui")
				if playerGui then
					addItems(playerItems, playerGui, false)
					local treeBudget = 720
					for _, screen in ipairs(playerGui:GetChildren()) do
						if treeBudget <= 0 then
							break
						end
						if not isValueClass(screen.ClassName) then
							treeBudget -= addTreeItems(playerItems, screen, 120)
						end
					end
				end
				addCounterEntries(entries, player, attrsOf(player), playerItems)
				if character then
					local humanoid = character:FindFirstChildOfClass("Humanoid")
					local charItems = {}
					addItems(charItems, character, false)
					for _, child in ipairs(character:GetChildren()) do
						local class = child.ClassName
						if not isValueClass(class) and child ~= humanoid and not child:IsA("Tool") then
							addItems(charItems, child, true, 150)
						end
					end
					-- Character items come first so their caps are in the pool for the
					-- Humanoid and the part attributes below.
					local charCaps = { byKey = {}, list = {} }
					addCounterEntries(entries, character, attrsOf(character), charItems, charCaps)
					if humanoid then
						addCounterEntries(entries, humanoid, attrsOf(humanoid), valueItems(humanoid, true, 40), charCaps)
					end
					local attrBudget = 80
					for _, child in ipairs(character:GetChildren()) do
						local class = child.ClassName
						if not isValueClass(class) and child ~= humanoid and not child:IsA("Tool") and attrBudget > 0 then
							attrBudget -= 1
							local childAttrs = attrsOf(child)
							if childAttrs then
								addCounterEntries(entries, child, childAttrs, nil, charCaps)
							end
							for _, item in ipairs(child:GetDescendants()) do
								if attrBudget <= 0 then
									break
								end
								if not isValueClass(item.ClassName) then
									attrBudget -= 1
									local itemAttrs = attrsOf(item)
									if itemAttrs then
										addCounterEntries(entries, item, itemAttrs, nil, charCaps)
									end
								end
							end
						end
					end
				end
			end)
			if not ok then
				entries = {}
				if not ammo.warned then
					ammo.warned = true
					pcall(warn, "[XTRAA] Ammo scan error: " .. tostring(problem))
				end
			end
		end
		ammo.entries = entries
		ammo.found = #entries
		-- The first counter names, shown on the status card so a failure is readable.
		local names = {}
		for index, entry in ipairs(entries) do
			if index > 5 then
				table.insert(names, "...")
				break
			end
			table.insert(names, entry.name or tostring(entry.object.Name))
		end
		ammo.foundText = table.concat(names, ", ")
	end

	V2.updateAmmo = function(dt)
		dt = dt or 0
		ammo.checkAccumulator = ammo.checkAccumulator + dt
		ammo.scanAccumulator = ammo.scanAccumulator + dt
		if ammo.checkAccumulator >= 0.15 then
			-- A swapped tool or a changed backpack needs a new scan. The check runs a
			-- few times a second, not every frame, so nothing is allocated per frame.
			ammo.checkAccumulator = 0
			local player = Players.LocalPlayer
			local character = player and player.Character
			local equipped = character and character:FindFirstChildOfClass("Tool") or nil
			local backpack = player and player:FindFirstChildOfClass("Backpack") or nil
			local backpackCount = backpack and #backpack:GetChildren() or 0
			if equipped ~= ammo.equippedTool or backpack ~= ammo.backpack or backpackCount ~= ammo.backpackCount then
				ammo.scanAccumulator = 2 -- scan on this same frame
			end
		end
		-- Tool swaps and backpack changes already force a scan above. This slower
		-- fallback catches a counter that the game adds to a tool later.
		if ammo.scanAccumulator >= 2 then
			ammo.scanAccumulator = 0
			V2.ammoScan()
			-- Show the new tool name and counter count right away.
			V2.refreshAmmoUi()
		end
		for _, entry in ipairs(ammo.entries) do
			local kind = entry.kind
			local current
			if kind == "attr" or kind == "attrtext" then
				current = entry.object:GetAttribute(entry.name)
			else
				current = entry.object.Value
			end
			if kind == "text" or kind == "attrtext" then
				if type(current) == "string" then
					local wanted = ammoTextWanted(current, entry.target)
					if wanted and wanted ~= current then
						if kind == "attrtext" then
							entry.object:SetAttribute(entry.name, wanted)
						else
							entry.object.Value = wanted
						end
						ammo.refills = ammo.refills + 1
					end
				end
			elseif type(current) == "number" and current < entry.target then
				if kind == "attr" then
					entry.object:SetAttribute(entry.name, entry.target)
				else
					entry.object.Value = entry.target
				end
				ammo.refills = ammo.refills + 1
			end
		end
	end

	-- --- Server Sync (developer test mode) ---------------------------------
	-- The refill loop above only changes counters on this client. Many games count
	-- ammo on the server and send the count in a FireServer call. While Server Sync
	-- is on, XTRAA wraps the game's namecall method and only looks at FireServer
	-- and InvokeServer calls: ammo numbers that match a tracked counter (or sit in
	-- an ammo-named field) are replaced with that counter's cap. Every other call
	-- goes through unchanged. When the switch is off, syncActive is false and the
	-- wrapper is a plain pass-through, so your remotes reach the game as before.
	local function ammoEntryValue(entry)
		local ok, value
		if entry.kind == "attr" or entry.kind == "attrtext" then
			ok, value = pcall(function()
				return entry.object:GetAttribute(entry.name)
			end)
		else
			ok, value = pcall(function()
				return entry.object.Value
			end)
		end
		if ok then
			return value
		end
		return nil
	end

	local function ammoSyncNumbers()
		-- Numbers a shot can send: the counter's value and one less. Counters without
		-- a real cap stay out: XTRAA would not know what number the server expects.
		local exact = {}
		for _, entry in ipairs(ammo.entries) do
			local target = entry.target
			if type(target) == "number" and target > 1 and target < V2.ammoDefault then
				local value = ammoEntryValue(entry)
				if type(value) == "string" then
					value = tonumber(string.match(value, "^%s*(%d+)"))
				end
				if type(value) == "number" and value >= 1 and value <= target then
					exact[value] = target
					if value >= 2 then
						exact[value - 1] = target
					end
				end
			end
		end
		return exact
	end

	local function ammoSyncText(text, exact, cap)
		if type(text) ~= "string" or #text > 24 then
			return nil
		end
		-- A pair like "30/90" fills its first number up to the second.
		local lead, first, sep, second, tail = string.match(text, "^(%s*)(%d+)(%s*[/|:]%s*)(%d+)(%s*)$")
		if first then
			local current, maximum = tonumber(first), tonumber(second)
			if current and maximum and current < maximum then
				return lead .. second .. sep .. second .. tail
			end
			return nil
		end
		local head, number, rest = string.match(text, "^(%s*)(%d+)(%s*)$")
		if number then
			local current = tonumber(number)
			if current and current >= 1 then
				local target = cap or exact[current]
				if target and target > current then
					return head .. tostring(target) .. rest
				end
			end
		end
		return nil
	end

	-- Rewrites the arguments of one outgoing remote call. Returns the packed
	-- arguments and true when something changed.
	local function ammoSyncRewrite(...)
		local args = table.pack(...)
		local exact = ammoSyncNumbers()
		local targetsByKey = {}
		for _, entry in ipairs(ammo.entries) do
			local key, target = entry.key, entry.target
			if key and type(target) == "number" and target > 1 and target < V2.ammoDefault then
				if targetsByKey[key] == nil or target > targetsByKey[key] then
					targetsByKey[key] = target
				end
			end
		end
		if next(exact) == nil and next(targetsByKey) == nil then
			return args, false
		end
		local changed = false

		local function capFor(family, norm, value, caps)
			local cap
			if caps then
				cap = caps[norm] or caps[family or norm] or caps["max" .. (family or norm)] or caps[(family or norm) .. "max"]
				if not cap and family and caps.max then
					-- An Ammo folder with Value and Max: the generic Max caps its counter.
					cap = caps.max
				end
			end
			if not cap and family then
				cap = targetsByKey[family]
			end
			if not cap then
				cap = targetsByKey[norm]
			end
			if not cap and type(value) == "number" then
				cap = exact[value]
			end
			return cap
		end

		-- One value: a number or text ammo. cap is the known cap or nil.
		local function rewriteLeaf(value, cap)
			if type(value) == "number" then
				if value >= 1 and value == math.floor(value) then
					local target = cap or exact[value]
					if target and target > value then
						changed = true
						return target
					end
				end
				return value
			end
			if type(value) == "string" then
				local newText = ammoSyncText(value, exact, cap)
				if newText then
					changed = true
					return newText
				end
			end
			return value
		end

		local rewriteTable
		function rewriteTable(tbl, outerFamily, depth)
			-- Caps named in this table: MaxAmmo, AmmoMax, ClipSize, Max, ...
			local caps = {}
			for name, value in pairs(tbl) do
				if type(name) == "string" and type(value) == "number" then
					if ammoNameKind(name) == "max" then
						local norm = ammoKey(name)
						if caps[norm] == nil then
							caps[norm] = value
						end
					end
				end
			end
			for name, value in pairs(tbl) do
				if type(name) == "string" then
					local norm = ammoKey(name)
					local kind = ammoNameKind(name)
					if kind == "count" then
						if type(value) == "table" and depth < 2 then
							-- An ammo-named folder such as Ammo = { Value = 5, Max = 30 }.
							rewriteTable(value, norm, depth + 1)
						elseif type(value) == "number" or type(value) == "string" then
							local family = outerFamily or norm
							local newValue = rewriteLeaf(value, capFor(family, norm, value, caps))
							if newValue ~= value then
								tbl[name] = newValue
							end
						end
					elseif AMMO_GENERIC_COUNT[norm] then
						if outerFamily and (type(value) == "number" or type(value) == "string") then
							local newValue = rewriteLeaf(value, capFor(outerFamily, norm, value, caps))
							if newValue ~= value then
								tbl[name] = newValue
							end
						elseif type(value) == "table" and depth < 2 then
							rewriteTable(value, outerFamily, depth + 1)
						end
					elseif not AMMO_GENERIC_MAX[norm] and type(value) == "table" and depth < 2 then
						rewriteTable(value, outerFamily, depth + 1)
					end
				elseif depth < 2 then
					-- Array payloads: values are positional, matched like direct arguments.
					if type(value) == "number" or type(value) == "string" then
						local newValue = rewriteLeaf(value, nil)
						if newValue ~= value then
							tbl[name] = newValue
						end
					elseif type(value) == "table" then
						rewriteTable(value, nil, depth + 1)
					end
				end
			end
		end

		for index = 1, args.n do
			local value = args[index]
			if type(value) == "number" or type(value) == "string" then
				local newValue = rewriteLeaf(value, nil)
				if newValue ~= value then
					args[index] = newValue
				end
			elseif type(value) == "table" then
				rewriteTable(value, nil, 1)
			end
		end
		if changed then
			ammo.syncRewrites = ammo.syncRewrites + 1
		end
		return args, changed
	end

	local function installAmmoSync()
		if ammo.syncInstalled then
			return ammo.syncAvailable
		end
		ammo.syncInstalled = true
		if type(hookmetamethod) ~= "function" or type(getnamecallmethod) ~= "function" then
			ammo.syncAvailable = false
			return false
		end
		-- Raw copy of the game's namecall before the hook is placed: if an executor
		-- installs the hook but returns no original function, calls still pass through.
		local rawNamecall = nil
		pcall(function()
			local meta = getmetatable(game)
			if type(meta) == "table" then
				rawNamecall = rawget(meta, "__namecall")
			end
		end)
		local original = nil
		local function passThrough(self, method, ...)
			if type(original) == "function" then
				return original(self, ...)
			end
			if type(rawNamecall) == "function" then
				return rawNamecall(self, ...)
			end
			if type(method) == "string" then
				local ok, direct = pcall(function()
					return self[method]
				end)
				if ok and type(direct) == "function" then
					return direct(self, ...)
				end
			end
			return nil
		end
		local wrapper = function(self, ...)
			local method = getnamecallmethod()
			if not ammo.syncActive then
				return passThrough(self, method, ...)
			end
			if method ~= "FireServer" and method ~= "InvokeServer" then
				return passThrough(self, method, ...)
			end
			-- A rewrite problem must never stop the remote call itself.
			local ok, args, changed = pcall(ammoSyncRewrite, ...)
			if ok and changed then
				return passThrough(self, method, table.unpack(args, 1, args.n))
			end
			return passThrough(self, method, ...)
		end
		if type(newcclosure) == "function" then
			local wrapOk, wrapped = pcall(newcclosure, wrapper)
			if wrapOk and type(wrapped) == "function" then
				wrapper = wrapped
			end
		end
		local ok = pcall(function()
			original = hookmetamethod(game, "__namecall", wrapper)
		end)
		ammo.syncAvailable = ok and type(original) == "function"
		return ammo.syncAvailable
	end

	V2.refreshAmmoUi = function()
		if not V2.ammoUi.status then
			return
		end
		local function setRow(entry, value, on)
			if entry.value.Text ~= value then
				entry.value.Text = value
			end
			local color = on and theme.AccentSoft or P.Subtext
			if entry.value.TextColor3 ~= color then
				entry.value.TextColor3 = color
			end
		end
		local on = state.infAmmo == true
		setRow(V2.ammoUi.status, on and "On" or "Off", on)
		local syncOn = on and state.infAmmoSync == true and ammo.syncAvailable == true
		local syncText = "Off"
		if on then
			if state.infAmmoSync ~= true then
				syncText = "Off"
			elseif syncOn then
				syncText = "On (" .. tostring(ammo.syncRewrites) .. " calls)"
			else
				syncText = "Not available"
			end
		end
		if V2.ammoUi.sync then
			setRow(V2.ammoUi.sync, syncText, syncOn)
		end
		setRow(V2.ammoUi.tool, on and ammo.equippedName or "None", on and ammo.equippedTool ~= nil)
		setRow(V2.ammoUi.counters, on and (tostring(ammo.found) .. " found") or "0 found", on and ammo.found > 0)
		setRow(V2.ammoUi.refills, on and tostring(ammo.refills) or "0", on and ammo.refills > 0)
		if V2.ammoUi.foundList then
			local listText
			if not on then
				listText = "Counters found appear here while the switch is on."
			elseif ammo.found == 0 then
				listText = "No counters found. This game may keep ammo in its own script code."
			else
				listText = "Counters: " .. ammo.foundText
			end
			if V2.ammoUi.foundList.Text ~= listText then
				V2.ammoUi.foundList.Text = listText
			end
		end
	end

	V2.syncAmmo = function()
		if state.infAmmo then
			ammo.refills = 0
			ammo.syncRewrites = 0
			ammo.scanAccumulator = 2
			ammo.checkAccumulator = 1
			local syncWanted = state.infAmmoSync == true
			if syncWanted then
				installAmmoSync()
			end
			-- Turned off: syncActive goes false and every remote call passes through.
			ammo.syncActive = syncWanted and ammo.syncAvailable == true
			V2.updateAmmo(0)
		else
			ammo.entries = {}
			ammo.found = 0
			ammo.refills = 0
			ammo.syncActive = false
			ammo.syncRewrites = 0
			ammo.equippedName = "None"
			ammo.equippedTool = nil
			ammo.backpack = nil
			ammo.backpackCount = 0
			ammo.scanAccumulator = 0
			ammo.checkAccumulator = 0
		end
		V2.refreshAmmoUi()
	end

	-- Stop rewrites at once when the script is closed: the wrapper stays a pass-through.
	V2.stopAmmo = function()
		ammo.syncActive = false
		ammo.entries = {}
		ammo.found = 0
		ammo.refills = 0
		ammo.syncRewrites = 0
	end
end

-- ============================================================================
-- UI refresh functions: status, theme buttons, previews, save status, FPS
-- ============================================================================
refreshStatusUi = function()
	local visualsOn = state.highlightsEnabled or state.nameTagsEnabled
	local worldOn = V2.worldActive()
	local anyOn = state.espEnabled or state.tracersEnabled or visualsOn or worldOn or state.aimbotEnabled or state.triggerEnabled or state.infAmmo

	if SHELL.status then
		SHELL.status.Text = anyOn and "Status: Active" or "Status: Ready"
		SHELL.status.TextColor3 = anyOn and theme.AccentSoft or P.Subtext
	end
	if SHELL.statusDot then
		local sideDotColor = anyOn and theme.Accent2 or P.Green
		SHELL.statusDot.BackgroundColor3 = sideDotColor
		SHELL.statusHalo.BackgroundColor3 = sideDotColor
	end
	if SHELL.headerStatus then
		local headerDotColor = anyOn and theme.Accent2 or P.Green
		SHELL.headerStatus.Text = anyOn and "Active" or "Ready"
		SHELL.headerStatus.TextColor3 = anyOn and theme.AccentSoft or P.Green
		SHELL.headerDot.BackgroundColor3 = headerDotColor
		SHELL.headerHalo.BackgroundColor3 = headerDotColor
	end
	if SHELL.miniStatus then
		SHELL.miniStatus.Text = anyOn and "Active" or "Ready"
		SHELL.miniStatus.TextColor3 = anyOn and theme.AccentSoft or P.Green
		local dotColor = anyOn and theme.Accent2 or P.Green
		SHELL.miniDot.BackgroundColor3 = dotColor
		SHELL.miniHalo.BackgroundColor3 = dotColor
	end

	V2.refreshInspectRows()

	if V2.reg.aboutValues.theme then
		V2.reg.aboutValues.theme.Text = theme.Name
	end
	if V2.reg.aboutValues.scale then
		V2.reg.aboutValues.scale.Text = tostring(state.uiScale) .. "%"
	end
	if V2.overview and V2.overview.refreshStatus then
		V2.overview.refreshStatus()
	end
end

refreshThemeButtons = function()
	for themeKey, entry in pairs(V2.reg.themeButtons) do
		local active = state.theme == themeKey
		entry.button.BackgroundColor3 = active and mixColor(P.Tile, theme.Accent, 0.24) or P.Tile
		entry.stroke.Color = active and theme.Accent or P.Border
		entry.stroke.Transparency = active and 0.25 or 0.9
		entry.stroke.Thickness = active and 1.5 or 1
		entry.check.BackgroundTransparency = active and 0 or 1
		entry.name.TextColor3 = active and P.White or P.Text
	end
	if V2.reg.themeNameLabel then
		V2.reg.themeNameLabel.Text = theme.Name .. " theme"
	end
end

-- Recent activity line on the Overview dashboard ----------------------------------
V2.activityText = function(key, value)
	local labels = {
		espEnabled = "Player ESP",
		espPlayers = "ESP players",
		espBots = "ESP bots",
		boxStyle = "ESP box style",
		showName = "ESP names",
		showDistance = "ESP distance",
		showHealthBar = "ESP health bar",
		showHealthPercent = "ESP health percent",
		teamColors = "ESP team colors",
		espColor = "ESP color",
		maxDistance = "ESP range",
		aimbotEnabled = "Aimbot",
		aimPlayers = "Aim players",
		aimBots = "Aim bots",
		aimKey = "Aim key",
		aimToggle = "Aim toggle mode",
		aimPart = "Aim target part",
		aimPriority = "Aim target priority",
		aimTeamCheck = "Aim team check",
		aimWallCheck = "Aim wall check",
		aimShowFov = "Aim FOV circle",
		aimHighlight = "Aim target highlight",
		aimFov = "Aim FOV",
		aimSmoothness = "Aim smoothness",
		aimMaxDistance = "Aim range",
		triggerEnabled = "Trigger bot",
		triggerKey = "Trigger key",
		triggerFov = "Trigger area",
		triggerRange = "Trigger range",
		triggerDelay = "Trigger delay",
		triggerCooldown = "Trigger cooldown",
		triggerLos = "Trigger line of sight",
		tracersEnabled = "Tracers",
		tracerStart = "Tracer start",
		tracerThickness = "Tracer width",
		tracerMaxRangeOnly = "Tracer range limit",
		tracerFade = "Tracer fade",
		tracerColor = "Tracer color",
		highlightsEnabled = "Highlights",
		highlightColor = "Highlight color",
		highlightTransparency = "Highlight transparency",
		highlightOutline = "Highlight outline",
		nameTagsEnabled = "Name tags",
		nameTagDistance = "Name tag distance",
		nameTagScale = "Name tag scale",
		worldFullbright = "World fullbright",
		worldClockEnabled = "World clock",
		worldClockTime = "World clock",
		worldFovEnabled = "World FOV",
		worldFov = "World FOV",
		worldFogEnabled = "World fog",
		worldFogStart = "World fog start",
		worldFogEnd = "World fog end",
		infAmmo = "Infinite ammo",
		infAmmoSync = "Ammo server sync",
		uiScale = "UI scale",
		animations = "Animations",
		theme = "Theme",
		startMinimized = "Start minimized",
		welcomeToast = "Welcome message",
	}
	local name = labels[key]
	if not name then
		return nil
	end
	if key == "theme" then
		local definition = THEMES[value]
		return "Theme: " .. (definition and definition.Name or tostring(value))
	elseif key == "uiScale" then
		return "UI scale: " .. tostring(value) .. "%"
	elseif key == "maxDistance" then
		return "ESP range: " .. tostring(value) .. " studs"
	elseif key == "aimFov" then
		return "Aim FOV: " .. tostring(value) .. "\u{00B0}"
	elseif key == "aimSmoothness" then
		return "Aim smoothness: " .. tostring(value) .. "%"
	elseif key == "aimMaxDistance" then
		return "Aim range: " .. tostring(value) .. " studs"
	elseif key == "triggerFov" then
		return "Trigger area: " .. tostring(value) .. " px"
	elseif key == "triggerRange" then
		return "Trigger range: " .. tostring(value) .. " studs"
	elseif key == "triggerDelay" or key == "triggerCooldown" then
		return name .. ": " .. string.format("%.2f s", (tonumber(value) or 0) / 1000)
	elseif key == "triggerKey" then
		local triggerNames = { None = "Always", F = "F", G = "G", T = "T", LeftAlt = "Left Alt" }
		return "Trigger key: " .. (triggerNames[value] or tostring(value))
	elseif key == "aimKey" then
		local aimNames = { Mouse2 = "Right Mouse", E = "E", Q = "Q", LeftAlt = "Left Alt" }
		return "Aim key: " .. (aimNames[value] or tostring(value))
	elseif key == "aimPart" then
		return "Aim target: " .. tostring(value)
	elseif key == "aimPriority" then
		local priorityNames = { Crosshair = "Crosshair", Distance = "Nearest", Health = "Low HP" }
		return "Aim priority: " .. (priorityNames[value] or tostring(value))
	elseif key == "highlightTransparency" or key == "nameTagScale" then
		return name .. ": " .. tostring(value) .. "%"
	elseif key == "worldClockTime" then
		return "Clock: " .. string.format("%02d:00", value)
	elseif key == "worldFov" then
		return "FOV: " .. tostring(value) .. "\u{00B0}"
	elseif key == "worldFogStart" or key == "worldFogEnd" then
		return name .. ": " .. tostring(value) .. " studs"
	elseif key == "espColor" or key == "tracerColor" or key == "highlightColor" then
		return name .. " changed"
	elseif type(value) == "boolean" then
		return name .. (value and ": on" or ": off")
	end
	return name .. " changed"
end
V2.logActivity = function(key, value)
	local text = V2.activityText(key, value)
	if not text then
		return
	end
	if V2.reg.recentLabel then
		V2.reg.recentLabel.Text = text
		V2.reg.recentLabel.TextColor3 = P.Ice
	end
	if loaded and V2.logEvent then
		local interfaceUpdate = key == "theme" or key == "uiScale" or key == "animations"
		V2.logEvent(text, interfaceUpdate and "nav" or "change")
	end
end

refreshTracerPreview = function()
	if not V2.reg.tracerPreviewLine or not V2.reg.tracerPreviewDot then
		return
	end
	local starts = {
		Center = { x = 242, y = 75 },
		Bottom = { x = 242, y = 150 },
		BottomLeft = { x = 0, y = 150 },
	}
	local startPoint = starts[state.tracerStart] or starts.Bottom
	local endX, endY = 372, 48
	local dx, dy = endX - startPoint.x, endY - startPoint.y
	local length = math.sqrt(dx * dx + dy * dy)
	local color = hexColor(state.tracerColor)

	V2.reg.tracerPreviewLine.BackgroundColor3 = color
	V2.reg.tracerPreviewLine.Size = UDim2.fromOffset(length, state.tracerThickness)
	V2.reg.tracerPreviewLine.Position = UDim2.fromOffset((startPoint.x + endX) / 2, (startPoint.y + endY) / 2)
	V2.reg.tracerPreviewLine.Rotation = math.deg(math.atan2(dy, dx))
	V2.reg.tracerPreviewDot.BackgroundColor3 = color
	V2.reg.tracerPreviewDot.Position = UDim2.fromOffset(endX, endY)
	if V2.reg.tracerPreviewStart then
		V2.reg.tracerPreviewStart.BackgroundColor3 = color
		V2.reg.tracerPreviewStart.Position = UDim2.fromOffset(startPoint.x, startPoint.y)
	end
	if V2.reg.tracerColorBar then
		V2.reg.tracerColorBar.BackgroundColor3 = color
		local ink = (0.299 * color.R + 0.587 * color.G + 0.114 * color.B) > 0.6 and P.Dark or P.White
		if V2.reg.tracerColorTag then
			V2.reg.tracerColorTag.TextColor3 = ink
		end
		if V2.reg.tracerColorHex then
			V2.reg.tracerColorHex.TextColor3 = ink
			V2.reg.tracerColorHex.Text = "#" .. tostring(state.tracerColor)
		end
	end
end

refreshPreview = function()
	if not V2.reg.preview.boxFull then
		return
	end
	local espColor = hexColor(state.espColor)
	local boxColor = state.teamColors and Color3.fromRGB(56, 189, 248) or espColor
	local espOn = state.espEnabled

	-- Highlight glow + silhouette tint
	local highlightColor = hexColor(state.highlightColor)
	local fillAlpha = state.highlightTransparency / 100
	V2.reg.preview.glow.Visible = state.highlightsEnabled
	if state.highlightsEnabled then
		V2.reg.preview.glow.BackgroundColor3 = highlightColor
		V2.reg.preview.glow.BackgroundTransparency = math.clamp(0.42 + fillAlpha * 0.56, 0.05, 0.98)
		V2.reg.preview.glowStroke.Color = highlightColor
		V2.reg.preview.glowStroke.Transparency = state.highlightOutline and 0.1 or 1
		local tint = mixColor(V2.reg.preview.baseColor, highlightColor, 0.3 + 0.45 * (1 - fillAlpha))
		for _, part in ipairs(V2.reg.preview.parts) do
			part.BackgroundColor3 = tint
		end
	else
		for _, part in ipairs(V2.reg.preview.parts) do
			part.BackgroundColor3 = V2.reg.preview.baseColor
		end
	end

	-- ESP box styles
	V2.reg.preview.boxFull.Visible = espOn and state.boxStyle == "Full"
	V2.reg.preview.boxStroke.Color = boxColor
	V2.reg.preview.boxStroke.Transparency = 0.05
	for index = 1, 4 do
		local corner = V2.reg.preview.corners[index]
		corner.frame.Visible = espOn and state.boxStyle == "Corners"
		for _, bar in ipairs(corner.bars) do
			bar.BackgroundColor3 = boxColor
		end
	end

	-- Labels: ESP labels and/or world name tag settings drive the sample labels
	local nameVisible = (espOn and state.showName) or state.nameTagsEnabled
	local distVisible = (espOn and state.showDistance) or (state.nameTagsEnabled and state.nameTagDistance)
	local tagScale = state.nameTagScale / 100
	V2.reg.preview.name.Visible = nameVisible
	V2.reg.preview.name.TextSize = state.nameTagsEnabled and math.clamp(math.floor(12 * tagScale + 0.5), 8, 18) or 12
	V2.reg.preview.dist.Visible = distVisible
	V2.reg.preview.dist.TextSize = state.nameTagsEnabled and math.clamp(math.floor(10 * tagScale + 0.5), 8, 16) or 10

	V2.reg.preview.healthBg.Visible = espOn and state.showHealthBar
	V2.reg.preview.healthText.Visible = espOn and state.showHealthBar and state.showHealthPercent

	-- Summary rows
	local summaryOn = {
		state.espEnabled,
		state.highlightsEnabled,
		state.nameTagsEnabled,
		state.tracersEnabled,
	}
	for index = 1, #V2.reg.preview.summaryLabels do
		local valueLabel = V2.reg.preview.summaryLabels[index]
		local on = summaryOn[index]
		valueLabel.Text = on and "Active" or "Hidden"
		valueLabel.TextColor3 = on and theme.AccentSoft or P.Muted
	end
end

refreshSaveStatus = function()
	if not V2.reg.saveStatusLabel then
		return
	end
	if dirty then
		V2.reg.saveStatusLabel.Text = "Unsaved changes. Press Save Settings to keep them."
		V2.reg.saveStatusLabel.TextColor3 = P.Amber
	elseif lastSaveMessage then
		V2.reg.saveStatusLabel.Text = lastSaveMessage
		V2.reg.saveStatusLabel.TextColor3 = P.Green
	else
		V2.reg.saveStatusLabel.Text = "All changes saved."
		V2.reg.saveStatusLabel.TextColor3 = P.Green
	end
end


function V2.sessionInfo()
	local hasGethui = type(gethui) == "function"
	local hasFiles = type(writefile) == "function" and type(readfile) == "function"
	local hasClipboard = type(setclipboard) == "function"
	local hasGetgenv = type(getgenv) == "function"
	local hasProtect = type(protectgui) == "function" or (type(syn) == "table" and (type(syn.protect_gui) == "function" or type(syn.protectgui) == "function"))
	local apiParts = {}
	if hasGethui then
		table.insert(apiParts, "gethui")
	end
	if hasFiles then
		table.insert(apiParts, "files")
	end
	if hasClipboard then
		table.insert(apiParts, "clipboard")
	end
	if hasProtect then
		table.insert(apiParts, "protect")
	end
	if #apiParts == 0 then
		table.insert(apiParts, "basic")
	end
	local parentName = "Unknown"
	if guiParent then
		local ok, name = pcall(function()
			return guiParent.Name
		end)
		if ok and type(name) == "string" and name ~= "" then
			parentName = name
		end
	end
	return {
		apisLong = table.concat(apiParts, ", "),
		apis = table.concat(apiParts, " + "),
		parent = parentName,
		hasFiles = hasFiles,
		hasGethui = hasGethui,
		hasClipboard = hasClipboard,
		hasGetgenv = hasGetgenv,
		hasProtect = hasProtect,
		apiName = hasGetgenv and "getgenv().XTRAA" or "_G.XTRAA",
	}
end

function V2.refreshSessionUi()
	local info = V2.sessionInfo()
	if V2.sessionValues.apis then
		V2.sessionValues.apis.Text = info.apis
		V2.sessionValues.parent.Text = info.parent
		V2.sessionValues.config.Text = CONFIG.ConfigFile .. (info.hasFiles and "  (file)" or "  (session)")
		V2.sessionValues.saveMode.Text = info.hasFiles and "File" or "Session only"
		V2.sessionValues.saveMode.TextColor3 = info.hasFiles and P.Green or P.Amber
		V2.sessionValues.loadTime.Text = string.format("%.1f s", LOADING.duration)
		V2.sessionValues.api.Text = info.apiName
	end
end

function V2.sessionSummaryText()
	local info = V2.sessionInfo()
	local lines = {
		CONFIG.Name .. " " .. CONFIG.Tag .. " v" .. CONFIG.Version,
		"Executor APIs: " .. info.apisLong,
		"getgenv: " .. (info.hasGetgenv and "yes" or "no"),
		"gethui: " .. (info.hasGethui and "yes" or "no"),
		"writefile/readfile: " .. (info.hasFiles and "yes" or "no"),
		"setclipboard: " .. (info.hasClipboard and "yes" or "no"),
		"protectgui: " .. (info.hasProtect and "yes" or "no"),
		"GUI parent: " .. info.parent,
		"Config file: " .. CONFIG.ConfigFile .. (info.hasFiles and " (file)" or " (session only)"),
		"Loading time: " .. string.format("%.1f s", LOADING.duration),
		"Theme: " .. theme.Name,
		"UI scale: " .. tostring(state.uiScale) .. "%",
		"Console API: " .. info.apiName,
	}
	return table.concat(lines, "\n")
end

table.insert(themeRefreshers, function()
	refreshStatusUi()
	V2.refreshWorldUi()
	V2.refreshAmmoUi()
end)

-- ============================================================================
-- Live FPS counter (feeds the Overview performance card)
-- ============================================================================
updateFps = function(fps, seed)
	local rounded = math.clamp(math.floor(fps + 0.5), 0, 999)
	if V2.overview and V2.overview.setFps then
		V2.overview.setFps(rounded, fps, seed)
	end
end
-- ============================================================================
-- Player data and ESP / Tracers / Highlights / Name tags
-- ============================================================================
-- True while the part is still under the character. A part that was swapped out or
-- streamed out has no parent (or another parent) any more.
local function partInsideCharacter(part, character)
	local node = part.Parent
	while node ~= nil and node ~= character do
		node = node.Parent
	end
	return node == character
end
-- True while the instance is in Workspace. A character moved into a lobby folder or
-- storage (round intermission) or destroyed is not in the world any more.
local function inWorkspace(instance)
	local node = instance
	while node ~= nil and node ~= Workspace do
		node = node.Parent
	end
	return node == Workspace
end
-- The root part of a character. The HumanoidRootPart wins (or the Humanoid's own
-- RootPart). PrimaryPart is used only when neither exists, and only while it is
-- still under the character: a game can point PrimaryPart at a helper part, at a
-- part outside the body or at an old part, and the box would then be built around
-- that part.
local function characterRootPart(character, humanoid)
	local root = character:FindFirstChild("HumanoidRootPart") or (humanoid and humanoid.RootPart)
	if root ~= nil and partInsideCharacter(root, character) then
		return root
	end
	local primary = character.PrimaryPart
	if primary ~= nil and partInsideCharacter(primary, character) then
		return primary
	end
	return nil
end
-- The point a character is measured from. A character that is still spawning can
-- be missing its root part and head for a moment, so fall back to any BasePart.
-- A model with no BasePart has no real position yet: there is no pivot guess,
-- because a model pivot can still sit at the origin or at an old spawn point.
local function characterAnchor(character, humanoid)
	if not character then
		return nil, nil
	end
	local part = characterRootPart(character, humanoid)
	if part == nil then
		part = character:FindFirstChild("Head")
	end
	if part == nil then
		for _, item in ipairs(character:GetDescendants()) do
			if item:IsA("BasePart") then
				part = item
				break
			end
		end
	end
	if part then
		return part, part.Position
	end
	return nil, nil
end

-- Live position and parts of one character, for a player or a bot.
-- "into" is an optional table to refill, so the ESP loop can reuse one info table
-- per player instead of making a new table every frame.
local function characterInfo(character, humanoid, otherPlayer, entityId, name, into)
	local camera = Workspace.CurrentCamera
	local cameraPosition = camera and camera.CFrame.Position or Vector3.new(0, 0, 0)
	local root = character and characterRootPart(character, humanoid)
	local head = character and character:FindFirstChild("Head")
	local anchorPos = nil
	local anchorPart = root or head
	if anchorPart then
		anchorPos = anchorPart.Position
	elseif character then
		_, anchorPos = characterAnchor(character, humanoid)
	end
	local distance = math.huge
	if anchorPos then
		distance = (anchorPos - cameraPosition).Magnitude
	end
	local info = into or {}
	info.player = otherPlayer
	info.id = entityId
	info.name = name
	info.character = character
	info.humanoid = humanoid
	info.root = root
	info.head = head
	info.anchorPos = anchorPos
	info.distance = distance
	info.alive = humanoid ~= nil and humanoid.Health > 0
	return info
end

-- The current and former character model of each player. A round change can leave
-- the old body in Workspace with a live Humanoid: that body is never an NPC bot.
-- Weak keys: models and players can leave for good.
local seenCharacters = setmetatable({}, { __mode = "k" })
local formerCharacters = setmetatable({}, { __mode = "k" })
local function noteCharacter(otherPlayer)
	local current = otherPlayer.Character
	local previous = seenCharacters[otherPlayer]
	if previous ~= current then
		seenCharacters[otherPlayer] = current
		if previous ~= nil then
			formerCharacters[previous] = true
		end
		if current ~= nil then
			formerCharacters[current] = nil
		end
	end
end

function V2.playerInfo(otherPlayer, into)
	noteCharacter(otherPlayer)
	local character = otherPlayer.Character
	-- A character moved out of Workspace (a lobby folder, storage) or destroyed is
	-- not in the world: report no character, so no marker is built from its old parts.
	if character ~= nil and not inWorkspace(character) then
		character = nil
	end
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return characterInfo(character, humanoid, otherPlayer, otherPlayer.UserId, otherPlayer.DisplayName, into)
end

-- Bots: Models under Workspace that have their own Humanoid and are not player
-- characters. The list is rebuilt once a second. Bot ids are negative, so they
-- never collide with player UserIds or with the per-player tracer switches.
local botList = {}
local botIds = setmetatable({}, { __mode = "k" })
local nextBotId = 0
-- Pooled info tables for otherEntities(), keyed by player UserId or bot id.
local entityInfo = {}

local function botEntityId(character)
	local id = botIds[character]
	if id == nil then
		nextBotId -= 1
		id = nextBotId
		botIds[character] = id
	end
	return id
end

	local function botName(character, humanoid)
		local name = humanoid and humanoid.DisplayName
		if type(name) == "string" and name ~= "" then
			return name
		end
		return character.Name
	end

	-- True when the model is a real player's character (or the check failed): such a
	-- model is never a bot, even if the bot list still holds it from an earlier scan.
	local function ownedByPlayer(character)
		local ok, owner = pcall(function()
			return Players:GetPlayerFromCharacter(character)
		end)
		return not ok or owner ~= nil
	end

	-- The live Humanoid of a character. A reused rig can keep an old dead Humanoid
	-- next to the new one: the first Humanoid found would then hide the character.
	local function liveHumanoid(character, first)
		if first ~= nil and first.Health > 0 then
			return first
		end
		local pick = first
		for _, child in ipairs(character:GetChildren()) do
			if child:IsA("Humanoid") then
				if child.Health > 0 then
					return child
				end
				pick = pick or child
			end
		end
		return pick
	end

refreshBotCharacters = function()
	local found = {}
	-- Note the current character of every player first, so a body left behind by a
	-- respawn or a round change is already known as a former character below.
	for _, otherPlayer in ipairs(Players:GetPlayers()) do
		noteCharacter(otherPlayer)
	end
	-- First in, first out: the top levels of Workspace are always checked before
	-- deep subtrees, so a map full of models cannot push a bot folder out of the scan.
	local queue = { Workspace }
	local head = 1
	local visited = 0
	while head <= #queue and visited < 4000 do
		local node = queue[head]
		head += 1
		visited += 1
		for _, child in ipairs(node:GetChildren()) do
			if child:IsA("Model") then
				local humanoid = child:FindFirstChildOfClass("Humanoid")
				if humanoid then
					-- A character rig has a root part or a head. Karts and seats also carry
					-- a Humanoid, but they are not characters.
					if (child:FindFirstChild("HumanoidRootPart") or child:FindFirstChild("Head"))
						and not ownedByPlayer(child) and not formerCharacters[child] then
						table.insert(found, { character = child, humanoid = humanoid })
					end
				else
					table.insert(queue, child)
				end
			elseif child:IsA("Folder") or child:IsA("Actor") then
				table.insert(queue, child)
			end
		end
	end
	-- Known bots that left Workspace (round intermission, lobby folder) stay on the
	-- list for two more scans while their model exists, so they show again on the
	-- first frame they are back in Workspace.
	for _, bot in ipairs(botList) do
		local character = bot.character
		if not inWorkspace(character) and character.Parent ~= nil and not ownedByPlayer(character)
			and not formerCharacters[character]
			and (character:FindFirstChild("HumanoidRootPart") or character:FindFirstChild("Head")) then
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			local away = (bot.awayScans or 0) + 1
			if humanoid ~= nil and away <= 2 then
				bot.awayScans = away
				bot.humanoid = humanoid
				table.insert(found, bot)
			end
		end
	end
	botList = found
	-- Bot ids are tied to models that can leave Workspace: drop their pooled info.
	for id in pairs(entityInfo) do
		if id < 0 then
			entityInfo[id] = nil
		end
	end
end

-- The one rule for "bots are needed": the same switches that add bots to the ESP
-- list and the aimbot target list decide when the workspace is scanned for them.
-- True while any feature needs the NPC bot list (and bot entries in updateESP).
V2.botsNeeded = function()
	return (state.espEnabled and state.espBots) or state.tracersEnabled or state.highlightsEnabled
		or state.nameTagsEnabled or (state.aimbotEnabled and state.aimBots) or state.triggerEnabled
		or state.hitMarkersEnabled or state.killFeedEnabled
		or ((state.espSkeleton or state.espArrows) and state.espBots)
end

local function otherPlayers()
	local list = {}
	for _, otherPlayer in ipairs(Players:GetPlayers()) do
		if otherPlayer ~= player then
			table.insert(list, V2.playerInfo(otherPlayer))
		end
	end
	table.sort(list, function(a, b)
		if a.distance == b.distance then
			return a.id < b.id
		end
		return a.distance < b.distance
	end)
	return list
end

-- Everything ESP and the aimbot can act on: other players and/or bots. The list
-- and the info tables (entityInfo, declared with the bot list) are reused, so a
-- frame of ESP makes no new tables for players that were in the last frame. The two
-- callers take turns, and neither keeps the list after its own loop.
local entityList = {}
local function otherEntities(includePlayers, includeBots)
	table.clear(entityList)
	if includePlayers then
		for _, otherPlayer in ipairs(Players:GetPlayers()) do
			if otherPlayer ~= player then
				local id = otherPlayer.UserId
				local info = id ~= nil and entityInfo[id] or nil
				if info == nil then
					info = {}
					if id ~= nil then
						entityInfo[id] = info
					end
				end
				table.insert(entityList, V2.playerInfo(otherPlayer, info))
			end
		end
	end
	if includeBots then
		local ownCharacter = player.Character
		for _, bot in ipairs(botList) do
			local character = bot.character
			-- Check again on every pass: the list is up to one second old, and in that
			-- time a model can become a real player's character, leave Workspace, or
			-- get a reloaded rig with another Humanoid.
			if character ~= ownCharacter and character.Parent ~= nil and inWorkspace(character)
				and not ownedByPlayer(character) and not formerCharacters[character] then
				local humanoid = bot.humanoid
				if humanoid == nil or not partInsideCharacter(humanoid, character) then
					humanoid = character:FindFirstChildOfClass("Humanoid")
				end
				if humanoid ~= nil and humanoid.Health <= 0 then
					humanoid = liveHumanoid(character, humanoid)
				end
				if humanoid ~= nil then
					local id = botEntityId(character)
					local info = entityInfo[id]
					if info == nil then
						info = {}
						entityInfo[id] = info
					end
					table.insert(entityList, characterInfo(character, humanoid, nil, id, botName(character, humanoid), info))
				end
			end
		end
	end
	table.sort(entityList, function(a, b)
		if a.distance == b.distance then
			return a.id < b.id
		end
		return a.distance < b.distance
	end)
	return entityList
end

local function teamColorOf(otherPlayer)
	local team = otherPlayer.Team
	if team then
		local ok, color = pcall(function()
			return team.TeamColor.Color
		end)
		if ok and typeof(color) == "Color3" then
			return color
		end
	end
	return nil
end

local function espColorFor(otherPlayer)
	if state.teamColors then
		local color = teamColorOf(otherPlayer)
		if color then
			return color
		end
	end
	return hexColor(state.espColor)
end

local function tracerStartPoint(viewportX, viewportY)
	if state.tracerStart == "Center" then
		return viewportX * 0.5, viewportY * 0.5
	elseif state.tracerStart == "BottomLeft" then
		return 0, viewportY
	end
	return viewportX * 0.5, viewportY
end

-- ============================================================================
-- Player inspector: details, clipboard copy and camera watch
-- ============================================================================
do
function V2.playerById(userId)
	if userId == nil then
		return nil
	end
	local ok, found = pcall(function()
		return Players:GetPlayerByUserId(userId)
	end)
	if ok and found and found ~= player then
		return found
	end
	return nil
end

local function setLabelText(labelObject, value)
	if labelObject and labelObject.Text ~= value then
		labelObject.Text = value
	end
end

local function teamTextOf(otherPlayer)
	local ok, teamName = pcall(function()
		local team = otherPlayer.Team
		return team and team.Name
	end)
	if ok and type(teamName) == "string" and teamName ~= "" then
		return teamName
	end
	return "None"
end

local function positionTextOf(info)
	if info and info.root then
		local pos = info.root.Position
		return string.format("%.0f, %.0f, %.0f", pos.X, pos.Y, pos.Z)
	end
	return "--"
end

local function healthTextOf(info)
	if info and info.humanoid then
		local health = info.humanoid.Health
		local maxHealth = math.max(info.humanoid.MaxHealth, 1)
		local percent = math.floor(math.clamp(health / maxHealth, 0, 1) * 100 + 0.5)
		return math.floor(health + 0.5) .. " / " .. math.floor(info.humanoid.MaxHealth + 0.5) .. " (" .. percent .. "%)"
	end
	return "--"
end

local function walkSpeedTextOf(info)
	if info and info.humanoid then
		return string.format("%.0f studs/s", info.humanoid.WalkSpeed)
	end
	return "--"
end

function V2.copyToClipboard(text, what)
	if type(setclipboard) ~= "function" then
		notify("Clipboard is not available in this executor.", P.Amber)
		if V2.errorLog then
			V2.errorLog.add({ level = "warning", category = "Clipboard", title = "Copy is not available in this executor", detail = tostring(what) .. ": setclipboard is missing.", hint = "Your executor blocks clipboard access. Copy the text by hand, or save the report with Export instead." })
		end
		return false
	end
	local ok = pcall(setclipboard, text)
	if ok then
		notify(what .. " copied.", theme.Accent2)
		return true
	end
	notify("Copy failed.", P.Red)
	if V2.errorLog then
		V2.errorLog.add({ level = "error", category = "Clipboard", title = "Text could not be copied", detail = tostring(what) .. ": the clipboard call failed.", hint = "Another program may be holding the clipboard. Try again, or save the text with Export instead." })
	end
	return false
end

function V2.inspectorInfoText(otherPlayer)
	local info = V2.playerInfo(otherPlayer)
	local lines = {
		otherPlayer.DisplayName .. " (@" .. otherPlayer.Name .. ")",
		"User ID: " .. tostring(otherPlayer.UserId),
		"Team: " .. teamTextOf(otherPlayer),
		"Health: " .. healthTextOf(info),
		"Distance: " .. formatDistance(info.distance),
		"Position: " .. positionTextOf(info),
		"Walk Speed: " .. walkSpeedTextOf(info),
	}
	return table.concat(lines, "\n")
end

function V2.refreshWatchUi()
	local watchingName = V2.watch and V2.watch.name or nil
	if V2.watchButton then
		local onSelected = V2.watch ~= nil and V2.selectedUserId ~= nil and V2.watch.userId == V2.selectedUserId
		local text = onSelected and "Stop Watching" or "Watch Player"
		if V2.watchButton.Text ~= text then
			V2.watchButton.Text = text
		end
	end
	if V2.inspector.hint then
		local hintText
		if watchingName then
			hintText = "Watching " .. watchingName .. ". Your camera follows this player until you press Stop Watching."
		else
			hintText = "Copy uses setclipboard. Watch moves your camera to the selected player until you stop it."
		end
		if V2.inspector.hint.Text ~= hintText then
			V2.inspector.hint.Text = hintText
		end
	end
end

function V2.refreshInspector()
	if not V2.inspector.name then
		return
	end
	local target = V2.playerById(V2.selectedUserId)
	if not target then
		V2.selectedUserId = nil
		setLabelText(V2.inspector.initial, "?")
		setLabelText(V2.inspector.name, "No player selected")
		setLabelText(V2.inspector.sub, "Pick a player from the list")
		setLabelText(V2.inspector.status, "Idle")
		V2.inspector.status.TextColor3 = P.Muted
		for _, field in pairs(V2.inspector.fields) do
			setLabelText(field, "--")
			field.TextColor3 = P.Subtext
		end
		V2.refreshWatchUi()
		return
	end

	local info = V2.playerInfo(target)
	local displayName = target.DisplayName
	local initial = string.upper(string.sub(displayName, 1, 1))
	setLabelText(V2.inspector.initial, initial ~= "" and initial or "?")
	setLabelText(V2.inspector.name, displayName)
	setLabelText(V2.inspector.sub, "@" .. target.Name .. "  \u{2022}  " .. teamTextOf(target))

	local statusText = "No Character"
	local statusColor = P.Amber
	if info.character ~= nil then
		if info.alive then
			statusText = "Alive"
			statusColor = P.Green
		else
			statusText = "Dead"
			statusColor = P.Red
		end
	end
	setLabelText(V2.inspector.status, statusText)
	V2.inspector.status.TextColor3 = statusColor

	local values = {
		userId = tostring(target.UserId),
		team = teamTextOf(target),
		health = healthTextOf(info),
		distance = formatDistance(info.distance),
		position = positionTextOf(info),
		walkSpeed = walkSpeedTextOf(info),
	}
	for key, field in pairs(V2.inspector.fields) do
		setLabelText(field, values[key] or "--")
		field.TextColor3 = P.Text
	end
	V2.refreshWatchUi()
end

function V2.refreshInspectRows()
	for _, row in ipairs(V2.inspectRows) do
		local selected = V2.selectedUserId == row.userId
		row.frame.BackgroundColor3 = selected and mixColor(P.Row, theme.Accent, 0.22) or P.Row
		row.stroke.Color = selected and theme.Accent or P.Border
		row.stroke.Transparency = selected and 0.35 or 0.94
	end
end

function V2.selectInspected(userId)
	if destroyed then
		return
	end
	V2.selectedUserId = (userId ~= nil and V2.playerById(userId) ~= nil) and userId or nil
	V2.refreshInspectRows()
	V2.refreshInspector()
end

function V2.inspectedPlayer()
	if not V2.selectedUserId then
		notify("Select a player first.", P.Amber)
		return nil
	end
	local target = V2.playerById(V2.selectedUserId)
	if not target then
		V2.selectedUserId = nil
		notify("That player is no longer in the server.", P.Amber)
		V2.refreshInspectRows()
		V2.refreshInspector()
		return nil
	end
	return target
end

function V2.stopWatching(silent)
	if not V2.watch then
		return
	end
	local camera = Workspace.CurrentCamera
	local previous = V2.watch
	V2.watch = nil
	if camera then
		pcall(function()
			if previous.cameraType ~= nil then
				camera.CameraType = previous.cameraType
			end
			if previous.cameraSubject ~= nil then
				camera.CameraSubject = previous.cameraSubject
			end
		end)
	end
	V2.refreshWatchUi()
	if not silent and loaded then
		notify("Camera released.", theme.Accent2)
	end
end

function V2.startWatching(target)
	if destroyed or not target or target == player then
		return false
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		notify("No camera available.", P.Red)
		return false
	end
	V2.stopWatching(true)
	local previousType, previousSubject = nil, nil
	pcall(function()
		previousType = camera.CameraType
	end)
	pcall(function()
		previousSubject = camera.CameraSubject
	end)
	V2.watch = {
		userId = target.UserId,
		name = target.DisplayName,
		cameraType = previousType,
		cameraSubject = previousSubject,
	}
	pcall(function()
		camera.CameraType = Enum.CameraType.Scriptable
	end)
	V2.refreshWatchUi()
	if loaded then
		notify("Watching " .. target.DisplayName .. ".", theme.Accent)
	end
	return true
end

function V2.updateWatch()
	if not V2.watch then
		return
	end
	local camera = Workspace.CurrentCamera
	local target = V2.playerById(V2.watch.userId)
	if not camera or not target then
		local leavingName = V2.watch.name or "player"
		V2.stopWatching(true)
		if loaded then
			notify("Stopped watching " .. leavingName .. " (left the server).", theme.Accent2)
		end
		return
	end
	local character = target.Character
	local focus = character and (character:FindFirstChild("Head") or character.PrimaryPart or character:FindFirstChild("HumanoidRootPart"))
	if not focus then
		return
	end
	if camera.CameraType ~= Enum.CameraType.Scriptable then
		pcall(function()
			camera.CameraType = Enum.CameraType.Scriptable
		end)
	end
	local focusPos = focus.Position
	local cameraPos = focusPos + Vector3.new(0, 4, 12)
	pcall(function()
		camera.CFrame = CFrame.new(cameraPos, focusPos)
	end)
end
end

-- ============================================================================
-- Per-player ESP entries (pooled UI objects)
-- ============================================================================
local entries = {}
local CORNER = 14

local function createEntry(info)
	local userId = info.id
	local baseColor = hexColor(state.espColor)
	local entry = {
		userId = userId,
		player = info.player,
		corners = {},
	}

	entry.tracer = new("Frame", tracerLayer, {
		Name = "Tracer_" .. userId,
		BackgroundColor3 = hexColor(state.tracerColor),
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(1, 2),
		Visible = false,
		Active = false,
	})

	entry.boxFull = new("Frame", espLayer, {
		Name = "ESPBox_" .. userId,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(1, 1),
		Visible = false,
		Active = false,
	})
	entry.boxStroke = addStroke(entry.boxFull, baseColor, 0.05, 2)

	for index = 1, 4 do
		local right = index == 2 or index == 4
		local bottom = index == 3 or index == 4
		local corner = new("Frame", espLayer, {
			Name = "ESPCorner_" .. userId .. "_" .. index,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(CORNER, CORNER),
			Visible = false,
			Active = false,
		})
		local horizontal = new("Frame", corner, {
			BackgroundColor3 = baseColor,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, bottom and CORNER - 2 or 0),
			Size = UDim2.fromOffset(CORNER, 2),
			Active = false,
		})
		local vertical = new("Frame", corner, {
			BackgroundColor3 = baseColor,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(right and CORNER - 2 or 0, 0),
			Size = UDim2.fromOffset(2, CORNER),
			Active = false,
		})
		entry.corners[index] = {
			frame = corner,
			right = right,
			bottom = bottom,
			bars = { horizontal, vertical },
		}
	end

	entry.healthBg = new("Frame", espLayer, {
		Name = "ESPHealth_" .. userId,
		BackgroundColor3 = Color3.fromRGB(8, 10, 16),
		BackgroundTransparency = 0.12,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(5, 20),
		Visible = false,
		Active = false,
	})
	addCorner(entry.healthBg, 2)
	addStroke(entry.healthBg, P.Border, 0.78)
	entry.healthFill = new("Frame", entry.healthBg, {
		Name = "HealthFill",
		BackgroundColor3 = P.Green,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.new(1, 0, 1, 0),
		Active = false,
	})
	addCorner(entry.healthFill, 2)

	local function makeEspLabel(name, textSize, width, height, bold, align)
		local textLabel = new("TextLabel", espLayer, {
			Name = name .. "_" .. userId,
			Text = "",
			Font = bold and FONT_BOLD or FONT_REGULAR,
			TextSize = textSize,
			TextColor3 = P.Text,
			TextXAlignment = align or CENTER,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(width, height),
			Visible = false,
			Active = false,
		})
		textLabel.TextStrokeTransparency = 0.35
		textLabel.TextStrokeColor3 = P.Black
		return textLabel
	end
	entry.nameText = makeEspLabel("ESPName", 13, 170, 18, true, CENTER)
	entry.distText = makeEspLabel("ESPDistance", 11, 130, 16, false, CENTER)
	entry.healthText = makeEspLabel("ESPHealthText", 11, 44, 16, true, RIGHT)

	entries[userId] = entry
	return entry
end

local function destroyEntry(entry)
	for _, object in ipairs({ entry.tracer, entry.boxFull, entry.healthBg, entry.nameText, entry.distText, entry.healthText }) do
		if object then
			pcall(function()
				object:Destroy()
			end)
		end
	end
	for _, corner in ipairs(entry.corners) do
		pcall(function()
			corner.frame:Destroy()
		end)
	end
	if entry.highlight then
		pcall(function()
			entry.highlight:Destroy()
		end)
	end
	if entry.nameTag then
		pcall(function()
			entry.nameTag:Destroy()
		end)
	end
	entries[entry.userId] = nil
end

local function destroyEntryEffects(entry)
	if entry.highlight then
		pcall(function()
			entry.highlight:Destroy()
		end)
		entry.highlight = nil
		entry.highlightChar = nil
	end
	if entry.nameTag then
		pcall(function()
			entry.nameTag:Destroy()
		end)
		entry.nameTag = nil
		entry.nameTagChar = nil
		entry.nameTagName = nil
		entry.nameTagDist = nil
		entry.lastNameTagScale = nil
		entry.lastNameTagName = nil
		entry.lastNameTagDistText = nil
	end
end

local function hideEntry(entry)
	-- Each Visible property is written only when its cached flag says it is still shown.
	if entry.vTracer then
		entry.vTracer = false
		entry.tracer.Visible = false
	end
	if entry.vFullBox then
		entry.vFullBox = false
		entry.boxFull.Visible = false
	end
	if entry.vCorners then
		entry.vCorners = false
		for _, corner in ipairs(entry.corners) do
			corner.frame.Visible = false
		end
	end
	if entry.vHealthBg then
		entry.vHealthBg = false
		entry.healthBg.Visible = false
	end
	if entry.vHealthText then
		entry.vHealthText = false
		entry.healthText.Visible = false
	end
	if entry.vName then
		entry.vName = false
		entry.nameText.Visible = false
	end
	if entry.vDist then
		entry.vDist = false
		entry.distText.Visible = false
	end
	if entry.highlight and entry.highlight.Enabled then
		entry.highlight.Enabled = false
	end
	if entry.nameTag and entry.nameTag.Enabled then
		entry.nameTag.Enabled = false
	end
end

-- Projects the character into one screen box. WorldToViewportPoint returns the
-- screen point (its Z is the depth) and a boolean, so the depth is read from Z.
-- Corners behind the camera are skipped, so the box still draws when the player
-- is very close. The box is built from the character's parts, not from
-- Model:GetBoundingBox(): while a player is spawning or streaming in, that
-- bounding box can fail or be out of date, and one stray part far from the body
-- would stretch the box across the map.
-- Body parts of one character, cached for half a second. GetDescendants() on a
-- character every frame allocates a list of every part, accessory and script, so
-- the part list is built from the character's direct children once and reused.
-- Half sizes are cached with each part so the per-frame loop reads only the CFrame.
local ESP_PARTS_REFRESH = 0.5
local ESP_PARTS_RETRY = 0.25
local ESP_PARTS_REBUILD_GAP = 0.15 -- seconds between two "no usable part" rebuilds
local ESP_PARTS_WARM = 0.1 -- part refresh rate for a new or reloading rig
local ESP_PARTS_WARM_TIME = 1.25 -- seconds the fast rate runs after a spawn or rig reset
local ESP_PART_LIMIT = 48
local ESP_PART_NODES = 300
local ESP_SIGNS = { -1, 1 }
-- Reads the body parts of one character. Parts inside a nested Model or Folder count
-- too (some games put a custom rig there); hats and tools do not.
local function collectCharacterParts(character)
	local parts = {}
	local stack = { character }
	local nextIndex = 1
	local visited = 1
	while nextIndex <= #stack and visited < ESP_PART_NODES do
		local node = stack[nextIndex]
		nextIndex += 1
		for _, item in ipairs(node:GetChildren()) do
			visited += 1
			if visited >= ESP_PART_NODES then
				return parts
			end
			if item:IsA("BasePart") then
				local size = item.Size
				table.insert(parts, { part = item, hx = size.X * 0.5, hy = size.Y * 0.5, hz = size.Z * 0.5 })
				if #parts >= ESP_PART_LIMIT then
					return parts
				end
			elseif not item:IsA("Accoutrement") and not item:IsA("Tool")
				and (item:IsA("Model") or item:IsA("Folder") or item:IsA("Actor")) then
				table.insert(stack, item)
			end
		end
	end
	return parts
end
local function rebuildCharacterParts(entry, character, now)
	local parts = collectCharacterParts(character)
	local fresh = entry.partsChar ~= character or entry.parts == nil or #entry.parts == 0
	entry.parts = parts
	entry.partsChar = character
	entry.partsAt = now
	-- An empty list is retried after 0.25 s: the body can appear a moment later.
	if #parts == 0 then
		entry.partsAt = now - ESP_PARTS_REFRESH + ESP_PARTS_RETRY
	end
	if fresh then
		-- New or reloading rig: look for new parts at a faster rate for a moment, so
		-- limbs that arrive after the root part are inside the box right away.
		entry.partsWarmUntil = now + ESP_PARTS_WARM_TIME
	end
	return parts
end
-- Body parts of one character, cached for half a second. The cache is rebuilt at once
-- when its first part has left the character (the game swapped or streamed out the
-- rig), so a stale list is never used to place the box.
local function characterParts(entry, character, now)
	local parts = entry.parts
	local refresh = now < (entry.partsWarmUntil or -math.huge) and ESP_PARTS_WARM or ESP_PARTS_REFRESH
	if entry.partsChar ~= character or parts == nil
		or (parts[1] ~= nil and not partInsideCharacter(parts[1].part, character))
		or now - entry.partsAt >= refresh then
		parts = rebuildCharacterParts(entry, character, now)
	end
	return parts
end

local function characterScreenBounds(camera, character, humanoid, entry, anchorPos, anchorPart, now)
	local FALLBACK_HALF_WIDTH = 1.8
	local FALLBACK_BELOW = 3.0 -- studs below the anchor
	local FALLBACK_ABOVE = 2.2 -- studs above the anchor

	-- Limits grow with the body size: a giant avatar keeps its limbs in the box,
	-- and a game part much larger than the body still stays out of it.
	local scale = 1
	if anchorPart then
		local anchorSize = anchorPart.Size
		scale = math.clamp(math.max(anchorSize.X, anchorSize.Y, anchorSize.Z) / 2, 1, 12)
	end
	local strayRange = 16 * scale -- studs from the body anchor: farther parts are not body parts
	local maxPartSize = 32 * scale -- studs: larger parts are game boxes, not body parts

	local minWorldX, minWorldY, minWorldZ = math.huge, math.huge, math.huge
	local maxWorldX, maxWorldY, maxWorldZ = -math.huge, -math.huge, -math.huge
	local used = 0
	local anchorX, anchorY, anchorZ
	if anchorPos and character then
		anchorX, anchorY, anchorZ = anchorPos.X, anchorPos.Y, anchorPos.Z
		local strayRangeSq = strayRange * strayRange
		local parts = characterParts(entry, character, now)
		for pass = 1, 2 do
			used = 0
			local detached = false
			minWorldX, minWorldY, minWorldZ = math.huge, math.huge, math.huge
			maxWorldX, maxWorldY, maxWorldZ = -math.huge, -math.huge, -math.huge
			-- GetComponents returns the 12 CFrame numbers as plain numbers, so this loop
			-- makes no Vector3 values at all.
			for _, partInfo in ipairs(parts) do
				local part = partInfo.part
				local parent = part.Parent
				-- A part that left the character (the game swapped or reloaded the rig) must
				-- not place the box from its old CFrame: rebuild the list instead.
				if parent == character or (parent ~= nil and partInsideCharacter(part, character)) then
					local hx, hy, hz = partInfo.hx, partInfo.hy, partInfo.hz
					if hx * 2 <= maxPartSize and hy * 2 <= maxPartSize and hz * 2 <= maxPartSize then
						local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = part.CFrame:GetComponents()
						local dx, dy, dz = x - anchorX, y - anchorY, z - anchorZ
						if dx * dx + dy * dy + dz * dz <= strayRangeSq then
							used += 1
							-- World-axis size of this part, valid for any part rotation.
							local extentX = math.abs(r00) * hx + math.abs(r01) * hy + math.abs(r02) * hz
							local extentY = math.abs(r10) * hx + math.abs(r11) * hy + math.abs(r12) * hz
							local extentZ = math.abs(r20) * hx + math.abs(r21) * hy + math.abs(r22) * hz
							minWorldX = math.min(minWorldX, x - extentX)
							maxWorldX = math.max(maxWorldX, x + extentX)
							minWorldY = math.min(minWorldY, y - extentY)
							maxWorldY = math.max(maxWorldY, y + extentY)
							minWorldZ = math.min(minWorldZ, z - extentZ)
							maxWorldZ = math.max(maxWorldZ, z + extentZ)
						end
					end
				else
					detached = true
				end
			end
			if pass == 2 or (used > 0 and not detached) then
				break
			end
			if detached or #parts == 0 then
				-- The rig changed under this character, or the first part just arrived:
				-- rebuild at once so the box uses the new body on this same frame, and
				-- watch for more new parts at the fast rate for a moment.
				entry.partsWarmUntil = now + ESP_PARTS_WARM_TIME
				parts = rebuildCharacterParts(entry, character, now)
			else
				-- No usable part in the cached list: the body may have been rebuilt, or new
				-- parts may have appeared. Rebuild once, but not more than a few times a
				-- second, so a character with no usable parts stays cheap.
				if now - entry.partsAt < ESP_PARTS_REBUILD_GAP then
					break
				end
				parts = rebuildCharacterParts(entry, character, now)
			end
		end
	end

	if used == 0 then
		-- The character is in the world but has no usable body part yet (its rig is
		-- still loading, or the parts streamed out). Never hold the box at an old
		-- position: use the live anchor part when there is one, and show nothing when
		-- the character has no BasePart at all.
		if anchorPos == nil then
			return nil
		end
		minWorldX, maxWorldX = anchorX - FALLBACK_HALF_WIDTH * scale, anchorX + FALLBACK_HALF_WIDTH * scale
		minWorldY, maxWorldY = anchorY - FALLBACK_BELOW * scale, anchorY + FALLBACK_ABOVE * scale
		minWorldZ, maxWorldZ = anchorZ - FALLBACK_HALF_WIDTH * scale, anchorZ + FALLBACK_HALF_WIDTH * scale
	end

	-- Same body box, same camera, same viewport and same field of view as last frame:
	-- the eight screen projections give the same answer, so reuse the last one.
	local camCFrame = camera.CFrame
	local viewportSize = camera.ViewportSize
	local camFov = camera.FieldOfView
	if entry.boundsCam == camCFrame
		and entry.boundsViewport == viewportSize
		and entry.boundsFov == camFov
		and entry.boundsMinX == minWorldX and entry.boundsMinY == minWorldY and entry.boundsMinZ == minWorldZ
		and entry.boundsMaxX == maxWorldX and entry.boundsMaxY == maxWorldY and entry.boundsMaxZ == maxWorldZ then
		if entry.boundsOk then
			return entry.boundsXMin, entry.boundsYMin, entry.boundsXMax, entry.boundsYMax
		end
		return nil
	end

	local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
	local found = false
	for _, sx in ipairs(ESP_SIGNS) do
		for _, sy in ipairs(ESP_SIGNS) do
			for _, sz in ipairs(ESP_SIGNS) do
				local world = Vector3.new(
					sx < 0 and minWorldX or maxWorldX,
					sy < 0 and minWorldY or maxWorldY,
					sz < 0 and minWorldZ or maxWorldZ
				)
				local screenPoint = camera:WorldToViewportPoint(world)
				if screenPoint.Z > 0 then
					found = true
					if screenPoint.X < minX then
						minX = screenPoint.X
					end
					if screenPoint.X > maxX then
						maxX = screenPoint.X
					end
					if screenPoint.Y < minY then
						minY = screenPoint.Y
					end
					if screenPoint.Y > maxY then
						maxY = screenPoint.Y
					end
				end
			end
		end
	end
	-- The cache is only updated after the projections finish, so an error inside them
	-- is never remembered as a valid box.
	entry.boundsCam = camCFrame
	entry.boundsViewport = viewportSize
	entry.boundsFov = camFov
	entry.boundsMinX, entry.boundsMinY, entry.boundsMinZ = minWorldX, minWorldY, minWorldZ
	entry.boundsMaxX, entry.boundsMaxY, entry.boundsMaxZ = maxWorldX, maxWorldY, maxWorldZ
	if not found or minX ~= minX or minY ~= minY or maxX ~= maxX or maxY ~= maxY then
		entry.boundsOk = false
		return nil
	end
	entry.boundsOk = true
	entry.boundsXMin, entry.boundsYMin, entry.boundsXMax, entry.boundsYMax = minX, minY, maxX, maxY
	return minX, minY, maxX, maxY
end

local function ensureHighlight(entry, character)
	if entry.highlight and (entry.highlightChar ~= character or entry.highlight.Parent == nil) then
		pcall(function()
			entry.highlight:Destroy()
		end)
		entry.highlight = nil
	end
	if not entry.highlight then
		local highlight = Instance.new("Highlight")
		highlight.Name = "XTRAA_Highlight"
		highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		highlight.Adornee = character
		highlight.Parent = character
		entry.highlight = highlight
		entry.highlightChar = character
		entry.lastHighlightColor = nil
		entry.lastHighlightFill = nil
		entry.lastHighlightOutline = nil
	end
	return entry.highlight
end

local function ensureNameTag(entry, info)
	if entry.nameTag and (entry.nameTagChar ~= info.character or entry.nameTag.Parent == nil) then
		pcall(function()
			entry.nameTag:Destroy()
		end)
		entry.nameTag = nil
	end
	if not entry.nameTag then
		local billboard = Instance.new("BillboardGui")
		billboard.Name = "XTRAA_NameTag"
		billboard.AlwaysOnTop = true
		billboard.MaxDistance = 100000
		billboard.LightInfluence = 0
		billboard.Parent = info.character

		local nameLabel = new("TextLabel", billboard, {
			Name = "Name",
			Text = "",
			Font = FONT_BOLD,
			TextSize = 15,
			TextColor3 = P.White,
			TextXAlignment = CENTER,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.new(1, 0, 0, 24),
			Active = false,
		})
		nameLabel.TextStrokeTransparency = 0.4
		nameLabel.TextStrokeColor3 = P.Black

		local distLabel = new("TextLabel", billboard, {
			Name = "Distance",
			Text = "",
			Font = FONT_REGULAR,
			TextSize = 12,
			TextColor3 = Color3.fromRGB(203, 213, 225),
			TextXAlignment = CENTER,
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, 22),
			Size = UDim2.new(1, 0, 0, 18),
			Active = false,
		})
		distLabel.TextStrokeTransparency = 0.45
		distLabel.TextStrokeColor3 = P.Black

		entry.nameTag = billboard
		entry.nameTagChar = info.character
		entry.nameTagName = nameLabel
		entry.nameTagDist = distLabel
		entry.lastNameTagScale = nil
		entry.lastNameTagName = nil
		entry.lastNameTagDistText = nil
		entry.lastNameTagAdornee = nil
		entry.lastNameTagDistVisible = nil
	end
	return entry.nameTag
end

local espFrame = 0
local espClock = 0
local function updateESP(dt)
	if destroyed or not loaded then
		return
	end
	-- Frame time comes from the render step, so part refreshes are timed by game time.
	dt = dt or 0
	if dt < 0 then
		dt = 0
	end
	espClock += dt
	V2.espClock = espClock

	local camera = Workspace.CurrentCamera
	if not camera then
		for _, entry in pairs(entries) do
			hideEntry(entry)
		end
		return
	end

	local anyOn = state.espEnabled or state.tracersEnabled or state.highlightsEnabled or state.nameTagsEnabled
		or state.espSkeleton or state.espArrows or state.hitMarkersEnabled or state.killFeedEnabled
	if not anyOn then
		-- Hide and clean every entry once. An idle ESP then costs nothing per frame.
		if not V2.espIdle then
			V2.espIdle = true
			for _, entry in pairs(entries) do
				hideEntry(entry)
				destroyEntryEffects(entry)
			end
		end
		return
	end
	V2.espIdle = false

	local viewport = screenGui.AbsoluteSize
	local vpX = viewport.X > 0 and viewport.X or 1280
	local vpY = viewport.Y > 0 and viewport.Y or 720
	-- Show Players / Show Bots control the ESP boxes and labels only. Tracers,
	-- highlights and name tags have their own switches and apply to every character
	-- that is in the list.
	local otherVisuals = state.tracersEnabled or state.highlightsEnabled or state.nameTagsEnabled
	local includePlayers = (state.espEnabled and state.espPlayers) or otherVisuals or state.espSkeleton or state.espArrows
		or state.hitMarkersEnabled or state.killFeedEnabled
	local others = otherEntities(includePlayers, V2.botsNeeded())
	-- A frame number marks every entry that is still present; no "seen" table is built.
	espFrame += 1
	local frameId = espFrame
	local maxDistance = state.maxDistance
	local espOn = state.espEnabled
	local style = state.boxStyle
	local espColor = hexColor(state.espColor)
	local tracerColor = hexColor(state.tracerColor)
	local startX, startY = tracerStartPoint(vpX, vpY)

	for _, info in ipairs(others) do
		local otherPlayer = info.player
		local entityId = info.id
		local entry = entries[entityId]
		if not entry then
			entry = createEntry(info)
		end
		entry.seenFrame = frameId
		entry.info = info

		-- A respawn or a round change gives the player another character model, or takes
		-- the old one away. Drop every cached part, box number and effect of the old
		-- character at once, so nothing from the old body can place the marker.
		if entry.character ~= info.character then
			if entry.character ~= nil then
				destroyEntryEffects(entry)
			end
			entry.character = info.character
			entry.parts = nil
			entry.partsChar = nil
			entry.partsAt = nil
			entry.deadChar = nil
			entry.boundsOk = false
			entry.boundsMinX = nil
		end

		-- A spawning character can show up before its Humanoid does. A character with no
		-- Humanoid is shown until that same character was seen dead, so a corpse model
		-- that lost its Humanoid stays hidden.
		if info.character ~= nil and info.humanoid ~= nil and info.humanoid.Health <= 0 then
			entry.deadChar = info.character
		end
		local usable = info.character ~= nil and (
			(info.humanoid ~= nil and info.humanoid.Health > 0)
			or (info.humanoid == nil and entry.deadChar ~= info.character)
		)
		if not usable then
			hideEntry(entry)
			destroyEntryEffects(entry)
		else
			local hasHealth = info.humanoid ~= nil
			local distance = info.distance
			local inRange = distance <= maxDistance
			local color = espColor
			if state.teamColors and otherPlayer then
				color = teamColorOf(otherPlayer) or espColor
			end
			local healthFrac = 0
			if hasHealth then
				healthFrac = math.clamp(info.humanoid.Health / math.max(info.humanoid.MaxHealth, 1), 0, 1)
			end

			-- Box colours: write them only when the colour changes.
			if entry.lastBoxColor ~= color then
				entry.lastBoxColor = color
				entry.boxStroke.Color = color
				for _, corner in ipairs(entry.corners) do
					for _, bar in ipairs(corner.bars) do
						bar.BackgroundColor3 = color
					end
				end
			end

			-- 2D box: the screen projection is the most costly step of the frame, so it
			-- runs only when a box can show. Tracers and highlights do not need it.
			local showEsp = espOn and ((otherPlayer ~= nil and state.espPlayers) or (otherPlayer == nil and state.espBots))
			local show2d = false
			local xMin, yMin, xMax, yMax
			if showEsp and inRange then
				xMin, yMin, xMax, yMax = characterScreenBounds(camera, info.character, info.humanoid, entry, info.anchorPos, info.root or info.head, espClock)
				if xMin then
					-- Keep the offset numbers sane when a player is very close to the camera.
					xMin = math.clamp(xMin, -vpX, vpX * 2)
					xMax = math.clamp(xMax, -vpX, vpX * 2)
					yMin = math.clamp(yMin, -vpY, vpY * 2)
					yMax = math.clamp(yMax, -vpY, vpY * 2)
					show2d = xMax > 0 and xMin < vpX and yMax > 0 and yMin < vpY
				end
			end

			-- Visible switches: each Visible property is written only when its flag changes.
			local fullBoxVisible = show2d and style == "Full"
			local cornersVisible = show2d and style == "Corners"
			local healthBgVisible = show2d and state.showHealthBar == true and hasHealth
			local healthTextVisible = healthBgVisible and state.showHealthPercent == true
			local nameVisible = show2d and state.showName == true
			local distVisible = show2d and state.showDistance == true
			if entry.vFullBox ~= fullBoxVisible then
				entry.vFullBox = fullBoxVisible
				entry.boxFull.Visible = fullBoxVisible
			end
			if entry.vCorners ~= cornersVisible then
				entry.vCorners = cornersVisible
				for _, corner in ipairs(entry.corners) do
					corner.frame.Visible = cornersVisible
				end
			end
			if entry.vHealthBg ~= healthBgVisible then
				entry.vHealthBg = healthBgVisible
				entry.healthBg.Visible = healthBgVisible
			end
			if entry.vHealthText ~= healthTextVisible then
				entry.vHealthText = healthTextVisible
				entry.healthText.Visible = healthTextVisible
			end
			if entry.vName ~= nameVisible then
				entry.vName = nameVisible
				entry.nameText.Visible = nameVisible
			end
			if entry.vDist ~= distVisible then
				entry.vDist = distVisible
				entry.distText.Visible = distVisible
			end

			if show2d then
				-- Layout writes: every offset below comes from the four box numbers, so a
				-- frame where the box did not move writes nothing at all. Each element also
				-- gets its position once when it first shows.
				local moved = entry.lastXMin ~= xMin or entry.lastYMin ~= yMin
					or entry.lastXMax ~= xMax or entry.lastYMax ~= yMax
				local barHeight
				if moved then
					entry.lastXMin, entry.lastYMin, entry.lastXMax, entry.lastYMax = xMin, yMin, xMax, yMax
				end

				if fullBoxVisible then
					if moved or not entry.pFullBox then
						entry.pFullBox = true
						entry.boxFull.Position = UDim2.fromOffset(xMin, yMin)
						entry.boxFull.Size = UDim2.fromOffset(xMax - xMin, yMax - yMin)
					end
				else
					entry.pFullBox = false
				end

				if cornersVisible then
					if moved or not entry.pCorners then
						entry.pCorners = true
						for _, corner in ipairs(entry.corners) do
							corner.frame.Position = UDim2.fromOffset(
								corner.right and (xMax - CORNER) or xMin,
								corner.bottom and (yMax - CORNER) or yMin
							)
						end
					end
				else
					entry.pCorners = false
				end

				-- Health bar
				if healthBgVisible then
					barHeight = barHeight or math.max(yMax - yMin, 8)
					if moved or not entry.pHealthBg then
						entry.pHealthBg = true
						entry.healthBg.Position = UDim2.fromOffset(xMin - 9, yMin)
						entry.healthBg.Size = UDim2.fromOffset(5, barHeight)
					end
					if entry.lastHealthFrac ~= healthFrac or entry.lastHealthBarH ~= barHeight then
						entry.lastHealthFrac = healthFrac
						entry.lastHealthBarH = barHeight
						entry.healthFill.Size = UDim2.new(1, 0, healthFrac, 0)
						entry.healthFill.Position = UDim2.fromOffset(0, barHeight * (1 - healthFrac))
						local healthColor = P.Green
						if healthFrac <= 0.25 then
							healthColor = P.Red
						elseif healthFrac <= 0.5 then
							healthColor = P.Amber
						end
						if entry.lastHealthColor ~= healthColor then
							entry.lastHealthColor = healthColor
							entry.healthFill.BackgroundColor3 = healthColor
						end
					end
				else
					entry.pHealthBg = false
				end

				-- Health percent: only with Show Health on, because the Aimbot & ESP page has one Show Health switch.
				if healthTextVisible then
					local percentText = tostring(math.floor(healthFrac * 100 + 0.5)) .. "%"
					if entry.healthText.Text ~= percentText then
						entry.healthText.Text = percentText
					end
					if moved or not entry.pHealthText then
						entry.pHealthText = true
						entry.healthText.Position = UDim2.fromOffset(xMin - 9 - 6 - 44, yMax - 16)
					end
				else
					entry.pHealthText = false
				end

				-- Name
				if nameVisible then
					local displayName = info.name
					if entry.nameText.Text ~= displayName then
						entry.nameText.Text = displayName
					end
					if moved or not entry.pName then
						entry.pName = true
						entry.nameText.Position = UDim2.fromOffset(xMin + (xMax - xMin) * 0.5 - 85, yMin - 22)
					end
				else
					entry.pName = false
				end

				-- Distance
				if distVisible then
					local distText = formatDistance(distance)
					if entry.distText.Text ~= distText then
						entry.distText.Text = distText
					end
					if moved or not entry.pDist then
						entry.pDist = true
						entry.distText.Position = UDim2.fromOffset(xMin + (xMax - xMin) * 0.5 - 65, yMax + 4)
					end
				else
					entry.pDist = false
				end
			end

			-- Tracer line
			local tracerPart = info.root or info.head
			local tracerVisible = state.tracersEnabled and not state.tracersOff[entityId] and tracerPart ~= nil
			if tracerVisible and state.tracerMaxRangeOnly and not inRange then
				tracerVisible = false
			end
			if tracerVisible then
				local screenPoint = camera:WorldToViewportPoint(tracerPart.Position)
				if screenPoint.Z <= 0 then
					tracerVisible = false
				else
					local endX = math.clamp(screenPoint.X, 0, vpX)
					local endY = math.clamp(screenPoint.Y, 0, vpY)
					local dx, dy = endX - startX, endY - startY
					local length = math.sqrt(dx * dx + dy * dy)
					if length < 4 then
						tracerVisible = false
					else
						if not entry.vTracer then
							entry.vTracer = true
							entry.tracer.Visible = true
						end
						local posX, posY = (startX + endX) * 0.5, (startY + endY) * 0.5
						local thickness = state.tracerThickness
						local angle = math.deg(math.atan2(dy, dx))
						if entry.tX ~= posX or entry.tY ~= posY then
							entry.tX, entry.tY = posX, posY
							entry.tracer.Position = UDim2.fromOffset(posX, posY)
						end
						if entry.tW ~= length or entry.tH ~= thickness then
							entry.tW, entry.tH = length, thickness
							entry.tracer.Size = UDim2.fromOffset(length, thickness)
						end
						if entry.tRot ~= angle then
							entry.tRot = angle
							entry.tracer.Rotation = angle
						end
						if entry.lastTracerColor ~= tracerColor then
							entry.lastTracerColor = tracerColor
							entry.tracer.BackgroundColor3 = tracerColor
						end
						local transparency = 0.04
						if state.tracerFade then
							local fadeRatio = math.clamp(distance / math.max(maxDistance, 1), 0, 1)
							transparency = 0.04 + 0.62 * fadeRatio
						end
						if entry.tAlpha ~= transparency then
							entry.tAlpha = transparency
							entry.tracer.BackgroundTransparency = transparency
						end
					end
				end
			end
			if not tracerVisible and entry.vTracer then
				entry.vTracer = false
				entry.tracer.Visible = false
			end

			-- Highlight object
			if state.highlightsEnabled and inRange then
				local highlight = ensureHighlight(entry, info.character)
				local highlightColor = hexColor(state.highlightColor)
				if entry.lastHighlightColor ~= highlightColor then
					entry.lastHighlightColor = highlightColor
					highlight.FillColor = highlightColor
					highlight.OutlineColor = mixColor(highlightColor, P.White, 0.25)
				end
				local fillTransparency = state.highlightTransparency / 100
				if entry.lastHighlightFill ~= fillTransparency then
					entry.lastHighlightFill = fillTransparency
					highlight.FillTransparency = fillTransparency
				end
				local outlineTransparency = state.highlightOutline and 0.05 or 1
				if entry.lastHighlightOutline ~= outlineTransparency then
					entry.lastHighlightOutline = outlineTransparency
					highlight.OutlineTransparency = outlineTransparency
				end
				if highlight.Enabled ~= true then
					highlight.Enabled = true
				end
			elseif entry.highlight then
				if entry.highlight.Enabled then
					entry.highlight.Enabled = false
				end
				if not state.highlightsEnabled then
					pcall(function()
						entry.highlight:Destroy()
					end)
					entry.highlight = nil
					entry.highlightChar = nil
				end
			end

			-- World name tags
			if state.nameTagsEnabled and inRange then
				local billboard = ensureNameTag(entry, info)
				if billboard then
					if entry.lastNameTagScale ~= state.nameTagScale then
						entry.lastNameTagScale = state.nameTagScale
						local tagScale = state.nameTagScale / 100
						billboard.Size = UDim2.fromOffset(
							math.floor(220 * tagScale + 0.5),
							math.floor(44 * tagScale + 0.5)
						)
						entry.nameTagName.Size = UDim2.new(1, 0, 0, math.floor(24 * tagScale + 0.5))
						entry.nameTagName.TextSize = math.clamp(math.floor(15 * tagScale + 0.5), 8, 26)
						entry.nameTagDist.Position = UDim2.fromOffset(0, math.floor(22 * tagScale + 0.5))
						entry.nameTagDist.Size = UDim2.new(1, 0, 0, math.floor(18 * tagScale + 0.5))
						entry.nameTagDist.TextSize = math.clamp(math.floor(12 * tagScale + 0.5), 8, 22)
					end
					local adornee = info.root or info.head or info.character
					if entry.lastNameTagAdornee ~= adornee then
						entry.lastNameTagAdornee = adornee
						billboard.Adornee = adornee
					end
					if billboard.Enabled ~= true then
						billboard.Enabled = true
					end
					local displayName = info.name
					if entry.lastNameTagName ~= displayName then
						entry.lastNameTagName = displayName
						entry.nameTagName.Text = displayName
					end
					if entry.lastNameTagDistVisible ~= state.nameTagDistance then
						entry.lastNameTagDistVisible = state.nameTagDistance
						entry.nameTagDist.Visible = state.nameTagDistance
					end
					if state.nameTagDistance then
						local distText = formatDistance(distance)
						if entry.lastNameTagDistText ~= distText then
							entry.lastNameTagDistText = distText
							entry.nameTagDist.Text = distText
						end
					end
				end
			elseif entry.nameTag then
				if entry.nameTag.Enabled then
					entry.nameTag.Enabled = false
				end
				if not state.nameTagsEnabled then
					pcall(function()
						entry.nameTag:Destroy()
					end)
					entry.nameTag = nil
					entry.nameTagChar = nil
					entry.nameTagName = nil
					entry.nameTagDist = nil
					entry.lastNameTagScale = nil
					entry.lastNameTagName = nil
					entry.lastNameTagDistText = nil
					entry.lastNameTagAdornee = nil
					entry.lastNameTagDistVisible = nil
				end
			end
		end
	end

	-- Remove entries for players that are no longer present.
	local stale = nil
	for entityId, entry in pairs(entries) do
		if entry.seenFrame ~= frameId then
			stale = stale or {}
			table.insert(stale, entityId)
		end
	end
	if stale then
		for _, entityId in ipairs(stale) do
			local entry = entries[entityId]
			if entry then
				destroyEntry(entry)
			end
			-- Drop the pooled info table too, so a departed character is not kept alive.
			entityInfo[entityId] = nil
		end
	end
end

-- ============================================================================
-- Extras: skeleton lines, off-screen arrows, item ESP, custom crosshair, hit
-- markers, kill feed and local player movement. Everything here draws or acts
-- on this client only.
-- ============================================================================
local extrasLayer = V2.extrasLayer
local skelLines = {}
local skelShown = 0
local arrowPool = {}
local arrowsShown = 0
local itemPool = {}
local itemsShown = 0
local itemList = {}
local hitPool = {}
local hitList = {}
local feedPool = {}
local feedList = {}
local crosshairDot = nil
local crosshairTicks = nil
local HIT_TIME = 0.5
local HIT_POOL = 6
local FEED_TIME = 4
local FEED_POOL = 5
local ITEM_LIMIT = 40
local ITEM_WORDS = {
	"item", "drop", "chest", "coin", "cash", "ammo", "gun", "weapon", "key",
	"crate", "pickup", "supply", "medkit", "armor", "loot", "reward",
}
-- Joint numbers: 1 head, 2 chest, 3 pelvis, 4 R6 torso, 5..8 arms and legs.
local SKELETON_JOINT = {
	Head = 1, UpperTorso = 2, LowerTorso = 3, Torso = 4,
	["Left Arm"] = 5, LeftUpperArm = 5, ["Right Arm"] = 6, RightUpperArm = 6,
	["Left Leg"] = 7, LeftUpperLeg = 7, ["Right Leg"] = 8, RightUpperLeg = 8,
}
local SKELETON_BONES = { { 1, 2 }, { 2, 3 }, { 2, 5 }, { 2, 6 }, { 3, 7 }, { 3, 8 } }
local CROSSHAIR_DIRS = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }

-- ============================================================================
-- Hitbox overlay: original and adjusted boundaries drawn on the screen
-- The overlay only reads characters (their parts and the server hitbox part).
-- It never writes to a character. It stays off unless the server service has
-- authorized this session and "Show Hitbox Overlay" is on.
-- ============================================================================
local hitboxLayer = V2.hitboxLayer
local hitboxEntries = {}
local hitboxFrame = 0
-- Corner signs of a box (x, y, z) and its 12 edges.
local HITBOX_SIGNS = {
	{ -1, -1, -1 }, { 1, -1, -1 }, { -1, 1, -1 }, { 1, 1, -1 },
	{ -1, -1, 1 }, { 1, -1, 1 }, { -1, 1, 1 }, { 1, 1, 1 },
}
local HITBOX_EDGES = {
	{ 1, 2 }, { 2, 4 }, { 4, 3 }, { 3, 1 },
	{ 5, 6 }, { 6, 8 }, { 8, 7 }, { 7, 5 },
	{ 1, 5 }, { 2, 6 }, { 3, 7 }, { 4, 8 },
}
local HITBOX_TAG_TEXT = "MODIFIED"

-- True when a part belongs to a Tool held by the character (not part of the body box).
local function hitboxInTool(part, character)
	local ancestor = part.Parent
	while ancestor ~= nil and ancestor ~= character do
		if ancestor:IsA("Tool") then
			return true
		end
		ancestor = ancestor.Parent
	end
	return false
end

local function hideHitboxEntry(entry)
	if entry.vFill then
		entry.vFill = false
		entry.fill.Visible = false
	end
	if entry.vAdjusted then
		entry.vAdjusted = false
		for _, edge in ipairs(entry.adjustedEdges) do
			edge.Visible = false
		end
	end
	if entry.vOriginal then
		entry.vOriginal = false
		for _, edge in ipairs(entry.originalEdges) do
			edge.Visible = false
		end
	end
	if entry.vName then
		entry.vName = false
		entry.name.Visible = false
	end
	if entry.vTag then
		entry.vTag = false
		entry.tag.Visible = false
	end
end

local function destroyHitboxEntry(entry)
	for _, object in ipairs({ entry.fill, entry.name, entry.tag }) do
		pcall(function()
			object:Destroy()
		end)
	end
	for _, edge in ipairs(entry.adjustedEdges) do
		pcall(function()
			edge:Destroy()
		end)
	end
	for _, edge in ipairs(entry.originalEdges) do
		pcall(function()
			edge:Destroy()
		end)
	end
	hitboxEntries[entry.userId] = nil
end

local function createHitboxEntry(userId)
	local entry = {
		userId = userId,
		adjustedEdges = {},
		originalEdges = {},
		corners = {},
		origCorners = {},
	}
	entry.fill = new("Frame", hitboxLayer, {
		Name = "HbxFill_" .. userId,
		BackgroundColor3 = P.Crimson,
		BackgroundTransparency = 0.7,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(1, 1),
		Visible = false,
		Active = false,
		ZIndex = 1,
	})
	addCorner(entry.fill, 4)
	for index = 1, 12 do
		entry.adjustedEdges[index] = new("Frame", hitboxLayer, {
			Name = "HbxEdge_" .. userId .. "_" .. index,
			BackgroundColor3 = P.White,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(1, 1),
			Visible = false,
			Active = false,
			ZIndex = 2,
		})
		entry.originalEdges[index] = new("Frame", hitboxLayer, {
			Name = "HbxOrigEdge_" .. userId .. "_" .. index,
			BackgroundColor3 = P.Silver,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(1, 1),
			Visible = false,
			Active = false,
			ZIndex = 1,
		})
	end
	entry.name = new("TextLabel", hitboxLayer, {
		Name = "HbxName_" .. userId,
		Text = "",
		Font = FONT_BOLD,
		TextSize = 11,
		TextColor3 = P.Text,
		TextXAlignment = CENTER,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(150, 16),
		Visible = false,
		Active = false,
		ZIndex = 3,
	})
	entry.name.TextStrokeTransparency = 0.35
	entry.name.TextStrokeColor3 = P.Black
	entry.tag = new("TextLabel", hitboxLayer, {
		Name = "HbxTag_" .. userId,
		Text = HITBOX_TAG_TEXT,
		Font = FONT_BOLD,
		TextSize = 9,
		TextColor3 = Color3.fromRGB(8, 30, 22),
		BackgroundColor3 = P.Green,
		BackgroundTransparency = 0.08,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(66, 16),
		Visible = false,
		Active = false,
		ZIndex = 3,
	})
	addCorner(entry.tag, 8)
	hitboxEntries[userId] = entry
	return entry
end

local function placeHitboxEdge(edge, x1, y1, x2, y2, color, thickness, alpha)
	local dx, dy = x2 - x1, y2 - y1
	local length = math.sqrt(dx * dx + dy * dy)
	if length < 1 then
		if edge.Visible then
			edge.Visible = false
		end
		return
	end
	if not edge.Visible then
		edge.Visible = true
	end
	edge.BackgroundColor3 = color
	edge.BackgroundTransparency = alpha or 0
	edge.Position = UDim2.fromOffset((x1 + x2) * 0.5, (y1 + y2) * 0.5)
	edge.Size = UDim2.fromOffset(length, thickness)
	edge.Rotation = math.deg(math.atan2(dy, dx))
end

-- Projects the eight corners of an oriented box into one screen-point array.
local function projectHitboxCorners(camera, corners, ox, oy, oz, rX, rY, rZ, uX, uY, uZ, lX, lY, lZ, hx, hy, hz)
	local any = false
	local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
	for index = 1, 8 do
		local sign = HITBOX_SIGNS[index]
		local ax, ay, az = sign[1] * hx, sign[2] * hy, sign[3] * hz
		local world = Vector3.new(
			ox + rX * ax + uX * ay + lX * az,
			oy + rY * ax + uY * ay + lY * az,
			oz + rZ * ax + uZ * ay + lZ * az
		)
		local point = camera:WorldToViewportPoint(world)
		if point and point.Z > 0 then
			corners[index * 2 - 1] = point.X
			corners[index * 2] = point.Y
			if point.X < minX then minX = point.X end
			if point.X > maxX then maxX = point.X end
			if point.Y < minY then minY = point.Y end
			if point.Y > maxY then maxY = point.Y end
			any = true
		else
			corners[index * 2 - 1] = nil
			corners[index * 2] = nil
		end
	end
	return any, minX, minY, maxX, maxY
end

function V2.updateHitboxOverlay(dt)
	local hb = V2.hitbox
	if destroyed or not loaded or hb == nil or hb.authorized ~= true or state.hitboxVisual ~= true then
		-- Idle: hide every entry once, then no work and no property writes per frame.
		if not V2.hitboxIdle then
			V2.hitboxIdle = true
			for _, entry in pairs(hitboxEntries) do
				hideHitboxEntry(entry)
			end
		end
		-- Remove entries of players who left while the overlay was off.
		if next(hitboxEntries) ~= nil then
			for playerId, entry in pairs(hitboxEntries) do
				if Players:GetPlayerByUserId(playerId) == nil then
					destroyHitboxEntry(entry)
				end
			end
		end
		return
	end
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	V2.hitboxIdle = false
	local color = hexColor(state.hitboxColor)
	local outlineColor = hexColor(state.hitboxOutlineColor)
	local outlineThickness = tonumber(state.hitboxOutlineWidth) or 2
	local outlineOn = state.hitboxOutline == true
	local fillTransparency = math.clamp((tonumber(state.hitboxTransparency) or 0) / 100, 0, 0.9)
	local showAdjusted = state.hitboxShowAdjusted == true
	local showOriginal = state.hitboxShowOriginal == true
	local showNames = state.hitboxShowNames == true
	local editWidth = tonumber(state.hitboxWidth) or 4
	local editHeight = tonumber(state.hitboxHeight) or 6
	local editDepth = tonumber(state.hitboxDepth) or 2
	local originalColor = P.Silver
	local viewport = screenGui.AbsoluteSize
	local vpX = viewport.X > 0 and viewport.X or 1280
	local vpY = viewport.Y > 0 and viewport.Y or 720
	hitboxFrame += 1
	local frameId = hitboxFrame

	for _, player in ipairs(Players:GetPlayers()) do
		local userId = player.UserId
		local character = player.Character
		local root = nil
		local humanoid = nil
		if character ~= nil and character.Parent ~= nil then
			root = character:FindFirstChild("HumanoidRootPart")
			humanoid = character:FindFirstChildOfClass("Humanoid")
		end
		local alive = humanoid == nil or (tonumber(humanoid.Health) or 0) > 0
		if root == nil or not alive then
			local existing = hitboxEntries[userId]
			if existing ~= nil then
				hideHitboxEntry(existing)
			end
		else
			local entry = hitboxEntries[userId]
			if entry == nil then
				entry = createHitboxEntry(userId)
			end
			entry.seenFrame = frameId

			-- A server hitbox part means this character is modified by the game server.
			local serverPart = character:FindFirstChild("XTRAA_Hitbox")
			local modified = serverPart ~= nil and serverPart:IsA("BasePart") == true
				and character:GetAttribute("XTRAA_HitboxModified") == true

			-- Adjusted hitbox: the server part when modified, otherwise the editor size
			-- around the root part (live preview of the size being edited).
			local ox, oy, oz
			local rX, rY, rZ, uX, uY, uZ, lX, lY, lZ
			local hx, hy, hz
			local sourceCF
			if modified then
				local pos = serverPart.Position
				ox, oy, oz = pos.X, pos.Y, pos.Z
				sourceCF = serverPart.CFrame
				local size = serverPart.Size
				hx, hy, hz = size.X * 0.5, size.Y * 0.5, size.Z * 0.5
			else
				local pos = root.Position
				ox, oy, oz = pos.X, pos.Y, pos.Z
				sourceCF = root.CFrame
				hx, hy, hz = editWidth * 0.5, editHeight * 0.5, editDepth * 0.5
			end
			local right = sourceCF.RightVector
			local up = sourceCF.UpVector
			local look = sourceCF.LookVector
			rX, rY, rZ = right.X, right.Y, right.Z
			uX, uY, uZ = up.X, up.Y, up.Z
			lX, lY, lZ = look.X, look.Y, look.Z

			local anyBox, minX, minY, maxX, maxY = projectHitboxCorners(camera, entry.corners, ox, oy, oz,
				rX, rY, rZ, uX, uY, uZ, lX, lY, lZ, hx, hy, hz)
			local corners = entry.corners

			-- Translucent fill behind the adjusted edges.
			local fillOn = showAdjusted and anyBox and maxX > 0 and minX < vpX and maxY > 0 and minY < vpY
			if entry.vFill ~= fillOn then
				entry.vFill = fillOn
				entry.fill.Visible = fillOn
			end
			if fillOn then
				local fx1 = math.clamp(minX, -vpX, vpX * 2)
				local fx2 = math.clamp(maxX, -vpX, vpX * 2)
				local fy1 = math.clamp(minY, -vpY, vpY * 2)
				local fy2 = math.clamp(maxY, -vpY, vpY * 2)
				entry.fill.Position = UDim2.fromOffset(fx1, fy1)
				entry.fill.Size = UDim2.fromOffset(math.max(1, fx2 - fx1), math.max(1, fy2 - fy1))
				entry.fill.BackgroundColor3 = color
				entry.fill.BackgroundTransparency = modified and fillTransparency or math.min(0.92, fillTransparency + 0.15)
			end

			-- Adjusted boundaries (outline): full strength for modified characters, lighter for the preview.
			if showAdjusted and outlineOn then
				entry.vAdjusted = true
				local alpha = modified and 0.05 or 0.45
				for index = 1, 12 do
					local pair = HITBOX_EDGES[index]
					local x1, y1 = corners[pair[1] * 2 - 1], corners[pair[1] * 2]
					local x2, y2 = corners[pair[2] * 2 - 1], corners[pair[2] * 2]
					local edge = entry.adjustedEdges[index]
					if x1 and x2 then
						placeHitboxEdge(edge, x1, y1, x2, y2, outlineColor, outlineThickness, alpha)
					elseif edge.Visible then
						edge.Visible = false
					end
				end
			elseif entry.vAdjusted then
				entry.vAdjusted = false
				for _, edge in ipairs(entry.adjustedEdges) do
					edge.Visible = false
				end
			end

			-- Original boundaries: world-axis box around the real body parts, read only.
			local usedParts = 0
			local minWX, minWY, minWZ = math.huge, math.huge, math.huge
			local maxWX, maxWY, maxWZ = -math.huge, -math.huge, -math.huge
			if showOriginal then
				-- Every body part, including accessory handles (hats, hair), but not Tool parts.
				for _, part in ipairs(character:GetDescendants()) do
					if part:IsA("BasePart") and part.Name ~= "XTRAA_Hitbox" and not hitboxInTool(part, character) then
						local size = part.Size
						if size.X <= 32 and size.Y <= 32 and size.Z <= 32 then
							local px, py, pz, r00, r01, r02, r10, r11, r12, r20, r21, r22 = part.CFrame:GetComponents()
							local phx, phy, phz = size.X * 0.5, size.Y * 0.5, size.Z * 0.5
							local ex = math.abs(r00) * phx + math.abs(r01) * phy + math.abs(r02) * phz
							local ey = math.abs(r10) * phx + math.abs(r11) * phy + math.abs(r12) * phz
							local ez = math.abs(r20) * phx + math.abs(r21) * phy + math.abs(r22) * phz
							if px - ex < minWX then minWX = px - ex end
							if px + ex > maxWX then maxWX = px + ex end
							if py - ey < minWY then minWY = py - ey end
							if py + ey > maxWY then maxWY = py + ey end
							if pz - ez < minWZ then minWZ = pz - ez end
							if pz + ez > maxWZ then maxWZ = pz + ez end
							usedParts += 1
						end
					end
				end
			end
			if showOriginal and usedParts > 0 then
				local bcx, bcy, bcz = (minWX + maxWX) * 0.5, (minWY + maxWY) * 0.5, (minWZ + maxWZ) * 0.5
				local bhx, bhy, bhz = (maxWX - minWX) * 0.5, (maxWY - minWY) * 0.5, (maxWZ - minWZ) * 0.5
				projectHitboxCorners(camera, entry.origCorners, bcx, bcy, bcz,
					1, 0, 0, 0, 1, 0, 0, 0, 1, bhx, bhy, bhz)
				entry.vOriginal = true
				local orig = entry.origCorners
				for index = 1, 12 do
					local pair = HITBOX_EDGES[index]
					local x1, y1 = orig[pair[1] * 2 - 1], orig[pair[1] * 2]
					local x2, y2 = orig[pair[2] * 2 - 1], orig[pair[2] * 2]
					local edge = entry.originalEdges[index]
					if x1 and x2 then
						placeHitboxEdge(edge, x1, y1, x2, y2, originalColor, 1, 0.35)
					elseif edge.Visible then
						edge.Visible = false
					end
				end
			elseif entry.vOriginal then
				entry.vOriginal = false
				for _, edge in ipairs(entry.originalEdges) do
					edge.Visible = false
				end
			end

			-- Name and "MODIFIED" marker above the adjusted box.
			local nameOn = showNames and anyBox
			if entry.vName ~= nameOn then
				entry.vName = nameOn
				entry.name.Visible = nameOn
			end
			if nameOn then
				entry.name.Text = tostring(player.DisplayName or player.Name)
				entry.name.Position = UDim2.fromOffset(math.floor((minX + maxX) * 0.5 - 75 + 0.5), math.floor(minY - 35 + 0.5))
			end
			local tagOn = modified and anyBox
			if entry.vTag ~= tagOn then
				entry.vTag = tagOn
				entry.tag.Visible = tagOn
			end
			if tagOn then
				entry.tag.Position = UDim2.fromOffset(math.floor((minX + maxX) * 0.5 - 33 + 0.5), math.floor(minY - 51 + 0.5))
			end
		end
	end

	-- Entries not seen this frame: hide, or remove when the player has left.
	for playerId, entry in pairs(hitboxEntries) do
		if entry.seenFrame ~= frameId then
			if Players:GetPlayerByUserId(playerId) == nil then
				destroyHitboxEntry(entry)
			else
				hideHitboxEntry(entry)
			end
		end
	end
end

local function extrasLine(x1, y1, x2, y2, color)
	local dx, dy = x2 - x1, y2 - y1
	local length = math.sqrt(dx * dx + dy * dy)
	if length < 8 then
		return
	end
	skelShown += 1
	local line = skelLines[skelShown]
	if line == nil then
		line = new("Frame", extrasLayer, {
			Name = "SkelLine_" .. skelShown,
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(1, 1),
			Visible = false,
			Active = false,
		})
		skelLines[skelShown] = line
	end
	if line.Visible ~= true then
		line.Visible = true
	end
	line.BackgroundColor3 = color
	line.Position = UDim2.fromOffset((x1 + x2) * 0.5, (y1 + y2) * 0.5)
	line.Size = UDim2.fromOffset(length, 2)
	line.Rotation = math.deg(math.atan2(dy, dx))
end

-- Draws bone lines between the body parts of one tracked character. R15 names and
-- R6 names both work; an R6 Torso stands in for chest and pelvis.
local function drawSkeleton(camera, entry, color)
	local parts = characterParts(entry, entry.character, espClock)
	if #parts == 0 then
		return
	end
	local jx, jy = entry.skelX, entry.skelY
	if jx == nil then
		jx = {}
		jy = {}
		entry.skelX, entry.skelY = jx, jy
	end
	for index = 1, 8 do
		jx[index], jy[index] = nil, nil
	end
	for _, partInfo in ipairs(parts) do
		local joint = SKELETON_JOINT[partInfo.part.Name]
		if joint ~= nil and jx[joint] == nil then
			local point = camera:WorldToViewportPoint(partInfo.part.Position)
			if point.Z > 0 then
				jx[joint], jy[joint] = point.X, point.Y
			end
		end
	end
	if jx[4] ~= nil then
		if jx[2] == nil then
			jx[2], jy[2] = jx[4], jy[4]
		end
		if jx[3] == nil then
			jx[3], jy[3] = jx[4], jy[4]
		end
	end
	for _, bone in ipairs(SKELETON_BONES) do
		local ax, bx = jx[bone[1]], jx[bone[2]]
		if ax ~= nil and bx ~= nil then
			extrasLine(ax, jy[bone[1]], bx, jy[bone[2]], color)
		end
	end
end

-- One arrow on the screen edge, pointing from the center toward a target that is
-- outside the viewport (or behind the camera).
local function drawArrow(cx, cy, x, y, z, vpX, vpY, color)
	local dx, dy = x - cx, y - cy
	if z <= 0 then
		-- Behind the camera: WorldToViewportPoint mirrors the point, so flip it back.
		dx, dy = -dx, -dy
	end
	local length = math.sqrt(dx * dx + dy * dy)
	if length < 0.001 then
		dx, dy, length = 0, 1, 1
	end
	dx, dy = dx / length, dy / length
	local halfW, halfH = math.max(8, vpX * 0.5 - 26), math.max(8, vpY * 0.5 - 26)
	local reach = math.huge
	if math.abs(dx) > 1e-6 then
		reach = math.min(reach, halfW / math.abs(dx))
	end
	if math.abs(dy) > 1e-6 then
		reach = math.min(reach, halfH / math.abs(dy))
	end
	if reach == math.huge then
		reach = 0
	end
	arrowsShown += 1
	local arrow = arrowPool[arrowsShown]
	if arrow == nil then
		arrow = new("Frame", extrasLayer, {
			Name = "Arrow_" .. arrowsShown,
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(22, 4),
			Visible = false,
			Active = false,
		})
		addCorner(arrow, 2)
		arrowPool[arrowsShown] = arrow
	end
	if arrow.Visible ~= true then
		arrow.Visible = true
	end
	arrow.BackgroundColor3 = color
	arrow.Position = UDim2.fromOffset(cx + dx * reach, cy + dy * reach)
	arrow.Rotation = math.deg(math.atan2(dy, dx))
end

local function itemNameMatches(name)
	local lower = string.lower(name)
	for _, word in ipairs(ITEM_WORDS) do
		if string.find(lower, word, 1, true) ~= nil then
			return true
		end
	end
	return false
end

local function firstBasePart(container, depth)
	if depth > 3 then
		return nil
	end
	for _, child in ipairs(container:GetChildren()) do
		if child:IsA("BasePart") then
			return child
		elseif child:IsA("Folder") or child:IsA("Model") or child.ClassName == "Tool" then
			local inner = firstBasePart(child, depth + 1)
			if inner ~= nil then
				return inner
			end
		end
	end
	return nil
end

-- Item scan: Tools anywhere in Workspace, and parts, models or folders whose name
-- holds an item word. Characters and their contents are skipped.
local function refreshItemList()
	local found = {}
	local queue = { Workspace }
	local head = 1
	local visited = 0
	while head <= #queue and visited < 3000 and #found < ITEM_LIMIT do
		local node = queue[head]
		head += 1
		visited += 1
		for _, child in ipairs(node:GetChildren()) do
			if #found >= ITEM_LIMIT then
				break
			end
			if child.ClassName == "Tool" then
				local handle = child:FindFirstChild("Handle")
				if handle ~= nil and not handle:IsA("BasePart") then
					handle = nil
				end
				local part = handle or firstBasePart(child, 0)
				if part ~= nil then
					table.insert(found, { part = part, name = child.Name })
				end
			elseif child:IsA("BasePart") then
				if itemNameMatches(child.Name) then
					table.insert(found, { part = child, name = child.Name })
				end
			elseif child:IsA("Model") then
				if child:FindFirstChildOfClass("Humanoid") == nil then
					if itemNameMatches(child.Name) then
						local part = child.PrimaryPart
						if part == nil or not part:IsA("BasePart") then
							part = firstBasePart(child, 0)
						end
						if part ~= nil then
							table.insert(found, { part = part, name = child.Name })
						end
					else
						table.insert(queue, child)
					end
				end
			elseif child:IsA("Folder") or child:IsA("Actor") then
				table.insert(queue, child)
			end
		end
	end
	itemList = found
end

local function drawItems(camera, vpX, vpY)
	for index = 1, #itemList do
		local item = itemList[index]
		local part = item.part
		if part.Parent ~= nil and inWorkspace(part) then
			local point = camera:WorldToViewportPoint(part.Position)
			if point.Z > 0 and point.X >= -16 and point.X <= vpX + 16 and point.Y >= -16 and point.Y <= vpY + 16 then
				itemsShown += 1
				local entry = itemPool[itemsShown]
				if entry == nil then
					local box = new("Frame", extrasLayer, {
						Name = "ItemBox_" .. itemsShown,
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						Position = UDim2.fromOffset(0, 0),
						Size = UDim2.fromOffset(22, 22),
						Visible = false,
						Active = false,
					})
					addStroke(box, P.Gold, 0.1, 1.5)
					local text = new("TextLabel", extrasLayer, {
						Name = "ItemLabel_" .. itemsShown,
						Text = "",
						Font = FONT_REGULAR,
						TextSize = 11,
						TextColor3 = P.Gold,
						TextXAlignment = CENTER,
						BackgroundTransparency = 1,
						BorderSizePixel = 0,
						Position = UDim2.fromOffset(0, 0),
						Size = UDim2.fromOffset(140, 16),
						Visible = false,
						Active = false,
					})
					text.TextStrokeTransparency = 0.3
					text.TextStrokeColor3 = P.Black
					entry = { box = box, text = text }
					itemPool[itemsShown] = entry
				end
				if entry.box.Visible ~= true then
					entry.box.Visible = true
				end
				if entry.text.Visible ~= true then
					entry.text.Visible = true
				end
				entry.box.Position = UDim2.fromOffset(point.X - 11, point.Y - 11)
				if entry.text.Text ~= item.name then
					entry.text.Text = item.name
				end
				entry.text.Position = UDim2.fromOffset(point.X - 70, point.Y + 14)
			end
		end
	end
end

local function ensureCrosshair()
	if crosshairDot ~= nil then
		return
	end
	crosshairDot = new("Frame", extrasLayer, {
		Name = "CrosshairDot",
		BackgroundColor3 = P.White,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(0, 0),
		Size = UDim2.fromOffset(4, 4),
		Visible = false,
		Active = false,
	})
	addCorner(crosshairDot, 2)
	crosshairTicks = {}
	for index = 1, 4 do
		crosshairTicks[index] = new("Frame", extrasLayer, {
			Name = "CrosshairTick" .. index,
			BackgroundColor3 = P.White,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(2, 2),
			Visible = false,
			Active = false,
		})
	end
end

local function drawCrosshair(cx, cy)
	ensureCrosshair()
	local size = math.clamp(math.floor(state.crosshairSize + 0.5), 4, 24)
	local gap = math.floor(size * 0.5 + 0.5) + 2
	if crosshairDot.Visible ~= true then
		crosshairDot.Visible = true
	end
	crosshairDot.Position = UDim2.fromOffset(cx, cy)
	for index, dir in ipairs(CROSSHAIR_DIRS) do
		local tick = crosshairTicks[index]
		if tick.Visible ~= true then
			tick.Visible = true
		end
		if dir[2] == 0 then
			tick.Size = UDim2.fromOffset(size, 2)
		else
			tick.Size = UDim2.fromOffset(2, size)
		end
		tick.Position = UDim2.fromOffset(cx + dir[1] * (gap + size * 0.5), cy + dir[2] * (gap + size * 0.5))
	end
end

local function hideCrosshair()
	if crosshairDot == nil then
		return
	end
	if crosshairDot.Visible then
		crosshairDot.Visible = false
	end
	for _, tick in ipairs(crosshairTicks) do
		if tick.Visible then
			tick.Visible = false
		end
	end
end

-- Local player movement: walk speed, jump power and noclip. Original values are
-- kept per Humanoid or part and put back when the switch goes off.
local moveState = {
	walkHumanoid = nil, savedWalk = nil,
	jumpHumanoid = nil, savedJumpPower = nil, savedUseJumpPower = nil,
	noclipChar = nil, noclipTimer = 0, noclipSaved = setmetatable({}, { __mode = "k" }),
}

local function restoreNoclip()
	for part, canCollide in pairs(moveState.noclipSaved) do
		moveState.noclipSaved[part] = nil
		if part.Parent ~= nil then
			pcall(function()
				part.CanCollide = canCollide
			end)
		end
	end
end

local function updateMovement(dt)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")

	if state.moveWalkEnabled and humanoid ~= nil then
		if moveState.walkHumanoid ~= humanoid then
			moveState.walkHumanoid = humanoid
			moveState.savedWalk = humanoid.WalkSpeed
		end
		local speed = state.moveWalkSpeed
		if humanoid.WalkSpeed ~= speed then
			pcall(function()
				humanoid.WalkSpeed = speed
			end)
		end
	elseif moveState.walkHumanoid ~= nil then
		local old = moveState.walkHumanoid
		local saved = moveState.savedWalk
		moveState.walkHumanoid = nil
		moveState.savedWalk = nil
		if saved ~= nil and old.Parent ~= nil then
			pcall(function()
				old.WalkSpeed = saved
			end)
		end
	end

	if state.moveJumpEnabled and humanoid ~= nil then
		if moveState.jumpHumanoid ~= humanoid then
			moveState.jumpHumanoid = humanoid
			local powerOk, power = pcall(function()
				return humanoid.JumpPower
			end)
			local useOk, useJump = pcall(function()
				return humanoid.UseJumpPower
			end)
			if powerOk and power ~= nil then
				moveState.savedJumpPower = power
			else
				moveState.savedJumpPower = nil
			end
			if useOk and useJump ~= nil then
				moveState.savedUseJumpPower = useJump
			else
				moveState.savedUseJumpPower = nil
			end
		end
		if humanoid.UseJumpPower ~= true then
			pcall(function()
				humanoid.UseJumpPower = true
			end)
		end
		local jumpPower = state.moveJumpPower
		if humanoid.JumpPower ~= jumpPower then
			pcall(function()
				humanoid.JumpPower = jumpPower
			end)
		end
	elseif moveState.jumpHumanoid ~= nil then
		local old = moveState.jumpHumanoid
		local savedPower = moveState.savedJumpPower
		local savedUse = moveState.savedUseJumpPower
		moveState.jumpHumanoid = nil
		moveState.savedJumpPower = nil
		moveState.savedUseJumpPower = nil
		if old.Parent ~= nil then
			pcall(function()
				if savedPower ~= nil then
					old.JumpPower = savedPower
				end
				if savedUse ~= nil then
					old.UseJumpPower = savedUse
				end
			end)
		end
	end

	if state.moveNoclip and character ~= nil then
		moveState.noclipTimer = moveState.noclipTimer + (tonumber(dt) or 0)
		if moveState.noclipChar ~= character or moveState.noclipTimer >= 0.2 then
			moveState.noclipTimer = 0
			moveState.noclipChar = character
			for _, part in ipairs(character:GetDescendants()) do
				if part:IsA("BasePart") then
					if moveState.noclipSaved[part] == nil then
						moveState.noclipSaved[part] = part.CanCollide == true
					end
					if part.CanCollide ~= false then
						part.CanCollide = false
					end
				end
			end
		end
	elseif moveState.noclipChar ~= nil or next(moveState.noclipSaved) ~= nil then
		restoreNoclip()
		moveState.noclipChar = nil
		moveState.noclipTimer = 0
	end
end

local function setMoveStatus(text)
	local label = V2.extrasUi.savedPosLabel
	if label ~= nil and label.Text ~= text then
		label.Text = text
	end
end

local function localRoot()
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart")
end

V2.savePosition = function()
	if destroyed then
		return
	end
	local root = localRoot()
	if root == nil then
		setMoveStatus("No character to save from.")
		return
	end
	local position = root.Position
	V2.savedPosition = { X = position.X, Y = position.Y, Z = position.Z }
	setMoveStatus(string.format("Saved: %.0f, %.0f, %.0f", position.X, position.Y, position.Z))
end

V2.teleportSaved = function()
	if destroyed then
		return
	end
	local saved = V2.savedPosition
	local root = localRoot()
	if saved == nil then
		setMoveStatus("Save a position first.")
		return
	end
	if root == nil then
		setMoveStatus("No character to teleport.")
		return
	end
	local ok = pcall(function()
		root.CFrame = CFrame.new(saved.X, saved.Y, saved.Z)
	end)
	setMoveStatus(ok and "Teleported to the saved position." or "Teleport failed.")
end

V2.teleportNearestPlayer = function()
	if destroyed then
		return
	end
	local root = localRoot()
	if root == nil then
		setMoveStatus("No character to teleport.")
		return
	end
	local origin = root.Position
	local bestRoot, bestName, bestDistance = nil, nil, math.huge
	for _, otherPlayer in ipairs(Players:GetPlayers()) do
		if otherPlayer ~= player then
			local character = otherPlayer.Character
			local otherRoot = character and character:FindFirstChild("HumanoidRootPart")
			if otherRoot ~= nil and inWorkspace(character) then
				local position = otherRoot.Position
				local dx, dy, dz = position.X - origin.X, position.Y - origin.Y, position.Z - origin.Z
				local distance = math.sqrt(dx * dx + dy * dy + dz * dz)
				if distance < bestDistance then
					bestRoot, bestName, bestDistance = otherRoot, otherPlayer.DisplayName, distance
				end
			end
		end
	end
	if bestRoot == nil then
		setMoveStatus("No other player in the game.")
		return
	end
	local target = bestRoot.Position
	local ok = pcall(function()
		root.CFrame = CFrame.new(target.X + 4, target.Y, target.Z)
	end)
	setMoveStatus(ok and ("Teleported to " .. tostring(bestName) .. ".") or "Teleport failed.")
end

V2.rejoinServer = function()
	if destroyed then
		return
	end
	local status = V2.extrasUi.rejoinStatus
	local ok, problem = pcall(function()
		local teleport = game:GetService("TeleportService")
		teleport:TeleportToPlaceInstance(game.PlaceId, game.JobId, player)
	end)
	local text
	if ok then
		text = "Rejoining place " .. tostring(game.PlaceId) .. "..."
	else
		text = "Rejoin failed: " .. tostring(problem)
	end
	if status ~= nil and status.Text ~= text then
		status.Text = text
	end
end

V2.updateExtras = function(dt)
	if destroyed or not loaded then
		return
	end
	dt = tonumber(dt) or 0
	updateMovement(dt)

	local camera = Workspace.CurrentCamera
	local viewport = screenGui.AbsoluteSize
	local vpX = viewport.X > 0 and viewport.X or 1280
	local vpY = viewport.Y > 0 and viewport.Y or 720
	local cx, cy = vpX * 0.5, vpY * 0.5
	local now = espClock

	skelShown = 0
	arrowsShown = 0
	itemsShown = 0

	if state.crosshairEnabled then
		drawCrosshair(cx, cy)
	else
		hideCrosshair()
	end

	if camera == nil then
		itemList = {}
		hitList = {}
		feedList = {}
	else
		-- Item scan once a second while Item ESP is on.
		if state.espItems then
			V2.acc.items = V2.acc.items + dt
			if V2.acc.items >= 1 then
				V2.acc.items = 0
				refreshItemList()
			end
			drawItems(camera, vpX, vpY)
		else
			V2.acc.items = 1
			if #itemList > 0 then
				itemList = {}
			end
		end

		local maxDistance = state.maxDistance
		local espColor = hexColor(state.espColor)
		local watchHealth = state.hitMarkersEnabled or state.killFeedEnabled
		local fireHeld = false
		if state.hitMarkersEnabled then
			pcall(function()
				fireHeld = UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) == true
			end)
		end

		if state.espSkeleton or state.espArrows or watchHealth then
			for _, entry in pairs(entries) do
				local info = entry.info
				if info ~= nil then
					-- Health changes: hit markers while the fire button is held, and the
					-- kill feed when a tracked character dies.
					if watchHealth then
						local humanoid = info.humanoid
						local health = nil
						if humanoid ~= nil and humanoid.Parent ~= nil then
							health = humanoid.Health
						end
						if entry.healthChar ~= info.character then
							entry.healthChar = info.character
							entry.lastHealth = health
						elseif health ~= nil and entry.lastHealth ~= nil and entry.lastHealth > 0 and health < entry.lastHealth - 0.01 then
							local damage = entry.lastHealth - health
							if fireHeld and state.hitMarkersEnabled and damage >= 1 then
								local anchor = info.root or info.head
								if anchor ~= nil then
									local point = camera:WorldToViewportPoint(anchor.Position)
									if point.Z > 0 and point.X >= 0 and point.X <= vpX and point.Y >= 0 and point.Y <= vpY then
										if #hitList >= HIT_POOL then
											table.remove(hitList, 1)
										end
										table.insert(hitList, { x = point.X, y = point.Y, damage = damage, at = now })
									end
								end
							end
							if health <= 0 and state.killFeedEnabled then
								if #feedList >= FEED_POOL then
									table.remove(feedList, 1)
								end
								table.insert(feedList, { text = tostring(info.name) .. " died", at = now })
							end
							entry.lastHealth = health
						else
							entry.lastHealth = health
						end
					end

					if (state.espSkeleton or state.espArrows) and info.alive == true and info.character ~= nil then
						local show = (info.player ~= nil and state.espPlayers) or (info.player == nil and state.espBots)
						if show and info.distance <= maxDistance then
							if state.espSkeleton then
								drawSkeleton(camera, entry, espColor)
							end
							if state.espArrows and info.anchorPos ~= nil then
								local point = camera:WorldToViewportPoint(info.anchorPos)
								if not (point.Z > 0 and point.X >= 0 and point.X <= vpX and point.Y >= 0 and point.Y <= vpY) then
									drawArrow(cx, cy, point.X, point.Y, point.Z, vpX, vpY, espColor)
								end
							end
						end
					end
				end
			end
		end
	end

	-- Hide unused pool objects.
	for index = skelShown + 1, #skelLines do
		local line = skelLines[index]
		if line.Visible then
			line.Visible = false
		end
	end
	for index = arrowsShown + 1, #arrowPool do
		local arrow = arrowPool[index]
		if arrow.Visible then
			arrow.Visible = false
		end
	end
	for index = itemsShown + 1, #itemPool do
		local entry = itemPool[index]
		if entry.box.Visible then
			entry.box.Visible = false
		end
		if entry.text.Visible then
			entry.text.Visible = false
		end
	end

	-- Hit markers: an X and the damage number for half a second.
	if not state.hitMarkersEnabled and #hitList > 0 then
		hitList = {}
	end
	for index = #hitList, 1, -1 do
		if now - hitList[index].at > HIT_TIME then
			table.remove(hitList, index)
		end
	end
	for index = 1, #hitList do
		local hit = hitList[index]
		local item = hitPool[index]
		if item == nil then
			local mark = new("Frame", extrasLayer, {
				Name = "HitMark_" .. index,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(0, 0),
				Size = UDim2.fromOffset(22, 22),
				Visible = false,
				Active = false,
			})
			local barA = frame(mark, "A", 2, 10, 18, 2, P.White, 1)
			barA.Rotation = 45
			local barB = frame(mark, "B", 2, 10, 18, 2, P.White, 1)
			barB.Rotation = -45
			local text = new("TextLabel", extrasLayer, {
				Name = "HitText_" .. index,
				Text = "",
				Font = FONT_BOLD,
				TextSize = 13,
				TextColor3 = P.Red,
				TextXAlignment = CENTER,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(0, 0),
				Size = UDim2.fromOffset(70, 16),
				Visible = false,
				Active = false,
			})
			text.TextStrokeTransparency = 0.3
			text.TextStrokeColor3 = P.Black
			item = { mark = mark, text = text }
			hitPool[index] = item
		end
		if item.mark.Visible ~= true then
			item.mark.Visible = true
		end
		item.mark.Position = UDim2.fromOffset(hit.x, hit.y)
		if item.text.Visible ~= true then
			item.text.Visible = true
		end
		local damageText = "-" .. tostring(math.floor(hit.damage + 0.5))
		if item.text.Text ~= damageText then
			item.text.Text = damageText
		end
		item.text.Position = UDim2.fromOffset(hit.x - 35, hit.y + 14)
	end
	for index = #hitList + 1, #hitPool do
		local item = hitPool[index]
		if item.mark.Visible then
			item.mark.Visible = false
		end
		if item.text.Visible then
			item.text.Visible = false
		end
	end

	-- Kill feed: recent deaths on the right side for four seconds.
	if not state.killFeedEnabled and #feedList > 0 then
		feedList = {}
	end
	for index = #feedList, 1, -1 do
		if now - feedList[index].at > FEED_TIME then
			table.remove(feedList, index)
		end
	end
	for index = 1, #feedList do
		local item = feedList[index]
		local text = feedPool[index]
		if text == nil then
			text = new("TextLabel", extrasLayer, {
				Name = "KillFeed_" .. index,
				Text = "",
				Font = FONT_BOLD,
				TextSize = 12,
				TextColor3 = P.Text,
				TextXAlignment = RIGHT,
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Position = UDim2.fromOffset(vpX - 244, 70 + (index - 1) * 20),
				Size = UDim2.fromOffset(230, 18),
				Visible = false,
				Active = false,
			})
			text.TextStrokeTransparency = 0.3
			text.TextStrokeColor3 = P.Black
			feedPool[index] = text
		end
		if text.Visible ~= true then
			text.Visible = true
		end
		if text.Text ~= item.text then
			text.Text = item.text
		end
		text.Position = UDim2.fromOffset(vpX - 244, 70 + (index - 1) * 20)
	end
	for index = #feedList + 1, #feedPool do
		local text = feedPool[index]
		if text.Visible then
			text.Visible = false
		end
	end
end

-- ============================================================================
-- Aimbot: target search, mouse steering, toggle key and FOV circle
-- ============================================================================
do
	local AIM_INPUT = {
		Mouse2 = { mouse = Enum.UserInputType.MouseButton2, label = "Right Mouse" },
		E = { key = Enum.KeyCode.E, label = "E" },
		Q = { key = Enum.KeyCode.Q, label = "Q" },
		LeftAlt = { key = Enum.KeyCode.LeftAlt, label = "Left Alt" },
	}
	local aimState = {
		held = false,
		keyWasDown = false,
		keyName = nil,
		toggleMode = nil,
		lockId = nil,
		status = "Off",
		targetName = "--",
		distance = "--",
		highlight = nil,
		highlightChar = nil,
	}

	local function aimKeyDown()
		local input = AIM_INPUT[state.aimKey]
		if not input then
			return false
		end
		local ok, down
		if input.mouse then
			ok, down = pcall(function()
				return UserInputService:IsMouseButtonPressed(input.mouse)
			end)
		else
			ok, down = pcall(function()
				return UserInputService:IsKeyDown(input.key)
			end)
		end
		return ok and down == true
	end

	-- --- Target eligibility --------------------------------------------------
	-- One rule for every aimbot and Trigger Bot target, checked again on every
	-- frame and for the current lock:
	--   * a bot target must be a live, non-player NPC: no real player character,
	--     not the local character, not removed from Workspace;
	--   * a player target must be a live other player on the active character;
	--   * teammates are never picked while the team check is on. Team membership
	--     comes from the Roblox Team object and from common team attributes and
	--     values, so games with custom teams are covered too.
	local TEAM_FIELDS = { "team", "teamid", "teamname", "teamnumber", "teamindex", "faction" }
	local AIM_STICKY_BONUS = 0.75
	local TRIGGER_STICKY = 1.25

	local function teamFieldKey(name)
		local key = string.lower(tostring(name))
		key = string.gsub(key, "[%s_%-%.]", "")
		for _, field in ipairs(TEAM_FIELDS) do
			if key == field then
				return field
			end
		end
		return nil
	end

	local function addTeamTags(object, tags)
		if not object then
			return
		end
		local attrsOk, attrs = pcall(function()
			return object:GetAttributes()
		end)
		if attrsOk and type(attrs) == "table" then
			for name, value in pairs(attrs) do
				local field = teamFieldKey(name)
				if field and (type(value) == "string" or type(value) == "number") and tostring(value) ~= "" then
					tags[field .. "=" .. string.lower(tostring(value))] = true
				end
			end
		end
		local kidsOk, kids = pcall(function()
			return object:GetChildren()
		end)
		if kidsOk and type(kids) == "table" then
			for _, child in ipairs(kids) do
				local class = child.ClassName
				if class == "StringValue" or class == "IntValue" or class == "NumberValue" or class == "ObjectValue" then
					local field = teamFieldKey(child.Name)
					if field then
						local valueOk, value = pcall(function()
							return child.Value
						end)
						if valueOk and value ~= nil then
							if type(value) == "string" or type(value) == "number" then
								tags[field .. "=" .. string.lower(tostring(value))] = true
							elseif typeof(value) == "Instance" then
								local nameOk, valueName = pcall(function()
									return value.Name
								end)
								if nameOk and type(valueName) == "string" and valueName ~= "" then
									tags[field .. "=" .. string.lower(valueName)] = true
								end
							end
						end
					end
				end
			end
		end
	end

	local function playerTeamTags(otherPlayer)
		local tags = {}
		if not otherPlayer then
			return tags
		end
		local teamOk, team = pcall(function()
			return otherPlayer.Team
		end)
		if teamOk and team ~= nil then
			local nameOk, teamName = pcall(function()
				return team.Name
			end)
			if nameOk and type(teamName) == "string" and teamName ~= "" then
				tags["robloxteam=" .. string.lower(teamName)] = true
			end
		end
		addTeamTags(otherPlayer, tags)
		return tags
	end

	local function localTeamTags()
		local tags = playerTeamTags(player)
		if player.Character then
			addTeamTags(player.Character, tags)
			-- Match npcEligible: team tags on the Humanoid count for the local side too.
			local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
			addTeamTags(humanoid, tags)
		end
		return tags
	end

	local function sameTeamTags(entityTags, localTags)
		if localTags == nil or next(localTags) == nil or next(entityTags) == nil then
			return false
		end
		for tag in pairs(entityTags) do
			if localTags[tag] then
				return true
			end
		end
		return false
	end

	-- A live NPC bot: not a real player's character, not the local character, not a
	-- teammate when excludeTeam is on.
	local function npcEligible(info, excludeTeam, localTags)
		if not info or not info.alive or info.player ~= nil then
			return false
		end
		local character = info.character
		local humanoid = info.humanoid
		if character == nil or humanoid == nil or character == player.Character then
			return false
		end
		if character.Parent == nil or humanoid.Parent == nil or humanoid.Health <= 0 then
			return false
		end
		-- The bot list is a snapshot: a model can become a real player character.
		if ownedByPlayer(character) then
			return false
		end
		if excludeTeam and localTags ~= nil and next(localTags) ~= nil then
			local tags = {}
			addTeamTags(character, tags)
			addTeamTags(humanoid, tags)
			if sameTeamTags(tags, localTags) then
				return false
			end
		end
		return true
	end

	local function playerEligible(info, localTags)
		if not info or not info.alive or info.player == nil or info.player == player then
			return false
		end
		local character = info.character
		local humanoid = info.humanoid
		if character == nil or humanoid == nil then
			return false
		end
		if info.player.Character ~= character or character.Parent == nil or humanoid.Parent == nil then
			return false
		end
		if humanoid.Health <= 0 then
			return false
		end
		if state.aimTeamCheck and localTags ~= nil and sameTeamTags(playerTeamTags(info.player), localTags) then
			return false
		end
		return true
	end

	local function aimEligible(info, localTags)
		if info == nil then
			return false
		end
		if info.player ~= nil then
			return state.aimPlayers == true and playerEligible(info, localTags)
		end
		return state.aimBots == true and npcEligible(info, state.aimTeamCheck, localTags)
	end

	local function aimPartFor(info)
		local character = info and info.character
		if not character then
			return nil
		end
		local head = info.head
		if head ~= nil and (head.Parent == nil or not partInsideCharacter(head, character)) then
			head = nil
		end
		local root = info.root
		if root ~= nil and (root.Parent == nil or not partInsideCharacter(root, character)) then
			root = nil
		end
		if state.aimPart == "Head" then
			return head or root
		end
		return root or head
	end

	local function aimWallBlocked(camera, part, otherCharacter)
		-- True when a wall or part sits between the camera and the target part.
		local origin = camera.CFrame.Position
		local direction = part.Position - origin
		if direction.Magnitude < 0.01 then
			return false
		end
		local params = nil
		if type(RaycastParams) == "table" and type(RaycastParams.new) == "function" then
			local paramOk, made = pcall(function()
				local rayParams = RaycastParams.new()
				rayParams.FilterType = Enum.RaycastFilterType.Exclude
				local ignore = {}
				if player.Character then
					table.insert(ignore, player.Character)
				end
				if otherCharacter and otherCharacter ~= player.Character then
					table.insert(ignore, otherCharacter)
				end
				rayParams.FilterDescendantsInstances = ignore
				rayParams.IgnoreWater = true
				return rayParams
			end)
			if paramOk then
				params = made
			end
		end
		local ok, result
		if params then
			ok, result = pcall(function()
				return Workspace:Raycast(origin, direction, params)
			end)
		else
			ok, result = pcall(function()
				return Workspace:Raycast(origin, direction)
			end)
		end
		if not ok then
			return false
		end
		return result ~= nil
	end

	-- --- Steering ---------------------------------------------------------
	-- Right mouse look: Roblox turns the camera with the mouse and keeps the pointer
	-- frozen in place (GetMouseLocation stops following the cursor), so the camera is
	-- turned directly from a render step that runs right after the default camera.
	-- A free pointer (aim key E / Q / Left Alt, or Toggle Mode) is moved with
	-- mousemoverel. Executors without a working mousemoverel use the camera turn too.
	local AIM_CAMERA_BIND = "XTRAA_AimCamera"

	local steer = {
		mouseOk = true, -- false when mousemoverel is missing or does not move the pointer
		carryX = 0,
		carryY = 0,
		probeX = nil,
		probeY = nil,
		probeStepX = 0,
		probeStepY = 0,
		missFrames = 0,
		camPart = nil,
		camHumanoid = nil,
		camLook = nil,
		camFactor = 0,
		camBound = false,
		camSeq = 0,
		camSeen = 0,
		camMissed = 0,
		leadX = 0,
		leadY = 0,
		leadZ = 0,
	}

	local function resetAimSteer()
		steer.carryX, steer.carryY = 0, 0
		steer.probeX, steer.probeY = nil, nil
		steer.probeStepX, steer.probeStepY = 0, 0
		steer.camPart = nil
		steer.camHumanoid = nil
		steer.camLook = nil
		steer.camFactor = 0
		steer.leadX, steer.leadY, steer.leadZ = 0, 0, 0
	end

	local function aimCameraStep()
		local part = steer.camPart
		local humanoid = steer.camHumanoid
		-- Stop at once when the target part leaves, the target dies or the lock ends.
		if not part or part.Parent == nil or (humanoid ~= nil and (humanoid.Parent == nil or humanoid.Health <= 0))
			or destroyed or not loaded or not state.aimbotEnabled or not aimState.held then
			steer.camPart = nil
			steer.camLook = nil
			steer.camHumanoid = nil
			return
		end
		if steer.camSeen ~= steer.camSeq then
			steer.camSeen = steer.camSeq
			steer.camMissed = 0
		else
			steer.camMissed = steer.camMissed + 1
			if steer.camMissed >= 12 then
				-- updateAim stopped refreshing the lock: give the camera back to the game.
				steer.camPart = nil
				steer.camLook = nil
				steer.camHumanoid = nil
				return
			end
		end
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		pcall(function()
			local current = camera.CFrame
			local position = current.Position
			local target = part.Position
			-- Aim Prediction shifts the look point ahead of a moving target.
			local want = Vector3.new(
				target.X + steer.leadX - position.X,
				target.Y + steer.leadY - position.Y,
				target.Z + steer.leadZ - position.Z
			)
			if want.Magnitude < 0.05 then
				return
			end
			want = want.Unit
			if math.abs(want.Y) > 0.999 then
				-- Almost straight up or down: a tiny side offset keeps lookAt's up vector valid.
				want = Vector3.new(want.X + 0.001, want.Y > 0 and 0.999 or -0.999, want.Z).Unit
			end
			local base = steer.camLook or current.LookVector
			local blended = base:Lerp(want, steer.camFactor)
			if blended.Magnitude < 0.05 then
				blended = want
			end
			steer.camLook = blended.Unit
			camera.CFrame = CFrame.lookAt(position, position + steer.camLook)
		end)
	end

	local function aimCameraOn(part, factor, humanoid)
		steer.camPart = part
		steer.camHumanoid = humanoid
		steer.camFactor = factor
		steer.camSeq = steer.camSeq + 1
		if not steer.camBound then
			local ok = pcall(function()
				RunService:BindToRenderStep(AIM_CAMERA_BIND, Enum.RenderPriority.Camera.Value + 2, aimCameraStep)
			end)
			steer.camBound = ok
		end
	end

	V2.stopAimCamera = function()
		steer.camPart = nil
		steer.camHumanoid = nil
		steer.camLook = nil
		steer.camFactor = 0
		if steer.camBound then
			steer.camBound = false
			pcall(function()
				RunService:UnbindFromRenderStep(AIM_CAMERA_BIND)
			end)
		end
	end

	local function rightMouseLook()
		-- True while the right mouse button is held: the camera turns with the mouse.
		local ok, down = pcall(function()
			return UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
		end)
		return ok and down == true
	end

	local function aimSteer(camera, part, factor, lookMode, humanoid)
		if lookMode or not steer.mouseOk or type(mousemoverel) ~= "function" then
			-- Turn the camera toward the target; the target then settles in the middle
			-- of the screen, inside the FOV circle.
			aimCameraOn(part, factor, humanoid)
			return
		end
		steer.camPart = nil
		steer.camLook = nil
		steer.camHumanoid = nil
		steer.camFactor = 0
		-- Free pointer: move the real mouse toward the target. WorldToViewportPoint
		-- matches GetMouseLocation(), which ignores the top bar inset.
		pcall(function()
			local mousePos = UserInputService:GetMouseLocation()
			if steer.probeX and (steer.probeStepX ~= 0 or steer.probeStepY ~= 0) then
				if math.abs(mousePos.X - steer.probeX) >= 0.5 or math.abs(mousePos.Y - steer.probeY) >= 0.5 then
					steer.missFrames = 0
				else
					-- The pointer did not move after a mouse step: this mousemoverel
					-- does nothing, so the camera turn takes over.
					steer.missFrames = steer.missFrames + 1
					if steer.missFrames >= 8 then
						steer.mouseOk = false
					end
				end
			end
			local target = part.Position
			local screenPoint = camera:WorldToViewportPoint(Vector3.new(
				target.X + steer.leadX, target.Y + steer.leadY, target.Z + steer.leadZ
			))
			local dx = screenPoint.X - mousePos.X
			local dy = screenPoint.Y - mousePos.Y
			if math.abs(dx) <= 0.05 and math.abs(dy) <= 0.05 then
				steer.carryX, steer.carryY = 0, 0
				steer.probeX, steer.probeY = mousePos.X, mousePos.Y
				steer.probeStepX, steer.probeStepY = 0, 0
				return
			end
			-- mousemoverel takes whole pixels: keep the small leftover part for the next frame.
			local totalX = dx * factor + steer.carryX
			local totalY = dy * factor + steer.carryY
			local moveX = math.floor(math.abs(totalX) + 0.5) * (totalX < 0 and -1 or 1)
			local moveY = math.floor(math.abs(totalY) + 0.5) * (totalY < 0 and -1 or 1)
			steer.carryX = totalX - moveX
			steer.carryY = totalY - moveY
			steer.probeX, steer.probeY = mousePos.X, mousePos.Y
			steer.probeStepX, steer.probeStepY = moveX, moveY
			if moveX ~= 0 or moveY ~= 0 then
				mousemoverel(moveX, moveY)
			end
		end)
	end

	local function clearAimHighlight()
		local box = V2.aimTargetBox
		if box and box.Visible then
			box.Visible = false
		end
		for _, corner in ipairs(V2.aimTargetCorners or {}) do
			if corner.frame.Visible then
				corner.frame.Visible = false
			end
		end
		if V2.aimTargetTag and V2.aimTargetTag.Visible then
			V2.aimTargetTag.Visible = false
		end
		if aimState.highlight then
			pcall(function()
				aimState.highlight:Destroy()
			end)
			aimState.highlight = nil
			aimState.highlightChar = nil
		end
	end
	V2.clearAimHighlight = clearAimHighlight

	local function showAimHighlight(camera, info)
		local box = V2.aimTargetBox
		if not box then
			return
		end
		local character = info.character
		-- 3D Highlight object: glows the target character on your screen.
		if character then
			if aimState.highlightChar ~= character or (aimState.highlight and aimState.highlight.Parent == nil) then
				if aimState.highlight then
					pcall(function()
						aimState.highlight:Destroy()
					end)
					aimState.highlight = nil
				end
				aimState.highlightChar = nil
				local madeOk, made = pcall(function()
					local object = Instance.new("Highlight")
					object.Name = "XTRAA_AimTarget"
					object.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
					object.FillTransparency = 0.72
					object.OutlineTransparency = 0.08
					object.Adornee = character
					object.Parent = character
					return object
				end)
				if madeOk and made then
					aimState.highlight = made
					aimState.highlightChar = character
				end
			end
			if aimState.highlight then
				aimState.highlight.FillColor = theme.Accent
				aimState.highlight.OutlineColor = mixColor(theme.Accent, P.White, 0.4)
				aimState.highlight.Enabled = true
			end
		end
		-- 2D box, corner brackets and tag around the target on your screen.
		local bounds = aimState.bounds
		if bounds == nil then
			bounds = {}
			aimState.bounds = bounds
		end
		local xMin, yMin, xMax, yMax = characterScreenBounds(camera, character, info.humanoid, bounds, info.anchorPos, info.root or info.head, V2.espClock or 0)
		if not xMin then
			box.Visible = false
			for _, corner in ipairs(V2.aimTargetCorners) do
				corner.frame.Visible = false
			end
			V2.aimTargetTag.Visible = false
			return
		end
		local viewport = screenGui.AbsoluteSize
		local vpX = viewport.X > 0 and viewport.X or 1280
		local vpY = viewport.Y > 0 and viewport.Y or 720
		xMin = math.clamp(xMin, -vpX, vpX * 2)
		xMax = math.clamp(xMax, -vpX, vpX * 2)
		yMin = math.clamp(yMin, -vpY, vpY * 2)
		yMax = math.clamp(yMax, -vpY, vpY * 2)
		local pad = 6
		local left, top = xMin - pad, yMin - pad
		local boxW = math.max(xMax - xMin + pad * 2, 10)
		local boxH = math.max(yMax - yMin + pad * 2, 10)
		box.Position = UDim2.fromOffset(left, top)
		box.Size = UDim2.fromOffset(boxW, boxH)
		box.Visible = true
		local cornerSize = 14
		for _, corner in ipairs(V2.aimTargetCorners) do
			corner.frame.Position = UDim2.fromOffset(
				corner.right and (left + boxW - cornerSize) or left,
				corner.bottom and (top + boxH - cornerSize) or top
			)
			corner.frame.Visible = true
		end
		local tag = V2.aimTargetTag
		tag.Position = UDim2.fromOffset(math.clamp(left + boxW * 0.5 - 31, 2, vpX - 64), math.clamp(top - 20, 2, vpY - 18))
		tag.Visible = true
	end

	-- Center of the camera viewport: the aim circle and the Trigger Bot area use it.
	local function viewportCenter(camera)
		local cameraViewport = camera.ViewportSize
		local guiViewport = screenGui.AbsoluteSize
		local vpX = (cameraViewport and cameraViewport.X > 0) and cameraViewport.X or (guiViewport.X > 0 and guiViewport.X or 1280)
		local vpY = (cameraViewport and cameraViewport.Y > 0) and cameraViewport.Y or (guiViewport.Y > 0 and guiViewport.Y or 720)
		return vpX * 0.5, vpY * 0.5
	end

	V2.refreshAimUi = function()
		local ui = V2.aimUi
		if not ui then
			return
		end
		local function setText(key, value)
			local object = ui[key]
			if object and object.Text ~= value then
				object.Text = value
			end
		end
		local input = AIM_INPUT[state.aimKey]
		local keyName = input and input.label or "Right Mouse"
		setText("key", (state.aimToggle and "Toggle " or "Hold ") .. keyName)
		local status = state.aimbotEnabled and aimState.status or "Off"
		setText("state", status)
		local statusColor = P.Muted
		if status == "Locked" then
			statusColor = P.Green
		elseif status == "Aiming" then
			statusColor = P.Amber
		elseif status == "Ready" or status == "No target" then
			statusColor = P.Subtext
		end
		if ui.state and ui.state.TextColor3 ~= statusColor then
			ui.state.TextColor3 = statusColor
		end
		setText("target", state.aimbotEnabled and aimState.targetName or "--")
		setText("distance", state.aimbotEnabled and aimState.distance or "--")
	end

	V2.updateAim = function(dt)
		local circle = V2.aimCircle
		local showCircle = state.aimbotEnabled and state.aimShowFov
		if circle then
			if circle.Visible ~= showCircle then
				circle.Visible = showCircle
			end
			if showCircle then
				local diameter = math.max(8, math.floor(state.aimFov * 2 + 0.5))
				if circle.Size.X.Offset ~= diameter then
					circle.Size = UDim2.fromOffset(diameter, diameter)
				end
			end
		end

		aimState.status = "Off"
		aimState.targetName = "--"
		aimState.distance = "--"

		if not state.aimbotEnabled then
			aimState.held = false
			aimState.keyWasDown = false
			aimState.lockId = nil
			clearAimHighlight()
			resetAimSteer()
			return
		end

		local down = aimKeyDown()
		if aimState.keyName ~= state.aimKey or aimState.toggleMode ~= state.aimToggle then
			-- A new aim key or activation mode starts clean: an old Toggle Mode lock does not carry over.
			aimState.keyName = state.aimKey
			aimState.toggleMode = state.aimToggle
			aimState.held = false
			aimState.keyWasDown = down
			aimState.lockId = nil
		end
		if state.aimToggle then
			if down and not aimState.keyWasDown then
				aimState.held = not aimState.held
			end
		else
			aimState.held = down
		end
		aimState.keyWasDown = down

		if not aimState.held then
			aimState.status = "Ready"
			aimState.lockId = nil
			clearAimHighlight()
			resetAimSteer()
			return
		end
		aimState.status = "Aiming"

		local camera = Workspace.CurrentCamera
		if not camera then
			aimState.status = "No target"
			aimState.lockId = nil
			clearAimHighlight()
			resetAimSteer()
			return
		end
		-- WorldToViewportPoint uses the camera viewport, so the aim circle center is the
		-- middle of camera.ViewportSize (the screen without the top bar).
		local centerX, centerY = viewportCenter(camera)
		local cameraPos = camera.CFrame.Position
		local fov = state.aimFov
		local maxDistance = state.aimMaxDistance

		-- The eligibility rule runs before every candidate is scored and before the
		-- current lock is kept: a dead, removed, team-changed or player-owned target
		-- is dropped on this same frame.
		local priority = state.aimPriority
		local teamTags = state.aimTeamCheck and localTeamTags() or nil
		local lockId = aimState.lockId
		local bestInfo, bestPart, bestScore, bestScreen = nil, nil, math.huge, math.huge
		local lockInfo, lockPart, lockScore, lockScreen = nil, nil, math.huge, math.huge
		for _, info in ipairs(otherEntities(state.aimPlayers, state.aimBots)) do
			if aimEligible(info, teamTags) then
				local part = aimPartFor(info)
				if part ~= nil then
					local distance = (part.Position - cameraPos).Magnitude
					if distance > 0.01 and distance <= maxDistance then
						local screenPoint = camera:WorldToViewportPoint(part.Position)
						if screenPoint.Z > 0 then
							local dx = screenPoint.X - centerX
							local dy = screenPoint.Y - centerY
							local screenDistance = math.sqrt(dx * dx + dy * dy)
							if screenDistance <= fov and (not state.aimWallCheck or not aimWallBlocked(camera, part, info.character)) then
								-- Target Priority: Crosshair = closest to the crosshair, Distance = nearest
								-- player in studs, Health = lowest health. Ties go to the crosshair.
								local score = screenDistance
								if priority == "Distance" then
									score = distance
								elseif priority == "Health" then
									score = math.max(info.humanoid.Health, 0)
								end
								local better = score < bestScore - 1e-4
									or (math.abs(score - bestScore) <= 1e-4 and screenDistance < bestScreen)
								if better then
									bestInfo, bestPart, bestScore, bestScreen = info, part, score, screenDistance
								end
								if lockId ~= nil and info.id == lockId then
									lockInfo, lockPart, lockScore, lockScreen = info, part, score, screenDistance
								end
							end
						end
					end
				end
			end
		end

		-- Keep the current target while it is still valid and close to the best one,
		-- so the lock does not flip between two similar targets on every frame.
		if lockInfo ~= nil and lockInfo ~= bestInfo and lockScore * AIM_STICKY_BONUS <= bestScore then
			bestInfo, bestPart, bestScore, bestScreen = lockInfo, lockPart, lockScore, lockScreen
		end

		if not bestInfo or not bestPart then
			aimState.lockId = nil
			aimState.status = "No target"
			clearAimHighlight()
			resetAimSteer()
			return
		end
		aimState.lockId = bestInfo.id

		aimState.status = "Locked"
		aimState.targetName = bestInfo.name
		aimState.distance = formatDistance((bestPart.Position - camera.CFrame.Position).Magnitude)

		-- Frame-time independent step: smoothness 0 snaps at once, 95 moves slowly.
		-- Steer first: the lock on the target must never depend on the drawing code below.
		local factor = (100 - math.clamp(state.aimSmoothness, 0, 95)) / 100
		local step = 1 - (1 - factor) ^ (math.max(dt, 0.001) * 60)
		-- Aim Prediction: move the aim point ahead of a moving target by its speed.
		steer.leadX, steer.leadY, steer.leadZ = 0, 0, 0
		if state.aimLead then
			local velocity = bestPart.AssemblyLinearVelocity
			if velocity ~= nil then
				local leadTime = math.max(0, state.aimLeadMs) / 1000
				steer.leadX, steer.leadY, steer.leadZ = velocity.X * leadTime, velocity.Y * leadTime, velocity.Z * leadTime
			end
		end
		aimSteer(camera, bestPart, math.clamp(step, 0.02, 1), rightMouseLook(), bestInfo.humanoid)

		if state.aimHighlight then
			showAimHighlight(camera, bestInfo)
		else
			clearAimHighlight()
		end
	end

	-- --- Trigger Bot --------------------------------------------------------
	-- NPC bots are always allowed. Other players only while Players Allowed is on,
	-- and teammates are skipped while the Aimbot team check is on. When an eligible
	-- target stays in the target area for the activation delay, XTRAA calls
	-- Tool:Activate() on the equipped tool, then waits for the cooldown.
	local TRIGGER_INPUT = {
		F = { key = Enum.KeyCode.F, label = "F" },
		G = { key = Enum.KeyCode.G, label = "G" },
		T = { key = Enum.KeyCode.T, label = "T" },
		LeftAlt = { key = Enum.KeyCode.LeftAlt, label = "Left Alt" },
	}
	local TRIGGER_STATUS_COLOR = {
		Standby = "Muted", ["No tool"] = "Amber", Searching = "Ice",
		Tracking = "Amber", Cooldown = "Subtext", Firing = "Green",
	}
	local triggerState = {
		status = "Off",
		armed = false,
		clock = 0,
		targetId = nil,
		targetName = nil,
		targetDistance = nil,
		targetSince = nil,
		lastFire = -math.huge,
		shots = 0,
		burstLeft = nil,
	}

	-- Trigger Bot target rule: NPC bots always, other players only with Players
	-- Allowed (playerEligible keeps the Aimbot team check).
	local function triggerEligible(info, localTags)
		if info == nil then
			return false
		end
		if info.player ~= nil then
			return state.triggerPlayers == true and playerEligible(info, localTags)
		end
		return npcEligible(info, true, localTags)
	end

	local function triggerKeyName()
		if state.triggerKey == "None" then
			return "always"
		end
		local input = TRIGGER_INPUT[state.triggerKey]
		return input and input.label or tostring(state.triggerKey)
	end

	local function triggerKeyDown()
		if state.triggerKey == "None" then
			return true
		end
		local input = TRIGGER_INPUT[state.triggerKey]
		if not input then
			return false
		end
		local ok, down = pcall(function()
			return UserInputService:IsKeyDown(input.key)
		end)
		return ok and down == true
	end

	local function triggerTool()
		local character = player.Character
		return character and character:FindFirstChildOfClass("Tool") or nil
	end

	local function triggerClearTarget()
		triggerState.targetId = nil
		triggerState.targetName = nil
		triggerState.targetDistance = nil
		triggerState.targetSince = nil
		triggerState.burstLeft = nil
	end

	-- The pill at the top of the screen and the ring around the target area.
	local function triggerIndicatorRefresh()
		local indicator = V2.triggerIndicator
		if not indicator then
			return
		end
		local status = triggerState.status
		local visible = state.triggerEnabled == true and status ~= "Off"
		if indicator.Visible ~= visible then
			indicator.Visible = visible
		end
		local circle = V2.triggerCircle
		local circleOn = visible and triggerState.armed == true
		if circle then
			if circle.Visible ~= circleOn then
				circle.Visible = circleOn
			end
			if circleOn then
				local diameter = math.max(8, math.floor(state.triggerFov * 2 + 0.5))
				if circle.Size.X.Offset ~= diameter then
					circle.Size = UDim2.fromOffset(diameter, diameter)
				end
			end
		end
		if not visible then
			return
		end
		local text
		if status == "Standby" then
			text = "Trigger: press " .. triggerKeyName()
		else
			text = "Trigger: " .. status
		end
		if V2.triggerIndicatorText.Text ~= text then
			V2.triggerIndicatorText.Text = text
		end
		local palette = { Muted = P.Muted, Subtext = P.Subtext, Ice = P.Ice, Amber = P.Amber, Green = P.Green }
		local color = palette[TRIGGER_STATUS_COLOR[status] or "Subtext"] or P.Subtext
		if V2.triggerIndicatorDot.BackgroundColor3 ~= color then
			V2.triggerIndicatorDot.BackgroundColor3 = color
		end
		if V2.triggerIndicatorStroke.Color ~= color then
			V2.triggerIndicatorStroke.Color = color
		end
	end

	V2.stopTrigger = function()
		triggerState.status = "Off"
		triggerState.armed = false
		triggerState.clock = 0
		triggerState.lastFire = -math.huge
		triggerState.shots = 0
		triggerState.burstLeft = nil
		triggerClearTarget()
		triggerIndicatorRefresh()
	end

	V2.refreshTriggerUi = function()
		local ui = V2.triggerUi
		if not ui or not ui.state then
			return
		end
		local on = state.triggerEnabled == true
		local status = on and triggerState.status or "Off"
		local lit = on and triggerState.armed == true and triggerState.targetName ~= nil
		local function setRow(entry, value, colorOn)
			if entry.value.Text ~= value then
				entry.value.Text = value
			end
			local color = colorOn and theme.AccentSoft or P.Subtext
			if entry.value.TextColor3 ~= color then
				entry.value.TextColor3 = color
			end
		end
		setRow(ui.state, status, status == "Searching" or status == "Tracking" or status == "Cooldown" or status == "Firing")
		setRow(ui.target, (lit and triggerState.targetName) or "--", lit)
		setRow(ui.distance, (lit and triggerState.targetDistance) or "--", lit)
		setRow(ui.shots, tostring(on and triggerState.shots or 0), on and triggerState.shots > 0)
		triggerIndicatorRefresh()
	end

	V2.updateTrigger = function(dt)
		dt = tonumber(dt) or 0
		if dt < 0 then
			dt = 0
		end
		if state.triggerEnabled ~= true then
			if triggerState.status ~= "Off" then
				triggerState.status = "Off"
				triggerState.armed = false
				triggerState.clock = 0
				triggerState.lastFire = -math.huge
				triggerState.shots = 0
				triggerState.burstLeft = nil
				triggerClearTarget()
				triggerIndicatorRefresh()
			end
			return
		end
		triggerState.clock = triggerState.clock + dt
		if not triggerKeyDown() then
			triggerState.armed = false
			triggerState.status = "Standby"
			triggerClearTarget()
			triggerIndicatorRefresh()
			return
		end
		triggerState.armed = true

		local tool = triggerTool()
		if not tool then
			triggerState.status = "No tool"
			triggerClearTarget()
			triggerIndicatorRefresh()
			return
		end
		local camera = Workspace.CurrentCamera
		if not camera then
			triggerState.status = "Searching"
			triggerClearTarget()
			triggerIndicatorRefresh()
			return
		end

		-- Closest eligible target to the crosshair inside the target area.
		local centerX, centerY = viewportCenter(camera)
		local cameraPos = camera.CFrame.Position
		local area = state.triggerFov
		local range = state.triggerRange
		local localTags = localTeamTags()
		local lockId = triggerState.targetId
		local bestInfo, bestPart, bestScreen = nil, nil, math.huge
		local lockInfo, lockPart, lockScreen = nil, nil, math.huge
		for _, info in ipairs(otherEntities(state.triggerPlayers == true, true)) do
			if triggerEligible(info, localTags) then
				local part = aimPartFor(info)
				if part ~= nil then
					local distance = (part.Position - cameraPos).Magnitude
					if distance > 0.01 and distance <= range then
						local screenPoint = camera:WorldToViewportPoint(part.Position)
						if screenPoint.Z > 0 then
							local dx = screenPoint.X - centerX
							local dy = screenPoint.Y - centerY
							local screenDistance = math.sqrt(dx * dx + dy * dy)
							if screenDistance <= area and (not state.triggerLos or not aimWallBlocked(camera, part, info.character)) then
								if screenDistance < bestScreen then
									bestInfo, bestPart, bestScreen = info, part, screenDistance
								end
								if lockId ~= nil and info.id == lockId then
									lockInfo, lockPart, lockScreen = info, part, screenDistance
								end
							end
						end
					end
				end
			end
		end
		-- Keep the current target while it stays valid and close to the best one.
		if lockInfo ~= nil and lockInfo ~= bestInfo and lockScreen <= bestScreen * TRIGGER_STICKY then
			bestInfo, bestPart, bestScreen = lockInfo, lockPart, lockScreen
		end
		if not bestInfo then
			triggerState.status = "Searching"
			triggerClearTarget()
			triggerIndicatorRefresh()
			return
		end

		if triggerState.targetId ~= bestInfo.id then
			triggerState.targetId = bestInfo.id
			triggerState.targetSince = triggerState.clock
			triggerState.burstLeft = nil
		end
		triggerState.targetName = bestInfo.name
		triggerState.targetDistance = formatDistance((bestPart.Position - cameraPos).Magnitude)
		local held = triggerState.targetSince and (triggerState.clock - triggerState.targetSince) or 0
		local delay = math.max(0, state.triggerDelay) / 1000
		local cooldown = math.max(0, state.triggerCooldown) / 1000
		local burst = math.clamp(math.floor(state.triggerBurst or 1), 1, 5)
		local burstPause = math.max(0, state.triggerBurstPause or 0) / 1000
		if triggerState.burstLeft == nil then
			triggerState.burstLeft = burst
		end
		local sinceFire = triggerState.clock - triggerState.lastFire
		local burstReady = true
		if triggerState.burstLeft <= 0 then
			-- The burst is done: the next burst waits for the burst pause (and the cooldown).
			burstReady = sinceFire + 1e-6 >= burstPause
			if burstReady then
				triggerState.burstLeft = burst
			end
		end
		if held + 1e-6 >= delay and sinceFire + 1e-6 >= cooldown and burstReady then
			local fired = pcall(function()
				tool:Activate()
			end)
			if fired then
				triggerState.lastFire = triggerState.clock
				triggerState.shots = triggerState.shots + 1
				triggerState.burstLeft = triggerState.burstLeft - 1
				triggerState.status = "Firing"
			else
				triggerState.status = "Tracking"
			end
		elseif held + 1e-6 < delay then
			triggerState.status = "Tracking"
		else
			triggerState.status = "Cooldown"
		end
		triggerIndicatorRefresh()
	end
end

-- ============================================================================
-- Games page: current game info and saved games
-- ============================================================================
do
	local SAVED_GAMES_FILE = "XTRAA_Games.cfg"
	local MAX_SAVED_GAMES = 8
	local savedGames = {}
	local gameInfo = {
		placeId = nil,
		jobId = "",
		name = nil,
		creator = nil,
		fetched = false,
		fetching = false,
	}

	local function safeNumber(value)
		if type(value) == "number" and value == value then
			return value
		end
		if type(value) == "string" then
			return tonumber(value)
		end
		return nil
	end

	local function readPlaceId()
		local ok, value = pcall(function()
			return game.PlaceId
		end)
		return ok and safeNumber(value) or nil
	end

	local function readJobId()
		local ok, value = pcall(function()
			return game.JobId
		end)
		if ok and type(value) == "string" then
			return value
		end
		return ""
	end

	local function readUptime()
		local ok, value = pcall(function()
			return Workspace.DistributedGameTime
		end)
		if ok and type(value) == "number" and value >= 0 then
			return value
		end
		return nil
	end

	local function readMaxPlayers()
		local ok, value = pcall(function()
			return Players.MaxPlayers
		end)
		if ok then
			local number = safeNumber(value)
			if number and number > 0 then
				return number
			end
		end
		return nil
	end

	local function displayGameName()
		if gameInfo.name and gameInfo.name ~= "" then
			return gameInfo.name
		end
		if gameInfo.placeId then
			return "Place " .. tostring(gameInfo.placeId)
		end
		return "Unknown place"
	end

	local function loadSavedGames()
		savedGames = {}
		local data = nil
		if type(isfile) == "function" and type(readfile) == "function" then
			local existsOk, exists = pcall(isfile, SAVED_GAMES_FILE)
			if existsOk and exists then
				local readOk, text = pcall(readfile, SAVED_GAMES_FILE)
				if readOk and type(text) == "string" then
					data = text
				end
			end
		end
		local function addLoaded(placeId, name)
			if not placeId or #savedGames >= MAX_SAVED_GAMES then
				return
			end
			for _, entry in ipairs(savedGames) do
				if entry.placeId == placeId then
					return
				end
			end
			table.insert(savedGames, {
				placeId = placeId,
				name = (type(name) == "string" and name ~= "" and name) or ("Place " .. tostring(placeId)),
			})
		end
		if data then
			-- Lines are "placeId|name". \r and \n are real carriage-return / newline escapes;
			-- Lua patterns have no %r or %n classes.
			for line in string.gmatch(data, "[^\r\n]+") do
				local idText, name = string.match(line, "^(%d+)|(.*)$")
				addLoaded(tonumber(idText), name)
			end
		elseif type(sharedEnv.XTRAA_SavedGames) == "table" then
			for _, entry in ipairs(sharedEnv.XTRAA_SavedGames) do
				if type(entry) == "table" then
					addLoaded(safeNumber(entry.placeId), entry.name)
				end
			end
		end
	end

	local function persistSavedGames()
		local lines = {}
		for _, entry in ipairs(savedGames) do
			local cleanName = string.gsub(tostring(entry.name), "[\r\n|]", " ")
			table.insert(lines, tostring(entry.placeId) .. "|" .. cleanName)
		end
		sharedEnv.XTRAA_SavedGames = savedGames
		if type(shared) == "table" then
			shared.XTRAA_SavedGames = savedGames
		end
		if type(writefile) == "function" then
			pcall(writefile, SAVED_GAMES_FILE, table.concat(lines, "\n"))
		end
	end

	local function refreshSavedList()
		local ui = V2.gamesUi
		if not ui then
			return
		end
		if ui.rows then
			for _, row in ipairs(ui.rows) do
				pcall(function()
					row.frame:Destroy()
				end)
			end
			table.clear(ui.rows)
		end
		if not ui.listFrame then
			return
		end
		for index, entry in ipairs(savedGames) do
			local row = frame(ui.listFrame, "SavedGameRow_" .. tostring(entry.placeId), 0, (index - 1) * 43, 482, 39, P.Row, 9)
			addStroke(row, P.Border, 0.94)
			local nameLabel = label(row, "Name", entry.name, 12, 4, 290, 16, 12, P.Text, true)
			nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
			label(row, "PlaceId", "Place ID: " .. tostring(entry.placeId), 12, 21, 290, 14, 10, P.Muted, false)
			local placeId = entry.placeId
			makeButton(row, 318, 6, 76, 27, "Copy ID", "secondary", function()
				V2.copyToClipboard(tostring(placeId), "Place ID")
			end, "Button_copySaved_" .. tostring(placeId))
			makeButton(row, 400, 6, 72, 27, "Remove", "danger", function()
				V2.removeSavedGame(placeId)
			end, "Button_removeSaved_" .. tostring(placeId))
			table.insert(ui.rows, { frame = row })
		end
		ui.listFrame.CanvasSize = UDim2.fromOffset(0, #savedGames * 43)
		if ui.empty then
			ui.empty.Visible = #savedGames == 0
		end
		if ui.emptyHint then
			ui.emptyHint.Visible = #savedGames == 0
		end
	end

	local function syncSavedName()
		-- A game saved before its name finished loading keeps the fallback name;
		-- update it once GetProductInfo has returned the real name.
		if not gameInfo.placeId or not gameInfo.name then
			return
		end
		local fallback = "Place " .. tostring(gameInfo.placeId)
		local changed = false
		for _, entry in ipairs(savedGames) do
			if entry.placeId == gameInfo.placeId and entry.name == fallback then
				entry.name = gameInfo.name
				changed = true
			end
		end
		if changed then
			persistSavedGames()
			refreshSavedList()
		end
	end

	local fetchGameInfo

	local function refreshGameUi()
		local ui = V2.gamesUi
		if not ui then
			return
		end
		-- Follow teleports: a new Place ID clears the old game name and starts a new lookup.
		local latestPlace = readPlaceId()
		if latestPlace and latestPlace ~= gameInfo.placeId then
			gameInfo.placeId = latestPlace
			gameInfo.name = nil
			gameInfo.creator = nil
			gameInfo.fetched = false
			gameInfo.fetching = false
		end
		gameInfo.jobId = readJobId()
		local placeId = gameInfo.placeId
		local jobId = gameInfo.jobId
		local uptime = readUptime()
		local maxPlayers = readMaxPlayers()
		local playerCount = 0
		local okPlayers, allPlayers = pcall(function()
			return Players:GetPlayers()
		end)
		if okPlayers and type(allPlayers) == "table" then
			playerCount = #allPlayers
		end

		local function setText(object, value)
			if object and object.Text ~= value then
				object.Text = value
			end
		end
		local nameText = displayGameName()
		if not gameInfo.fetched and gameInfo.name == nil then
			if placeId then
				nameText = "Loading game name..."
			else
				nameText = "Unknown place"
			end
		end
		setText(ui.name, nameText)
		local creatorText
		if gameInfo.creator then
			creatorText = "by " .. gameInfo.creator
		elseif not gameInfo.fetched then
			creatorText = placeId and "Reading game details..." or "Creator details are not available"
		else
			creatorText = "Creator details are not available"
		end
		setText(ui.creator, creatorText)
		if V2.overview and V2.overview.onGame then
			V2.overview.onGame(nameText, gameInfo.fetched, placeId ~= nil)
		end
		setText(ui.placeId, placeId and tostring(placeId) or "--")
		setText(ui.jobId, jobId ~= "" and jobId or "--")
		if maxPlayers then
			setText(ui.players, tostring(playerCount) .. " / " .. tostring(maxPlayers))
		else
			setText(ui.players, tostring(playerCount))
		end
		setText(ui.uptime, uptime and formatUptime(uptime) or "--")
		setText(ui.maxPlayers, maxPlayers and tostring(maxPlayers) or "--")
		setText(ui.player, player.DisplayName .. " (@" .. player.Name .. ")")
		local teamText = "None"
		pcall(function()
			local team = player.Team
			if team and type(team.Name) == "string" and team.Name ~= "" then
				teamText = team.Name
			end
		end)
		setText(ui.team, teamText)
		if not gameInfo.fetched and not gameInfo.fetching then
			fetchGameInfo()
		end
	end

	fetchGameInfo = function()
		if gameInfo.fetching or gameInfo.fetched then
			return
		end
		local placeId = gameInfo.placeId or readPlaceId()
		if not placeId then
			return
		end
		gameInfo.placeId = placeId
		gameInfo.fetching = true
		local requestPlaceId = placeId
		task.spawn(function()
			local ok, info = pcall(function()
				return game:GetService("MarketplaceService"):GetProductInfo(requestPlaceId, Enum.InfoType.Asset)
			end)
			if gameInfo.placeId ~= requestPlaceId then
				return
			end
			if ok and type(info) == "table" then
				if type(info.Name) == "string" and info.Name ~= "" then
					gameInfo.name = info.Name
				end
				local creator = info.Creator
				if type(creator) == "table" and type(creator.Name) == "string" and creator.Name ~= "" then
					gameInfo.creator = creator.Name
				end
			end
			gameInfo.fetched = true
			gameInfo.fetching = false
			syncSavedName()
			refreshGameUi()
		end)
	end

	V2.refreshGameUi = refreshGameUi
	V2.copyPlaceId = function()
		if destroyed then
			return
		end
		local placeId = readPlaceId() or gameInfo.placeId
		if not placeId then
			notify("No Place ID available yet.", P.Amber)
			return
		end
		V2.copyToClipboard(tostring(placeId), "Place ID")
	end
	V2.copyJobId = function()
		if destroyed then
			return
		end
		local jobId = readJobId()
		if jobId == "" then
			notify("No Job ID available here. Private servers and Studio often have none.", P.Amber)
			return
		end
		V2.copyToClipboard(jobId, "Job ID")
	end
	V2.copyServerInfo = function()
		if destroyed then
			return
		end
		local placeId = readPlaceId() or gameInfo.placeId
		local jobId = readJobId()
		local uptime = readUptime()
		local maxPlayers = readMaxPlayers()
		local okPlayers, allPlayers = pcall(function()
			return Players:GetPlayers()
		end)
		local playerCount = okPlayers and type(allPlayers) == "table" and #allPlayers or 0
		local lines = {
			CONFIG.Name .. " " .. CONFIG.Tag .. " - Server Info",
			"Game: " .. displayGameName(),
			"Place ID: " .. (placeId and tostring(placeId) or "--"),
			"Job ID: " .. (jobId ~= "" and jobId or "--"),
			"Players: " .. tostring(playerCount) .. (maxPlayers and (" / " .. tostring(maxPlayers)) or ""),
			"Server Uptime: " .. (uptime and formatUptime(uptime) or "--"),
			"Your Player: " .. player.DisplayName .. " (@" .. player.Name .. ")",
		}
		V2.copyToClipboard(table.concat(lines, "\n"), "Server info")
	end
	V2.saveCurrentGame = function()
		if destroyed then
			return
		end
		local placeId = readPlaceId() or gameInfo.placeId
		if not placeId then
			notify("No game is running yet.", P.Amber)
			return
		end
		for _, entry in ipairs(savedGames) do
			if entry.placeId == placeId then
				notify("This game is already in Saved Games.", P.Amber)
				return
			end
		end
		if #savedGames >= MAX_SAVED_GAMES then
			notify("Saved Games is full. Remove one first.", P.Amber)
			return
		end
		local saveName = gameInfo.name
		if not saveName or saveName == "" then
			saveName = "Place " .. tostring(placeId)
		end
		table.insert(savedGames, { placeId = placeId, name = saveName })
		persistSavedGames()
		refreshSavedList()
		notify("Game saved.", theme.Accent2)
	end
	V2.removeSavedGame = function(placeId)
		if destroyed then
			return
		end
		local removed = false
		for index = #savedGames, 1, -1 do
			if savedGames[index].placeId == placeId then
				table.remove(savedGames, index)
				removed = true
			end
		end
		if removed then
			persistSavedGames()
			refreshSavedList()
			notify("Game removed from Saved Games.", theme.Accent2)
		end
	end

	loadSavedGames()
	refreshSavedList()
	refreshGameUi()
end

-- ============================================================================
-- Player lists in the Tracers and Players pages (the old ESP list is optional now)
-- ============================================================================
local function refreshTracerCount()
	local on = 0
	for _, row in ipairs(V2.reg.tracerRows) do
		if row.toggle and row.toggle.Value then
			on = on + 1
		end
	end
	if V2.reg.tracerCountLabel then
		V2.reg.tracerCountLabel.Text = tostring(on) .. " / " .. tostring(#V2.reg.tracerRows) .. " on"
	end
end

local function rowSubText(otherPlayer)
	local team = otherPlayer.Team
	local sub = "@" .. otherPlayer.Name
	if team and team.Name and team.Name ~= "" then
		sub = sub .. "  \u{2022}  " .. tostring(team.Name)
	end
	return sub
end

local function playerSignature(others)
	-- The signature uses a stable order (by UserId), so players swapping distance rank
	-- does not destroy and rebuild every list row twice a second.
	local order = {}
	for _, info in ipairs(others) do
		table.insert(order, info)
	end
	table.sort(order, function(a, b)
		return a.player.UserId < b.player.UserId
	end)
	local parts = {}
	for _, info in ipairs(order) do
		local otherPlayer = info.player
		local team = otherPlayer.Team
		table.insert(parts, table.concat({
			tostring(otherPlayer.UserId),
			tostring(otherPlayer.Name),
			tostring(otherPlayer.DisplayName),
			team and tostring(team.Name) or "",
		}, ":"))
	end
	return table.concat(parts, "|")
end

local function buildPlayerLists(others)
	-- The ESP page no longer has its own player list; this block stays optional.
	local espScroll
	if V2.reg.espListFrame then
		espScroll = V2.reg.espListFrame.CanvasPosition
	end
	local tracerScroll = V2.reg.tracerListFrame.CanvasPosition
	local inspectScroll = V2.inspectList.CanvasPosition
	for _, row in ipairs(V2.reg.espRows) do
		pcall(function()
			row.frame:Destroy()
		end)
	end
	table.clear(V2.reg.espRows)
	for _, row in ipairs(V2.reg.tracerRows) do
		pcall(function()
			row.frame:Destroy()
		end)
	end
	table.clear(V2.reg.tracerRows)
	table.clear(tracerRowToggles)
	for _, row in ipairs(V2.inspectRows) do
		pcall(function()
			row.frame:Destroy()
		end)
	end
	table.clear(V2.inspectRows)

	if V2.reg.espListFrame then
		for index, info in ipairs(others) do
			local otherPlayer = info.player
			local userId = otherPlayer.UserId
			local row = frame(V2.reg.espListFrame, "PlayerRow_" .. userId, 0, (index - 1) * 48, 348, 44, P.Row, 9)
			addStroke(row, P.Border, 0.94)
			local dot = frame(row, "Dot", 12, 17, 10, 10, espColorFor(otherPlayer), 5)
			local displayLabel = label(row, "DisplayName", otherPlayer.DisplayName, 30, 5, 170, 16, 12, P.Text, true)
			displayLabel.TextTruncate = Enum.TextTruncate.AtEnd
			local subLabel = label(row, "Sub", rowSubText(otherPlayer), 30, 23, 170, 14, 10, P.Muted, false)
			subLabel.TextTruncate = Enum.TextTruncate.AtEnd
			local distLabel = label(row, "Distance", formatDistance(info.distance), 222, 0, 114, 44, 11, P.Subtext, true, RIGHT)
			table.insert(V2.reg.espRows, { frame = row, dot = dot, dist = distLabel, userId = userId })
		end
		V2.reg.espListFrame.CanvasSize = UDim2.fromOffset(0, #others * 48)
	end

	for index, info in ipairs(others) do
		local otherPlayer = info.player
		local userId = otherPlayer.UserId
		local isOn = not state.tracersOff[userId]
		local row = frame(V2.reg.tracerListFrame, "TracerRow_" .. userId, 0, (index - 1) * 56, 348, 52, P.Row, 9)
		addStroke(row, P.Border, 0.94)
		local dot = frame(row, "Dot", 12, 21, 10, 10, espColorFor(otherPlayer), 5)
		local displayLabel = label(row, "DisplayName", otherPlayer.DisplayName, 30, 8, 158, 16, 12, P.Text, true)
		displayLabel.TextTruncate = Enum.TextTruncate.AtEnd
		local subLabel = label(row, "Sub", "@" .. otherPlayer.Name, 30, 26, 158, 14, 10, P.Muted, false)
		subLabel.TextTruncate = Enum.TextTruncate.AtEnd
		local distLabel = label(row, "Distance", formatDistance(info.distance), 192, 0, 90, 52, 11, P.Subtext, false, RIGHT)
		local toggle = makeToggle(row, 292, 14, isOn, function(value)
			if value then
				state.tracersOff[userId] = nil
			else
				state.tracersOff[userId] = true
			end
			markDirty()
			refreshTracerCount()
		end, "Toggle_tracer_" .. userId, tracerRowToggles)
		table.insert(V2.reg.tracerRows, { frame = row, dot = dot, dist = distLabel, toggle = toggle, userId = userId })
	end
	V2.reg.tracerListFrame.CanvasSize = UDim2.fromOffset(0, #others * 56)
	-- Keep the scroll position of both lists when rows are rebuilt after a join, leave or reorder.
	if V2.reg.espListFrame and typeof(espScroll) == "Vector2" then
		V2.reg.espListFrame.CanvasPosition = espScroll
	end
	if typeof(tracerScroll) == "Vector2" then
		V2.reg.tracerListFrame.CanvasPosition = tracerScroll
	end

	for index, info in ipairs(others) do
		local otherPlayer = info.player
		local userId = otherPlayer.UserId
		local row = new("TextButton", V2.inspectList, {
			Name = "InspectRow_" .. userId,
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			Active = true,
			BorderSizePixel = 0,
			BackgroundColor3 = P.Row,
			Position = UDim2.fromOffset(0, (index - 1) * 54),
			Size = UDim2.fromOffset(348, 50),
		})
		addCorner(row, 9)
		local stroke = addStroke(row, P.Border, 0.94)
		local dot = frame(row, "Dot", 12, 20, 10, 10, espColorFor(otherPlayer), 5)
		local displayLabel = label(row, "DisplayName", otherPlayer.DisplayName, 30, 7, 170, 16, 12, P.Text, true)
		displayLabel.TextTruncate = Enum.TextTruncate.AtEnd
		local subLabel = label(row, "Sub", rowSubText(otherPlayer), 30, 25, 176, 14, 10, P.Muted, false)
		subLabel.TextTruncate = Enum.TextTruncate.AtEnd
		local distLabel = label(row, "Distance", formatDistance(info.distance), 240, 0, 96, 50, 11, P.Subtext, true, RIGHT)
		table.insert(V2.inspectRows, { frame = row, stroke = stroke, dot = dot, dist = distLabel, userId = userId })
		row.Activated:Connect(function()
			if not destroyed then
				V2.selectInspected(userId)
			end
		end)
		row.MouseEnter:Connect(function()
			if not destroyed and V2.selectedUserId ~= userId then
				animate(row, 0.12, { BackgroundColor3 = P.RowHover })
			end
		end)
		row.MouseLeave:Connect(function()
			if not destroyed and V2.selectedUserId ~= userId then
				animate(row, 0.12, { BackgroundColor3 = P.Row })
			end
		end)
	end
	V2.inspectList.CanvasSize = UDim2.fromOffset(0, #others * 54)
	if typeof(inspectScroll) == "Vector2" then
		V2.inspectList.CanvasPosition = inspectScroll
	end
	if V2.emptyInspect then
		V2.emptyInspect.Visible = #others == 0
		V2.emptyInspectHint.Visible = #others == 0
	end
	if V2.inspectCount then
		V2.inspectCount.Text = tostring(#others)
	end
	V2.refreshInspectRows()

	local hasPlayers = #others > 0
	if V2.reg.emptyEsp then
		V2.reg.emptyEsp.Visible = not hasPlayers
		V2.reg.emptyEspHint.Visible = not hasPlayers
	end
	V2.reg.emptyTracers.Visible = not hasPlayers
	V2.reg.emptyTracersHint.Visible = not hasPlayers
	if V2.reg.espCountLabel then
		V2.reg.espCountLabel.Text = tostring(#others)
	end
	refreshTracerCount()
end

refreshPlayerLists = function(force)
	if destroyed then
		return
	end
	local others = otherPlayers()
	local signature = playerSignature(others)
	if force or signature ~= V2.reg.lastListSignature then
		V2.reg.lastListSignature = signature
		buildPlayerLists(others)
	end

	local byId = {}
	for _, info in ipairs(others) do
		byId[info.player.UserId] = info
	end
	for _, row in ipairs(V2.reg.espRows) do
		local info = byId[row.userId]
		if info then
			local distText = formatDistance(info.distance)
			if row.dist.Text ~= distText then
				row.dist.Text = distText
			end
			row.dot.BackgroundColor3 = espColorFor(info.player)
		end
	end
	for _, row in ipairs(V2.reg.tracerRows) do
		local info = byId[row.userId]
		if info then
			local distText = formatDistance(info.distance)
			if row.dist.Text ~= distText then
				row.dist.Text = distText
			end
			row.dot.BackgroundColor3 = espColorFor(info.player)
		end
	end
	for _, row in ipairs(V2.inspectRows) do
		local info = byId[row.userId]
		if info then
			local distText = formatDistance(info.distance)
			if row.dist.Text ~= distText then
				row.dist.Text = distText
			end
			row.dot.BackgroundColor3 = espColorFor(info.player)
		end
	end
	refreshStatusUi()
end

track(Players.PlayerAdded:Connect(function()
	refreshPlayerLists(true)
end))

track(Players.PlayerRemoving:Connect(function(leavingPlayer)
	local entry = entries[leavingPlayer.UserId]
	if entry then
		destroyEntry(entry)
	end
	if leavingPlayer.UserId ~= nil then
		entityInfo[leavingPlayer.UserId] = nil
	end
	if V2.selectedUserId == leavingPlayer.UserId then
		V2.selectedUserId = nil
		V2.refreshInspector()
	end
	if V2.watch and V2.watch.userId == leavingPlayer.UserId then
		V2.stopWatching(true)
		if loaded then
			notify("Stopped watching " .. tostring(leavingPlayer.DisplayName) .. " (left the server).", theme.Accent2)
		end
	end
	task.defer(function()
		if not destroyed then
			refreshPlayerLists(true)
		end
	end)
end))
-- ============================================================================
-- State changes, tabs, save / reset, quick actions
-- ============================================================================
markDirty = function()
	if dirty then
		return
	end
	dirty = true
	refreshSaveStatus()
end

setState = function(key, value, options)
	options = options or {}

	local bounds = RANGE_KEYS[key]
	if bounds and type(value) == "number" then
		if value ~= value then
			return
		end
		local step = bounds[3] or 1
		value = math.clamp(math.floor(value / step + 0.5) * step, bounds[1], bounds[2])
	end
	local allowed = ENUM_KEYS[key]
	if allowed then
		local valid = false
		for _, option in ipairs(allowed) do
			if option == value then
				valid = true
				break
			end
		end
		if not valid then
			return
		end
	end
	if COLOR_KEYS[key] then
		local valid = false
		for _, swatch in ipairs(SWATCHES) do
			if swatch.Hex == value then
				valid = true
				break
			end
		end
		if not valid then
			return
		end
	end
	if state[key] == value then
		return
	end
	state[key] = value

	local toggle = V2.reg.togglesByKey[key]
	if toggle then
		toggle:Set(value, true)
	end
	local segmented = V2.reg.segmentsByKey[key]
	if segmented then
		segmented:Set(value, true)
	end
	local stepper = V2.reg.steppersByKey[key]
	if stepper then
		stepper:Set(value, true)
		state[key] = stepper.Value
	end
	local swatches = V2.reg.swatchesByKey[key]
	if swatches then
		swatches:Set(value, true)
	end
	for _, entry in ipairs(V2.reg.extraControls) do
		if entry.key == key then
			entry.control:Set(state[key], true)
		end
	end

	if key == "theme" then
		applyTheme()
		refreshThemeButtons()
	elseif key == "uiScale" then
		updateLayout()
	elseif key == "navCollapsed" then
		-- Folded sidebar categories changed through the API or a loaded config.
		refreshNav(true)
	elseif key == "worldFullbright" or key == "worldClockEnabled" or key == "worldClockTime"
		or key == "worldFovEnabled" or key == "worldFov" or key == "worldFogEnabled"
		or key == "worldFogStart" or key == "worldFogEnd" then
		V2.applyWorld()
		V2.refreshWorldUi()
	elseif key == "infAmmo" or key == "infAmmoSync" then
		V2.syncAmmo()
	elseif key == "animations" or key == "startMinimized" or key == "welcomeToast" then
		-- Preferences only: animate(), startup and finishLoading read these when needed.
	elseif key == "binds" then
		-- Shortcut table changed through the API: clean it up and refresh the Keybinds page.
		if V2.keybinds and V2.keybinds.reload then
			V2.keybinds.reload()
		end
	elseif string.sub(key, 1, 6) == "hitbox" then
		-- Hitbox Editor: presets fill the sizes, manual sizes make the preset Custom,
		-- and the page preview follows every change.
		if V2.hitbox and V2.hitbox.onStateChanged then
			V2.hitbox.onStateChanged(key)
		end
	end
	if string.sub(key, 1, 3) == "aim" and V2.refreshAimUi then
		-- Aimbot values are read every frame; refresh the status card at once too.
		V2.refreshAimUi()
	end
	if string.sub(key, 1, 7) == "trigger" and V2.refreshTriggerUi then
		-- Trigger Bot values are read every frame too; keep its status card current.
		V2.refreshTriggerUi()
	end

	if not options.silent then
		markDirty()
	end
	if V2.logActivity then
		V2.logActivity(key, value)
	end

	refreshStatusUi()
	refreshPreview()
	refreshTracerPreview()
	refreshPlayerLists(false)
	refreshSaveStatus()
end

applyStateToUi = function()
	for key, toggle in pairs(V2.reg.togglesByKey) do
		toggle:Set(state[key] == true, true)
	end
	for key, segmented in pairs(V2.reg.segmentsByKey) do
		segmented:Set(state[key], true)
	end
	for key, stepper in pairs(V2.reg.steppersByKey) do
		stepper:Set(state[key], true)
		state[key] = stepper.Value
	end
	for key, swatches in pairs(V2.reg.swatchesByKey) do
		swatches:Set(state[key], true)
	end
	for _, entry in ipairs(V2.reg.extraControls) do
		entry.control:Set(state[entry.key], true)
	end
	applyTheme()
	refreshThemeButtons()
	updateLayout()
	V2.applyWorld()
	V2.refreshWorldUi()
	V2.syncAmmo()
	refreshStatusUi()
	refreshPreview()
	refreshTracerPreview()
	refreshPlayerLists(true)
	V2.refreshInspector()
	V2.refreshSessionUi()
	if V2.keybinds and V2.keybinds.reload then
		-- A loaded configuration can carry its own shortcuts; refresh from state.
		V2.keybinds.reload()
	end
	if V2.hitbox and V2.hitbox.syncFromState then
		-- A loaded configuration or a reset refreshed the hitbox settings.
		V2.hitbox.syncFromState()
	end
	refreshSaveStatus()
end

enableAllVisuals = function(on)
	on = on == true
	for _, key in ipairs({ "espEnabled", "tracersEnabled", "highlightsEnabled", "nameTagsEnabled" }) do
		state[key] = on
		local toggle = V2.reg.togglesByKey[key]
		if toggle then
			toggle:Set(on, true)
		end
	end
	markDirty()
	if V2.reg.recentLabel then
		V2.reg.recentLabel.Text = on and "All visuals: on" or "All visuals: off"
		V2.reg.recentLabel.TextColor3 = P.Ice
	end
	refreshStatusUi()
	refreshPreview()
	refreshPlayerLists(false)
	refreshSaveStatus()
	if loaded then
		notify(on and "All visuals enabled." or "All visuals disabled.", on and theme.Accent or theme.Accent2)
	end
end

local function resetPage(page)
	page.Visible = false
	page.Position = UDim2.fromOffset(0, 0)
end

selectTab = function(tabId)
	if destroyed then
		return
	end
	if V2.closeMenus then
		-- Open dropdown and color menus belong to the page being left.
		V2.closeMenus()
	end
	if tabId == "aimbot" or tabId == "esp" then
		-- Old tab names: Aimbot and ESP share one page now.
		tabId = "aimbotesp"
	end
	local target = V2.reg.pages[tabId]
	if not target then
		return
	end
	if currentTab == tabId then
		if V2.nav and V2.nav.ensureVisible then
			-- Selecting the open page again also opens its folded category.
			V2.nav.ensureVisible(tabId)
		end
		return
	end
	local previousPage = currentTab and V2.reg.pages[currentTab] or nil
	currentTab = tabId
	if currentTab == "notifications" and V2.notifyCenter then
		-- Opening the Notifications page reads every alert and clears the sidebar badge.
		V2.notifyCenter.markRead()
	end
	if currentTab ~= "keybinds" and V2.keybinds and V2.keybinds.cancelCapture then
		-- Capture mode belongs to the Keybinds page: leaving it drops the capture.
		V2.keybinds.cancelCapture()
	end
	if previousPage then
		resetPage(previousPage)
	end
	for _, page in pairs(V2.reg.pages) do
		if page ~= target then
			page.Visible = false
		end
	end
	target.Visible = true
	if V2.sounds then
		V2.sounds.play("tab")
	end
	if state.animations then
		target.Position = UDim2.fromOffset(0, 10)
		animate(target, 0.24, { Position = UDim2.fromOffset(0, 0) })
	else
		target.Position = UDim2.fromOffset(0, 0)
	end
	if V2.nav and V2.nav.ensureVisible then
		-- Open the sidebar category of this page when it was folded away.
		V2.nav.ensureVisible(tabId)
	end
	refreshNav()
	if loaded and V2.logEvent then
		local pageLabel = (V2.nav and V2.nav.pageLabel and V2.nav.pageLabel(tabId)) or tostring(tabId)
		V2.logEvent("Switched to " .. tostring(pageLabel), "nav")
	end
end

saveSettings = function(silent)
	local data = serializeState()
	local fileOk = writeSavedText(data)
	dirty = false
	if fileOk then
		lastSaveMessage = "Saved to " .. CONFIG.ConfigFile .. "."
	else
		lastSaveMessage = "Saved for this session (no file access)."
	end
	if V2.configs and V2.configs.syncActive then
		-- The active configuration follows every save (XTRAA_Configs.cfg).
		V2.configs.syncActive()
	end
	if not fileOk and V2.errorLog then
		V2.errorLog.add({ level = "warning", category = "Saving", title = "Settings are kept for this session only", detail = "writefile is not available in this executor.", hint = "Your executor cannot write files, so settings and keybinds reset when the game closes. Everything else keeps working." })
	end
	refreshSaveStatus()
	if V2.logEvent then
		if fileOk then
			V2.logEvent("Settings saved to " .. CONFIG.ConfigFile, "change")
		else
			V2.logEvent("Settings saved for this session", "change")
		end
	end
	if not silent then
		notify("Settings saved.", theme.Accent2, "save")
	end
end

resetSettings = function()
	state = defaultState()
	dirty = false
	local fileOk = writeSavedText(serializeState())
	if fileOk then
		lastSaveMessage = "Defaults saved to " .. CONFIG.ConfigFile .. "."
	else
		lastSaveMessage = "Defaults restored for this session."
	end
	applyStateToUi()
	if V2.hitbox and V2.hitbox.resetServer then
		-- A full reset also removes applied hitboxes and selections on the server.
		V2.hitbox.resetServer(false)
	end
	if V2.configs and V2.configs.syncActive then
		-- The active configuration is reset with the settings.
		V2.configs.syncActive()
	end
	if V2.reg.recentLabel then
		V2.reg.recentLabel.Text = "Settings reset to defaults"
		V2.reg.recentLabel.TextColor3 = P.Ice
	end
	if loaded then
		updateESP()
		notify("Settings reset to defaults.", theme.Accent2)
	end
	if loaded and V2.logEvent then
		V2.logEvent("Settings reset to defaults", "change")
	end
end

-- ============================================================================
-- Destroy: stop every connection, overlay and world effect
-- ============================================================================
destroy = function()
	if destroyed then
		return
	end
	destroyed = true
	if V2.hitbox and V2.hitbox.destroy then
		pcall(V2.hitbox.destroy)
	end
	if V2.notifyCenter and V2.notifyCenter.destroy then
		pcall(V2.notifyCenter.destroy)
	end
	-- Clear the public handles first so a teardown problem can never leave a dead API behind.
	if sharedEnv.XTRAA == api then
		sharedEnv.XTRAA = nil
	end
	if sharedEnv ~= _G and _G.XTRAA == api then
		_G.XTRAA = nil
	end
	pcall(V2.finishDrag)
	pcall(V2.finishMiniDrag)
	pcall(V2.sounds.destroy)
	pcall(V2.clearAimHighlight)
	pcall(V2.stopAimCamera)
	pcall(V2.stopTrigger)
	pcall(V2.stopAmmo)
	pcall(V2.stopWatching, true)
	pcall(V2.restoreWorld)

	for _, connection in ipairs(connections) do
		pcall(function()
			connection:Disconnect()
		end)
	end
	connections = {}

	for _, entry in pairs(entries) do
		pcall(destroyEntry, entry)
	end
	entries = {}

	if screenGui then
		pcall(function()
			screenGui:Destroy()
		end)
	end
end

-- ============================================================================
-- Public API
-- ============================================================================
api.Version = CONFIG.Version
api.Gui = screenGui

-- Accept both api.Fn(args) and api:Fn(args) styles.
local function apiArgs(...)
	if (...) == api then
		return select(2, ...)
	end
	return ...
end

function api.IsLoaded()
	return loaded and not destroyed
end

function api.IsEnabled()
	return state.espEnabled
end

function api.SetEnabled(...)
	local value, silent = apiArgs(...)
	if destroyed then
		return state.espEnabled
	end
	setState("espEnabled", value == true, { silent = silent == true })
	return state.espEnabled
end

function api.Toggle(...)
	local silent = apiArgs(...)
	return api.SetEnabled(not state.espEnabled, silent)
end

function api.SetFeature(...)
	local key, value, silent = apiArgs(...)
	if destroyed then
		return false
	end
	local defaults = defaultState()
	if key == "tracersOff" or defaults[key] == nil then
		return false
	end
	if type(value) ~= type(defaults[key]) then
		return false
	end
	setState(key, value, { silent = silent == true })
	return true
end

function api.GetState()
	local copy = {}
	for key, value in pairs(state) do
		if type(value) == "table" then
			local inner = {}
			for innerKey, innerValue in pairs(value) do
				inner[innerKey] = innerValue
			end
			copy[key] = inner
		else
			copy[key] = value
		end
	end
	return copy
end

function api.SelectTab(...)
	local tabId = apiArgs(...)
	if tabId == "aimbot" or tabId == "esp" then
		-- Old tab names: Aimbot and ESP share one page now.
		tabId = "aimbotesp"
	end
	if type(tabId) == "string" and V2.reg.pages[tabId] then
		selectTab(tabId)
	end
end

function api.Notify(...)
	local message, accentColor = apiArgs(...)
	notify(message, accentColor)
end

function api.Save()
	saveSettings(false)
end

function api.Reset()
	resetSettings()
end

function api.Show()
	setGuiVisible(true)
end

function api.Hide()
	setGuiVisible(false)
end

function api.ToggleVisible()
	if destroyed then
		return false
	end
	setGuiVisible(not guiVisible)
	return guiVisible
end

function api.IsMaximized()
	return V2.maximized == true
end

function api.SetMaximized(...)
	local value = apiArgs(...)
	if destroyed then
		return false
	end
	V2.setMaximized(value == true, true)
	return V2.maximized == true
end

function V2.resolvePlayer(userIdOrName)
	if type(userIdOrName) == "number" then
		local found = V2.playerById(userIdOrName)
		if found then
			return found
		end
	end
	if type(userIdOrName) == "string" then
		for _, otherPlayer in ipairs(Players:GetPlayers()) do
			if otherPlayer ~= player and (otherPlayer.Name == userIdOrName or otherPlayer.DisplayName == userIdOrName) then
				return otherPlayer
			end
		end
	end
	return nil
end

function api.SelectPlayer(...)
	local target = apiArgs(...)
	if destroyed then
		return false
	end
	if target == nil then
		V2.selectInspected(nil)
		return false
	end
	local found = V2.resolvePlayer(target)
	if not found then
		return false
	end
	V2.selectInspected(found.UserId)
	return V2.selectedUserId == found.UserId
end

function api.WatchPlayer(...)
	local target = apiArgs(...)
	if destroyed then
		return false
	end
	if target == nil then
		V2.stopWatching(false)
		return false
	end
	local found = V2.resolvePlayer(target)
	if not found then
		return false
	end
	return V2.startWatching(found) == true
end

function api.StopWatching()
	if destroyed then
		return
	end
	V2.stopWatching(false)
end

function api.CopyConfig()
	if destroyed then
		return false
	end
	return V2.copyToClipboard(serializeState(), "Config")
end

api.Destroy = destroy
pcall(function()
	sharedEnv.XTRAA = api
end)
if sharedEnv ~= _G then
	pcall(function()
		_G.XTRAA = api
	end)
end

-- ============================================================================
-- Render loop: loading progress, FPS, uptime, lists and ESP
-- ============================================================================
local fpsFrames = 0
local fpsElapsed = 0
local uptimeAccumulator = 0
local listAccumulator = 0
V2.acc = { world = 0, inspector = 0, aimUi = 0, game = 0, ammoUi = 0, bots = 1, snow = 0, items = 1 }

local renderErrorShown = false
local renderErrorSeen = {}
local renderErrorCount = 0
local RENDER_ERROR_LIMIT = 20

local function onRender(dt)
	if destroyed then
		return
	end
	dt = dt or 0
	if dt < 0 then
		dt = 0
	end

	if loadingActive then
		return
	end
	if not loaded then
		return
	end

	fpsFrames = fpsFrames + 1
	fpsElapsed = fpsElapsed + dt
	if fpsElapsed >= 0.5 then
		updateFps(fpsFrames / fpsElapsed)
		fpsFrames = 0
		fpsElapsed = 0
	end

	uptimeAccumulator = uptimeAccumulator + dt
	if uptimeAccumulator >= 1 then
		local whole = math.floor(uptimeAccumulator)
		uptimeAccumulator = uptimeAccumulator - whole
		loadedSeconds = loadedSeconds + whole
		V2.clockSeconds = loadedSeconds
		if V2.overview and V2.overview.tick then
			V2.overview.tick(loadedSeconds)
		end
	end

	V2.snowTime = (V2.snowTime or 0) + dt
	if V2.snowTick then
		-- Snow is slow: 24 updates a second look the same and cost much less.
		V2.acc.snow = V2.acc.snow + dt
		if V2.acc.snow >= 1 / 24 then
			V2.snowTick(V2.acc.snow, V2.snowTime)
			V2.acc.snow = V2.acc.snow - 1 / 24
		end
	end

	listAccumulator = listAccumulator + dt
	if listAccumulator >= 1 then
		listAccumulator = listAccumulator - 1
		refreshPlayerLists(false)
	end

	-- Bots spawn and leave slowly: one scan a second is enough. While no bot feature is
	-- on, nothing is scanned at all, so the workspace walk costs nothing when idle.
	if V2.botsNeeded() then
		V2.acc.bots = V2.acc.bots + dt
		if V2.acc.bots >= 1 then
			V2.acc.bots = 0
			refreshBotCharacters()
		end
	else
		V2.acc.bots = 1
	end

	V2.acc.world = V2.acc.world + dt
	if V2.acc.world >= 0.5 then
		V2.acc.world = V2.acc.world - 0.5
		if V2.worldActive() then
			V2.applyWorld()
		end
	end

	V2.acc.inspector = V2.acc.inspector + dt
	if V2.acc.inspector >= 0.25 then
		V2.acc.inspector = V2.acc.inspector - 0.25
		V2.refreshInspector()
	end

	-- An ESP error must never stop the aimbot below it.
	local espOk, espProblem = pcall(updateESP, dt)
	if not espOk then
				local message = "ESP: " .. tostring(espProblem)
		if not renderErrorSeen[message] and renderErrorCount < RENDER_ERROR_LIMIT then
			renderErrorSeen[message] = true
			renderErrorCount = renderErrorCount + 1
			pcall(warn, "[XTRAA] Render loop error: " .. message)
			recordIssue("error", "ESP", "The ESP drawing stopped for a frame", message, "The ESP code hit a problem and skipped that frame. Other features kept running. If it repeats, switch ESP off and on and check your ESP settings.")
		end
	end
	-- Hitbox overlay: reads characters only and never stops the aimbot below.
	local hitboxOk, hitboxProblem = pcall(V2.updateHitboxOverlay, dt)
	if not hitboxOk then
		local message = "Hitbox: " .. tostring(hitboxProblem)
		if not renderErrorSeen[message] and renderErrorCount < RENDER_ERROR_LIMIT then
			renderErrorSeen[message] = true
			renderErrorCount = renderErrorCount + 1
			pcall(warn, "[XTRAA] Render loop error: " .. message)
			recordIssue("error", "Hitbox", "The hitbox overlay stopped for a frame", message, "The hitbox overlay hit a problem and skipped that frame. Other features kept running. Switch the overlay off and on to try again.")
		end
	end
	-- Extras (skeleton, arrows, items, crosshair, hit markers, feed, movement) must
	-- never stop the aimbot below.
	local extrasOk, extrasProblem = pcall(V2.updateExtras, dt)
	if not extrasOk then
		local message = "Extras: " .. tostring(extrasProblem)
		if not renderErrorSeen[message] and renderErrorCount < RENDER_ERROR_LIMIT then
			renderErrorSeen[message] = true
			renderErrorCount = renderErrorCount + 1
			pcall(warn, "[XTRAA] Render loop error: " .. message)
			recordIssue("error", "Extras", "An extra visual stopped for a frame", message, "A visual extra (skeleton, arrows, items, crosshair, markers or movement) hit a problem for one frame. Everything else kept running.")
		end
	end
	-- An aim error must never stop Trigger Bot or the ammo refill below.
	local aimOk, aimProblem = pcall(V2.updateAim, dt)
	if not aimOk then
		local message = "Aim: " .. tostring(aimProblem)
		if not renderErrorSeen[message] and renderErrorCount < RENDER_ERROR_LIMIT then
			renderErrorSeen[message] = true
			renderErrorCount = renderErrorCount + 1
			pcall(warn, "[XTRAA] Render loop error: " .. message)
			recordIssue("error", "Aimbot", "The aimbot stopped for a frame", message, "The aimbot hit a problem and skipped that frame. Trigger Bot and the other features kept running. Check the aimbot settings if it repeats.")
		end
	end
	-- A Trigger Bot error must never stop the ammo refill or the UI updates below.
	local triggerOk, triggerProblem = pcall(V2.updateTrigger, dt)
	if not triggerOk then
		local message = "Trigger: " .. tostring(triggerProblem)
		if not renderErrorSeen[message] and renderErrorCount < RENDER_ERROR_LIMIT then
			renderErrorSeen[message] = true
			renderErrorCount = renderErrorCount + 1
			pcall(warn, "[XTRAA] Render loop error: " .. message)
			recordIssue("error", "Trigger Bot", "Trigger Bot stopped for a frame", message, "Trigger Bot hit a problem and skipped that frame. ESP and the aimbot kept running.")
		end
	end
	V2.acc.aimUi = V2.acc.aimUi + dt
	if V2.acc.aimUi >= 0.2 then
		V2.acc.aimUi = V2.acc.aimUi - 0.2
		V2.refreshAimUi()
		V2.refreshTriggerUi()
	end
	V2.acc.game = V2.acc.game + dt
	if V2.acc.game >= 0.5 then
		V2.acc.game = V2.acc.game - 0.5
		V2.refreshGameUi()
	end
	V2.acc.ammoUi = V2.acc.ammoUi + dt
	if V2.acc.ammoUi >= 0.25 then
		V2.acc.ammoUi = V2.acc.ammoUi - 0.25
		V2.refreshAmmoUi()
	end
	if state.infAmmo then
		-- An ammo error must never stop ESP, the aimbot or anything else.
		local ammoOk, ammoProblem = pcall(V2.updateAmmo, dt)
		if not ammoOk then
							local message = "Ammo: " .. tostring(ammoProblem)
				if not renderErrorSeen[message] and renderErrorCount < RENDER_ERROR_LIMIT then
					renderErrorSeen[message] = true
					renderErrorCount = renderErrorCount + 1
					pcall(warn, "[XTRAA] Render loop error: " .. message)
					recordIssue("error", "Ammo", "Infinite ammo refill stopped for a frame", message, "The ammo refill hit a problem and skipped that frame. Everything else kept running. Turn the ammo refill off and on to try again.")
				end
		end
	end
	V2.updateWatch()
end

track(RunService.RenderStepped:Connect(function(dt)
	local renderOk, problem = xpcall(onRender, debug.traceback, dt)
	if not renderOk then
		local message = tostring(problem)
		if not renderErrorShown and not loaded then
			-- A frame error before loading finished: stop the loop and every other XTRAA task first,
			-- then show the error report so nothing keeps running against a broken window.
			renderErrorShown = true
			pcall(destroy)
			xtraaErrorScreen("Render loop error: " .. message)
		else
			local key = string.match(message, "^[^\n]*") or message
			if not renderErrorSeen[key] and renderErrorCount < RENDER_ERROR_LIMIT then
				-- A late frame error must not remove a working window: log each distinct error once and keep going.
				renderErrorSeen[key] = true
				renderErrorCount = renderErrorCount + 1
				pcall(warn, "[XTRAA] Render loop error: " .. message)
				recordIssue("error", "Runtime", "A frame update failed", key, "One frame could not finish. XTRAA skipped it and kept running. If this repeats, the detail text helps the developer find the cause.")
			end
		end
	end
end))

V2.build.advance("hooks")

-- ============================================================================
-- Startup
-- ============================================================================
applyStateToUi()
selectTab("overview")
if state.startMinimized then
	setMinimized(true)
end

task.defer(function()
	if not destroyed then
		updateLayout()
	end
end)

print(string.format(
	"[%s] %s v%s interface is ready. Loading screen running.",
	CONFIG.Name, CONFIG.Tag, CONFIG.Version
))
V2.build.advance("ready")
end
runRuntime()

end, function(message)
	-- If this run already registered its API, shut it down before the error report is shown
	-- so no render loop, GUI or world change keeps running in the background.
	pcall(function()
		local function stopFailedHandle(handle)
			if type(handle) == "table" and type(handle.IsLoaded) == "function" and type(handle.Destroy) == "function"
				and handle.IsLoaded() == false then
				handle.Destroy()
			end
		end
		if type(getgenv) == "function" then
			local env = getgenv()
			if type(env) == "table" then
				stopFailedHandle(env.XTRAA)
			end
		end
		if type(_G) == "table" then
			stopFailedHandle(_G.XTRAA)
		end
	end)
	local traceOk, trace = pcall(function()
		return debug.traceback(tostring(message), 2)
	end)
	return traceOk and trace or tostring(message)
end)
if not ok then
	xtraaErrorScreen(err)
end
