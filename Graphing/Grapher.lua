-- Draws line graphs for indexed values or explicit x/y point series.
-- Provides a graph view plus two series types that expose a common iterator API.

local Grapher = {}
Grapher.__index = Grapher

-- Returns true when the value looks like a drawable series.
local function is_valid_series(series)
    return series
        and type(series.size) == "number"
        and type(series.iter) == "function"
end

-- Creates a graph that draws the given series.
--
-- opts may include:
--   show_points: boolean
--   point_radius: number
--   point_mode: "fill" or "line"
function Grapher.new(series, opts)
    local self = setmetatable({}, Grapher)
    self.series = series

    opts = opts or {}
    self.show_points = opts.show_points or false
    self.point_radius = opts.point_radius or 2.5
    self.point_mode = opts.point_mode or "fill"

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

function Grapher:setPointRadius(radius)
    if type(radius) == "number" and radius > 0 then
        self.point_radius = radius
    end
    return self
end


function Grapher:setPointMode(mode)
    if mode == "fill" or mode == "line" then
        self.point_mode = mode
    end
    return self
end

-- Draws the current series inside the given rectangle.
--
-- pos is {x, y, width, height}.
-- color is {r, g, b, a}.
-- ranges optionally provides {min_x, max_x, min_y, max_y}.
-- opts optionally provides per-draw overrides:
--   show_points: boolean
--   point_radius: number
--   point_mode: "fill" or "line"
function Grapher:draw(pos, color, ranges, opts)
    local x, y, w, h = pos[1], pos[2], pos[3], pos[4]
    local r, g, b, a = color[1], color[2], color[3], color[4]

    local min_x, max_x, min_y, max_y
    if ranges ~= nil then
        min_x, max_x, min_y, max_y = ranges[1], ranges[2], ranges[3], ranges[4]
    end

    opts = opts or {}
    local show_points = opts.show_points
    if show_points == nil then show_points = self.show_points end

    local point_radius = opts.point_radius
    if type(point_radius) ~= "number" or point_radius <= 0 then
        point_radius = self.point_radius
    end

    local point_mode = opts.point_mode
    if point_mode ~= "fill" and point_mode ~= "line" then
        point_mode = self.point_mode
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
    if not is_valid_series(series) or series.size < 1 then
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

    -- Second pass: draw graph line and optional point markers
    local prevx, prevy = nil, nil
    local has_prev = false

    for data_x, data_y in series:iter() do
        if type(data_x) == "number" and type(data_y) == "number" then
            local tx = (data_x - min_x) / (max_x - min_x)
            local ty = (data_y - min_y) / (max_y - min_y)

            tx = clamp(tx, 0, 1)
            ty = clamp(ty, 0, 1)

            local px = gx + tx * gw
            local py = gy + gh - ty * gh

            if has_prev then
                love.graphics.line(prevx, prevy, px, py)
            end

            if show_points then
                love.graphics.circle(point_mode, px, py, point_radius)
            end

            prevx, prevy = px, py
            has_prev = true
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

return Grapher