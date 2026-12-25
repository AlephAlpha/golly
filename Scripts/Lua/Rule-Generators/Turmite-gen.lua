-- Generator for Turmite rules.
--
-- Following work of Ed Pegg Jr.
-- specifically the Mathematica notebook linked-to from here:
-- http://www.mathpuzzle.com/26Mar03.html
--
-- Based on Turmite-gen.py by Tim Hutton <tim.hutton@gmail.com>.

local g = golly()
local rt = require "gplus.RuleTree"

local opposite_dirs = {[0]=2,3,0,1}     -- index of opposite direction
local turns = {1,2,4,8}                 -- 1=noturn, 2=right, 4=u-turn, 8=left

local prefix = "Turmite"

-- N.B. Translating from Langtons-Ant-nColor to Turmite is easy:
-- e.g. LLRR is (1 state, 4 color) {{{1,8,0},{2,8,0},{3,2,0},{0,2,0}}}
-- but translating the other way is only possible if the Turmite has
-- exactly 1 state and only moves left or right

local EdPeggJrTurmiteLibrary = {
-- source: http://demonstrations.wolfram.com/Turmites/
-- Translated into his later notation: 1=noturn, 2=right, 4=u-turn, 8=left
-- (old notation was: 0=noturn,1=right,-1=left)
-- (all these are 2-color patterns)
"{{{1, 2, 0}, {0, 8, 0}}}",  -- 1: Langton's ant
"{{{1, 2, 0}, {0, 1, 0}}}",  -- 2: binary counter
"{{{0, 8, 1}, {1, 2, 1}}, {{1, 1, 0}, {1, 1, 1}}}", -- 3: (filled triangle)
"{{{0, 1, 1}, {0, 8, 1}}, {{1, 2, 0}, {0, 1, 1}}}", -- 4: spiral in a box
"{{{0, 2, 1}, {0, 8, 0}}, {{1, 8, 1}, {0, 2, 0}}}", -- 5: stripe-filled spiral
"{{{0, 2, 1}, {0, 8, 0}}, {{1, 8, 1}, {1, 1, 0}}}", -- 6: stepped pyramid
"{{{0, 2, 1}, {0, 1, 1}}, {{1, 2, 1}, {1, 8, 0}}}", -- 7: contoured island
"{{{0, 2, 1}, {0, 2, 1}}, {{1, 1, 0}, {0, 2, 1}}}", -- 8: woven placemat
"{{{0, 2, 1}, {1, 2, 1}}, {{1, 8, 1}, {1, 8, 0}}}", -- 9: snowflake-ish (mimics Jordan's ice-skater)
"{{{1, 8, 0}, {0, 1, 1}}, {{0, 8, 0}, {0, 8, 1}}}", -- 10: slow city builder
"{{{1, 8, 0}, {1, 2, 1}}, {{0, 2, 0}, {0, 8, 1}}}", -- 11: framed computer art
"{{{1, 8, 0}, {1, 2, 1}}, {{0, 2, 1}, {1, 8, 0}}}", -- 12: balloon bursting (makes a spreading highway)
"{{{1, 8, 1}, {0, 8, 0}}, {{1, 1, 0}, {0, 1, 0}}}", -- 13: makes a horizontal highway
"{{{1, 8, 1}, {0, 8, 0}}, {{1, 2, 1}, {1, 2, 0}}}", -- 14: makes a 45 degree highway
"{{{1, 8, 1}, {0, 8, 1}}, {{1, 2, 1}, {0, 8, 0}}}", -- 15: makes a 45 degree highway
"{{{1, 8, 1}, {0, 1, 0}}, {{1, 1, 0}, {1, 2, 0}}}", -- 16: spiral in a filled box
"{{{1, 8, 1}, {0, 2, 0}}, {{0, 8, 0}, {0, 8, 0}}}", -- 17: glaciers
"{{{1, 8, 1}, {1, 8, 1}}, {{1, 2, 1}, {0, 1, 0}}}", -- 18: golden rectangle!
"{{{1, 8, 1}, {1, 2, 0}}, {{0, 8, 0}, {0, 8, 0}}}", -- 19: fizzy spill
"{{{1, 8, 1}, {1, 2, 1}}, {{1, 1, 0}, {0, 1, 1}}}", -- 20: nested cabinets
"{{{1, 1, 1}, {0, 8, 1}}, {{1, 2, 0}, {1, 1, 1}}}", -- 21: (cross)
"{{{1, 1, 1}, {0, 1, 0}}, {{0, 2, 0}, {1, 8, 0}}}", -- 22: saw-tipped growth
"{{{1, 1, 1}, {0, 1, 1}}, {{1, 2, 1}, {0, 1, 0}}}", -- 23: curves in blocks growth
"{{{1, 1, 1}, {0, 2, 0}}, {{0, 8, 0}, {0, 8, 0}}}", -- 24: textured growth
"{{{1, 1, 1}, {0, 2, 1}}, {{1, 8, 0}, {1, 2, 0}}}", -- 25: (diamond growth)
"{{{1, 1, 1}, {1, 8, 0}}, {{1, 2, 1}, {0, 1, 0}}}", -- 26: coiled rope
"{{{1, 2, 0}, {0, 8, 1}}, {{1, 8, 0}, {0, 1, 1}}}", -- 27: (growth)
"{{{1, 2, 0}, {0, 8, 1}}, {{1, 8, 0}, {0, 2, 1}}}", -- 28: (square spiral)
"{{{1, 2, 0}, {1, 2, 1}}, {{0, 1, 0}, {0, 1, 1}}}", -- 29: loopy growth with holes
"{{{1, 2, 1}, {0, 8, 1}}, {{1, 1, 0}, {0, 1, 0}}}", -- 30: Langton's Ant drawn with squares
"{{{1, 2, 1}, {0, 2, 0}}, {{0, 8, 1}, {1, 8, 0}}}", -- 31: growth with curves and blocks
"{{{1, 2, 1}, {0, 2, 0}}, {{0, 1, 0}, {1, 2, 1}}}", -- 32: distracted spiral builder
"{{{1, 2, 1}, {0, 2, 1}}, {{1, 1, 0}, {1, 1, 1}}}", -- 33: cauliflower stalk (45 deg highway)
"{{{1, 2, 1}, {1, 8, 1}}, {{1, 2, 1}, {0, 2, 0}}}", -- 34: worm trails (eventually turns cyclic!)
"{{{1, 2, 1}, {1, 1, 0}}, {{1, 1, 0}, {0, 1, 1}}}", -- 35: eventually makes a two-way highway!
"{{{1, 2, 1}, {1, 2, 0}}, {{0, 1, 0}, {0, 1, 0}}}", -- 36: almost symmetric mould bloom
"{{{1, 2, 1}, {1, 2, 0}}, {{0, 2, 0}, {1, 1, 1}}}", -- 37: makes a 1 in 2 gradient highway
"{{{1, 2, 1}, {1, 2, 1}}, {{1, 8, 1}, {0, 2, 0}}}", -- 38: immediately makes a 1 in 3 highway
"{{{0, 2, 1}, {1, 2, 1}}, {{0, 8, 2}, {0, 8, 0}}, {{1, 2, 2}, {1, 8, 0}}}", -- 39: squares and diagonals growth
"{{{1, 8, 1}, {0, 1, 0}}, {{0, 2, 2}, {1, 8, 0}}, {{1, 2, 1}, {1, 1, 0}}}", -- 40: streak at approx. an 8.1 in 1 gradient
"{{{1, 8, 1}, {0, 1, 2}}, {{0, 2, 2}, {1, 1, 1}}, {{1, 2, 1}, {1, 1, 0}}}", -- 41: streak at approx. a 1.14 in 1 gradient
"{{{1, 8, 1}, {1, 8, 1}}, {{1, 1, 0}, {0, 1, 2}}, {{0, 8, 1}, {1, 1, 1}}}", -- 42: maze-like growth
"{{{1, 8, 2}, {0, 2, 0}}, {{1, 8, 0}, {0, 2, 0}}, {{0, 8, 0}, {0, 8, 1}}}", -- 43: growth by cornices
"{{{1, 2, 0}, {0, 2, 2}}, {{0, 8, 0}, {0, 2, 0}}, {{0, 1, 1}, {1, 8, 0}}}", -- 44: makes a 1 in 7 highway
"{{{1, 2, 1}, {0, 8, 0}}, {{1, 2, 2}, {0, 1, 0}}, {{1, 8, 0}, {0, 8, 0}}}", -- 45: makes a 4 in 1 highway
-- source: http://www.mathpuzzle.com/Turmite5.nb
-- via: http://www.mathpuzzle.com/26Mar03.html
-- "I wondered what would happen if a turmite could split as an action... say Left and Right.
--  In addition, I added the rule that when two turmites met, they annihilated each other.
--  Some interesting patterns came out from my initial study. My main interest is finding
--  turmites that will grow for a long time, then self-annihilate."
"{{{1, 8, 0}, {1, 2, 1}}, {{0, 10, 0}, {0, 8, 1}}}",  -- 46: stops at 11 gens
"{{{1, 8, 0}, {1, 2, 1}}, {{1, 10, 0}, {1, 8, 1}}}",  -- 47: stops at 12 gens
"{{{1, 15, 0}, {0, 2, 1}}, {{0, 10, 0}, {0, 8, 1}}}", -- 48: snowflake-like growth
"{{{1, 2, 0}, {0, 15, 0}}}",                          -- 49: blob growth
"{{{1, 3, 0}, {0, 3, 0}}}",                           -- 50: (spiral) - like SDSR-Loop on a macro level
"{{{1, 3, 0}, {0, 1, 0}}}",                           -- 51: (spiral)
"{{{1, 10, 0}, {0, 1, 0}}}",                          -- 52: snowflake-like growth
"{{{1, 10, 1}, {0, 1, 1}}, {{0, 2, 0}, {0, 0, 0}}}",  -- 53: interesting square growth
"{{{1, 10, 1}, {0, 5, 1}}, {{1, 2, 0}, {0, 8, 0}}}",  -- 54: interesting square growth
"{{{1, 2, 0}, {0, 1, 1}}, {{1, 2, 0}, {0, 6, 0}}}",   -- 55: growth
"{{{1, 2, 0}, {1, 1, 1}}, {{0, 2, 0}, {0, 11, 0}}}",  -- 56: wedge growth with internal snakes
"{{{1, 2, 1}, {0, 2, 1}}, {{1, 15, 0}, {1, 8, 0}}}",  -- 57: divided square growth
"{{{1, 2, 0}, {2, 8, 2}, {1, 1, 1}}, {{1, 1, 2}, {0, 2, 1}, {2, 8, 1}}, {{0, 11, 0}, {1, 1, 1}, {0, 2, 2}}}", -- 58: semi-chaotic growth with spikes
"{{{1, 2, 0}, {2, 8, 2}, {2, 1, 1}}, {{1, 1, 2}, {1, 1, 1}, {1, 8, 1}}, {{2, 10, 0}, {2, 8, 1}, {2, 8, 2}}}"  -- 59: halts after 204 gens (256 non-zero cells written)
}
-- N.B. the images in the demonstration project http://demonstrations.wolfram.com/Turmites/
-- are mirrored - e.g. Langton's ant turns left instead of right.
-- (Also example #45 isn't easily accessed in the demonstration, you need to open both 'advanced' controls,
--  then type 45 in the top text edit box, then click in the bottom one.)

-- just some discoveries of my own, discovered through random search
local TimHuttonTurmiteLibrary = {

-- One-turmite effects:
"{{{1,2,1},{0,4,1}},{{1,1,0},{0,8,0}}}", -- makes a period-12578 gradient 23 in 29 speed c/340 highway (what is the highest period highway?)
"{{{0,2,1},{0,8,0}},{{1,8,1},{1,4,0}}}", -- makes a period-68 (speed c/34) glider (what is the highest period glider?)
                                         -- (or alternatively, what are the *slowest* highways and gliders?)
"{{{1,4,1},{1,2,1}},{{1,8,0},{1,1,1}}}", -- another ice-skater rule, makes H-fractal-like shapes
"{{{1,1,1},{0,2,1}},{{0,2,1},{1,8,0}}}", -- period-9 glider
"{{{1,2,1},{0,8,1}},{{1,4,0},{1,8,0}}}", -- another ice-skater
"{{{1,4,1},{1,8,1}},{{1,4,0},{0,1,0}}}", -- Langton's ant (rot 45) on a 1 background but maze-like on a 0 background
"{{{0,2,1},{0,8,1}},{{1,1,0},{1,8,1}}}", -- slow ice-skater makes furry shape
"{{{1,8,0},{1,1,1}},{{1,8,0},{0,2,1}}}", -- busy beaver (goes cyclic) <50k
"{{{0,8,1},{1,8,1}},{{1,2,1},{0,2,0}}}", -- interesting texture
"{{{1,1,1},{0,1,0}},{{1,2,0},{1,2,1}}}", -- period-17 1 in 3 gradient highway (but needs debris to get started...)
"{{{0,2,1},{1,8,1}},{{1,4,0},{0,2,1}}}", -- period-56 speed-28 horizontal highway
"{{{1,8,0},{0,1,1}},{{1,2,0},{1,8,0}}}", -- somewhat loose growth

-- Some two-turmite rules below: (ones that are dull with 1 turmite but fun with 2)
-- Guessing this behaviour may be quite common, because turmites alternate between black-and-white squares
-- on a checkerboard. To discover these I use a turmite testbed which includes a set of turmite pairs as
-- starting conditions.
"{{{1,4,0},{0,1,1}},{{1,4,1},{0,2,0}}}", -- loose loopy growth (but only works with two ants together, e.g. 2,2)
"{{{0,1,1},{0,4,0}},{{1,2,0},{1,8,1}}}", -- spiral growth on its own but changing density + structure with 2 turmites, e.g. 2,2
"{{{1,2,1},{1,1,0}},{{1,1,0},{0,2,1}}}", -- extender on its own but mould v. aerials with 2, e.g. 2,3
"{{{1,1,1},{0,8,1}},{{1,8,0},{0,8,0}}}", -- together they build a highway
}

--[[
We can scale any tumite by a factor of N: (need n_states+N new states)
e.g. for the turmite:
"{{{1,2,0},{0,1,0}}}",  # normal binary counter
"{{{1,2,1},{0,1,1}},{{0,1,0},{0,0,0}}}",  # scale 2 binary counter (sparse version)
(Takes twice as long.)
"{{{1,2,1},{0,1,1}},{{0,1,2},{0,0,0}},{{0,1,0},{0,0,0}}}",  # scale 3 binary counter, etc.
(Takes three times as long.)
Note that the state 1+ color 1+ transitions are never used if started on a zero background -
we set them to {0,0,0} (die) simply to make this clear. Or you can step these cells. Or redraw them.
e.g. for Langton's ant:
"{{{1, 2, 0}, {0, 8, 0}}}",  # normal Langton's ant
"{{{1,2,1},{0,8,1}},{{0,1,0},{0,0,0}}}", # Langton's Ant at scale 2 (sparse version)
(See also Ed Pegg Jr.'s rule #30.)
This is a bit like Langton's original formulation of his ants, only using 2 colors instead of 3, and
with states to keep track of when to turn instead of using color for this.

We can rotate any turmites too: (need e.g. 2*n_states states for 45 degree rotation)
e.g. for the binary counter:
"{{{1,2,0},{0,1,0}}}",  # normal binary counter
"{{{1,1,1},{0,8,1}},{{0,2,0},{0,0,0}}}", # diagonal counter (turning right on off-steps)
"{{{1,4,1},{0,2,1}},{{0,8,0},{0,0,0}}}", # diagonal counter (turning left on off-steps)
e.g. for Langton's ant:
"{{{1,2,0},{0,8,0}}}",  # normal Langton's ant
"{{{1,1,1},{0,4,1}},{{0,2,0},{0,0,0}}}", # Langton's ant at 45 degrees (turning right on off-steps)
"{{{1,4,1},{0,1,1}},{{0,8,0},{0,0,0}}}", # Langton's ant at 45 degrees (turning left on off-steps)
(These take twice as long as the normal versions.)
"{{{1,1,1},{0,4,1}},{{0,2,2},{0,0,0}},{{0,1,0},{0,0,0}}}", # knight's move rotated
"{{{1,1,1},{0,4,1}},{{0,1,2},{0,0,0}},{{0,2,0},{0,0,0}}}", # knight's move rotated v2
(These take three times as long.)
We can increase the number of straight-ahead steps to achieve any angle of highway we want, e.g.
"{{{1,1,1},{0,4,1}},{{0,2,2},{0,0,0}},{{0,1,3},{0,0,0}},{{0,1,0},{0,0,0}}}", # long knight's move rotated
We can rotate twice, for fun:
"{{{1,8,1},{0,2,1}},{{0,2,2},{0,0,0}},{{0,1,3},{0,0,0}},{{0,2,0},{0,0,0}}}", # rotated twice (expanded version)
(same as scale 2 version)
(These take four times as long.)
"{{{1,8,1},{0,2,1}},{{0,2,2},{1,2,2}},{{0,2,0},{1,2,0}}}", # rotated twice (compact version)
Note that with the compact version we have to walk over 'live' cells without changing them - we can't
set those transitions to 'die'.
This makes exactly the same pattern as Langtons Ant but takes 3 times as long.

For turmites with more states, e.g.:
"{{{1,8,0},{1,2,1}},{{0,2,0},{0,8,1}}}", # 11: framed computer art
"{{{1,4,2},{1,1,3}},{{0,1,2},{0,4,3}},{{0,2,0},{0,0,0}},{{0,2,1},{0,0,0}}}", # framed computer art rotated
# 2 states become 4 states for 45 degree rotation
# (sparse version, turning right on off-steps: hence turns N becomes L,L->U,R->N,U->R)
# here the new states are used as off-step storage of the old states: state 2 says I will become state 0,
# state 3 says I will become state 1

Can we detect when a smaller version of a turmite is possible - can we
apply it in reverse?

1=noturn, 2=right, 4=u-turn, 8=left
--]]

--------------------------------------------------------------------------------

-- Generate a random rule, filtering out the most boring ones.
-- TODO:
-- - if turmite can get stuck in period-2 cycles then rule is bad (or might it avoid them?)
-- - (extending) if turmite has (c,2 (or 8),s) for state s and color c then will loop on the spot (unlikely to avoid?)
local ns = 2
local nc = 2

local function random_table()
    local action_table = {}
    for state = 1, ns do
        action_table[state] = {}
        for color = 1, nc do
            -- (we don't consider splitting and dying here)
            action_table[state][color] = {
                math.random(0,nc-1), turns[math.random(#turns)], math.random(0,ns-1) }
        end
    end
    return action_table
end

--------------------------------------------------------------------------------

local function is_rule_acceptable(action_table)
    -- will turmite zip off? if on color 0 with state s the turmite does (?,1,s) then rule is bad
    for state = 1, ns do
        local _, turn, new_state = table.unpack(action_table[state][1])
        if turn == 1 and new_state == state-1 then return false end
    end
    -- does Turmite change at least one color?
    local changes_one = false
    for state = 1, ns do
        for color = 1, nc do
            if action_table[state][color][1] ~= color-1 then changes_one = true end
        end
    end
    if not changes_one then return false end
    -- does Turmite ever turn?
    local turmite_turns = false
    for state = 1, ns do
        for color = 1, nc do
            local turn = action_table[state][color][2]
            if turn ~= 1 and turn ~= 4 then turmite_turns = true end    -- not forward or u-turn
        end
    end
    if not turmite_turns then return false end
    -- does turmite get stuck in any subset of states?
    -- (each bit in subset is a state; no need to check the empty set or all states)
    for subset = 1, (1 << ns) - 2 do
        local leaves_subset = false
        for state = 0, ns-1 do
            if subset & (1 << state) ~= 0 then
                for color = 1, nc do
                    if subset & (1 << action_table[state+1][color][3]) == 0 then
                        leaves_subset = true
                    end
                end
            end
        end
        if not leaves_subset then return false end
    end
    -- does turmite wobble on the spot? (u-turn that doesn't change color or state)
    for state = 1, ns do
        for color = 1, nc do
            local new_color, turn, new_state = table.unpack(action_table[state][color])
            if new_color == color-1 and turn == 4 and new_state == state-1 then return false end
        end
    end
    return true
end

--------------------------------------------------------------------------------

local function table_to_spec(action_table)
    -- return a string like "{{{1,2,0},{0,8,0}}}"
    local rows = {}
    for i, row in ipairs(action_table) do
        local actions = {}
        for j, action in ipairs(row) do
            actions[j] = string.format("{%d,%d,%d}", table.unpack(action))
        end
        rows[i] = "{"..table.concat(actions, ",").."}"
    end
    return "{"..table.concat(rows, ",").."}"
end

--------------------------------------------------------------------------------

local example_table = random_table()
while not is_rule_acceptable(example_table) do example_table = random_table() end
local example_spec = table_to_spec(example_table)

local spec = g.getstring(
[[
This script will create a Turmite CA for a given specification.

Enter a number (1-59) for an example Turmite from Ed Pegg Jr.'s (extended) library.
(see http://demonstrations.wolfram.com/Turmites/ or the code of this script)

Otherwise enter a specification string: a curly-bracketed table of n_states rows
and n_colors columns, where each entry is a triple of integers.
The elements of each triple are:
a: the new color of the square
b: the direction(s) for the Turmite to turn (1=noturn, 2=right, 4=u-turn, 8=left)
c: the new internal state of the Turmite

Example:
{{{1, 2, 0}, {0, 8, 0}}}
(example pattern #1)
Has 1 state and 2 colors. The triple {1,2,0} says:
1. set the color of the square to 1
2. turn right (2)
3. adopt state 0 (no change) and move forward one square
This is Langton's Ant.

Enter integer or string:
(default is a random example)]], example_spec, "Enter Turmite specification:")

if spec:find("^%d+$") then
    local i = tonumber(spec)
    spec = EdPeggJrTurmiteLibrary[i]    -- (his demonstration project UI is 1-based)
    if spec == nil then
        g.exit("Example number must be from 1 to "..#EdPeggJrTurmiteLibrary..".")
    end
end

-- convert the specification string into action_table[state+1][color+1]
-- (Mathematica code for nested arrays also happens to be valid Lua code)
local chunk = load("return "..spec, "=spec", "t", {})
local ok, action_table = pcall(chunk or error)
if not ok or type(action_table) ~= "table" or type(action_table[1]) ~= "table" then
    g.exit("Invalid specification: "..spec)
end
local n_states = #action_table
local n_colors = #action_table[1]
-- (N.B. The terminology 'state' here refers to the internal state of the finite
--       state machine that each Turmite is using, not the contents of each Golly
--       cell. We use the term 'color' to denote the symbol on the 2D 'tape'. The
--       actual 'Golly state' in this emulation of Turmites is given by the
--       "encoding" section below.)

-- check table is full and valid
for _, row in ipairs(action_table) do
    local valid = type(row) == "table" and #row == n_colors
    if valid then
        for _, action in ipairs(row) do
            valid = valid and type(action) == "table" and #action == 3 and
                    math.type(action[1]) == "integer" and action[1] >= 0 and action[1] < n_colors and
                    type(action[2]) == "number" and
                    math.type(action[3]) == "integer" and action[3] >= 0 and action[3] < n_states
        end
    end
    if not valid then g.exit("Invalid specification: "..spec) end
end

local n_dirs = 4
local total_states = n_colors + n_colors*n_states*n_dirs

-- problem if we try to export more than 255 states
if total_states > 255 then
    g.warn("Number of states required exceeds Golly's limit of 255.")
    g.exit()
end

--------------------------------------------------------------------------------

-- encoding:
-- (0-n_colors: empty square)
local function encode(c, s, d)
    -- turmite on color c in state s facing direction d
    return n_colors + n_dirs*(n_states*c+s) + d
end

--------------------------------------------------------------------------------

-- convert the specification to a form we can embed in a filename
-- (ambiguous but we have to try something)
local spec_values = {}
for _, row in ipairs(action_table) do
    for _, action in ipairs(row) do
        for _, value in ipairs(action) do
            spec_values[#spec_values+1] = string.format("%x", value)
        end
    end
end
local rule_name = prefix.."_"..table.concat(spec_values)

-- what direction would a turmite have been facing to end up here from direction
-- d if it turned t: would_have_been_facing[t][d]
local would_have_been_facing = {
    [1] = {[0]=2,3,0,1},    -- no turn
    [2] = {[0]=1,2,3,0},    -- right
    [4] = {[0]=0,1,2,3},    -- u-turn
    [8] = {[0]=3,0,1,2},    -- left
}

local not_arriving_from_here = {}
for dir = 0, n_dirs-1 do
    not_arriving_from_here[dir] = rt.range(n_colors)    -- (we're going to modify them)
end
for color = 0, n_colors-1 do
    for state = 0, n_states-1 do
        local turnset = action_table[state+1][color+1][2]
        for _, turn in ipairs(turns) do
            if turn & turnset == 0 then     -- didn't turn this way
                for dir = 0, n_dirs-1 do
                    local facing = would_have_been_facing[turn][dir]
                    table.insert(not_arriving_from_here[dir], encode(color, state, facing))
                end
            end
        end
    end
end

-- What states leave output_color behind?
local leaving_color_behind = {}
for output_color = 0, n_colors-1 do
    local states = {output_color}   -- (no turmite present)
    for state = 0, n_states-1 do
        for color = 0, n_colors-1 do
            if action_table[state+1][color+1][1] == output_color then
                for d = 0, n_dirs-1 do      -- any direction
                    states[#states+1] = encode(color, state, d)
                end
            end
        end
    end
    leaving_color_behind[output_color] = states
end

--------------------------------------------------------------------------------

local function arriving_inputs(s, dir)
    -- collect all the possibilities for a turmite to arrive in state s from direction dir
    local inputs = {}
    for state = 0, n_states-1 do
        for color = 0, n_colors-1 do
            local _, turnset, new_state = table.unpack(action_table[state+1][color+1])
            if new_state == s then
                for _, turn in ipairs(turns) do     -- (turnset is sum of all turns)
                    if turn & turnset ~= 0 then
                        inputs[#inputs+1] = encode(color, state, would_have_been_facing[turn][dir])
                    end
                end
            end
        end
    end
    return inputs
end

--------------------------------------------------------------------------------

local remap = {2,1,3,0}     -- N,E,S,W -> S,E,W,N

local tree = rt.RuleTree(total_states, 4)

-- A single turmite is entering this square:
for s = 0, n_states-1 do
    for dir = 0, n_dirs-1 do
        local inputs = arriving_inputs(s, dir)
        if #inputs > 0 then
            for central_color = 0, n_colors-1 do
                -- output the required transition
                local transition_inputs = { leaving_color_behind[central_color] }
                for _, i in ipairs(remap) do
                    if i == dir then
                        table.insert(transition_inputs, inputs)
                    else
                        table.insert(transition_inputs, not_arriving_from_here[i])
                    end
                end
                tree.add_rule(transition_inputs, encode(central_color,s,opposite_dirs[dir]))
            end
        end
    end
end

-- default: square is left with no turmite present
local all = rt.range(total_states)
for output_color = 0, n_colors-1 do
    tree.add_rule({leaving_color_behind[output_color],all,all,all,all}, output_color)
end

tree.write(g.getdir("rules")..rule_name..".tree")

--------------------------------------------------------------------------------

-- Create some multi-colour icons so we can see what the turmite is doing
-- Andrew's ant drawing: (with added eyes (2) and anti-aliasing (3))
local ant31x31 = {{0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,1,1,1,2,2,1,1,1,2,2,1,1,1,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,0,0,0,2,2,1,1,1,2,2,0,0,0,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,1,1,0,0,0,0,1,1,1,0,0,0,0,1,1,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,1,1,0,0,0,1,1,1,0,0,0,1,1,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,0,1,1,0,0,1,1,1,0,0,1,1,0,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,1,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,1,1,0,0,0,1,1,1,0,0,0,1,1,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,1,1,0,0,0,0,1,1,1,0,0,0,0,1,1,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,0,0,1,1,0,1,1,1,0,1,1,0,0,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,0,1,1,0,0,1,1,1,0,0,1,1,0,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,1,1,0,0,0,1,1,1,0,0,0,1,1,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,1,1,0,0,0,3,1,1,1,3,0,0,0,1,1,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,0,0,0,0,3,1,1,1,3,0,0,0,0,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0}}
local ant15x15 = {{0,0,0,0,1,0,0,0,0,0,1,0,0,0,0},
                  {0,0,0,0,0,1,0,0,0,1,0,0,0,0,0},
                  {0,0,0,0,0,0,2,1,2,0,0,0,0,0,0},
                  {0,0,0,1,0,0,1,1,1,0,0,1,0,0,0},
                  {0,0,0,0,1,0,0,1,0,0,1,0,0,0,0},
                  {0,0,0,0,0,1,1,1,1,1,0,0,0,0,0},
                  {0,0,0,0,0,0,0,1,0,0,0,0,0,0,0},
                  {0,0,0,0,1,1,1,1,1,1,1,0,0,0,0},
                  {0,0,0,1,0,0,0,1,0,0,0,1,0,0,0},
                  {0,0,0,0,0,1,1,1,1,1,0,0,0,0,0},
                  {0,0,0,0,1,0,0,1,0,0,1,0,0,0,0},
                  {0,0,0,1,0,0,3,1,3,0,0,1,0,0,0},
                  {0,0,0,0,0,0,1,1,1,0,0,0,0,0,0},
                  {0,0,0,0,0,0,3,1,3,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0}}
local ant7x7 = {  {0,1,0,0,0,1,0},
                  {0,0,2,1,2,0,0},
                  {0,0,0,1,0,0,0},
                  {0,1,1,1,1,1,0},
                  {0,0,0,1,0,0,0},
                  {0,1,1,1,1,1,0},
                  {0,0,0,1,0,0,0} }
local palette = { [0] =
    {0,0,0}, {0,155,67}, {127,0,255}, {128,128,128}, {185,184,96}, {0,100,255},
    {196,255,254}, {254,96,255}, {126,125,21}, {21,126,125}, {255,116,116}, {116,255,116},
    {116,116,255}, {228,227,0}, {28,255,27}, {255,27,28}, {0,228,227}, {227,0,228},
    {27,28,255}, {59,59,59}, {234,195,176}, {175,196,255}, {171,194,68}, {194,68,171},
    {68,171,194}, {72,184,71}, {184,71,72}, {71,72,184}, {169,255,188}, {252,179,63},
    {63,252,179}, {179,63,252}, {80,9,0}, {0,80,9}, {9,0,80}, {255,175,250},
    {199,134,213}, {115,100,95}, {188,163,0}, {0,188,163}, {163,0,188}, {203,73,0},
    {0,203,73}, {73,0,203}, {94,189,0}, {189,0,94} }
-- reuse the above colors if we need more
for i = #palette+1, 255 do palette[i] = palette[i-45] end
local eyes = {255,255,255}

-- (there is an extra black icon at the end which is used to set the color of state 0)
local pixels = rt.CreatePixels(31*total_states, 53)

local function draw_ant(ant, size, y, golly_state, dir, colors)
    -- draw the given ant rotated so that it faces the given direction
    local xoffset = (golly_state-1)*31
    for row = 1, size do
        for col = 1, size do
            local r, c = row, col                                   -- N
            if     dir == 1 then r, c = col, size+1-row             -- E
            elseif dir == 2 then r, c = size+1-row, size+1-col      -- S
            elseif dir == 3 then r, c = size+1-col, row             -- W
            end
            pixels[y+r][xoffset+c] = colors[ ant[row][col] ]
        end
    end
end

for state = 0, n_states-1 do
    for color = 0, n_colors-1 do
        local bg_col = palette[color]
        local fg_col = palette[state+n_colors]
        local mid = {}
        for i = 1, 3 do mid[i] = (fg_col[i] + bg_col[i])//2 end
        local colors = { [0]=bg_col, fg_col, eyes, mid }
        for dir = 0, n_dirs-1 do
            local golly_state = encode(color, state, dir)
            draw_ant(ant31x31, 31,  0, golly_state, dir, colors)
            draw_ant(ant15x15, 15, 31, golly_state, dir, colors)
            draw_ant(ant7x7,    7, 46, golly_state, dir, colors)
        end
    end
end
for color = 1, n_colors-1 do
    local xoffset = (color-1)*31
    for y, size in pairs({[0]=31, [31]=15, [46]=7}) do
        for row = 1, size do
            for col = 1, size do
                pixels[y+row][xoffset+col] = palette[color]
            end
        end
    end
end

-- use rule_name.tree and icon info to create rule_name.rule
rt.ConvertTreeToRule(rule_name, total_states, pixels)

--------------------------------------------------------------------------------

-- now we can switch to the new rule
g.new(rule_name.."-demo.rle")
g.setalgo("RuleLoader")
g.setrule(rule_name)
g.setcell(0, 0, encode(0,0,0))   -- start with a single turmite
g.show("Created "..rule_name..".rule and selected that rule.")

--[[
-- we make a turmite testbed so we don't miss interesting behaviour

local rand = math.random

-- create an area of random initial configuration with a few turmites
for x = -300, -101 do
    for y = -100, 99 do
        if x%50 == 0 and y%50 == 0 then
            g.setcell(x, y, n_colors)   -- start with a turmite facing N
        else
            g.setcell(x, y, rand(0,n_colors-1))
        end
    end
end

-- create a totally random area (many turmites)
for x = -200, -101 do
    for y = 200, 299 do
        g.setcell(x, y, rand(0,total_states-1))
    end
end

-- also start with some pairs of turmites
-- (because of checkerboard rule, sometimes turmites work in pairs)
local pair_separation = 30
local y = 100
for t1 = n_colors, total_states-1 do
    local x = 0
    for t2 = n_colors, total_states-1 do
        g.setcell(x, y, t1)
        g.setcell(x+1, y, t2)
        x = x + pair_separation
    end
    y = y + pair_separation
end

-- also start with a filled-in area of a color
for color = 0, n_colors-1 do
    for x = color*200, color*200+99 do
        for y = -50, 49 do
            if x == color*200+50 and y == 0 then
                g.setcell(x, y, encode(color,0,0))  -- start with a turmite facing N
            else
                g.setcell(x, y, color)
            end
        end
    end
end
g.fit()
--]]
