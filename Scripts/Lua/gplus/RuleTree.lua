-- This module is loaded if a script calls require "gplus.RuleTree".
-- (It emulates glife's RuleTree.py.)
--
-- Only the neighborhoods supported by RuleLoader's @TREE section are supported:
-- a) vonNeumann: 4 neighbors: C,S,E,W,N
-- b) Moore: 8 neighbors: C,S,E,W,N,SE,SW,NE,NW
--
-- This file contains two ways of building rule trees:
--
-- 1) RuleTree usage example:
--
--    local rt = require "gplus.RuleTree"
--    local tree = rt.RuleTree(14, 4)     -- 14 states, 4 neighbors = von Neumann neighborhood
--    tree.add_rule({{1},{1,2,3},{3},{0,1},{2}}, 7)       -- inputs: {C,S,E,W,N}, output
--    tree.write("Test.tree")
--
-- 2) MakeRuleTreeFromTransitionFunction usage example:
--
--    rt.MakeRuleTreeFromTransitionFunction(2, 4,
--        function (a) return (a[1]+a[2]+a[3]) % 2 end, "Parity.tree")

local g = golly()

local concat = table.concat

local m = {}

--------------------------------------------------------------------------------

function m.range(n)
    -- return an array with the integers from 0 to n-1
    -- (emulates Python's range function)
    local a = {}
    for i = 1, n do a[i] = i-1 end
    return a
end

--------------------------------------------------------------------------------

function m.splitpath(path)
    -- split given path into the directory (including any final separator)
    -- and the file name without its extension
    local dir, name = path:match("^(.*[/\\])([^/\\]*)$")
    if dir == nil then
        dir = ""
        name = path
    end
    return dir, name:match("^(.+)%.[^%.]*$") or name
end

--------------------------------------------------------------------------------

function m.fileexists(path)
    local f = io.open(path, "r")
    if f then f:close() end
    return f ~= nil
end

--------------------------------------------------------------------------------

function m.readfile(path)
    -- return entire contents of given text file with all line endings converted
    -- to LF, or return nil if the file can't be opened
    local f = io.open(path, "rb")
    if f == nil then return nil end
    local data = f:read("a")
    f:close()
    return (data:gsub("\r\n", "\n"):gsub("\r", "\n"))
end

--------------------------------------------------------------------------------

function m.writefile(path, data)
    -- create (or replace) a file containing the given string
    local f, err = io.open(path, "w")
    if f == nil then g.exit("Failed to create file: "..err) end
    f:write(data)
    f:close()
end

--------------------------------------------------------------------------------

function m.lines(data)
    -- iterate over all the lines in given string (without the final LF)
    if #data > 0 and data:sub(-1) ~= "\n" then data = data.."\n" end
    return data:gmatch("([^\n]*)\n")
end

--------------------------------------------------------------------------------

local function write_tree(filename, numstates, numneighbors, seq, numnodes)
    -- each node in seq is already a string like "1 0 0 1"
    local header = "num_states="..numstates.."\n"..
                   "num_neighbors="..numneighbors.."\n"..
                   "num_nodes="..numnodes.."\n"
    m.writefile(filename, header..concat(seq, "\n", 0, numnodes-1).."\n")
end

--------------------------------------------------------------------------------

function m.RuleTree(numstates, numneighbors)
    -- Return a table with add_rule and write functions (see the example above).
    -- Where rules overlap it is the first one added that is used.
    -- For vonNeumann neighborhood, inputs are: C,S,E,W,N
    -- For Moore neighborhood, inputs are: C,S,E,W,N,SE,SW,NE,NW

    local self = {}

    local numparams = numneighbors + 1
    local world = {}        -- maps node strings to node indices (for speedy access by value)
    local seq = {}          -- same nodes but stored as arrays (for access by index)
    local seqstr = {}       -- same nodes but stored as strings (for use in write)
    -- each node array is { depth, index0, index1, ... } where each index is
    -- an index into seq (note that seq indices start from 0)

    local nodeseq = 0
    local curndd = -1
    local cache = {}
    local shrinksize = 100

    local function getnode(node)
        local s = concat(node, " ")
        local i = world[s]
        if i == nil then
            i = nodeseq
            nodeseq = nodeseq + 1
            seq[i] = node
            seqstr[i] = s
            world[s] = i
        end
        return i
    end

    for i = 1, numparams do
        local node = {i}
        for j = 1, numstates do node[j+1] = curndd end
        curndd = getnode(node)
    end

    local function add(insets, output, nddr, at)
        if at == 0 then
            -- this is a leaf node
            if nddr < 0 then
                return output   -- return the output of the transition
            else
                return nddr     -- already set by an earlier rule
            end
        end
        if cache[nddr] then return cache[nddr] end
        -- replace the node entry at each input with the index of the node from
        -- a recursive call to the next level down
        local oldnode = seq[nddr]
        local inset = insets[at]
        local node = {at}
        for i = 1, numstates do
            if inset[i-1] then
                node[i+1] = add(insets, output, oldnode[i+1], at-1)
            else
                node[i+1] = oldnode[i+1]
            end
        end
        local r = getnode(node)
        cache[nddr] = r
        return r
    end

    local function recreate(oseq, nddr, lev)
        if lev == 0 then return nddr end
        if cache[nddr] then return cache[nddr] end
        -- each node entry is the node index retrieved from a recursive call to
        -- the next level down
        local oldnode = oseq[nddr]
        local node = {lev}
        for i = 1, numstates do
            node[i+1] = recreate(oseq, oldnode[i+1], lev-1)
        end
        local r = getnode(node)
        cache[nddr] = r
        return r
    end

    local function shrink()
        local oseq = seq
        world = {}
        seq = {}
        seqstr = {}
        cache = {}
        nodeseq = 0
        curndd = recreate(oseq, curndd, numparams)
        shrinksize = nodeseq * 2
    end

    local function setdefaults(nddr, off, at)
        if at == 0 then
            if nddr < 0 then
                return off
            else
                return nddr
            end
        end
        if cache[nddr] then return cache[nddr] end
        local oldnode = seq[nddr]
        local node = {at}
        for i = 1, numstates do
            node[i+1] = setdefaults(oldnode[i+1], i-1, at-1)
        end
        local r = getnode(node)
        cache[nddr] = r
        return r
    end

    function self.add_rule(inputs, output)
        -- inputs is an array of numparams arrays, each containing cell states
        local insets = {}
        for i = 1, numparams do
            local inset = {}
            for _, state in ipairs(inputs[i]) do inset[state] = true end
            insets[i] = inset
        end
        cache = {}
        curndd = add(insets, output, curndd, numparams)
        if nodeseq > shrinksize then shrink() end
    end

    function self.write(filename)
        cache = {}
        curndd = setdefaults(curndd, -1, numparams)
        shrink()
        write_tree(filename, numstates, numneighbors, seqstr, nodeseq)
    end

    return self
end

--------------------------------------------------------------------------------

function m.MakeRuleTreeFromTransitionFunction(numstates, numneighbors, f, filename)
    -- Create a .tree file by calling the given function with every possible
    -- combination of inputs.  The function is passed an array of cell states.
    -- For vonNeumann neighborhood, a[1] to a[5] are N,W,E,S,C.
    -- For Moore neighborhood, a[1] to a[9] are NW,NE,SW,SE,N,W,E,S,C.

    local numparams = numneighbors + 1
    local world = {}
    local seqstr = {}
    local nodeseq = 0
    local params = {}

    local function recur(at)
        if at == 0 then
            local state = math.tointeger(f(params))
            if state == nil or state < 0 or state >= numstates then
                error("transition function must return an integer from 0 to "..(numstates-1), 0)
            end
            return state
        end
        local node = {at}
        for i = 1, numstates do
            params[numparams-at+1] = i-1
            node[i+1] = recur(at-1)
        end
        local s = concat(node, " ")
        local r = world[s]
        if r == nil then
            r = nodeseq
            nodeseq = nodeseq + 1
            seqstr[r] = s
            world[s] = r
        end
        return r
    end

    recur(numparams)
    write_tree(filename, numstates, numneighbors, seqstr, nodeseq)
end

--------------------------------------------------------------------------------

function m.ReplaceTreeSection(rulepath, newtree)
    -- replace @TREE section in existing .rule file with new tree data
    local olddata = m.readfile(rulepath)
    if olddata == nil then
        g.exit("Failed to open existing .rule file: "..rulepath)
    end

    local t = {}
    local skiplines = false
    for line in m.lines(olddata) do
        if line:find("^@TREE") then
            t[#t+1] = "@TREE\n\n"
            t[#t+1] = newtree
            skiplines = true
        elseif skiplines and line:find("^@") then
            t[#t+1] = "\n"
            skiplines = false
        end
        if not skiplines then
            t[#t+1] = line
            t[#t+1] = "\n"
        end
    end

    m.writefile(rulepath, concat(t))
end

--------------------------------------------------------------------------------

local function rgbkey(rgb)
    -- return a unique integer for the given {r,g,b} array
    return (rgb[1] << 16) | (rgb[2] << 8) | rgb[3]
end

--------------------------------------------------------------------------------

function m.GetColors(icon_pixels, wd, ht)
    -- return an array with the different {r,g,b} colors used in icon_pixels
    -- and a flag that is true if any color isn't a shade of gray
    local colors = {}
    local found = {}
    local multi_colored = false
    for row = 1, ht do
        for col = 1, wd do
            local rgb = icon_pixels[row][col]
            local key = rgbkey(rgb)
            if not found[key] then
                found[key] = true
                colors[#colors+1] = rgb
                if rgb[1] ~= rgb[2] or rgb[2] ~= rgb[3] then
                    multi_colored = true    -- not grayscale
                end
            end
        end
    end
    return colors, multi_colored
end

--------------------------------------------------------------------------------

function m.xpmkey(n, charsperpixel)
    -- return the character(s) used in XPM data for the nth color (n starts from 0)
    local cindex = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
    if charsperpixel == 1 then
        return cindex:sub(n+1, n+1)
    else
        -- AABA..PA, ABBB..PB, ... , APBP..PP
        local lo = n % 16 + 1
        local hi = n // 16 + 1
        return cindex:sub(lo, lo)..cindex:sub(hi, hi)
    end
end

--------------------------------------------------------------------------------

function m.CreateXPMIcons(colors, icon_pixels, iconsize, yoffset, xoffset, numicons)
    -- return a string with the XPM data for given icon size
    local numcolors = #colors
    local charsperpixel = 1
    if numcolors > 26 then charsperpixel = 2 end

    local t = {}
    t[#t+1] = "\nXPM\n"
    t[#t+1] = "/* width height num_colors chars_per_pixel */\n"
    t[#t+1] = '"'..iconsize.." "..(iconsize*numicons).." "..numcolors.." "..charsperpixel..'"\n'

    t[#t+1] = "/* colors */\n"
    local pixelkey = {}
    for i, rgb in ipairs(colors) do
        local key
        if rgbkey(rgb) == 0 then
            -- nicer to show . or .. for black pixels
            key = string.rep(".", charsperpixel)
        else
            key = m.xpmkey(i-1, charsperpixel)
        end
        pixelkey[rgbkey(rgb)] = key
        t[#t+1] = string.format('"%s c #%02X%02X%02X"\n', key, rgb[1], rgb[2], rgb[3])
    end

    for i = 0, numicons-1 do
        t[#t+1] = "/* icon for state "..(i+1).." */\n"
        for row = 1, iconsize do
            t[#t+1] = '"'
            for col = 1, iconsize do
                t[#t+1] = pixelkey[ rgbkey(icon_pixels[row + yoffset][col + xoffset*i]) ]
            end
            t[#t+1] = '"\n'
        end
    end

    return concat(t)
end

--------------------------------------------------------------------------------

function m.CreatePixels(wd, ht)
    -- return a 2D array of black pixels (use pixels[row][col] = {r,g,b} to change
    -- a pixel, where row is from 1 to ht and col is from 1 to wd)
    local black = {0,0,0}
    local pixels = {}
    for row = 1, ht do
        local t = {}
        for col = 1, wd do t[col] = black end
        pixels[row] = t
    end
    return pixels
end

--------------------------------------------------------------------------------

function m.ConvertTreeToRule(rule_name, total_states, icon_pixels)
    --[[
    Convert rule_name.tree to rule_name.rule and delete the .tree file.

    If rule_name.colors exists then use it to create an @COLORS section
    and delete the .colors file.

    If icon_pixels is supplied (and not empty) then add an @ICONS section.
    Format of icon_pixels (in this example there are 4 icons at each size):

    ---------------------------------------------------------
    |             |             |             |             |
    |             |             |             |             |
    |    31x31    |    31x31    |    31x31    |    31x31    |
    |             |             |             |             |
    |             |             |             |             |
    ---------------------------------------------------------
    |       |.....|       |.....|       |.....|       |.....|
    | 15x15 |.....| 15x15 |.....| 15x15 |.....| 15x15 |.....|
    |       |.....|       |.....|       |.....|       |.....|
    ---------------------------------------------------------
    |7x7|.........|7x7|.........|7x7|.........|7x7|.........|
    ---------------------------------------------------------

    The top layer of 31x31 icons is optional -- if not supplied (ie. the
    height is 22) then there are no gaps between the 15x15 icons.
    --]]
    icon_pixels = icon_pixels or {}
    local rulepath = g.getdir("rules")..rule_name..".rule"
    local treepath = g.getdir("rules")..rule_name..".tree"
    local colorspath = g.getdir("rules")..rule_name..".colors"

    -- get contents of .tree file
    local treedata = m.readfile(treepath)
    if treedata == nil then
        g.exit("Failed to open .tree file: "..treepath)
    end

    -- if the .rule file already exists then only replace the @TREE section
    -- so we don't clobber any other info added by the user
    if m.fileexists(rulepath) then
        m.ReplaceTreeSection(rulepath, treedata)
        os.remove(treepath)
        if m.fileexists(colorspath) then os.remove(colorspath) end
        return
    end

    -- build the contents of a new .rule file
    local t = {}
    t[#t+1] = "@RULE "..rule_name.."\n\n"
    t[#t+1] = "@TREE\n\n"
    t[#t+1] = treedata

    -- if .colors file exists then append @COLORS section
    local colorsdata = m.readfile(colorspath)
    if colorsdata then
        t[#t+1] = "\n@COLORS\n\n"
        for line in m.lines(colorsdata) do
            if line:find("^color") or line:find("^gradient") then
                -- strip off everything before 1st digit
                t[#t+1] = line:gsub("^[colorgadient= \t]+", "").."\n"
            else
                t[#t+1] = line.."\n"
            end
        end
    end

    -- if icon pixels are supplied then append @ICONS section
    if #icon_pixels > 0 then
        local wd = #icon_pixels[1]
        local ht = #icon_pixels
        local iconsize = 15                     -- size of icons in top row
        if ht > 22 then iconsize = 31 end       -- 31x31 icons are present
        local numicons = wd // iconsize

        -- get colors used in all icons (we assume each icon size uses the same set of colors)
        local colors, multi_colored = m.GetColors(icon_pixels, wd, ht)
        if #colors > 256 then
            g.warn("Icons use more than 256 colors!")
        else
            if multi_colored then
                -- create @COLORS section using color info in icon_pixels (not grayscale)
                t[#t+1] = "\n@COLORS\n\n"
                if numicons >= total_states then
                    -- extra icon is present so use top right pixel to set the color of state 0
                    t[#t+1] = "0 "..concat(icon_pixels[1][wd], " ").."\n"
                    numicons = numicons - 1
                end
                -- set colors for each live state to the average of the non-black pixels
                -- in each icon on top row (note we've skipped the extra icon detected above)
                for i = 0, numicons-1 do
                    local nbcount = 0
                    local totalR = 0
                    local totalG = 0
                    local totalB = 0
                    for row = 1, iconsize do
                        for col = 1, iconsize do
                            local rgb = icon_pixels[row][col + i*iconsize]
                            if rgbkey(rgb) > 0 then
                                nbcount = nbcount + 1
                                totalR = totalR + rgb[1]
                                totalG = totalG + rgb[2]
                                totalB = totalB + rgb[3]
                            end
                        end
                    end
                    if nbcount > 0 then
                        t[#t+1] = (i+1).." "..(totalR // nbcount).." "
                                            ..(totalG // nbcount).." "
                                            ..(totalB // nbcount).."\n"
                    else
                        -- avoid div by zero
                        t[#t+1] = (i+1).." 0 0 0\n"
                    end
                end
            end

            -- create @ICONS section using {r,g,b} arrays in icon_pixels[row][col]
            t[#t+1] = "\n@ICONS\n"
            if ht > 22 then
                -- top row of icons is 31x31
                t[#t+1] = m.CreateXPMIcons(colors, icon_pixels, 31,  0, 31, numicons)
                t[#t+1] = m.CreateXPMIcons(colors, icon_pixels, 15, 31, 31, numicons)
                t[#t+1] = m.CreateXPMIcons(colors, icon_pixels,  7, 46, 31, numicons)
            else
                -- top row of icons is 15x15
                t[#t+1] = m.CreateXPMIcons(colors, icon_pixels, 15,  0, 15, numicons)
                t[#t+1] = m.CreateXPMIcons(colors, icon_pixels,  7, 15, 15, numicons)
            end
        end
    end

    -- create the .rule file, then delete the files it replaces
    m.writefile(rulepath, concat(t))
    os.remove(treepath)
    if colorsdata then os.remove(colorspath) end
end

--------------------------------------------------------------------------------

function m.showprogress(prefix, i, total)
    -- show percentage in status bar, but only when it changes
    local percent = 100*(i-1) // total
    if i == 1 or percent ~= 100*(i-2) // total then
        g.show(prefix..percent.."%)")
    end
end

--------------------------------------------------------------------------------

function m.ConvertRuleTableTransitionsToRuleTree(neighborhood, n_states, transitions, input_filename)
    -- Convert a set of vonNeumann or Moore transitions directly to a rule tree.
    local _, rule_name = m.splitpath(input_filename)
    local remap = {
        vonNeumann = {1,4,3,5,2},       -- C,N,E,S,W -> C,S,E,W,N
        Moore = {1,6,4,8,2,5,7,3,9},    -- C,N,NE,E,SE,S,SW,W,NW -> C,S,E,W,N,SE,SW,NE,NW
    }
    remap = remap[neighborhood]
    local tree = m.RuleTree(n_states, #remap-1)
    for i, t in ipairs(transitions) do
        m.showprogress("Building rule tree... (", i, #transitions)
        local inputs = {}
        for j, k in ipairs(remap) do inputs[j] = t[k] end
        tree.add_rule(inputs, t[#t][1])
    end
    tree.write(g.getdir("rules")..rule_name..".tree")
    -- use rule_name.tree to create rule_name.rule (no icons)
    m.ConvertTreeToRule(rule_name, n_states, {})
    return rule_name
end

--------------------------------------------------------------------------------

return m
