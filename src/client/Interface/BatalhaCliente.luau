--!strict
-- Batalha em TEMPO REAL no cliente.
-- • Arena: cópia local de ReplicatedStorage.ArenaBatalha (longe do mapa).
-- • O servidor simula (Shared.Combate) e manda o estado ~30x/s; aqui só desenhamos, suavizando.
-- • Controles (LUTA 2.0): WASD andar · botão esq./dir. = soco esquerdo/direito (com espada: esq. = corte, dir. = soco)
--   · os dois botões juntos = defender · Shift + botão = chute com a perna esq./dir. · R + qualquer golpe = pesado
--   · Q/E = tirar a cabeça para a esquerda/direita · Espaço = pular · Shift, Shift + direção = arrancada · F = habilidade.
--   Controle: X/Y socos, B chute, R2 pesado, L2 defender, L1/R1 desvio, A pular, L3 arrancada, ↑ habilidade.
--   Toque: analógico + botões. A animação do SEU golpe começa no clique (previsão); o servidor confirma.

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
local esperaArena: ScreenGui? = nil -- servidor da arena PvP: "esperando oponente" / "voltando"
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
local bloqueandoBotao = false
local mouse1, mouse2 = false, false
local pendente: { Botao: string, T: number }? = nil -- golpe esperando para ver se vira defesa (os dois botões)
local JANELA_DEFESA = 0.06 -- segundos para apertar o outro botão e defender em vez de socar
local ultimoShift = -1
local arrancadaArmada = -1 -- Shift, Shift: a próxima direção (até 0.45 s) dispara a arrancada
local socoToque, chuteToque = "M1", "P1" -- botões de toque alternam as mãos/pernas
-- previsão local (a animação do próprio golpe começa no clique)
local previsao = { CdAte = 0, Ritmo = 0, RitmoAte = 0 }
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
		-- altura do impacto: rosto, barriga ou pernas
		local altura = ev.Altura == "Alto" and 7.5 or (ev.Altura == "Baixo" and 3 or 5.5)
		local pos = mundo(alvo.X, alvo.Z) + Vector3.new(0, altura, 0)
		local forte = ev.Hab ~= nil or ev.Pesado == true or ev.Id == "Estocada"
		local leve = ev.Id == "SocoEsq" or ev.Id == "SocoDir"
		local cor = (ev.Bloqueio or ev.Escudo) and COR.Azul or Color3.fromRGB(255, 160, 50)
		faiscas(pos, cor, forte and 40 or (leve and 12 or 18), forte and 30 or 20)
		piscar(outro, (ev.Bloqueio or ev.Escudo) and COR.Azul or Color3.new(1, 0.15, 0.15))
		-- PA! socos agudos e secos, chutes/espada mais graves, pesados bem graves
		local tom = forte and 0.8 or (leve and 1.25 or 1.0)
		som(SOM_IMPACTO, forte and 0.95 or (leve and 0.5 or 0.65), tom + math.random(-8, 8) / 100)
		tremor = math.max(tremor, forte and 1.2 or (leve and 0.25 or 0.45))
		if vis[outro] and vis[outro].Rig then
			vis[outro].Rig:apanhar((ev.Bloqueio or ev.Escudo) and 0.25 or (forte and 1.3 or (leve and 0.55 or 0.75)), ev.Altura)
		end
		numeroFlutuante(outro, "-" .. ev.Dano, (ev.Bloqueio or ev.Escudo) and COR.Azul or Color3.fromRGB(255, 80, 60), forte)
		if ev.Quebra then
			numeroFlutuante(outro, Textos.t("QuebraGuarda"), COR.Laranja, true)
		end
		if de == "Jogador" and ev.Seq and ev.Seq >= 2 then
			rotuloCombo.Text = string.format(Textos.t("ComboN"), ev.Seq)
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
	elseif ev.T == "Errou" then
		-- o alvo escapou (cabeça para o lado / pulo)
		numeroFlutuante(outro, Textos.t(ev.Por == "Pulo" and "Pulou" or "Desviou"), Color3.fromRGB(120, 220, 255))
		imagemResidual(outro)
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
	-- golpe novo no servidor: começa a animação (a menos que a previsão local já tenha começado o mesmo golpe)
	if l.AtqN ~= v.AtqN then
		v.AtqN = l.AtqN
		local prev = v.Previsto
		if not (prev and prev.Id == l.Ataque and t - prev.T0 < 0.4) then
			v.AtqId, v.AtqPesado, v.AtqPreparo, v.AtqT0 = l.Ataque, l.Pesado, l.Preparo, t
		else
			v.AtqPreparo = l.Preparo
		end
		v.Previsto = nil
	end
	if l.DesvioN ~= v.DesvioN then
		v.DesvioN = l.DesvioN
		if not (v.DesvioPrev and t - v.DesvioPrev < 0.3) then
			v.DesvioT0, v.DesvioLado = t, l.DesvioLado
		end
		v.DesvioPrev = nil
	end
	if l.PuloN ~= v.PuloN then
		v.PuloN = l.PuloN
		if not (v.PuloPrev and t - v.PuloPrev < 0.3) then
			v.PuloT0 = t
		end
		v.PuloPrev = nil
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
	-- arrancada: direção no espaço do robô (para inclinar o corpo para onde vai)
	local esquivaLocal = nil
	if l.Estado == "Esquivando" then
		local d = Vector3.new(l.EsquivaX or 0, 0, l.EsquivaZ or 0)
		if d.Magnitude > 0.01 then
			esquivaLocal = base:VectorToObjectSpace(d.Unit)
		end
	end
	-- desvio previsto: mostra já, mesmo antes do servidor confirmar o estado
	local desviando = l.Estado == "Desviando" or (v.DesvioT0 ~= nil and t - v.DesvioT0 < 0.34)
	v.Rig:atualizar(base, dt, t, {
		Estado = desviando and l.Estado ~= "Atordoado" and l.Estado ~= "Caindo" and "Desviando" or l.Estado,
		Desde = t - (v.Desde or t),
		Andando = math.clamp((l.Andando or 0) / 12, 0, 1),
		Bloq = l.Bloq or (lado == "Jogador" and mouse1 and mouse2),
		Hab = l.Habilidade,
		Floreio = v.Floreio and (t - v.Floreio) or nil,
		Fim = v.Fim,
		Armado = l.Armado,
		Ataque = v.AtqId,
		Pesado = v.AtqPesado,
		Preparo = v.AtqPreparo,
		AtqT = v.AtqT0 and (t - v.AtqT0) or nil,
		DesvioLado = v.DesvioLado,
		DesvioT = v.DesvioT0 and (t - v.DesvioT0) or nil,
		PuloT = v.PuloT0 and (t - v.PuloT0) or nil,
		EsquivaLocal = esquivaLocal,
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

local function podeAgir(): boolean
	return ativa and not terminou and estado ~= nil and (estado.Contagem or 0) <= 0
end

local function acao(nome: string, x: number?, z: number?)
	if podeAgir() then
		(remotos:WaitForChild("AcaoBatalha") :: RemoteEvent):FireServer(nome, x, z)
	end
end

local function pesadoSegurado(): boolean
	return teclas[Enum.KeyCode.R] == true or teclas[Enum.KeyCode.ButtonR2] == true
end

local function shiftSegurado(): boolean
	return teclas[Enum.KeyCode.LeftShift] == true or teclas[Enum.KeyCode.RightShift] == true
end

-- previsão local: qual golpe o servidor vai fazer (mesma regra do Combate) para animar já no clique
local function preverGolpe(botao: string, pesado: boolean): string?
	local eu = estado and estado.Jogador
	local agora = os.clock()
	if not eu or eu.Estado ~= "Livre" or eu.Bloq or agora < previsao.CdAte then
		return nil
	end
	local id
	if botao == "P1" then
		id = "ChuteEsq"
	elseif botao == "P2" then
		id = "ChuteDir"
	elseif botao == "M2" then
		id = eu.Armado and "SocoEsq" or "SocoDir"
	elseif not eu.Armado then
		id = "SocoEsq"
	elseif pesado then
		previsao.Ritmo = 0
		id = "Corte1"
	elseif agora < previsao.RitmoAte and previsao.Ritmo >= Combate.CORTES_PARA_ESTOCADA then
		previsao.Ritmo = 0
		id = "Estocada"
	else
		previsao.Ritmo = agora < previsao.RitmoAte and previsao.Ritmo + 1 or 1
		id = previsao.Ritmo % 2 == 1 and "Corte1" or "Corte2"
	end
	local g = Combate.GOLPES[id]
	local preparo = g.Preparo + (pesado and Combate.PESADO.Preparo or 0)
	local recarga = g.Recarga + (pesado and Combate.PESADO.Recarga or 0)
	previsao.CdAte = agora + recarga
	if id == "Corte1" or id == "Corte2" then
		previsao.RitmoAte = agora + recarga + Combate.JANELA_RITMO
	end
	local v = vis.Jogador
	if v then
		v.AtqId, v.AtqPesado, v.AtqPreparo, v.AtqT0 = id, pesado, preparo, os.clock()
		v.Previsto = { Id = id, T0 = os.clock() }
	end
	return id
end

-- dispara um golpe: botao = "M1"/"M2" (mãos) ou "P1"/"P2" (pernas); R segurado = pesado
local function golpe(botao: string)
	if not podeAgir() then
		return
	end
	local pesado = pesadoSegurado()
	preverGolpe(botao, pesado)
	acao(botao .. (pesado and "*" or ""))
end

local function desviar(lado: string)
	if not podeAgir() then
		return
	end
	local v = vis.Jogador
	local eu = estado.Jogador
	if v and eu.Estado == "Livre" then
		v.DesvioT0, v.DesvioLado, v.DesvioPrev = os.clock(), lado == "Esq" and -1 or 1, os.clock()
	end
	acao("Desvio" .. lado)
end

local function pular()
	if not podeAgir() then
		return
	end
	local v = vis.Jogador
	local eu = estado.Jogador
	if v and not eu.NoAr and (eu.Estado == "Livre" or eu.Estado == "Atacando") and not (v.PuloT0 and os.clock() - v.PuloT0 < 0.8) then
		v.PuloT0, v.PuloPrev = os.clock(), os.clock()
	end
	acao("Pular")
end

-- arrancada (Shift, Shift + direção); sem direção = para trás
local function arrancar(dir: Vector2)
	arrancadaArmada = -1
	acao("Esquivar", dir.X, dir.Y)
end

-- direção da tecla (mesmo eixo do movimento: W = -Z)
local DIRECAO_TECLA: { [Enum.KeyCode]: Vector2 } = {
	[Enum.KeyCode.W] = Vector2.new(0, -1),
	[Enum.KeyCode.S] = Vector2.new(0, 1),
	[Enum.KeyCode.A] = Vector2.new(-1, 0),
	[Enum.KeyCode.D] = Vector2.new(1, 0),
}

local function bloqueando(): boolean
	return (mouse1 and mouse2) or bloqueandoBotao or teclas[Enum.KeyCode.ButtonL2] == true
end

-- botão do mouse apertado: espera um instante para ver se o outro vem junto (= defender)
local function apertouMouse(qual: number)
	if qual == 1 then
		mouse1 = true
	else
		mouse2 = true
	end
	if mouse1 and mouse2 then
		pendente = nil -- os dois juntos: é defesa, não soco
		return
	end
	local mao = qual == 1 and "1" or "2"
	pendente = { Botao = (shiftSegurado() and "P" or "M") .. mao, T = os.clock() }
end

-- chamado todo quadro: solta o golpe pendente se o outro botão não veio
local function resolverPendente()
	local p = pendente
	if p and os.clock() - p.T >= JANELA_DEFESA then
		pendente = nil
		if not (mouse1 and mouse2) then
			golpe(p.Botao)
		end
	end
end

local function ligarEntrada()
	table.insert(conexoes, UserInputService.InputBegan:Connect(function(input, processado)
		local k = input.KeyCode
		if k ~= Enum.KeyCode.Unknown then
			teclas[k] = true
		end
		if processado then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			apertouMouse(1)
			return
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			apertouMouse(2)
			return
		end
		local agora = os.clock()
		if k == Enum.KeyCode.LeftShift or k == Enum.KeyCode.RightShift then
			-- Shift duas vezes rápido arma a arrancada; se já houver direção segurada, sai na hora
			if agora - ultimoShift < 0.3 then
				local mov = vetorMov()
				if mov.Magnitude > 0.1 then
					arrancar(mov)
				else
					arrancadaArmada = agora
				end
				ultimoShift = -1
			else
				ultimoShift = agora
			end
		elseif DIRECAO_TECLA[k] and arrancadaArmada > 0 and agora - arrancadaArmada < 0.45 then
			arrancar(DIRECAO_TECLA[k])
		elseif k == Enum.KeyCode.Q or k == Enum.KeyCode.ButtonL1 then
			desviar("Esq")
		elseif k == Enum.KeyCode.E or k == Enum.KeyCode.ButtonR1 then
			desviar("Dir")
		elseif k == Enum.KeyCode.Space or k == Enum.KeyCode.ButtonA then
			pular()
		elseif k == Enum.KeyCode.F or k == Enum.KeyCode.DPadUp then
			acao("Habilidade")
		elseif k == Enum.KeyCode.ButtonX then
			golpe("M1")
		elseif k == Enum.KeyCode.ButtonY then
			golpe("M2")
		elseif k == Enum.KeyCode.ButtonB then
			chuteToque = chuteToque == "P1" and "P2" or "P1"
			golpe(chuteToque)
		elseif k == Enum.KeyCode.ButtonL3 then
			local mov = vetorMov()
			arrancar(mov)
		end
	end))
	table.insert(conexoes, UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode ~= Enum.KeyCode.Unknown then
			teclas[input.KeyCode] = nil
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			mouse1 = false
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			mouse2 = false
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
	resolverPendente()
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
	recarga("Soco", eu.CdAtaque / 0.6)
	recarga("Chute", eu.CdAtaque / 0.6)
	recarga("Esquivar", eu.CdEsquiva / Combate.ESQUIVA.Recarga)
	recarga("Pular", eu.NoAr and 1 or 0)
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
		letreiro(Textos.t("Ja"), Color3.fromRGB(46, 150, 40), 0.9)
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
			if fim.Rating and fim.Rating ~= 0 then
				premio.Text ..= string.format("   ·   %s%d %s", fim.Rating > 0 and "+" or "", fim.Rating, Textos.t("Pontos"))
			end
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
		bloqueandoBotao, toque, stick = false, Vector2.zero, Vector2.zero
		mouse1, mouse2, pendente = false, false, nil
		ultimoShift, arrancadaArmada = -1, -1
		previsao.CdAte, previsao.Ritmo, previsao.RitmoAte = 0, 0, 0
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
		if workspace:GetAttribute("ServidorArena") then
			-- arena PvP: volta para um servidor público do jogo
			if esperaArena then
				(esperaArena:FindFirstChild("Texto", true) :: TextLabel).Text = "⏳ " .. Textos.t("VoltandoLobby")
				esperaArena.Enabled = true
			end
			(remotos:WaitForChild("VoltarLobby") :: RemoteEvent):FireServer()
		end
		fade(1, 0.3)
		if aoTerminar then
			aoTerminar()
		end
	end)
end

-- botões da tela (só no celular), manual de controles (PC) e "robô parado" (treino)
local painelAcoes: Frame
local botaoControles: TextButton
local manualControles: Frame
local botaoParado: TextButton
local parado = false

function BatalhaCliente.iniciar(modo: string, dificuldade: string?, fimCallback: (() -> ())?, indiceRobo: number?)
	if ativa then
		return
	end
	local ok, res = (remotos:WaitForChild("IniciarBatalha") :: RemoteFunction):InvokeServer(modo, dificuldade, indiceRobo)
	if not ok then
		Notificacoes.aviso("⚔️", tostring(res), nil, Tema.Cor.Vermelho, 3)
		return
	end
	BatalhaCliente.comecar(res, fimCallback)
end

-- Começa a luta com o estado inicial (PvE/Treino: resposta do servidor; PvP: mensagem "Comecar" na arena)
function BatalhaCliente.comecar(res: any, fimCallback: (() -> ())?)
	if ativa or type(res) ~= "table" then
		return
	end
	if esperaArena then
		esperaArena.Enabled = false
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
		vis[lado] = {
			X = l.X, Z = l.Z, OX = l.OX, OZ = l.OZ, Estado = l.Estado, Desde = os.clock(), Rig = RoboAnimado.novo(r),
			AtqN = l.AtqN, DesvioN = l.DesvioN, PuloN = l.PuloN,
		}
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
	-- PC: sem botões de luta na tela; só o botão "Controles" com o manual
	local toque = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	painelAcoes.Visible = toque
	botaoControles.Visible = not toque
	manualControles.Visible = false
	parado = false
	botaoParado.Visible = estado.Modo == "Treino"
	botaoParado.Text = "⏸ " .. Textos.t("PararRobo")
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
	local LB, AB = 96, 100 -- largura / altura de cada botão
	local lista = {
		{ "Soco", "👊", Color3.fromRGB(226, 80, 60), "🖱️ esq./dir." },
		{ "Chute", "🦵", Color3.fromRGB(236, 130, 50), "Shift + 🖱️" },
		{ "Defender", "🛡️", Color3.fromRGB(70, 140, 220), "🖱️ + 🖱️" },
		{ "Pular", "⤴️", Color3.fromRGB(90, 180, 200), "Espaço" },
		{ "Esquivar", "💨", Color3.fromRGB(120, 200, 120), "Shift Shift" },
		{ "Habilidade", "✨", Color3.fromRGB(150, 90, 220), "F" },
	}
	local acoes = criar("Frame", { Name = "Acoes", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -20, 1, -88), Size = UDim2.fromOffset(#lista * LB + (#lista - 1) * 8, AB), BackgroundTransparency = 1, ZIndex = 2, Parent = tela })
	Tema.escalarComTela(criar("UIScale", { Parent = acoes }))
	criar("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = acoes })
	for i, d in lista do
		local b = criar("TextButton", { Name = "Botao_" .. d[1], Size = UDim2.fromOffset(LB, AB), BackgroundColor3 = d[3], Text = "", AutoButtonColor = false, LayoutOrder = i, ZIndex = 3, Parent = acoes })
		Tema.cantos(b, 16)
		Tema.contorno(b, COR.Borda, 3)
		criar("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(190, 190, 190)), Parent = b })
		texto(b, "Icone", d[2], UDim2.fromOffset(0, 6), UDim2.new(1, 0, 0, 40), 34, Enum.TextXAlignment.Center)
		local n = texto(b, "Nome", Textos.t(d[1]), UDim2.fromOffset(4, 48), UDim2.new(1, -8, 0, 26), 20, Enum.TextXAlignment.Center, Color3.new(1, 1, 1))
		criar("UIStroke", { Thickness = 2, Color = COR.Borda, Parent = n })
		local k = texto(b, "Tecla", d[4], UDim2.fromOffset(4, 76), UDim2.new(1, -8, 0, 18), 13, Enum.TextXAlignment.Center, Color3.new(1, 1, 1))
		criar("UIStroke", { Thickness = 1.5, Color = COR.Borda, Parent = k })
		local cd = criar("Frame", { Name = "Recarga", Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.5, ZIndex = 6, Parent = b })
		Tema.cantos(cd, 16)
		local escala = criar("UIScale", { Parent = b })
		b.MouseButton1Down:Connect(function()
			TweenService:Create(escala, TweenInfo.new(0.05), { Scale = 0.9 }):Play()
			local nomeBotao = d[1]
			if nomeBotao == "Defender" then
				bloqueandoBotao = true
			elseif nomeBotao == "Soco" then
				-- toque: alterna as mãos (PA, PA)
				socoToque = socoToque == "M1" and "M2" or "M1"
				golpe(socoToque)
			elseif nomeBotao == "Chute" then
				chuteToque = chuteToque == "P1" and "P2" or "P1"
				golpe(chuteToque)
			elseif nomeBotao == "Pular" then
				pular()
			elseif nomeBotao == "Esquivar" then
				arrancar(vetorMov())
			else
				acao(nomeBotao)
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

	painelAcoes = acoes

	-- PC: botão "Controles" embaixo, abre/fecha o manual
	botaoControles = criar("TextButton", { Name = "BotaoControles", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -20), Size = UDim2.fromOffset(190, 50), BackgroundColor3 = COR.Creme, FontFace = FONTE, Text = "🎮 " .. Textos.t("Controles"), TextScaled = true, TextColor3 = COR.Texto, ZIndex = 3, Parent = tela })
	Tema.cantos(botaoControles, 12)
	Tema.contorno(botaoControles, COR.Borda, 3)
	criar("UITextSizeConstraint", { MaxTextSize = 22, Parent = botaoControles })
	criar("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), Parent = botaoControles })
	manualControles = painel(tela, "ManualControles", UDim2.new(0.5, 0, 1, -82), UDim2.fromOffset(520, 300), Vector2.new(0.5, 1))
	manualControles.Visible = false
	manualControles.ZIndex = 4
	local linhas = {
		{ Textos.t("MouseEsq") .. " / " .. Textos.t("MouseDir"), Textos.t("Soco") },
		{ Textos.t("MouseEsq") .. " + " .. Textos.t("MouseDir"), Textos.t("Defender") },
		{ "Shift + " .. Textos.t("MouseEsq") .. "/" .. Textos.t("MouseDir"), Textos.t("Chute") },
		{ "R + " .. Textos.t("CtrlGolpe"), Textos.t("CtrlPesado") },
		{ "W A S D", Textos.t("CtrlAndar") },
		{ "Q / E", Textos.t("CtrlDesviar") },
		{ Textos.t("CtrlEspaco"), Textos.t("Pular") },
		{ "Shift Shift", Textos.t("Esquivar") },
		{ "F", Textos.t("Habilidade") },
	}
	for i, l in linhas do
		local y = 14 + (i - 1) * 30
		local a = texto(manualControles, "Tecla_" .. i, l[1], UDim2.fromOffset(18, y), UDim2.fromOffset(300, 26), 20, Enum.TextXAlignment.Left)
		local b = texto(manualControles, "Acao_" .. i, l[2], UDim2.fromOffset(330, y), UDim2.fromOffset(175, 26), 20, Enum.TextXAlignment.Left, Color3.fromRGB(110, 104, 104))
		a.ZIndex, b.ZIndex = 5, 5
	end
	botaoControles.Activated:Connect(function()
		manualControles.Visible = not manualControles.Visible
	end)

	-- treino: o jogador decide se o robô inimigo fica parado (para testar combos)
	botaoParado = criar("TextButton", { Name = "BotaoRoboParado", AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 20, 1, -20), Size = UDim2.fromOffset(230, 50), BackgroundColor3 = Color3.fromRGB(80, 160, 240), FontFace = FONTE, Text = "", TextScaled = true, TextColor3 = Color3.new(1, 1, 1), Visible = false, ZIndex = 3, Parent = tela })
	Tema.cantos(botaoParado, 12)
	Tema.contorno(botaoParado, COR.Borda, 3)
	criar("UITextSizeConstraint", { MaxTextSize = 22, Parent = botaoParado })
	criar("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), Parent = botaoParado })
	criar("UIStroke", { Thickness = 2, Color = COR.Borda, ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = botaoParado })
	botaoParado.Activated:Connect(function()
		if not ativa or terminou then
			return
		end
		parado = not parado
		botaoParado.Text = parado and ("▶ " .. Textos.t("SoltarRobo")) or ("⏸ " .. Textos.t("PararRobo"))
		botaoParado.BackgroundColor3 = parado and Color3.fromRGB(240, 170, 30) or Color3.fromRGB(80, 160, 240)
		;(remotos:WaitForChild("AcaoBatalha") :: RemoteEvent):FireServer("AlternarParado")
	end)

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

	-- PvP: o servidor da arena manda "Comecar" quando os dois jogadores chegaram
	remotos:WaitForChild("EstadoBatalha").OnClientEvent:Connect(function(msg)
		if type(msg) == "table" and msg.Comecar and not ativa then
			task.spawn(BatalhaCliente.comecar, msg.Estado)
		end
	end)
	-- tela "esperando oponente" no servidor da arena
	local g = criar("ScreenGui", { Name = "EsperaArena", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 60, Enabled = false, Parent = pg })
	local fundo = criar("Frame", { Name = "Fundo", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(20, 18, 24), Parent = g })
	local tx = texto(fundo, "Texto", "⚔️ " .. Textos.t("EsperandoOponente"), UDim2.new(0.5, -400, 0.5, -40), UDim2.fromOffset(800, 80), 48, Enum.TextXAlignment.Center, Color3.new(1, 1, 1))
	tx.ZIndex = 2
	esperaArena = g
	local function atualizarEspera()
		g.Enabled = workspace:GetAttribute("ServidorArena") == true and not ativa
	end
	workspace:GetAttributeChangedSignal("ServidorArena"):Connect(atualizarEspera)
	atualizarEspera()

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
