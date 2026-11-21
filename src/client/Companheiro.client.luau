--!strict
-- Robô COMPANHEIRO: cada jogador anda com o próprio robô (as mesmas peças da Oficina/arena).
-- Desenhado aqui no cliente para TODOS os jogadores (peças vêm dos atributos Robo<Slot> do Player),
-- então não custa rede por quadro. O servidor só decide o alvo (Player.AlvoRobo) e os socos (RoboGolpe).
-- • Ao entrar no jogo, MATERIALIZA ao lado do dono (~2 s: coluna de luz, anel, aparece de baixo para cima).
-- • Segue o dono (ao lado direito, sem tapar a câmera), correndo mais rápido quanto mais longe estiver.
-- • Tonel: o dono CLICA num tonel (de qualquer distância); o robô corre até ele e soca até quebrar.
-- • Cada tonel mostra o nome e a vida em cima.
-- • VÁRIOS robôs por jogador: os robôs "ajudando" (atributo RobosAtivos, JSON do servidor) seguem o dono
--   em formação e vão todos juntos ao tonel clicado, cada um num lado dele.
-- • Robô do kit inicial é "capenga" (0..1): faíscas, olho piscando, engasgos e manqueira.
--   Os defeitos são só visuais (carisma) e somem conforme o jogador troca as peças.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Pecas = require(ReplicatedStorage.Shared:WaitForChild("Pecas"))
local RoboAnimado = require(script.Parent:WaitForChild("Interface"):WaitForChild("RoboAnimado"))

local remotos = ReplicatedStorage:WaitForChild("Remotos")
local modelosRobo = ReplicatedStorage:WaitForChild("ModelosRobo")
local jogadorLocal = Players.LocalPlayer

local ESCALA = Config.Companheiro.Escala
local DIST_VISIVEL = Config.Companheiro.DistanciaVisivel
local SOM_IMPACTO = "rbxassetid://73017470510324"
local SOM_BIP = "rbxassetid://123706248186360"
local RAIO_TONEL = 4.2 -- distância do centro do tonel para socar (tonel tem raio ~2)
local Textos = require(script.Parent:WaitForChild("Interface"):WaitForChild("Textos"))
local FONTE = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)

local pasta = Instance.new("Folder")
pasta.Name = "Companheiros"
pasta.Parent = workspace

type Robo = {
	Dono: Player,
	Id: string,
	Indice: number, -- posição na formação (1 = o principal)
	Capenga: number,
	Modelo: Model,
	Rig: any,
	Assinatura: string,
	Pos: Vector3,
	Olhar: Vector3,
	Armado: boolean,
	Olhos: { BasePart },
	Faisca: ParticleEmitter?,
	AtqId: string?,
	AtqT0: number?,
	EngasgoAte: number,
	PiscaAte: number,
	ProxBip: number,
	OlharDonoAte: number,
	Cabeca: number,
	Visivel: boolean,
	Nasceu: boolean, -- já fez a materialização
}
local robos: { [string]: Robo } = {} -- chave = UserId|IdDoRobo
local sujos: { [Player]: boolean } = {}
local HttpService = game:GetService("HttpService")

-- posição de cada robô na formação em volta do dono (espaço local do personagem)
local FORMACAO = {
	Vector3.new(4.4, -3, 0.6), Vector3.new(-4.4, -3, 0.6), Vector3.new(4.6, -3, 5.5), Vector3.new(-4.6, -3, 5.5),
	Vector3.new(0, -3, 7.5), Vector3.new(8.5, -3, 3), Vector3.new(-8.5, -3, 3), Vector3.new(8.5, -3, 8),
	Vector3.new(-8.5, -3, 8), Vector3.new(0, -3, 12),
}
local function ofsFormacao(i: number): CFrame
	local v = FORMACAO[((i - 1) % #FORMACAO) + 1]
	return CFrame.new(v)
end

local function meusRobos(j: Player): { Robo }
	local l = {}
	for _, r in robos do
		if r.Dono == j then
			table.insert(l, r)
		end
	end
	table.sort(l, function(a, b)
		return a.Indice < b.Indice
	end)
	return l
end

-- ===== montagem (mesma regra da arena: arma na mão direita) =====
local function assinatura(pecas: { [string]: string }): string
	local t = {}
	for _, slot in Pecas.Slots do
		table.insert(t, tostring(pecas[slot]))
	end
	return table.concat(t, "|")
end

local function montar(j: Player, info: any, indice: number): Robo?
	local pecasRobo = info.Pecas or {}
	local m = Instance.new("Model")
	m.Name = "Companheiro_" .. j.Name .. "_" .. indice
	local esq = (modelosRobo:WaitForChild("Esqueleto") :: Model):Clone()
	esq.Parent = m
	m.PrimaryPart = esq.PrimaryPart
	local raiz = esq.PrimaryPart :: BasePart
	local bracos: Model? = nil
	local cabeca: Model? = nil
	local tronco: Model? = nil
	for _, slot in Pecas.Slots do
		local id = pecasRobo[slot] :: string?
		local molde = id and modelosRobo:FindFirstChild(id) :: Model?
		local enc = (slot == "Arma" and bracos and bracos:FindFirstChild("EncaixeArma", true) or raiz:FindFirstChild("Encaixe_" .. slot)) :: Attachment?
		if molde and enc then
			local p = molde:Clone()
			p:PivotTo(enc.WorldCFrame)
			p.Parent = m
			if slot == "Bracos" then
				bracos = p
			elseif slot == "Cabeca" then
				cabeca = p
			elseif slot == "Tronco" then
				tronco = p
			end
		end
	end
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	m:ScaleTo(ESCALA)
	m:PivotTo(CFrame.new())
	-- olhos que piscam (partes neon da cabeça) e faíscas saindo do peito
	local olhos = {}
	if cabeca then
		for _, d in cabeca:GetDescendants() do
			if d:IsA("BasePart") and d.Material == Enum.Material.Neon then
				table.insert(olhos, d)
			end
		end
	end
	local faisca: ParticleEmitter? = nil
	local peito = tronco and tronco:FindFirstChildWhichIsA("BasePart")
	if peito then
		local e = Instance.new("ParticleEmitter")
		e.Name = "FaiscasDefeito"
		e.Enabled = false
		e.Color = ColorSequence.new(Color3.fromRGB(255, 240, 160), Color3.fromRGB(255, 140, 40))
		e.LightEmission = 1
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0) })
		e.Lifetime = NumberRange.new(0.15, 0.35)
		e.Speed = NumberRange.new(8, 14)
		e.SpreadAngle = Vector2.new(70, 70)
		e.Acceleration = Vector3.new(0, -40, 0)
		e.Parent = peito
		faisca = e
	end
	local rig = RoboAnimado.novo(m)
	local char = j.Character
	local raizChar = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local inicio = raizChar and (raizChar.CFrame * ofsFormacao(indice)).Position or Vector3.zero
	return {
		Dono = j,
		Id = info.Id,
		Indice = indice,
		Capenga = info.Capenga or 0,
		Modelo = m,
		Rig = rig,
		Assinatura = assinatura(pecasRobo),
		Pos = inicio,
		Olhar = Vector3.new(0, 0, -1),
		Armado = pecasRobo.Arma ~= nil,
		Olhos = olhos,
		Faisca = faisca,
		AtqId = nil,
		AtqT0 = nil,
		EngasgoAte = 0,
		PiscaAte = 0,
		ProxBip = os.clock() + math.random(4, 9),
		OlharDonoAte = 0,
		Cabeca = 0,
		Visivel = false,
		Nasceu = false,
	}
end

local function destruir(j: Player)
	for k, r in robos do
		if r.Dono == j then
			r.Modelo:Destroy()
			robos[k] = nil
		end
	end
end

-- cria / remonta / tira os robôs do jogador conforme o atributo RobosAtivos
local function sincronizar(j: Player)
	local ok, lista = pcall(function()
		return HttpService:JSONDecode((j:GetAttribute("RobosAtivos") :: string?) or "[]")
	end)
	if not ok or type(lista) ~= "table" then
		lista = {}
	end
	local manter = {}
	for i, info in lista do
		local k = j.UserId .. "|" .. tostring(info.Id)
		manter[k] = true
		local r = robos[k]
		if not r or r.Assinatura ~= assinatura(info.Pecas or {}) then
			local novo = montar(j, info, i)
			if novo then
				if r then
					novo.Pos, novo.Olhar = r.Pos, r.Olhar
					novo.Nasceu = r.Nasceu -- trocar peça não materializa de novo
					r.Modelo:Destroy()
				end
				robos[k] = novo
			end
		else
			r.Indice = i
			r.Capenga = info.Capenga or 0
		end
	end
	for k, r in robos do
		if r.Dono == j and not manter[k] then
			r.Modelo:Destroy()
			robos[k] = nil
		end
	end
end

local function observar(j: Player)
	j.AttributeChanged:Connect(function(nome)
		if nome == "RobosAtivos" then
			sujos[j] = true
		end
	end)
	sujos[j] = true
end
for _, j in Players:GetPlayers() do
	observar(j)
end
Players.PlayerAdded:Connect(observar)
Players.PlayerRemoving:Connect(function(j)
	destruir(j)
	sujos[j] = nil
end)

-- ===== efeitos =====
local function som(id: string, pos: Vector3, volume: number, tom: number)
	local cam = workspace.CurrentCamera
	if (cam.CFrame.Position - pos).Magnitude > 90 then
		return
	end
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
	p.Size = Vector3.one
	p.CFrame = CFrame.new(pos)
	p.Parent = workspace
	local s = Instance.new("Sound")
	s.SoundId = id
	s.Volume = volume
	s.PlaybackSpeed = tom
	s.RollOffMaxDistance = 90
	s.SoundGroup = SoundService:FindFirstChild("Efeitos") :: SoundGroup?
	s.Parent = p
	s:Play()
	task.delay(2, function()
		p:Destroy()
	end)
end

local function explosao(pos: Vector3, cor: Color3, qtd: number, vel: number, tamanho: number?)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
	p.Size = Vector3.one
	p.CFrame = CFrame.new(pos)
	p.Parent = workspace
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	e.Color = ColorSequence.new(Color3.new(1, 1, 1), cor)
	e.LightEmission = 0.8
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, tamanho or 0.5), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.25, 0.6)
	e.Speed = NumberRange.new(vel * 0.5, vel)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 3
	e.Acceleration = Vector3.new(0, -35, 0)
	e.Parent = p
	e:Emit(qtd)
	task.delay(1.2, function()
		p:Destroy()
	end)
end

local function textoMundo(pos: Vector3, txt: string, cor: Color3)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.Transparency = true, false, false, false, 1
	p.Size = Vector3.one
	p.CFrame = CFrame.new(pos)
	p.Parent = workspace
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(160, 50)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Parent = p
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = 1
	t.FontFace = FONTE
	t.TextScaled = true
	t.Text = txt
	t.TextColor3 = cor
	t.Parent = bb
	local st = Instance.new("UIStroke")
	st.Thickness = 2.5
	st.Parent = t
	TweenService:Create(bb, TweenInfo.new(0.8), { StudsOffsetWorldSpace = Vector3.new(0, 3, 0) }):Play()
	task.delay(0.5, function()
		TweenService:Create(t, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
		TweenService:Create(st, TweenInfo.new(0.3), { Transparency = 1 }):Play()
	end)
	task.delay(0.9, function()
		p:Destroy()
	end)
end

-- rótulo em cima de cada tonel: nome, vida (barra + número) e quanto dinheiro ele dá.
-- Tamanho em studs (cresce/diminui com a distância, como uma placa) e sempre por cima do cenário.
local rotulos: { [Model]: { Gui: BillboardGui, Fill: Frame, Numero: TextLabel } } = {}
local function atualizarRotulo(m: Model)
	local r = rotulos[m]
	if not r then
		return
	end
	local vida = math.max(0, (m:GetAttribute("Vida") :: number?) or 0)
	local max = math.max(1, (m:GetAttribute("VidaMax") :: number?) or 1)
	TweenService:Create(r.Fill, TweenInfo.new(0.15), { Size = UDim2.fromScale(math.clamp(vida / max, 0, 1), 1) }):Play()
	r.Numero.Text = string.format("%d / %d", vida, max)
end

local function textoRotulo(pai: Instance, nome: string, texto: string, y: number, alt: number, cor: Color3): TextLabel
	local t = Instance.new("TextLabel")
	t.Name = nome
	t.Position = UDim2.fromScale(0, y)
	t.Size = UDim2.fromScale(1, alt)
	t.BackgroundTransparency = 1
	t.FontFace = FONTE
	t.TextScaled = true
	t.Text = texto
	t.TextColor3 = cor
	t.Parent = pai
	local st = Instance.new("UIStroke")
	st.Thickness = 2
	st.Color = Color3.fromRGB(30, 22, 18)
	st.Parent = t
	return t
end

local function criarRotulo(m: Instance)
	if not m:IsA("Model") or rotulos[m] then
		return
	end
	local adorno = m:WaitForChild("CorpoTonel", 5) :: BasePart?
	if not adorno or not m.Parent then
		return
	end
	-- topo REAL do tonel (a parte mais alta: tampa/bocal), medido nas peças
	local topo = -math.huge
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") then
			local cf, s = p.CFrame, p.Size
			local meiaAltura = math.abs(cf.RightVector.Y) * s.X / 2 + math.abs(cf.UpVector.Y) * s.Y / 2 + math.abs(cf.LookVector.Y) * s.Z / 2
			topo = math.max(topo, cf.Position.Y + meiaAltura)
		end
	end
	local ALTURA = 3 -- studs
	local bb = Instance.new("BillboardGui")
	bb.Name = "RotuloTonel"
	bb.Size = UDim2.fromScale(6.5, ALTURA) -- em studs
	-- logo acima da tampa: preso a um PONTO do mundo (Attachment) bem em cima do centro do tonel.
	-- (o corpo é um cilindro girado 90°: prender o rótulo nele faria o "para cima" virar "para o lado")
	local ponto = Instance.new("Attachment")
	ponto.Name = "PontoRotulo"
	ponto.Parent = adorno
	-- centro do rótulo no centro da TAMPA: visto de cima fica exatamente no meio do tonel
	ponto.WorldCFrame = CFrame.new(adorno.Position.X, topo + 0.1, adorno.Position.Z)
	bb.AlwaysOnTop = true
	bb.MaxDistance = 320 -- dá para ver todos os tonéis da zona (210 de largura) mesmo de fora dela
	bb.LightInfluence = 0
	bb.Adornee = ponto
	bb.Parent = jogadorLocal:WaitForChild("PlayerGui")
	textoRotulo(bb, "Nome", Textos.t((m:GetAttribute("Tipo") :: string?) or "Tonel"), 0.3, 0.34, Color3.fromRGB(255, 228, 180))
	-- vida: barra com o número por cima
	local fundo = Instance.new("Frame")
	fundo.Name = "Vida"
	fundo.Position = UDim2.fromScale(0.08, 0.68)
	fundo.Size = UDim2.fromScale(0.84, 0.26)
	fundo.BackgroundColor3 = Color3.fromRGB(40, 38, 44)
	fundo.Parent = bb
	local c1 = Instance.new("UICorner")
	c1.CornerRadius = UDim.new(0.5, 0)
	c1.Parent = fundo
	local st = Instance.new("UIStroke")
	st.Thickness = 2
	st.Color = Color3.fromRGB(20, 20, 24)
	st.Parent = fundo
	local fill = Instance.new("Frame")
	fill.Name = "Preenchimento"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(235, 70, 55)
	fill.Parent = fundo
	local c2 = Instance.new("UICorner")
	c2.CornerRadius = UDim.new(0.5, 0)
	c2.Parent = fill
	local numero = textoRotulo(fundo, "Numero", "", 0, 1, Color3.new(1, 1, 1))
	numero.ZIndex = 3
	-- dinheiro fixo do tonel
	local dinheiro = (m:GetAttribute("Dinheiro") :: number?) or 0
	textoRotulo(bb, "Dinheiro", Config.dinheiro(dinheiro), 0, 0.3, Color3.fromRGB(110, 235, 90))
	rotulos[m] = { Gui = bb, Fill = fill, Numero = numero }
	atualizarRotulo(m)
	m:GetAttributeChangedSignal("Vida"):Connect(function()
		atualizarRotulo(m)
	end)
	m.AncestryChanged:Connect(function()
		if not m.Parent then
			bb:Destroy()
			rotulos[m] = nil
		end
	end)
end

task.spawn(function()
	local pastaToneis = workspace:WaitForChild("SucatasGrandes")
	for _, m in pastaToneis:GetChildren() do
		task.spawn(criarRotulo, m)
	end
	pastaToneis.ChildAdded:Connect(function(m)
		task.spawn(criarRotulo, m)
	end)
end)

-- ===== materialização (robô surgindo do lado do dono) =====
local function materializar(r: Robo)
	local m = r.Modelo
	local pos = r.Pos
	local partes = {}
	local yMin, yMax = math.huge, -math.huge
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = 1
			table.insert(partes, d)
			yMin = math.min(yMin, d.Position.Y)
			yMax = math.max(yMax, d.Position.Y)
		end
	end
	local cor = Color3.fromRGB(110, 225, 255)
	-- coluna de luz
	local coluna = Instance.new("Part")
	coluna.Name = "ColunaTeleporte"
	coluna.Anchored, coluna.CanCollide, coluna.CanQuery, coluna.CanTouch, coluna.CastShadow = true, false, false, false, false
	coluna.Shape = Enum.PartType.Cylinder
	coluna.Material = Enum.Material.Neon
	coluna.Color = cor
	coluna.Transparency = 0.35
	coluna.Size = Vector3.new(14, 0.2, 0.2)
	coluna.CFrame = CFrame.new(pos + Vector3.new(0, 7, 0)) * CFrame.Angles(0, 0, math.rad(90))
	coluna.Parent = workspace
	TweenService:Create(coluna, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = Vector3.new(14, 4.2, 4.2) }):Play()
	-- anel no chão
	local anel = Instance.new("Part")
	anel.Name = "AnelTeleporte"
	anel.Anchored, anel.CanCollide, anel.CanQuery, anel.CanTouch, anel.CastShadow = true, false, false, false, false
	anel.Shape = Enum.PartType.Cylinder
	anel.Material = Enum.Material.Neon
	anel.Color = cor
	anel.Transparency = 0.2
	anel.Size = Vector3.new(0.1, 1, 1)
	anel.CFrame = CFrame.new(pos + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.rad(90))
	anel.Parent = workspace
	TweenService:Create(anel, TweenInfo.new(1.6, Enum.EasingStyle.Quad), { Size = Vector3.new(0.1, 9, 9), Transparency = 1 }):Play()
	explosao(pos + Vector3.new(0, 3, 0), cor, 40, 14, 0.4)
	som(SOM_BIP, pos + Vector3.new(0, 3, 0), 0.4, 0.8)
	local brilho = Instance.new("Highlight")
	brilho.FillColor = cor
	brilho.OutlineColor = Color3.new(1, 1, 1)
	brilho.FillTransparency = 0.1
	brilho.OutlineTransparency = 0.2
	brilho.Parent = m
	-- o robô aparece de baixo para cima (~1.5 s), depois o brilho e a coluna somem
	local t0 = os.clock()
	local con: RBXScriptConnection
	con = RunService.RenderStepped:Connect(function()
		local k = math.clamp((os.clock() - t0 - 0.2) / 1.5, 0, 1)
		local corte = yMin + (yMax - yMin + 1) * k
		for _, d in partes do
			local abaixo = (corte - d.Position.Y) / 0.8
			d.LocalTransparencyModifier = 1 - math.clamp(abaixo, 0, 1)
		end
		if k >= 1 then
			con:Disconnect()
			for _, d in partes do
				d.LocalTransparencyModifier = 0
			end
			explosao(pos + Vector3.new(0, 3, 0), Color3.new(1, 1, 1), 25, 18, 0.3)
			TweenService:Create(brilho, TweenInfo.new(0.5), { FillTransparency = 1, OutlineTransparency = 1 }):Play()
			TweenService:Create(coluna, TweenInfo.new(0.4), { Size = Vector3.new(14, 0.1, 0.1), Transparency = 1 }):Play()
			task.delay(0.55, function()
				brilho:Destroy()
				coluna:Destroy()
				anel:Destroy()
			end)
		end
	end)
end

-- soco do robô (decidido no servidor)
;(remotos:WaitForChild("RoboGolpe") :: RemoteEvent).OnClientEvent:Connect(function(dono: Player, m: Model?, info: any)
	info = info or {}
	-- todos os robôs do dono que socaram (ou todos, se o servidor não disse quais)
	local quem = {}
	for _, id in (type(info.Robos) == "table" and info.Robos or {}) do
		quem[id] = true
	end
	local r: Robo? = nil
	for k, rb in meusRobos(dono) do
		if not info.Robos or quem[rb.Id] then
			-- cada um com um pequeno atraso, para não parecer sincronizado demais
			local atraso = (k - 1) * 0.07
			task.delay(atraso, function()
				rb.AtqId = (info.Mao == 1) == (k % 2 == 1) and "SocoEsq" or "SocoDir"
				rb.AtqT0 = os.clock() - 0.04
			end)
			r = r or rb
		end
	end
	local pos = (typeof(info.Pos) == "Vector3" and info.Pos or (m and m.Parent and m:GetPivot().Position)) :: Vector3?
	if not pos then
		return
	end
	local contato = pos + Vector3.new(0, 2.2, 0)
	if r then
		contato = r.Pos + (pos - r.Pos) * 0.55 + Vector3.new(0, 2.6, 0)
	end
	if info.Fraco then
		-- braço fraco demais: CLANG, o robô quica para trás
		explosao(contato, Color3.fromRGB(255, 230, 120), 14, 22, 0.3)
		som(SOM_IMPACTO, contato, 0.7, 1.6)
		textoMundo(contato + Vector3.new(0, 1.5, 0), "CLANG!", Color3.fromRGB(255, 230, 90))
		if r then
			task.delay(0.08, function()
				r.Rig:apanhar(1.2, "Alto")
			end)
		end
	elseif info.Quebrou then
		explosao(pos + Vector3.new(0, 2, 0), Color3.fromRGB(255, 170, 60), 45, 34, 0.7)
		explosao(pos + Vector3.new(0, 1, 0), Color3.fromRGB(150, 150, 160), 25, 18, 1.2)
		som(SOM_IMPACTO, pos, 1, 0.7)
		textoMundo(pos + Vector3.new(0, 4, 0), "CRASH!", Color3.fromRGB(255, 150, 50))
	else
		explosao(contato, Color3.fromRGB(255, 180, 70), 10, 18, 0.35)
		som(SOM_IMPACTO, contato, 0.55, 1.05 + math.random(-10, 10) / 100)

	end
end)

-- ===== clicar num tonel manda o robô (de qualquer distância) =====
local UserInputService = game:GetService("UserInputService")
local MandarRobo = remotos:WaitForChild("MandarRobo") :: RemoteEvent

local raioTonel = RaycastParams.new()
raioTonel.FilterType = Enum.RaycastFilterType.Include

-- contorno branco no tonel sob o mouse; laranja no tonel que o MEU robô está quebrando
local sobMouse = Instance.new("Highlight")
sobMouse.Name = "TonelSobMouse"
sobMouse.FillTransparency = 1
sobMouse.OutlineColor = Color3.new(1, 1, 1)
sobMouse.OutlineTransparency = 0.1
sobMouse.DepthMode = Enum.HighlightDepthMode.Occluded
sobMouse.Enabled = false
sobMouse.Parent = pasta
local meuAlvo = Instance.new("Highlight")
meuAlvo.Name = "TonelDoMeuRobo"
meuAlvo.FillColor = Color3.fromRGB(255, 160, 40)
meuAlvo.FillTransparency = 0.8
meuAlvo.OutlineColor = Color3.fromRGB(255, 160, 40)
meuAlvo.DepthMode = Enum.HighlightDepthMode.Occluded
meuAlvo.Enabled = false
meuAlvo.Parent = pasta

local function tonelNoRaio(raio: Ray): Model?
	local pastaToneis = workspace:FindFirstChild("SucatasGrandes")
	if not pastaToneis then
		return nil
	end
	raioTonel.FilterDescendantsInstances = { pastaToneis }
	local hit = workspace:Raycast(raio.Origin, raio.Direction * 500, raioTonel)
	local m = hit and hit.Instance:FindFirstAncestorOfClass("Model")
	if m and m.Parent == pastaToneis then
		return m
	end
	return nil
end

UserInputService.InputBegan:Connect(function(input, processado)
	if processado then
		return
	end
	if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then
		return
	end
	if jogadorLocal:GetAttribute("EmBatalha") or jogadorLocal:GetAttribute("NaOficina") then
		return
	end
	local cam = workspace.CurrentCamera
	local raio: Ray
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		-- mesma conta do contorno sob o mouse (coordenadas da viewport, com a barra do topo)
		local m = UserInputService:GetMouseLocation()
		raio = cam:ViewportPointToRay(m.X, m.Y)
	else
		raio = cam:ScreenPointToRay(input.Position.X, input.Position.Y)
	end
	local tonel = tonelNoRaio(raio)
	if tonel then
		MandarRobo:FireServer(tonel)
		jogadorLocal:SetAttribute("MandouRobo", true)
		-- resposta imediata: o contorno pisca
		meuAlvo.Adornee = tonel
		meuAlvo.Enabled = true
		meuAlvo.FillTransparency = 0.3
		TweenService:Create(meuAlvo, TweenInfo.new(0.4), { FillTransparency = 0.8 }):Play()
		local r = meusRobos(jogadorLocal)[1]
		if r then
			som(SOM_BIP, r.Pos + Vector3.new(0, 4, 0), 0.3, 2.2)
		end
	end
end)

RunService.RenderStepped:Connect(function()
	-- contorno sob o mouse (só com mouse)
	if UserInputService.MouseEnabled and not jogadorLocal:GetAttribute("EmBatalha") then
		local pos = UserInputService:GetMouseLocation()
		local tonel = tonelNoRaio(workspace.CurrentCamera:ViewportPointToRay(pos.X, pos.Y))
		sobMouse.Adornee = tonel
		sobMouse.Enabled = tonel ~= nil
	else
		sobMouse.Enabled = false
	end
	-- tonel que o meu robô está quebrando
	local v = jogadorLocal:FindFirstChild("AlvoRobo") :: ObjectValue?
	local alvo = v and v.Value
	if alvo and alvo.Parent then
		meuAlvo.Adornee = alvo
		meuAlvo.Enabled = true
	elseif meuAlvo.FillTransparency >= 0.79 then
		meuAlvo.Enabled = false
	end
end)

-- ===== laço =====
local raycast = RaycastParams.new()
raycast.FilterType = Enum.RaycastFilterType.Exclude
local proxFiltro = 0

local function atualizarFiltro()
	local lista: { Instance } = { pasta }
	local s = workspace:FindFirstChild("Sucatas")
	if s then
		table.insert(lista, s)
	end
	for _, j in Players:GetPlayers() do
		if j.Character then
			table.insert(lista, j.Character)
		end
	end
	raycast.FilterDescendantsInstances = lista
end

local function chao(p: Vector3, yAtual: number): number
	local hit = workspace:Raycast(Vector3.new(p.X, yAtual + 6, p.Z), Vector3.new(0, -30, 0), raycast)
	return hit and hit.Position.Y or yAtual
end

local function plano(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

RunService.RenderStepped:Connect(function(dt)
	dt = math.min(dt, 0.1)
	local agora = os.clock()
	local cam = workspace.CurrentCamera
	if agora > proxFiltro then
		proxFiltro = agora + 1
		atualizarFiltro()
	end
	-- remonta quem trocou de peças
	for j in sujos do
		sujos[j] = nil
		sincronizar(j)
	end
	for _, r in robos do
		local j = r.Dono
		local char = j.Character
		local raiz = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local escondido = raiz == nil or j:GetAttribute("EmBatalha") == true
		if escondido then
			if r.Visivel then
				r.Visivel = false
				r.Modelo.Parent = nil
			end
			if raiz then
				-- volta perto do dono quando reaparecer
				r.Pos = ((raiz :: BasePart).CFrame * ofsFormacao(r.Indice)).Position
			end
			continue
		end
		local rz = raiz :: BasePart
		-- primeira vez: nasce do lado do dono (materialização)
		if not r.Nasceu and (cam.CFrame.Position - rz.Position).Magnitude <= DIST_VISIVEL then
			r.Nasceu = true
			r.Visivel = true
			r.Modelo.Parent = pasta
			r.Pos = (rz.CFrame * ofsFormacao(r.Indice)).Position
			r.Pos = Vector3.new(r.Pos.X, chao(r.Pos, r.Pos.Y), r.Pos.Z)
			r.Olhar = plano(rz.CFrame.LookVector).Unit
			r.Rig:atualizar(CFrame.lookAt(r.Pos, r.Pos + r.Olhar), 1, agora, { Estado = "Livre" })
			r.EngasgoAte = agora + 1.8 -- fica parado enquanto se materializa
			materializar(r)
		end
		local capenga = r.Capenga
		-- destino: sucata grande (alvo do servidor) ou atrás do dono
		local alvoV = j:FindFirstChild("AlvoRobo") :: ObjectValue?
		local alvo = alvoV and alvoV.Value :: Instance?
		local destino: Vector3
		local olharPara: Vector3? = nil
		if alvo and alvo:IsA("Model") and alvo.Parent then
			local tp = alvo:GetPivot().Position
			-- cada robô num lado do tonel (o 1º do lado do dono, os outros girando em volta)
			local base0 = plano(rz.Position - tp)
			base0 = base0.Magnitude > 0.1 and base0.Unit or Vector3.new(1, 0, 0)
			local ANGULOS = { 0, 0.85, -0.85, 1.7, -1.7, 2.5, -2.5, 3.14, 1.25, -1.25 }
			local ang = ANGULOS[((r.Indice - 1) % #ANGULOS) + 1]
			local dir = CFrame.Angles(0, ang, 0):VectorToWorldSpace(base0)
			destino = tp + dir * RAIO_TONEL
			olharPara = tp
		else
			destino = (rz.CFrame * ofsFormacao(r.Indice)).Position
		end
		local delta = plano(destino - r.Pos)
		local dist = delta.Magnitude
		if dist > 220 then
			-- ficou muito para trás: aparece perto do dono
			r.Pos = destino
			delta, dist = Vector3.zero, 0
		end
		local vel = 0
		if agora >= r.EngasgoAte and dist > 0.5 then
			vel = math.clamp(dist * 2.5, 14, 80) -- longe = corre muito; perto = freia
			local passo = delta.Unit * math.min(vel * dt, dist)
			r.Pos += passo
		end
		local longe = (cam.CFrame.Position - r.Pos).Magnitude > DIST_VISIVEL
		if longe or not r.Nasceu then
			-- fora de vista: só anda (sem raio de chão e sem animar)
			r.Pos = Vector3.new(r.Pos.X, destino.Y, r.Pos.Z)
			if r.Visivel then
				r.Visivel = false
				r.Modelo.Parent = nil
			end
			continue
		end
		if not r.Visivel then
			r.Visivel = true
			r.Modelo.Parent = pasta
		end
		r.Pos = Vector3.new(r.Pos.X, chao(r.Pos, math.max(r.Pos.Y, rz.Position.Y - 3)), r.Pos.Z)
		-- direção do corpo
		local queroOlhar: Vector3
		if olharPara then
			queroOlhar = plano(olharPara - r.Pos)
		elseif vel > 1 then
			queroOlhar = delta
		else
			queroOlhar = plano(rz.CFrame.LookVector)
		end
		if queroOlhar.Magnitude > 0.01 then
			r.Olhar = r.Olhar:Lerp(queroOlhar.Unit, 1 - math.exp(-10 * dt))
		end
		local base = CFrame.lookAt(r.Pos, r.Pos + Vector3.new(r.Olhar.X, 0, r.Olhar.Z))
		-- personalidade: olha para o dono de vez em quando, bipa (só o meu), defeitos do kit
		if agora > r.ProxBip then
			r.ProxBip = agora + math.random(6, 13)
			r.OlharDonoAte = agora + 1.4
			if j == jogadorLocal and r.Indice == 1 then
				som(SOM_BIP, r.Pos + Vector3.new(0, 4, 0), 0.25, 1.7 + math.random() * 0.6)
			end
		end
		local cabecaAlvo = 0
		if agora < r.OlharDonoAte and not olharPara then
			local local3 = base:PointToObjectSpace(rz.Position)
			cabecaAlvo = math.clamp(math.atan2(-local3.X, -local3.Z), -1.1, 1.1)
		end
		r.Cabeca += (cabecaAlvo - r.Cabeca) * (1 - math.exp(-8 * dt))
		if capenga > 0 then
			if r.Faisca and math.random() < capenga * dt * 0.9 then
				r.Faisca:Emit(math.random(5, 10))
			end
			if vel > 2 and agora >= r.EngasgoAte and math.random() < capenga * dt * 0.12 then
				-- engasgo: para um instante, treme e segue
				r.EngasgoAte = agora + 0.45
				r.Rig:apanhar(0.7, "Baixo")
				if r.Faisca then
					r.Faisca:Emit(12)
				end
			end
			if agora >= r.PiscaAte and math.random() < capenga * dt * 1.5 then
				r.PiscaAte = agora + 0.06 + math.random() * 0.12
			end
		end
		local apagado = agora < r.PiscaAte
		for _, o in r.Olhos do
			o.Transparency = apagado and 0.85 or 0
		end
		r.Rig:atualizar(base, dt, agora, {
			Estado = "Livre",
			Andando = math.clamp(vel / 12, 0, 1.6),
			Armado = r.Armado,
			Ataque = r.AtqId,
			Pesado = false,
			Preparo = 0.1,
			AtqT = r.AtqT0 and (agora - r.AtqT0) or nil,
			Manca = capenga,
			Cabeca = r.Cabeca,
		})
	end
end)
