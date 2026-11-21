--!strict
-- Letreiros grandes flutuando em cima da Loja e da Oficina do HUB (texto escrito pelo jogo, no idioma do jogador).
-- Cada letreiro é uma placa invisível com SurfaceGui na frente e atrás, e sobe/desce de leve como o Placar Global.
-- Roda só no cliente: é visual.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Textos = require(script.Parent:WaitForChild("Interface"):WaitForChild("Textos"))

local FONTE = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local AMPLITUDE = 0.7 -- studs para cima/baixo
local PERIODO = 4.2
local INCLINACAO_MAX = math.rad(2)
local PERIODO_INCLINACAO = 5.9

-- prédio -> texto e altura do centro do letreiro acima do chão
local PREDIOS = {
	{ Modelo = "Loja", Chave = "Loja", Altura = 34.5, Cor1 = Color3.fromRGB(120, 230, 120), Cor2 = Color3.fromRGB(46, 170, 76) },
	{ Modelo = "Oficina", Chave = "Oficina", Altura = 32, Cor1 = Color3.fromRGB(255, 196, 92), Cor2 = Color3.fromRGB(240, 108, 48) },
}

local letreiros: { { Placa: BasePart, Base: CFrame, Fase: number } } = {}

local function criarFace(placa: BasePart, face: Enum.NormalId, texto: string, cor1: Color3, cor2: Color3)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Texto" .. face.Name
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	-- poucos pixels por stud: o TextScaled limita a fonte a 100 px, então isso deixa as letras enormes
	gui.PixelsPerStud = 9
	gui.LightInfluence = 0
	gui.Brightness = 1.2
	gui.Parent = placa
	local rotulo = Instance.new("TextLabel")
	rotulo.Name = "Rotulo"
	rotulo.Size = UDim2.fromScale(1, 1)
	rotulo.BackgroundTransparency = 1
	rotulo.FontFace = FONTE
	rotulo.Text = texto
	rotulo.TextScaled = true
	rotulo.TextColor3 = Color3.new(1, 1, 1)
	rotulo.Parent = gui
	-- preenchimento em degradê (claro em cima, forte embaixo) + contorno escuro grosso, como os títulos da UI
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(cor1, cor2)
	grad.Rotation = 90
	grad.Parent = rotulo
	local contorno = Instance.new("UIStroke")
	contorno.Thickness = 4
	contorno.Color = Color3.fromRGB(34, 28, 30)
	contorno.LineJoinMode = Enum.LineJoinMode.Round
	contorno.Parent = rotulo
	local margem = Instance.new("UIPadding")
	margem.PaddingTop = UDim.new(0.08, 0)
	margem.PaddingBottom = UDim.new(0.08, 0)
	margem.PaddingLeft = UDim.new(0.04, 0)
	margem.PaddingRight = UDim.new(0.04, 0)
	margem.Parent = rotulo
end

local function criarLetreiro(hub: Instance, info: any, fase: number)
	local predio = hub:WaitForChild(info.Modelo, 30) :: Model?
	-- referência: a porta (Entrada) fica no meio da fachada, virada para a praça (frente = -Z)
	local entrada = predio and predio:WaitForChild("Entrada", 30) :: BasePart?
	if not entrada then
		warn("[Letreiros] Map.HUB." .. info.Modelo .. ".Entrada não encontrada.")
		return
	end
	-- centro do telhado = ~9.5 studs para dentro a partir da porta
	local centro = (entrada.CFrame * CFrame.new(0, 0, 9.5)).Position
	local base = CFrame.new(centro.X, info.Altura, centro.Z) * entrada.CFrame.Rotation
	local texto = string.upper(Textos.t(info.Chave))
	local placa = Instance.new("Part")
	placa.Name = "Letreiro" .. info.Modelo
	placa.Size = Vector3.new(math.max(28, #texto * 6.4), 11, 0.2)
	placa.Transparency = 1
	placa.Anchored = true
	placa.CanCollide = false
	placa.CanQuery = false
	placa.CanTouch = false
	placa.CastShadow = false
	placa.CFrame = base
	criarFace(placa, Enum.NormalId.Front, texto, info.Cor1, info.Cor2)
	criarFace(placa, Enum.NormalId.Back, texto, info.Cor1, info.Cor2)
	placa.Parent = workspace -- criada no cliente: só existe para este jogador
	table.insert(letreiros, { Placa = placa, Base = base, Fase = fase })
end

local _ = Players.LocalPlayer
local hub = workspace:WaitForChild("Map"):WaitForChild("HUB")
for i, info in PREDIOS do
	task.spawn(criarLetreiro, hub, info, i * 1.7)
end

local inicio = os.clock()
RunService.RenderStepped:Connect(function()
	local t = os.clock() - inicio
	for _, l in letreiros do
		local tt = t + l.Fase
		local altura = math.sin(tt * 2 * math.pi / PERIODO) * AMPLITUDE
		local balanco = math.sin(tt * 2 * math.pi / PERIODO_INCLINACAO) * INCLINACAO_MAX
		local giro = math.sin(tt * 2 * math.pi / (PERIODO_INCLINACAO * 1.6)) * INCLINACAO_MAX * 1.5
		l.Placa.CFrame = l.Base * CFrame.new(0, altura, 0) * CFrame.Angles(0, giro, balanco)
	end
end)
