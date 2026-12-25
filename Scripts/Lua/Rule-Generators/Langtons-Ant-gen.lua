-- Generator for Langton's Ant rules.
-- Inspired by Aldoaldoz: http://www.youtube.com/watch?v=1X-gtr4pEBU
-- Based on Langtons-Ant-gen.py by Tim Hutton <tim.hutton@gmail.com>.

local g = golly()
local rt = require "gplus.RuleTree"

local opposite_dirs = {[0]=2,3,0,1}     -- index of opposite direction
local turns = {1,2,4,8}                 -- 1=noturn, 2=right, 4=u-turn, 8=left

local prefix = "LangtonsAnt"
-- (We choose a different name to the inbuilt Langtons-Ant rule to avoid
--  name collision between the rules we output and the existing icons.)

--------------------------------------------------------------------------------

local spec = g.getstring(
[[
This script will create a Langton's Ant CA for a given string of actions.

The string specifies which way to turn when standing on a square of each state.

Examples: RL (Langton's Ant), RLR (Chaos), LLRR (Cardioid), LRRL (structure)

Permitted moves: 'L':Left, 'R':Right, 'U':U-turn, 'N':No turn

Enter string:]], "RL", "Enter string:")

if not spec:find("^[LRUN]+$") then
    g.exit("String must only contain the letters L, R, U or N.")
end

local n_colors = #spec
local n_states = 1
local n_dirs = 4

-- build action_table[state+1][color+1]
-- where each action is {new color, turn, new state}
local action_table = {{}}
local turncode = {R=2, L=8, U=4, N=1}
for i = 1, n_colors do
    action_table[1][i] = { i % n_colors, turncode[spec:sub(i,i)], 0 }
end
local rule_name = prefix.."_"..spec
-- (N.B. The terminology 'state' here refers to the internal state of the finite
--       state machine that each Turmite is using, not the contents of each Golly
--       cell. We use the term 'color' to denote the symbol on the 2D 'tape'. The
--       actual 'Golly state' in this emulation of Turmites is given by the
--       "encoding" section below.)

local total_states = n_colors + n_colors*n_states*n_dirs

-- problem if we try to export more than 255 states
if total_states > 255 then
    g.warn("Number of states required exceeds Golly's limit of 255\n\nMaximum 51 turns allowed.")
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

-- Create some multi-colour icons so we can see what the ant is doing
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
g.new(rule_name.." demo")
g.setalgo("RuleLoader")
g.setrule(rule_name)
g.setcell(0, 0, n_colors+3)     -- start with an ant facing west
g.show("Created "..rule_name..".rule and selected that rule.")
