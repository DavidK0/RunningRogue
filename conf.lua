-- Configures core settings for the LÖVE engine before the game starts.
-- Enables the console.
function love.conf(config)
    -- Metadata
    config.version = "11.5"
	config.console = true
    
    -- Window settings
    config.window.title = "Running Rouge"
    config.window.width = 1400
    config.window.height = 1000
    config.window.resizable = true
end