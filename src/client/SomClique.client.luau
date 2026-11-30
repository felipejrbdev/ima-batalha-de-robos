--!strict
-- Som de clique em TODOS os botões da interface (TextButton / ImageButton), inclusive os criados depois.
-- Para não ter atraso: o som é pré-carregado, fica pronto num pequeno "rodízio" de cópias,
-- e toca no momento em que o botão é PRESSIONADO (não quando solta).
-- Só ignora os botões invisíveis que servem apenas para segurar o clique dentro dos painéis.

local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local ContentProvider = game:GetService("ContentProvider")

local SOM_CLIQUE = "rbxassetid://123706248186360"
local VOLUME = 0.6
local INICIO = 0 -- segundos pulados no começo do áudio (aumente se o arquivo tiver silêncio no início)
local COPIAS = 4
local IGNORAR = { BloqueioClique = true }

local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local copias: { Sound } = {}
for i = 1, COPIAS do
	local s = Instance.new("Sound")
	s.Name = "SomClique_" .. i
	s.SoundId = SOM_CLIQUE
	s.Volume = VOLUME
	s.Parent = SoundService
	table.insert(copias, s)
end
task.spawn(function()
	ContentProvider:PreloadAsync(copias)
end)

local proxima = 1
local function tocar()
	local s = copias[proxima]
	proxima = proxima % COPIAS + 1
	s.SoundGroup = SoundService:FindFirstChild("Efeitos") :: SoundGroup?
	s.TimePosition = INICIO
	s:Play()
end

local function ligar(obj: Instance)
	if obj:IsA("GuiButton") and not IGNORAR[obj.Name] and not obj:GetAttribute("SemSomClique") then
		obj.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
				tocar()
			end
		end)
	end
end

for _, d in playerGui:GetDescendants() do
	ligar(d)
end
playerGui.DescendantAdded:Connect(ligar)
