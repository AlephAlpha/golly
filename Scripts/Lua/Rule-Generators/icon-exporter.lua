-- Extract icon images in current layer (created by icon-importer.lua)
-- and either create or update the appropriate .rule file.
-- Author: Andrew Trevorrow (andrew@trevorrow.com), Feb 2013.

local g = golly()
local rt = require "gplus.RuleTree"
local builtin_icons = require "gplus.BuiltinIcons"

local allcolors = g.getcolors()

local function statergb(state)
    -- return color of given state as an integer
    local i = state*4 + 1
    return (allcolors[i+1] << 16) | (allcolors[i+2] << 8) | allcolors[i+3]
end

local deadrgb = statergb(0)

local iconcolors = {}       -- array of colors used in all icons (as integers)
local colorindex = {}       -- maps each color to its index in iconcolors

-- this flag becomes true only if an icon uses a non-gray color (ignoring deadrgb)
local multi_color_icons = false     -- grayscale

--------------------------------------------------------------------------------

local function int_to_rgb(i)
    return i >> 16, (i >> 8) & 255, i & 255
end

--------------------------------------------------------------------------------

-- the top row has 31x31 icons, then 15x15 icons, then 7x7 icons
local ypos = { [31]=0, [15]=32, [7]=48 }

--------------------------------------------------------------------------------

local function extract_icons(iconsize)
    -- do 1st pass to determine the colors used and the number of icons
    local y = ypos[iconsize]
    local numicons = 0
    while true do
        local blank = true
        local x = numicons*32
        for row = 0, iconsize-1 do
            for col = 0, iconsize-1 do
                local state = g.getcell(x+col, y+row)
                local rgb = statergb(state)
                if not colorindex[rgb] then
                    iconcolors[#iconcolors+1] = rgb
                    colorindex[rgb] = #iconcolors
                    if rgb ~= deadrgb then
                        local R, G, B = int_to_rgb(rgb)
                        if R ~= G or G ~= B then multi_color_icons = true end
                    end
                end
                if state > 0 then blank = false end
            end
        end
        if blank then break end
        numicons = numicons + 1
    end

    if numicons == 0 then return "" end

    -- build string of lines suitable for @ICONS section
    local charsperpixel = 1
    local numcolors = #iconcolors
    if numcolors > 26 then charsperpixel = 2 end
    local background = string.rep(".", charsperpixel)

    local t = {}
    t[#t+1] = "\nXPM\n"
    t[#t+1] = "/* width height num_colors chars_per_pixel */\n"
    t[#t+1] = '"'..iconsize.." "..(iconsize*numicons).." "..numcolors.." "..charsperpixel..'"\n'

    t[#t+1] = "/* colors */\n"
    local xpmkeys = {}
    for i, rgb in ipairs(iconcolors) do
        local hexcolor = string.format("#%06X", rgb)
        if rgb == deadrgb then
            -- use . or .. for background color
            xpmkeys[rgb] = background
            if not multi_color_icons then
                -- grayscale icons so specify black as the background color
                hexcolor = "#000000"
            end
        else
            xpmkeys[rgb] = rt.xpmkey(i-1, charsperpixel)
        end
        t[#t+1] = '"'..xpmkeys[rgb].." c "..hexcolor..'"\n'
    end

    for i = 0, numicons-1 do
        t[#t+1] = "/* icon for state "..(i+1).." */\n"
        local x = i*32
        for row = 0, iconsize-1 do
            t[#t+1] = '"'
            for col = 0, iconsize-1 do
                t[#t+1] = xpmkeys[ statergb(g.getcell(x+col, y+row)) ]
            end
            t[#t+1] = '"\n'
        end
    end

    return table.concat(t)
end

--------------------------------------------------------------------------------

local function create_average_colors()
    -- return a @COLORS section where the color of each live state is the average
    -- of the non-background pixels in the largest version of its icon
    local t = {}
    t[#t+1] = "@COLORS\n\n"
    t[#t+1] = string.format("0 %d %d %d\n", int_to_rgb(deadrgb))

    for _, iconsize in ipairs({31, 15, 7}) do
        local y = ypos[iconsize]
        local state = 0
        while true do
            local x = state*32
            local blank = true
            local nbcount = 0
            local totalR = 0
            local totalG = 0
            local totalB = 0
            for row = 0, iconsize-1 do
                for col = 0, iconsize-1 do
                    local s = g.getcell(x+col, y+row)
                    if s > 0 then blank = false end
                    local rgb = statergb(s)
                    if rgb ~= deadrgb then
                        local R, G, B = int_to_rgb(rgb)
                        nbcount = nbcount + 1
                        totalR = totalR + R
                        totalG = totalG + G
                        totalB = totalB + B
                    end
                end
            end
            if blank then break end
            state = state + 1
            if nbcount == 0 then nbcount = 1 end    -- avoid div by zero
            t[#t+1] = string.format("%d %d %d %d\n", state,
                                    totalR//nbcount, totalG//nbcount, totalB//nbcount)
        end
        if state > 0 then break end
    end

    t[#t+1] = "\n"
    return table.concat(t)
end

--------------------------------------------------------------------------------

local function get_color_section(rulepath)
    local t = {}
    local copylines = false
    for line in rt.lines(rt.readfile(rulepath)) do
        if line:find("^@COLORS") then
            copylines = true
        elseif copylines and line:find("^@") then
            break
        end
        if copylines then t[#t+1] = line.."\n" end
    end
    return table.concat(t)
end

--------------------------------------------------------------------------------

local function export_icons(iconsection, rulename)
    if multi_color_icons then
        -- prepend a new @COLORS section with the average colors in each icon
        iconsection = create_average_colors()..iconsection
    end

    -- replace any illegal filename chars with underscores
    local filename = rulename:gsub("[/\\]", "_")

    -- we will only create/update a .rule file in the user's rules folder
    -- (ie. we don't modify the supplied Rules folder)
    local rulepath = g.getdir("rules")..filename..".rule"
    local olddata = rt.readfile(rulepath)
    local t = {}
    if olddata then
        -- .rule file already exists so replace or add @ICONS section
        local wroteicons = false
        local skiplines = false
        for line in rt.lines(olddata) do
            if line:find("^@ICONS") then
                -- replace the existing @ICONS section
                -- (Golly only uses the 1st one so any others can be removed)
                if not wroteicons then t[#t+1] = iconsection end
                wroteicons = true
                skiplines = true
            elseif line:find("^@COLORS") and multi_color_icons then
                -- skip the existing @COLORS section
                -- (iconsection contains a new @COLORS section)
                skiplines = true
            elseif skiplines and line:find("^@") then
                if wroteicons then t[#t+1] = "\n" end
                skiplines = false
            end
            if not skiplines then t[#t+1] = line.."\n" end
        end

        if not wroteicons then
            -- .rule file had no @ICONS section
            t[#t+1] = "\n"
            t[#t+1] = iconsection
        end
    else
        -- .rule file doesn't exist so create it
        t[#t+1] = "@RULE "..filename.."\n\n"

        if not multi_color_icons then
            -- grayscale icons, so check if Rules/filename.rule exists
            -- and if so copy any existing @COLORS section
            local suppliedrule = g.getdir("app").."Rules/"..filename..".rule"
            if rt.fileexists(suppliedrule) then
                t[#t+1] = get_color_section(suppliedrule)
            end
        end

        t[#t+1] = iconsection
    end
    rt.writefile(rulepath, table.concat(t))

    -- create another layer for displaying the new icons
    if g.numlayers() < g.maxlayers() then
        g.addlayer()
        g.new("icon test")
        g.setrule(rulename)
        for i = 0, g.numstates()-2 do
            g.setcell(i, 0, i+1)
        end
        g.fit()
        g.setoption("showicons", 1)
        g.update()
    end

    if olddata then
        g.note("Updated the icon data in "..rulepath)
    else
        g.note("Created "..rulepath)
    end
end

--------------------------------------------------------------------------------

-- WARNING: changing this prefix will require same change in icon-importer.lua
-- (and in the .py versions)
local layerprefix = "imported icons for "

-- check that the current layer was created by icon-importer.lua
local layername = g.getname()
if layername:sub(1,#layerprefix) ~= layerprefix then
    g.exit("The current layer wasn't created by icon-importer.lua.")
end

-- get the original rule
local rulename = layername:sub(#layerprefix+1)

local icondata = extract_icons(31)
icondata = icondata..extract_icons(15)
icondata = icondata..extract_icons(7)

if #icondata == 0 then
    g.exit("There are no icon images to export.")
end

if not multi_color_icons then
    -- check if the icon data matches Golly's built-in grayscale icons
    for _, shape in ipairs({"circles", "diamonds", "hexagons", "triangles"}) do
        if icondata == builtin_icons[shape] then
            icondata = "\n"..shape.."\n"
            break
        end
    end
end

export_icons("@ICONS\n"..icondata, rulename)
