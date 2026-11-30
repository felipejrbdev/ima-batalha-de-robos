--!strict
-- Faz a parte de cima do Placar Global flutuar de leve (sobe/desce + pequena oscilação).
-- Roda só no cliente: é puramente visual e fica suave sem custo de rede.

local RunService = game:GetService("RunService")

local AMPLITUDE = 0.8 -- studs para cima/baixo
local PERIODO = 4.5 -- segundos para um ciclo completo de sobe/desce
local INCLINACAO_MAX = math.rad(1.2) -- balanço lateral máximo
local PERIODO_INCLINACAO = 6.3 -- diferente do sobe/desce para não parecer mecânico

local placar = workspace:WaitForChild("Map"):WaitForChild("HUB"):WaitForChild("PlacarGlobal")
local flutuante = placar:WaitForChild("Flutuante") :: Model
-- O modelo é Persistent (chega inteiro), mas garantimos a peça principal antes de ler o pivô;
-- sem ela o GetPivot devolve a origem e o placar iria parar no chão.
flutuante:WaitForChild("Tela")
while not flutuante.PrimaryPart do
	task.wait()
end

local pivoBase = flutuante:GetPivot()
local inicio = os.clock()

RunService.RenderStepped:Connect(function()
	local t = os.clock() - inicio
	local altura = math.sin(t * 2 * math.pi / PERIODO) * AMPLITUDE
	local balanco = math.sin(t * 2 * math.pi / PERIODO_INCLINACAO) * INCLINACAO_MAX
	local balancoFrente = math.sin(t * 2 * math.pi / (PERIODO_INCLINACAO * 1.37)) * INCLINACAO_MAX * 0.5
	flutuante:PivotTo(pivoBase * CFrame.new(0, altura, 0) * CFrame.Angles(balancoFrente, 0, balanco))
end)
