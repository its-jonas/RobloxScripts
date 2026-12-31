if game.PlaceId == 6447798030 then
    loadstring(game:HttpGet("https://raw.githubusercontent.com/its-jonas/RobloxScripts/main/Scripts/FunkyFriday.lua"))()
elseif game.PlaceId == 105055747082176 then
    loadstring(game:HttpGet("https://raw.githubusercontent.com/its-jonas/RobloxScripts/main/Scripts/ScarySpelling.lua"))()
elseif game.PlaceId == 74779072921656 then
    loadstring(game:HttpGet("https://raw.githubusercontent.com/its-jonas/RobloxScripts/main/Scripts/SpellingBee2.lua"))()
else
    local Lumen = loadstring(game:HttpGet("https://raw.githubusercontent.com/its-jonas/RobloxScripts/refs/heads/main/UILibrary.lua"))()
    Lumen:Notify({
        Title = "Jonas Hub",
        Message = "Game is unsupported",
        Type = "Error",
        Duration = 3,
    })
end
