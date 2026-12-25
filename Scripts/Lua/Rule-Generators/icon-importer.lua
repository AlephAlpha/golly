-- Import any icons for the current rule so the user can edit them
-- and when finished run icon-exporter.lua.
-- Author: Andrew Trevorrow (andrew@trevorrow.com), Feb 2013.

local g = golly()
local gp = require "gplus"
local gpt = require "gplus.text"
local rt = require "gplus.RuleTree"
local builtin_icons = require "gplus.BuiltinIcons"

-- the following tables have info for each icon size; if icons exist then the fields are
-- width, height, chars_per_pixel, colordict (maps keys to colors) and rows (array of strings)
local iconinfo31 = nil      -- info for 31x31 icons
local iconinfo15 = nil      -- info for 15x15 icons
local iconinfo7 = nil       -- info for 7x7 icons

-- note that all colors are stored as integers (see rgb_to_int)
local iconcolors = {}       -- array of colors used in ALL icon sizes
local colorstate = {}       -- table for mapping colors to cell states

--------------------------------------------------------------------------------

local function rgb_to_int(R, G, B)
    return (R << 16) | (G << 8) | B
end

--------------------------------------------------------------------------------

local function int_to_rgb(i)
    return i >> 16, (i >> 8) & 255, i & 255
end

--------------------------------------------------------------------------------

local function parse_hex(hexstr)
    -- parse a string like "FF00EE" or "FFFF0000EEEE"
    local R, G, B = 0, 0, 0
    if #hexstr == 6 then
        R = tonumber(hexstr:sub(1,2),16)
        G = tonumber(hexstr:sub(3,4),16)
        B = tonumber(hexstr:sub(5,6),16)
    elseif #hexstr == 12 then
        -- only use upper 2 hex digits
        R = tonumber(hexstr:sub(1,2),16)
        G = tonumber(hexstr:sub(5,6),16)
        B = tonumber(hexstr:sub(9,10),16)
    else
        g.warn("Unexpected hex string: "..hexstr)
    end
    return rgb_to_int(R, G, B)
end

--------------------------------------------------------------------------------

local function parse_icons(data, foundicons)
    -- WARNING: The code below must agree with how Golly looks for icon info
    -- (see LoadRuleInfo and ParseIcons in wxlayer.cpp).  In particular, if
    -- there are multiple @ICONS sections then only the 1st one is used.

    local xpmcount = 0
    local num_colors = 0
    local info = {}
    local seen = {}
    iconcolors = {}

    for fullline in rt.lines(data) do
        local line = fullline       -- (Lua 5.5 doesn't allow loop variables to be changed)
        if foundicons and line:find("^@") then
            -- start of another section (possibly another @ICONS section)
            break
        end
        if line == "@ICONS" then
            foundicons = true
        elseif foundicons and line == "XPM" then
            xpmcount = 1
            info = { colordict={}, rows={} }
        elseif foundicons and (line == "circles" or line == "diamonds" or
                               line == "hexagons" or line == "triangles") then
            parse_icons(builtin_icons[line], true)      -- resets iconcolors
            seen = {}
            -- don't break (agrees with Golly)
        elseif xpmcount > 0 and line:find('^"') then
            -- extract the stuff inside double quotes, ignoring anything after 2nd one
            line = line:match('^"+([^"]*)')
            if xpmcount == 1 then
                -- parse "width height num_colors chars_per_pixel"
                local w, h, n, c = line:match("(%d+)%s+(%d+)%s+(%d+)%s+(%d+)")
                if w == nil then g.exit("Bad header in icon data: "..line) end
                info.width = tonumber(w)
                info.height = tonumber(h)
                info.chars_per_pixel = tonumber(c)
                num_colors = tonumber(n)

            elseif xpmcount <= 1 + num_colors then
                -- parse color index line like "A c #FFFFFF" or "AB c #FF009900BB00"
                local key, hexrgb = line:match("^%s*(%S+)%s+%S+%s+#*(%x+)")
                if key == nil then g.exit("Bad color in icon data: "..line) end
                local rgb = parse_hex(hexrgb)
                if not seen[rgb] then
                    seen[rgb] = true
                    iconcolors[#iconcolors+1] = rgb
                end
                info.colordict[key] = rgb

            elseif xpmcount <= 1 + num_colors + info.height then
                -- simply append pixel data in line like "......AAA......"
                info.rows[#info.rows+1] = line
            end

            if xpmcount == 1 + num_colors + info.height then
                if info.width == 31 then iconinfo31 = info end
                if info.width == 15 then iconinfo15 = info end
                if info.width == 7  then iconinfo7 = info end
                xpmcount = 0    -- skip any extra lines
            else
                xpmcount = xpmcount + 1
            end
        end
    end
end

--------------------------------------------------------------------------------

local function find_rule_file(filename)
    -- look for given .rule file in the user's rules folder and then in the
    -- supplied Rules folder (return nil if not found)
    local rulepath = g.getdir("rules")..filename
    if rt.fileexists(rulepath) then return rulepath end
    rulepath = g.getdir("app").."Rules/"..filename
    if rt.fileexists(rulepath) then return rulepath end
    return nil
end

--------------------------------------------------------------------------------

local function import_icons(rulename)
    -- replace any illegal filename chars with underscores
    rulename = rulename:gsub("[/\\]", "_")

    local rulepath = find_rule_file(rulename..".rule")
    if rulepath then
        -- readfile handles LF, CR, or CR+LF
        parse_icons(rt.readfile(rulepath), false)
    end
end

--------------------------------------------------------------------------------

local function check_for_shared_rule(rulename)
    -- rulename has at least one hyphen so get all chars before the last hyphen
    local prefix = rulename:match("^(.*)%-")

    -- replace any illegal filename chars with underscores
    local filename = prefix:gsub("[/\\]", "_").."-shared.rule"

    -- check if there is no prefix-shared.rule file
    if not find_rule_file(filename) then return "" end

    -- ask user if they would prefer to edit icons in shared file
    local sharedname = prefix.."-shared"
    local ok, answer = pcall(g.getstring,
                             "There are no icons in "..rulename..".rule.\n"..
                             "Would you prefer to edit the icons in "..sharedname..".rule?",
                             "Yes", "Edit icons in shared rule?")
    if not ok then
        -- user hit Cancel (which would normally abort script)
        g.continue("")
        return ""
    end
    if not answer:find("^[Yy]") then return "" end

    return sharedname   -- user said Yes
end

--------------------------------------------------------------------------------

local function color_text(s, extrastate)
    -- convert given string to a multi-state pattern using extrastate
    local t = gpt.maketext(s, "mono")
    local bbox = gp.getminbox(t)
    local mlist = {}
    for i = 1, #t.array, 2 do
        mlist[#mlist+1] = t.array[i]
        mlist[#mlist+1] = t.array[i+1]
        mlist[#mlist+1] = extrastate
    end
    if #mlist % 2 == 0 then mlist[#mlist+1] = 0 end
    return gp.pattern(mlist), bbox.wd, bbox.ht
end

--------------------------------------------------------------------------------

local function hsv_to_rgb(h, s, v)
    -- all parameters are from 0.0 to 1.0, but the returned values are from 0 to 255
    local i = math.floor(h*6.0)
    local f = (h*6.0) - i
    local p = v*(1.0 - s)
    local q = v*(1.0 - s*f)
    local t = v*(1.0 - s*(1.0-f))
    i = i % 6
    local r, g, b
    if     i == 0 then r, g, b = v, t, p
    elseif i == 1 then r, g, b = q, v, p
    elseif i == 2 then r, g, b = p, v, t
    elseif i == 3 then r, g, b = p, q, v
    elseif i == 4 then r, g, b = t, p, v
    else               r, g, b = v, p, q
    end
    return math.floor(255*r), math.floor(255*g), math.floor(255*b)
end

--------------------------------------------------------------------------------

local function init_colors()
    if #iconcolors > 240 then g.exit("The imported icons use too many colors!") end

    -- start with gradient from white to black (this makes it easier to
    -- copy grayscale icons from one rule to another rule)
    local s = 1
    g.setcolors({s, 255, 255, 255})
    colorstate[rgb_to_int(255,255,255)] = s
    s = s + 1
    for graylevel = 224, 0, -32 do
        g.setcolors({s, graylevel, graylevel, graylevel})
        colorstate[rgb_to_int(graylevel,graylevel,graylevel)] = s
        s = s + 1
    end

    -- now add all the colors used in the imported icons (unless added above)
    for _, rgb in ipairs(iconcolors) do
        if not colorstate[rgb] then
            g.setcolors({s, int_to_rgb(rgb)})
            colorstate[rgb] = s
            s = s + 1
        end
    end

    -- finally add rainbow colors in various shades (bright, pale, dark)
    for _, shade in ipairs({ {1.0,1.0}, {0.5,1.0}, {1.0,0.5} }) do
        for hue = 0, 11 do
            if s > 255 then break end
            g.setcolors({s, hsv_to_rgb(hue/12.0, shade[1], shade[2])})
            s = s + 1
        end
    end

    -- return the 50% gray state (used for drawing boxes and text)
    return colorstate[rgb_to_int(128,128,128)]
end

--------------------------------------------------------------------------------

local function draw_icon_boxes(numicons, linestate)
    for i = 0, numicons-1 do
        local x = -1 + i*32
        local y = -1

        -- draw boxes for 31x31 icons
        gp.drawline(x, y, x, y+32, linestate)
        gp.drawline(x, y, x+32, y, linestate)
        gp.drawline(x+32, y, x+32, y+32, linestate)
        gp.drawline(x, y+32, x+32, y+32, linestate)

        -- draw boxes for 15x15 icons
        gp.drawline(x, y+32, x, y+32+16, linestate)
        gp.drawline(x, y+32+16, x+16, y+32+16, linestate)
        gp.drawline(x+16, y+32, x+16, y+32+16, linestate)

        -- draw boxes for 7x7 icons
        gp.drawline(x, y+32+16, x, y+32+16+8, linestate)
        gp.drawline(x, y+32+16+8, x+8, y+32+16+8, linestate)
        gp.drawline(x+8, y+32+16, x+8, y+32+16+8, linestate)

        -- show state number above top row of icons
        local t, twd, tht = color_text(tostring(i+1), linestate)
        t.put(x + 32//2 - twd//2, y - 2 - tht)
    end
end

--------------------------------------------------------------------------------

local function draw_icons(info, transparent)
    if info == nil then return end
    local width = info.width
    local cpp = info.chars_per_pixel
    local numicons = info.height//width
    local y = 0
    if width == 15 then y = 32 end
    if width == 7 then y = 48 end
    for i = 0, numicons-1 do
        local x = i*32
        for row = 0, width-1 do
            local pxls = info.rows[i*width + row + 1]
            for col = 0, width-1 do
                local key = pxls:sub(col*cpp + 1, col*cpp + cpp)
                local rgb = info.colordict[key]
                if rgb == nil then
                    g.exit("Unexpected key in icon data: "..key)
                end
                if rgb ~= transparent then
                    g.setcell(x+col, y+row, colorstate[rgb])
                end
            end
        end
    end
end

--------------------------------------------------------------------------------

local function create31x31icons()
    -- scale up the 15x15 bitmaps into 31x31 bitmaps using a simple
    -- algorithm that conserves any vertical or horizontal symmetry
    local width = 15
    local middle = 7                    -- middle row or column in 15x15 icon
    local numicons = iconinfo15.height//width
    for i = 0, numicons-1 do
        local x = i*32
        local y = 32
        for row = 0, width-1 do
            for col = 0, width-1 do
                local state = g.getcell(x+col, y+row)
                if state > 0 then
                    -- most cells are expanded into 2x2 cells, but a cell in the middle
                    -- row is 3 cells high and a cell in the middle column is 3 cells wide
                    local xx = x + col*2
                    local yy = row*2
                    if col > middle then xx = xx + 1 end
                    if row > middle then yy = yy + 1 end
                    local xlast = xx + 1
                    local ylast = yy + 1
                    if col == middle then xlast = xx + 2 end
                    if row == middle then ylast = yy + 2 end
                    for ynew = yy, ylast do
                        for xnew = xx, xlast do
                            g.setcell(xnew, ynew, state)
                        end
                    end
                end
            end
        end
    end
end

--------------------------------------------------------------------------------

local function create_smaller_icons(big, small)
    -- scale down the big x big bitmaps into small x small bitmaps
    -- using a simple sampling algorithm
    local numicons, ybig, y
    if big == 15 then
        numicons = iconinfo15.height // 15
        ybig = 32
    else
        -- big = 31
        numicons = iconinfo31.height // 31
        ybig = 0
    end
    if small == 7 then
        y = 48
    else
        -- small = 15
        y = 32
    end
    local sample = big // small
    local offset = sample // 2
    for i = 0, numicons-1 do
        local x = i*32
        for row = 0, small-1 do
            for col = 0, small-1 do
                local state = g.getcell(x + offset + col*sample, ybig + offset + row*sample)
                if state > 0 then g.setcell(x+col, y+row, state) end
            end
        end
    end
end

--------------------------------------------------------------------------------

local function multi_color_icons()
    -- return true if at least one icon color isn't a shade of gray
    for _, rgb in ipairs(iconcolors) do
        local R, G, B = int_to_rgb(rgb)
        if R ~= G or G ~= B then return true end
    end
    -- grayscale
    return false
end

--------------------------------------------------------------------------------

-- check that a layer is available
if g.numlayers() == g.maxlayers() then
    g.exit("You need to delete a layer.")
end

-- WARNING: changing this prefix will require same change in icon-exporter.lua
-- (and in the .py versions)
local layerprefix = "imported icons for "
if g.getname():sub(1,#layerprefix) == layerprefix then
    g.exit("You probably meant to run icon-exporter.lua.")
end

g.addlayer()
local rulename = g.getrule():match("^[^:]*")

-- search for rulename.rule and import any icon data (also builds iconcolors)
import_icons(rulename)

if #iconcolors == 0 and rulename:find("-", 1, true) and not rulename:find("%-shared$") then
    -- rulename.rule has no icons and rulename contains a hyphen, so
    -- check if prefix-shared.rule exists and ask user if they want to edit
    -- the icons in that file
    local sharedname = check_for_shared_rule(rulename)
    if #sharedname > 0 then
        rulename = sharedname
        import_icons(rulename)
    end
end

local iconnote = ""
if #iconcolors == 0 then
    iconnote = "There are currently no icons for this rule.\n\n"
end

-- check if icons are grayscale
local grayscale_icons = not multi_color_icons()

g.new(layerprefix..rulename)
local livestates = g.numstates() - 1
local deadcolor = g.getcolors(0)
local deadrgb = rgb_to_int(deadcolor[2], deadcolor[3], deadcolor[4])

-- switch to a Generations rule so we can have lots of colors
g.setrule("//256")
if grayscale_icons and deadrgb == rgb_to_int(255,255,255) then
    -- if icons are grayscale and state 0 color was white then switch
    -- to black background to avoid confusion (ie. we want black pixels
    -- to be transparent)
    g.setcolors({0,0,0,0})
else
    g.setcolors(deadcolor)
end
local graystate = init_colors()

-- if icons are grayscale then change deadrgb to black so that draw_icons
-- will treat black pixels as transparent
if grayscale_icons then deadrgb = 0 end

draw_icon_boxes(livestates, graystate)
draw_icons(iconinfo31, deadrgb)
draw_icons(iconinfo15, deadrgb)
draw_icons(iconinfo7, deadrgb)

-- create missing icons by scaling up/down the existing icons
if iconinfo31 == nil and iconinfo15 then
    create31x31icons()
    iconnote = iconnote.."The 31x31 icons were created by scaling up the 15x15 icons.\n\n"
end

if iconinfo15 == nil and iconinfo31 then
    create_smaller_icons(31, 15)
    iconnote = iconnote.."The 15x15 icons were created by scaling down the 31x31 icons.\n\n"
end

if iconinfo7 == nil then
    if iconinfo15 then
        create_smaller_icons(15, 7)
        iconnote = iconnote.."The 7x7 icons were created by scaling down the 15x15 icons.\n\n"
    elseif iconinfo31 then
        create_smaller_icons(31, 7)
        iconnote = iconnote.."The 7x7 icons were created by scaling down the 31x31 icons.\n\n"
    end
end

g.setoption("showlayerbar", 1)
g.setoption("showallstates", 1)
g.setoption("showicons", 0)
g.fit()
g.update()
g.note(iconnote.."Edit the icons and then run icon-exporter.lua.")
