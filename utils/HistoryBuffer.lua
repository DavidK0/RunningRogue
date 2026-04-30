-- HistoryBuffer.lua
local HistoryBuffer = {}
HistoryBuffer.__index = HistoryBuffer

-- Creates a new history buffer with a specified capacity for storing recent values.
function HistoryBuffer.new(capacity)
    local self = setmetatable({}, HistoryBuffer)
    self.capacity = capacity or -1
    self.values = {}
    self.head = 1
    self.size = 0
    return self
end

-- Adds a new value to the history buffer, automatically handling the circular buffer logic.
function HistoryBuffer:add(value)
    if not self.capacity or self.capacity < 0 then
        -- Unlimited mode (no wraparound)
        table.insert(self.values, value)
        self.size = self.size + 1
        self.head = self.size + 1
    else
        -- Circular buffer mode
        self.values[self.head] = value
        self.head = self.head + 1
        if self.head > self.capacity then
            self.head = 1
        end
        if self.size < self.capacity then
            self.size = self.size + 1
        end
    end
end

-- Retrieves a value from the history buffer by index, where 1 is the oldest value and size is the most recent value.
function HistoryBuffer:get(i)
    if i < 1 or i > self.size then
        return nil
    end

    if not self.capacity or self.capacity < 0 then
        -- Unlimited mode
        return self.values[i]
    else
        -- Circular mode
        local index = (self.head - self.size + i - 1) % self.capacity + 1
        return self.values[index]
    end
end

-- Returns an iterator function for iterating over the values in the history buffer from oldest to newest.
function HistoryBuffer:iter()
    local i = 0
    return function()
        i = i + 1
        if i <= self.size then
            return i, self:get(i)
        end
    end
end

return HistoryBuffer