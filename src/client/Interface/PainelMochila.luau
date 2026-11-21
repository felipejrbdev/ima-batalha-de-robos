--!strict
-- Mochila (GDD 6.5 / 14.6) com as imagens do criador (LOJAHUD_2 = painel, COMPRARITENS_ = cards).
-- • Abas: Todas, Cabeças, Troncos, Braços, Pernas, Armas, Ímãs (mochila-ímã).
-- • Lista em REPARTIÇÕES por raridade (mais rara em cima). ★ favorita, ✓ montada num robô.
-- • Botão branco "Selecionar": liga o modo de seleção (cards ganham o quadradinho, clicar em qualquer
--   parte do card marca, "Todos ☐" em cada repartição); vira "Cancelar" para sair. Montar peças é na Oficina.
-- • Direita: item selecionado em 3D girando (quadro escuro), raridade + nome, atributos e Vender
--   (vermelho: vende as marcadas ou a selecionada). ★ no canto do quadro 3D = favoritar.
-- • Aba Ímãs: mochilas-ímã compradas; o botão branco vira "Equipar".
-- Textos escritos pelo jogo (Textos.luau). Coordenadas em px da imagem do painel (1402x983)
-- ou do card (818x1174).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local Pecas = require(ReplicatedStorage.Shared.Pecas)
local Tema = require(script.Parent.Tema)
local Estado = require(script.Parent.Estado)
local Textos = require(script.Parent.Textos)
local Notificacoes = require(script.Parent.Notificacoes)
local ModeloIma = require(ReplicatedStorage.Shared.ModeloIma)

local criar = Tema.criar
local modelosRobo = ReplicatedStorage:WaitForChild("ModelosRobo")

local PainelMochila = {}

local IMG = {
	Painel = "rbxassetid://123265860655819", -- LOJAHUD_2 do criador
	Card = "rbxassetid://124886299594862", -- COMPRARITENS_ (card simples)
	CardSelecao = "rbxassetid://89668645282748", -- COMPRARITENS_ (card com quadradinho)
	Abas = {
		{ Normal = "rbxassetid://131896153006127", Sel = "rbxassetid://95418118764701" },
		{ Normal = "rbxassetid://94489234279120", Sel = "rbxassetid://80132083997132" },
		{ Normal = "rbxassetid://132955059436930", Sel = "rbxassetid://119528642277800" },
		{ Normal = "rbxassetid://72114211674803", Sel = "rbxassetid://110474943950095" },
		{ Normal = "rbxassetid://74623660017961", Sel = "rbxassetid://119945096014550" },
		{ Normal = "rbxassetid://100460418886635", Sel = "rbxassetid://105771987874347" },
		{ Normal = "rbxassetid://132976304748267", Sel = "rbxassetid://131230937917349" },
	},
}
local PW, PH = 1402, 983
local CW, CH = 818, 1174
local LARGURA = 900
local K = LARGURA / PW
local ESCURO = Color3.fromRGB(28, 26, 30)
local FONTE = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)

local ABAS = {
	{ Slot = nil, Chave = "Todas" },
	{ Slot = "Cabeca", Chave = "Cabecas" },
	{ Slot = "Tronco", Chave = "Troncos" },
	{ Slot = "Bracos", Chave = "Bracos" },
	{ Slot = "Pernas", Chave = "Pernas" },
	{ Slot = "Arma", Chave = "Armas" },
	{ Slot = "Ima", Chave = "Imas" }, -- mochila-ímã (ainda sem itens)
}
-- área da lista (quadro grande da esquerda) e faixa das abas dentro dela
local LISTA = { 112, 300, 870, 852 }
local ABA_Y0, ABA_Y1 = 302, 342

local janela: any
local raiz: Frame
local painel: ImageButton
local grade: ScrollingFrame
local marcadas: { [string]: boolean } = {} -- peças marcadas para vender juntas
local largCard = 0
local detalhe: Frame
local rotuloDinheiro: TextLabel
local botoesAba: { ImageButton } = {}
local abaAtual = 1
local selecionada: string? = nil
local confirmacao: Frame
local vista: ViewportFrame -- quadro escuro: peça 3D girando
local vistaMundo: WorldModel
local vistaCam: Camera
local vistaInfo = { Id = "", Centro = Vector3.zero, Dist = 10, Ang = 0 }
local botaoEstrela: TextButton
local selecionando = false -- modo de seleção para vender várias
local imaSelecionado: string? = nil -- aba Ímãs

local function R(x0: number, y0: number, x1: number, y1: number, w: number?, h: number?): (UDim2, UDim2)
	local W, H = w or PW, h or PH
	return UDim2.fromScale(x0 / W, y0 / H), UDim2.fromScale((x1 - x0) / W, (y1 - y0) / H)
end

local function texto(pai: Instance, nome: string, valor: string, caixa: { number }, alturaPx: number, alinhar: Enum.TextXAlignment?, cor: Color3?, w: number?, h: number?, fator: number?): TextLabel
	local p, s = R(caixa[1], caixa[2], caixa[3], caixa[4], w, h)
	return criar("TextLabel", {
		Name = nome,
		Position = p,
		Size = s,
		BackgroundTransparency = 1,
		FontFace = FONTE,
		Text = valor,
		TextScaled = true,
		TextWrapped = true,
		TextColor3 = cor or ESCURO,
		TextXAlignment = alinhar or Enum.TextXAlignment.Left,
		ZIndex = 3,
		Parent = pai,
	}, { criar("UITextSizeConstraint", { MaxTextSize = math.max(8, math.floor(alturaPx * (fator or K) + 0.5)) }) })
end

local function efeitoClique(b: GuiButton)
	local escala = criar("UIScale", { Name = "EscalaClique", Parent = b })
	b.MouseEnter:Connect(function()
		TweenService:Create(escala, TweenInfo.new(0.1), { Scale = 1.04 }):Play()
	end)
	b.MouseLeave:Connect(function()
		TweenService:Create(escala, TweenInfo.new(0.1), { Scale = 1 }):Play()
	end)
	b.MouseButton1Down:Connect(function()
		TweenService:Create(escala, TweenInfo.new(0.06), { Scale = 0.94 }):Play()
	end)
	b.MouseButton1Up:Connect(function()
		TweenService:Create(escala, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end)
end

-- botão invisível por cima de um botão desenhado no painel
local function botaoArea(nome: string, caixa: { number }): TextButton
	local p, s = R(caixa[1], caixa[2], caixa[3], caixa[4])
	return criar("TextButton", { Name = nome, Position = p, Size = s, BackgroundTransparency = 1, Text = "", ZIndex = 4, Parent = painel })
end

local function icone3D(pai: Instance, id: string, caixa: UDim2, pos: UDim2)
	local molde = modelosRobo:FindFirstChild(id) :: Model?
	if not molde then
		return
	end
	local vp = criar("ViewportFrame", { Name = "Icone3D", Position = pos, Size = caixa, BackgroundTransparency = 1, Ambient = Color3.fromRGB(176, 170, 176), LightColor = Color3.fromRGB(255, 244, 230), LightDirection = Vector3.new(-0.5, -1, -0.7), ZIndex = 3, Parent = pai })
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

-- ===== Confirmação =====
local function confirmar(mensagem: string, aoSim: () -> ())
	confirmacao.Visible = true
	(confirmacao:FindFirstChild("Texto", true) :: TextLabel).Text = mensagem
	local sim = confirmacao:FindFirstChild("BotaoSim", true) :: TextButton
	local nao = confirmacao:FindFirstChild("BotaoNao", true) :: TextButton
	local c1, c2
	c1 = sim.Activated:Connect(function()
		c1:Disconnect()
		c2:Disconnect()
		confirmacao.Visible = false
		aoSim()
	end)
	c2 = nao.Activated:Connect(function()
		c1:Disconnect()
		c2:Disconnect()
		confirmacao.Visible = false
	end)
end

-- ===== Lista =====
local function pecasDaAba(): { Estado.PecaCliente }
	local slot = ABAS[abaAtual].Slot
	if slot == "Ima" then
		return {} -- mochilas-ímã: categoria pronta, itens chegam depois
	end
	return Estado.pecas(slot, true)
end

local function corRaridade(nome: string): Color3
	return Config.raridade(nome).Cor:Lerp(Color3.new(0, 0, 0), 0.12)
end

local desenharDetalhe: () -> ()

local function card(p: Estado.PecaCliente, ordem: number, pai: Instance)
	local sel = p.Uid == selecionada
	local vendavel = not p.Equipada and not p.Favorita
	local comCaixa = selecionando and vendavel
	local b = criar("ImageButton", { Name = "Peca_" .. p.Uid:sub(1, 8), BackgroundTransparency = 1, Image = comCaixa and IMG.CardSelecao or IMG.Card, ScaleType = Enum.ScaleType.Fit, LayoutOrder = ordem, Parent = pai })
	efeitoClique(b)
	local kc = largCard / CW
	if sel then
		-- moldura laranja só no corpo do card (sem o quadradinho)
		local pM, sM = R(0, 15, 811, 1174, CW, CH)
		local mold = criar("Frame", { Name = "Selecionada", Position = pM, Size = sM, BackgroundTransparency = 1, ZIndex = 2, Parent = b })
		Tema.cantos(mold, 14)
		criar("UIStroke", { Thickness = 3, Color = Color3.fromRGB(255, 160, 30), Parent = mold })
	end
	icone3D(b, p.Id, UDim2.fromScale(560 / CW, 520 / CH), UDim2.fromScale(125 / CW, 230 / CH))
	texto(b, "Nome", p.Dados.Nome, { 70, 790, 740, 930 }, 120, Enum.TextXAlignment.Center, ESCURO, CW, CH, kc)
	-- selo da raridade
	local pS, sS = R(170, 960, 640, 1070, CW, CH)
	local selo = criar("Frame", { Name = "SeloRaridade", Position = pS, Size = sS, BackgroundColor3 = corRaridade(p.Dados.Raridade), ZIndex = 3, Parent = b })
	Tema.cantos(selo, 8)
	texto(selo, "Texto", Textos.t(p.Dados.Raridade), { 0.05, 0.1, 0.95, 0.9 }, 90, Enum.TextXAlignment.Center, Color3.new(1, 1, 1), 1, 1, kc)
	if p.Favorita then
		texto(b, "Estrela", "★", { 60, 70, 220, 230 }, 150, Enum.TextXAlignment.Center, Color3.fromRGB(255, 196, 40), CW, CH, kc)
	end
	if p.Equipada then
		local pE, sE = R(620, 60, 770, 210, CW, CH)
		local tag = criar("Frame", { Name = "MarcaEquipada", Position = pE, Size = sE, BackgroundColor3 = Color3.fromRGB(96, 196, 72), ZIndex = 4, Parent = b })
		Tema.cantos(tag, 40)
		Tema.contorno(tag, Color3.new(1, 1, 1), 2)
		texto(tag, "Check", "✓", { 0, 0, 1, 1 }, 120, Enum.TextXAlignment.Center, Color3.new(1, 1, 1), 1, 1, kc)
	end
	if comCaixa and marcadas[p.Uid] then
		-- ✓ no quadradinho desenhado do card
		local pC, sC = R(560, 0, 818, 260, CW, CH)
		local caixa = criar("Frame", { Name = "Selecao", Position = pC, Size = sC, BackgroundTransparency = 1, ZIndex = 5, Parent = b })
		texto(caixa, "Marca", "✓", { 0.12, 0.05, 0.88, 0.9 }, 230, Enum.TextXAlignment.Center, Color3.fromRGB(240, 130, 20), 1, 1, kc).ZIndex = 6
	end
	b.Activated:Connect(function()
		selecionada = p.Uid
		if comCaixa then
			-- modo seleção: clicar em qualquer parte do card marca/desmarca
			marcadas[p.Uid] = not marcadas[p.Uid] or nil
		end
		PainelMochila.atualizar()
	end)
end

-- repartição de uma raridade: linha com o nome + "Todos" à direita, e os cards embaixo
local function secao(raridade: string, pecas: { Estado.PecaCliente }, ordem: number)
	local f = criar("Frame", { Name = "Secao_" .. raridade, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = ordem, Parent = grade })
	criar("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder, Parent = f })
	local linha = criar("Frame", { Name = "Linha", Size = UDim2.new(1, 0, 0, 28), BackgroundTransparency = 1, LayoutOrder = 1, Parent = f })
	local cor = corRaridade(raridade)
	local titulo = criar("TextLabel", {
		Name = "Titulo",
		Size = UDim2.new(0.6, 0, 1, 0),
		BackgroundTransparency = 1,
		FontFace = FONTE,
		Text = string.format("%s  (%d)", Textos.t(raridade), #pecas),
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = cor,
		Parent = linha,
	})
	criar("UITextSizeConstraint", { MaxTextSize = 20, Parent = titulo })
	criar("UIStroke", { Thickness = 1.5, Color = Color3.fromRGB(40, 34, 34), Parent = titulo })
	criar("Frame", { Name = "Divisoria", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = cor, BorderSizePixel = 0, Parent = linha })
	local vendaveis = {}
	for _, x in pecas do
		if not x.Equipada and not x.Favorita then
			table.insert(vendaveis, x.Uid)
		end
	end
	if selecionando and #vendaveis > 0 then
		local todas = true
		for _, uid in vendaveis do
			if not marcadas[uid] then
				todas = false
			end
		end
		local caixa = criar("TextButton", {
			Name = "SelecionarTodos",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, 0, 0.5, -1),
			Size = UDim2.fromOffset(22, 22),
			BackgroundColor3 = todas and Color3.fromRGB(251, 150, 30) or Color3.new(1, 1, 1),
			Text = todas and "✓" or "",
			FontFace = FONTE,
			TextScaled = true,
			TextColor3 = Color3.new(1, 1, 1),
			AutoButtonColor = false,
			Parent = linha,
		})
		Tema.cantos(caixa, 6)
		Tema.contorno(caixa, Color3.fromRGB(70, 66, 66), 2)
		local rot = criar("TextLabel", {
			Name = "TextoTodos",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -28, 0.5, -1),
			Size = UDim2.fromOffset(90, 20),
			BackgroundTransparency = 1,
			FontFace = FONTE,
			Text = Textos.t("Todos"),
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = ESCURO,
			Parent = linha,
		})
		criar("UITextSizeConstraint", { MaxTextSize = 16, Parent = rot })
		caixa.Activated:Connect(function()
			for _, uid in vendaveis do
				marcadas[uid] = (not todas) or nil
			end
			PainelMochila.atualizar()
		end)
	end
	local g = criar("Frame", { Name = "Cards", Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, LayoutOrder = 2, Parent = f })
	criar("UIGridLayout", { CellSize = UDim2.fromOffset(largCard, largCard * CH / CW), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = g })
	for i, x in pecas do
		card(x, i, g)
	end
end

-- prévia 3D de uma mochila-ímã num ViewportFrame
local function previaIma(pai: Instance, id: string, pos: UDim2, tam: UDim2): ViewportFrame
	local vp = criar("ViewportFrame", { Name = "PreviaIma", Position = pos, Size = tam, BackgroundTransparency = 1, Ambient = Color3.fromRGB(176, 170, 176), LightColor = Color3.fromRGB(255, 244, 230), LightDirection = Vector3.new(-0.5, -1, -0.7), ZIndex = 3, Parent = pai })
	local mundo = criar("WorldModel", { Parent = vp })
	local m = ModeloIma.previa(id)
	m.Parent = mundo
	local cf, t = m:GetBoundingBox()
	local cam = criar("Camera", { FieldOfView = 30, Parent = vp })
	vp.CurrentCamera = cam
	local d = (t.Magnitude / 2) / math.tan(math.rad(15)) * 1.0
	cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(-d * 0.8, d * 0.25, -d * 0.6), cf.Position)
	return vp
end

local function cardIma(def: any, ordem: number, pai: Instance)
	local equipado = Estado.dados and Estado.dados.ImaEquipado == def.Id
	local b = criar("ImageButton", { Name = "Ima_" .. def.Id, BackgroundTransparency = 1, Image = IMG.Card, ScaleType = Enum.ScaleType.Fit, LayoutOrder = ordem, Parent = pai })
	efeitoClique(b)
	local kc = largCard / CW
	if imaSelecionado == def.Id then
		local pM, sM = R(0, 15, 811, 1174, CW, CH)
		local mold = criar("Frame", { Name = "Selecionada", Position = pM, Size = sM, BackgroundTransparency = 1, ZIndex = 2, Parent = b })
		Tema.cantos(mold, 14)
		criar("UIStroke", { Thickness = 3, Color = Color3.fromRGB(255, 160, 30), Parent = mold })
	end
	previaIma(b, def.Id, UDim2.fromScale(125 / CW, 230 / CH), UDim2.fromScale(560 / CW, 520 / CH))
	texto(b, "Nome", def.Nome, { 70, 790, 740, 930 }, 120, Enum.TextXAlignment.Center, ESCURO, CW, CH, kc)
	texto(b, "Raio", string.format("⌀ %d", def.Raio), { 120, 960, 700, 1070 }, 90, Enum.TextXAlignment.Center, Color3.fromRGB(90, 86, 86), CW, CH, kc)
	if equipado then
		local pE, sE = R(620, 60, 770, 210, CW, CH)
		local tag = criar("Frame", { Name = "MarcaEquipada", Position = pE, Size = sE, BackgroundColor3 = Color3.fromRGB(96, 196, 72), ZIndex = 4, Parent = b })
		Tema.cantos(tag, 40)
		Tema.contorno(tag, Color3.new(1, 1, 1), 2)
		texto(tag, "Check", "✓", { 0, 0, 1, 1 }, 120, Enum.TextXAlignment.Center, Color3.new(1, 1, 1), 1, 1, kc)
	end
	b.Activated:Connect(function()
		imaSelecionado = def.Id
		PainelMochila.atualizar()
	end)
end

local function totalMarcado(): (number, number, { string })
	local n, total, lista = 0, 0, {}
	for _, x in Estado.pecas(nil, true) do
		if marcadas[x.Uid] and not x.Equipada and not x.Favorita then
			n += 1
			total += Config.raridade(x.Dados.Raridade).Venda
			table.insert(lista, x.Uid)
		end
	end
	return n, total, lista
end

function PainelMochila.atualizar()
	if not janela or not raiz.Visible then
		return
	end
	rotuloDinheiro.Text = Tema.formatarDinheiro(Estado.dados and Estado.dados.Dinheiro or 0)
	for i, b in botoesAba do
		b.Image = i == abaAtual and IMG.Abas[i].Sel or IMG.Abas[i].Normal
	end
	for _, c in grade:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local lista = pecasDaAba()
	local existe = false
	for _, p in lista do
		if p.Uid == selecionada then
			existe = true
		end
	end
	if not existe then
		selecionada = lista[1] and lista[1].Uid or nil
	end
	-- limpa marcações de peças que sumiram
	local existentes = {}
	for _, x in Estado.pecas(nil, true) do
		existentes[x.Uid] = true
	end
	for uid in marcadas do
		if not existentes[uid] then
			marcadas[uid] = nil
		end
	end
	-- repartições por raridade: a mais rara em cima, a mais comum embaixo
	local porRaridade: { [string]: { Estado.PecaCliente } } = {}
	for _, x in lista do
		local r = x.Dados.Raridade
		porRaridade[r] = porRaridade[r] or {}
		table.insert(porRaridade[r], x)
	end
	local ordem = 0
	for i = #Config.Raridades, 1, -1 do
		local r = Config.Raridades[i].Nome
		local grupo = porRaridade[r]
		if grupo then
			ordem += 1
			secao(r, grupo, ordem)
		end
	end
	if ABAS[abaAtual].Slot == "Ima" then
		-- mochilas-ímã que o jogador tem
		local tem = Estado.dados and Estado.dados.Imas or {}
		local g = criar("Frame", { Name = "CardsImas", Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1, Parent = grade })
		criar("UIGridLayout", { CellSize = UDim2.fromOffset(largCard, largCard * CH / CW), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = g })
		for i = #Config.Imas, 1, -1 do
			local def = Config.Imas[i]
			if tem[def.Id] then
				imaSelecionado = imaSelecionado or def.Id
				cardIma(def, #Config.Imas - i + 1, g)
			end
		end
	elseif #lista == 0 then
		local msg = Textos.t("MochilaVazia")
		local vazio = texto(grade, "Vazio", msg, { 0, 0, 1, 1 }, 40, Enum.TextXAlignment.Center, Color3.fromRGB(120, 112, 108), 1, 1)
		vazio.Size = UDim2.new(1, 0, 0, 120)
	end
	desenharDetalhe()
end

-- ===== Detalhe (direita) =====
local rotuloEquipar: TextLabel
local rotuloVender: TextLabel

-- troca a peça do quadro 3D
local function mostrarNaVista(id: string?)
	if vistaInfo.Id == (id or "") then
		return
	end
	vistaInfo.Id = id or ""
	vistaMundo:ClearAllChildren()
	local m: Model
	if id and string.sub(id, 1, 4) == "ima:" then
		m = ModeloIma.previa(string.sub(id, 5))
	else
		local molde = id and modelosRobo:FindFirstChild(id) :: Model?
		if not molde then
			return
		end
		m = (molde :: Model):Clone()
		m:PivotTo(Pecas.poseIcone(id :: string))
	end
	m.Parent = vistaMundo
	local cf, tam = m:GetBoundingBox()
	vistaInfo.Centro = cf.Position
	vistaInfo.Dist = (tam.Magnitude / 2) / math.tan(math.rad(15)) * 1.0
end

desenharDetalhe = function()
	for _, c in detalhe:GetChildren() do
		c:Destroy()
	end
	local peca: Estado.PecaCliente? = nil
	for _, x in pecasDaAba() do
		if x.Uid == selecionada then
			peca = x
		end
	end
	local n, total = totalMarcado()
	local textoVendaMarcadas = n > 0 and string.format("%s %d · %s", Textos.t("Vender"), n, Tema.formatarDinheiro(total)) or nil
	-- botão branco: Selecionar / Cancelar (peças) ou Equipar (ímãs)
	if ABAS[abaAtual].Slot == "Ima" then
		local def = Config.ima(imaSelecionado)
		botaoEstrela.Visible = false
		mostrarNaVista("ima:" .. def.Id)
		local equipado = Estado.dados and Estado.dados.ImaEquipado == def.Id
		rotuloEquipar.Text = equipado and Textos.t("Equipado") or Textos.t("Equipar")
		rotuloVender.Text = "—"
		texto(detalhe, "NomePeca", def.Nome, { 950, 546, 1268, 582 }, 32)
		texto(detalhe, "Desc", def.Descricao, { 960, 592, 1256, 628 }, 18, Enum.TextXAlignment.Left, Color3.fromRGB(90, 86, 86))
		texto(detalhe, "Status", string.format("%s %d   ·   %s x%.2f   ·   %s +%d%%", Textos.t("ImaRaio"), def.Raio, Textos.t("ImaVelocidade"), def.Velocidade, Textos.t("ImaSorte"), math.floor(def.Sorte * 100 + 0.5)), { 960, 640, 1256, 684 }, 20, Enum.TextXAlignment.Left)
		return
	end
	rotuloEquipar.Text = selecionando and Textos.t("CancelarSelecao") or Textos.t("Selecionar")
	if not peca then
		mostrarNaVista(nil)
		botaoEstrela.Visible = false
		texto(detalhe, "Dica", Textos.t("SelecionePeca"), { 955, 595, 1262, 685 }, 30, Enum.TextXAlignment.Center, Color3.fromRGB(120, 112, 108))
		rotuloVender.Text = textoVendaMarcadas or Textos.t("Vender")
		return
	end
	local p = peca :: Estado.PecaCliente
	mostrarNaVista(p.Id)
	botaoEstrela.Visible = true
	botaoEstrela.Text = p.Favorita and "★" or "☆"
	botaoEstrela.TextColor3 = p.Favorita and Color3.fromRGB(255, 200, 40) or Color3.fromRGB(220, 216, 220)
	-- pílula da raridade (no lugar da verde) + nome ao lado
	local pS, sS = R(947, 550, 1041, 578)
	local selo = criar("Frame", { Name = "SeloRaridade", Position = pS, Size = sS, BackgroundColor3 = corRaridade(p.Dados.Raridade), ZIndex = 3, Parent = detalhe })
	Tema.cantos(selo, 14)
	texto(selo, "Texto", Textos.t(p.Dados.Raridade), { 0.06, 0.08, 0.94, 0.92 }, 22, Enum.TextXAlignment.Center, Color3.new(1, 1, 1), 1, 1)
	texto(detalhe, "NomePeca", p.Dados.Nome, { 1050, 546, 1268, 582 }, 32)
	-- quadro claro: slot + atributos (2 colunas) comparados com a equipada
	texto(detalhe, "Slot", Pecas.NomeSlot[p.Dados.Slot] or "", { 960, 594, 1256, 616 }, 20, Enum.TextXAlignment.Left, Color3.fromRGB(90, 86, 86))
	local eq = Estado.equipadaNoSlot(p.Dados.Slot)
	local baseAtr = (eq and eq.Uid ~= p.Uid) and eq.Dados.Atributos or nil
	for i, attr in Pecas.Atributos do
		local col = (i - 1) % 2
		local lin = (i - 1) // 2
		local x0 = 960 + col * 152
		local y0 = 620 + lin * 23
		local v = (p.Dados.Atributos :: any)[attr] or 0
		local antes = baseAtr and ((baseAtr :: any)[attr] or 0) or v
		local d = v - antes
		local cor = ESCURO
		if baseAtr and d > 0 then
			cor = Color3.fromRGB(46, 150, 40)
		elseif baseAtr and d < 0 then
			cor = Color3.fromRGB(214, 58, 46)
		end
		texto(detalhe, "Atr_" .. attr, Textos.t("Atr" .. attr), { x0, y0, x0 + 92, y0 + 21 }, 19, Enum.TextXAlignment.Left)
		local valor = string.format("%s%d", v > 0 and "+" or "", v)
		if baseAtr and d ~= 0 then
			valor ..= (d > 0 and " ▲" or " ▼")
		end
		texto(detalhe, "Val_" .. attr, valor, { x0 + 92, y0, x0 + 146, y0 + 21 }, 19, Enum.TextXAlignment.Right, cor)
	end
	rotuloVender.Text = textoVendaMarcadas or (Textos.t("Vender") .. " " .. Tema.formatarDinheiro(Config.raridade(p.Dados.Raridade).Venda))
end

local function pecaSelecionada(): Estado.PecaCliente?
	for _, x in pecasDaAba() do
		if x.Uid == selecionada then
			return x
		end
	end
	return nil
end

-- ===== Construção =====
function PainelMochila.criar(pai: Instance)
	raiz = criar("Frame", { Name = "Janela_Mochila", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, Visible = false, ZIndex = 10, Parent = pai })
	local fundo = criar("TextButton", { Name = "FundoFechar", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", Parent = raiz })
	local suporte = criar("Frame", { Name = "Suporte", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(LARGURA, LARGURA * PH / PW), BackgroundTransparency = 1, Parent = raiz })
	Tema.escalarComTela(criar("UIScale", { Name = "EscalaTela", Parent = suporte }))
	painel = criar("ImageButton", { Name = "Painel", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, AutoButtonColor = false, Image = IMG.Painel, ScaleType = Enum.ScaleType.Fit, Parent = suporte })
	criar("UIScale", { Name = "EscalaAbrir", Parent = painel })

	texto(painel, "Titulo", string.upper(Textos.t("Mochila")), { 268, 150, 600, 222 }, 60)
	rotuloDinheiro = texto(painel, "Dinheiro", "$0", { 960, 158, 1180, 214 }, 46)
	local fechar = botaoArea("BotaoFechar", { 1228, 138, 1326, 230 })
	efeitoClique(fechar)

	-- abas numa faixa no topo do quadro da lista
	local n = #ABAS
	local gap = 4
	local larg = (LISTA[3] - LISTA[1] - gap * (n - 1)) / n
	for i, a in ABAS do
		local x0 = LISTA[1] + (i - 1) * (larg + gap)
		local p, s = R(x0, ABA_Y0, x0 + larg, ABA_Y1)
		local b = criar("ImageButton", { Name = "Aba_" .. a.Chave, Position = p, Size = s, BackgroundTransparency = 1, Image = IMG.Abas[i].Normal, ScaleType = Enum.ScaleType.Stretch, ZIndex = 3, Parent = painel })
		-- texto à direita do ícone desenhado (ícone ocupa ~1/3 da aba)
		texto(b, "Nome", Textos.t(a.Chave), { 0.36, 0.18, 0.95, 0.82 }, 24, Enum.TextXAlignment.Center, ESCURO, 1, 1)
		efeitoClique(b)
		local pulo = criar("UIScale", { Name = "EscalaSelecao", Parent = b })
		b.Activated:Connect(function()
			if abaAtual ~= i then
				abaAtual = i
				selecionada = nil
				pulo.Scale = 1.12
				TweenService:Create(pulo, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
				PainelMochila.atualizar()
			end
		end)
		botoesAba[i] = b
	end

	local pG, sG = R(LISTA[1], ABA_Y1 + 8, LISTA[3], LISTA[4])
	grade = criar("ScrollingFrame", { Name = "GradePecas", Position = pG, Size = sG, BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 6, ScrollBarImageColor3 = Color3.fromRGB(251, 150, 30), AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 3, Parent = painel })
	largCard = (LARGURA * (LISTA[3] - LISTA[1]) / PW - 14 - 3 * 8) / 4
	criar("UIListLayout", { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, Parent = grade })
	criar("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2), Parent = grade })

	-- quadro escuro: peça 3D girando
	local pV, sV = R(950, 328, 1265, 515)
	local bancada = criar("Frame", {
		Name = "BancadaDeInspecao", Position = pV, Size = sV,
		BackgroundColor3 = Color3.fromRGB(29, 42, 48), BorderSizePixel = 0, ZIndex = 2, Parent = painel,
	})
	Tema.cantos(bancada, 5)
	Tema.contorno(bancada, Color3.fromRGB(93, 110, 116), 2)
	for coluna = 1, 9 do
		criar("Frame", { Position = UDim2.fromScale(coluna / 10, 0), Size = UDim2.new(0, 1, 1, 0),
			BorderSizePixel = 0, BackgroundColor3 = Color3.fromRGB(46, 62, 68), ZIndex = 2, Parent = bancada })
	end
	for linha = 1, 5 do
		criar("Frame", { Position = UDim2.fromScale(0, linha / 6), Size = UDim2.new(1, 0, 0, 1),
			BorderSizePixel = 0, BackgroundColor3 = Color3.fromRGB(46, 62, 68), ZIndex = 2, Parent = bancada })
	end
	vista = criar("ViewportFrame", { Name = "Vista3D", Position = pV, Size = sV, BackgroundTransparency = 1, Ambient = Color3.fromRGB(190, 186, 196), LightColor = Color3.fromRGB(255, 246, 236), LightDirection = Vector3.new(-0.5, -1, -0.7), ZIndex = 3, Parent = painel })
	vistaMundo = criar("WorldModel", { Parent = vista })
	vistaCam = criar("Camera", { FieldOfView = 30, Parent = vista })
	vista.CurrentCamera = vistaCam
	RunService.RenderStepped:Connect(function(dt)
		if not raiz.Visible or vistaInfo.Id == "" then
			return
		end
		vistaInfo.Ang += dt * 1.1
		local a, c, d = vistaInfo.Ang, vistaInfo.Centro, vistaInfo.Dist
		vistaCam.CFrame = CFrame.lookAt(c + Vector3.new(math.sin(a) * d, d * 0.25, math.cos(a) * d), c)
	end)
	-- ★ favoritar no canto do quadro
	local pE, sE = R(1220, 330, 1262, 372)
	botaoEstrela = criar("TextButton", { Name = "BotaoFavoritar", Position = pE, Size = sE, BackgroundTransparency = 1, FontFace = FONTE, Text = "☆", TextScaled = true, TextColor3 = Color3.fromRGB(220, 216, 220), ZIndex = 5, Parent = painel })
	criar("UIStroke", { Thickness = 2, Color = Color3.fromRGB(30, 26, 30), Parent = botaoEstrela })
	efeitoClique(botaoEstrela)

	detalhe = criar("Frame", { Name = "Detalhe", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ZIndex = 3, Parent = painel })

	-- botões desenhados (verde = equipar, vermelho = vender)
	-- botão branco (Selecionar / Cancelar / Equipar ímã) no lugar do verde
	local pB, sB = R(950, 703, 1266, 760)
	local botaoEquipar = criar("TextButton", { Name = "BotaoSelecionar", Position = pB, Size = sB, BackgroundColor3 = Color3.fromRGB(248, 246, 242), AutoButtonColor = true, Text = "", ZIndex = 4, Parent = painel })
	Tema.cantos(botaoEquipar, 10)
	criar("UIStroke", { Thickness = 2.5, Color = Color3.fromRGB(60, 56, 60), ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = botaoEquipar })
	rotuloEquipar = texto(botaoEquipar, "TextoSelecionar", "", { 0.05, 0.12, 0.95, 0.88 }, 38, Enum.TextXAlignment.Center, ESCURO, 1, 1)
	rotuloEquipar.ZIndex = 5
	local botaoVender = botaoArea("BotaoVender", { 950, 772, 1266, 830 })
	rotuloVender = texto(painel, "TextoVender", "", { 965, 780, 1251, 822 }, 36, Enum.TextXAlignment.Center, Color3.new(1, 1, 1))
	criar("UIStroke", { Thickness = 2, Color = Color3.fromRGB(40, 30, 24), Parent = rotuloVender })
	for _, b in { botaoEquipar, botaoVender } do
		efeitoClique(b)
	end

	botaoEquipar.Activated:Connect(function()
		if ABAS[abaAtual].Slot == "Ima" then
			if imaSelecionado then
				local ok, msg = Estado.acao("EquiparIma", imaSelecionado)
				Notificacoes.aviso(ok and "🧲" or "⚠️", msg, nil, ok and Tema.Cor.Verde or Tema.Cor.Vermelho, 2.5)
			end
			return
		end
		-- liga/desliga o modo de seleção
		selecionando = not selecionando
		if not selecionando then
			table.clear(marcadas)
		end
		PainelMochila.atualizar()
	end)
	botaoEstrela.Activated:Connect(function()
		local p = pecaSelecionada()
		if p then
			Estado.acao("Favoritar", p.Uid)
		end
	end)
	botaoVender.Activated:Connect(function()
		if ABAS[abaAtual].Slot == "Ima" then
			return
		end
		local n, total, lista = totalMarcado()
		if n > 0 then
			confirmar(string.format(Textos.t("ConfirmaVendaMarcadas"), n, Tema.formatarDinheiro(total)), function()
				local ok, msg = Estado.acao("VenderLista", lista)
				if ok then
					table.clear(marcadas)
					selecionando = false
				end
				Notificacoes.aviso(ok and "💰" or "⚠️", msg, nil, ok and Tema.Cor.Dinheiro or Tema.Cor.Vermelho, 3)
			end)
			return
		end
		local p = pecaSelecionada()
		if not p then
			return
		end
		if p.Favorita then
			Notificacoes.aviso("★", Textos.t("FavoritaProtegida"), nil, Tema.Cor.Amarelo, 3)
			return
		end
		local valor = Config.raridade(p.Dados.Raridade).Venda
		confirmar(string.format(Textos.t("ConfirmaVenda"), p.Dados.Nome, Textos.t(p.Dados.Raridade), Tema.formatarDinheiro(valor)), function()
			local ok, msg = Estado.acao("Vender", p.Uid)
			Notificacoes.aviso(ok and "💰" or "⚠️", msg, nil, ok and Tema.Cor.Dinheiro or Tema.Cor.Vermelho, 2.5)
		end)
	end)

	-- confirmação
	confirmacao = criar("Frame", { Name = "Confirmacao", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, Visible = false, ZIndex = 30, Parent = painel })
	local caixa = criar("Frame", { Name = "CaixaConfirmacao", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(420, 180), BackgroundColor3 = Color3.fromRGB(242, 236, 230), ZIndex = 31, Parent = confirmacao })
	Tema.cantos(caixa, 14)
	Tema.contorno(caixa, Color3.fromRGB(70, 70, 80), 4)
	local tc = criar("TextLabel", { Name = "Texto", Position = UDim2.fromOffset(18, 14), Size = UDim2.new(1, -36, 0, 90), BackgroundTransparency = 1, FontFace = FONTE, Text = "", TextScaled = true, TextWrapped = true, TextColor3 = ESCURO, ZIndex = 32, Parent = caixa })
	criar("UITextSizeConstraint", { MaxTextSize = 22, Parent = tc })
	for i, info in { { "BotaoSim", "Vender", Color3.fromRGB(214, 70, 56) }, { "BotaoNao", "Cancelar", Color3.fromRGB(200, 196, 192) } } do
		local b = criar("TextButton", { Name = info[1], Position = UDim2.new(i == 1 and 0 or 0.5, i == 1 and 18 or 9, 1, -64), Size = UDim2.new(0.5, -27, 0, 48), BackgroundColor3 = info[3], FontFace = FONTE, Text = Textos.t(info[2]), TextScaled = true, TextColor3 = i == 1 and Color3.new(1, 1, 1) or ESCURO, ZIndex = 32, Parent = caixa })
		Tema.cantos(b, 10)
		Tema.contorno(b, Color3.fromRGB(70, 70, 80), 3)
		criar("UITextSizeConstraint", { MaxTextSize = 22, Parent = b })
	end

	Estado.alterado.Event:Connect(PainelMochila.atualizar)

	janela = { Raiz = raiz, aoFechar = Instance.new("BindableEvent") }
	function janela.abrir(self)
		raiz.Visible = true
		PainelMochila.atualizar()
		local e = painel:FindFirstChild("EscalaAbrir") :: UIScale
		e.Scale = 0.85
		TweenService:Create(e, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	function janela.fechar(self)
		if raiz.Visible then
			raiz.Visible = false
			confirmacao.Visible = false
			self.aoFechar:Fire()
		end
	end
	fechar.Activated:Connect(function()
		janela:fechar()
	end)
	fundo.Activated:Connect(function()
		janela:fechar()
	end)
	return janela
end

return PainelMochila
