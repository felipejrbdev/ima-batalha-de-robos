--!strict
-- Oficina física (GDD 7.6 / 14.3): em vez de uma janela, o jogador "entra" na oficina.
-- • Cenário modelado em ReplicatedStorage.OficinaInterior (criado no Studio). Cada jogador recebe uma
--   cópia LOCAL, escondida abaixo do mapa (y = -300), que só existe enquanto a oficina está aberta.
-- • Câmera travada (ponto "PontoCamera" do modelo), apontada para o robô em cima do altar.
-- • Robô 3D montado com os modelos de ReplicatedStorage.ModelosRobo nos Attachments do Esqueleto (GDD 7.7).
--   Arrastar gira o robô; roda do mouse / pinça dá zoom. Peça nova encaixa animada (0,2 s) com som de impacto.
-- • Interface (layout de referência do criador): categorias à esquerda, grade de peças + detalhe com Equipar,
--   robô no centro-direita com < > para trocar de ROBÔ (até 10), Atributos à direita e Sair embaixo.
-- Mesma interface das outras janelas: { Raiz, abrir, fechar, aoFechar }.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ProximityPromptService = game:GetService("ProximityPromptService")

local Pecas = require(ReplicatedStorage.Shared.Pecas)
local Tema = require(script.Parent.Tema)
local Estado = require(script.Parent.Estado)
local Textos = require(script.Parent.Textos)
local Notificacoes = require(script.Parent.Notificacoes)

local criar = Tema.criar
local jogador = Players.LocalPlayer
local modelosRobo = ReplicatedStorage:WaitForChild("ModelosRobo")

local OficinaFisica = {}

-- ===== Visual =====
local FONTE = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)
local COR = {
	Creme = Color3.fromRGB(255, 249, 237),
	Borda = Color3.fromRGB(26, 49, 54),
	Laranja = Color3.fromRGB(246, 140, 30),
	Parafuso = Color3.fromRGB(168, 160, 154),
	Texto = Color3.fromRGB(30, 26, 28),
	Slot = Color3.fromRGB(186, 208, 198),
	SlotEquipado = Color3.fromRGB(253, 226, 188),
	Trilho = Color3.fromRGB(62, 60, 66),
	Barra = Color3.fromRGB(96, 206, 72),
	Ganho = Color3.fromRGB(170, 240, 120),
	Perda = Color3.fromRGB(226, 72, 60),
}
local MAX_BARRA = { Vida = 80, Ataque = 30, Defesa = 25, Velocidade = 40, Energia = 4 }

-- ===== Câmera / robô =====
local ALTURA_ALVO = 3.4 -- acima do tampo do altar
local ZOOM_MIN = 9
local GIRO_POR_PIXEL = 0.007

-- ===== Estado =====
local janela: any
local tela: ScreenGui
local transicao: Frame
local aberto = false
local ocupado = false
local sala: Model? = nil
local robo: Model? = nil
local esqueleto: Model? = nil
local montadas: { [string]: { Uid: string, Modelo: Model } } = {}
local topo: CFrame = CFrame.new()
local alvo = Vector3.zero
local direcaoCam = Vector3.new(0, 0, 1)
local distBase, dist, distAlvo = 16, 16, 16
local giro, giroAlvo = math.pi, math.pi -- robô de frente para a câmera
local arrastando = false
local ultimoToque: Vector3? = nil
local pincaInicio: number? = nil
local conexoes: { RBXScriptConnection } = {}
local barras: { [string]: { Valor: Frame, Anim: Vector3Value, CorDelta: Color3Value, Texto: TextLabel } } = {}
local estadoAnterior: { [string]: any } = {}

-- ===================================================================
-- Peças de UI no estilo das referências (creme, borda escura, canto laranja, parafusos, "///")
-- ===================================================================
local function texto(pai: Instance, nome: string, valor: string, pos: UDim2, tamanho: UDim2, tamanhoFonte: number, alinhar: Enum.TextXAlignment?, cor: Color3?): TextLabel
	return criar("TextLabel", {
		Name = nome,
		Position = pos,
		Size = tamanho,
		BackgroundTransparency = 1,
		FontFace = FONTE,
		Text = valor,
		TextSize = tamanhoFonte,
		TextColor3 = cor or COR.Texto,
		TextXAlignment = alinhar or Enum.TextXAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 3,
		Parent = pai,
	})
end

local function efeitoClique(b: GuiButton)
	local escala = criar("UIScale", { Name = "EscalaClique", Parent = b })
	b.MouseEnter:Connect(function()
		TweenService:Create(escala, TweenInfo.new(0.1), { Scale = 1.07 }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(escala, TweenInfo.new(0.1), { Scale = 1 }):Play()
	end)
	b.MouseButton1Down:Connect(function()
		TweenService:Create(escala, TweenInfo.new(0.06), { Scale = 0.9 }):Play()
	end)
	b.MouseButton1Up:Connect(function()
		TweenService:Create(escala, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end)
end

-- Peça 3D parada dentro de um quadradinho (ícone do carrossel)
local function icone3D(pai: Instance, id: string)
	local molde = modelosRobo:FindFirstChild(id) :: Model?
	if not molde then
		return
	end
	local vp = criar("ViewportFrame", {
		Name = "Icone3D",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(176, 170, 176),
		LightColor = Color3.fromRGB(255, 244, 230),
		LightDirection = Vector3.new(-0.5, -1, -0.7),
		ZIndex = 3,
		Parent = pai,
	})
	local mundo = criar("WorldModel", { Parent = vp })
	local m = molde:Clone()
	m:PivotTo(Pecas.poseIcone(id))
	m.Parent = mundo
	local cf, tam = m:GetBoundingBox()
	local raio = tam.Magnitude / 2
	local cam = criar("Camera", { FieldOfView = 30, Parent = vp })
	vp.CurrentCamera = cam
	local d = raio / math.tan(math.rad(15)) * 1.02
	local a = math.rad(205)
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(math.sin(a) * d, raio * 0.3, math.cos(a) * d), cf.Position)
end

-- ===================================================================
-- Robô no altar
-- ===================================================================
local function faiscas(pos: Vector3)
	if not esqueleto then
		return
	end
	local raiz = (esqueleto :: Model).PrimaryPart :: BasePart
	local at = criar("Attachment", { Name = "FaiscasEncaixe", Parent = raiz })
	at.WorldPosition = pos
	local pe = criar("ParticleEmitter", {
		Name = "Faiscas",
		Enabled = false,
		Color = ColorSequence.new(Color3.fromRGB(255, 230, 150), Color3.fromRGB(255, 120, 40)),
		LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(0.2, 0.45),
		Speed = NumberRange.new(10, 20),
		SpreadAngle = Vector2.new(180, 180),
		Drag = 5,
		Acceleration = Vector3.new(0, -30, 0),
		Parent = at,
	})
	pe:Emit(18)
	task.delay(1, function()
		at:Destroy()
	end)
end

-- encaixe animado (0,2 s): desce girando e assenta com um tranco (easeOutBack), soltando faíscas
local function animarEncaixe(modelo: Model, encaixe: Attachment)
	local inicio = CFrame.new(0, 3.5, 0) * CFrame.Angles(0, math.rad(50), 0)
	local t0 = os.clock()
	local con: RBXScriptConnection
	con = RunService.RenderStepped:Connect(function()
		if not modelo.Parent then
			con:Disconnect()
			return
		end
		local k = math.clamp((os.clock() - t0) / 0.2, 0, 1)
		local c1, c3 = 1.70158, 2.70158
		local e = 1 + c3 * (k - 1) ^ 3 + c1 * (k - 1) ^ 2
		modelo:PivotTo(encaixe.WorldCFrame * inicio:Lerp(CFrame.new(), e))
		if k >= 1 then
			con:Disconnect()
			modelo:PivotTo(encaixe.WorldCFrame)
			faiscas(encaixe.WorldPosition)
			-- impacto de metal no encaixe
			local som = Instance.new("Sound")
			som.Name = "SomEncaixe"
			som.SoundId = "rbxassetid://73017470510324"
			som.Volume = 0.8
			som.SoundGroup = game:GetService("SoundService"):FindFirstChild("Efeitos") :: SoundGroup?
			som.Parent = game:GetService("SoundService")
			som:Play()
			som.Ended:Once(function()
				som:Destroy()
			end)
		end
	end)
end

local function atualizarRobo(animar: boolean)
	if not esqueleto or not robo then
		return
	end
	local raiz = (esqueleto :: Model).PrimaryPart :: BasePart
	local bracosMudaram = false
	for _, slot in Pecas.Slots do
		local p = Estado.equipadaNoSlot(slot)
		local atual = montadas[slot]
		if p and atual and atual.Uid == p.Uid and not (slot == "Arma" and bracosMudaram) then
			continue
		end
		if atual then
			atual.Modelo:Destroy()
			montadas[slot] = nil
		end
		if p then
			local molde = modelosRobo:FindFirstChild(p.Id) :: Model?
			local encaixe: Attachment?
			if slot == "Arma" then
				local b = montadas.Bracos
				encaixe = b and b.Modelo:FindFirstChild("EncaixeArma", true) :: Attachment?
			else
				encaixe = raiz:FindFirstChild("Encaixe_" .. slot) :: Attachment?
			end
			if molde and encaixe then
				local m = molde:Clone()
				m.Parent = robo
				montadas[slot] = { Uid = p.Uid, Modelo = m }
				if slot == "Bracos" then
					bracosMudaram = true
				end
				if animar then
					animarEncaixe(m, encaixe)
				else
					m:PivotTo(encaixe.WorldCFrame)
				end
			end
		end
	end
end

local function montarCena(): boolean
	if not sala then
		local molde = ReplicatedStorage:WaitForChild("OficinaInterior", 5) :: Model?
		if not molde then
			warn("[Oficina] ReplicatedStorage.OficinaInterior não encontrado (salve o place no Studio).")
			return false
		end
		sala = molde:Clone()
	end
	local s = sala :: Model
	local topoAltar = s:FindFirstChild("TopoAltar", true) :: BasePart
	local pontoCam = s:FindFirstChild("PontoCamera") :: BasePart
	topo = topoAltar.CFrame
	alvo = topo.Position + Vector3.new(0, ALTURA_ALVO, 0)
	direcaoCam = (pontoCam.Position - alvo).Unit
	distBase = (pontoCam.Position - alvo).Magnitude
	dist, distAlvo = distBase, distBase
	giro, giroAlvo = math.pi, math.pi
	-- robô novo a cada abertura (sempre reflete o que está equipado)
	if robo then
		robo:Destroy()
	end
	table.clear(montadas)
	robo = criar("Model", { Name = "RoboOficina", Parent = s })
	esqueleto = (modelosRobo:WaitForChild("Esqueleto") :: Model):Clone()
	local e = esqueleto :: Model
	e.Parent = robo
	;(robo :: Model).PrimaryPart = e.PrimaryPart
	;(robo :: Model):PivotTo(topo * CFrame.Angles(0, giro, 0))
	atualizarRobo(false)
	s.Parent = workspace
	return true
end

-- ===================================================================
-- Painéis
-- ===================================================================
-- Barras de atributo:
--   verde    = valor confirmado que continua
--   amarelo  = ganho em relação ao confirmado
--   vermelho = perda em relação ao confirmado
-- "Confirmar" acontece ao mexer nas setas de OUTRA categoria ou ao sair/entrar na oficina:
-- aí a base passa a ser o robô atual e tudo volta a ficar verde.
local AMARELO_GANHO = Color3.fromRGB(255, 206, 40)
local VERMELHO_PERDA = Color3.fromRGB(226, 64, 52)
local base: any = nil -- totais confirmados

local function confirmar()
	base = Pecas.somar(Estado.idsEquipados())
end

-- ref = robô como está agora; previa = robô com a peça CLICADA no lugar (sem clicar, igual ao robô)
local function atualizarBarras(previa: { string }?)
	local ref = Pecas.somar(Estado.idsEquipados())
	local atual = previa and Pecas.somar(previa) or ref
	for _, attr in Pecas.Atributos do
		local b = barras[attr]
		local vb, va = (ref :: any)[attr] or 0, (atual :: any)[attr] or 0
		local fb = math.clamp(vb / MAX_BARRA[attr], 0, 1)
		local fa = math.clamp(va / MAX_BARRA[attr], 0, 1)
		-- tudo anima suavemente: largura, ponto de corte verde/diferença e cor
		-- vermelho: o fim da barra fica parado e o verde recua para a esquerda, revelando o vermelho
		-- amarelo: o verde fica parado e o fim da barra avança para a direita, preenchendo de amarelo
		local ti = TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(b.Anim, ti, { Value = Vector3.new(math.max(fb, fa), math.min(fb, fa), 0) }):Play()
		if fb ~= fa then
			b.CorDelta.Value = fa > fb and AMARELO_GANHO or VERMELHO_PERDA -- cor certa desde o início do movimento
		end
		local d = va - vb
		b.Texto.Text = d == 0 and tostring(va) or string.format("%d (%s%d)", va, d > 0 and "+" or "", d)
		b.Texto.TextColor3 = d > 0 and Color3.fromRGB(255, 226, 90) or (d < 0 and Color3.fromRGB(255, 120, 110) or Color3.new(1, 1, 1))
	end
end

-- ===== Interface da Oficina (feita no código, layout da referência do criador) =====
-- Tela virtual 1280x720:
--   topo esquerdo: título "Oficina" · coluna de categorias · painel da categoria (grade das peças
--   + detalhe da peça escolhida com Equipar) · centro: robô no altar com < > para trocar de ROBÔ
--   (e "Criar robô" / "Ajudando") · direita: Atributos · canto inferior direito: Sair.
local CATEGORIAS = { "Cabeca", "Tronco", "Bracos", "Pernas", "Arma" }
local CHAVE_CAT = { Cabeca = "Cabecas", Tronco = "Torsos", Bracos = "Bracos", Pernas = "Pernas", Arma = "Armas" }
local categoria = "Cabeca"
local pecaEscolhida: string? = nil
local roboVisto = 1 -- índice mostrado pelas setas (pode ser #Robos+1 = "novo robô")
local ui: { [string]: any } = {}
local ultimoRobo: number? = nil

local function caixa(pai: Instance, nome: string, pos: UDim2, tam: UDim2, cor: Color3?, raio: number?): Frame
	local f = criar("Frame", { Name = nome, Position = pos, Size = tam, BackgroundColor3 = cor or COR.Creme, ZIndex = 2, Parent = pai })
	require(script.Parent.Arte).superficie(f, cor or COR.Creme, raio or 10)
	if nome == "Titulo" or nome == "PainelAtributos" then
		require(script.Parent.Arte).listras(f, true, false, 6)
	end
	return f
end

local function botao(pai: Instance, nome: string, txt: string, pos: UDim2, tam: UDim2, cor: Color3, corTexto: Color3?, fonte: number?): TextButton
	local b = criar("TextButton", { Name = nome, Position = pos, Size = tam, BackgroundColor3 = cor, AutoButtonColor = true, Text = "", ZIndex = 4, Parent = pai })
	require(script.Parent.Arte).superficie(b, cor, 6)
	local t = texto(b, "Texto", txt, UDim2.fromScale(0.04, 0.1), UDim2.fromScale(0.92, 0.8), fonte or 24, Enum.TextXAlignment.Center, corTexto or Color3.new(1, 1, 1))
	t.ZIndex = 5
	if not corTexto then
		criar("UIStroke", { Thickness = 2, Color = COR.Borda, Parent = t })
	end
	efeitoClique(b)
	return b
end

local function corRaridade(r: string): Color3
	local Config = require(ReplicatedStorage.Shared.Config)
	return Config.raridade(r).Cor:Lerp(Color3.new(0, 0, 0), 0.12)
end

local function aviso(ok: boolean, msg: string)
	if not ok then
		Notificacoes.aviso("⚠️", msg, nil, Tema.Cor.Vermelho, 2.5)
	end
end

-- ===== lista da categoria =====
local function pecasDaCategoria(): { any }
	local l = Estado.pecas(categoria, true)
	-- ordem estável: raridade e depois ordem de obtenção (a grade não pula ao equipar)
	table.sort(l, function(a, b)
		local ra, rb = Estado.ordemRaridade(a.Dados.Raridade), Estado.ordemRaridade(b.Dados.Raridade)
		if ra ~= rb then
			return ra > rb
		end
		return a.Ordem < b.Ordem
	end)
	return l
end

local desenharDetalhe: () -> ()

local function desenharLista()
	local grade = ui.Grade :: ScrollingFrame
	for _, c in grade:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	ui.TituloCat.Text = Textos.t(CHAVE_CAT[categoria])
	for slot, b in ui.Cats do
		b.BackgroundColor3 = slot == categoria and COR.Laranja or Color3.fromRGB(58, 56, 62)
	end
	local lista = pecasDaCategoria()
	local eq = Estado.equipadaNoSlot(categoria)
	local existe = false
	for _, p in lista do
		if p.Uid == pecaEscolhida then
			existe = true
		end
	end
	if not existe then
		pecaEscolhida = eq and eq.Uid or (lista[1] and lista[1].Uid)
	end
	for i, p in lista do
		local cel = criar("ImageButton", { Name = "Peca_" .. i, BackgroundColor3 = Color3.fromRGB(70, 68, 76), AutoButtonColor = true, LayoutOrder = i, ZIndex = 3, Parent = grade })
		Tema.cantos(cel, 10)
		local st = criar("UIStroke", { Thickness = p.Uid == pecaEscolhida and 3 or 0, Color = COR.Laranja, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = cel })
		local _ = st
		icone3D(cel, p.Id)
		-- faixa da raridade embaixo
		criar("Frame", { Name = "Raridade", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 4), BackgroundColor3 = corRaridade(p.Dados.Raridade), BorderSizePixel = 0, ZIndex = 4, Parent = cel })
		if eq and eq.Uid == p.Uid then
			local ok = criar("TextLabel", { Name = "Equipada", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 4, 0, -4), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = Color3.fromRGB(80, 190, 70), FontFace = FONTE, Text = "✓", TextScaled = true, TextColor3 = Color3.new(1, 1, 1), ZIndex = 5, Parent = cel })
			Tema.cantos(ok, 11)
			criar("UIStroke", { Thickness = 2, Color = Color3.new(1, 1, 1), Parent = ok })
		else
			local outro = Estado.roboDaPeca(p.Uid)
			if outro then
				local tag = criar("TextLabel", { Name = "EmOutroRobo", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 2, 0, -2), Size = UDim2.fromOffset(26, 18), BackgroundColor3 = Color3.fromRGB(70, 120, 200), FontFace = FONTE, Text = "R" .. outro, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), ZIndex = 5, Parent = cel })
				Tema.cantos(tag, 6)
			end
		end
		cel.Activated:Connect(function()
			pecaEscolhida = p.Uid
			desenharLista()
		end)
	end
	-- atributos: compara a peça clicada com a montada no robô (só ao clicar, não ao passar o mouse)
	local ids = {}
	for _, slot in Pecas.Slots do
		local id
		if slot == categoria and pecaEscolhida then
			for _, x in lista do
				if x.Uid == pecaEscolhida then
					id = x.Id
				end
			end
		end
		if not id then
			local e = Estado.equipadaNoSlot(slot)
			id = e and e.Id
		end
		if id then
			table.insert(ids, id)
		end
	end
	atualizarBarras(ids)
	if #lista == 0 then
		local t = texto(grade, "Vazio", Textos.t("SemPecas"), UDim2.new(), UDim2.new(1, 0, 0, 60), 20, Enum.TextXAlignment.Center, Color3.fromRGB(200, 196, 196))
		t.LayoutOrder = 1
	end
	desenharDetalhe()
end

desenharDetalhe = function()
	local d = ui.Detalhe :: Frame
	for _, c in d:GetChildren() do
		if c.Name ~= "UICorner" and c.Name ~= "UIStroke" then
			c:Destroy()
		end
	end
	local p
	for _, x in Estado.pecas(categoria, true) do
		if x.Uid == pecaEscolhida then
			p = x
		end
	end
	local bEq = ui.Equipar :: TextButton
	if not p then
		texto(d, "Dica", Textos.t("SemPecas"), UDim2.fromScale(0.05, 0.3), UDim2.fromScale(0.9, 0.3), 18, Enum.TextXAlignment.Center, Color3.fromRGB(120, 112, 108))
		bEq.Visible = false
		return
	end
	bEq.Visible = true
	local quadro = criar("Frame", { Name = "Icone", Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(84, 84), BackgroundColor3 = Color3.fromRGB(70, 68, 76), ZIndex = 3, Parent = d })
	Tema.cantos(quadro, 10)
	icone3D(quadro, p.Id)
	texto(d, "Nome", p.Dados.Nome, UDim2.fromOffset(100, 8), UDim2.new(1, -108, 0, 26), 22, Enum.TextXAlignment.Left)
	local selo = criar("Frame", { Name = "Raridade", Position = UDim2.fromOffset(100, 38), Size = UDim2.fromOffset(84, 20), BackgroundColor3 = corRaridade(p.Dados.Raridade), ZIndex = 3, Parent = d })
	Tema.cantos(selo, 10)
	texto(selo, "Texto", Textos.t(p.Dados.Raridade), UDim2.fromScale(0.05, 0.05), UDim2.fromScale(0.9, 0.9), 14, Enum.TextXAlignment.Center, Color3.new(1, 1, 1))
	-- atributos da peça (ícones como na referência)
	local ICONE = { Vida = "❤️", Ataque = "💥", Defesa = "🛡️", Velocidade = "⏩", Energia = "⚡" }
	local partes = {}
	for _, attr in Pecas.Atributos do
		local v = (p.Dados.Atributos :: any)[attr]
		if v and v ~= 0 then
			table.insert(partes, string.format("%s %s%d", ICONE[attr], v > 0 and "+" or "", v))
		end
	end
	texto(d, "Atributos", table.concat(partes, "   "), UDim2.fromOffset(100, 64), UDim2.new(1, -108, 0, 24), 17, Enum.TextXAlignment.Left)
	-- botão: Equipar / Remover / Trazer do Robô N
	local eq = Estado.equipadaNoSlot(categoria)
	local outro = Estado.roboDaPeca(p.Uid)
	local rot = bEq:FindFirstChild("Texto") :: TextLabel
	if eq and eq.Uid == p.Uid then
		rot.Text = Textos.t("Remover")
		bEq.BackgroundColor3 = Color3.fromRGB(214, 70, 56)
	elseif outro then
		-- peça em uso em outro robô: não dá para trazer (só peças de sobra)
		rot.Text = string.format(Textos.t("EmUsoNoRobo"), outro)
		bEq.BackgroundColor3 = Color3.fromRGB(150, 146, 150)
	else
		rot.Text = "🔧 " .. Textos.t("Equipar")
		bEq.BackgroundColor3 = Color3.fromRGB(86, 186, 64)
	end
end

-- ===== robôs (setas do altar) =====
local function desenharRobos()
	local d = Estado.dados
	if not d or not d.Robos then
		return
	end
	local n, espacos = #d.Robos, d.EspacosRobo or #d.Robos
	if roboVisto > n + (n < espacos and 1 or 0) then
		roboVisto = d.RoboAtual or 1
	end
	local novo = roboVisto > n
	local r = d.Robos[roboVisto]
	ui.NomeRobo.Text = novo and Textos.t("NovoRobo") or string.format("%s %d  (%d/%d)", Textos.t("Robo"), roboVisto, roboVisto, espacos)
	ui.Criar.Visible = novo
	ui.Ajudando.Visible = not novo
	if r then
		local rot = ui.Ajudando:FindFirstChild("Texto") :: TextLabel
		-- só robô completo (cabeça, tronco, braços e pernas) ajuda
		local completo = Pecas.completo(r.Pecas or {})
		if not completo then
			rot.Text = "⚠ " .. Textos.t("FaltamPecas")
			ui.Ajudando.BackgroundColor3 = Color3.fromRGB(214, 120, 40)
		else
			rot.Text = r.Ativo and ("✓ " .. Textos.t("Ajudando")) or Textos.t("Descansando")
			ui.Ajudando.BackgroundColor3 = r.Ativo and Color3.fromRGB(86, 186, 64) or Color3.fromRGB(150, 146, 150)
		end
	end
	-- o robô no altar some quando é a vaga de "novo robô"
	if robo then
		for _, x in (robo :: Model):GetDescendants() do
			if x:IsA("BasePart") then
				x.LocalTransparencyModifier = novo and 1 or 0
			end
		end
	end
	ui.SetaEsq.Visible = n + (n < espacos and 1 or 0) > 1
	ui.SetaDir.Visible = ui.SetaEsq.Visible
end

local function trocarRobo(lado: number)
	local d = Estado.dados
	if not d or not d.Robos then
		return
	end
	local n, espacos = #d.Robos, d.EspacosRobo or #d.Robos
	local total = n + (n < espacos and 1 or 0)
	roboVisto = ((roboVisto - 1 + lado) % total) + 1
	if roboVisto <= n and roboVisto ~= d.RoboAtual then
		local ok, msg = Estado.acao("SelecionarRobo", roboVisto)
		aviso(ok, msg)
	end
	confirmar()
	desenharRobos()
end

local function desenharTudo()
	desenharLista()
	desenharRobos()
end

local function criarInterface(pai: Instance)
	-- título
	local titulo = caixa(pai, "Titulo", UDim2.fromOffset(16, 14), UDim2.fromOffset(250, 52))
	texto(titulo, "Texto", "🔧 " .. Textos.t("Oficina"), UDim2.fromOffset(12, 6), UDim2.new(1, -24, 1, -12), 32, Enum.TextXAlignment.Left)
	-- coluna de categorias
	local col = caixa(pai, "Categorias", UDim2.fromOffset(16, 78), UDim2.fromOffset(74, 5 * 64 + 12), Color3.fromRGB(46, 44, 50))
	ui.Cats = {}
	for i, slot in CATEGORIAS do
		local b = criar("TextButton", { Name = "Cat_" .. slot, Position = UDim2.fromOffset(7, 6 + (i - 1) * 64), Size = UDim2.fromOffset(58, 58), BackgroundColor3 = Color3.fromRGB(58, 56, 62), FontFace = FONTE, Text = "", TextScaled = true, TextColor3 = Color3.new(1, 1, 1), AutoButtonColor = true, ZIndex = 3, Parent = col })
		require(script.Parent.Arte).icone(b, slot, 0.5, 0.5, 0.64, Color3.fromRGB(228, 239, 214))
		Tema.cantos(b, 10)
		criar("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8), PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8), Parent = b })
		efeitoClique(b)
		b.Activated:Connect(function()
			if categoria ~= slot then
				categoria = slot
				pecaEscolhida = nil
				confirmar()
				desenharLista()
			end
		end)
		ui.Cats[slot] = b
	end
	-- painel da categoria: grade + detalhe + equipar
	local painel = caixa(pai, "PainelCategoria", UDim2.fromOffset(98, 78), UDim2.fromOffset(300, 560))
	ui.TituloCat = texto(painel, "TituloCategoria", "", UDim2.fromOffset(14, 8), UDim2.new(1, -28, 0, 34), 26, Enum.TextXAlignment.Left)
	local fundoGrade = criar("Frame", { Name = "FundoGrade", Position = UDim2.fromOffset(10, 48), Size = UDim2.new(1, -20, 0, 290), BackgroundColor3 = Color3.fromRGB(46, 44, 50), ZIndex = 2, Parent = painel })
	Tema.cantos(fundoGrade, 10)
	local grade = criar("ScrollingFrame", { Name = "Grade", Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -16), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 5, ScrollBarImageColor3 = COR.Laranja, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 3, Parent = fundoGrade })
	criar("UIGridLayout", { CellSize = UDim2.fromOffset(80, 80), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grade })
	criar("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 2), Parent = grade })
	ui.Grade = grade
	ui.Detalhe = caixa(painel, "Detalhe", UDim2.fromOffset(10, 348), UDim2.new(1, -20, 0, 100), Color3.fromRGB(232, 224, 214), 10)
	ui.Equipar = botao(painel, "BotaoEquipar", "Equipar", UDim2.fromOffset(10, 462), UDim2.new(1, -20, 0, 52), Color3.fromRGB(86, 186, 64), nil, 26)
	ui.Equipar.Activated:Connect(function()
		local p
		for _, x in Estado.pecas(categoria, true) do
			if x.Uid == pecaEscolhida then
				p = x
			end
		end
		if not p then
			return
		end
		local eq = Estado.equipadaNoSlot(categoria)
		if eq and eq.Uid == p.Uid then
			aviso(Estado.acao("Remover", categoria))
		elseif Estado.roboDaPeca(p.Uid) then
			return -- em uso em outro robô
		else
			aviso(Estado.acao("Equipar", p.Uid))
		end
	end)
	texto(painel, "DicaGirar", Textos.t("DicaOficina"), UDim2.fromOffset(10, 524), UDim2.new(1, -20, 0, 24), 15, Enum.TextXAlignment.Center, Color3.fromRGB(110, 104, 104))
	-- atributos (direita)
	local atr = caixa(pai, "PainelAtributos", UDim2.new(1, -286, 0, 150), UDim2.fromOffset(270, 250), Color3.fromRGB(58, 56, 62))
	texto(atr, "Titulo", Textos.t("Atributos"), UDim2.fromOffset(14, 8), UDim2.new(1, -28, 0, 30), 24, Enum.TextXAlignment.Left, Color3.new(1, 1, 1))
	local ICONE = { Vida = "❤️", Ataque = "💥", Defesa = "🛡️", Velocidade = "⏩", Energia = "⚡" }
	for i, attr in Pecas.Atributos do
		local y = 46 + (i - 1) * 40
		texto(atr, "Icone_" .. attr, ICONE[attr], UDim2.fromOffset(12, y), UDim2.fromOffset(30, 30), 22, Enum.TextXAlignment.Center)
		local trilho = criar("Frame", { Name = "Trilho_" .. attr, Position = UDim2.fromOffset(50, y + 6), Size = UDim2.fromOffset(150, 18), BackgroundColor3 = COR.Trilho, ZIndex = 3, Parent = atr })
		Tema.cantos(trilho, 9)
		local valor = criar("Frame", { Name = "Valor", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.new(1, 1, 1), ZIndex = 4, Parent = trilho })
		Tema.cantos(valor, 9)
		local grad = criar("UIGradient", { Name = "Cores", Parent = valor })
		local anim = criar("Vector3Value", { Name = "Anim", Parent = valor })
		local corDelta = criar("Color3Value", { Name = "CorDelta", Value = AMARELO_GANHO, Parent = valor })
		local function pintar()
			local largura = anim.Value.X
			local r = largura > 0 and math.clamp(anim.Value.Y / largura, 0, 1) or 1
			valor.Size = UDim2.fromScale(largura, 1)
			valor.Visible = largura > 0.002
			local verde, outra = COR.Barra, corDelta.Value
			if r >= 0.999 then
				grad.Color = ColorSequence.new(verde)
			elseif r <= 0.001 then
				grad.Color = ColorSequence.new(outra)
			else
				grad.Color = ColorSequence.new({
					ColorSequenceKeypoint.new(0, verde),
					ColorSequenceKeypoint.new(r, verde),
					ColorSequenceKeypoint.new(math.min(r + 0.001, 0.9999), outra),
					ColorSequenceKeypoint.new(1, outra),
				})
			end
		end
		anim.Changed:Connect(pintar)
		corDelta.Changed:Connect(pintar)
		pintar()
		local t = texto(atr, "Valor_" .. attr, "0", UDim2.fromOffset(206, y), UDim2.fromOffset(58, 30), 18, Enum.TextXAlignment.Right, Color3.new(1, 1, 1))
		barras[attr] = { Valor = valor, Anim = anim, CorDelta = corDelta, Texto = t } :: any
	end
	-- robôs: setas ao lado do altar, nome, criar/ajudando (centro-direita, como na referência)
	ui.SetaEsq = botao(pai, "SetaRoboEsquerda", "<", UDim2.new(0.5, -10, 1, -170), UDim2.fromOffset(56, 56), COR.Creme, COR.Borda, 34)
	ui.SetaDir = botao(pai, "SetaRoboDireita", ">", UDim2.new(0.5, 290, 1, -170), UDim2.fromOffset(56, 56), COR.Creme, COR.Borda, 34)
	ui.SetaEsq.Activated:Connect(function()
		trocarRobo(-1)
	end)
	ui.SetaDir.Activated:Connect(function()
		trocarRobo(1)
	end)
	local placa = caixa(pai, "PlacaRobo", UDim2.new(0.5, 56, 1, -168), UDim2.fromOffset(224, 50))
	ui.NomeRobo = texto(placa, "Nome", "", UDim2.fromOffset(8, 6), UDim2.new(1, -16, 1, -12), 22, Enum.TextXAlignment.Center)
	ui.Ajudando = botao(pai, "BotaoAjudando", "", UDim2.new(0.5, 66, 1, -108), UDim2.fromOffset(204, 42), Color3.fromRGB(86, 186, 64), nil, 20)
	ui.Ajudando.Activated:Connect(function()
		aviso(Estado.acao("AtivarRobo", roboVisto))
	end)
	ui.Criar = botao(pai, "BotaoCriarRobo", "＋ " .. Textos.t("CriarRobo"), UDim2.new(0.5, 66, 1, -108), UDim2.fromOffset(204, 42), Color3.fromRGB(70, 130, 210), nil, 20)
	ui.Criar.Activated:Connect(function()
		local ok, msg = Estado.acao("CriarRobo")
		aviso(ok, msg)
		if ok and Estado.dados then
			roboVisto = Estado.dados.RoboAtual or roboVisto
		end
	end)
	-- sair
	local sair = botao(pai, "BotaoSair", "✖  " .. Textos.t("Sair"), UDim2.new(1, -196, 1, -76), UDim2.fromOffset(180, 60), COR.Laranja, nil, 28)
	sair.Activated:Connect(function()
		janela:fechar()
	end)
end

-- ===================================================================
-- Entrar / sair
-- ===================================================================
local function fade(para: number, tempo: number)
	local tw = TweenService:Create(transicao, TweenInfo.new(tempo, Enum.EasingStyle.Quad), { BackgroundTransparency = para })
	tw:Play()
	tw.Completed:Wait()
end

-- trava/destrava o personagem (este jogo não usa o PlayerModule padrão, então mexemos no Humanoid)
local function travarPersonagem(travar: boolean)
	local hum = jogador.Character and jogador.Character:FindFirstChildOfClass("Humanoid")
	if not hum then
		return
	end
	if travar then
		estadoAnterior.WalkSpeed = hum.WalkSpeed
		estadoAnterior.JumpPower = hum.JumpPower
		estadoAnterior.JumpHeight = hum.JumpHeight
		hum.WalkSpeed = 0
		hum.JumpPower = 0
		hum.JumpHeight = 0
	else
		hum.WalkSpeed = estadoAnterior.WalkSpeed or 16
		hum.JumpPower = estadoAnterior.JumpPower or 50
		hum.JumpHeight = estadoAnterior.JumpHeight or 7.2
	end
end

local function aoQuadro(dt: number)
	local k = math.min(1, dt * 12)
	giro += (giroAlvo - giro) * k
	dist += (distAlvo - dist) * k
	if robo then
		(robo :: Model):PivotTo(topo * CFrame.Angles(0, giro, 0))
	end
	local cam = workspace.CurrentCamera
	local direita = direcaoCam:Cross(Vector3.yAxis).Unit
	local desvio = direita * dist * 0.2 -- robô fica no centro-direita da tela (layout da referência)
	cam.CFrame = CFrame.lookAt(alvo + desvio + direcaoCam * dist, alvo + desvio)
end

local function ligarEntrada()
	table.insert(conexoes, RunService.RenderStepped:Connect(aoQuadro))
	table.insert(conexoes, UserInputService.InputBegan:Connect(function(input, processado)
		if processado then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			arrastando = true
			ultimoToque = input.Position
		end
	end))
	table.insert(conexoes, UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			arrastando = false
			ultimoToque = nil
		end
	end))
	table.insert(conexoes, UserInputService.InputChanged:Connect(function(input, processado)
		if input.UserInputType == Enum.UserInputType.MouseWheel and not processado then
			distAlvo = math.clamp(distAlvo - input.Position.Z * 1.5, ZOOM_MIN, distBase * 1.15)
		elseif arrastando and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
			local anterior = ultimoToque or input.Position
			giroAlvo += (input.Position.X - anterior.X) * GIRO_POR_PIXEL
			ultimoToque = input.Position
		end
	end))
	table.insert(conexoes, UserInputService.TouchPinch:Connect(function(_, escala, _, estado)
		if estado == Enum.UserInputState.Begin then
			pincaInicio = distAlvo
		elseif pincaInicio and escala > 0 then
			distAlvo = math.clamp((pincaInicio :: number) / escala, ZOOM_MIN, distBase * 1.15)
		end
	end))
end

local function desligarEntrada()
	for _, c in conexoes do
		c:Disconnect()
	end
	table.clear(conexoes)
	arrastando = false
end

function OficinaFisica.criar(pai: Instance)
	local playerGui = jogador:WaitForChild("PlayerGui")
	tela = criar("ScreenGui", { Name = "OficinaFisica", ResetOnSpawn = false, IgnoreGuiInset = true, Enabled = false, DisplayOrder = 8, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = playerGui })
	local area = Tema.areaTelaCheia(tela, "Layout")
	criarInterface(area)

	local telaTransicao = criar("ScreenGui", { Name = "OficinaTransicao", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 100, Parent = playerGui })
	transicao = criar("Frame", { Name = "Escuro", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, Parent = telaTransicao })

	Estado.alterado.Event:Connect(function()
		if aberto then
			if Estado.dados and Estado.dados.RoboAtual ~= nil and roboVisto <= #(Estado.dados.Robos or {}) then
				roboVisto = Estado.dados.RoboAtual
			end
			-- trocou de robô: a comparação das barras recomeça do robô novo
			if Estado.dados and Estado.dados.RoboAtual ~= ultimoRobo then
				ultimoRobo = Estado.dados.RoboAtual
				confirmar()
			end
			atualizarRobo(true)
			desenharTudo()
		end
	end)

	janela = { Raiz = tela, aoFechar = Instance.new("BindableEvent") }
	function janela.abrir(self)
		if aberto or ocupado then
			return
		end
		aberto, ocupado = true, true
		task.spawn(function()
			fade(0, 0.25)
			if not montarCena() then
				aberto, ocupado = false, false
				fade(1, 0.25)
				self.aoFechar:Fire()
				return
			end
			jogador:SetAttribute("NaOficina", true) -- o ímã ignora cliques enquanto estiver na oficina
			local cam = workspace.CurrentCamera
			estadoAnterior.TipoCamera = cam.CameraType
			estadoAnterior.FOV = cam.FieldOfView
			cam.CameraType = Enum.CameraType.Scriptable
			cam.FieldOfView = 50
			travarPersonagem(true)
			local hud = playerGui:FindFirstChild("HUD") :: ScreenGui?
			if hud then
				hud.Enabled = false
			end
			ProximityPromptService.Enabled = false
			roboVisto = Estado.dados and Estado.dados.RoboAtual or 1
			ultimoRobo = roboVisto
			pecaEscolhida = nil
			confirmar() -- ao entrar (e depois de sair) tudo começa confirmado/verde
			desenharTudo()
			tela.Enabled = true
			ligarEntrada()
			aoQuadro(1)
			fade(1, 0.35)
			ocupado = false
		end)
	end
	function janela.fechar(self)
		if not aberto or ocupado then
			return
		end
		ocupado = true
		task.spawn(function()
			fade(0, 0.22)
			desligarEntrada()
			tela.Enabled = false
			if sala then
				(sala :: Model).Parent = nil
			end
			local cam = workspace.CurrentCamera
			cam.CameraType = estadoAnterior.TipoCamera or Enum.CameraType.Custom
			cam.FieldOfView = estadoAnterior.FOV or 70
			local hum = jogador.Character and jogador.Character:FindFirstChildOfClass("Humanoid")
			if hum then
				cam.CameraSubject = hum
			end
			travarPersonagem(false)
			local hud = playerGui:FindFirstChild("HUD") :: ScreenGui?
			if hud then
				hud.Enabled = true
			end
			ProximityPromptService.Enabled = true
			jogador:SetAttribute("NaOficina", nil)
			aberto = false
			self.aoFechar:Fire()
			fade(1, 0.3)
			ocupado = false
		end)
	end
	local _ = pai
	return janela
end

return OficinaFisica
