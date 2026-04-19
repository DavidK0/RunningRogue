-- Draws line graphs for indexed values or explicit x/y point series.
-- Provides a graph view plus two series types that expose a common iterator API.

local Grapher = {}
Grapher.__index = Grapher

local IndexSeries = {}
IndexSeries.__index = IndexSeries

local XYSeries = {}
XYSeries.__index = XYSeries

-- Returns true when the value looks like a drawable series.
local function is_valid_series(series)
    return series
        and type(series.size) == "number"
        and type(series.iter) == "function"
end

-- Creates a graph that draws the given series.
function Grapher.new(series)
    local self = setmetatable({}, Grapher)
    self.series = series
    return self
end

-- Replaces the graph series and returns the graph.
function Grapher:setSeries(series)
    self.series = series
    return self
end

-- Clamps a number to the inclusive range between lo and hi.
local function clamp(v, lo, hi)
    return math.max(lo, math.min(hi, v))
end

-- Draws the current series inside the given rectangle.
--
-- pos is {x, y, width, height}.
-- color is {r, g, b, a}.
-- ranges optionally provides {min_x, max_x, min_y, max_y}.
function Grapher:draw(pos, color, ranges)
    local x, y, w, h = pos[1], pos[2], pos[3], pos[4]
    local r, g, b, a = color[1], color[2], color[3], color[4]

    local min_x, max_x, min_y, max_y
    if ranges ~= nil then
        min_x, max_x, min_y, max_y = ranges[1], ranges[2], ranges[3], ranges[4]
    end

    -- Space for axis labels
    local left_pad = 44
    local right_pad = 10
    local top_pad = 10
    local bottom_pad = 24

    local gx = x + left_pad
    local gy = y + top_pad
    local gw = w - left_pad - right_pad
    local gh = h - top_pad - bottom_pad

    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.rectangle("line", gx, gy, gw, gh)
    love.graphics.setColor(r, g, b, a)

    local series = self.series
    if not is_valid_series(series) or series.size < 2 then
        love.graphics.setColor(1, 1, 1, 1)
        return
    end

    -- First pass: discover bounds
    local found_min_x = math.huge
    local found_max_x = -math.huge
    local found_min_y = math.huge
    local found_max_y = -math.huge

    for px, py in series:iter() do
        if type(px) == "number" and type(py) == "number" then
            if px < found_min_x then found_min_x = px end
            if px > found_max_x then found_max_x = px end
            if py < found_min_y then found_min_y = py end
            if py > found_max_y then found_max_y = py end
        end
    end

    if found_min_x == math.huge or found_min_y == math.huge then
        love.graphics.setColor(1, 1, 1, 1)
        return
    end

    if min_x == nil then min_x = found_min_x end
    if max_x == nil then max_x = found_max_x end
    if min_y == nil then min_y = found_min_y end
    if max_y == nil then max_y = found_max_y end

    if max_x <= min_x then
        local mid = min_x
        min_x = mid - 1
        max_x = mid + 1
    end

    if max_y <= min_y then
        local mid = min_y
        min_y = mid - 1
        max_y = mid + 1
    end

    -- Second pass: draw graph line
    local prevx, prevy = nil, nil

    for data_x, data_y in series:iter() do
        if type(data_x) == "number" and type(data_y) == "number" then
            local tx = (data_x - min_x) / (max_x - min_x)
            local ty = (data_y - min_y) / (max_y - min_y)

            tx = clamp(tx, 0, 1)
            ty = clamp(ty, 0, 1)

            local px = gx + tx * gw
            local py = gy + gh - ty * gh

            if prevx ~= nil then
                love.graphics.line(prevx, prevy, px, py)
            end

            prevx, prevy = px, py
        end
    end

    -- Draw labels
    love.graphics.setColor(1, 1, 1, 1)

    local function fmt(n)
        if math.abs(n) >= 1000 or (math.abs(n) > 0 and math.abs(n) < 0.01) then
            return string.format("%.2e", n)
        elseif math.floor(n) == n then
            return tostring(n)
        else
            return string.format("%.2f", n)
        end
    end

    local min_x_text = fmt(min_x)
    local max_x_text = fmt(max_x)
    local min_y_text = fmt(min_y)
    local max_y_text = fmt(max_y)

    local font = love.graphics.getFont()
    local font_h = font:getHeight()

    -- Y labels on left side
    love.graphics.print(max_y_text, x + 2, gy - font_h * 0.5)
    love.graphics.print(min_y_text, x + 2, gy + gh - font_h * 0.5)

    -- X labels on bottom side
    love.graphics.print(min_x_text, gx, gy + gh + 4)
    love.graphics.print(max_x_text, gx + gw - font:getWidth(max_x_text), gy + gh + 4)
end

-- Creates a series that uses array indices as x values.
function IndexSeries.new(values)
    return setmetatable({
        values = values,
        size = #values
    }, IndexSeries)
end

-- Returns an iterator that yields index and value pairs.
function IndexSeries:iter()
    local i = 0
    return function()
        i = i + 1
        if i <= self.size then
            return i, self.values[i]
        end
    end
end

-- Creates a series from an array of {x, y} points.
function XYSeries.new(points)
    return setmetatable({
        points = points,
        size = #points
    }, XYSeries)
end

-- Returns an iterator that yields x and y pairs from the point list.
function XYSeries:iter()
    local i = 0
    return function()
        i = i + 1
        local p = self.points[i]
        if p then
            return p[1], p[2]
        end
    end
end

return {
    Grapher = Grapher,
    IndexSeries = IndexSeries,
    XYSeries = XYSeries,
}
