--!nocheck
-- One file holds every effect and one holds every music loop; each sound plays its own region.
local SoundService = game:GetService("SoundService")
local HttpService = game:GetService("HttpService")
local Config = require(script.Parent.Config)
local Info = HttpService:JSONDecode(require(script.Parent.AudioInfo))
local Audio = {sfx = .8, mus = .6}

-- built-in sounds, used until the game's own audio is uploaded: file, pitch, volume
local BUILTIN = {
	jump = {"action_jump.mp3", 1.2, .4}, djump = {"action_jump.mp3", 1.6, .4}, land = {"action_jump_land.mp3", 1, .5}, slidejump = {"action_jump.mp3", 1, .5},
	step0 = {"action_footsteps_plastic.mp3", 1.6, .15}, step1 = {"action_footsteps_plastic.mp3", 1.5, .15}, dash = {"swordlunge.wav", 1.4, .4}, walljump = {"action_jump.mp3", 1.4, .5}, wallrun = {"unsheath.wav", 1.6, .2},
	vault = {"swordslash.wav", 1.2, .25}, slide = {"swordslash.wav", .6, .25}, release = {"swordslash.wav", 1.5, .3}, trick = {"swordslash.wav", 1.7, .2},
	grapple = {"unsheath.wav", 1.3, .35}, rail = {"unsheath.wav", .9, .4}, slam = {"swordlunge.wav", .7, .5}, slamhit = {"collide.wav", .5, .8}, bounce = {"bass.wav", 1.5, .5},
	checkpoint = {"electronicpingshort.wav", 1.2, .5}, gem = {"electronicpingshort.wav", 1.8, .6}, clean = {"electronicpingshort.wav", 2, .3}, flow = {"electronicpingshort.wav", .7, .6},
	finish = {"victory.wav", 1, .5}, ui = {"clickfast.wav", 1, .3}, ok = {"button.wav", 1, .4}, flip = {"bass.wav", .8, .5}, slow = {"bass.wav", .5, .6},
	die = {"uuhhh.mp3", 1, .3}, bonk = {"collide.wav", 1, .5}, badland = {"collide.wav", .7, .5}, crack = {"snap.mp3", .8, .5},
}
local fx, music = Instance.new("SoundGroup"), Instance.new("SoundGroup")
fx.Name, music.Name, fx.Parent, music.Parent = "Effects", "Music", SoundService, SoundService

local pool = {}
local function voice(name, loop)
	local list = pool[name]
	if not list then list = {} pool[name] = list end
	for _, s in list do if not s.IsPlaying then return s end end
	if #list >= 4 then return list[1] end
	local s = Instance.new("Sound")
	s.Name, s.SoundGroup, s.Looped = name, fx, loop or false
	if Config.fx ~= 0 then
		local r = Info.fx[name]
		if not r then return nil end
		s.SoundId = "rbxassetid://" .. Config.fx
		s.PlaybackRegionsEnabled = true
		local range = NumberRange.new(r[1], r[1] + r[2])
		s.PlaybackRegion, s.LoopRegion = range, range
		s:SetAttribute("P", 1)
		s:SetAttribute("V", 1)
	else
		local b = BUILTIN[name]
		if not b then return nil end
		s.SoundId = "rbxasset://sounds/" .. b[1]
		s:SetAttribute("P", b[2])
		s:SetAttribute("V", b[3])
	end
	s.Parent = SoundService
	table.insert(list, s)
	return s
end
function Audio.play(name, vol, pitch)
	local s = voice(name)
	if not s then return end
	s.Volume, s.PlaybackSpeed = (vol or 1) * s:GetAttribute("V"), (pitch or 1) * s:GetAttribute("P")
	s:Play()
end

local song, loop
function Audio.music(world)                     -- world 0..9
	if Config.music == 0 or Audio.world == world then return end
	Audio.world = world
	if song then song:Destroy() end
	local r = Info.music[world + 1]
	song = Instance.new("Sound")
	song.Name, song.SoundGroup, song.Looped, song.Volume = "Music", music, true, .55
	song.SoundId = "rbxassetid://" .. Config.music
	song.PlaybackRegionsEnabled = true
	song.PlaybackRegion = NumberRange.new(r[1], r[1] + r[2])
	song.LoopRegion = song.PlaybackRegion
	song.Parent = SoundService
	song:Play()
end
function Audio.volume(duck)
	fx.Volume, music.Volume = Audio.sfx, Audio.mus * (duck or 1)
end
function Audio.pitch(p)
	if song and song.PlaybackSpeed ~= p then song.PlaybackSpeed = p end
end
function Audio.grind(on, v)
	if on and not loop then
		loop = voice(if Config.fx ~= 0 then "grind_loop" else "rail", true)
		if loop then loop.Looped = true loop.Volume = .5 loop:Play() end
	elseif not on and loop then
		loop:Stop()
		loop = nil
	end
	if loop then loop.PlaybackSpeed = .7 + v / 40 end
end
return Audio
