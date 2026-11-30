--!strict
-- Loja (GDD 5.4 / 14.4) com as imagens do criador (LOJAHUD_ e COMPRAS_).
-- • Abas: Cabeças, Torso, Braços, Pernas, Armas, Ímãs (mochilas-ímã) e Robux (moedas, espaço de robô).
-- • Grade de cards 3 por linha: selo da raridade, peça 3D girando, nome, preço e botão Comprar.
-- • Comprar pede confirmação (1º clique "Confirmar?", 2º clique compra). O servidor valida dinheiro e mochila.
-- • Dinheiro no topo atualiza em tempo real. Barra de rolagem própria no trilho desenhado.
-- Todas as coordenadas abaixo são em px da imagem ORIGINAL do painel (1448x1086) ou do card (387x334).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Pecas = require(ReplicatedStorage.Shared.Pecas)
local Tema = require(script.Parent.Tema)
local Estado = require(script.Parent.Estado)
local Textos = require(script.Parent.Textos)
local Notificacoes = require(script.Parent.Notificacoes)
local ModeloIma = require(ReplicatedStorage.Shared.ModeloIma)
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")

local Arte = require(script.Parent.Arte)
local Vitrine = require(script.Parent.Vitrine)
local criar = Tema.criar
local modelosRobo = ReplicatedStorage:WaitForChild("ModelosRobo")

local PainelLoja = {}

local PW, PH = 1448, 900
local CW, CH = 387, 334 -- card original
local LARGURA = 944
local K = LARGURA / PW -- px de tela por px da imagem do painel

local ESCURO = Color3.fromRGB(20, 20, 24)
local FONTE = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)

-- 7 abas dividindo a faixa (138..1325)
local ABAS = {
	{ Slot = "Cabeca", Chave = "Cabecas" },
	{ Slot = "Tronco", Chave = "Torso" },
	{ Slot = "Bracos", Chave = "Bracos" },
	{ Slot = "Pernas", Chave = "Pernas" },
	{ Slot = "Arma", Chave = "Armas" },
	{ Slot = "Ima", Chave = "Imas" },
	{ Slot = "Robux", Chave = "Robux" },
}
do
	local x0, x1, gap = 36, 1412, 9
	local w = (x1 - x0 - gap * (#ABAS - 1)) / #ABAS
	for i, a in ABAS do
		a.X0 = x0 + (i - 1) * (w + gap)
		a.X1 = a.X0 + w
	end
end
local ABA_Y0, ABA_Y1 = 178, 244

-- área de conteúdo e trilho da barra de rolagem
local CONT = { 30, 268, 1376, 872 }
local TRILHO = { 1391, 316, 1403, 820 }
local SETA_CIMA = { 1379, 271, 1415, 308 }
local SETA_BAIXO = { 1379, 826, 1415, 866 }

local janela: any
local raiz: Frame
local suporte: Frame
local grade: ScrollingFrame
local produtos: Frame
local polegar: Frame
local rotuloDinheiro: TextLabel
local botoesAba: { ImageButton } = {}
local abaAtual = 1
local giros: { RBXScriptConnection } = {}

local function R(x0: number, y0: number, x1: number, y1: number, w: number?, h: number?): (UDim2, UDim2)
	local W, H = w or PW, h or PH
	return UDim2.fromScale(x0 / W, y0 / H), UDim2.fromScale((x1 - x0) / W, (y1 - y0) / H)
end

-- Texto com o tamanho máximo dado pela altura das letras na imagem (px de imagem * fator)
local function texto(pai: Instance, nome: string, valor: string, caixa: { number }, alturaPx: number, alinhar: Enum.TextXAlignment?, cor: Color3?, w: number?, h: number?, fator: number?): TextLabel
	local p, s = R(caixa[1], caixa[2], caixa[3], caixa[4], w, h)
	local label = criar("TextLabel", {
		Name = nome,
		Position = p,
		Size = s,
		BackgroundTransparency = 1,
		FontFace = FONTE,
		Text = valor,
		TextScaled = true,
		TextColor3 = cor or ESCURO,
		TextXAlignment = alinhar or Enum.TextXAlignment.Left,
		Parent = pai,
	}, { criar("UITextSizeConstraint", { Name = "LimiteTexto", MaxTextSize = math.max(8, math.floor(alturaPx * (fator or K) + 0.5)) }) })
	if cor ~= ESCURO then
		criar("UIStroke", { Thickness = if nome == "Titulo" then 3 else 1.4, Color = Color3.fromRGB(28,18,40), Parent = label })
	end
	return label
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
		TweenService:Create(escala, TweenInfo.new(0.06), { Scale = 0.93 }):Play()
	end)
	b.MouseButton1Up:Connect(function()
		TweenService:Create(escala, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end)
end

-- ===== Peça 3D girando dentro do card =====
local function previa3D(pai: Instance, id: string, destaque: boolean)
	local molde = modelosRobo:FindFirstChild(id) :: Model?
	if not molde then
		return
	end
	local vp = criar("ViewportFrame", {
		Name = "Previa3D",
		Position = if destaque then UDim2.fromScale(0.50,0.04) else UDim2.fromScale(40 / CW, 26 / CH),
		Size = if destaque then UDim2.fromScale(0.47,0.92) else UDim2.fromScale(310 / CW, 168 / CH),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(170, 168, 178),
		LightColor = Color3.fromRGB(255, 246, 236),
		LightDirection = Vector3.new(-0.5, -1, -0.7),
		Parent = pai,
	})
	local mundo = criar("WorldModel", { Name = "Mundo", Parent = vp })
	local m = molde:Clone()
	m:PivotTo(Pecas.poseIcone(id))
	m.Parent = mundo
	local cf, tamanho = m:GetBoundingBox()
	local centro = cf.Position
	local raio = tamanho.Magnitude / 2
	local cam = criar("Camera", { Name = "Camera", FieldOfView = 30, Parent = vp })
	vp.CurrentCamera = cam
	local dist = raio / math.tan(math.rad(15)) * (if destaque then 0.88 else 1.05)
	local ang = math.rad(200)
	local function posicionar()
		cam.CFrame = CFrame.lookAt(centro + Vector3.new(math.sin(ang) * dist, raio * 0.35, math.cos(ang) * dist), centro)
	end
	posicionar()
	table.insert(giros, RunService.RenderStepped:Connect(function(dt)
		if raiz.Visible then
			ang += dt * 0.8
			posicionar()
		end
	end))
end

-- ===== Card de compra =====
local function card(id: string, peca: Pecas.Peca, ordem: number, destaque: boolean)
	local rar = Config.raridade(peca.Raridade)
	local preco = rar.Compra or 0
	local c = criar("ImageLabel", {
		Name = "Card_" .. id,
		BackgroundTransparency = 1,
		Image = "",
		ScaleType = Enum.ScaleType.Fit,
		LayoutOrder = ordem,
		Size = UDim2.new(1,-8,0,164),
		Parent = if destaque then grade else produtos,
	})
	Vitrine.produto(c, rar.Cor, destaque)
	local KC = (LARGURA * (CONT[3] - CONT[1]) / PW / 3 - 10) / CW -- px de tela por px do card
	previa3D(c, id, destaque)
	-- selo da raridade (cor da raridade, no lugar do selo azul)
	local pS, sS = R(28, 18, 130, 56, CW, CH)
	local selo = criar("Frame", { Name = "SeloRaridade", Position = if destaque then UDim2.fromScale(0.04,0.14) else pS, Size = if destaque then UDim2.fromScale(0.15,0.18) else sS, BackgroundColor3 = rar.Cor:Lerp(Color3.new(0, 0, 0), 0.30), Parent = c })
	Tema.cantos(selo, 8)
	texto(selo, "Texto", Textos.t(peca.Raridade), { 0.06, 0.12, 0.94, 0.88 }, 24, Enum.TextXAlignment.Center, Color3.new(1, 1, 1), 1, 1, KC)
	-- nome
	texto(c, "NomePeca", peca.Nome, if destaque then {15,109,207,192} else { 10, 194, CW - 10, 244 }, if destaque then 54 else 30, if destaque then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center, Color3.new(1,1,1), CW, CH, KC)
	-- preço
	texto(c, "Preco", Tema.formatarDinheiro(preco), if destaque then {15,208,78,287} else {20,249,155,308}, 34, Enum.TextXAlignment.Left, Color3.fromRGB(255,226,112), CW, CH, KC)
	-- botão comprar (laranja desenhado no card) + texto
	local pB, sB = if destaque then UDim2.fromScale(0.205,0.62) else UDim2.fromScale(0.43,0.74), if destaque then UDim2.fromScale(0.24,0.25) else UDim2.fromScale(0.52,0.20)
	local botao = criar("TextButton", { Name = "BotaoComprar", Position = pB, Size = sB, BackgroundTransparency = 1, Text = "", Parent = c })
	Vitrine.acao(botao, false)
	efeitoClique(botao)
	local rotulo = texto(botao, "Texto", Textos.t("Comprar"), { 6, 5, 148, 44 }, 26, Enum.TextXAlignment.Center, ESCURO, 154, 49, KC)
	local bloqueio = criar("Frame", { Name = "SemDinheiro", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(120, 120, 128), BackgroundTransparency = 0.45, Visible = false, Parent = botao })
	Tema.cantos(bloqueio, 10)

	-- peça recomendada (melhor que a equipada e já dá para comprar): o card pisca
	if id == Estado.melhorCompra() then
		local brilho = criar("UIStroke", { Name = "Recomendada", Thickness = 4, Color = Color3.fromRGB(255, 200, 40), ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = c })
		Tema.cantos(c, 14)
		local tw = TweenService:Create(brilho, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), { Transparency = 0.85 })
		tw:Play()
	end

	local confirmando = false
	local function atualizarEstado()
		local dinheiro = Estado.dados and Estado.dados.Dinheiro or 0
		bloqueio.Visible = dinheiro < preco
	end
	atualizarEstado()
	table.insert(giros, Estado.alterado.Event:Connect(atualizarEstado) :: any)

	botao.Activated:Connect(function()
		if (Estado.dados and Estado.dados.Dinheiro or 0) < preco then
			Notificacoes.aviso("💰", "Dinheiro insuficiente", Tema.formatarDinheiro(preco) .. " · " .. peca.Nome, Tema.Cor.Vermelho, 2.5)
			return
		end
		if not confirmando then
			-- GDD 14.4: confirmar compras
			confirmando = true
			rotulo.Text = Textos.t("Confirmar")
			task.delay(3, function()
				if confirmando then
					confirmando = false
					rotulo.Text = Textos.t("Comprar")
				end
			end)
			return
		end
		confirmando = false
		rotulo.Text = Textos.t("Comprar")
		local ok, msg = Estado.acao("Comprar", id)
		Notificacoes.aviso(ok and "🛒" or "⚠️", msg, nil, ok and Tema.Cor.Verde or Tema.Cor.Vermelho, 2.5)
	end)
end

-- ===== Lista da aba atual =====
local function limparGrade()
	for _, g in giros do
		g:Disconnect()
	end
	table.clear(giros)
	for _, c in grade:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

-- card no mesmo estilo das peças: selo, prévia, nome, preço e botão
local function cardGenerico(nome: string, selo: string, corSelo: Color3, preco: string, ordem: number, previa: (Instance) -> (), botaoTexto: string, aoClicar: ((TextLabel) -> ())?)
	local c = criar("ImageLabel", { Name = "Card_" .. nome, BackgroundTransparency = 1, Image = "", ScaleType = Enum.ScaleType.Fit, LayoutOrder = ordem, Parent = produtos })
	Vitrine.produto(c, corSelo, false)
	local KC = (LARGURA * (CONT[3] - CONT[1]) / PW / 3 - 10) / CW
	previa(c)
	local pS, sS = R(28, 18, 170, 56, CW, CH)
	local s0 = criar("Frame", { Name = "Selo", Position = pS, Size = sS, BackgroundColor3 = corSelo, Parent = c })
	Tema.cantos(s0, 8)
	texto(s0, "Texto", selo, { 0.06, 0.12, 0.94, 0.88 }, 24, Enum.TextXAlignment.Center, Color3.new(1, 1, 1), 1, 1, KC)
	texto(c, "Nome", nome, { 10, 194, CW - 10, 244 }, 30, Enum.TextXAlignment.Center, Color3.new(1,1,1), CW, CH, KC)
	texto(c, "Preco", preco, { 20,249,155,308 }, 34, Enum.TextXAlignment.Left, Color3.fromRGB(255,226,112), CW, CH, KC)
	local pB, sB = UDim2.fromScale(0.43,0.74), UDim2.fromScale(0.52,0.20)
	local botao = criar("TextButton", { Name = "BotaoComprar", Position = pB, Size = sB, BackgroundTransparency = 1, Text = "", Parent = c })
	Vitrine.acao(botao, false)
	local rotulo = texto(botao, "Texto", botaoTexto, { 6, 5, 148, 44 }, 26, Enum.TextXAlignment.Center, ESCURO, 154, 49, KC)
	if aoClicar then
		efeitoClique(botao)
		botao.Activated:Connect(function()
			aoClicar(rotulo)
		end)
	else
		local cinza = criar("Frame", { Name = "Bloqueado", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(120, 120, 128), BackgroundTransparency = 0.45, Parent = botao })
		Tema.cantos(cinza, 10)
	end
	return c
end

-- prévia 3D de mochila-ímã girando no card
local function previaIma(id: string): (Instance) -> ()
	return function(c: Instance)
		local vp = criar("ViewportFrame", { Name = "Previa3D", Position = UDim2.fromScale(40 / CW, 26 / CH), Size = UDim2.fromScale(310 / CW, 168 / CH), BackgroundTransparency = 1, Ambient = Color3.fromRGB(170, 168, 178), LightColor = Color3.fromRGB(255, 246, 236), LightDirection = Vector3.new(-0.5, -1, -0.7), Parent = c })
		local mundo = criar("WorldModel", { Parent = vp })
		local m = ModeloIma.previa(id)
		m.Parent = mundo
		local cf, t = m:GetBoundingBox()
		local cam = criar("Camera", { FieldOfView = 30, Parent = vp })
		vp.CurrentCamera = cam
		local d = (t.Magnitude / 2) / math.tan(math.rad(15)) * 1.05
		local ang = math.rad(230)
		local function pos()
			cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(math.sin(ang) * d, d * 0.25, math.cos(ang) * d), cf.Position)
		end
		pos()
		table.insert(giros, RunService.RenderStepped:Connect(function(dt)
			if vp.Parent and raiz.Visible then
				ang += dt * 0.8
				pos()
			end
		end))
	end
end

local function previaIcone(icone: string): (Instance) -> ()
	return function(c: Instance)
		local t = texto(c, "Icone", icone, { 40, 26, 350, 194 }, 120, Enum.TextXAlignment.Center, ESCURO, CW, CH, 1)
		t.TextScaled = true
	end
end

local function listaImas()
	local tem = Estado.dados and Estado.dados.Imas or {}
	local equipado = Estado.dados and Estado.dados.ImaEquipado
	for i, def in Config.Imas do
		if def.Preco > 0 or tem[def.Id] then
			local selo = string.format("⌀%d · x%.1f · +%d%%", def.Raio, def.Velocidade, math.floor(def.Sorte * 100 + 0.5))
			local cor = Color3.fromRGB(70, 90, 140):Lerp(Color3.fromRGB(150, 70, 200), (i - 1) / #Config.Imas)
			local botaoTexto, acao = Textos.t("Comprar"), nil :: any
			if equipado == def.Id then
				botaoTexto = Textos.t("Equipado")
			elseif tem[def.Id] then
				botaoTexto = Textos.t("Equipar")
				acao = function()
					local ok, msg = Estado.acao("EquiparIma", def.Id)
					Notificacoes.aviso(ok and "🧲" or "⚠️", msg, nil, ok and Tema.Cor.Verde or Tema.Cor.Vermelho, 2.5)
				end
			else
				local confirmando = false
				acao = function(rotulo: TextLabel)
					if (Estado.dados and Estado.dados.Dinheiro or 0) < def.Preco then
						Notificacoes.aviso("💰", "Dinheiro insuficiente", Tema.formatarDinheiro(def.Preco) .. " · " .. def.Nome, Tema.Cor.Vermelho, 2.5)
						return
					end
					if not confirmando then
						confirmando = true
						rotulo.Text = Textos.t("Confirmar")
						task.delay(3, function()
							confirmando = false
							if rotulo.Parent then
								rotulo.Text = Textos.t("Comprar")
							end
						end)
						return
					end
					local ok, msg = Estado.acao("ComprarIma", def.Id)
					Notificacoes.aviso(ok and "🧲" or "⚠️", msg, nil, ok and Tema.Cor.Verde or Tema.Cor.Vermelho, 2.5)
				end
			end
			cardGenerico(def.Nome, selo, cor, def.Preco > 0 and Tema.formatarDinheiro(def.Preco) or "—", i, previaIma(def.Id), botaoTexto, acao)
		end
	end
end

local function listaRobux()
	local remotos = ReplicatedStorage:WaitForChild("Remotos")
	for i, prod in Config.ProdutosRobux do
		local detalhe = prod.Tipo == "Dinheiro" and ("+" .. Tema.formatarDinheiro(prod.Valor)) or Textos.t("RobuxEspacoRobo")
		cardGenerico(prod.Nome, detalhe, Color3.fromRGB(46, 160, 70), "R$ " .. prod.Robux, i, previaIcone(prod.Icone or "⭐"), Textos.t("Comprar"), function()
			if prod.ProdutoId and prod.ProdutoId > 0 then
				MarketplaceService:PromptProductPurchase(Players.LocalPlayer, prod.ProdutoId)
			elseif RunService:IsStudio() then
				-- produto ainda sem ID: no Studio a compra é simulada (teste)
				(remotos:WaitForChild("CompraRobuxTeste") :: RemoteEvent):FireServer(prod.Chave)
			else
				Notificacoes.aviso("⏳", Textos.t("RobuxEmBreve"), nil, Tema.Cor.Amarelo, 3)
			end
		end)
	end
end

local function desenharLista()
	limparGrade()
	produtos = criar("Frame", { Name="Produtos", Size=UDim2.new(1,-8,0,0), AutomaticSize=Enum.AutomaticSize.Y, BackgroundTransparency=1, LayoutOrder=2, Parent=grade })
	local largura = (LARGURA * (CONT[3] - CONT[1]) / PW - 36) / 3
	criar("UIGridLayout", { CellSize=UDim2.fromOffset(largura,largura*0.74), CellPadding=UDim2.fromOffset(10,10),
		FillDirectionMaxCells=3, HorizontalAlignment=Enum.HorizontalAlignment.Center, SortOrder=Enum.SortOrder.LayoutOrder, Parent=produtos })
	for i, b in botoesAba do
		b.BackgroundColor3 = i == abaAtual and Color3.fromRGB(255, 194, 56) or Color3.fromRGB(198, 211, 246)
	end
	local escolhida = botoesAba[abaAtual]
	local pulo = escolhida and escolhida:FindFirstChild("EscalaSelecao") :: UIScale?
	if pulo then
		pulo.Scale = 1.12
		TweenService:Create(pulo, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	local slot = ABAS[abaAtual].Slot
	if slot == "Ima" then
		listaImas()
		grade.CanvasPosition = Vector2.zero
		return
	elseif slot == "Robux" then
		listaRobux()
		grade.CanvasPosition = Vector2.zero
		return
	end
	if slot == "Especiais" then
		local aviso = criar("TextLabel", {
			Name = "EmBreve",
			Size = UDim2.new(1, 0, 0, 160),
			BackgroundTransparency = 1,
			FontFace = FONTE,
			Text = Textos.t("EmBreveEspeciais"),
			TextScaled = true,
			TextColor3 = Color3.fromRGB(110, 106, 104),
			Parent = grade,
		}, { criar("UITextSizeConstraint", { MaxTextSize = 30 }) })
		aviso.LayoutOrder = 1
		grade.CanvasPosition = Vector2.zero
		return
	end
	local lista = {}
	for id, p in Pecas.Catalogo do
		if p.Slot == slot then
			table.insert(lista, { Id = id, Peca = p, Preco = Config.raridade(p.Raridade).Compra or 0 })
		end
	end
	table.sort(lista, function(a, b)
		if a.Preco ~= b.Preco then
			return a.Preco < b.Preco
		end
		return a.Peca.Nome < b.Peca.Nome
	end)
	local principal = table.remove(lista)
	if principal then
		card(principal.Id, principal.Peca, 0, true)
	end
	for i, item in lista do
		card(item.Id, item.Peca, i, false)
	end
	grade.CanvasPosition = Vector2.zero
end

-- ===== Barra de rolagem própria (no trilho desenhado) =====
local function atualizarPolegar()
	local visivel = grade.AbsoluteWindowSize.Y
	local total = grade.AbsoluteCanvasSize.Y
	if total <= visivel + 1 then
		polegar.Visible = false
		return
	end
	polegar.Visible = true
	local frac = visivel / total
	local pos = grade.CanvasPosition.Y / (total - visivel)
	polegar.Size = UDim2.fromScale(1, math.max(0.15, frac))
	polegar.Position = UDim2.fromScale(0, (1 - polegar.Size.Y.Scale) * pos)
end

local function rolar(direcao: number)
	local passo = grade.AbsoluteWindowSize.Y * 0.5
	local alvo = math.clamp(grade.CanvasPosition.Y + direcao * passo, 0, math.max(0, grade.AbsoluteCanvasSize.Y - grade.AbsoluteWindowSize.Y))
	TweenService:Create(grade, TweenInfo.new(0.2, Enum.EasingStyle.Quad), { CanvasPosition = Vector2.new(0, alvo) }):Play()
end

-- ===== Construção =====
function PainelLoja.criar(pai: Instance)
	raiz = criar("Frame", { Name = "Janela_Loja", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, Visible = false, ZIndex = 10, Parent = pai })
	local fundo = criar("TextButton", { Name = "FundoFechar", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", Parent = raiz })
	suporte = criar("Frame", { Name = "Suporte", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(LARGURA, LARGURA * PH / PW), BackgroundTransparency = 1, Parent = raiz })
	Tema.escalarComTela(criar("UIScale", { Name = "EscalaTela", Parent = suporte }))
	-- ImageButton (sem efeito visual) para segurar o clique: clicar no painel não fecha a janela
	local painel = criar("ImageButton", { Name = "Painel", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, AutoButtonColor = false, Image = "", ScaleType = Enum.ScaleType.Fit, Parent = suporte })
	Vitrine.painel(painel)
	criar("UIScale", { Name = "EscalaAbrir", Parent = painel })

	-- título e dinheiro
	Arte.icone(painel, "Loja", 0.063, 0.092, 0.124, ESCURO)
	texto(painel, "Titulo", Textos.t("Loja"), { 168, 29, 620, 131 }, 81, Enum.TextXAlignment.Left, Color3.new(1,1,1))
	rotuloDinheiro = texto(painel, "Dinheiro", "$0", { 1038, 45, 1295, 123 }, 44, Enum.TextXAlignment.Center, Color3.fromRGB(255,224,108))

	-- fechar (X desenhado)
	local pF, sF = R(1331, 32, 1415, 131)
	local fechar = criar("TextButton", { Name = "BotaoFechar", Position = pF, Size = sF, BackgroundTransparency = 1, Text = "", Parent = painel })
	Vitrine.acao(fechar, true)
	Arte.icone(fechar, "Fechar", 0.5, 0.5, 0.55, Color3.new(1,1,1))
	efeitoClique(fechar)

	-- abas (imagens normal/selecionada por cima das desenhadas)
	for i, a in ABAS do
		local p, s = R(a.X0, ABA_Y0, a.X1, ABA_Y1)
		local b = criar("ImageButton", { Name = "Aba_" .. a.Slot, Position = p, Size = s, BackgroundTransparency = 1, Image = "", ScaleType = Enum.ScaleType.Stretch, Parent = painel })
		Arte.superficie(b, Color3.fromRGB(215, 227, 215), 5)
		Arte.icone(b, a.Slot or "Todas", 0.18, 0.5, 0.62, Color3.fromRGB(36, 83, 85))
		texto(b, "Nome", Textos.t(a.Chave), { 56, 12, (a.X1 - a.X0) - 6, 66 }, 30, Enum.TextXAlignment.Center, ESCURO, a.X1 - a.X0, ABA_Y1 - ABA_Y0)
		efeitoClique(b)
		criar("UIScale", { Name = "EscalaSelecao", Parent = b })
		b.Activated:Connect(function()
			if abaAtual ~= i then
				abaAtual = i
				desenharLista()
			end
		end)
		botoesAba[i] = b
	end

	-- grade de cards
	local pC, sC = R(CONT[1], CONT[2], CONT[3], CONT[4])
	grade = criar("ScrollingFrame", {
		Name = "GradeCards",
		Position = pC,
		Size = sC,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Parent = painel,
	})
	criar("UIListLayout", {
		Padding = UDim.new(0,10),
		SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		Parent = grade,
	})
	criar("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), Parent = grade })

	-- barra de rolagem
	local pT, sT = R(TRILHO[1], TRILHO[2], TRILHO[3], TRILHO[4])
	local trilho = criar("Frame", { Name = "TrilhoRolagem", Position = pT, Size = sT, BackgroundTransparency = 1, Parent = painel })
	polegar = criar("Frame", { Name = "Polegar", Size = UDim2.fromScale(1, 0.3), BackgroundColor3 = Color3.fromRGB(251, 135, 28), Visible = false, Parent = trilho })
	Tema.cantos(polegar, 8)
	Tema.contorno(polegar, Color3.fromRGB(60, 40, 30), 2)
	for _, info in { { SETA_CIMA, -1, "SetaCima" }, { SETA_BAIXO, 1, "SetaBaixo" } } do
		local p, s = R(info[1][1], info[1][2], info[1][3], info[1][4])
		local b = criar("TextButton", { Name = info[3], Position = p, Size = s, BackgroundTransparency = 1, Text = "", Parent = painel })
		Arte.icone(b, info[2] == -1 and "Cima" or "Baixo", 0.5, 0.5, 0.8, Color3.fromRGB(202, 206, 233))
		b.Activated:Connect(function()
			rolar(info[2])
		end)
	end
	grade:GetPropertyChangedSignal("CanvasPosition"):Connect(atualizarPolegar)
	grade:GetPropertyChangedSignal("AbsoluteCanvasSize"):Connect(atualizarPolegar)
	grade:GetPropertyChangedSignal("AbsoluteWindowSize"):Connect(atualizarPolegar)

	-- dinheiro em tempo real
	local function atualizarDinheiro()
		rotuloDinheiro.Text = Tema.formatarDinheiro(Estado.dados and Estado.dados.Dinheiro or 0)
	end
	Estado.alterado.Event:Connect(atualizarDinheiro)
	-- aba Ímãs: comprar/equipar muda os botões
	Estado.alterado.Event:Connect(function()
		if raiz.Visible and ABAS[abaAtual].Slot == "Ima" then
			desenharLista()
		end
	end)
	atualizarDinheiro()

	janela = { Raiz = raiz, aoFechar = Instance.new("BindableEvent") }
	function janela.abrir(self)
		raiz.Visible = true
		atualizarDinheiro()
		-- abre direto na aba da peça recomendada (se houver)
		local rec = Estado.melhorCompra()
		local dadosRec = rec and Pecas.obter(rec)
		if dadosRec then
			for i, a in ABAS do
				if a.Slot == dadosRec.Slot then
					abaAtual = i
				end
			end
		end
		desenharLista()
		local e = painel:FindFirstChild("EscalaAbrir") :: UIScale
		e.Scale = 0.85
		TweenService:Create(e, TweenInfo.new(0.22, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		task.defer(atualizarPolegar)
	end
	function janela.fechar(self)
		if raiz.Visible then
			raiz.Visible = false
			limparGrade()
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

return PainelLoja
