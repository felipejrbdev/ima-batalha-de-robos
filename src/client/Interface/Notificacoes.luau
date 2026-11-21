--!strict
-- Feedback durante a exploração (GDD 4.3 / 14.2):
-- • "+$N" flutuando na isca do ímã a cada sucata (cor muda com a classe).
-- • Avisos e cards em FILA (nunca empilhados): aparece um, some, aparece o próximo.
-- • Peça encontrada: a peça surge flutuando no centro do círculo do ímã + card embaixo.
-- • Subiu de nível: "LVL N!" em cima da cabeça.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Pecas = require(ReplicatedStorage.Shared.Pecas)
local Tema = require(script.Parent.Tema)
local Estado = require(script.Parent.Estado)

local criar = Tema.criar
local jogador = Players.LocalPlayer

local Notificacoes = {}

local tela: ScreenGui
local lista: Frame
local listaBaixo: Frame -- avisos embaixo (peça encontrada)
local MAX_AVISOS = 4

-- ===== Avisos (toasts) =====
local recentes: { [string]: number } = {}

-- ===== Sons das notificações =====
local SOM_NOTIFICACAO = "rbxassetid://104966020452219" -- todas, exceto subir de nível
local SOM_NIVEL = "rbxassetid://94685573732837"
-- som da animação "LVL N!" em cima da cabeça: COLE AQUI o id quando tiver (vazio = sem som)
local SOM_LVL = "rbxassetid://94685573732837"
local SoundService = game:GetService("SoundService")
local sonsProntos: { [string]: Sound } = {}
for _, id in { SOM_NOTIFICACAO, SOM_NIVEL } do
	local s = Instance.new("Sound")
	s.Name = "SomNotificacao"
	s.SoundId = id
	s.Volume = id == SOM_NOTIFICACAO and 0.56 or 0.7 -- notificação comum: 0,7 - 2 dB
	s.Parent = SoundService
	sonsProntos[id] = s
end
task.spawn(function()
	game:GetService("ContentProvider"):PreloadAsync({ sonsProntos[SOM_NOTIFICACAO], sonsProntos[SOM_NIVEL] })
end)
local function tocarSom(id: string)
	local s = sonsProntos[id]
	s.SoundGroup = SoundService:FindFirstChild("Efeitos") :: SoundGroup?
	s.TimePosition = 0
	s:Play()
end

-- ===== Fila: um aviso por vez =====
local fila: { () -> number } = {}
local filaRodando = false
local function enfileirar(mostrar: () -> number)
	table.insert(fila, mostrar)
	if filaRodando then
		return
	end
	filaRodando = true
	task.spawn(function()
		while #fila > 0 do
			local f = table.remove(fila, 1) :: () -> number
			local ok, duracao = pcall(f)
			task.wait((ok and duracao or 0) + 0.45) -- tempo na tela + saída
		end
		filaRodando = false
	end)
end

-- Aviso básico: só TEXTO (sem balão), com contorno escuro para ler em qualquer fundo.
local FONTE_AVISO = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local function mostrarAviso(icone: string, titulo: string, subtitulo: string?, cor: Color3?, duracao: number?)
	tocarSom(SOM_NOTIFICACAO)
	cor = cor or Tema.Cor.Amarelo
	local altura = subtitulo and 54 or 32
	local holder = criar("Frame", {
		Name = "Aviso",
		Size = UDim2.new(1, 0, 0, altura),
		BackgroundTransparency = 1,
		LayoutOrder = -math.floor(os.clock() * 1000),
		Parent = lista,
	})
	local function linha(nome: string, txt: string, y: number, alt: number, corTxt: Color3): TextLabel
		return criar("TextLabel", {
			Name = nome,
			Position = UDim2.fromOffset(0, y - 12),
			Size = UDim2.new(1, 0, 0, alt),
			BackgroundTransparency = 1,
			FontFace = FONTE_AVISO,
			Text = txt,
			TextSize = alt - 4,
			TextColor3 = corTxt,
			TextTransparency = 1,
			TextXAlignment = Enum.TextXAlignment.Center,
			Parent = holder,
		}, { criar("UIStroke", { Thickness = 2.5, Color = Color3.fromRGB(24, 22, 28), Transparency = 1 }) })
	end
	local textos = { linha("Titulo", (icone ~= "" and (icone .. " ") or "") .. titulo, 0, 32, cor :: Color3) }
	if subtitulo then
		table.insert(textos, linha("Subtitulo", subtitulo, 32, 22, Color3.new(1, 1, 1)))
	end
	for _, t in textos do
		TweenService:Create(t, TweenInfo.new(0.25, Enum.EasingStyle.Quad), { TextTransparency = 0, Position = t.Position + UDim2.fromOffset(0, 12) }):Play()
		TweenService:Create(t:FindFirstChildOfClass("UIStroke") :: UIStroke, TweenInfo.new(0.25), { Transparency = 0 }):Play()
	end
	-- limita a quantidade na tela
	local avisos = {}
	for _, c in lista:GetChildren() do
		if c:IsA("Frame") then
			table.insert(avisos, c)
		end
	end
	table.sort(avisos, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = MAX_AVISOS + 1, #avisos do
		avisos[i]:Destroy()
	end
	task.delay(duracao or 3.5, function()
		if not holder.Parent then
			return
		end
		for _, t in textos do
			TweenService:Create(t, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
			TweenService:Create(t:FindFirstChildOfClass("UIStroke") :: UIStroke, TweenInfo.new(0.35), { Transparency = 1 }):Play()
		end
		task.wait(0.36)
		holder:Destroy()
	end)
end

function Notificacoes.aviso(icone: string, titulo: string, subtitulo: string?, cor: Color3?, duracao: number?)
	-- não repete o mesmo aviso em seguida (ex.: "Mochila cheia!" a cada sucata)
	local agora = os.clock()
	if recentes[titulo] and agora - recentes[titulo] < (duracao or 3.5) + 4 then
		return
	end
	recentes[titulo] = agora
	enfileirar(function()
		mostrarAviso(icone, titulo, subtitulo, cor, duracao)
		return duracao or 3.5
	end)
end

-- ===== Cards de notificação (imagem NOTIFICACOES_ do criador) =====
-- Textos em px do card ORIGINAL recortado, medidos na referência: { x0, y0, x1, y1 } = caixa das letras.
local FONTE_CARD = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local X_FIM_TEXTO = 1180 -- antes das linhas diagonais do card

type Linha = { Texto: string, Caixa: { number }, Cor: Color3 }

local function mostrarCard(nome: string, img: { Id: string, Tamanho: Vector2 }, linhas: { Linha }, duracao: number, previaId: string?, som: string?, destino: Frame?)
	tocarSom(som or SOM_NOTIFICACAO)
	local W, H = img.Tamanho.X, img.Tamanho.Y
	local largura = 440
	local altura = largura * H / W
	local holder = criar("Frame", {
		Name = nome,
		Size = UDim2.new(1, 0, 0, altura),
		BackgroundTransparency = 1,
		LayoutOrder = -math.floor(os.clock() * 1000),
		Parent = destino or lista,
	})
	local card = criar("ImageLabel", {
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -30),
		Size = UDim2.fromOffset(largura, altura),
		BackgroundTransparency = 1,
		Image = img.Id,
		ScaleType = Enum.ScaleType.Fit,
		Parent = holder,
	})
	for i, l in linhas do
		local c = l.Caixa
		local alt = (c[4] - c[2]) * 1.25 -- caixa do texto um pouco maior que as letras (espaço da fonte)
		local centro = (c[2] + c[4]) / 2
		criar("TextLabel", {
			Name = "Linha" .. i,
			Position = UDim2.fromScale(c[1] / W, (centro - alt / 2) / H),
			Size = UDim2.fromScale((X_FIM_TEXTO - c[1]) / W, alt / H),
			BackgroundTransparency = 1,
			FontFace = FONTE_CARD,
			Text = l.Texto,
			TextScaled = true,
			TextColor3 = l.Cor,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = card,
		})
	end
	-- peça 3D girando no lugar do ícone (aviso de peça encontrada)
	if previaId then
		local molde = ReplicatedStorage:WaitForChild("ModelosRobo"):FindFirstChild(previaId) :: Model?
		if molde then
			local vp = criar("ViewportFrame", {
				Name = "PecaEncontrada3D",
				Position = UDim2.fromScale(92 / W, 22 / H),
				Size = UDim2.fromScale(216 / W, 240 / H),
				BackgroundTransparency = 1,
				Ambient = Color3.fromRGB(170, 168, 178),
				LightColor = Color3.fromRGB(255, 246, 236),
				LightDirection = Vector3.new(-0.5, -1, -0.7),
				Parent = card,
			})
			local mundo = criar("WorldModel", { Parent = vp })
			local m = molde:Clone()
			m:PivotTo(Pecas.poseIcone(previaId))
			m.Parent = mundo
			local cf, tam = m:GetBoundingBox()
			local raio = tam.Magnitude / 2
			local cam = criar("Camera", { FieldOfView = 30, Parent = vp })
			vp.CurrentCamera = cam
			local dist = raio / math.tan(math.rad(15)) * 1.05
			local ang = math.rad(160) -- começa mostrando a frente da peça
			local con = game:GetService("RunService").RenderStepped:Connect(function(dt)
				ang += dt * 1.2
				cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(math.sin(ang) * dist, raio * 0.35, math.cos(ang) * dist), cf.Position)
			end)
			holder.Destroying:Connect(function()
				con:Disconnect()
			end)
		end
	end
	local escala = criar("UIScale", { Scale = 0.7, Parent = card })
	TweenService:Create(escala, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	TweenService:Create(card, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 0, 0) }):Play()
	task.delay(duracao, function()
		if not holder.Parent then
			return
		end
		TweenService:Create(card, TweenInfo.new(0.35), { ImageTransparency = 1, Position = UDim2.new(0.5, 0, 0, -20) }):Play()
		for _, t in card:GetChildren() do
			if t:IsA("TextLabel") then
				TweenService:Create(t, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
			elseif t:IsA("ViewportFrame") then
				TweenService:Create(t, TweenInfo.new(0.35), { ImageTransparency = 1 }):Play()
			end
		end
		task.wait(0.36)
		holder:Destroy()
	end)
end

-- cards também entram na fila
local function cardNotificacao(nome: string, img: { Id: string, Tamanho: Vector2 }, linhas: { Linha }, duracao: number, previaId: string?, som: string?, destino: Frame?)
	enfileirar(function()
		mostrarCard(nome, img, linhas, duracao, previaId, som, destino)
		return duracao
	end)
end

function Notificacoes.avisoPeca(p: Pecas.Peca, nova: boolean, id: string?)
	local Imagens = require(script.Parent.ImagensUI)
	local Textos = require(script.Parent.Textos)
	local r = Config.raridade(p.Raridade)
	-- nome na cor da raridade, escurecida para ler bem no card claro (Comum usa cinza-escuro)
	local corNome = p.Raridade == "Comum" and Color3.fromRGB(96, 96, 104) or r.Cor:Lerp(Color3.new(0, 0, 0), 0.35)
	cardNotificacao("AvisoPeca", Imagens.NotifPeca, {
		{ Texto = Textos.t("PecaEncontrada"), Caixa = { 399, 65, 1065, 136 }, Cor = Color3.fromRGB(32, 22, 22) },
		{ Texto = p.Nome .. (nova and " ★" or ""), Caixa = { 401, 146, 966, 198 }, Cor = corNome },
		{ Texto = Textos.t(p.Raridade) .. " · " .. Pecas.NomeSlot[p.Slot], Caixa = { 406, 208, 771, 246 }, Cor = Color3.fromRGB(80, 76, 76) },
	}, 4.5, id, nil, listaBaixo)
end

function Notificacoes.avisoMissao(objetivo: string)
	local Imagens = require(script.Parent.ImagensUI)
	local Textos = require(script.Parent.Textos)
	cardNotificacao("AvisoMissao", Imagens.NotifMissao, {
		{ Texto = Textos.t("MissaoConcluida"), Caixa = { 402, 77, 1159, 146 }, Cor = Color3.fromRGB(38, 120, 22) },
		{ Texto = objetivo, Caixa = { 401, 167, 874, 207 }, Cor = Color3.fromRGB(72, 68, 68) },
	}, 4)
end

function Notificacoes.avisoNivel(nivel: number)
	local Imagens = require(script.Parent.ImagensUI)
	local Textos = require(script.Parent.Textos)
	cardNotificacao("AvisoNivel", Imagens.NotifNivel, {
		{ Texto = Textos.t("NivelSubiu", nivel), Caixa = { 412, 76, 775, 149 }, Cor = Color3.fromRGB(226, 100, 16) },
		{ Texto = Textos.t("VoceSubiu"), Caixa = { 412, 167, 932, 208 }, Cor = Color3.fromRGB(60, 56, 56) },
	}, 4, nil, SOM_NIVEL)
end

-- ===== Aviso de nova área (imagem NOTIFICACAO_NOVAAREA_ do criador) =====
-- Coordenadas em px da imagem recortada (2017x406). Título azul e subtítulo cinza, como no desenho.
local function mostrarNovaArea(nome: string, numero: number?)
	tocarSom(SOM_NOTIFICACAO)
	local Imagens = require(script.Parent.ImagensUI)
	local Textos = require(script.Parent.Textos)
	local img = Imagens.NotificacaoNovaArea
	local W, H = img.Tamanho.X, img.Tamanho.Y
	local largura = 440
	local f = largura / W
	local altura = largura * H / W
	local FONTE = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
	local holder = criar("Frame", {
		Name = "AvisoNovaArea",
		Size = UDim2.new(1, 0, 0, altura),
		BackgroundTransparency = 1,
		LayoutOrder = -math.floor(os.clock() * 1000),
		Parent = lista,
	})
	local card = criar("ImageLabel", {
		Name = "CardNovaArea",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, -30),
		Size = UDim2.fromOffset(largura, altura),
		BackgroundTransparency = 1,
		Image = img.Id,
		ScaleType = Enum.ScaleType.Fit,
		Parent = holder,
	})
	-- texto com a altura das maiúsculas do desenho (título ≈ 81 px, subtítulo ≈ 54 px da imagem)
	local function linha(nomeObj: string, texto: string, capTopo: number, capBase: number, cor: Color3): TextLabel
		local tamanho = math.floor((capBase - capTopo) * f / 0.70 + 0.5)
		local alt = tamanho * 1.3 / f
		local centro = (capTopo + capBase) / 2
		return criar("TextLabel", {
			Name = nomeObj,
			Position = UDim2.fromScale(390 / W, (centro - alt / 2) / H),
			Size = UDim2.fromScale((1758 - 390) / W, alt / H),
			BackgroundTransparency = 1,
			FontFace = FONTE,
			Text = texto,
			TextScaled = true,
			TextColor3 = cor,
			TextXAlignment = Enum.TextXAlignment.Left,
			Parent = card,
		}, { criar("UITextSizeConstraint", { MaxTextSize = tamanho }) })
	end
	linha("Titulo", Textos.t("NovaArea", nome), 102, 183, Color3.fromRGB(14, 63, 158))
	if numero then
		linha("Subtitulo", Textos.t("ZonaDescoberta", numero), 238, 292, Color3.fromRGB(72, 68, 68))
	end
	local escala = criar("UIScale", { Scale = 0.7, Parent = card })
	TweenService:Create(escala, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	TweenService:Create(card, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Position = UDim2.new(0.5, 0, 0, 0) }):Play()
	task.delay(5, function()
		if not holder.Parent then
			return
		end
		TweenService:Create(card, TweenInfo.new(0.35), { ImageTransparency = 1, Position = UDim2.new(0.5, 0, 0, -20) }):Play()
		for _, t in card:GetChildren() do
			if t:IsA("TextLabel") then
				TweenService:Create(t, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
			end
		end
		task.wait(0.36)
		holder:Destroy()
	end)
end

function Notificacoes.avisoNovaArea(nome: string, numero: number?)
	enfileirar(function()
		mostrarNovaArea(nome, numero)
		return 5
	end)
end

-- ===== "+$N" flutuante na isca do ímã =====
local function pontaDoIma(): Attachment?
	local char = jogador.Character
	local mochila = char and char:FindFirstChild("MochilaIma")
	return mochila and mochila:FindFirstChild("PontaIma", true) :: Attachment?
end

function Notificacoes.dinheiroFlutuante(valor: number, classe: string)
	if not Estado.config.DinheiroFlutuante then
		return
	end
	local ponta = pontaDoIma()
	if not ponta then
		return
	end
	local cor = classe == "Comum" and Tema.Cor.Dinheiro or Color3.fromRGB(110, 220, 255)
	local bb = criar("BillboardGui", {
		Name = "DinheiroFlutuante",
		Adornee = ponta.Parent,
		Size = UDim2.fromOffset(120, 44),
		StudsOffsetWorldSpace = Vector3.new((math.random() - 0.5) * 2, 1, (math.random() - 0.5) * 2),
		AlwaysOnTop = true,
		LightInfluence = 0,
		Parent = tela.Parent, -- BillboardGui precisa estar direto no PlayerGui
	})
	local t = Tema.texto({
		Name = "Valor",
		Text = "+" .. Tema.formatarDinheiro(valor),
		TextColor3 = cor,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Max = classe == "Comum" and 26 or 34,
		Parent = bb,
	})
	local contorno = t:FindFirstChild("ContornoTexto") :: UIStroke?
	if contorno then
		contorno.Color = Color3.new(0, 0, 0) -- contorno preto para ler bem sobre o cenário
		contorno.Transparency = 0
	end
	local escala = criar("UIScale", { Scale = 0.4, Parent = t })
	TweenService:Create(escala, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	TweenService:Create(bb, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { StudsOffsetWorldSpace = bb.StudsOffsetWorldSpace + Vector3.new(0, 3, 0) }):Play()
	task.delay(0.45, function()
		TweenService:Create(t, TweenInfo.new(0.45), { TextTransparency = 1 }):Play()
		local st = t:FindFirstChild("ContornoTexto")
		if st then
			TweenService:Create(st, TweenInfo.new(0.45), { Transparency = 1 }):Play()
		end
	end)
	task.delay(0.95, function()
		bb:Destroy()
	end)
end

-- ===== Peça encontrada: a peça surge flutuando e girando no CENTRO DO CÍRCULO do ímã =====
-- (só para ele; fora da zona, na frente do jogador), com nome em cima e raridade embaixo.
-- Depois de ~3,6 s encolhe e voa para a mochila.
function Notificacoes.pecaFlutuante(id: string)
	local molde = ReplicatedStorage:WaitForChild("ModelosRobo"):FindFirstChild(id) :: Model?
	local char = jogador.Character
	local raiz = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not molde or not raiz then
		return
	end
	local m = molde:Clone()
	m:PivotTo(Pecas.poseIcone(id))
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored, d.CanCollide, d.CanQuery, d.CanTouch = true, false, false, false
			if d.Name == "Encaixe" then
				d.Transparency = 1
			end
		end
	end
	-- tamanho uniforme (médio-grande, ~4 studs) e centro no meio da caixa
	local TAM = 4
	local cf, tam = m:GetBoundingBox()
	local maior = math.max(tam.X, tam.Y, tam.Z)
	m:ScaleTo(m:GetScale() * (TAM / math.max(maior, 0.1)))
	cf = m:GetBoundingBox()
	local deslocCentro = m:GetPivot():ToObjectSpace(cf) -- pivô -> centro
	local brilho = Instance.new("Highlight")
	brilho.FillColor = Color3.fromRGB(255, 230, 140)
	brilho.OutlineColor = Color3.new(1, 1, 1)
	brilho.FillTransparency = 0.2
	brilho.Parent = m
	local luz = Instance.new("PointLight")
	luz.Color = Color3.fromRGB(255, 220, 140)
	luz.Range = 10
	luz.Brightness = 2
	luz.Parent = m:FindFirstChildWhichIsA("BasePart")
	TweenService:Create(brilho, TweenInfo.new(0.8), { FillTransparency = 0.85 }):Play()
	local t0 = os.clock()
	local acabou = false
	local escala = 0
	local centroIma = jogador:GetAttribute("CentroIma") :: Vector3?
	local fixo = centroIma and (centroIma + Vector3.new(0, 3.4, 0)) or nil
	-- textos: nome EM CIMA e "raridade · slot" EMBAIXO, na cor da raridade (comum = quase branco,
	-- quanto mais rara mais colorida). Presos a pontos invisíveis que andam junto com a peça.
	local dadosPeca = Pecas.obter(id)
	local Textos = require(script.Parent.Textos)
	local ordem, total = 1, #Config.Raridades
	for i, r in Config.Raridades do
		if dadosPeca and r.Nome == dadosPeca.Raridade then
			ordem = i
		end
	end
	local corRar = Config.raridade(dadosPeca and dadosPeca.Raridade or "Comum").Cor
	local cor = Color3.new(1, 1, 1):Lerp(corRar, 0.3 + 0.7 * (ordem - 1) / math.max(1, total - 1))
	local pontos = {}
	local guis = {}
	local function rotulo(nome: string, texto: string, tamanhoTexto: number): BasePart
		local pt = Instance.new("Part")
		pt.Name = nome
		pt.Anchored, pt.CanCollide, pt.CanQuery, pt.CanTouch, pt.Transparency = true, false, false, false, 1
		pt.Size = Vector3.new(0.1, 0.1, 0.1)
		pt.Parent = workspace
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromScale(10, tamanhoTexto)
		bb.AlwaysOnTop = true
		bb.LightInfluence = 0
		bb.Adornee = pt
		bb.Parent = jogador:WaitForChild("PlayerGui")
		local t = Instance.new("TextLabel")
		t.Size = UDim2.fromScale(1, 1)
		t.BackgroundTransparency = 1
		t.FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
		t.TextScaled = true
		t.Text = texto
		t.TextColor3 = cor
		t.TextTransparency = 1
		t.Parent = bb
		local st = Instance.new("UIStroke")
		st.Thickness = 3
		st.Color = Color3.fromRGB(28, 22, 20)
		st.Transparency = 1
		st.Parent = t
		TweenService:Create(t, TweenInfo.new(0.3), { TextTransparency = 0 }):Play()
		TweenService:Create(st, TweenInfo.new(0.3), { Transparency = 0 }):Play()
		table.insert(pontos, pt)
		table.insert(guis, bb)
		return pt
	end
	-- som saindo da própria peça 3D (posicional)
	local base = m:FindFirstChildWhichIsA("BasePart")
	local somPeca: Sound? = nil
	if base then
		local som = Instance.new("Sound")
		som.Name = "SomPecaEncontrada"
		som.SoundId = "rbxassetid://123550533879679"
		som.Volume = 0.9
		som.RollOffMinDistance = 10
		som.RollOffMaxDistance = 120
		som.SoundGroup = SoundService:FindFirstChild("Efeitos") :: SoundGroup?
		som.Parent = base
		somPeca = som
	end
	local acima = rotulo("NomePecaFlutuante", dadosPeca and dadosPeca.Nome or id, 1.3)
	local abaixo = rotulo("InfoPecaFlutuante", dadosPeca and (Textos.t(dadosPeca.Raridade) .. " · " .. (Pecas.NomeSlot[dadosPeca.Slot] or "")) or "", 0.9)
	local function limparRotulos()
		for _, x in pontos do
			x:Destroy()
		end
		for _, x in guis do
			x:Destroy()
		end
	end
	local con: RBXScriptConnection
	con = game:GetService("RunService").RenderStepped:Connect(function(dt)
		local r = jogador.Character and jogador.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not r or acabou then
			con:Disconnect()
			m:Destroy()
			limparRotulos()
			return
		end
		local t = os.clock() - t0
		local frente = Vector3.new(r.CFrame.LookVector.X, 0, r.CFrame.LookVector.Z).Unit
		local centro = (fixo or (r.Position + frente * 5 + Vector3.new(0, 1.6, 0))) + Vector3.new(0, math.sin(t * 3) * 0.25, 0)
		local giro = CFrame.Angles(0, t * 2.4, 0)
		-- entra crescendo com um pulinho; no fim encolhe e voa para a mochila
		if t < 0.35 then
			escala = 1.25 * TweenService:GetValue(t / 0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		elseif t < 3.6 then
			escala = 1 + 0.25 * math.max(0, 1 - (t - 0.35) * 4)
		else
			local k = math.clamp((t - 3.6) / 0.4, 0, 1)
			for _, g in guis do
				g.Enabled = false
			end
			escala = 1 - k
			local mochila = jogador.Character and jogador.Character:FindFirstChild("MochilaIma")
			local ponta = mochila and mochila:FindFirstChild("PontaIma", true) :: Attachment?
			local fim = ponta and ponta.WorldPosition or r.Position
			centro = centro:Lerp(fim, k * k)
			if k >= 1 then
				acabou = true
				con:Disconnect()
				m:Destroy()
				limparRotulos()
				return
			end
		end
		local alvo = CFrame.new(centro) * giro
		acima.CFrame = CFrame.new(centro + Vector3.new(0, TAM * 0.5 * escala + 1.0, 0))
		abaixo.CFrame = CFrame.new(centro - Vector3.new(0, TAM * 0.5 * escala + 0.7, 0))
		m:PivotTo(alvo * deslocCentro:Inverse())
		local s = math.max(escala, 0.01)
		if math.abs(m:GetScale() - s * (TAM / math.max(maior, 0.1))) > 0.01 then
			m:ScaleTo(s * (TAM / math.max(maior, 0.1)))
		end
		-- só entra no mundo depois de posicionada (senão pisca na origem do mapa)
		if not m.Parent then
			m.Parent = workspace
			if somPeca then
				somPeca:Play() -- toca da peça, já no lugar
			end
		end
	end)
end

-- ===== Subiu de nível: "LVL N!" pulando em cima da cabeça (só o jogador vê) =====
function Notificacoes.animacaoNivel(nivel: number)
	local char = jogador.Character
	local cabeca = char and char:FindFirstChild("Head") :: BasePart?
	if not cabeca then
		return
	end
	if SOM_LVL ~= "" then
		local som = Instance.new("Sound")
		som.SoundId = SOM_LVL
		som.Volume = 0.8
		som.SoundGroup = SoundService:FindFirstChild("Efeitos") :: SoundGroup?
		som.Parent = SoundService
		som:Play()
		som.Ended:Once(function()
			som:Destroy()
		end)
	end
	local bb = criar("BillboardGui", {
		Name = "LevelUp",
		Adornee = cabeca,
		Size = UDim2.fromOffset(260, 110),
		StudsOffsetWorldSpace = Vector3.new(0, 2.2, 0),
		AlwaysOnTop = true,
		LightInfluence = 0,
		Parent = jogador:WaitForChild("PlayerGui"),
	})
	local txt = criar("TextLabel", {
		Name = "Texto",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 0.8),
		BackgroundTransparency = 1,
		FontFace = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold),
		Text = "LVL " .. nivel .. "!",
		TextScaled = true,
		TextColor3 = Color3.new(1, 1, 1),
		Rotation = -14,
		Parent = bb,
	})
	criar("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 240, 120), Color3.fromRGB(255, 130, 30)), Parent = txt })
	local contorno = criar("UIStroke", { Thickness = 4, Color = Color3.fromRGB(70, 30, 10), Parent = txt })
	local escala = criar("UIScale", { Scale = 0, Parent = txt })
	-- estrelinhas que estouram em volta
	for i = 1, 12 do
		local a = (i / 12) * math.pi * 2
		local e = criar("TextLabel", {
			Name = "Estrela_" .. i,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(26, 26),
			BackgroundTransparency = 1,
			Text = i % 2 == 0 and "★" or "✦",
			TextScaled = true,
			TextColor3 = i % 3 == 0 and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(255, 210, 60),
			Parent = bb,
		})
		local raio = 95 + (i % 3) * 18
		TweenService:Create(e, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.new(0.5, math.cos(a) * raio, 0.5, math.sin(a) * raio * 0.55),
			Rotation = 180,
			TextTransparency = 1,
		}):Play()
	end
	-- entra girando e pulando, balança, sobe e some
	TweenService:Create(escala, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1.15 }):Play()
	TweenService:Create(txt, TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Rotation = 6 }):Play()
	task.delay(0.45, function()
		TweenService:Create(escala, TweenInfo.new(0.25, Enum.EasingStyle.Sine), { Scale = 1 }):Play()
		TweenService:Create(txt, TweenInfo.new(0.5, Enum.EasingStyle.Elastic), { Rotation = 0 }):Play()
	end)
	task.delay(1.8, function()
		TweenService:Create(bb, TweenInfo.new(0.6, Enum.EasingStyle.Quad), { StudsOffsetWorldSpace = Vector3.new(0, 4.5, 0) }):Play()
		TweenService:Create(txt, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
		TweenService:Create(contorno, TweenInfo.new(0.6), { Transparency = 1 }):Play()
	end)
	task.delay(2.5, function()
		bb:Destroy()
	end)
end

-- ===== Tradução dos eventos do servidor =====
local function aoNotificar(tipo: string, dados: any)
	dados = dados or {}
	if tipo == "Dinheiro" then
		Notificacoes.dinheiroFlutuante(dados.Valor or 0, dados.Classe or "Comum")
	elseif tipo == "Peca" then
		local p = Pecas.obter(dados.Id)
		if p then
			Notificacoes.pecaFlutuante(dados.Id)
			Notificacoes.avisoPeca(p, dados.Nova == true, dados.Id)
		end
	elseif tipo == "MochilaQuaseCheia" then
		Notificacoes.aviso("⚠️", "Mochila quase cheia", string.format("%d/%d peças. Venda ou equipe peças na Oficina.", dados.NaMochila or 0, dados.Capacidade or 0), Tema.Cor.Amarelo, 4)
	elseif tipo == "MochilaCheia" then
		Notificacoes.aviso("⛔", "Mochila cheia!", "Você ainda ganha dinheiro, mas não recebe peças.", Tema.Cor.Vermelho, 5)
	elseif tipo == "Nivel" then
		Notificacoes.animacaoNivel(dados.Nivel)
	elseif tipo == "MissaoConcluida" then
		-- o card "Missão Atual" do HUD risca o objetivo e solta faíscas (ver HUD); aqui só o dinheiro
		if dados.Dinheiro then
			Notificacoes.dinheiroFlutuante(dados.Dinheiro, "Incomum")
		end
	elseif tipo == "ZonaLiberada" then
		local Textos = require(script.Parent.Textos)
		Notificacoes.aviso("🔓", string.format(Textos.t("ZonaLiberada"), dados.Numero or 0), tostring(dados.Nome or ""), Tema.Cor.Verde, 4)
	elseif tipo == "BracosFracos" then
		local Textos = require(script.Parent.Textos)
		Notificacoes.aviso("🤖", Textos.t("BracosFracos"), Textos.t("BracosFracosDica"), Tema.Cor.Amarelo, 5)
	elseif tipo == "Evento" then
		Notificacoes.aviso(dados.Icone or "📣", dados.Titulo or "Evento!", dados.Texto, dados.Cor or Tema.Cor.Amarelo, dados.Duracao or 6)
	end
end

function Notificacoes.iniciar(pai: PlayerGui)
	tela = criar("ScreenGui", {
		Name = "Notificacoes",
		ResetOnSpawn = false,
		DisplayOrder = 20,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = pai,
	})
	lista = criar("Frame", {
		Name = "ListaAvisos",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 44),
		Size = UDim2.fromOffset(440, 300),
		BackgroundTransparency = 1,
		Parent = tela,
	})
	Tema.escalarComTela(criar("UIScale", { Name = "EscalaTela", Parent = lista }))
	criar("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, Parent = lista })
	-- embaixo, no meio (peça encontrada: fica logo abaixo da peça flutuando)
	listaBaixo = criar("Frame", {
		Name = "ListaAvisosBaixo",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -120),
		Size = UDim2.fromOffset(440, 300),
		BackgroundTransparency = 1,
		Parent = tela,
	})
	Tema.escalarComTela(criar("UIScale", { Name = "EscalaTela", Parent = listaBaixo }))
	criar("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Center, VerticalAlignment = Enum.VerticalAlignment.Bottom, Parent = listaBaixo })
	local remotos = ReplicatedStorage:WaitForChild("Remotos")
	;(remotos:WaitForChild("Notificar") :: RemoteEvent).OnClientEvent:Connect(aoNotificar)
end

function Notificacoes.tela(): ScreenGui
	return tela
end

return Notificacoes
