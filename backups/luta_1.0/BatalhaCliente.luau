--!strict
-- Batalha em TEMPO REAL no cliente.
-- • Arena: cópia local de ReplicatedStorage.ArenaBatalha (longe do mapa).
-- • O servidor simula (Shared.Combate) e manda o estado ~30x/s; aqui só desenhamos, suavizando.
-- • Controles: WASD/setas andar · Clique/J atacar (3 = combo) · Botão direito/K segurar = bloquear ·
--   Espaço/Shift esquivar · E/Q habilidade. Controle: analógico, X, L2/R1, A, Y. Toque: analógico + botões.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Pecas = require(ReplicatedStorage.Shared.Pecas)
local Combate = require(ReplicatedStorage.Shared.Combate)
local Tema = require(script.Parent.Tema)
local Textos = require(script.Parent.Textos)
local Notificacoes = require(script.Parent.Notificacoes)
local RoboAnimado = require(script.Parent.RoboAnimado)

local criar = Tema.criar
local jogador = Players.LocalPlayer
local remotos = ReplicatedStorage:WaitForChild("Remotos")
local modelosRobo = ReplicatedStorage:WaitForChild("ModelosRobo")

local BatalhaCliente = {}

local ESCALA_ROBO = 1.6
local SOM_IMPACTO = "rbxassetid://73017470510324"
local FONTE = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)
local COR = {
	Creme = Color3.fromRGB(244, 238, 230),
	Borda = Color3.fromRGB(52, 50, 58),
	Texto = Color3.fromRGB(32, 30, 34),
	Laranja = Color3.fromRGB(246, 150, 40),
	Vida = Color3.fromRGB(96, 206, 72),
	VidaInimigo = Color3.fromRGB(226, 72, 60),
	Energia = Color3.fromRGB(255, 206, 40),
	Trilho = Color3.fromRGB(62, 60, 66),
	Azul = Color3.fromRGB(80, 160, 240),
}

-- ===== Estado =====
local ativa = false
local terminou = false
local estado: any = nil
local arena: Model? = nil
local origem = Vector3.zero
local alturaPiso = 4
local robos: { [string]: Model } = {}
local vis: { [string]: any } = {} -- posição suavizada, estado anterior, etc.
local escudos: { [string]: BasePart } = {}
local conexoes: { RBXScriptConnection } = {}
local anterior: { [string]: any } = {}
local camAlvo: CFrame? = nil
local tremor = 0
local aoTerminar: (() -> ())? = nil

-- entrada
local teclas: { [Enum.KeyCode]: boolean } = {}
local bloqueandoMouse, bloqueandoBotao = false, false
local stick = Vector2.zero
local toque = Vector2.zero
local ultimoEnvio = 0
local ultimaEntrada = ""

-- ===== UI =====
local tela: ScreenGui
local transicao: Frame
local cards: { [string]: any } = {}
local rotuloTempo: TextLabel
local rotuloCentro: TextLabel
local rotuloCombo: TextLabel
local botoes: { [string]: any } = {}
local resultado: Frame
local joystick: Frame

local function texto(pai: Instance, nome: string, valor: string, pos: UDim2, tam: UDim2, max: number, alinhar: Enum.TextXAlignment?, cor: Color3?): TextLabel
	return criar("TextLabel", {
		Name = nome, Position = pos, Size = tam, BackgroundTransparency = 1, FontFace = FONTE, Text = valor,
		TextScaled = true, TextColor3 = cor or COR.Texto, TextXAlignment = alinhar or Enum.TextXAlignment.Left, ZIndex = 3, Parent = pai,
	}, { criar("UITextSizeConstraint", { MaxTextSize = max }) })
end

local function painel(pai: Instance, nome: string, pos: UDim2, tam: UDim2, ancora: Vector2?): Frame
	local f = criar("Frame", { Name = nome, AnchorPoint = ancora or Vector2.zero, Position = pos, Size = tam, BackgroundColor3 = COR.Creme, ZIndex = 2, Parent = pai })
	Tema.cantos(f, 14)
	Tema.contorno(f, COR.Borda, 4)
	criar("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(226, 220, 212)), Parent = f })
	local c = criar("Frame", { Name = "CantoLaranja", Position = UDim2.fromOffset(-5, -5), Size = UDim2.fromOffset(40, 22), BackgroundColor3 = COR.Laranja, ZIndex = 3, Parent = f })
	Tema.cantos(c, 8)
	Tema.contorno(c, COR.Borda, 3)
	return f
end

local function criarCard(lado: string, pos: UDim2, ancora: Vector2, corVida: Color3)
	local f = painel(tela, "Card_" .. lado, pos, UDim2.fromOffset(330, 104), ancora)
	Tema.escalarComTela(criar("UIScale", { Parent = f }))
	local nome = texto(f, "Nome", "", UDim2.fromOffset(44, 8), UDim2.new(1, -120, 0, 26), 22)
	local efeitos = texto(f, "Efeitos", "", UDim2.new(1, -86, 0, 8), UDim2.fromOffset(74, 26), 20, Enum.TextXAlignment.Right)
	local trilho = criar("Frame", { Name = "TrilhoVida", Position = UDim2.fromOffset(14, 40), Size = UDim2.new(1, -28, 0, 22), BackgroundColor3 = COR.Trilho, ZIndex = 3, Parent = f })
	Tema.cantos(trilho, 11)
	local rastro = criar("Frame", { Name = "Rastro", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(255, 236, 200), ZIndex = 3, Parent = trilho })
	Tema.cantos(rastro, 11)
	local vida = criar("Frame", { Name = "Vida", Size = UDim2.fromScale(1, 1), BackgroundColor3 = corVida, ZIndex = 4, Parent = trilho })
	Tema.cantos(vida, 11)
	local num = texto(trilho, "Numero", "", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 16, Enum.TextXAlignment.Center, Color3.new(1, 1, 1))
	num.ZIndex = 5
	criar("UIStroke", { Thickness = 1.5, Color = Color3.new(0, 0, 0), Parent = num })
	local energia = criar("Frame", { Name = "Energia", Position = UDim2.fromOffset(14, 70), Size = UDim2.new(1, -28, 0, 18), BackgroundTransparency = 1, ZIndex = 3, Parent = f })
	criar("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 5), Parent = energia })
	cards[lado] = { Nome = nome, Efeitos = efeitos, Vida = vida, Rastro = rastro, Num = num, Energia = energia, Pontos = {}, VidaAnt = -1 }
end

local function atualizarCard(lado: string, l: any)
	local c = cards[lado]
	c.Nome.Text = l.Nome
	if l.Vida ~= c.VidaAnt then
		c.VidaAnt = l.Vida
		local frac = math.clamp(l.Vida / math.max(1, l.VidaMax), 0, 1)
		TweenService:Create(c.Vida, TweenInfo.new(0.15), { Size = UDim2.fromScale(frac, 1) }):Play()
		TweenService:Create(c.Rastro, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = UDim2.fromScale(frac, 1) }):Play()
		c.Num.Text = string.format("%d / %d", l.Vida, l.VidaMax)
	end
	-- energia em pontos com preenchimento parcial
	if #c.Pontos ~= l.EnergiaMax then
		for _, p in c.Pontos do
			p.Frame:Destroy()
		end
		table.clear(c.Pontos)
		for i = 1, l.EnergiaMax do
			local p = criar("Frame", { Name = "Ponto_" .. i, Size = UDim2.fromOffset(28, 16), BackgroundColor3 = COR.Trilho, LayoutOrder = i, ZIndex = 3, Parent = c.Energia })
			Tema.cantos(p, 6)
			Tema.contorno(p, COR.Borda, 2)
			local fill = criar("Frame", { Name = "Carga", Size = UDim2.fromScale(0, 1), BackgroundColor3 = COR.Energia, ZIndex = 4, Parent = p })
			Tema.cantos(fill, 6)
			table.insert(c.Pontos, { Frame = p, Carga = fill })
		end
	end
	for i, p in c.Pontos do
		p.Carga.Size = UDim2.fromScale(math.clamp(l.Energia - (i - 1), 0, 1), 1)
	end
	local ef = {}
	if l.Bloq then
		table.insert(ef, "🛡️")
	end
	if l.Escudo then
		table.insert(ef, "🧲")
	end
	if l.Sobrecarga then
		table.insert(ef, "🔥")
	end
	if l.Lento then
		table.insert(ef, "🐌")
	end
	c.Efeitos.Text = table.concat(ef, "")
end

-- ===== Robôs / efeitos =====
local function montarRobo(pecas: { [string]: string }): Model
	local m = criar("Model", { Name = "Robo" })
	local esq = (modelosRobo:WaitForChild("Esqueleto") :: Model):Clone()
	esq.Parent = m
	m.PrimaryPart = esq.PrimaryPart
	local raiz = esq.PrimaryPart :: BasePart
	local bracos: Model? = nil
	for _, slot in Pecas.Slots do
		local id = pecas[slot]
		local molde = id and modelosRobo:FindFirstChild(id) :: Model?
		-- a arma vai na mão direita (EncaixeArma dos braços); o resto nos encaixes do esqueleto
		local enc = (slot == "Arma" and bracos and bracos:FindFirstChild("EncaixeArma", true) or raiz:FindFirstChild("Encaixe_" .. slot)) :: Attachment?
		if molde and enc then
			local p = molde:Clone()
			p:PivotTo(enc.WorldCFrame)
			p.Parent = m
			if slot == "Bracos" then
				bracos = p
			end
		end
	end
	m:ScaleTo(ESCALA_ROBO)
	return m
end

local function mundo(x: number, z: number): Vector3
	return Vector3.new(origem.X + x, alturaPiso, origem.Z + z)
end

local function som(id: string, volume: number?, tom: number?)
	local s = criar("Sound", { SoundId = id, Volume = volume or 0.7, PlaybackSpeed = tom or 1, SoundGroup = SoundService:FindFirstChild("Efeitos") :: SoundGroup?, Parent = SoundService })
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
end

local function faiscas(pos: Vector3, cor: Color3, qtd: number, velocidade: number?)
	if not arena then
		return
	end
	local p = criar("Part", { Anchored = true, CanCollide = false, CanQuery = false, Transparency = 1, Size = Vector3.one, CFrame = CFrame.new(pos), Parent = arena })
	local v = velocidade or 22
	local pe = criar("ParticleEmitter", {
		Enabled = false, Color = ColorSequence.new(Color3.new(1, 1, 1), cor), LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(0.2, 0.45), Speed = NumberRange.new(v * 0.6, v), SpreadAngle = Vector2.new(180, 180),
		Drag = 4, Acceleration = Vector3.new(0, -30, 0), Parent = p,
	})
	pe:Emit(qtd)
	task.delay(1, function()
		p:Destroy()
	end)
end

local function piscar(lado: string, cor: Color3)
	local r = robos[lado]
	if not r then
		return
	end
	local h = criar("Highlight", { FillColor = cor, FillTransparency = 0.25, OutlineTransparency = 1, DepthMode = Enum.HighlightDepthMode.Occluded, Parent = r })
	TweenService:Create(h, TweenInfo.new(0.3), { FillTransparency = 1 }):Play()
	task.delay(0.35, function()
		h:Destroy()
	end)
end

local function numeroFlutuante(lado: string, txt: string, cor: Color3, grande: boolean?)
	local r = robos[lado]
	if not r then
		return
	end
	local bb = criar("BillboardGui", { Size = UDim2.fromOffset(180, 64), StudsOffsetWorldSpace = Vector3.new(math.random(-15, 15) / 10, 11, 0), AlwaysOnTop = true, LightInfluence = 0, Adornee = r.PrimaryPart, Parent = jogador:WaitForChild("PlayerGui") })
	local t = texto(bb, "Valor", txt, UDim2.new(), UDim2.fromScale(1, 1), grande and 52 or 38, Enum.TextXAlignment.Center, cor)
	criar("UIStroke", { Thickness = 3, Color = Color3.new(0, 0, 0), Parent = t })
	local e = criar("UIScale", { Scale = 0.3, Parent = t })
	TweenService:Create(e, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	TweenService:Create(bb, TweenInfo.new(0.9, Enum.EasingStyle.Quad), { StudsOffsetWorldSpace = bb.StudsOffsetWorldSpace + Vector3.new(0, 4, 0) }):Play()
	task.delay(0.55, function()
		TweenService:Create(t, TweenInfo.new(0.35), { TextTransparency = 1 }):Play()
	end)
	task.delay(0.95, function()
		bb:Destroy()
	end)
end

local function imagemResidual(lado: string)
	local r = robos[lado]
	if not r or not arena then
		return
	end
	local c = r:Clone()
	for _, d in c:GetDescendants() do
		if d:IsA("BasePart") then
			d.Transparency = math.max(d.Transparency, 0.55)
			d.Material = Enum.Material.Neon
			d.Color = lado == "Jogador" and COR.Azul or COR.VidaInimigo
			d.CastShadow = false
		elseif d:IsA("Highlight") or d:IsA("Light") then
			d:Destroy()
		end
	end
	c.Parent = arena
	for _, d in c:GetDescendants() do
		if d:IsA("BasePart") then
			TweenService:Create(d, TweenInfo.new(0.35), { Transparency = 1 }):Play()
		end
	end
	task.delay(0.4, function()
		c:Destroy()
	end)
end

local function letreiro(txt: string, cor: Color3, duracao: number?)
	rotuloCentro.Text = txt
	rotuloCentro.TextColor3 = cor
	rotuloCentro.TextTransparency = 0
	local st = rotuloCentro:FindFirstChildOfClass("UIStroke")
	if st then
		st.Transparency = 0
	end
	local e = rotuloCentro:FindFirstChildOfClass("UIScale") :: UIScale
	e.Scale = 0.4
	TweenService:Create(e, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	local id = os.clock()
	rotuloCentro:SetAttribute("Id", id)
	task.delay(duracao or 0.8, function()
		if rotuloCentro:GetAttribute("Id") == id then
			TweenService:Create(rotuloCentro, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
			if st then
				TweenService:Create(st, TweenInfo.new(0.3), { Transparency = 1 }):Play()
			end
		end
	end)
end

local function processarEvento(ev: any)
	local de = ev.De == "A" and "Jogador" or "Inimigo"
	local outro = de == "Jogador" and "Inimigo" or "Jogador"
	if ev.T == "Golpe" then
		local alvo = vis[outro]
		if not alvo then
			return
		end
		local pos = mundo(alvo.X, alvo.Z) + Vector3.new(0, 6, 0)
		local forte = ev.Hab ~= nil or ev.Combo == 3
		local cor = (ev.Bloqueio or ev.Escudo) and COR.Azul or Color3.fromRGB(255, 160, 50)
		faiscas(pos, cor, forte and 40 or 18, forte and 30 or 20)
		piscar(outro, (ev.Bloqueio or ev.Escudo) and COR.Azul or Color3.new(1, 0.15, 0.15))
		som(SOM_IMPACTO, forte and 0.9 or 0.55, forte and 0.85 or (1 + math.random(-10, 10) / 100))
		tremor = math.max(tremor, forte and 1.1 or 0.35)
		if vis[outro] and vis[outro].Rig then
			vis[outro].Rig:apanhar((ev.Bloqueio or ev.Escudo) and 0.25 or (forte and 1.3 or 0.6))
		end
		numeroFlutuante(outro, "-" .. ev.Dano, (ev.Bloqueio or ev.Escudo) and COR.Azul or Color3.fromRGB(255, 80, 60), forte)
		if ev.Quebra then
			numeroFlutuante(outro, Textos.t("QuebraGuarda"), COR.Laranja, true)
		end
		if de == "Jogador" and ev.Combo and ev.Combo >= 2 then
			rotuloCombo.Text = string.format(Textos.t("ComboN"), ev.Combo)
			rotuloCombo.TextTransparency = 0
			-- o contorno tem transparência própria: some junto com o texto
			local contorno = rotuloCombo:FindFirstChildOfClass("UIStroke") :: UIStroke
			contorno.Transparency = 0
			local e = rotuloCombo:FindFirstChildOfClass("UIScale") :: UIScale
			e.Scale = 1.4
			TweenService:Create(e, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			local vez = os.clock()
			rotuloCombo:SetAttribute("Vez", vez)
			task.delay(0.9, function()
				if rotuloCombo:GetAttribute("Vez") ~= vez then
					return -- um combo mais novo já está na tela
				end
				TweenService:Create(rotuloCombo, TweenInfo.new(0.3), { TextTransparency = 1 }):Play()
				TweenService:Create(contorno, TweenInfo.new(0.3), { Transparency = 1 }):Play()
			end)
		end
	elseif ev.T == "Esquiva" then
		imagemResidual(de)
	elseif ev.T == "Habilidade" then
		local v = vis[de]
		if v and ev.Id ~= "GolpePesado" and ev.Id ~= "PulsoEletrico" then
			v.Floreio = os.clock() -- pose de "carregando poder"
		end
		if v then
			local cores = { GolpePesado = COR.Laranja, PulsoEletrico = Color3.fromRGB(110, 210, 255), EscudoMagnetico = Color3.fromRGB(255, 120, 60), Sobrecarga = Color3.fromRGB(255, 90, 40), Reparacao = Color3.fromRGB(110, 230, 110) }
			local cor = cores[ev.Id] or COR.Laranja
			faiscas(mundo(v.X, v.Z) + Vector3.new(0, 5, 0), cor, 30)
			piscar(de, cor)
			local h = Combate.Habilidades[ev.Id]
			numeroFlutuante(de, h and h.Nome or "", cor)
			if ev.Id == "PulsoEletrico" and vis[outro] and arena then
				local a = mundo(v.X, v.Z) + Vector3.new(0, 6, 0)
				local b = mundo(vis[outro].X, vis[outro].Z) + Vector3.new(0, 6, 0)
				local raio = criar("Part", { Anchored = true, CanCollide = false, CanQuery = false, Material = Enum.Material.Neon, Color = cor, Size = Vector3.new(0.7, 0.7, (b - a).Magnitude), CFrame = CFrame.lookAt((a + b) / 2, b), Parent = arena })
				TweenService:Create(raio, TweenInfo.new(0.4), { Transparency = 1, Size = Vector3.new(0.1, 0.1, raio.Size.Z) }):Play()
				task.delay(0.45, function()
					raio:Destroy()
				end)
			end
		end
	elseif ev.T == "Cura" then
		numeroFlutuante(de, "+" .. ev.Valor, Color3.fromRGB(110, 230, 110))
	elseif ev.T == "Fora" then
		letreiro(Textos.t("Fora"), COR.VidaInimigo, 1.2)
		tremor = 1.2
		som(SOM_IMPACTO, 1, 0.7)
	end
end

-- desenha um robô a partir do estado (suavizado)
local function desenharRobo(lado: string, l: any, dt: number, t: number)
	local r = robos[lado]
	local v = vis[lado]
	if not r or not v then
		return
	end
	if l.Estado ~= v.Estado then
		v.Estado = l.Estado
		v.Desde = t
		if l.Estado == "Caindo" then
			v.Queda = 0
			v.DirQueda = Vector3.new(l.X, 0, l.Z).Unit
		end
	end
	local k = 1 - math.exp(-18 * dt)
	v.X += (l.X - v.X) * k
	v.Z += (l.Z - v.Z) * k
	v.OX += (l.OX - v.OX) * k
	v.OZ += (l.OZ - v.OZ) * k
	local pos = mundo(v.X, v.Z)
	local olhar = Vector3.new(v.OX, 0, v.OZ)
	if olhar.Magnitude < 0.01 then
		olhar = Vector3.new(lado == "Jogador" and 1 or -1, 0, 0)
	end
	local base = CFrame.lookAt(pos, pos + olhar)
	if l.Estado == "Caindo" then
		v.Queda += dt
		local q = v.Queda
		local fora = (v.DirQueda.Magnitude == v.DirQueda.Magnitude and v.DirQueda or Vector3.zero) * q * 10
		base = CFrame.new(fora) * base * CFrame.new(0, -30 * q * q, 0) * CFrame.Angles(math.rad(-160 * q), 0, math.rad(60 * q))
	end
	-- esqueleto animado: todas as peças acompanham a pose (RoboAnimado)
	v.Rig:atualizar(base, dt, t, {
		Estado = l.Estado,
		Desde = t - (v.Desde or t),
		Combo = l.Combo,
		Andando = math.clamp((l.Andando or 0) / 12, 0, 1),
		Bloq = l.Bloq,
		Hab = l.Habilidade,
		Floreio = v.Floreio and (t - v.Floreio) or nil,
		Fim = v.Fim,
	})
	-- bolha de bloqueio / escudo
	local s = escudos[lado]
	if s then
		local ligado = (l.Bloq or l.Escudo) and l.Estado ~= "Caindo"
		s.CFrame = CFrame.new(pos + Vector3.new(0, 5.5, 0) + olhar.Unit * (l.Escudo and 0 or 2.5))
		s.Size = l.Escudo and Vector3.new(12, 12, 12) or Vector3.new(4, 10, 10)
		s.Shape = l.Escudo and Enum.PartType.Ball or Enum.PartType.Cylinder
		if not l.Escudo then
			s.CFrame = CFrame.lookAt(s.Position, s.Position + olhar) * CFrame.Angles(0, math.rad(90), 0)
			s.Size = Vector3.new(0.6, 10, 10)
		end
		s.Color = l.Escudo and Color3.fromRGB(255, 120, 60) or COR.Azul
		s.Transparency = ligado and 0.5 or 1
	end
end

-- ===== Entrada =====
local function vetorMov(): Vector2
	local x, z = 0, 0
	if teclas[Enum.KeyCode.W] or teclas[Enum.KeyCode.Up] then
		z -= 1
	end
	if teclas[Enum.KeyCode.S] or teclas[Enum.KeyCode.Down] then
		z += 1
	end
	if teclas[Enum.KeyCode.A] or teclas[Enum.KeyCode.Left] then
		x -= 1
	end
	if teclas[Enum.KeyCode.D] or teclas[Enum.KeyCode.Right] then
		x += 1
	end
	local v = Vector2.new(x, z) + Vector2.new(stick.X, -stick.Y) + toque
	return v.Magnitude > 1 and v.Unit or v
end

local function acao(nome: string)
	if ativa and not terminou and estado and (estado.Contagem or 0) <= 0 then
		(remotos:WaitForChild("AcaoBatalha") :: RemoteEvent):FireServer(nome)
	end
end

local MAPA_ACOES: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.J] = "Atacar",
	[Enum.KeyCode.ButtonX] = "Atacar",
	[Enum.KeyCode.Space] = "Esquivar",
	[Enum.KeyCode.LeftShift] = "Esquivar",
	[Enum.KeyCode.ButtonA] = "Esquivar",
	[Enum.KeyCode.E] = "Habilidade",
	[Enum.KeyCode.Q] = "Habilidade",
	[Enum.KeyCode.ButtonY] = "Habilidade",
}
local TECLAS_BLOQ = { [Enum.KeyCode.K] = true, [Enum.KeyCode.F] = true, [Enum.KeyCode.ButtonL2] = true, [Enum.KeyCode.ButtonR1] = true }

local function bloqueando(): boolean
	for k in TECLAS_BLOQ do
		if teclas[k] then
			return true
		end
	end
	return bloqueandoMouse or bloqueandoBotao
end

local function ligarEntrada()
	table.insert(conexoes, UserInputService.InputBegan:Connect(function(input, processado)
		if input.KeyCode ~= Enum.KeyCode.Unknown then
			teclas[input.KeyCode] = true
			local a = MAPA_ACOES[input.KeyCode]
			if a and not processado then
				acao(a)
			end
		end
		if processado then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			acao("Atacar")
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			bloqueandoMouse = true
		end
	end))
	table.insert(conexoes, UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode ~= Enum.KeyCode.Unknown then
			teclas[input.KeyCode] = nil
		end
		if input.UserInputType == Enum.UserInputType.MouseButton2 then
			bloqueandoMouse = false
		end
	end))
	table.insert(conexoes, UserInputService.InputChanged:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Thumbstick1 then
			local p = Vector2.new(input.Position.X, input.Position.Y)
			stick = p.Magnitude > 0.2 and p or Vector2.zero
		end
	end))
end

-- ===== Câmera / laço =====
local function laco(dt: number)
	if not estado then
		return
	end
	local t = os.clock()
	desenharRobo("Jogador", estado.Jogador, dt, t)
	desenharRobo("Inimigo", estado.Inimigo, dt, t)
	-- câmera acompanha o meio da luta e afasta quando eles se afastam
	local a, b = vis.Jogador, vis.Inimigo
	if a and b then
		local meio = mundo((a.X + b.X) / 2, (a.Z + b.Z) / 2)
		local d = math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
		local alvo = CFrame.lookAt(meio + Vector3.new(0, 15 + d * 0.22, 30 + d * 0.55), meio + Vector3.new(0, 5, 0))
		camAlvo = camAlvo and (camAlvo :: CFrame):Lerp(alvo, 1 - math.exp(-4 * dt)) or alvo
		local shake = CFrame.new()
		if tremor > 0.01 then
			shake = CFrame.new(math.random(-10, 10) / 10 * tremor, math.random(-10, 10) / 10 * tremor, 0)
			tremor = math.max(0, tremor - dt * 4)
		end
		workspace.CurrentCamera.CFrame = (camAlvo :: CFrame) * shake
	end
	-- envia movimento ~20x/s (ou quando mudar)
	local mov = vetorMov()
	local bloq = bloqueando()
	local chave = string.format("%.2f %.2f %s", mov.X, mov.Y, tostring(bloq))
	if not terminou and (chave ~= ultimaEntrada or t - ultimoEnvio > 0.25) and t - ultimoEnvio > 0.05 then
		ultimaEntrada, ultimoEnvio = chave, t
		;(remotos:WaitForChild("InputBatalha") :: RemoteEvent):FireServer(mov.X, mov.Y, bloq)
	end
	-- botões: recarga / energia
	local eu = estado.Jogador
	local function recarga(nome: string, frac: number)
		local b = botoes[nome]
		if b then
			b.Cd.Size = UDim2.fromScale(1, math.clamp(frac, 0, 1))
		end
	end
	recarga("Atacar", eu.CdAtaque / 0.7)
	recarga("Esquivar", eu.CdEsquiva / Combate.ESQUIVA.Recarga)
	recarga("Habilidade", 1 - math.clamp(eu.Energia / math.max(1, eu.HabilidadeCusto), 0, 1))
	recarga("Defender", 0)
	if botoes.Defender then
		botoes.Defender.Botao.BackgroundColor3 = eu.Bloq and Color3.fromRGB(120, 190, 255) or Color3.fromRGB(70, 140, 220)
	end
end

local function atualizarHUD()
	atualizarCard("Jogador", estado.Jogador)
	atualizarCard("Inimigo", estado.Inimigo)
	local s = math.ceil(estado.Tempo)
	rotuloTempo.Text = string.format("%d:%02d", s // 60, s % 60)
	rotuloTempo.TextColor3 = s <= 10 and COR.VidaInimigo or COR.Texto
end

local function aoMensagem(msg: any)
	if not ativa then
		return
	end
	local antes = estado and estado.Contagem or 0
	if msg.Estado then
		estado = msg.Estado
		atualizarHUD()
	end
	-- contagem regressiva
	local c = estado.Contagem or 0
	if c > 0 and c <= 3 and math.ceil(c) ~= math.ceil(antes) then
		letreiro(tostring(math.ceil(c)), COR.Laranja, 0.7)
	elseif c <= 0 and antes > 0 then
		letreiro(Textos.t("Lute"), Color3.fromRGB(46, 150, 40), 0.9)
	end
	for _, ev in msg.Eventos or {} do
		processarEvento(ev)
	end
	if msg.Fim and not terminou then
		terminou = true
		local fim = msg.Fim
		-- comemoração / derrota nos robôs
		if vis.Jogador and vis.Inimigo then
			vis.Jogador.Fim = fim.Resultado == "Vitoria" and "Vitoria" or (fim.Resultado == "Derrota" and "Derrota" or nil)
			vis.Inimigo.Fim = fim.Resultado == "Derrota" and "Vitoria" or (fim.Resultado == "Vitoria" and "Derrota" or nil)
		end
		resultado.Visible = true
		local titulo = resultado:FindFirstChild("Titulo", true) :: TextLabel
		local motivo = resultado:FindFirstChild("Motivo", true) :: TextLabel
		local premio = resultado:FindFirstChild("Premio", true) :: TextLabel
		titulo.Text = Textos.t(fim.Resultado)
		titulo.TextColor3 = fim.Resultado == "Vitoria" and Color3.fromRGB(46, 150, 40) or (fim.Resultado == "Derrota" and COR.VidaInimigo or COR.Laranja)
		motivo.Text = fim.Motivo and Textos.t("Motivo" .. fim.Motivo) or ""
		if (fim.Dinheiro or 0) > 0 or (fim.XP or 0) > 0 then
			premio.Text = string.format("+%s   ·   +%d XP", Tema.formatarDinheiro(fim.Dinheiro or 0), fim.XP or 0)
		else
			premio.Text = estado.Modo == "Treino" and Textos.t("TreinoSemPremio") or ""
		end
		local e = resultado:FindFirstChild("EscalaResultado", true) :: UIScale
		e.Scale = 0.6
		TweenService:Create(e, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
end

-- ===== Entrar / sair =====
local function fade(para: number, tempo: number)
	local tw = TweenService:Create(transicao, TweenInfo.new(tempo), { BackgroundTransparency = para })
	tw:Play()
	tw.Completed:Wait()
end

local function travar(sim: boolean)
	local hum = jogador.Character and jogador.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		if sim then
			anterior.WS, anterior.JP, anterior.JH = hum.WalkSpeed, hum.JumpPower, hum.JumpHeight
			hum.WalkSpeed, hum.JumpPower, hum.JumpHeight = 0, 0, 0
		else
			hum.WalkSpeed, hum.JumpPower, hum.JumpHeight = anterior.WS or 16, anterior.JP or 50, anterior.JH or 7.2
		end
	end
end

local function sair()
	if not ativa then
		return
	end
	task.spawn(function()
		fade(0, 0.25)
		ativa = false
		for _, c in conexoes do
			c:Disconnect()
		end
		table.clear(conexoes)
		table.clear(teclas)
		bloqueandoMouse, bloqueandoBotao, toque, stick = false, false, Vector2.zero, Vector2.zero
		tela.Enabled = false
		resultado.Visible = false
		if arena then
			arena:Destroy()
			arena = nil
		end
		table.clear(robos)
		table.clear(vis)
		table.clear(escudos)
		camAlvo = nil
		local cam = workspace.CurrentCamera
		cam.CameraType = anterior.TipoCamera or Enum.CameraType.Custom
		cam.FieldOfView = anterior.FOV or 70
		local hum = jogador.Character and jogador.Character:FindFirstChildOfClass("Humanoid")
		if hum then
			cam.CameraSubject = hum
		end
		travar(false)
		local hud = jogador.PlayerGui:FindFirstChild("HUD") :: ScreenGui?
		if hud then
			hud.Enabled = true
		end
		ProximityPromptService.Enabled = true
		jogador:SetAttribute("EmBatalha", nil)
		fade(1, 0.3)
		if aoTerminar then
			aoTerminar()
		end
	end)
end

function BatalhaCliente.iniciar(modo: string, dificuldade: string?, fimCallback: (() -> ())?)
	if ativa then
		return
	end
	local ok, res = (remotos:WaitForChild("IniciarBatalha") :: RemoteFunction):InvokeServer(modo, dificuldade)
	if not ok then
		Notificacoes.aviso("⚔️", tostring(res), nil, Tema.Cor.Vermelho, 3)
		return
	end
	aoTerminar = fimCallback
	ativa, terminou = true, false
	estado = res
	fade(0, 0.25)
	local molde = ReplicatedStorage:WaitForChild("ArenaBatalha") :: Model
	arena = molde:Clone()
	local a = arena :: Model
	a.Parent = workspace
	origem = (a.PrimaryPart :: BasePart).Position
	alturaPiso = (a:FindFirstChild("PosJogador") :: BasePart).Position.Y
	for lado, l in { Jogador = estado.Jogador, Inimigo = estado.Inimigo } do
		local r = montarRobo(l.Pecas)
		r.Name = "Robo_" .. lado
		r.Parent = a
		robos[lado] = r
		r:PivotTo(CFrame.new())
		vis[lado] = { X = l.X, Z = l.Z, OX = l.OX, OZ = l.OZ, Estado = l.Estado, Desde = os.clock(), Rig = RoboAnimado.novo(r) }
		escudos[lado] = criar("Part", { Name = "Escudo_" .. lado, Anchored = true, CanCollide = false, CanQuery = false, CastShadow = false, Material = Enum.Material.ForceField, Color = COR.Azul, Transparency = 1, Size = Vector3.one, Parent = a })
	end
	local cam = workspace.CurrentCamera
	anterior.TipoCamera, anterior.FOV = cam.CameraType, cam.FieldOfView
	cam.CameraType = Enum.CameraType.Scriptable
	cam.FieldOfView = 50
	table.insert(conexoes, RunService.RenderStepped:Connect(laco))
	table.insert(conexoes, (remotos:WaitForChild("EstadoBatalha") :: RemoteEvent).OnClientEvent:Connect(aoMensagem))
	ligarEntrada()
	travar(true)
	local hud = jogador.PlayerGui:FindFirstChild("HUD") :: ScreenGui?
	if hud then
		hud.Enabled = false
	end
	ProximityPromptService.Enabled = false
	jogador:SetAttribute("EmBatalha", true)
	joystick.Visible = UserInputService.TouchEnabled
	tela.Enabled = true
	atualizarHUD()
	laco(1)
	fade(1, 0.35)
end

-- ===== Construção da UI =====
local function criarJoystick()
	joystick = criar("Frame", { Name = "Analogico", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 40, 1, -40), Size = UDim2.fromOffset(170, 170), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.6, Visible = false, ZIndex = 5, Parent = tela })
	Tema.cantos(joystick, 85)
	local pino = criar("Frame", { Name = "Pino", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(70, 70), BackgroundColor3 = COR.Creme, ZIndex = 6, Parent = joystick })
	Tema.cantos(pino, 35)
	Tema.contorno(pino, COR.Borda, 3)
	local tocando: InputObject? = nil
	joystick.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch then
			tocando = input
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input == tocando then
			local centro = joystick.AbsolutePosition + joystick.AbsoluteSize / 2
			local d = Vector2.new(input.Position.X, input.Position.Y) - centro
			local raio = joystick.AbsoluteSize.X / 2
			local v = d.Magnitude > raio and d.Unit * raio or d
			pino.Position = UDim2.new(0.5, v.X, 0.5, v.Y)
			toque = v / raio
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == tocando then
			tocando = nil
			toque = Vector2.zero
			pino.Position = UDim2.fromScale(0.5, 0.5)
		end
	end)
end

function BatalhaCliente.criar()
	local pg = jogador:WaitForChild("PlayerGui")
	tela = criar("ScreenGui", { Name = "Batalha", ResetOnSpawn = false, Enabled = false, DisplayOrder = 9, IgnoreGuiInset = true, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = pg })
	local t2 = criar("ScreenGui", { Name = "BatalhaTransicao", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 100, Parent = pg })
	transicao = criar("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Parent = t2 })

	criarCard("Jogador", UDim2.new(0, 20, 0, 66), Vector2.zero, COR.Vida)
	criarCard("Inimigo", UDim2.new(1, -20, 0, 66), Vector2.new(1, 0), COR.VidaInimigo)

	local relogio = painel(tela, "Relogio", UDim2.new(0.5, 0, 0, 66), UDim2.fromOffset(150, 70), Vector2.new(0.5, 0))
	Tema.escalarComTela(criar("UIScale", { Parent = relogio }))
	rotuloTempo = texto(relogio, "Tempo", "1:30", UDim2.fromOffset(10, 6), UDim2.new(1, -20, 1, -12), 44, Enum.TextXAlignment.Center)

	rotuloCentro = texto(tela, "Centro", "", UDim2.new(0.5, -300, 0.3, 0), UDim2.fromOffset(600, 120), 110, Enum.TextXAlignment.Center)
	rotuloCentro.TextTransparency = 1
	criar("UIStroke", { Thickness = 5, Color = Color3.new(1, 1, 1), Transparency = 1, Parent = rotuloCentro })
	criar("UIScale", { Parent = rotuloCentro })

	rotuloCombo = texto(tela, "Combo", "", UDim2.new(0, 30, 0, 182), UDim2.fromOffset(260, 50), 40, Enum.TextXAlignment.Left, COR.Laranja)
	rotuloCombo.TextTransparency = 1
	criar("UIStroke", { Thickness = 3, Color = Color3.new(1, 1, 1), Transparency = 1, Parent = rotuloCombo })
	criar("UIScale", { Parent = rotuloCombo })

	-- botões de ação (base direita), com recarga
	local acoes = criar("Frame", { Name = "Acoes", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -20, 1, -88), Size = UDim2.fromOffset(4 * 118 + 3 * 10, 112), BackgroundTransparency = 1, ZIndex = 2, Parent = tela })
	Tema.escalarComTela(criar("UIScale", { Parent = acoes }))
	criar("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = acoes })
	local lista = {
		{ "Atacar", "⚔️", Color3.fromRGB(226, 80, 60), "J / 🖱️" },
		{ "Defender", "🛡️", Color3.fromRGB(70, 140, 220), "K / 🖱️ dir." },
		{ "Esquivar", "💨", Color3.fromRGB(120, 200, 120), "Espaço" },
		{ "Habilidade", "✨", Color3.fromRGB(150, 90, 220), "E" },
	}
	for i, d in lista do
		local b = criar("TextButton", { Name = "Botao_" .. d[1], Size = UDim2.fromOffset(118, 112), BackgroundColor3 = d[3], Text = "", AutoButtonColor = false, LayoutOrder = i, ZIndex = 3, Parent = acoes })
		Tema.cantos(b, 16)
		Tema.contorno(b, COR.Borda, 3)
		criar("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190)), Parent = b })
		texto(b, "Icone", d[2], UDim2.fromOffset(0, 8), UDim2.new(1, 0, 0, 44), 38, Enum.TextXAlignment.Center)
		local n = texto(b, "Nome", Textos.t(d[1]), UDim2.fromOffset(6, 54), UDim2.new(1, -12, 0, 28), 22, Enum.TextXAlignment.Center, Color3.new(1, 1, 1))
		criar("UIStroke", { Thickness = 2, Color = COR.Borda, Parent = n })
		local k = texto(b, "Tecla", d[4], UDim2.fromOffset(6, 84), UDim2.new(1, -12, 0, 20), 15, Enum.TextXAlignment.Center, Color3.new(1, 1, 1))
		criar("UIStroke", { Thickness = 1.5, Color = COR.Borda, Parent = k })
		local cd = criar("Frame", { Name = "Recarga", Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.5, ZIndex = 6, Parent = b })
		Tema.cantos(cd, 16)
		local escala = criar("UIScale", { Parent = b })
		b.MouseButton1Down:Connect(function()
			TweenService:Create(escala, TweenInfo.new(0.05), { Scale = 0.9 }):Play()
			if d[1] == "Defender" then
				bloqueandoBotao = true
			else
				acao(d[1])
			end
		end)
		local function soltar()
			TweenService:Create(escala, TweenInfo.new(0.15, Enum.EasingStyle.Back), { Scale = 1 }):Play()
			if d[1] == "Defender" then
				bloqueandoBotao = false
			end
		end
		b.MouseButton1Up:Connect(soltar)
		b.MouseLeave:Connect(soltar)
		botoes[d[1]] = { Botao = b, Cd = cd }
	end

	-- dica de controles
	local dica = texto(tela, "Dica", Textos.t("DicaBatalha"), UDim2.new(0.5, -330, 1, -44), UDim2.fromOffset(660, 26), 18, Enum.TextXAlignment.Center, Color3.new(1, 1, 1))
	criar("UIStroke", { Thickness = 2, Color = COR.Borda, Parent = dica })

	-- desistir
	local desistir = criar("TextButton", { Name = "Desistir", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -20, 1, -20), Size = UDim2.fromOffset(130, 50), BackgroundColor3 = Color3.fromRGB(200, 196, 192), FontFace = FONTE, Text = Textos.t("Desistir"), TextScaled = true, TextColor3 = COR.Texto, ZIndex = 3, Parent = tela })
	Tema.cantos(desistir, 12)
	Tema.contorno(desistir, COR.Borda, 3)
	criar("UITextSizeConstraint", { MaxTextSize = 22, Parent = desistir })
	desistir.Activated:Connect(function()
		if ativa and not terminou then
			(remotos:WaitForChild("SairBatalha") :: RemoteEvent):FireServer()
		end
	end)

	criarJoystick()

	-- resultado
	resultado = criar("Frame", { Name = "Resultado", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, Visible = false, ZIndex = 20, Parent = tela })
	local caixa = painel(resultado, "Caixa", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(460, 290), Vector2.new(0.5, 0.5))
	caixa.ZIndex = 21
	criar("UIScale", { Name = "EscalaResultado", Parent = caixa })
	local tt = texto(caixa, "Titulo", "", UDim2.fromOffset(20, 22), UDim2.new(1, -40, 0, 76), 64, Enum.TextXAlignment.Center)
	tt.ZIndex = 22
	criar("UIStroke", { Thickness = 3, Color = Color3.new(1, 1, 1), Parent = tt })
	local mo = texto(caixa, "Motivo", "", UDim2.fromOffset(20, 100), UDim2.new(1, -40, 0, 30), 24, Enum.TextXAlignment.Center, Color3.fromRGB(110, 104, 104))
	mo.ZIndex = 22
	local pr = texto(caixa, "Premio", "", UDim2.fromOffset(20, 138), UDim2.new(1, -40, 0, 40), 30, Enum.TextXAlignment.Center)
	pr.ZIndex = 22
	local voltar = criar("TextButton", { Name = "Voltar", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -22), Size = UDim2.fromOffset(240, 60), BackgroundColor3 = COR.Laranja, FontFace = FONTE, Text = Textos.t("Voltar"), TextScaled = true, TextColor3 = Color3.new(1, 1, 1), ZIndex = 22, Parent = caixa })
	Tema.cantos(voltar, 14)
	Tema.contorno(voltar, COR.Borda, 3)
	criar("UITextSizeConstraint", { MaxTextSize = 30, Parent = voltar })
	criar("UIStroke", { Thickness = 2, Color = COR.Borda, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = voltar })
	voltar.Activated:Connect(sair)
end

return BatalhaCliente
