"""The level table: all 100 levels of SKYBREAK, as data.

Row: (name, gimmick, layout, options)
Layout segments are methods ``s_*`` of builder.Builder; L:/R: turn; ``<kind ... >`` is a
detour with a risky shortcut of that kind straight across it. Gap sizes, platform widths
and hazard speeds are scaled by the level number, so the numbers here are relative.
Options: chase=(kind, pace, head start in metres), wind=strength.
Target times, checkpoints and automatic jump fixes are produced by tools/bake.py and
stored in baked.py, because they are measured, not guessed.
"""

WORLDS = [
    ('Neon Rooftops', 'Sprint, slide, slide-jump, double jump, vault', 'neon'),
    ('Subway Rush', 'Wall run: jump at a striped wall and hold forward', 'subway'),
    ('Crystal Canyon', 'Wall jump: press Space against a wall, again and again', 'crystal'),
    ('Storm Factory', 'Air dash: Q in the air, refreshed by touching a wall', 'storm'),
    ('Jungle Ruins', 'Grapple: hold E near an anchor, let go to launch', 'jungle'),
    ('Rollercoaster City', 'Grind: land on a rail, Space + A/D hops to the next', 'coaster'),
    ('Volcano Core', 'Slam: Ctrl in the air, higher falls bounce higher', 'volcano'),
    ('Upside Down Mansion', 'Gravity pads: run onto one to flip to the ceiling', 'mansion'),
    ('Clockwork Void', 'Time slow: F slows every machine for 2 seconds', 'clock'),
    ('The Glitch', 'Phase dash: dash straight through glowing walls', 'glitch'),
]

LEVELS = [
    # ------------------------------------------------------------ 1. NEON ROOFTOPS --
    ('First Light', 'Every basic move, one at a time, over safety nets',
     'net run:14 gap:.7 run:8 vault:1 duck:1 sj:.8 nonet <pads R:90 run:12 gap:.8 run:10 L:90 run:14 gap:.8 > net dbl:.7 run:10', {}),
    ('Antenna Alley', 'Vault rows between two street corners',
     'run:8 vault:2 gap:.9 <beam L:90 run:14 vault:1 gap:.9 R:90 run:20 > vault:2,7 gap run:6 dbl:.75 run:8', {}),
    ('Skylight Slide', 'Slide under pipes straight into long jumps',
     'run:8 duck:2 gap:.9 L:45 sj:.95 run:6 <pads R:90 duck:1 gap:.9 L:90 sj:.9 run:6 > R:45 duck:2,9 dbl:.8', {}),
    ('Water Tower Hop', 'Climb the tank steps, drop, climb higher',
     'run:8 stair:3 run:6 drop:4 stair:2,1.7 <far R:90 stair:3 run:10 L:90 drop:3 run:12 > hop:3,.9 stair:2 drop:5', {}),
    ('Billboard Zigzag', 'Pads swing left and right of the line',
     'run:8 zig:4 run:6 L:90 zig:3,1,3.6 vault:1 <beam R:90 zig:3 run:8 L:90 run:18 > zig:5,1,2.6 dbl:.8', {}),
    ('Laundry Lines', 'Thin beams strung between the roofs',
     'run:8 beam:12 gap:.8 beam:14,1.1 R:45 run:6 hop:3 <far L:90 beam:14 run:6 R:90 gap beam:12 > L:45 vault:2 beam:16,1 gap:1.05', {}),
    ('Vent Shaft Sprint', 'Low vents and long drops at full speed',
     'run:8 sj duck:1 drop:5 duck:2 <pads L:90 sj:.95 run:8 R:90 drop:3 run:14 > ramp:16,-5 duck:2 dbl:.9 sj', {}),
    ('Window Cleaners', 'Moving lifts glide between the towers',
     'run:8 move:2 vault:1 R:90 move:2,1,u hop:3 <far L:90 move:2 run:6 R:90 run:18 > move:3,1,f gap run:6', {}),
    ('Pulse District', 'Everything so far, with double jumps at each corner',
     'run:6 dbl:.9 vault:2 dhop:2,.9 L:60 duck:2 zig:4 <beam R:90 dbl:.9 stair:2 L:90 drop:3 vault:1 > R:60 move:2 sj beam:12 dbl:.95', {}),
    ('Searchlight Escape', 'CHASE: police drones sweep the roofs behind you',
     'run:12 vault:2 gap duck:2 dbl:.9 L:45 hop:4 vault:2 sj <far R:90 run:12 gap vault:1 L:90 duck:1 run:8 > R:45 zig:4 ramp:16,-4 dhop:2 vault:2,7 dbl', dict(chase=('drone', .60, 18))),
    # ------------------------------------------------------------- 2. SUBWAY RUSH --
    ('Mind The Gap', 'Your first wall runs, with nets underneath',
     'net run:10 wr:9,L run:6 wr:9,R nonet <pads R:90 run:14 vault:1 L:90 run:18 > net wr:12,L run:6 wz:2,8 nonet dbl:.8', {}),
    ('Platform Nine', 'Wall runs out of slide tunnels',
     'run:8 duck:1 wr:11,R vault:2 wr:12,L L:90 duck:2 wr:10,L <wall R:90 gap run:14 L:90 sj:.9 run:8 > wr:12,R hop:3', {}),
    ('Express Line', 'Trains cross the track: read the lights',
     'run:8 cross:1 gap wr:12,L cross:2 R:90 wr:13,R run:6 <far L:90 cross:1 gap R:90 run:16 > cross:2,9 wz:2,9 dbl:.9', {}),
    ('Third Rail', 'Zigzag across facing walls',
     'run:8 wz:2,9 vault:1 wz:3,8 L:60 stair:2 wz:2,10,R <wall R:90 zig:3 L:90 run:16 > R:60 wz:4,8 sj', {}),
    ('Rush Hour', 'Run along the side of a moving train',
     'run:8 train:12,L,5 gap cross:1 train:13,R,6 R:90 vault:2 train:14,L,7 <beam L:90 cross:1 run:8 R:90 wr:10,R run:4 > hop:3 train:14,R,8', {}),
    ('Signal Failure', 'Moving platforms on a blind timetable',
     'run:8 move:3 wr:12,L move:2,1,u L:90 cross:2 dhop:2 <far R:90 move:2,1,f run:8 L:90 wr:12,L > wz:3,8 move:2 duck:1 wr:13,R', {}),
    ('Escalator Down', 'A long descent broken by wall runs',
     'run:6 ramp:16,-6 wr:12,R drop:5 duck:2,9 R:60 ramp:14,-5 wz:3,9 <pads L:90 drop:4 wr:11,L R:90 run:12 gap > L:60 drop:5 train:14,L,7 ramp:18,-6 sj', {}),
    ('Maintenance Shaft', 'Beams, bars and walls in the service tunnel',
     'run:6 beam:14,1 wr:12,L duck:1 beam:10 wr:13,R L:45 tower:2 <wall L:90 beam:14 vault:1 R:90 wr:11,R run:6 > R:45 wz:3,9 beam:14,.95 cross:2 dbl', {}),
    ('Ghost Station', 'Long wall chains with tiny landings',
     'run:6 wz:4,8 hop:4 wr:14,R L:90 zig:4 train:14,L,8 <far R:90 wz:2,9 gap L:90 run:10 cross:1 > wr:14,L hop:3,1.05 wz:4,9,R dhop:2', {}),
    ('Last Train Out', 'CHASE: a runaway train fills the tunnel',
     'run:12 vault:2 wr:12,L duck:2 wz:3,9 L:45 gap train:14,R,8 vault:2 hop:3 <wall R:90 wr:12,R run:8 L:90 sj run:6 > R:45 dbl wz:4,8 ramp:16,-5 train:14,L,9 duck:2 wr:14,R', dict(chase=('train', .62, 18))),
    # ----------------------------------------------------------- 3. CRYSTAL CANYON --
    ('Shard Steps', 'A short chimney teaches the wall jump',
     'run:8 shaft:4 run:8 gap shaft:5 <pads R:90 drop:4 run:10 L:90 shaft:4 > drop:5 wr:11,L shaft:5 dbl:.85', {}),
    ('Prism Chimney', 'Taller chimneys, then a leap of faith you can see',
     'run:6 hop:3 shaft:7 drop:6,10 wr:12,R L:90 shaft:8 <wall R:90 gap run:14 L:90 run:16 > drop:7 shaft:6 beam:12 dbl', {}),
    ('Geode Gallery', 'Zigzag stones into climbing walls',
     'run:6 zig:4,1,3.4 shaft:6 zig:3 R:60 drop:5 shaft:7,4 wz:3,9 <far L:90 stair:2 run:10 R:90 drop:4 run:12 > L:60 shaft:8 zig:4 gap', {}),
    ('Echo Drop', 'Climb up, fall down, climb up again',
     'run:6 shaft:8 drop:7 shaft:6,4 drop:6 L:90 vault:2 shaft:9 <pads R:90 drop:4 dbl:.9 L:90 drop:4 run:10 > shaft:7 drop:8,9 wr:13,L sj', {}),
    ('Quartz Causeway', 'Narrow crystal beams above the canyon',
     'run:6 beam:16,1 shaft:6 beam:12,.95 wr:13,R R:90 beam:14 hop:4 <beam L:90 shaft:5 run:10 R:90 drop:5 beam:12 > dhop:2 shaft:8 beam:16,.9 dbl', {}),
    ('Faultline', 'The ground moves, and the walls do not',
     'run:6 move:3 shaft:7 move:2,1,u L:60 wz:3,9 move:2,1,f <wall R:90 move:2 run:8 L:90 shaft:5 > R:60 drop:6 move:3,1.05 shaft:8 gap', {}),
    ('Amethyst Ascent', 'Nearly all of it is up',
     'run:6 stair:3,1.7 shaft:8 tower:3 R:90 shaft:9,4 stair:2 <far L:90 tower:2 run:12 R:90 stair:2 run:10 > shaft:10 tower:2,3 hop:3,1,1 shaft:7', {}),
    ('Mirror Maze', 'Turn after turn, a wall at every one',
     'run:6 L:90 wr:12,R R:90 shaft:6 R:60 wz:2,10 L:60 hop:3 <pads L:90 wr:12,L gap R:90 duck:1 run:10 > L:45 shaft:8,4.2 R:90 wz:3,9,R L:45 drop:6 zig:4', {}),
    ('Resonance', 'Wall chains into chimneys, no rest between',
     'run:6 wz:3,9 shaft:7 dhop:3 L:90 wz:4,8,R shaft:9 <wall R:90 zig:4 vault:1 L:90 drop:6 wr:13,L > hop:4 shaft:8 beam:14,.9 wz:3,10 dbl', {}),
    ('Canyon Collapse', 'ESCAPE: the canyon caves in behind you',
     'run:12 vault:2 dbl shaft:5 wz:3,9 drop:6 L:45 hop:4 wr:13,R shaft:6 <far R:90 gap vault:2 L:90 drop:5 run:12 > R:45 dhop:2 ramp:18,-6 wz:4,8 shaft:5 sj wr:14,L', dict(chase=('quake', .62, 20))),
    # ------------------------------------------------------------ 4. STORM FACTORY --
    ('Clock In', 'Meet the air dash over trampolines',
     'net run:10 dash:.8 run:6 dash:.9 nonet belt:10,4 <far R:90 crush:1 run:12 L:90 las:L run:8 > net dash:.95 nonet crush:2 shaft:5 gap', {}),
    ('Press Room', 'Rows of crushers with their own rhythm',
     'run:6 crush:2 dash:.9 crush:3 wr:13,L L:90 crush:2,6 gap <leap R:90 crush:2 run:6 L:90 vault:1 run:12 > dash crush:3,6 dbl', {}),
    ('Conveyor Chaos', 'The floor has opinions about where you go',
     'run:6 belt:12,-5 belts:3,5 belt:14,6,1 R:90 belts:4,-6 dash:.9 <pads L:90 belt:12,-5 run:6 R:90 belts:2 run:6 > crush:2 belt:12,-6 wz:3,9 dash', {}),
    ('Red Light', 'Laser gates: hop the low ones, slide the high ones',
     'run:6 las:LH gap las:HLH dash:.95 L:90 las:BLB wr:13,R <wall R:90 las:HL run:4 L:90 run:18 > las:LHBH,8 dbl las:BB', {}),
    ('Spin Cycle', 'Rotating arms guard round decks',
     'run:6 arm:1 dash:.9 arm:2 shaft:6 R:60 drop:5 arm:1,1.2 <leap L:90 arm:1 gap R:90 crush:1 run:12 > L:60 arm:2,1.15 belts:3,6 dash', {}),
    ('Crosswind', 'Gusts push you sideways in the air',
     'run:6 dbl:.8 dhop:2,.8 las:LH dash:.8 L:90 hop:4,.8 wr:12,L <far R:90 zig:3,.8 run:8 L:90 dbl:.8 run:8 > crush:2 dash:.85 dhop:2,.85 vault:2', dict(wind=7.0)),
    ('Smelter Run', 'Dash chains over nothing at all',
     'run:6 dash:1 crush:2,6 dash:1 las:HL L:45 dash:1 shaft:7 <leap R:90 dash:.95 L:90 drop:5 belt:10,5 run:4 > R:90 dash:1 wz:3,9 dash:1 L:45 crush:2', {}),
    ('Circuit Breaker', 'Blinking gates in the middle of long runs',
     'run:6 las:BLB,8 dash las:BHB,8 arm:1,1.1 R:90 las:BB,7 wr:14,R <wall L:90 las:LB run:6 R:90 crush:2 run:4 > belt:12,-6 las:BLHB,8 dbl dash', {}),
    ('Lightning Rod', 'High masts in a rising wind',
     'run:6 tower:3 dash:.8 hop:4,.8 beam:14,.95 L:90 shaft:8 drop:6 <far R:90 dash:.8 stair:2 L:90 drop:4 run:14 > crush:3,6 dhop:3,.8 las:HLB dash:.85', dict(wind=9.0)),
    ('Total Shutdown', 'ESCAPE: the storm front eats the factory',
     'run:12 dash crush:1 vault:2 wr:13,L belt:12,6,1 L:45 las:LHL dash wz:3,9 <leap R:90 gap duck:2 L:90 run:12 dbl > R:45 belts:3,5 dash shaft:5 las:HL ramp:16,-5 dash:1.05 wr:14,R', dict(chase=('storm', .60, 22))),
    # ------------------------------------------------------------- 5. JUNGLE RUINS --
    ('Vine Swinger', 'Grapple rings over a bouncy canopy',
     'net run:10 swing:1 run:8 swing:1 nonet vault:1 <swing R:90 run:14 gap L:90 run:18 > net swing:2 nonet hop:3 dash:.9', {}),
    ('Broken Bridge', 'Planks fall away behind your feet',
     'run:6 bridge:8 swing:1 bridge:10 wr:13,L L:90 col:3 <crumble R:90 bridge:6 run:8 L:90 gap run:12 > swing:1 bridge:12 dbl', {}),
    ('Temple Teeth', 'Swinging blades over a narrow path',
     'run:6 pend:2 swing:1 pend:3 shaft:7 R:90 drop:6 pend:2,5.5 dash <far L:90 pend:2 run:6 R:90 swing:1 > pend:4,5.5 swing:2 gap', {}),
    ('Crumbling Steps', 'Stones that remember you only once',
     'run:6 col:4 stair:2 col:3,1,.8 swing:1 L:60 col:4,1.05 wz:3,9 <crumble R:90 col:3 vault:1 L:90 run:16 > R:60 swing:2 col:5 dash', {}),
    ('Canopy Express', 'Three rings in a row without touching ground',
     'run:6 swing:3 dash wr:14,R swing:2,1.05 R:90 hop:4 pend:2 <swing L:90 swing:1 vault:1 R:90 zig:4 > swing:3,1.05 col:3 dbl', {}),
    ('Idol Hands', 'Trapped halls: blades, lasers of light, falling floors',
     'run:6 las:LHB pend:3 bridge:8 L:90 swing:2 arm:1,1.2 <leap R:90 col:4 run:5 L:90 las:HL run:6 > shaft:8 pend:3,5.5 bridge:12 swing:1 dash', {}),
    ('Monsoon Climb', 'Upwards through wind and rain',
     'run:6 tower:2 swing:1,1,2 shaft:8 col:3,.85,.8 R:60 stair:3 swing:2,.95,2 <far L:90 tower:2 run:10 R:90 hop:4,.85 > L:60 shaft:9 swing:1,1,2 dash:.85 tower:2', dict(wind=6.0)),
    ('Serpent Spine', 'A twisting back of stones and beams',
     'run:6 beam:14,.95 L:45 zig:4,1,3.4 R:90 swing:1 L:90 col:4 beam:12,.9 <crumble R:90 pend:2 gap L:90 beam:14 run:5 > R:90 wz:4,9 L:45 swing:2 zig:5 dash', {}),
    ('Lost Observatory', 'Swing straight into wall runs and back out',
     'run:6 swing:1,1,0,5 wr:14,L swing:1,1.05,0,5 wz:3,9 L:90 swing:2,1.05,1,5 shaft:9,4.2 <swing R:90 drop:6 pend:3 L:90 col:4 > dash:1.05 swing:3,1.05,0,5 bridge:10 dhop:3', {}),
    ('Boulder Dash', 'CHASE: you can guess what is rolling',
     'run:14 bridge:8 vault:2 swing:1 hop:4 L:45 dash col:3 wr:14,R <swing R:90 bridge:6 gap L:90 vault:2 sj > R:45 swing:2 duck:2 dbl bridge:10 ramp:18,-6 swing:1 dash:1.05 wz:3,9', dict(chase=('boulder', .62, 22))),
    # ------------------------------------------------------- 6. ROLLERCOASTER CITY --
    ('Ticket Booth', 'Ride your first rails on gentle track',
     'run:10 rail:24 run:8 rail:30,45,-3 vault:1 <rail R:90 run:14 gap L:90 run:20 > rail:30,-45,-2,.8 rails:2,16 swing:1 dash', {}),
    ('Bunny Hills', 'Humps you can feel in your stomach',
     'run:6 rail:36,0,-3,1.4,3 gap rail:34,60,-2,1.2,2 wr:13,L <rail L:90 rail:24,0,2 run:5 R:90 vault:2 > rail:40,-60,-4,1.6,4 hop:4 dash', {}),
    ('Lane Change', 'Every rail ends early: pick the next one',
     'run:6 rails:3 pend:2 rails:4,13 R:90 dash rails:3,14,0,R <far L:90 rails:2,14 run:6 R:90 col:3 > shaft:7 rails:5,12 dbl', {}),
    ('Corkscrew Curve', 'One enormous bend after another',
     'run:6 rail:44,120,-6 swing:1 rail:40,-120,5 wz:3,9 <rail R:90 rail:26,0,-3 vault:1 L:90 gap run:12 > rail:46,-100,-7,1 rails:3 rail:40,100,4 dash', {}),
    ('Tunnel of Love', 'Rails in, rails out, lasers in between',
     'run:6 rail:28,45 las:LHL rail:30,-45,-3 crush:2,6 rails:3 L:90 las:BHB,8 <leap R:90 rail:24,0,2 gap L:90 duck:2 > rail:36,60,-5,1.3,3 arm:1,1.25 swing:2 las:LB', {}),
    ('Sky Carousel', 'Spinning decks linked by rails',
     'run:6 arm:1,1.2 rail:30,90,2 arm:2,1.2 rails:3,13,.6 swing:2 <rail R:90 arm:1 run:4 L:90 move:3 > rail:34,-90,-4 arm:1,1.35 rails:4,13 dash:1.05', {}),
    ('Power Climb', 'Rails that go up, and a long way down',
     'run:6 rail:34,30,7 tower:2 rail:36,-30,8 shaft:8 L:90 rails:4,13,1.2 <far R:90 stair:3 rail:22,0,3 L:90 drop:6 run:12 > swing:2,1,2 rail:44,60,-14 dhop:3 rail:36,-60,-8 dash', {}),
    ('Express Pass', 'Rail to wall to swing to rail',
     'run:6 rails:3,13 wr:14,R rail:30,45,-3,1 swing:2 rails:4,12,0,R R:60 wz:4,9 <swing L:90 rails:3,13 R:90 rail:24,0,-2 > L:60 dash:1.05 rail:36,-60,3,1.2,3 col:4 rails:4,12', {}),
    ('Zero-G Drop', 'The steepest track in the park',
     'run:6 rail:40,0,-14 dash rail:42,150,-10,1 shaft:9,4.2 rails:5,12,-1 <rail R:90 rail:30,0,-8 pend:2 L:90 swing:1 > rail:44,-150,-12,1.5,3 las:HLBL,8 rail:40,60,-10 dhop:3 rails:4,12', {}),
    ('Runaway Coaster', 'CHASE: the coaster behind you has no brakes',
     'run:14 rail:32,45,-4 vault:2 rails:3,14 dash wr:14,L rail:36,-90,-5,1.2,3 hop:4 <rail R:90 run:12 rails:2,14 L:90 vault:2 sj > swing:2 rail:40,60,4,1.3,3 rails:4,13 duck:2 dash:1.05 rail:44,-60,-10,1.4,3', dict(chase=('coaster', .62, 24))),
    # -------------------------------------------------------------- 7. VOLCANO CORE --
    ('Magma Drums', 'Slam on the drum, fly to the ledge',
     'net run:10 slam:3,4 run:8 slam:4,5 nonet bnc:2 <bounce R:90 run:14 gap L:90 vault:2 > net slam:5,6 nonet jet:2 dash rail:26,0,2', {}),
    ('Ember Hop', 'Bounce pads all the way across',
     'run:6 bnc:3 jet:2 bnc:4,1,.8 slam:5,5 L:90 bnc:3,1.05 <bounce R:90 bnc:2 run:6 L:90 jet:1 run:12 > swing:2 bnc:5 dash', {}),
    ('Fire Drill', 'Jets erupt on the beat, lava rises off it',
     'run:8 jet:2 slam:4,5 jet:3,6.5 bnc:3,1,1 L:60 jet:2 shaft:7 <leap R:90 jet:2 run:4 L:90 stair:3 > R:60 bnc:3,1,1.2 jet:3,6 slam:6,6 dbl', dict(chase=('lava', .34, 26))),
    ('Basalt Bounce', 'Deep pits, high shelves',
     'run:6 slam:6,7 drop:6 slam:7,8 col:4 R:90 slam:5,5 bnc:4,1,-.8 <bounce L:90 slam:4,5 R:90 drop:5 jet:1 run:6 > rails:4,13 slam:8,9 drop:7 dash', {}),
    ('Caldera Rim', 'Circling the crater by rail',
     'run:6 rail:44,90,2,1 bnc:3 rail:44,90,3 jet:2,6 slam:5,6 <rail R:90 bnc:2 run:5 L:90 pend:2 > rail:44,-90,-4,1.3,3 bnc:4,1.05 swing:2 rails:3,13 slam:6,6', {}),
    ('Pressure Valve', 'Crushers and jets share one clock',
     'run:6 crush:2,6 jet:2,6 slam:5,6 las:LBH,8 bnc:4 L:90 jet:3,6 crush:3,6 <far R:90 slam:4,5 L:90 jet:2 run:6 > arm:1,1.35 bnc:3,1.05,1 slam:7,7 dash:1.05', {}),
    ('Obsidian Stairs', 'Climb or be swallowed',
     'run:8 stair:3,1.75 slam:6,6 shaft:9 bnc:4,1,1.6 R:60 tower:3,3 slam:7,7 <bounce L:90 stair:3 bnc:2,1,1 R:90 tower:2 run:6 > L:60 shaft:8,4.2 bnc:4,1,1.8 slam:8,7 swing:1,1,2', dict(chase=('lava', .38, 26))),
    ('Phoenix Arc', 'Slam to swing to slam again',
     'run:6 slam:6,6,5 swing:2,1.05,1,5 slam:6,7,5 dash:1.05 bnc:3,1.05 L:90 swing:1,1.05,2,5 slam:7,7,5 <swing R:90 bnc:3 L:90 slam:5,5 > wz:4,9 slam:7,8,5 rails:4,12,.8 bnc:5,1.05', {}),
    ('Pyroclast', 'Tiny pads, fast jets, no floor',
     'run:6 dhop:4 jet:4,5.5 bnc:5,1.05,.6 slam:7,8 R:90 col:5,1.05 jet:3,5.5 <leap L:90 dhop:3 jet:2,6 R:90 slam:5,6 > rail:36,60,5,1.2,3 bnc:4,1.1 slam:8,8 hop:5 dash:1.05', {}),
    ('Eruption', 'ESCAPE: outclimb the lava as the core blows',
     'run:12 bnc:3,1,1 slam:5,5 stair:3 dash vault:2 bnc:4,1,1.2 L:45 wr:14,L slam:6,6 rail:30,45,5 <bounce R:90 stair:2 bnc:2,1,1 L:90 gap run:10 > R:90 shaft:7 swing:2,1,2 bnc:4,1,1.6 slam:7,7 hop:4,1,.8 rails:3,13,1.2 slam:8,7', dict(chase=('lava', .52, 26))),
    # -------------------------------------------------------- 8. UPSIDE DOWN MANSION --
    ('Front Door', 'Step on the pad, land on the ceiling',
     'run:10 flip:1 run:8 flip:2,.8 vault:2 <far R:90 run:12 gap L:90 pend:2 > flip:2 slam:5,6 flip:3 dash', {}),
    ('Grand Staircase', 'Stairs one way, ceilings the other',
     'run:6 stair:3 flip:2 drop:5 stair:2,1.75 flip:3 L:90 tower:2 <leap R:90 flip:2 L:90 drop:5 run:12 > flip:2,1.05,10 bnc:4 stair:3 flip:3,1.05 dash', {}),
    ('Chandelier Row', 'Vault the lamps while hanging from the roof',
     'run:6 flip:2,1,8,1 pend:3,5.5 flip:3,1,8,1 swing:2 R:90 flip:2,1.05,8,2 <pads L:90 flip:1 pend:2 R:90 gap run:10 > hop:5 flip:4,1,8,1 dash:1.05', {}),
    ('Portrait Hall', 'Walls watch you run, both ways up',
     'run:6 wr:14,L flip:2,1.05 wz:4,9 flip:2 L:60 shaft:9,4.2 flip:3 <wall R:90 wz:3,9 L:90 flip:2 > R:60 drop:7 wr:15,R flip:3,1.08 wz:4,9,R dbl', {}),
    ('Dumbwaiter', 'Lifts below, ceilings above',
     'run:6 move:3,1,u flip:2,1.05,9 move:3,1.05 L:90 flip:3 slam:7,7 move:2,1,f <swing R:90 flip:2 vault:1 L:90 move:2,1,u > flip:3,1.08,9 move:3,1.08 rails:4,12 dash', {}),
    ('Attic Below', 'High ceilings mean longer falls',
     'run:6 flip:2,1.05,12 dhop:3 flip:3,1.05,11 las:HLB,8 R:90 flip:2,1,13 slam:7,8 <bounce L:90 flip:2,1,10 R:90 jet:2,6 run:4 > flip:4,1.05,10 bnc:4,1.08 swing:2 flip:2,1.08,12', {}),
    ('Poltergeist', 'The furniture is throwing itself',
     'run:6 crush:3,6 flip:3,1.05 arm:1,1.4 flip:2,1.08,8,1 col:5 L:90 pend:4,5.5 flip:3,1.05 <leap R:90 arm:1,1.3 crush:1 L:90 flip:2 > jet:3,5.5 flip:3,1.08,8,1 las:BLHB,8 dash:1.05', {}),
    ('Mirror Ballroom', 'Floor and ceiling trade places again and again',
     'run:6 flip:1,1.08 flip:1,1.08 gap flip:2,1.08 L:90 flip:1,1,10 flip:2,1.08,9 rail:36,60,3,1.2,3 <far R:90 flip:1 flip:1 L:90 run:14 > flip:3,1.1 flip:1,1.1,11 swing:3,1.05 flip:2,1.1,8,1 slam:7,7', {}),
    ('Widow\'s Walk', 'Every beam in the house, all of them thin',
     'run:6 beam:16,.85 flip:3,1.08 beam:14,.85 pend:3,5.5 R:90 flip:3,1.08,8,1 dhop:4 beam:16,.8 <swing L:90 flip:2,1.05 beam:12,.85 R:90 col:4 > rails:5,12 flip:4,1.08 beam:14,.8 bnc:4,1.1 dash:1.08', {}),
    ('House Of Shadows', 'CHASE: the dark is on both sides of the floor',
     'run:14 flip:2,1.05 vault:2 wr:14,R flip:3 dash rail:34,-60,-4 slam:6,6 <leap R:90 flip:2 gap L:90 run:12 vault:1 > flip:2,1.08,8,1 swing:2 sj bnc:3,1.08 flip:4,1.05 wz:4,9 dhop:3 flip:2,1.08 rails:3,13 dash:1.08', dict(chase=('shadow', .60, 26))),
    # ------------------------------------------------------------- 9. CLOCKWORK VOID --
    ('Tick', 'Slow time to slip through the gates',
     'run:12 gate:2 run:8 gear:2,.9 gate:2 <gears R:90 gear:1 run:8 L:90 gate:2 > gear:3 gate:3 flip:2,1.05 dash gate:3', {}),
    ('Tock', 'Gears turn against each other',
     'run:6 gear:4 gate:3 gear:3,1.05,1.2 slam:7,7 L:90 gear:3,1.05 <gears R:90 gear:3 L:90 gate:2 > wheel:1 gear:4,1.05,1.3 swing:2 dash', {}),
    ('Pendulum Hall', 'Blades that keep perfect time',
     'run:6 pend:4,5.5 gate:3 pend:3,5.2 gear:3,1.05 R:90 beam:14,.85 pend:4,5.2 <leap L:90 gate:2 pend:2 R:90 gear:2 > flip:3,1.08 gate:3 pend:5,5.2 dhop:3', {}),
    ('Big Wheel', 'Ride the paddles over the drop',
     'run:6 wheel:1 gear:3 wheel:1,1.15 rails:4,12 L:90 gate:3 wheel:1,1.2 <swing R:90 wheel:1 L:90 gear:3 > slam:8,8 wheel:1,1.25 gear:4,1.08 dash:1.05', {}),
    ('Escapement', 'Stop, go, stop, go',
     'run:6 gate:3 crush:3,5.8 gate:3 las:BLBH,8 gear:3,1.08,1.3 L:60 jet:3,5.5 gate:3 <far R:90 crush:3,6 L:90 gate:2 gear:1 > R:60 arm:2,1.35 gate:4,4 bnc:4,1.1 crush:3,5.6', {}),
    ('Mainspring', 'Wound tight: rails, gears, rails',
     'run:6 rail:40,150,-6,1 gear:4,1.08 rail:40,-150,5,1.2,3 gate:3 rails:5,12 R:90 gear:3,1.08,1.4 <rail L:90 rail:26,0,3 gate:2 R:90 gear:2 > swing:3,1.05 rail:44,90,-8,1.4,3 gear:4,1.08 dash:1.08', {}),
    ('Minute Hand', 'Sweeping arms, one after another',
     'run:6 arm:3,1.3 gate:3 flip:3,1.08 arm:2,1.4 wheel:1,1.25 L:90 gear:4,1.08,1.4 arm:1,1.5 <gears R:90 arm:2,1.3 L:90 gate:3 > slam:8,8 arm:2,1.45 dhop:4 wz:4,9', {}),
    ('Paradox', 'Upside down, in slow motion',
     'run:6 flip:3,1.1 gate:3 flip:3,1.1,8,1 gear:4,1.08,1.4 col:5 R:90 gate:4,4 flip:2,1.1,11 <leap L:90 flip:2,1.08 gate:2 R:90 wheel:1 > swing:3,1.08 gear:3,1.1,1.5 flip:4,1.1 pend:4,5.2 dash:1.08', {}),
    ('Zero Hour', 'Every machine at full speed',
     'run:6 crush:4,5.6 gear:4,1.1,1.5 gate:4,4 jet:4,5.4 rails:5,12,.6 L:90 wheel:1,1.3 las:BHBL,7.8 pend:4,5.2 <gears R:90 gear:3,1.08,1.4 crush:2,6 L:90 gate:3 jet:1 > flip:3,1.1,8,1 bnc:5,1.1 arm:2,1.5 slam:9,9 dash:1.1', {}),
    ('Time Collapse', 'ESCAPE: time itself is folding up behind you',
     'run:14 gear:3 vault:2 dash wr:15,L rail:38,60,-5,1.2,3 flip:2,1.08 hop:4 <swing R:90 gear:2 gap L:90 vault:2 dbl > bnc:4,1.08 swing:2,1.05 gear:4,1.08 duck:2 rails:4,13 slam:7,7 wz:4,9 flip:3,1.08 dhop:3 dash:1.1', dict(chase=('time', .60, 28))),
    # --------------------------------------------------------------- 10. THE GLITCH --
    ('Missing Texture', 'Phase dash through your first glowing walls',
     'run:12 phase:1 run:8 phase:2 pgap:.9 blink:3,.95 <phase R:90 phase:1 gap L:90 run:14 > phase:2,9 blink:4 pgap flip:2,1.08 gear:3,1.08', {}),
    ('Null Pointer', 'Stones that exist half the time',
     'run:6 blink:5 pgap:1.02 blink:4,1.02,0,2.4 swing:2 L:90 phase:2,9 blink:4,1,.7 <phase R:90 blink:3 phase:1 L:90 vault:2 > bnc:4,1.1 blink:6 slam:8,8 pgap:1.05', {}),
    ('Stack Overflow', 'Up, up, up, until it breaks',
     'run:6 tower:3,3 blink:4,1,1.1 shaft:9,4.2 pgap:1.05 R:60 stair:3,1.75 slam:8,7 <blink L:90 blink:3,1,.8 R:90 tower:2 phase:1 > L:60 bnc:4,1.1,1.6 blink:5,1.02,1 swing:2,1.05,2 pgap:1.05', {}),
    ('Race Condition', 'Everything moves, nothing waits',
     'run:6 blink:4,1.05 crush:4,5.5 gear:4,1.1,1.5 phase:2,9 gate:4,4 L:90 move:3,1.1 blink:5,1.03 <gears R:90 jet:3,5.4 phase:1 L:90 blink:3 > arm:2,1.5 pgap:1.06 las:BLHB,7.8 col:5,1.05 wheel:1,1.3', {}),
    ('Off By One', 'The beat is never quite where you expect',
     'run:6 hop:3 blink:4,1.05 dhop:3 pgap:1.06 blink:5,1.03,0,2.6 flip:3,1.1 R:90 col:4 blink:4,1.05 <phase L:90 pend:3,5.2 blink:3 R:90 pgap > rails:5,12 blink:6,1.03 wz:4,9 gear:3,1.1,1.5 pgap:1.08', {}),
    ('Segfault', 'Walls of light on every road',
     'run:6 phase:3,9 rail:36,90,-5,1.3,3 pgap:1.08 phase:2,9 slam:8,8 L:90 flip:3,1.1,8,1 pgap:1.06 <leap R:90 phase:2,9 gate:2 L:90 blink:4 > swing:3,1.08 phase:3,8.5 bnc:5,1.1 pgap:1.08 shaft:9,4.2 blink:4,1.05', {}),
    ('Infinite Loop', 'Around and around, never the same twice',
     'run:6 rail:44,170,-6,1.2,3 blink:4,1.05 rail:44,170,-7,1.2,3 gear:4,1.1,1.5 pgap:1.06 rail:42,-120,-6,1.4,3 flip:4,1.1 <swing R:90 wheel:1,1.2 L:90 phase:2,9 > rails:6,12 arm:2,1.5 blink:5,1.05,0,2.6 slam:9,9 pgap:1.08', {}),
    ('Memory Leak', 'The floor forgets itself as you go',
     'run:6 col:6,1.05 blink:5,1.06 bridge:12 pgap:1.08 col:5,1.08 L:90 swing:3,1.08 gate:4,4 flip:3,1.12 <leap R:90 col:5 phase:1 L:90 pend:4,5.2 > dhop:5,1.05 blink:6,1.06 pgap:1.08 bnc:5,1.12 crush:4,5.5 col:6,1.08', {}),
    ('Kernel Panic', 'The hardest straight line ever built',
     'run:6 pgap:1.1 jet:4,5.3 blink:6,1.08 gear:4,1.12,1.6 slam:9,9 gate:4,4 wz:5,9 las:BLHBL,7.6 pgap:1.1 <phase R:90 flip:3,1.1 phase:1 L:90 blink:4,1.05 > rails:6,12,.6 arm:2,1.55 dhop:5,1.08 flip:4,1.12,8,1 swing:3,1.1 blink:6,1.08,0,2.4 pgap:1.1', {}),
    ('SKYBREAK', 'FINALE: three minutes, every move, and the world ending behind you',
     'run:16 vault:2 duck:1 sj wz:3,9 shaft:6 drop:6 dash crush:2,6 L:45 swing:2,1.05 bridge:8 '
     '<swing R:90 rail:28,0,-3 vault:1 L:90 rails:2,13 run:6 > rail:44,90,-6,1.3,3 '
     'slam:7,7 bnc:3,1.08 slam:8,8 R:45 flip:3,1.08 gear:3,1.08,1.4 gate:3 L:60 '
     'phase:2,9 blink:4,1.03 pgap:1.05 <phase R:90 blink:2 phase:1 L:90 swing:1 gap > R:60 '
     'train:15,R,8 swing:2,1.08 rails:3,13 blink:4,1.05,0,2.4 slam:9,9 flip:2,1.1 pgap:1.1 dash:1.1 phase:2,9 run:10',
     dict(chase=('glitch', .56, 30))),
]


def world_of(n):
    return (n - 1) // 10


def make(n, baked=None):
    """Compile level n (1..100) into geometry."""
    try:
        from . import builder
        if baked is None:
            from .baked import BAKED as baked
    except ImportError:
        import builder
        if baked is None:
            try:
                from baked import BAKED as baked
            except ImportError:
                baked = {}
    name, gimmick, layout, opts = LEVELS[n - 1]
    b = baked.get(n, {})
    opts = dict(opts)
    if b.get('chase_v') and 'chase' in opts:
        c = opts['chase']
        opts['chase'] = (c[0], b['chase_v'], c[2])
    elif 'chase' in opts:
        c = opts['chase']
        opts['chase'] = (c[0], 0.01, c[2])
    opts['gem'] = b.get('gem', 0)
    lv = builder.build(n, b.get('layout', layout), opts, b.get('fixes'), b.get('cps', ()))
    lv.name, lv.gimmick, lv.world = name, gimmick, world_of(n)
    lv.times = b.get('times', (30.0, 40.0, 50.0, 60.0))     # diamond gold silver bronze
    return lv
