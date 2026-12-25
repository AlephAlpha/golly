-- Generator for Absolute-movement Hexagonal Turmite rules.
-- Based on AbsoluteHexTurmite-gen.py by Tim Hutton <tim.hutton@gmail.com>.

local g = golly()
local rt = require "gplus.RuleTree"
local eh = require "gplus.EmulateHexagonal"

local prefix = "AbsoluteHexTurmite"

local dirs = {"A","B","C","D","E","F"}
local opposite_dirs = {[0]=3,4,5,0,1,2}     -- index of opposite direction

--------------------------------------------------------------------------------

-- Generate a random rule, while filtering out the dull ones.
-- More to try:
-- - if turmite can get stuck in period-2 cycles then rule is bad (or might it avoid them?)
local ns = 2
local nc = 3

local function random_table()
    local action_table = {}
    for state = 1, ns do
        action_table[state] = {}
        for color = 1, nc do
            -- (we don't consider splitting and dying here)
            action_table[state][color] = {
                math.random(0,nc-1), dirs[math.random(#dirs)], math.random(0,ns-1) }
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
    return true
end

--------------------------------------------------------------------------------

local function table_to_spec(action_table)
    -- return a string like "{{{1,2,0},{0,8,0}}}"
    local rows = {}
    for i, row in ipairs(action_table) do
        local actions = {}
        for j, action in ipairs(row) do
            actions[j] = string.format("{%d,'%s',%d}", table.unpack(action))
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
This script will create an Absolute-movement HexTurmite CA for a given specification.

Enter a specification string: a curly-bracketed table of n_states rows
and n_colors columns, where each entry is a triple of integers.
The elements of each triple are:
a: the new color of the square
b: the direction(s) for the Turmite to move ('A', 'B', .. , 'F')
c: the new internal state of the Turmite

Example:
{{{1, 'A', 0}, {0, 'B', 0}}}
Has 1 state and 2 colors. The triple {1,'A',0} says:
1. set the color of the square to 1
2. move in direction 'A'
3. adopt state 0

Enter string:
]], example_spec, "Enter AbsoluteHexTurmite specification:")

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
                    type(action[2]) == "string" and
                    math.type(action[3]) == "integer" and action[3] >= 0 and action[3] < n_states
        end
    end
    if not valid then g.exit("Invalid specification: "..spec) end
end

local n_dirs = 6
local total_states = n_colors + n_colors*n_states
if total_states > 256 then
    g.warn("Number of states required exceeds Golly's limit of 256.")
    g.exit()
end

--------------------------------------------------------------------------------

-- encoding:
-- (0-n_colors: empty square)
local function encode(c, s)
    -- turmite on color c in state s
    return n_colors + n_states*c + s
end

--------------------------------------------------------------------------------

-- convert the specification to a form we can embed in a filename
-- (ambiguous but we have to try something)
local spec_values = {}
for _, row in ipairs(action_table) do
    for _, action in ipairs(row) do
        for _, value in ipairs(action) do
            spec_values[#spec_values+1] = value
        end
    end
end
local rule_name = prefix.."_"..table.concat(spec_values, "_")

local not_arriving_from_here = {}
for dir = 0, n_dirs-1 do
    not_arriving_from_here[dir] = rt.range(n_colors)    -- (we're going to modify them)
end
for color = 0, n_colors-1 do
    for state = 0, n_states-1 do
        local moveset = action_table[state+1][color+1][2]
        for i, move in ipairs(dirs) do
            if not moveset:find(move, 1, true) then
                table.insert(not_arriving_from_here[ opposite_dirs[i-1] ], encode(color, state))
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
                states[#states+1] = encode(color, state)
            end
        end
    end
    leaving_color_behind[output_color] = states
end

--------------------------------------------------------------------------------

local function arriving_inputs(s, dir)
    -- collect all the possibilities for a turmite to arrive in state s from direction dir
    local inputs = {}
    local move = dirs[opposite_dirs[dir] + 1]   -- e.g. is there one to the S about to move N
    for state = 0, n_states-1 do
        for color = 0, n_colors-1 do
            local _, moveset, new_state = table.unpack(action_table[state+1][color+1])
            if new_state == s and moveset:find(move, 1, true) then
                inputs[#inputs+1] = encode(color, state)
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
                table.insert(transition, { encode(central_color,s) })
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

-- To see the intermediate output as a rule table:
-- local wrt = require "gplus.WriteRuleTable"
-- wrt.WriteRuleTable("hexagonal", total_states, transitions, g.getdir("rules")..rule_name.."_asTable.table")

eh.HexagonalTransitionsToRuleTree("hexagonal", total_states, transitions, rule_name)

--------------------------------------------------------------------------------

-- make some icons (0=black, 1=background color, 2=turmite color)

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

local huge = {{0,0,0,0,0,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
              {0,0,0,0,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
              {0,0,0,1,1,1,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
              {0,0,1,1,1,1,1,1,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
              {0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
              {1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
              {1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0},
              {0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0},
              {0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,0,0,0,0,0,0},
              {0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,0,0,0,0,0,0},
              {0,0,1,1,1,1,1,1,1,1,1,1,1,1,2,2,2,1,1,1,1,1,1,1,0,0,0,0,0,0,0},
              {0,0,0,1,1,1,1,1,1,1,1,1,2,2,2,2,2,2,2,1,1,1,1,1,0,0,0,0,0,0,0},
              {0,0,0,1,1,1,1,1,1,1,1,2,2,2,2,2,2,2,2,2,1,1,1,1,1,0,0,0,0,0,0},
              {0,0,0,0,1,1,1,1,1,1,1,2,2,2,2,2,2,2,2,2,1,1,1,1,1,0,0,0,0,0,0},
              {0,0,0,0,1,1,1,1,1,1,2,2,2,2,2,2,2,2,2,2,2,1,1,1,1,1,0,0,0,0,0},
              {0,0,0,0,0,1,1,1,1,1,2,2,2,2,2,2,2,2,2,2,2,1,1,1,1,1,0,0,0,0,0},
              {0,0,0,0,0,1,1,1,1,1,2,2,2,2,2,2,2,2,2,2,2,1,1,1,1,1,1,0,0,0,0},
              {0,0,0,0,0,0,1,1,1,1,1,2,2,2,2,2,2,2,2,2,1,1,1,1,1,1,1,0,0,0,0},
              {0,0,0,0,0,0,1,1,1,1,1,2,2,2,2,2,2,2,2,2,1,1,1,1,1,1,1,1,0,0,0},
              {0,0,0,0,0,0,0,1,1,1,1,1,2,2,2,2,2,2,2,1,1,1,1,1,1,1,1,1,0,0,0},
              {0,0,0,0,0,0,0,1,1,1,1,1,1,1,2,2,2,1,1,1,1,1,1,1,1,1,1,1,1,0,0},
              {0,0,0,0,0,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0},
              {0,0,0,0,0,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0},
              {0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0},
              {0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1},
              {0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1},
              {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0},
              {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,1,1,1,1,1,1,0,0},
              {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,1,1,1,0,0,0},
              {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,0,0,0,0},
              {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,0,0,0,0,0}}
local big = {{0,0,0,1,1,0,0,0,0,0,0,0,0,0,0},
             {0,0,1,1,1,1,1,0,0,0,0,0,0,0,0},
             {0,1,1,1,1,1,1,1,1,0,0,0,0,0,0},
             {1,1,1,1,1,1,1,1,1,1,1,0,0,0,0},
             {1,1,1,1,1,1,2,2,2,1,1,1,0,0,0},
             {0,1,1,1,1,2,2,2,2,2,1,1,0,0,0},
             {0,1,1,1,2,2,2,2,2,2,2,1,1,0,0},
             {0,0,1,1,2,2,2,2,2,2,2,1,1,0,0},
             {0,0,1,1,2,2,2,2,2,2,2,1,1,1,0},
             {0,0,0,1,1,2,2,2,2,2,1,1,1,1,0},
             {0,0,0,1,1,1,2,2,2,1,1,1,1,1,1},
             {0,0,0,0,1,1,1,1,1,1,1,1,1,1,1},
             {0,0,0,0,0,0,1,1,1,1,1,1,1,1,0},
             {0,0,0,0,0,0,0,0,1,1,1,1,1,0,0},
             {0,0,0,0,0,0,0,0,0,0,1,1,0,0,0}}
local small = {{0,1,1,0,0,0,0},
               {1,1,1,1,1,0,0},
               {1,1,2,2,2,1,0},
               {0,1,2,2,2,1,0},
               {0,1,2,2,2,1,1},
               {0,0,1,1,1,1,1},
               {0,0,0,0,1,1,0}}

local pixels = rt.CreatePixels(31*(total_states-1), 53)

local function draw_icon(bitmap, size, y, golly_state, bg, fg)
    local xoffset = (golly_state-1)*31
    local colors = { [0]=palette[0], bg, fg }
    for row = 1, size do
        for col = 1, size do
            pixels[y+row][xoffset+col] = colors[ bitmap[row][col] ]
        end
    end
end

for color = 0, n_colors-1 do
    local bg = palette[color]
    if color > 0 then
        -- no turmite present
        draw_icon(huge,  31,  0, color, bg, bg)
        draw_icon(big,   15, 31, color, bg, bg)
        draw_icon(small,  7, 46, color, bg, bg)
    end
    for state = 0, n_states-1 do
        local fg = palette[n_colors+state]
        local golly_state = encode(color, state)
        draw_icon(huge,  31,  0, golly_state, bg, fg)
        draw_icon(big,   15, 31, golly_state, bg, fg)
        draw_icon(small,  7, 46, golly_state, bg, fg)
    end
end

-- use rule_name.tree and icon info to create rule_name.rule
rt.ConvertTreeToRule(rule_name, total_states, pixels)

--------------------------------------------------------------------------------

-- now we can switch to the new rule
g.new(rule_name.."-demo.rle")
g.setalgo("RuleLoader")
g.setrule(rule_name)
g.setcell(0, 0, encode(0,0))   -- start with a single turmite
g.show("Created "..rule_name..".rule and selected that rule.")
