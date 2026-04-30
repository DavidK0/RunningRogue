-- Interactive slider UI component.
-- Supports mouse dragging, optional step snapping, and change callbacks.

local Slider = {}
Slider.__index = Slider

-- Clamps a number to the inclusive range [lo, hi].
local function clamp(x, lo, hi)
    if x < lo then return lo end
    if x > hi then return hi end
    return x
end

-- Rounds a value to the nearest step increment relative to a minimum.
--
-- step defines the increment size. When step is zero or nil, the value
-- is returned unchanged.
local function round_to_step(value, step, min)
    if not step or step <= 0 then
        return value
    end

    local offset = value - min
    local stepped = math.floor((offset / step) + 0.5) * step
    return min + stepped
end

-- Creates a new slider instance with position, size, and value settings.
--
-- config defines layout (x, y, w, h), range (min, max, step), initial value,
-- label text, formatting function, and optional on_changed callback.
function Slider.new(config)
    local self = setmetatable({}, Slider)

    self.x = config.x or 0
    self.y = config.y or 0
    self.w = config.w or 200
    self.h = config.h or 24

    self.label = config.label or "Slider"
    self.min = config.min or 0
    self.max = config.max or 1
    self.step = config.step or 0
    self.value = config.value or self.min
    self.default = self.value

    self.dragging = false
    self.hovered = false

    self.format_value = config.format_value or function(v)
        if math.abs(v - math.floor(v)) < 0.001 then
            return tostring(math.floor(v))
        end
        return string.format("%.2f", v)
    end

    self.on_changed = config.on_changed

    self.value = clamp(self.value, self.min, self.max)
    self.value = round_to_step(self.value, self.step, self.min)

    return self
end

-- Sets the slider value, applying clamping and step snapping.
--
-- silent suppresses the on_changed callback when true.
-- Returns true if the value changed.
function Slider:set_value(value, silent)
    local old = self.value

    value = clamp(value, self.min, self.max)
    value = round_to_step(value, self.step, self.min)

    self.value = value

    local changed = old ~= self.value

    if changed and (not silent) and self.on_changed then
        self.on_changed(self.value)
    end

    return changed
end

-- Returns the current slider value.
function Slider:get_value()
    return self.value
end

-- Resets the slider to its initial default value.
function Slider:reset()
    self:set_value(self.default)
end

-- Returns true if the given point lies within the slider bounds.
function Slider:contains_point(mx, my)
    return mx >= self.x and mx <= (self.x + self.w)
       and my >= self.y and my <= (self.y + self.h)
end

-- Returns the normalized value in the range [0, 1].
function Slider:get_fraction()
    if self.max == self.min then
        return 0
    end
    return (self.value - self.min) / (self.max - self.min)
end

-- Returns the x-position of the slider knob based on the current value.
function Slider:get_knob_x()
    return self.x + self:get_fraction() * self.w
end

-- Updates the slider value based on a mouse x-position.
--
-- Returns true if the value changed.
function Slider:update_from_mouse(mx)
    local fraction = (mx - self.x) / self.w
    local value = self.min + clamp(fraction, 0, 1) * (self.max - self.min)
    return self:set_value(value)
end

-- Updates hover state and handles dragging behavior each frame.
--
-- Returns true if the value changed during this update.
function Slider:update(dt)
    local mx, my = love.mouse.getPosition()
    self.hovered = self:contains_point(mx, my)

    if self.dragging then
        return self:update_from_mouse(mx)
    end

    return false
end

-- Handles mouse press events and begins dragging when clicked.
--
-- Only responds to left mouse button. Returns true if the slider
-- handled the input or changed value.
function Slider:mousepressed(x, y, button)
    if button ~= 1 then
        return false
    end

    if self:contains_point(x, y) then
        self.dragging = true
        return self:update_from_mouse(x) or true
    end

    return false
end

-- Handles mouse release events and stops dragging.
--
-- Returns true if the slider was previously being dragged.
function Slider:mousereleased(x, y, button)
    if button ~= 1 then
        return false
    end

    local was_dragging = self.dragging
    self.dragging = false
    return was_dragging
end

-- Draws the slider track, knob, and label text.
function Slider:draw()
    local track_y = self.y + self.h * 0.5
    local knob_x = self:get_knob_x()
    local knob_r = self.h * 0.45

    local label_text = string.format("%s: %s", self.label, self.format_value(self.value))
    love.graphics.print(label_text, self.x, self.y - 18)

    love.graphics.setLineWidth(2)
    love.graphics.line(self.x, track_y, self.x + self.w, track_y)

    love.graphics.circle("fill", knob_x, track_y, knob_r)
    love.graphics.circle("line", knob_x, track_y, knob_r)
end

return Slider