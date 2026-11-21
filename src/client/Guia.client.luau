--!strict
-- Guia do onboarding (sem tutorial pesado):
-- • Uma LINHA luminosa sai dos PÉS do jogador (presa a eles, até no pulo) até onde a missão manda
--   (Zona -> passa pelo corredor; Oficina / Loja -> porta), com pulsos de luz correndo para o destino
--   e um anel pulsando no fim. Só nas primeiras missões (as missões seguintes não têm guia).
-- • Setas na interface: "Atualize seu robô" apontando para o botão Oficina (missão de equipar) e
--   "Compre uma peça melhor" apontando para o botão Loja quando já dá para comprar.
-- • Missão de batalha: o botão "Batalha" do HUD pulsa.
-- • Dentro da zona aparece a dica curta "clique num tonel para mandar seu robô" (mouse / toque)
--   até o jogador mandar o robô pela primeira vez (o ímã coleta sozinho, não precisa de dica).

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Zonas = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Zonas"))
local Config = require(ReplicatedStorage.Shared:WaitForChild("Config"))
local Interface = script.Parent:WaitForChild("Interface")
local Estado = require(Interface:WaitForChild("Estado"))
local Textos = require(Interface:WaitForChild("Textos"))

local jogador = Players.LocalPlayer
local FONTE = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)

-- ===== linha até o destino (Beams encadeados no chão, com pulsos de luz correndo para lá) =====
local COR_LINHA = Color3.fromRGB(255, 200, 50)
local pastaLinha = Instance.new("Folder")
pastaLinha.Name = "LinhaGuia"
local ancoras: { BasePart } = {}
local feixes: { Beam } = {}

local function ancora(i: number): BasePart
	local a = ancoras[i]
	if not a then
		local p = Instance.new("Part")
		p.Name = "PontoLinhaGuia_" .. i
		p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
		p.Transparency = 1
		p.Size = Vector3.new(0.2, 0.2, 0.2)
		p.Parent = pastaLinha
		local at = Instance.new("Attachment")
		at.Name = "Ponto"
		at.Parent = p
		ancoras[i] = p
		a = p
	end
	return a :: BasePart
end

local function feixe(i: number): Beam
	local b = feixes[i]
	if not b then
		local novo = Instance.new("Beam")
		novo.Name = "TrechoLinhaGuia_" .. i
		novo.Color = ColorSequence.new(COR_LINHA)
		novo.LightEmission = 1
		novo.LightInfluence = 0
		novo.FaceCamera = true
		novo.Width0, novo.Width1 = 0.45, 0.45
		novo.Segments = 1
		novo.Parent = pastaLinha
		feixes[i] = novo
		b = novo
	end
	return b :: Beam
end

-- marcador no fim: anel pulsando no chão
local marcador = Instance.new("Part")
marcador.Name = "MarcadorDestinoGuia"
marcador.Anchored, marcador.CanCollide, marcador.CanQuery, marcador.CanTouch, marcador.CastShadow = true, false, false, false, false
marcador.Shape = Enum.PartType.Cylinder
marcador.Material = Enum.Material.Neon
marcador.Color = COR_LINHA
marcador.Size = Vector3.new(0.15, 6, 6)
marcador.Parent = pastaLinha

local raioChao = RaycastParams.new()
raioChao.FilterType = Enum.RaycastFilterType.Exclude

local function noChao(p: Vector3): Vector3
	local lista: { Instance } = { pastaLinha }
	local char = jogador.Character
	if char then
		table.insert(lista, char)
	end
	local comp = workspace:FindFirstChild("Companheiros")
	if comp then
		table.insert(lista, comp)
	end
	raioChao.FilterDescendantsInstances = lista
	-- começa um pouco acima do ponto (não do céu: senão bate em telhados)
	local hit = workspace:Raycast(p + Vector3.new(0, 4, 0), Vector3.new(0, -60, 0), raioChao)
	return (hit and hit.Position or p) + Vector3.new(0, 0.35, 0)
end

-- pulso de luz andando pela linha (transparência com uma faixa clara que corre)
local function pulso(t: number, deslocamento: number): NumberSequence
	local x = (t * 0.8 + deslocamento) % 1
	local pts = { NumberSequenceKeypoint.new(0, 0.35) }
	local a, b = math.max(0.001, x - 0.12), math.min(0.998, x + 0.12)
	if a > 0.002 then
		table.insert(pts, NumberSequenceKeypoint.new(a, 0.35))
	end
	table.insert(pts, NumberSequenceKeypoint.new(math.clamp(x, a + 0.0005, b - 0.0005), 0))
	if b < 0.997 then
		table.insert(pts, NumberSequenceKeypoint.new(b, 0.35))
	end
	table.insert(pts, NumberSequenceKeypoint.new(1, 0.35))
	return NumberSequence.new(pts)
end

local function esconderLinha()
	pastaLinha.Parent = nil
end

-- desenha a linha: jogador -> pontos -> destino
local function desenharLinha(pontos: { Vector3 }, t: number)
	pastaLinha.Parent = workspace
	for i, p in pontos do
		ancora(i).CFrame = CFrame.new(p)
	end
	for i = 1, #pontos - 1 do
		local b = feixe(i)
		b.Attachment0 = ancora(i):FindFirstChild("Ponto") :: Attachment
		b.Attachment1 = ancora(i + 1):FindFirstChild("Ponto") :: Attachment
		b.Enabled = true
		local comprimento = (pontos[i + 1] - pontos[i]).Magnitude
		b.Transparency = pulso(t, i * 0.37 + comprimento * 0.0)
	end
	for i = #pontos, #feixes do
		feixes[i].Enabled = false
	end
	local fim = pontos[#pontos]
	local k = (math.sin(t * 4) + 1) / 2
	marcador.Size = Vector3.new(0.15, 5 + k * 1.5, 5 + k * 1.5)
	marcador.Transparency = 0.25 + k * 0.4
	marcador.CFrame = CFrame.new(fim - Vector3.new(0, 0.2, 0)) * CFrame.Angles(0, 0, math.rad(90))
end

-- ===== dica do ímã =====
local dica: TextLabel? = nil
local function criarDica()
	local pg = jogador:WaitForChild("PlayerGui")
	local tela = Instance.new("ScreenGui")
	tela.Name = "GuiaDica"
	tela.ResetOnSpawn = false
	tela.DisplayOrder = 6
	tela.Parent = pg
	local t = Instance.new("TextLabel")
	t.Name = "DicaIma"
	t.AnchorPoint = Vector2.new(0.5, 1)
	t.Position = UDim2.new(0.5, 0, 1, -150)
	t.Size = UDim2.fromOffset(620, 40)
	t.BackgroundTransparency = 1
	t.FontFace = FONTE
	t.TextScaled = true
	t.TextColor3 = Color3.new(1, 1, 1)
	t.TextTransparency = 1
	t.Parent = tela
	local lim = Instance.new("UITextSizeConstraint")
	lim.MaxTextSize = 30
	lim.Parent = t
	local st = Instance.new("UIStroke")
	st.Thickness = 3
	st.Color = Color3.fromRGB(30, 28, 34)
	st.Transparency = 1
	st.Parent = t
	dica = t
end
criarDica()

local dicaVisivel = false
local function mostrarDica(sim: boolean)
	local t = dica
	if not t or sim == dicaVisivel then
		return
	end
	dicaVisivel = sim
	if sim then
		local chave = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled and "DicaTonelToque" or "DicaTonel"
		t.Text = Textos.t(chave)
	end
	TweenService:Create(t, TweenInfo.new(0.3), { TextTransparency = sim and 0 or 1 }):Play()
	TweenService:Create(t:FindFirstChildOfClass("UIStroke") :: UIStroke, TweenInfo.new(0.3), { Transparency = sim and 0 or 1 }):Play()
end

-- ===== destinos =====
local function plano(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- destinos publicados pelo servidor (não dependem do streaming do mapa)
local function destino(nome: string): Vector3?
	local v = ReplicatedStorage:GetAttribute("Destino" .. nome)
	return typeof(v) == "Vector3" and v or nil
end

-- Zona para onde a linha leva: a primeira zona LIBERADA que o jogador ainda não visitou.
local function zonaAlvo(): any?
	local liberadas = Estado.dados and Estado.dados.ZonasDesbloqueadas or { Zona1 = true }
	for _, r in Config.Regioes do
		if liberadas[r.Id] and not jogador:GetAttribute("Visitou_" .. r.Id) then
			return r
		end
	end
	return nil
end

-- caminho até a zona-alvo: corredor do HUB -> Zona1 -> portão 2 -> Zona2 -> ... (cadeia em linha reta).
-- Só os pontos À FRENTE do jogador nessa cadeia (projeção no eixo HUB -> Zona1).
local function caminho(raiz: BasePart, alvo: any): { Vector3 }?
	local z1 = destino("Zona_Zona1")
	if not z1 then
		return nil
	end
	local eixo = plano(z1 :: Vector3).Unit
	local pontos: { Vector3 } = {}
	local corredor = destino("Corredor")
	if corredor then
		table.insert(pontos, corredor)
	end
	for _, r in Config.Regioes do
		if r.Numero > 1 then
			local portao = destino("Portao_" .. r.Id)
			if portao then
				table.insert(pontos, portao)
			end
		end
		local centro = destino("Zona_" .. r.Id)
		if centro then
			table.insert(pontos, centro)
		end
		if r.Id == alvo.Id then
			break
		end
	end
	local progresso = plano(raiz.Position):Dot(eixo)
	local frente = {}
	for _, ponto in pontos do
		if plano(ponto):Dot(eixo) > progresso + 4 then
			table.insert(frente, ponto)
		end
	end
	return #frente > 0 and frente or nil
end

-- ===== botão Batalha pulsando =====
local pulsoBatalha: Tween? = nil
local function pulsarBatalha(sim: boolean)
	local hud = jogador.PlayerGui:FindFirstChild("HUD")
	local suporte = hud and hud:FindFirstChild("Suporte_Batalha")
	if not suporte then
		return
	end
	local escala = suporte:FindFirstChild("PulsoGuia") :: UIScale?
	if sim and not escala then
		local e = Instance.new("UIScale")
		e.Name = "PulsoGuia"
		e.Parent = suporte
		pulsoBatalha = TweenService:Create(e, TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Scale = 1.08 })
		;(pulsoBatalha :: Tween):Play()
	elseif not sim and escala then
		if pulsoBatalha then
			pulsoBatalha:Cancel()
			pulsoBatalha = nil
		end
		escala:Destroy()
	end
end


-- ===== seta na interface apontando para um botão do HUD =====
local telaSetas = Instance.new("ScreenGui")
telaSetas.Name = "GuiaSetas"
telaSetas.ResetOnSpawn = false
telaSetas.DisplayOrder = 7
telaSetas.Parent = jogador:WaitForChild("PlayerGui")
local seta = Instance.new("Frame")
seta.Name = "SetaBotao"
seta.AnchorPoint = Vector2.new(0, 0.5)
seta.Size = UDim2.fromOffset(330, 54)
seta.BackgroundTransparency = 1
seta.Visible = false
seta.Parent = telaSetas
local ponta = Instance.new("TextLabel")
ponta.Name = "Ponta"
ponta.Size = UDim2.fromOffset(54, 54)
ponta.BackgroundTransparency = 1
ponta.FontFace = FONTE
ponta.Text = "◀"
ponta.TextScaled = true
ponta.TextColor3 = Color3.fromRGB(255, 200, 40)
ponta.Parent = seta
local stPonta = Instance.new("UIStroke")
stPonta.Thickness = 3
stPonta.Color = Color3.fromRGB(40, 28, 20)
stPonta.Parent = ponta
local textoSeta = Instance.new("TextLabel")
textoSeta.Name = "Texto"
textoSeta.Position = UDim2.fromOffset(58, 6)
textoSeta.Size = UDim2.new(1, -58, 1, -12)
textoSeta.BackgroundTransparency = 0.1
textoSeta.BackgroundColor3 = Color3.fromRGB(26, 49, 54)
local curva = Instance.new("UICorner")
curva.CornerRadius = UDim.new(0, 6)
curva.Parent = textoSeta
local margem = Instance.new("UIPadding")
margem.PaddingLeft = UDim.new(0, 9)
margem.PaddingRight = UDim.new(0, 9)
margem.Parent = textoSeta
textoSeta.FontFace = FONTE
textoSeta.TextScaled = true
textoSeta.TextXAlignment = Enum.TextXAlignment.Left
textoSeta.TextColor3 = Color3.new(1, 1, 1)
textoSeta.Parent = seta
local stTexto = Instance.new("UIStroke")
stTexto.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
stTexto.Thickness = 1.5
stTexto.Color = Color3.fromRGB(225, 178, 95)
stTexto.Parent = textoSeta

local function apontarBotao(nome: string?, chave: string?)
	local hud = jogador.PlayerGui:FindFirstChild("HUD")
	local suporte = nome and hud and hud:FindFirstChild("Suporte_" .. nome) :: GuiObject?
	if not suporte or not hud.Enabled then
		seta.Visible = false
		return
	end
	local s = suporte :: GuiObject
	textoSeta.Text = Textos.t(chave :: string)
	local balanco = math.abs(math.sin(os.clock() * 5)) * 14
	seta.Position = UDim2.fromOffset(s.AbsolutePosition.X + s.AbsoluteSize.X + 6 + balanco, s.AbsolutePosition.Y + s.AbsoluteSize.Y / 2)
	seta.Visible = true
end


-- ===== laço =====
RunService.RenderStepped:Connect(function()
	local char = jogador.Character
	local raiz = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local missao = Estado.dados and Estado.dados.Missao
	local guia = missao and missao.Guia
	local ocupado = jogador:GetAttribute("EmBatalha") or jogador:GetAttribute("NaOficina")
	pulsarBatalha(guia == "Batalha" and not ocupado)
	-- setas na interface: só até o PRIMEIRO clique no botão (depois nunca mais; é só ajuda)
	if ocupado then
		apontarBotao(nil, nil)
	elseif guia == "Oficina" and not jogador:GetAttribute("ClicouOficina") then
		apontarBotao("Oficina", "SetaOficina")
	elseif not jogador:GetAttribute("ClicouLoja") and Estado.melhorCompra() ~= nil then
		-- já dá para comprar uma peça melhor que a equipada
		apontarBotao("Loja", "SetaLoja")
	else
		apontarBotao(nil, nil)
	end
	if not raiz or ocupado then
		esconderLinha()
		mostrarDica(false)
		return
	end
	local rz = raiz :: BasePart
	-- dica do tonel: na zona, até o jogador mandar o robô a primeira vez
	local naZona = Zonas.zonaEm(rz.Position) ~= nil
	mostrarDica(naZona and not jogador:GetAttribute("MandouRobo"))
	-- linha até a próxima zona liberada ainda não visitada (some depois de entrar nela)
	local aqui = Zonas.zonaEm(rz.Position)
	local liberadas = Estado.dados and Estado.dados.ZonasDesbloqueadas or {}
	local idAqui = aqui and tostring(aqui:GetAttribute("ZonaId")) or nil
	if idAqui and liberadas[idAqui] then
		jogador:SetAttribute("Visitou_" .. idAqui, true)
	end
	local alvo = zonaAlvo()
	local pontos = alvo and caminho(rz, alvo) or nil
	if not pontos then
		esconderLinha()
		return
	end
	-- começa nos PÉS (acompanha o pulo)
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local pes = rz.Position - Vector3.new(0, rz.Size.Y / 2 + (hum and hum.HipHeight or 2) - 0.2, 0)
	local lista = { pes }
	for _, ponto in pontos do
		table.insert(lista, noChao(ponto))
	end
	desenharLinha(lista, os.clock())
end)
