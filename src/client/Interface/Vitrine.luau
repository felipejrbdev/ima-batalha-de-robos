--!strict
-- Ilustração da vitrine em camadas. O modelo e os rótulos ficam acima da arte.
local Tema = require(script.Parent.Tema)
local criar = Tema.criar
local Vitrine = {}
local rgb = Color3.fromRGB
local preto = rgb(18, 16, 30)

local function gradiente(obj: GuiObject, inicio: Color3, fim: Color3, rot: number)
	criar("UIGradient", { Color = ColorSequence.new(inicio, fim), Rotation = rot, Parent = obj })
end

local function placa(obj: GuiObject, inicio: Color3, fim: Color3, raio: number)
	obj.BackgroundTransparency = 0
	obj.BackgroundColor3 = Color3.new(1,1,1)
	obj.BorderSizePixel = 0
	Tema.cantos(obj, raio)
	Tema.contorno(obj, preto, 3)
	gradiente(obj, inicio, fim, 82)
end

local function forma(pai: GuiObject, x: number, y: number, w: number, h: number, cor: Color3, rot: number?, alpha: number?): Frame
	return criar("Frame", { Name = "Detalhe", AnchorPoint = Vector2.new(0.5,0.5),
		Position = UDim2.fromScale(x,y), Size = UDim2.fromScale(w,h),
		Rotation = rot or 0, BackgroundColor3 = cor, BackgroundTransparency = alpha or 0,
		BorderSizePixel = 0, Parent = pai })
end

function Vitrine.painel(painel: GuiObject)
	placa(painel, rgb(49,55,77), rgb(23,22,40), 14)
	local topo = forma(painel,0.5,0.093,0.984,0.165,Color3.new(1,1,1))
	Tema.cantos(topo,10)
	gradiente(topo,rgb(255,209,41),rgb(255,126,16),10)
	for i=0,2 do
		forma(topo,0.49+i*0.042,0.5,0.023,0.82,Color3.new(1,1,1),25,0.77)
	end
	local saldo = forma(topo,0.808,0.5,0.18,0.62,rgb(40,38,49))
	Tema.cantos(saldo,9)
	Tema.contorno(saldo,preto,2)
end

function Vitrine.acao(obj: GuiObject, fechar: boolean)
	if fechar then
		placa(obj,rgb(255,100,106),rgb(212,33,68),8)
	else
		placa(obj,rgb(154,248,63),rgb(62,198,66),8)
	end
	forma(obj,0.51,0.085,0.79,0.045,Color3.new(1,1,1),0,0.5)
end

local function estrela(pai: GuiObject, x: number, y: number, lado: number)
	local f = criar("Frame", { AnchorPoint=Vector2.new(0.5,0.5), Position=UDim2.fromScale(x,y),
		Size=UDim2.fromOffset(lado,lado), BackgroundTransparency=1, Parent=pai })
	forma(f,0.5,0.5,0.15,1,Color3.new(1,1,1),12,0.22)
	forma(f,0.5,0.5,0.85,0.14,Color3.new(1,1,1),12,0.22)
	forma(f,0.5,0.5,0.50,0.50,rgb(255,238,152),45)
end

local function disco(pai: GuiObject, x: number, y: number, w: number, h: number, cor: Color3, alpha: number)
	local base = forma(pai,x,y,w,h,cor,0,alpha)
	criar("UICorner", { CornerRadius=UDim.new(0.5,0), Parent=base })
	return base
end

function Vitrine.produto(obj: GuiObject, cor: Color3, destaque: boolean)
	local fundo = if destaque then rgb(81,34,167) else rgb(45,49,75)
	placa(obj, if destaque then rgb(177,76,255) else cor:Lerp(rgb(74,85,126),0.55), fundo, 11)
	local campo = criar("Frame", { Name="CampoMagnetico", Position=UDim2.fromScale(0.012,0.02),
		Size=UDim2.fromScale(0.976, if destaque then 0.96 else 0.57), ClipsDescendants=true,
		BackgroundColor3=Color3.new(1,1,1), BorderSizePixel=0, Parent=obj })
	Tema.cantos(campo,9)
	gradiente(campo, if destaque then rgb(84,33,145) else cor:Lerp(rgb(29,38,70),0.66),
		if destaque then rgb(162,65,240) else cor:Lerp(rgb(109,132,194),0.55), 12)
	local centro = if destaque then 0.74 else 0.5
	for i=0,7 do
		local a = math.rad(i*45)
		forma(campo,centro+math.cos(a)*0.15,0.54+math.sin(a)*0.30,
			if destaque then 0.32 else 0.62,0.075,Color3.new(1,1,1),i*45,0.93)
	end
	if destaque then
		-- Bobina que sustenta a peça, em perspectiva: aro metálico e dois anéis de energia.
		disco(campo,centro,0.83,0.285,0.14,rgb(41,20,80),0)
		disco(campo,centro,0.80,0.285,0.13,rgb(224,146,255),0)
		disco(campo,centro,0.798,0.243,0.091,rgb(83,35,139),0)
		disco(campo,centro,0.795,0.18,0.062,rgb(255,206,118),0)
		disco(campo,centro,0.79,0.155,0.049,rgb(120,62,168),0)
	else
		disco(campo,centro,0.94,0.48,0.075,rgb(26,26,44),0.44)
	end
	estrela(campo,0.92,0.23,if destaque then 15 else 8)
	estrela(campo,if destaque then 0.54 else 0.13,0.69,if destaque then 11 else 6)
	if destaque then
		estrela(campo,0.86,0.77,8)
		for i=0,2 do forma(campo,0.025+i*0.014,0.91,0.008,0.054,rgb(255,183,51),35) end
	end
end

return Vitrine
