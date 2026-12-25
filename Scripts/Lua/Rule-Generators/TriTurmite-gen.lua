-- Generator for Triangular Turmite rules.
-- Based on TriTurmite-gen.py by Tim Hutton <tim.hutton@gmail.com>.

local g = golly()
local rt = require "gplus.RuleTree"
local et = require "gplus.EmulateTriangular"

local prefix = "TriTurmite"

local turns = {1,2,4}       -- 1=left, 2=right, 4=u-turn

--------------------------------------------------------------------------------

-- Generate a random rule, while filtering out the dull ones.
-- More to try:
-- - if turmite can get stuck in period-2 cycles then rule is bad (or might it avoid them?)
-- - (extending) if turmite has (c,2 (or 8),s) for state s and color c then will loop on the spot (unlikely to avoid?)
local ns = 2
local nc = 3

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
    -- does Turmite change at least one color?
    local changes_one = false
    for state = 1, ns do
        for color = 1, nc do
            if action_table[state][color][1] ~= color-1 then changes_one = true end
        end
    end
    if not changes_one then return false end
    -- does Turmite write every non-zero color (and only those colors)?
    local colors_written = {}
    for state = 1, ns do
        for color = 1, nc do
            colors_written[ action_table[state][color][1] ] = true
        end
    end
    if colors_written[0] then return false end
    for color = 1, nc-1 do
        if not colors_written[color] then return false end
    end
    -- does Turmite ever turn?
    local turmite_turns = false
    for state = 1, ns do
        for color = 1, nc do
            if action_table[state][color][2] ~= 4 then turmite_turns = true end     -- not u-turn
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
This script will create a TriTurmite CA for a given specification.

Enter a specification string: a curly-bracketed table of n_states rows
and n_colors columns, where each entry is a triple of integers.
The elements of each triple are:
a: the new color of the square
b: the direction(s) for the Turmite to turn (1=Left, 2=Right, 4=U-turn)
c: the new internal state of the Turmite

Example:
{{{1, 2, 0}, {0, 1, 0}}}
Has 1 state and 2 colors. The triple {1,2,0} says:
1. set the color of the square to 1
2. turn right (2)
3. adopt state 0 (no change) and move forward one square
This is the equivalent of Langton's Ant.

Enter string:
]], example_spec, "Enter TriTurmite specification:")

--[[
Some interesting rule found with this script:
{{{2,4,0},{2,4,0},{1,2,1}},{{1,2,1},{2,1,0},{1,4,1}}} - lightning cloud
{{{1,1,1},{1,2,0},{2,1,1}},{{2,2,1},{2,2,1},{1,4,0}}} - makes a highway (seems to be rarer in tri grids compared to square grids?)
{{{2,2,1},{1,2,0},{1,1,1}},{{1,2,0},{2,1,0},{1,4,1}}} - data pyramid
{{{2,1,0},{1,4,1},{1,1,0}},{{2,4,0},{2,2,1},{1,1,1}}} - a filled version of the tri-grid Langton's ant
{{{1,1,0},{2,2,1},{1,1,0}},{{1,4,0},{2,2,0},{2,2,0}}} - hypnodisc
--]]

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

local n_dirs = 3
local total_states = n_colors + n_colors*n_states*n_dirs

if total_states > 128 then  -- max allowed using checkerboard emulation (see EmulateTriangular)
    g.warn("Number of states required ("..total_states..") exceeds the limit of 128.")
    g.exit()
end

--------------------------------------------------------------------------------

-- encoding:
-- (0-n_colors: empty square)
local function encode(c, s, d)
    -- turmite on color c in state s facing away from direction d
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
    [1] = {[0]=2,0,1},  -- left
    [2] = {[0]=1,2,0},  -- right
    [4] = {[0]=0,1,2},  -- u-turn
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

-- we can't build the rule tree directly so we collect the transitions ready for emulation
local transitions = {}

-- A single turmite is entering this square:
for s = 0, n_states-1 do
    for dir = 0, n_dirs-1 do
        local inputs = arriving_inputs(s, dir)
        if #inputs > 0 then
            for central_color = 0, n_colors-1 do
                -- output the required transition
                local transition = { leaving_color_behind[central_color] }
                for i = 0, n_dirs-1 do
                    if i == dir then
                        table.insert(transition, inputs)
                    else
                        table.insert(transition, not_arriving_from_here[i])
                    end
                end
                table.insert(transition, { encode(central_color,s,dir) })
                table.insert(transitions, transition)
            end
        end
    end
end

-- default: square is left with no turmite present
local all = rt.range(total_states)
for output_color = 0, n_colors-1 do
    local transition = { leaving_color_behind[output_color] }
    for i = 1, n_dirs do table.insert(transition, all) end
    table.insert(transition, {output_color})
    table.insert(transitions, transition)
end

-- To see the intermediate output as a rule table (can use RuleTableToTree.lua to load it):
-- local wrt = require "gplus.WriteRuleTable"
-- wrt.WriteRuleTable("triangularVonNeumann", total_states, transitions, g.getdir("rules")..rule_name.."_asTable.table")

--------------------------------------------------------------------------------

-- make some icons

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

-- icon_colors[s] is the color of a triangle in state s,
-- and icon_turmites[s] is nil or {color, direction} if there is a turmite present
local icon_colors = {}
local icon_turmites = {}
for color = 0, n_colors-1 do
    icon_colors[color] = palette[color]
    for state = 0, n_states-1 do
        for dir = 0, n_dirs-1 do
            local s = encode(color, state, dir)
            icon_colors[s] = palette[color]
            icon_turmites[s] = { palette[n_colors+state], dir }
        end
    end
end

--------------------------------------------------------------------------------

local pixels

local function make_split_icons()
    -- each icon shows two triangles separated by a diagonal line

    -- turmite icons: 0=black, 1=background color, 2=turmite color
    local turmite_big = {{{0,1,1,1,1,1,1,1,1,1,1,1,1,1,1},
                          {1,0,1,1,1,1,1,1,1,1,1,1,1,1,1},
                          {1,1,0,1,1,1,1,1,1,2,2,2,2,1,1},
                          {1,1,1,0,1,1,1,1,1,1,1,2,2,1,1},
                          {1,1,1,1,0,1,1,1,1,1,2,1,2,1,1},
                          {1,1,1,1,1,0,1,1,1,2,1,1,2,1,1},
                          {1,1,1,1,1,1,0,1,2,1,1,1,1,1,1},
                          {1,1,1,1,1,1,1,0,1,1,1,1,1,1,1},
                          {1,1,1,1,1,1,2,1,0,1,1,1,1,1,1},
                          {1,1,2,1,1,2,1,1,1,0,1,1,1,1,1},
                          {1,1,2,1,2,1,1,1,1,1,0,1,1,1,1},
                          {1,1,2,2,1,1,1,1,1,1,1,0,1,1,1},
                          {1,1,2,2,2,2,1,1,1,1,1,1,0,1,1},
                          {1,1,1,1,1,1,1,1,1,1,1,1,1,0,1},
                          {1,1,1,1,1,1,1,1,1,1,1,1,1,1,0}},
                         {{0,1,1,1,1,1,1,1,2,1,1,1,1,1,1},
                          {1,0,1,1,1,1,1,1,2,1,1,1,1,1,1},
                          {1,1,0,1,1,1,1,1,1,2,1,1,1,1,1},
                          {1,1,1,0,1,1,1,1,1,2,1,1,1,1,1},
                          {1,1,1,1,0,1,1,1,1,1,2,1,1,1,1},
                          {1,1,2,1,1,0,1,1,1,1,2,1,2,1,1},
                          {1,1,2,2,1,1,0,1,1,1,1,2,2,1,1},
                          {1,1,2,2,2,1,1,0,1,1,2,2,2,1,1},
                          {1,1,2,2,1,1,1,1,0,1,1,2,2,1,1},
                          {1,1,2,1,2,1,1,1,1,0,1,1,2,1,1},
                          {1,1,1,1,2,1,1,1,1,1,0,1,1,1,1},
                          {1,1,1,1,1,2,1,1,1,1,1,0,1,1,1},
                          {1,1,1,1,1,2,1,1,1,1,1,1,0,1,1},
                          {1,1,1,1,1,1,2,1,1,1,1,1,1,0,1},
                          {1,1,1,1,1,1,2,1,1,1,1,1,1,1,0}},
                         {{0,1,1,1,1,1,1,1,1,1,1,1,1,1,1},
                          {1,0,1,1,1,1,1,1,1,1,1,1,1,1,1},
                          {1,1,0,1,1,2,2,2,2,2,1,1,1,1,1},
                          {1,1,1,0,1,1,2,2,2,1,1,1,1,1,1},
                          {1,1,1,1,0,1,1,2,1,2,2,1,1,1,1},
                          {1,1,1,1,1,0,1,1,1,1,1,2,2,1,1},
                          {1,1,1,1,1,1,0,1,1,1,1,1,1,2,2},
                          {1,1,1,1,1,1,1,0,1,1,1,1,1,1,1},
                          {2,2,1,1,1,1,1,1,0,1,1,1,1,1,1},
                          {1,1,2,2,1,1,1,1,1,0,1,1,1,1,1},
                          {1,1,1,1,2,2,1,2,1,1,0,1,1,1,1},
                          {1,1,1,1,1,1,2,2,2,1,1,0,1,1,1},
                          {1,1,1,1,1,2,2,2,2,2,1,1,0,1,1},
                          {1,1,1,1,1,1,1,1,1,1,1,1,1,0,1},
                          {1,1,1,1,1,1,1,1,1,1,1,1,1,1,0}}}
    local turmite_small = {{{0,1,1,1,1,1,1},
                            {1,0,1,2,2,2,1},
                            {1,1,0,1,1,2,1},
                            {1,2,1,0,1,2,1},
                            {1,2,1,1,0,1,1},
                            {1,2,2,2,1,0,1},
                            {1,1,1,1,1,1,0}},
                           {{0,1,1,1,1,1,1},
                            {1,0,1,1,1,2,1},
                            {1,1,0,1,2,2,1},
                            {1,2,1,0,1,2,1},
                            {1,2,2,1,0,1,1},
                            {1,2,1,1,1,0,1},
                            {1,1,1,1,1,1,0}},
                           {{0,1,1,1,1,1,1},
                            {1,0,1,2,2,2,1},
                            {1,1,0,1,2,1,1},
                            {1,1,1,0,1,1,1},
                            {1,1,2,1,0,1,1},
                            {1,2,2,2,1,0,1},
                            {1,1,1,1,1,1,0}}}

    pixels = rt.CreatePixels(15*total_states*total_states, 22)
    -- (there is an extra black icon at the end which is used to set the color of state 0)

    local function draw_icon(bitmaps, size, y, lower, upper)
        local xoffset = (upper*total_states + lower - 1) * 15
        for row = 1, size do
            for col = 1, size do
                if row ~= col then
                    local s = lower
                    if col > row then s = upper end
                    local rgb = icon_colors[s]
                    local turmite = icon_turmites[s]
                    if turmite and bitmaps[turmite[2]+1][row][col] == 2 then
                        rgb = turmite[1]
                    end
                    pixels[y+row][xoffset+col] = rgb
                end
            end
        end
    end

    for upper = 0, total_states-1 do
        for lower = 0, total_states-1 do
            if upper > 0 or lower > 0 then
                draw_icon(turmite_big, 15, 0, lower, upper)
                draw_icon(turmite_small, 7, 15, lower, upper)
            end
        end
    end
end

--------------------------------------------------------------------------------

local function make_checkerboard_icons()
    -- each icon shows one triangle

    -- turmite icons: 0=black, 1=background color, 2=turmite color
    local lower = {{{0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,1,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,1,1,1,0,0,0,0,0,0},
                    {0,0,0,0,0,1,1,1,1,1,0,0,0,0,0},
                    {0,0,0,0,1,1,1,1,1,1,2,0,0,0,0},
                    {0,0,0,1,1,1,1,1,2,2,1,1,0,0,0},
                    {0,0,1,1,2,1,2,2,1,1,1,1,1,0,0},
                    {0,1,1,2,2,2,1,1,1,1,1,1,1,1,0},
                    {1,1,2,2,2,2,2,1,1,1,1,1,1,1,1},
                    {1,1,1,1,1,1,1,1,1,1,1,1,1,1,1},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0}},
                   {{0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,1,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,1,1,1,0,0,0,0,0,0},
                    {0,0,0,0,0,1,1,1,1,1,0,0,0,0,0},
                    {0,0,0,0,1,1,1,2,1,1,1,0,0,0,0},
                    {0,0,0,1,1,1,2,2,2,1,1,1,0,0,0},
                    {0,0,1,1,1,2,2,2,2,2,1,1,1,0,0},
                    {0,1,1,1,1,1,1,2,1,1,1,1,1,1,0},
                    {1,1,1,1,1,1,1,2,1,1,1,1,1,1,1},
                    {1,1,1,1,1,1,1,2,1,1,1,1,1,1,1},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0}},
                   {{0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,1,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,1,1,1,0,0,0,0,0,0},
                    {0,0,0,0,0,1,1,1,1,1,0,0,0,0,0},
                    {0,0,0,0,2,1,1,1,1,1,1,0,0,0,0},
                    {0,0,0,1,1,2,2,1,1,1,1,1,0,0,0},
                    {0,0,1,1,1,1,1,2,2,1,2,1,1,0,0},
                    {0,1,1,1,1,1,1,1,1,2,2,2,1,1,0},
                    {1,1,1,1,1,1,1,1,2,2,2,2,2,1,1},
                    {1,1,1,1,1,1,1,1,1,1,1,1,1,1,1},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0}}}
    local lower7x7 = {{{0,0,0,0,0,0,0},
                       {0,0,0,0,0,0,0},
                       {0,0,0,1,0,0,0},
                       {0,0,1,1,1,0,0},
                       {0,1,2,2,1,1,0},
                       {1,1,1,1,1,1,1},
                       {0,0,0,0,0,0,0}},
                      {{0,0,0,0,0,0,0},
                       {0,0,0,0,0,0,0},
                       {0,0,0,1,0,0,0},
                       {0,0,1,2,1,0,0},
                       {0,1,2,1,2,1,0},
                       {1,1,1,1,1,1,1},
                       {0,0,0,0,0,0,0}},
                      {{0,0,0,0,0,0,0},
                       {0,0,0,0,0,0,0},
                       {0,0,0,1,0,0,0},
                       {0,0,1,1,1,0,0},
                       {0,1,1,2,2,1,0},
                       {1,1,1,1,1,1,1},
                       {0,0,0,0,0,0,0}}}
    -- (we invert the lower triangle to get the upper triangle)

    pixels = rt.CreatePixels(15*(total_states*2-1), 22)
    -- (there is an extra black icon at the end which is used to set the color of state 0)

    local function draw_icon(bitmaps, size, y, s, xoffset, flip)
        local bg = icon_colors[s]
        local fg = bg
        local dir = 0
        if icon_turmites[s] then fg, dir = table.unpack(icon_turmites[s]) end
        if flip then dir = 2-dir end
        local colors = { [0]=palette[0], bg, fg }
        for row = 1, size do
            local r = row
            if flip then
                r = flip-row
                if r < 1 then r = r + size end      -- wrap to last row
            end
            for col = 1, size do
                pixels[y+row][xoffset+col] = colors[ bitmaps[dir+1][r][col] ]
            end
        end
    end

    for s = 1, total_states-1 do
        local xlower = (s-1)*15
        local xupper = (s+total_states-2)*15
        draw_icon(lower, 15, 0, s, xlower)
        draw_icon(lower, 15, 0, s, xupper, 15)
        draw_icon(lower7x7, 7, 15, s, xlower)
        draw_icon(lower7x7, 7, 15, s, xupper, 8)
    end
end

--------------------------------------------------------------------------------

if total_states <= 16 then
    et.TriangularTransitionsToRuleTree_SplittingMethod("triangularVonNeumann", total_states, transitions, rule_name)
    make_split_icons()
else
    et.TriangularTransitionsToRuleTree_CheckerboardMethod("triangularVonNeumann", total_states, transitions, rule_name)
    make_checkerboard_icons()
end

rt.ConvertTreeToRule(rule_name, total_states, pixels)

--------------------------------------------------------------------------------

-- now we can switch to the new rule
g.new(rule_name.."-demo.rle")
g.setalgo("RuleLoader")
g.setrule(rule_name)
g.setcell(0, 0, encode(0,0,0))   -- start with a single turmite
g.show("Created "..rule_name..".rule and selected that rule.")
