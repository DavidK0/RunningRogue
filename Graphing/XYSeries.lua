local XYSeries = {}
XYSeries.__index = XYSeries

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

return XYSeries