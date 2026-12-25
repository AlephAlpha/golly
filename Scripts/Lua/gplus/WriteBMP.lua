-- This module is loaded if a script calls require "gplus.WriteBMP".
-- (It emulates glife's WriteBMP.py.)
--
-- BMP code from: http://pseentertainmentcorp.com/smf/index.php?topic=2034.0
-- Distributed with kind permission from James Main <jdmain@comcast.net>

local m = {}

--------------------------------------------------------------------------------

function m.WriteBMP(pixels, filename)
    -- Write a BMP to filename from the {r,g,b} arrays in pixels[row][column].
    --
    -- Usage example:
    --
    -- local wb = require "gplus.WriteBMP"
    -- wb.WriteBMP( {{{255,0,0},{0,255,0},{255,255,0}},{{0,0,255},{0,0,0},{0,255,255}}}, "test.bmp" )

    local width = #pixels[1]
    local height = #pixels

    -- the byte count for each row must be divisible by 4
    local padding = string.rep("\0", -(width*3) % 4)

    local t = {}
    for row = height, 1, -1 do  -- (BMPs are encoded left-to-right from the bottom-left)
        for column = 1, width do
            local r, g, b = table.unpack(pixels[row][column])
            t[#t+1] = string.char(b, g, r)
        end
        t[#t+1] = padding
    end
    local data = table.concat(t)

    -- These header values are described in the bmp format spec.
    -- You can find it on the internet. This is for a Windows
    -- Version 3 DIB header.
    local header = string.pack("<c2 I4 I2 I2 I4 I4 I4 I4 I2 I2 I4 I4 I4 I4 I4 I4",
        "BM",
        54 + #data,     -- file size
        0,              -- undef1
        0,              -- undef2
        54,             -- offset
        40,             -- header length
        width,
        height,
        1,              -- color planes
        24,             -- color depth
        0,              -- compression
        #data,          -- image size
        0,              -- horizontal resolution
        0,              -- vertical resolution
        0,              -- palette
        0               -- important colors
    )

    -- write the header + the bytes
    local outfile, err = io.open(filename, "wb")
    if outfile == nil then error("Failed to create BMP file: "..err, 2) end
    outfile:write(header, data)
    outfile:close()
end

--------------------------------------------------------------------------------

return m
