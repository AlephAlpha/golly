-- This module is loaded if a script calls require "gplus.EmulateTriangular".
-- (It emulates glife's EmulateTriangular.py.)
--
-- Inspired by Andrew Trevorrow's work on TriLife.py
--
-- We support two emulation methods:
-- 1) square-splitting: each square holds two triangles: one up, one down
-- 2) checkerboard: each square holds one triangle, either up or down
--
-- The first method has better appearance but requires N*N states. The second requires only 2N
-- states but user must respect the checkerboard when drawing. For triangularMoore emulation, only
-- the first is possible (since Golly only natively supports vonNeumann and Moore). Thus we choose
-- the first where possible, only using the second for triangularVonNeumann when N>16.
--
-- 1) Square-splitting emulation: (following Andrew Trevorrow's TriLife.py)
--
--  triangularVonNeumann -> vonNeumann:
--
--      lower         upper
--       +--+          +--+
--       |\ |          |\ |
--       | \|          |2\|          (any rotation would work too)
--    +--+--+--+    +--+--+--+
--    |\3|\1|\ |    |\ |\0|\ |
--    | \|0\| \|    | \|1\|3\|
--    +--+--+--+    +--+--+--+
--       |\2|          |\ |
--       | \|          | \|
--       +--+          +--+
--
-- triangularMoore -> Moore:
--
--      lower         upper
--    +--+--+--+    +--+--+--+
--    |\B|\ |\ |    |\6|\7|\ |       where A=10, B=11, C=12
--    |A\|C\| \|    |5\|2\|8\|
--    +--+--+--+    +--+--+--+
--    |\3|\1|\ |    |\4|\0|\9|
--    |9\|0\|4\|    | \|1\|3\|
--    +--+--+--+    +--+--+--+
--    |\8|\2|\5|    |\ |\C|\A|
--    | \|7\|6\|    | \| \|B\|
--    +--+--+--+    +--+--+--+
--
-- 2) Checkerboard emulation: (drawn using A and V to represent triangles in two orientations)
--
--    A V A V A V A V       where each A has 3 V neighbors:      V A V
--    V A V A V A V A                                              V
--    A V A V A V A V
--    V A V A V A V A       and each V has 3 A neighbors:        A
--    A V A V A V A V                                          A V A
--    V A V A V A V A

local g = golly()
local rt = require "gplus.RuleTree"

local m = {}

--------------------------------------------------------------------------------

function m.TriangularTransitionsToRuleTree_SplittingMethod(neighborhood, n_states, transitions, rule_name)

    -- each square cell is j*N+i where i is the lower triangle, j is the upper triangle
    -- each i,j in [0,N)

    -- N is at most 16 so for speed we use bit masks to represent sets of states
    -- (this lets us use "&" to get the intersection of two sets)
    local ALL = (1 << n_states) - 1

    local function tomask(states)
        local mask = 0
        for _, s in ipairs(states) do mask = mask | (1 << s) end
        return mask
    end

    local encoded = {}      -- cached results

    local function encode(lower, upper)
        -- return array of cell states for given sets of lower and upper states
        local key = (upper << n_states) | lower
        local a = encoded[key]
        if a == nil then
            a = {}
            for up = 0, n_states-1 do
                if upper & (1 << up) ~= 0 then
                    for low = 0, n_states-1 do
                        if lower & (1 << low) ~= 0 then a[#a+1] = up*n_states + low end
                    end
                end
            end
            encoded[key] = a
        end
        return a
    end

    -- what neighbors of the lower triangle overlap neighbors of the upper triangle?
    local lower2upper = {
        triangularVonNeumann = {{0,1},{1,0}},
        triangularMoore = {{0,1},{1,0},{2,12},{3,4},{4,3},{5,10},{6,11},{10,5},{11,6},{12,2}},
    }
    local overlaps = lower2upper[neighborhood]
    local moore = neighborhood == "triangularMoore"
    local numNeighbors = moore and 8 or 4

    -- convert transitions to arrays of sets, with indices starting from 0
    -- so they match the numbers in the above diagrams
    local tsets = {}
    for i, t in ipairs(transitions) do
        local sets = {}
        for j, states in ipairs(t) do sets[j-1] = tomask(states) end
        tsets[i] = sets
    end

    local tree = rt.RuleTree(n_states*n_states, numNeighbors)

    -- for each transition pair, see if we can apply them both at once to a square
    for i, t1 in ipairs(tsets) do           -- as lower
        rt.showprogress("Building rule tree... (pass 1 of 2: ", i, #tsets)
        for _, t2 in ipairs(tsets) do       -- as upper
            -- we can only apply both rules at once if they overlap to some extent
            local any_disjoint = false
            for _, jk in ipairs(overlaps) do
                if t1[jk[1]] & t2[jk[2]] == 0 then
                    any_disjoint = true
                    break
                end
            end
            if not any_disjoint then
                -- take the intersection of their inputs
                if moore then
                    tree.add_rule({ encode(t1[0]&t2[1], t1[1]&t2[0]),       -- C
                                    encode(t1[7], t1[2]&t2[12]),            -- S
                                    encode(t1[4]&t2[3], t2[9]),             -- E
                                    encode(t1[9], t1[3]&t2[4]),             -- W
                                    encode(t1[12]&t2[2], t2[7]),            -- N
                                    encode(t1[6]&t2[11], t1[5]&t2[10]),     -- SE
                                    encode(ALL, t1[8]),                     -- SW
                                    encode(t2[8], ALL),                     -- NE
                                    encode(t1[10]&t2[5], t1[11]&t2[6]) },   -- NW
                                  encode(t1[13], t2[13])[1])                -- C'
                else
                    tree.add_rule({ encode(t1[0]&t2[1], t1[1]&t2[0]),       -- C
                                    encode(ALL, t1[2]),                     -- S
                                    encode(t2[3], ALL),                     -- E
                                    encode(ALL, t1[3]),                     -- W
                                    encode(t2[2], ALL) },                   -- N
                                  encode(t1[4], t2[4])[1])                  -- C'
                end
            end
        end
    end

    -- apply each transition to an individual triangle, leaving the other unchanged
    local anycell = encode(ALL, ALL)
    for i, t in ipairs(tsets) do
        rt.showprogress("Building rule tree... (pass 2 of 2: ", i, #tsets)
        for s = 0, n_states-1 do
            local t_1 = 1 << s
            if t[1] & t_1 ~= 0 then
                if moore then
                    -- as lower triangle:
                    tree.add_rule({ encode(t[0], t_1),      -- C
                                    encode(t[7], t[2]),     -- S
                                    encode(t[4], ALL),      -- E
                                    encode(t[9], t[3]),     -- W
                                    encode(t[12], ALL),     -- N
                                    encode(t[6], t[5]),     -- SE
                                    encode(ALL, t[8]),      -- SW
                                    anycell,                -- NE
                                    encode(t[10], t[11]) }, -- NW
                                  encode(t[13], t_1)[1])    -- C'
                    -- as upper triangle:
                    tree.add_rule({ encode(t_1, t[0]),      -- C
                                    encode(ALL, t[12]),     -- S
                                    encode(t[3], t[9]),     -- E
                                    encode(ALL, t[4]),      -- W
                                    encode(t[2], t[7]),     -- N
                                    encode(t[11], t[10]),   -- SE
                                    anycell,                -- SW
                                    encode(t[8], ALL),      -- NE
                                    encode(t[5], t[6]) },   -- NW
                                  encode(t_1, t[13])[1])    -- C'
                else
                    -- as lower triangle:
                    tree.add_rule({ encode(t[0], t_1),      -- C
                                    encode(ALL, t[2]),      -- S
                                    anycell,                -- E
                                    encode(ALL, t[3]),      -- W
                                    anycell },              -- N
                                  encode(t[4], t_1)[1])     -- C'
                    -- as upper triangle:
                    tree.add_rule({ encode(t_1, t[0]),      -- C
                                    anycell,                -- S
                                    encode(t[3], ALL),      -- E
                                    anycell,                -- W
                                    encode(t[2], ALL) },    -- N
                                  encode(t_1, t[4])[1])     -- C'
                end
            end
        end
    end

    -- output the rule tree
    g.show("Compressing rule tree and saving to file...")
    tree.write(g.getdir("rules")..rule_name..".tree")
end

--------------------------------------------------------------------------------

function m.TriangularTransitionsToRuleTree_CheckerboardMethod(neighborhood, n_states, transitions, rule_name)

    -- Background state 0 has no checkerboard, we infer it from its neighboring cells.
    local function encode_lower(s)
        return s
    end
    local function encode_upper(s)
        local temp = {}
        for i, se in ipairs(s) do
            if se == 0 then
                temp[i] = 0
            else
                temp[i] = n_states+se-1
            end
        end
        return temp
    end

    local total_states = n_states*2 - 1
    if total_states > 256 then
        g.warn("Number of states exceeds Golly's limit of 256!")
        g.exit()
    end

    local tree = rt.RuleTree(total_states, 4)
    local all = rt.range(total_states)
    for _, t in ipairs(transitions) do
        -- as lower
        tree.add_rule({ encode_lower(t[1]),     -- C
                        encode_upper(t[3]),     -- S
                        encode_upper(t[2]),     -- E
                        encode_upper(t[4]),     -- W
                        all },                  -- N
                      encode_lower(t[5])[1])    -- C'
        -- as upper
        tree.add_rule({ encode_upper(t[1]),     -- C
                        all,                    -- S
                        encode_lower(t[4]),     -- E
                        encode_lower(t[2]),     -- W
                        encode_lower(t[3]) },   -- N
                      encode_upper(t[5])[1])    -- C'
    end

    -- output the rule tree
    g.show("Compressing rule tree and saving to file...")
    tree.write(g.getdir("rules")..rule_name..".tree")
end

--------------------------------------------------------------------------------

function m.MakeTriangularIcons_SplittingMethod(n_states, colors, background_color)
    -- background_color is nil if there is no need to set the color of state 0

    local numicons = n_states*n_states-1
    local extra_icon = background_color and n_states > 2
    local width = 31*numicons
    if extra_icon then width = width + 31 end
    local pixels = rt.CreatePixels(width, 53)

    for i = 1, numicons do
        -- icon i has an upper triangle and a lower triangle
        local upper = colors[i // n_states]
        local lower = colors[i % n_states]

        local function drawicon(size, y)
            local x = (i-1)*31
            for row = 1, size do
                for col = 1, size do
                    if col > row then
                        pixels[y+row][x+col] = upper
                    elseif col < row then
                        pixels[y+row][x+col] = lower
                    end
                end
            end
        end

        drawicon(31, 0)
        drawicon(15, 31)
        drawicon(7, 46)
    end

    if extra_icon then
        -- add extra 'icon' filled with the intended background color
        for row = 1, 53 do
            for col = width-30, width do
                pixels[row][col] = background_color
            end
        end
    end

    return pixels
end

--------------------------------------------------------------------------------

local lower31x31 = {{0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,1,1,1,1,1,1,1,1,1,1,1,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,0,0,0,0},
                    {0,0,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,0,0,0},
                    {0,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,0,0},
                    {0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0,0},
                    {0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,0},
                    {0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0},
                    {1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1},
                    {1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1,1},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0}}
local lower15x15 = {{0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,1,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,1,1,1,0,0,0,0,0,0},
                    {0,0,0,0,0,1,1,1,1,1,0,0,0,0,0},
                    {0,0,0,0,1,1,1,1,1,1,1,0,0,0,0},
                    {0,0,0,1,1,1,1,1,1,1,1,1,0,0,0},
                    {0,0,1,1,1,1,1,1,1,1,1,1,1,0,0},
                    {0,1,1,1,1,1,1,1,1,1,1,1,1,1,0},
                    {1,1,1,1,1,1,1,1,1,1,1,1,1,1,1},
                    {1,1,1,1,1,1,1,1,1,1,1,1,1,1,1},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0},
                    {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0}}
local lower7x7 = {{0,0,0,0,0,0,0},
                  {0,0,0,0,0,0,0},
                  {0,0,0,1,0,0,0},
                  {0,0,1,1,1,0,0},
                  {0,1,1,1,1,1,0},
                  {1,1,1,1,1,1,1},
                  {0,0,0,0,0,0,0}}

--------------------------------------------------------------------------------

function m.MakeTriangularIcons_CheckerboardMethod(n_states, colors, background_color)
    -- background_color is nil if there is no need to set the color of state 0

    local width = 31*(n_states*2-1)
    if background_color and n_states > 2 then width = width + 31 end
    local pixels = rt.CreatePixels(width, 53)

    local bg_color = {0,0,0}
    for i = 1, n_states-1 do
        local fg_color = colors[i]
        local xlower = 31*(i-1)
        local xupper = 31*(n_states+i-2)

        local function drawicon(bitmap, size, y, flip)
            for row = 1, size do
                for col = 1, size do
                    -- draw lower triangle icon
                    if bitmap[row][col] == 1 then
                        pixels[y+row][xlower+col] = fg_color
                    else
                        pixels[y+row][xlower+col] = bg_color
                    end
                    -- draw upper triangle icon by flipping the lower triangle
                    -- (if fliprow is < 1 then we need to wrap to the last row)
                    local fliprow = flip-row
                    if fliprow < 1 then fliprow = fliprow + size end
                    if bitmap[fliprow][col] == 1 then
                        pixels[y+row][xupper+col] = fg_color
                    else
                        pixels[y+row][xupper+col] = bg_color
                    end
                end
            end
        end

        drawicon(lower31x31, 31, 0, 30)
        drawicon(lower15x15, 15, 31, 15)
        drawicon(lower7x7, 7, 46, 8)
    end

    return pixels
end

--------------------------------------------------------------------------------

-- Golly's default random colors (but with black for state 0)
local random_colors = { [0] =
    {0,0,0}, {0,255,127}, {127,0,255}, {148,148,148}, {128,255,0}, {255,0,128},
    {0,128,255}, {1,159,0}, {159,0,1}, {255,254,96}, {0,1,159}, {96,255,254},
    {254,96,255}, {126,125,21}, {21,126,125}, {125,21,126}, {255,116,116}, {116,255,116},
    {116,116,255}, {228,227,0}, {28,255,27}, {255,27,28}, {0,228,227}, {227,0,228},
    {27,28,255}, {59,59,59}, {234,195,176}, {175,196,255}, {171,194,68}, {194,68,171},
    {68,171,194}, {72,184,71}, {184,71,72}, {71,72,184}, {169,255,188}, {252,179,63},
    {63,252,179}, {179,63,252}, {80,9,0}, {0,80,9}, {9,0,80}, {255,175,250},
    {199,134,213}, {115,100,95}, {188,163,0}, {0,188,163}, {163,0,188}, {203,73,0},
    {0,203,73}, {73,0,203}, {94,189,0}, {189,0,94} }

--------------------------------------------------------------------------------

function m.EmulateTriangular(neighborhood, n_states, transitions, input_filename)
    -- Emulate a triangularVonNeumann or triangularMoore neighborhood rule table with a rule tree.
    local dir, input_rulename = rt.splitpath(input_filename)

    -- read input_rulename.colors file if it exists
    local background_color = nil
    local colors = {[0] = {0,0,0}}      -- background is black
    local colorsdata = rt.readfile(dir..input_rulename..".colors")
    if colorsdata then
        for line in rt.lines(colorsdata) do
            local s, R, G, B = line:match("^color[%s=]+(%d+)[%s=]+(%d+)[%s=]+(%d+)[%s=]+(%d+)")
            if s then
                local rgb = {tonumber(R),tonumber(G),tonumber(B)}
                if tonumber(s) == 0 then
                    background_color = rgb
                else
                    colors[tonumber(s)] = rgb
                end
            end
        end
        -- (we don't support gradients in .colors)
    end
    -- use Golly's default random colors for any missing states
    for s = 1, n_states-1 do
        if colors[s] == nil then colors[s] = random_colors[(s-1) % #random_colors + 1] end
    end

    local rule_name = input_rulename.."_emulated"
    -- (we use a special suffix to avoid picking up any existing .colors or .icons)

    -- make a rule tree and some icons
    local pixels, total_states
    if n_states <= 16 then
        m.TriangularTransitionsToRuleTree_SplittingMethod(neighborhood, n_states, transitions, rule_name)
        pixels = m.MakeTriangularIcons_SplittingMethod(n_states, colors, background_color)
        total_states = n_states * n_states
    elseif neighborhood == "triangularVonNeumann" and n_states <= 128 then
        m.TriangularTransitionsToRuleTree_CheckerboardMethod(neighborhood, n_states, transitions, rule_name)
        pixels = m.MakeTriangularIcons_CheckerboardMethod(n_states, colors, background_color)
        total_states = n_states * 2 - 1
    else
        g.warn("Only support triangularMoore with 16 states or fewer, and triangularVonNeumann\n"..
               "with 128 states or fewer.")
        g.exit()
    end

    if n_states == 2 then
        -- the icons we wrote are monochrome, so we need a .colors file to avoid
        -- them all having different colors or similar from Golly's preferences
        local t = {}
        if background_color then
            t[#t+1] = "color = 0 "..table.concat(background_color, " ").."\n"
        end
        for i = 1, total_states-1 do
            t[#t+1] = "color = "..i.." "..table.concat(colors[1], " ").."\n"
        end
        rt.writefile(g.getdir("rules")..rule_name..".colors", table.concat(t))
    end

    -- use rule_name.tree and rule_name.colors and icon info to create rule_name.rule
    rt.ConvertTreeToRule(rule_name, total_states, pixels)
    return rule_name
end

--------------------------------------------------------------------------------

return m
