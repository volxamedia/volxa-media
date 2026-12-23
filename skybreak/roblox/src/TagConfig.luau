--!nocheck
-- Parkour Tag: sizes, times and reach. Distances are metres in the game's own units (1 metre = 3 studs).
local T = {}
T.SIZES = {2, 3, 4, 5, 6}
T.SECONDS = {[2] = 25, [3] = 35, [4] = 45, [5] = 55, [6] = 65}      -- one round, by number of players
T.PADS = {}                                      -- ten join pads, two for each size
for i = 1, 10 do T.PADS[i] = {size = T.SIZES[(i - 1) // 2 + 1]} end
T.PAD_R = 2.1
T.FULL = 5                                       -- countdown once a pad is full
T.OFFER = 20                                     -- waiting this long offers a start with fewer players
T.BOT_OFFER = 15                                 -- alone on a 1v1 pad this long: offer a bot
T.VOTE = 10
T.LOAD = 4                                       -- between the vote and the first round
T.HEAD = 3                                       -- head start for the runners
T.BREAK = 4                                      -- between rounds
T.RESULTS = 25                                   -- podium and rematch
T.REACH = 1.7                                    -- touch, between body centres
T.LUNGE = 3                                      -- reach of a lunge
T.LUNGE_T, T.LUNGE_CD, T.LUNGE_V = .32, 3, 17
T.MISS_T, T.MISS_K = 1, .6                        -- a missed lunge slows the tagger this long, to this share of their speed
T.JUKE_T, T.JUKE_CD, T.JUKE_V = .2, 4, 15
T.JUKE_REACH = .6                                -- reach against a runner in the middle of a juke
T.REWIND = .35                                   -- the most lag that is made up for, seconds
T.MAX_V = 40                                     -- nothing in tag moves faster, metres per second
T.CLOSE, T.CLEAR = 3, 8                          -- a close escape: this near, then this far away again
T.STAMINA = {max = 100, sprint = 9, dash = 16, lunge = 14, juke = 14, regen = 20, wait = .6, back = 22}
T.MAPS = {
	{key = "cage", name = "Neon Cage", text = "Glowing bars and boxes", event = "CAGE WALLS"},
	{key = "roof", name = "Rooftop Rumble", text = "Signs, vents and cranes", event = "CRANE SWING"},
	{key = "yard", name = "Train Yard", text = "Moving train cars", event = "TRAIN COMING"},
	{key = "gravity", name = "Gravity Lab", text = "Run on the ceiling", event = "GRAVITY SHIFT"},
	{key = "jungle", name = "Jungle Temple", text = "Vines and swinging logs", event = "LOGS LOOSE"},
	{key = "toys", name = "Toy Room", text = "Giant blocks and toy tracks", event = "BLOCKS RISING"},
	{key = "ice", name = "Ice Palace", text = "Slippery slides", event = "DEEP FREEZE"},
	{key = "lava", name = "Lava Foundry", text = "Rising platforms", event = "LAVA RISING"},
	{key = "ship", name = "Pirate Ship", text = "Masts, ropes and a rocking deck", event = "BIG WAVE"},
	{key = "arcade", name = "Glitch Arcade", text = "Walls that appear and vanish", event = "GLITCH"},
}
return T
