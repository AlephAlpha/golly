-- Generates a rule tree using a given Lua transition function
-- passed in via the clipboard.
-- Based on make-ruletree.py.

-- Here's an example function for Conway's Life
-- (copy all the lines between the double square brackets):
--[[
-- B3/S23:
name = "LifeTest"
n_states = 2
n_neighbors = 8
-- order for 8 neighbors is NW, NE, SW, SE, N, W, E, S, C
function transition_function(a)
    local n = a[1]+a[2]+a[3]+a[4]+a[5]+a[6]+a[7]+a[8]
    if n == 2 and a[9] == 1 then
        return 1
    end
    if n == 3 then
        return 1
    end
    return 0
end
--]]

-- Another example, but using the vonNeumann neighborhood:
--[[
name = "ParityNWE"
n_states = 5
n_neighbors = 4
-- order for 4 neighbors is N, W, E, S, C
function transition_function(s)
    return (s[1] + s[2] + s[3]) % 5
end
--]]

-- Note that Lua array indices start from 1, so if you are converting a Python
-- function written for make-ruletree.py then you need to add 1 to each index.

local g = golly()
local rt = require "gplus.RuleTree"

local name, n_states

local function maketree()
    -- run the code in the clipboard, but don't let it change our globals
    local env = setmetatable({}, {__index = _G})
    local chunk, err = load(g.getclipstr(), "=clipboard", "t", env)
    if chunk == nil then error(err, 0) end
    chunk()

    name = env.name
    n_states = math.tointeger(env.n_states)
    local n_neighbors = env.n_neighbors
    if type(name) ~= "string" or #name == 0 then
        error("name must be a non-empty string", 0)
    end
    if n_states == nil or n_states < 2 or n_states > 256 then
        error("n_states must be an integer from 2 to 256", 0)
    end
    if n_neighbors ~= 4 and n_neighbors ~= 8 then
        error("n_neighbors must be 4 or 8", 0)
    end
    if type(env.transition_function) ~= "function" then
        error("transition_function must be a function", 0)
    end

    rt.MakeRuleTreeFromTransitionFunction(n_states, n_neighbors, env.transition_function,
                                          g.getdir("rules")..name..".tree")
end

local ok, err = pcall(maketree)
if not ok then
    g.warn([[
To use this script, copy a Lua format rule definition into the clipboard, e.g.:

name = "ParityNWE"
n_states = 5
n_neighbors = 4
-- order for 4 neighbors is N, W, E, S, C
function transition_function(s)
    return (s[1] + s[2] + s[3]) % 5
end

For more examples, see the script file (right-click on it).
____________________________________________________

A problem was encountered with the supplied rule:

]]..tostring(err))
    g.exit()
end

-- use name.tree to create name.rule (with no icons);
-- note that if name.rule already exists then we only replace the info in
-- the @TREE section to avoid clobbering any other info added by the user
rt.ConvertTreeToRule(name, n_states, {})

g.setalgo("RuleLoader")
g.setrule(name)
g.show("Created "..g.getdir("rules")..name..".rule and switched to that rule.")
