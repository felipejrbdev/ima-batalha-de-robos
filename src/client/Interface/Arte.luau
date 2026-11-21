--!strict
-- Placas esmaltadas, encaixes e pictogramas da oficina. Todas as formas são
-- relativas ao controle que as contém e os rótulos continuam no painel.
local Arte = {}
local Icones = require(script.Parent.IconesOficina)
local tinta = Color3.fromRGB(33, 34, 35)
local petroleo = Color3.fromRGB(43, 101, 99)
local esmalte = Color3.fromRGB(255, 249, 237)
local cobre = Color3.fromRGB(255, 172, 37)
local gelo = Color3.fromRGB(152, 218, 198)

local function canto(obj: GuiObject, raio: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, raio)
	c.Parent = obj
end

local function chapa(pai: GuiObject, x: number, y: number, w: number, h: number, cor: Color3, raio: number?): Frame
	local f = Instance.new("Frame")
	f.Name = "Esmalte"
	f.Position = UDim2.fromScale(x, y)
	f.Size = UDim2.fromScale(w, h)
	f.BackgroundColor3 = cor
	f.BorderSizePixel = 0
	f.ZIndex = pai.ZIndex
	if raio then canto(f, raio) end
	f.Parent = pai
	return f
end

-- Cada sequência descreve um traço contínuo na malha quadrada de 10 unidades.
local desenhos: { [string]: {{number}} } = {
	Oficina = {{2,8,6,4,6,2,8,1,7,3,8,4,10,3,9,5,7,5,3,9,2,8}},
	Mochila = {{2,9,2,4,3,3,7,3,8,4,8,9,2,9},{4,3,4,1,6,1,6,3},{3,6,7,6,7,8,3,8,3,6}},
	Loja = {{1,4,2,2,8,2,9,4,9,5,1,5,1,4},{2,5,2,9,8,9,8,5},{4,9,4,7,6,7,6,9}},
	Batalha = {{2,8,8,2,8,4,3,9},{1,6,4,9},{2,2,4,2,8,7},{6,9,9,6}},
	Teleporte = {{1,3,4,1,7,3,9,2,9,8,7,9,4,7,1,9,1,3},{4,1,4,7},{7,3,7,9}},
	Configuracoes = {{1,3,9,3},{1,7,9,7},{3,1,3,5},{7,5,7,9}},
	MissaoAtual = {{2,2,8,2,8,9,2,9,2,2},{4,1,6,1},{3,5,5,7,7,4}},
	Nivel = {{2,6,5,3,8,6},{2,9,5,6,8,9}},
	Fechar = {{2,2,8,8},{8,2,2,8}},
	Cima = {{2,7,5,4,8,7}}, Baixo = {{2,4,5,7,8,4}},
	Cabeca = {{1,3,9,3,9,8,1,8,1,3},{3,5,4,5},{6,5,7,5},{5,3,5,1}},
	Tronco = {{2,2,8,2,9,5,7,8,3,8,1,5,2,2},{4,4,6,4}},
	Bracos = {{2,2,5,2,5,5,8,5,8,8,3,8,2,2}},
	Pernas = {{2,2,8,2,8,9,6,9,5,5,4,9,2,9,2,2}},
	Arma = {{2,8,8,2,8,4,3,9},{1,6,4,9}},
	Ima = {{2,2,2,6,4,8,6,8,8,6,8,2},{4,2,4,6,6,6,6,2}},
	Robux = {{5,1,9,5,5,9,1,5,5,1},{4,5,5,4,6,5,5,6,4,5}},
	Soco = {{2,6,1,4,2,3,3,4,3,2,5,2,5,4,5,2,7,2,7,4,8,3,9,4,8,7,6,9,3,8,2,6}},
	Chute = {{2,2,5,3,6,5,9,5,9,7,5,7,2,4}},
	Defender = {{5,1,9,3,8,6,5,9,2,6,1,3,5,1}},
	Pular = {{2,8,5,8,5,2},{2,5,5,2,8,5}},
	Esquivar = {{1,3,5,3},{2,5,7,5},{1,7,4,7},{6,2,9,5,6,8}},
	Habilidade = {{6,1,2,6,5,6,4,9,8,4,5,4,6,1}},
	Treino = {{1,5,5,1,9,5,5,9,1,5},{4,5,5,4,6,5,5,6,4,5}},
	Competitivo = {{3,2,7,2,7,5,5,7,3,5,3,2},{3,3,1,3,2,5,3,5},{7,3,9,3,8,5,7,5},{5,7,5,9},{3,9,7,9}},
	Todas = {{2,3,8,3},{2,5,8,5},{2,7,8,7}},
}

function Arte.icone(pai: GuiObject, id: string, x: number, y: number, altura: number, cor: Color3)
	local base = chapa(pai, x, y, 1, altura, cor)
	base.Name = "Pictograma"
	base.BackgroundTransparency = 1
	base.AnchorPoint = Vector2.new(0.5, 0.5)
	local aspecto = Instance.new("UIAspectRatioConstraint")
	aspecto.DominantAxis = Enum.DominantAxis.Height
	aspecto.AspectType = Enum.AspectType.ScaleWithParentSize
	aspecto.Parent = base
	if Icones.mostrar(base, id) then return end
	for _, caminho in desenhos[id] or desenhos.Todas do
		for i = 1, #caminho - 3, 2 do
			local a = Vector2.new(caminho[i], caminho[i+1]) / 10
			local b = Vector2.new(caminho[i+2], caminho[i+3]) / 10
			local meio = (a + b) / 2
			local segmento = chapa(base, meio.X, meio.Y, (b-a).Magnitude + 0.065, 0.09, cor, 2)
			segmento.AnchorPoint = Vector2.new(0.5, 0.5)
			segmento.Rotation = math.deg(math.atan2(b.Y-a.Y, b.X-a.X))
		end
	end
end

function Arte.superficie(obj: GuiObject, cor: Color3, raio: number)
	obj.BackgroundTransparency = 0
	obj.BackgroundColor3 = cor
	obj.BorderSizePixel = 0
	canto(obj, raio)
	local aro = Instance.new("UIStroke")
	aro.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	aro.Color = tinta
	aro.Thickness = 2.4
	aro.Parent = obj
	local luz = Instance.new("UIGradient")
	luz.Rotation = 90
	luz.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255,255,255)),
		ColorSequenceKeypoint.new(0.05, Color3.fromRGB(246,246,245)),
		ColorSequenceKeypoint.new(0.54, Color3.fromRGB(246,244,241)),
		ColorSequenceKeypoint.new(0.91, Color3.fromRGB(229,222,211)),
		ColorSequenceKeypoint.new(0.96, Color3.fromRGB(252,245,232)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(171,165,157)),
	})
	luz.Parent = obj
end

function Arte.listras(obj: GuiObject, direita: boolean, topo: boolean, tamanho: number, cor: Color3?)
	for i = 0, 2 do
		local marca = chapa(obj, 0, 0, 0, 0, cor or Color3.fromRGB(255,145,16))
		marca.Name = "FaixaSeguranca"
		marca.AnchorPoint = Vector2.new(0.5,0.5)
		local recuo = tamanho*(1.4 + i*0.99)
		marca.Position = UDim2.new(direita and 1 or 0, direita and -recuo or recuo, topo and 0 or 1, topo and tamanho*0.96 or -tamanho*0.96)
		marca.Size = UDim2.fromOffset(tamanho*0.66,tamanho*1.14)
		marca.Rotation = 37
	end
end

function Arte.atalho(obj: GuiObject, nome: string, direita: boolean)
	Arte.superficie(obj, if nome == "Batalha" then cobre else esmalte, 12)
	local centro = nome == "Configuracoes" and 0.5 or (direita and 0.19 or 0.81)
	local largura = nome == "Configuracoes" and 0.86 or 0.32
	local encaixe = chapa(obj, centro-largura/2, 0.075, largura, 0.84, petroleo)
	Arte.superficie(encaixe, petroleo, 9)
	local filete = encaixe:FindFirstChildOfClass("UIStroke")
	if filete then filete.Color = Color3.fromRGB(112,139,130); filete.Thickness = 1.3 end
	Arte.icone(obj, nome, centro, 0.48, 0.76, gelo)
	if nome ~= "Configuracoes" then
		Arte.listras(obj, direita, false, 6, nome == "Batalha" and esmalte or nil)
	end
	if nome == "MissaoAtual" then chapa(obj, 0.35, 0.55, 0.62, 0.32, tinta, 4) end
end

function Arte.painel(obj: GuiObject, nome: string)
	Arte.superficie(obj, esmalte, 15)
	local loja = nome == "Loja"
	chapa(obj, 0.025, 0.027, 0.89, 0.008, tinta, 2)
	Arte.listras(obj,true,true,10)
	Arte.listras(obj,false,false,9)
	Arte.icone(obj, nome, 0.13, loja and 0.125 or 0.18, 0.09, petroleo)
	chapa(obj, 0.065, loja and 0.28 or 0.27, loja and 0.86 or 0.57, loja and 0.65 or 0.61, Color3.fromRGB(202, 201, 188), 9)
	if not loja then
		chapa(obj, 0.655, 0.27, 0.27, 0.61, Color3.fromRGB(216, 222, 204), 9)
		chapa(obj, 950/1402, 772/983, 316/1402, 58/983, Color3.fromRGB(161, 67, 51), 7)
	end
end

function Arte.cartao(obj: GuiObject)
	Arte.superficie(obj, esmalte, 7)
	chapa(obj, 0.045, 0.055, 0.91, 0.51, Color3.fromRGB(177, 196, 187), 5)
	chapa(obj, 0.065, 0.071, 0.18, 0.018, petroleo)
end

function Arte.aviso(obj: GuiObject, nome: string, previa: boolean)
	Arte.superficie(obj, esmalte, 8)
	Arte.listras(obj,true,true,6)
	chapa(obj, 0.025, 0.08, 0.18, 0.84, petroleo, 6)
	if not previa then Arte.icone(obj, nome, 0.115, 0.5, 0.49, gelo) end
	chapa(obj, 0.23, 0.10, 0.12, 0.036, cobre)
end

return Arte
