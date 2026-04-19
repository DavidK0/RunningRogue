local Terrain = {}
Terrain.__index = Terrain

-- This class represents the terrain of the game, which is a sine wave with a specified period and maximum height. It also handles the camera position and drawing the terrain and runners on the screen.
function Terrain.new(period_m, max_height_m)
    local self = setmetatable({}, Terrain)

    self.period = period_m
    self.max_height = max_height_m

    self.camera_x = 0      -- world distance at left edge of screen
    self.view_width = 200  -- meters visible on screen

    return self
end

-- Calculates the height of the terrain at a given distance in meters, based on a sine wave function
function Terrain:get_height(distance_m)
    return Terrain.sloped_terrain(self, distance_m)
end

function Terrain:sine_terrain(distance_m)
    local phase = (distance_m % self.period) / self.period
    return self.max_height * 0.5 * (1 + math.sin(2 * math.pi * phase - math.pi/2))
end
    
-- Calculates the height of the terrain at a given distance in meters, based on a linear function with a specified grade
function Terrain:sloped_terrain(distance_m)
    local grade = 0 -- adjust this value to change the slope (e.g., 0.1 = 10% grade)
    return distance_m * grade
end

-- Calculates the grade (slope) of the terrain at a given distance in meters by using a numerical approximation of the derivative of the height function
function Terrain:get_grade(distance_m)
    local h = 1e-3
    local dh = self:get_height(distance_m + h) - self:get_height(distance_m - h)
    return dh / (2 * h)
end

-- Converts world coordinates (distance in meters and height in meters) to screen coordinates (x and y in pixels) based on the camera position and view width
function Terrain:world_to_screen(distance_m, height_m)
    local width = love.graphics.getWidth()
    local height = love.graphics.getHeight()

    local x = ((distance_m - self.camera_x) / self.view_width) * width
    local y = height/2 - height_m

    return x, y
end

-- Converts screen coordinates (x in pixels) to world distance in meters based on the camera position and view width
function Terrain:screen_to_distance(x)
    local width = love.graphics.getWidth()
    return self.camera_x + (x / width) * self.view_width
end

-- Draws the terrain and the runners on the screen by sampling the terrain height at regular intervals across the width of the screen and drawing a line, as well as drawing circles for each runner based on their distance and the terrain height at that distance
function Terrain:draw(run)
    local width = love.graphics.getWidth()

    local points = {}
    local samples = width

    for i = 0, samples do
        local x = (i / samples) * width
        local distance = self:screen_to_distance(x)

        local terrain_height = self:get_height(distance)
        local _, y = self:world_to_screen(distance, terrain_height)

        table.insert(points, x)
        table.insert(points, y)
    end

    love.graphics.line(points)
    for _, entry in ipairs(run.runners) do
        local distance = entry.distance_m
        local terrain_height = self:get_height(distance)

        local x, y = self:world_to_screen(distance, terrain_height)

        if x >= 0 and x <= width then
            love.graphics.circle("fill", x, y, 3)
        end
    end
    
    -- Draw a the finish line at the end of the race
    local finish_x, _ = self:world_to_screen(run.distance_m, 0)
    love.graphics.line(finish_x, love.graphics.getHeight() / 2 - 50, finish_x, love.graphics.getHeight() / 2 + 50)
end

return Terrain