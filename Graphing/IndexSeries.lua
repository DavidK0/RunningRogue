local IndexSeries = {}
IndexSeries.__index = IndexSeries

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

return IndexSeries