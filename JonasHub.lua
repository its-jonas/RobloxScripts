if game.PlaceId == 6447798030 then
    loadstring(game:HttpGet('https://raw.githubusercontent.com/its-jonas/RobloxScripts/main/Scripts/FunkyFriday.lua'))()
else
    local JonasUI = loadstring(game:HttpGet("https://raw.githubusercontent.com/its-jonas/RobloxScripts/main/UILibrary.lua"))()
    JonasUI:Notify({
        Title = "Jonas Hub", Message = "Game is unsupported",
        Type = "Error", Duration = 3,
    })
end
