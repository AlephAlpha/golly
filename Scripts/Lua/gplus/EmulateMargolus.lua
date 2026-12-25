-- This module is loaded if a script calls require "gplus.EmulateMargolus".
-- (It emulates glife's EmulateMargolus.py.)
--
-- We emulate Margolus and related partitioning neighborhoods by making a 2-layer CA, with a
-- background layer (0,1) that alternates a sort-of-checker pattern, and the normal states on top.
--
-- For the Margolus neighborhood there is only one 'phase'; one background pattern, that alternates
-- between top-left and bottom-right of a 2x2 region.
--
-- For the square4_* neighborhoods we need two phases since the background shifts in different
-- directions to make a figure-8 or cyclic pattern.
--
-- By looking at the nearby background states, each cell can work out where in the partition it is
-- and what the current phase is. It can therefore update the cell states layer correctly, and also
-- update the background layer for the next phase.

local g = golly()
local rt = require "gplus.RuleTree"

local m = {}

--------------------------------------------------------------------------------

local function encode(s, b, offgrid)
    -- state s (0,N-1) on background state b (0,1) becomes 1+b+2s with 0 = off-grid
    -- (s is an array; if offgrid is true then we append the off-grid state)
    local a = {}
    for i, se in ipairs(s) do a[i] = 1+b+2*se end
    if offgrid then a[#a+1] = 0 end
    return a
end

--------------------------------------------------------------------------------

-- The BackgroundInputs array tells us where we are in the block:
--
-- Phase 1:   0  1   (the lone 0 is the top-left of the block to be updated)
--            1  1
--
-- Phase 2:   1  0   (the lone 1 is the top-left of the block to be updated)
--            0  0
--
-- (imagine the blocks stacked together to see why this gives the values below)

local BackgroundInputs = {  -- each C,S,E,W,N,SE,SW,NE,NW
    {0,1,1,1,1,1,1,1,1},    -- this pattern of background states means that this is top-left, phase 1
    {1,1,0,0,1,1,1,1,1},    -- top-right, phase 1
    {1,0,1,1,0,1,1,1,1},    -- bottom-left, phase 1
    {1,1,1,1,1,0,0,0,0},    -- bottom-right, phase 1
    {1,0,0,0,0,0,0,0,0},    -- top-left, phase 2
    {0,0,1,1,0,0,0,0,0},    -- top-right, phase 2
    {0,1,0,0,1,0,0,0,0},    -- bottom-left, phase 2
    {0,0,0,0,0,1,1,1,1},    -- bottom-right, phase 2
}

-- The BackgroundOutputs table tells us how the background pattern changes:
--
-- Margolus:     0  1   become   1  1   (block moves diagonally)
--               1  1            1  0
--
-- square4_figure8v:     0  1   becomes   0  0   (block moves diagonally)
--                       1  1             0  1
--
--                       1  0   becomes   1  0   (block moves horizontally)
--                       0  0             1  1
--
-- square4_figure8h:     0  1   becomes   0  0   (block moves diagonally)
--                       1  1             0  1
--
--                       1  0   becomes   1  1   (block moves vertically)
--                       0  0             0  1
--
-- square4_cyclic  :     0  1   becomes   0  0   (block moves vertically)
--                       1  1             1  0
--
--                       1  0   becomes   1  0   (block moves horizontally)
--                       0  0             1  1
--
-- (Following Tim Tyler: http://www.cell-auto.com/neighbourhood/square4/index.html)

local BackgroundOutputs = { -- (top-left, top-right, bottom-left, bottom-right)*2 (or *1 for Margolus)
    Margolus =         {1,1,1,0},           -- phase 1 -> phase 1
    square4_figure8v = {0,0,0,1,1,0,1,1},   -- phase 1 <--> phase 2
    square4_figure8h = {0,0,0,1,1,1,0,1},   -- phase 1 <--> phase 2
    square4_cyclic =   {0,0,1,0,1,0,1,1},   -- phase 1 <--> phase 2
}

-- The ForegroundInputs array tells us, for each of the 4 positions (1=top-left, 2=top-right,
-- 3=bottom-left, 4=bottom-right), where the other positions are found in our Moore neighborhood
-- e.g. if we're 1 (top-left) then the first row tells us that to our South is position 3 (bottom-left)
--      and to our South-East is position 4 (bottom-right).
-- (N.B. these values don't depend on the phase or the background pattern)

local ForegroundInputs = {
    {1,3,2,0,0,4,0,0,0},    -- what surrounds this entry?
    {2,4,0,1,0,0,3,0,0},    -- (C,S,E,W,N,SE,SW,NE,NW)
    {3,0,4,0,1,0,0,2,0},    -- (0 = anything)
    {4,0,0,3,2,0,0,0,1},    -- (1,2,3,4 = index of Margolus input)
}

--------------------------------------------------------------------------------

-- Golly's default random colors (but with a different color for state 0)
local random_colors = { [0] =
    {90,90,90}, {0,255,127}, {127,0,255}, {148,148,148}, {128,255,0}, {255,0,128},
    {0,128,255}, {1,159,0}, {159,0,1}, {255,254,96}, {0,1,159}, {96,255,254},
    {254,96,255}, {126,125,21}, {21,126,125}, {125,21,126}, {255,116,116}, {116,255,116},
    {116,116,255}, {228,227,0}, {28,255,27}, {255,27,28}, {0,228,227}, {227,0,228},
    {27,28,255}, {59,59,59}, {234,195,176}, {175,196,255}, {171,194,68}, {194,68,171},
    {68,171,194}, {72,184,71}, {184,71,72}, {71,72,184}, {169,255,188}, {252,179,63},
    {63,252,179}, {179,63,252}, {80,9,0}, {0,80,9}, {9,0,80}, {255,175,250},
    {199,134,213}, {115,100,95}, {188,163,0}, {0,188,163}, {163,0,188}, {203,73,0},
    {0,203,73}, {73,0,203}, {94,189,0}, {189,0,94} }

--------------------------------------------------------------------------------

function m.EmulateMargolus(neighborhood, n_states, transitions, input_filename)
    -- Emulate a Margolus or square4_* neighborhood rule table with a Moore neighborhood rule tree.
    local dir, rule_name = rt.splitpath(input_filename)
    local rulesdir = g.getdir("rules")
    local total_states = 1+2*n_states
    local all = rt.range(n_states)
    local tree = rt.RuleTree(total_states, 8)
    -- now work through the transitions
    for _, tr in ipairs(transitions) do
        for iOutput, background_output in ipairs(BackgroundOutputs[neighborhood]) do
            local bg_inputs = BackgroundInputs[iOutput]
            -- set iEntry to 1=top-left, 2=top-right, 3=bottom-left, 4=bottom-right
            local iEntry = (iOutput-1) % 4 + 1
            local rule_inputs = {}
            for i = 1, 9 do
                local pos = ForegroundInputs[iEntry][i]
                if pos == 0 then
                    rule_inputs[i] = encode(all, bg_inputs[i], true)    -- wildcard
                else
                    rule_inputs[i] = encode(tr[pos], bg_inputs[i])
                end
            end
            tree.add_rule(rule_inputs, encode(tr[iEntry+4], background_output)[1])
        end
    end
    -- supply default behaviour: background still changes even if the state doesn't
    for iState = 0, n_states-1 do
        for iOutput, background_output in ipairs(BackgroundOutputs[neighborhood]) do
            local bg_inputs = BackgroundInputs[iOutput]
            local rule_inputs = { encode({iState}, bg_inputs[1]) }
            for i = 2, 9 do
                rule_inputs[i] = encode(all, bg_inputs[i], true)        -- wildcard
            end
            tree.add_rule(rule_inputs, encode({iState}, background_output)[1])
        end
    end

    -- output the rule tree
    g.show("Compressing rule tree and saving to file...")
    tree.write(rulesdir..rule_name..".tree")

    -- also save a .colors file
    g.show("Generating colors...")

    -- read rule_name.colors file if it exists
    local colors = random_colors
    local colorsdata = rt.readfile(dir..rule_name..".colors")
    if colorsdata then
        colors = {}
        for line in rt.lines(colorsdata) do
            if line:find("^color") then
                local s, R, G, B = line:match("^color[%s=]*(%d+)[%s=]+(%d+)[%s=]+(%d+)[%s=]+(%d+)")
                if s then colors[tonumber(s)] = {tonumber(R),tonumber(G),tonumber(B)} end
            end
        end
        -- (TODO: support gradients in .colors)
    end

    local t = {}
    for s = 0, n_states-1 do
        local rgb = colors[s]
        -- provide a deep blue background if none provided
        if s == 0 and rgb == nil then rgb = {0,0,120} end
        if rgb then
            local R, G, B = table.unpack(rgb)
            t[#t+1] = string.format("color=%d %d %d %d\n", s*2+1, R, G, B)
            t[#t+1] = string.format("color=%d %d %d %d\n", s*2+2,   -- (darken slightly)
                                    math.floor(R*0.7), math.floor(G*0.7), math.floor(B*0.7))
        end
    end
    rt.writefile(rulesdir..rule_name..".colors", table.concat(t))

    -- use rule_name.tree and rule_name.colors to create rule_name.rule (no icon info)
    rt.ConvertTreeToRule(rule_name, total_states, {})
    return rule_name
end

--------------------------------------------------------------------------------

return m
