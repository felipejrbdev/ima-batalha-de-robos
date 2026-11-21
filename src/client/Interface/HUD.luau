--!strict
-- HUD principal (GDD 14.2) com as imagens desenhadas pelo criador (ver ImagensUI).
-- • Canto inferior esquerdo: cartão do jogador (rosto do avatar no quadrado, nome, nível, XP,
--   divisão + zona) e, acima dele, as pílulas de dinheiro e de peças na mochila.
-- • Esquerda: Oficina, Mochila, Loja. Direita: Batalha, Teleporte (abre o mapa), Configurações.
-- • Topo central: nome do lugar atual (só o texto).
-- • Canto superior direito: card "Missão Atual".
-- Tudo atualiza em tempo real a partir do Estado (snapshots do servidor) e atributos do Player.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Tema = require(script.Parent.Tema)
local Estado = require(script.Parent.Estado)
local Imagens = require(script.Parent.ImagensUI)
local Textos = require(script.Parent.Textos)
local Notificacoes = require(script.Parent.Notificacoes)
local PainelMochila = require(script.Parent.PainelMochila)
local OficinaFisica = require(script.Parent.OficinaFisica)
local PainelMapa = require(script.Parent.PainelMapa)
local PainelEmBreve = require(script.Parent.PainelEmBreve)
local PainelLoja = require(script.Parent.PainelLoja)
local PainelBatalhas = require(script.Parent.PainelBatalhas)
local PainelConfig = require(script.Parent.PainelConfig)

local Arte = require(script.Parent.Arte)
local criar = Tema.criar
local jogador = Players.LocalPlayer

local HUD = {}

local TEXTO_ESCURO = Color3.fromRGB(34, 38, 52)

local janelas: { [string]: any } = {}
local abertaAtual: string? = nil

local rotuloDinheiro: TextLabel
local rotuloPecas: TextLabel
local rotuloNivel: TextLabel
local rotuloDivisaoZona: TextLabel
local rotuloXP: TextLabel
local rotuloLocal: TextLabel -- nome do lugar atual, no topo da tela (só as letras)
local barraXP: Frame
local alertaMochila: Frame
local dinheiroExibido = 0

function HUD.abrir(nome: string)
	if abertaAtual == nome then
		HUD.fechar()
		return
	end
	HUD.fechar()
	local j = janelas[nome]
	if j then
		abertaAtual = nome
		j:abrir()
		if nome == "Mochila" then
			PainelMochila.atualizar()
		elseif nome == "Mapa" then
			PainelMapa.atualizar()
		end
	end
end

function HUD.fechar()
	if abertaAtual and janelas[abertaAtual] then
		janelas[abertaAtual]:fechar()
	end
	abertaAtual = nil
end

-- Botão Oficina: leva o jogador até a FRENTE da oficina física do HUB (a porta, com o "E", abre por dentro).
local function irParaOficina()
	if jogador:GetAttribute("EmBatalha") or jogador:GetAttribute("NaOficina") then
		return
	end
	HUD.fechar()
	local char = jogador.Character
	local raiz = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local mapa = workspace:FindFirstChild("Map")
	local hub = mapa and mapa:FindFirstChild("HUB")
	local oficina = hub and hub:FindFirstChild("Oficina")
	local porta = oficina and oficina:FindFirstChild("Entrada") :: BasePart?
	if not char or not raiz or not porta then
		return
	end
	-- 9 studs na frente da porta, olhando para ela, em cima do chão
	local frente = Vector3.new(porta.CFrame.LookVector.X, 0, porta.CFrame.LookVector.Z).Unit
	local ponto = porta.Position + frente * 9
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { char }
	local hit = workspace:Raycast(ponto + Vector3.new(0, 20, 0), Vector3.new(0, -60, 0), params)
	local chao = hit and hit.Position.Y or porta.Position.Y - 3
	local hum = char:FindFirstChildOfClass("Humanoid")
	local altura = raiz.Size.Y / 2 + (hum and hum.HipHeight or 2) + 0.2
	local destino = Vector3.new(ponto.X, chao + altura, ponto.Z)
	-- flash rápido de teleporte
	local tela = jogador.PlayerGui:FindFirstChild("HUD")
	if tela then
		local flash = criar("Frame", { Name = "FlashTeleporte", Size = UDim2.fromScale(1, 1), Position = UDim2.fromOffset(0, -60), BackgroundColor3 = Color3.fromRGB(200, 240, 255), BackgroundTransparency = 0.2, ZIndex = 50, Parent = tela })
		flash.Size = UDim2.new(1, 0, 1, 120)
		TweenService:Create(flash, TweenInfo.new(0.45), { BackgroundTransparency = 1 }):Play()
		task.delay(0.5, function()
			flash:Destroy()
		end)
	end
	char:PivotTo(CFrame.lookAt(destino, Vector3.new(porta.Position.X, destino.Y, porta.Position.Z)))
	-- câmera atrás do jogador, olhando para a fachada da oficina
	local cam = workspace.CurrentCamera
	cam.CFrame = CFrame.lookAt(destino + frente * 11 + Vector3.new(0, 5, 0), porta.Position + Vector3.new(0, 4, 0))
end

local function textoZona(): string
	local id = jogador:GetAttribute("AreaId") or ""
	if id == "HUB" then
		return "HUB"
	elseif id == "" then
		return "" -- corredor: nada escrito
	end
	return tostring(jogador:GetAttribute("AreaNome") or "")
end

local function textoEscuro(props: { [string]: any }): TextLabel
	local t = Tema.texto(props)
	if not props.TextColor3 then
		t.TextColor3 = TEXTO_ESCURO
	end
	local st = t:FindFirstChild("ContornoTexto") :: UIStroke?
	if st then
		st:Destroy() -- as imagens já são claras: texto escuro sem contorno, como no desenho
	end
	return t
end

local function atualizar()
	local d = Estado.dados
	if not d then
		return
	end
	local div = Config.divisaoDe(d.Rating or 0)
	rotuloNivel.Text = Textos.t("Nivel", d.Nivel)
	rotuloDivisaoZona.Text = string.upper(div.Nome)
	rotuloLocal.Text = textoZona()
	rotuloXP.Text = string.format("%d / %d XP", d.XP, d.XPProximo)
	barraXP.Size = UDim2.fromScale(math.clamp(d.XP / math.max(1, d.XPProximo), 0, 1), 1)
	-- robôs: quantos você tem / quantos espaços (peças não têm mais limite)
	local nRobos = d.Robos and #d.Robos or 1
	local espacos = d.EspacosRobo or 3
	rotuloPecas.Text = string.format("%d / %d", nRobos, espacos)
	rotuloPecas.TextColor3 = TEXTO_ESCURO
	alertaMochila.Visible = false
end

-- ===== Layout do esboço do criador (1920x1080) =====
-- Posições como fração da tela; tamanhos em px de desenho (1280x720 = esboço x 2/3), escalados com a tela.
local function deEsboco(px: number): number
	return px * 2 / 3
end

-- Botão de imagem posicionado na tela, mantendo a proporção da imagem, com "afundar" ao clicar.
-- fonte dos nomes dos botões: arredondada e grossa, como a dos desenhos
local FONTE_ROTULO = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)

local function botaoImagem(tela: Instance, nome: string, img: any, largura: number, ancora: Vector2, posicao: UDim2, aoClicar: () -> (), textoRotulo: string?): ImageButton
	local suporte = criar("Frame", {
		Name = "Suporte_" .. nome,
		AnchorPoint = ancora,
		Position = posicao,
		Size = UDim2.fromOffset(largura, largura * img.Tamanho.Y / img.Tamanho.X),
		BackgroundTransparency = 1,
		Parent = tela,
	})
	Tema.escalarComTela(criar("UIScale", { Name = "EscalaTela", Parent = suporte }))
	local b = criar("ImageButton", {
		Name = "Botao_" .. nome,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Image = "",
		ScaleType = Enum.ScaleType.Fit,
		Parent = suporte,
	})
	Arte.atalho(b, nome, nome == "Teleporte" or nome == "Batalha" or nome == "MissaoAtual")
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
	b.Activated:Connect(aoClicar)
	-- nome do botão escrito pelo jogo (muda com o idioma), na área livre da imagem
	if img.Rotulo and textoRotulo then
		local W, H = img.Tamanho.X, img.Tamanho.Y
		local r = img.Rotulo
		local altura = (r[4] - r[3]) * (r[5] or 0.62) -- altura útil do texto dentro da área livre
		local f = largura / W
		criar("TextLabel", {
			Name = "Rotulo",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale((r[1] + r[2]) / 2 / W, (r[3] + r[4]) / 2 / H),
			Size = UDim2.fromScale((r[2] - r[1]) / W, altura / H),
			BackgroundTransparency = 1,
			FontFace = FONTE_ROTULO,
			Text = textoRotulo,
			TextScaled = true,
			TextColor3 = Color3.fromRGB(14, 14, 16),
			Parent = b,
		}, { criar("UITextSizeConstraint", { Name = "LimiteTexto", MaxTextSize = math.floor(altura * f + 0.5) }) })
	end
	return b
end

-- ===== Missão Atual (vem do servidor: server/Missoes) =====
local function criarMissaoAtual(tela: ScreenGui)
	-- esboço: topo direito, ao lado da lista de jogadores (borda direita em x=1713)
	local img = Imagens.MissaoAtual
	local LARG_MISSAO = 285
	local card = botaoImagem(tela, "MissaoAtual", img, LARG_MISSAO, Vector2.new(1, 0), UDim2.new(1, -180, 0, -36), function()
		-- Alinhado à tabela de jogadores do Roblox (colada na direita: 4 px da borda, 166 px de largura,
		-- nomes começando em y≈22 da tela): topo do card na mesma altura, borda direita 10 px à esquerda dela.
		-- y é relativo à área abaixo da barra do Roblox (58 px), por isso negativo.
		HUD.abrir("Missões")
	end, Textos.t("MissaoAtual"))
	-- objetivo escrito dentro da faixa escura (imagem 1024x346: texto x 400..900, letras ~217..257)
	local W, H = img.Tamanho.X, img.Tamanho.Y
	local largura = LARG_MISSAO
	local f = largura / W
	local tamanho = math.floor(40 * f / 0.70 + 0.5) -- altura das maiúsculas do texto de exemplo ≈ 40 px da imagem
	local FONTE = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)
	local function linha(nome: string, x0: number, x1: number, alinhar: Enum.TextXAlignment): TextLabel
		return criar("TextLabel", {
			Name = nome,
			Position = UDim2.fromScale(x0 / W, 205 / H),
			Size = UDim2.fromScale((x1 - x0) / W, 64 / H),
			BackgroundTransparency = 1,
			FontFace = FONTE,
			TextScaled = true,
			TextColor3 = Color3.fromRGB(205, 205, 210),
			TextXAlignment = alinhar,
			Parent = card,
		}, { criar("UITextSizeConstraint", { Name = "LimiteTexto", MaxTextSize = tamanho }) })
	end
	local texto = linha("Objetivo", 373, 833, Enum.TextXAlignment.Left)
	local numero = linha("Progresso", 837, 966, Enum.TextXAlignment.Right)
	numero.TextColor3 = Color3.fromRGB(253, 186, 30)
	local COR_NUMERO = numero.TextColor3
	local animando = false -- enquanto risca a missão concluída, não troca o texto
	local function desenhar()
		if animando then
			return
		end
		local m = Estado.dados and Estado.dados.Missao
		if not m then
			texto.Text = Estado.dados and Textos.t("MissaoFim") or ""
			texto.Size = UDim2.fromScale((966 - 373) / W, 64 / H)
			numero.Text = ""
			return
		end
		texto.Size = UDim2.fromScale((833 - 373) / W, 64 / H)
		texto.Text = m.Arg and Textos.t(m.Chave, m.Arg) or Textos.t(m.Chave)
		numero.Text = string.format("%d / %d", math.min(m.Progresso or 0, m.Meta), m.Meta)
	end
	Estado.alterado.Event:Connect(desenhar)
	desenhar()

	-- missão concluída: risca o objetivo, faíscas saem do card, e entra a próxima
	local function faiscasCard()
		local centro = criar("Frame", { Name = "FaiscasMissao", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.62, 0.68), Size = UDim2.fromOffset(1, 1), BackgroundTransparency = 1, ZIndex = 20, Parent = card })
		for i = 1, 18 do
			local a = math.random() * math.pi * 2
			local raio = math.random(45, 120)
			local tam = math.random(4, 9)
			local f = criar("Frame", {
				Name = "Faisca_" .. i,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Size = UDim2.fromOffset(tam, tam),
				Rotation = math.random(0, 90),
				BackgroundColor3 = i % 3 == 0 and Color3.new(1, 1, 1) or (i % 2 == 0 and Color3.fromRGB(255, 200, 60) or Color3.fromRGB(255, 130, 40)),
				ZIndex = 20,
				Parent = centro,
			})
			TweenService:Create(f, TweenInfo.new(0.55 + math.random() * 0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Position = UDim2.fromOffset(math.cos(a) * raio, math.sin(a) * raio * 0.6 + 20),
				Rotation = f.Rotation + 220,
				BackgroundTransparency = 1,
				Size = UDim2.fromOffset(1, 1),
			}):Play()
		end
		task.delay(1, function()
			centro:Destroy()
		end)
	end

	local remotos = ReplicatedStorage:WaitForChild("Remotos")
	;(remotos:WaitForChild("Notificar") :: RemoteEvent).OnClientEvent:Connect(function(tipo, dados)
		if tipo ~= "MissaoConcluida" or type(dados) ~= "table" then
			return
		end
		animando = true
		-- mostra a missão que acabou, completa
		texto.Text = dados.Arg and Textos.t(dados.Chave, dados.Arg) or Textos.t(dados.Chave)
		texto.TextTransparency = 0
		local meta = dados.Meta or dados.Arg or 1
		numero.Text = string.format("%d / %d", meta, meta)
		numero.TextColor3 = Color3.fromRGB(110, 230, 90)
		-- risco por cima do texto (largura do texto escrito)
		local largTexto = math.min(texto.TextBounds.X, texto.AbsoluteSize.X)
		local risco = criar("Frame", {
			Name = "RiscoMissao",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromScale(0, 0.55),
			Size = UDim2.new(0, 0, 0, 3),
			BackgroundColor3 = Color3.fromRGB(255, 196, 40),
			BorderSizePixel = 0,
			ZIndex = 10,
			Parent = texto,
		})
		TweenService:Create(risco, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.new(0, largTexto, 0, 3) }):Play()
		local pulo = card:FindFirstChild("PuloMissao") :: UIScale? or criar("UIScale", { Name = "PuloMissao", Parent = card })
		task.delay(0.3, function()
			faiscasCard()
			pulo.Scale = 1.08
			TweenService:Create(pulo, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = 1 }):Play()
		end)
		-- some e entra a próxima
		task.delay(1.4, function()
			TweenService:Create(texto, TweenInfo.new(0.25), { TextTransparency = 1 }):Play()
			TweenService:Create(numero, TweenInfo.new(0.25), { TextTransparency = 1 }):Play()
			TweenService:Create(risco, TweenInfo.new(0.25), { BackgroundTransparency = 1 }):Play()
			task.wait(0.27)
			risco:Destroy()
			animando = false
			numero.TextColor3 = COR_NUMERO
			desenhar()
			TweenService:Create(texto, TweenInfo.new(0.3), { TextTransparency = 0 }):Play()
			TweenService:Create(numero, TweenInfo.new(0.3), { TextTransparency = 0 }):Play()
		end)
	end)
end

function HUD.iniciar()
	local playerGui = jogador:WaitForChild("PlayerGui") :: PlayerGui
	Estado.iniciar()
	Notificacoes.iniciar(playerGui)

	local tela = criar("ScreenGui", { Name = "HUD", ResetOnSpawn = false, DisplayOrder = 5, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = playerGui })
	-- painéis cobrem a tela inteira (inclusive a barra do Roblox); cada janela respeita a área segura ao abrir
	local telaPaineis = criar("ScreenGui", { Name = "Paineis", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 10, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Parent = playerGui })

	-- ===== Bloco inferior esquerdo: card do jogador (imagem JOGADOR_ do criador, 1024x412) =====
	-- O rosto do avatar fica numa camada ATRÁS da imagem e aparece pela janela transparente do card.
	-- Textos com Montserrat Heavy (a mais parecida com a fonte do desenho, entre as do Roblox),
	-- no mesmo tamanho das letras da imagem (medido pela altura das maiúsculas).
	local IMG_L, IMG_A = Imagens.CartaoJogador.Tamanho.X, Imagens.CartaoJogador.Tamanho.Y
	local LARG = deEsboco(550)
	local f = LARG / IMG_L -- px de tela por px da imagem
	local bloco = criar("Frame", { Name = "BlocoJogador", AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(18 / 1920, 1058 / 1080), Size = UDim2.fromOffset(LARG, LARG * IMG_A / IMG_L), BackgroundTransparency = 1, Parent = tela })
	Tema.escalarComTela(criar("UIScale", { Name = "EscalaTela", Parent = bloco }))
	local function rel(x0: number, y0: number, x1: number, y1: number): (UDim2, UDim2)
		return UDim2.fromScale(x0 / IMG_L, y0 / IMG_A), UDim2.fromScale((x1 - x0) / IMG_L, (y1 - y0) / IMG_A)
	end

	-- camada de trás: fundo cinza escuro + rosto do jogador
	local pAv, sAv = rel(66, 70, 312, 313) -- um pouco maior que a janela transparente (72..306 x 76..307)
	local fundoAvatar = criar("Frame", { Name = "FundoAvatar", Position = pAv, Size = sAv, BackgroundColor3 = Color3.fromRGB(58, 60, 70), ZIndex = 1, Parent = bloco })
	Tema.cantos(fundoAvatar, 18)
	local avatar = criar("ImageLabel", { Name = "RostoAvatar", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, ScaleType = Enum.ScaleType.Crop, ZIndex = 1, Parent = fundoAvatar })
	task.spawn(function()
		local ok, img = pcall(function()
			return Players:GetUserThumbnailAsync(jogador.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size180x180)
		end)
		if ok then
			avatar.Image = img
		end
	end)

	-- camada da frente: a imagem do card
	local cartao = criar("ImageLabel", { Name = "CartaoJogador", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Image = "", ScaleType = Enum.ScaleType.Fit, ZIndex = 2, Parent = bloco })

	Arte.superficie(cartao, Color3.fromRGB(255, 249, 237), 12)
	Arte.listras(cartao, true, true, 7)
	Arte.listras(cartao, false, false, 7)
	local nivelFundo = criar("Frame", { Name = "EtiquetaNivel", Position = UDim2.fromScale(0.375, 0.30), Size = UDim2.fromScale(0.20, 0.122), BackgroundColor3 = Color3.fromRGB(43, 70, 72), BorderSizePixel = 0, ZIndex = 2, Parent = cartao })
	Tema.cantos(nivelFundo, 4)
	criar("Frame", { Name = "Divisoria", Position = UDim2.fromScale(0.36, 0.63), Size = UDim2.fromScale(0.60, 0.008), BackgroundColor3 = Color3.fromRGB(155, 151, 143), BorderSizePixel = 0, ZIndex = 2, Parent = cartao })
	fundoAvatar.ZIndex = 3
	avatar.ZIndex = 3
	Arte.icone(cartao, "Moeda", 0.423, 0.75, 0.19, Color3.fromRGB(156, 98, 31))
	Arte.icone(cartao, "Robo", 0.74, 0.75, 0.19, Color3.fromRGB(36, 83, 85))
	-- texto no tamanho da imagem: recebe a altura da maiúscula (topo/base em px da imagem)
	local FONTE = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
	local PROPORCAO_MAIUSCULA = 0.70 -- altura da maiúscula / TextSize na Montserrat
	local function textoNaImagem(nome: string, texto: string, x0: number, x1: number, capTopo: number, capBase: number, alinhar: Enum.TextXAlignment, cor: Color3?): TextLabel
		local tamanho = math.floor((capBase - capTopo) * f / PROPORCAO_MAIUSCULA + 0.5)
		local alturaImg = tamanho * 1.3 / f
		local centro = (capTopo + capBase) / 2
		local p, s = rel(x0, centro - alturaImg / 2, x1, centro + alturaImg / 2)
		return criar("TextLabel", {
			Name = nome,
			Position = p,
			Size = s,
			BackgroundTransparency = 1,
			FontFace = FONTE,
			Text = texto,
			TextScaled = true, -- encolhe se o texto não couber; o tamanho do desenho é o máximo
			TextColor3 = cor or TEXTO_ESCURO,
			TextXAlignment = alinhar,
			TextYAlignment = Enum.TextYAlignment.Center,
			ZIndex = 3,
			Parent = bloco,
		}, { criar("UITextSizeConstraint", { Name = "LimiteTexto", MaxTextSize = tamanho }) })
	end
	local ESQ, DIR = Enum.TextXAlignment.Left, Enum.TextXAlignment.Right

	textoNaImagem("NomeJogador", jogador.DisplayName, 386, 915, 45, 101, ESQ)
	rotuloNivel = textoNaImagem("Nivel", Textos.t("Nivel", 1), 393, 580, 134, 164, Enum.TextXAlignment.Center, Color3.new(1, 1, 1))
	rotuloDivisaoZona = textoNaImagem("DivisaoZona", "", 672, 905, 142, 160, ESQ, Color3.fromRGB(110, 114, 128))

	-- XP: a barra escura já está desenhada no card; o jogo pinta o trilho e o preenchimento amarelo por cima
	local pB, sB = rel(370, 192, 766, 235)
	local fundoBarra = criar("Frame", { Name = "FundoBarraXP", Position = pB, Size = sB, BackgroundColor3 = Color3.fromRGB(52, 52, 58), ZIndex = 4, Parent = bloco })
	Tema.cantos(fundoBarra, 10)
	barraXP = criar("Frame", { Name = "BarraXP", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Color3.fromRGB(253, 186, 30), ZIndex = 5, Parent = fundoBarra })
	Tema.cantos(barraXP, 10)
	rotuloXP = textoNaImagem("TextoXP", "0 / 50 XP", 780, 985, 196, 230, DIR, Color3.fromRGB(39, 65, 67))
	rotuloXP.ZIndex = 5

	rotuloDinheiro = textoNaImagem("Dinheiro", "$0", 480, 640, 291, 325, ESQ)
	rotuloPecas = textoNaImagem("Robos", "1 / 3", 800, 975, 291, 325, ESQ)

	-- clicar na pílula de peças abre a Mochila
	local pBt, sBt = rel(668, 262, 990, 362)
	local botaoPecas = criar("TextButton", { Name = "AbrirMochila", Position = pBt, Size = sBt, BackgroundTransparency = 1, Text = "", ZIndex = 6, Parent = bloco })
	botaoPecas.Activated:Connect(function()
		HUD.abrir("Mochila")
	end)

	-- ===== Botões de navegação (posições e tamanhos do esboço 1920x1080) =====
	local LARG_BARRA = deEsboco(310)
	local ESQ, DIR = Vector2.new(0, 0.5), Vector2.new(1, 0.5)
	-- esquerda, abaixo do chat do Roblox (ícone à direita)
	botaoImagem(tela, "Oficina", Imagens.BotaoOficina, LARG_BARRA, ESQ, UDim2.fromScale(18 / 1920, 508 / 1080), function()
		jogador:SetAttribute("ClicouOficina", true) -- esconde a seta-guia
		irParaOficina() -- leva até a oficina física (entrar = "E" na porta)
	end, Textos.t("Oficina"))
	local bMochila = botaoImagem(tela, "Mochila", Imagens.BotaoMochila, LARG_BARRA, ESQ, UDim2.fromScale(18 / 1920, 625 / 1080), function()
		HUD.abrir("Mochila")
	end, Textos.t("Mochila"))
	botaoImagem(tela, "Loja", Imagens.BotaoLoja, LARG_BARRA, ESQ, UDim2.fromScale(18 / 1920, 739 / 1080), function()
		jogador:SetAttribute("ClicouLoja", true) -- esconde a seta-guia
		HUD.abrir("Loja")
	end, Textos.t("Loja"))
	-- direita, abaixo da lista de jogadores (ícone à esquerda)
	botaoImagem(tela, "Batalha", Imagens.BotaoBatalha, LARG_BARRA, DIR, UDim2.fromScale(1902 / 1920, 678 / 1080), function()
		HUD.abrir("Batalhas")
	end, Textos.t("Batalha"))
	botaoImagem(tela, "Teleporte", Imagens.BotaoMapa, LARG_BARRA, DIR, UDim2.fromScale(1902 / 1920, 812 / 1080), function()
		HUD.abrir("Mapa")
	end, Textos.t("Teleporte"))
	-- lugar atual: só o texto, no topo central da tela
	rotuloLocal = criar("TextLabel", {
		Name = "LocalAtual",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, math.max(-32, 8 - game:GetService("GuiService"):GetGuiInset().Y)),
		Size = UDim2.fromOffset(250, 34),
		BackgroundColor3 = Color3.fromRGB(31, 43, 49),
		Font = Enum.Font.GothamBold,
		Text = "",
		TextScaled = true,
		TextColor3 = Color3.new(1, 1, 1),
		Parent = tela,
	}, { criar("UITextSizeConstraint", { MaxTextSize = 19 }) })
	Arte.superficie(rotuloLocal, Color3.fromRGB(45, 46, 49), 7)
	Arte.listras(rotuloLocal, false, false, 11)
	Arte.listras(rotuloLocal, true, true, 11)
	Tema.escalarComTela(criar("UIScale", { Name = "EscalaTela", Parent = rotuloLocal }))
	-- configurações: círculo no canto inferior direito
	botaoImagem(tela, "Configuracoes", Imagens.BotaoConfiguracoes, deEsboco(130), Vector2.new(0.5, 0.5), UDim2.fromScale(1800 / 1920, 985 / 1080), function()
		HUD.abrir("Configuracoes")
	end)
	-- alerta de mochila cheia/quase cheia, no canto do ícone da mochila
	alertaMochila = criar("Frame", { Name = "AlertaMochila", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 6), Size = UDim2.fromOffset(22, 22), BackgroundColor3 = Tema.Cor.Vermelho, Visible = false, ZIndex = 5, Parent = bMochila })
	Tema.cantos(alertaMochila, 13)
	Tema.contorno(alertaMochila, Color3.fromRGB(255, 255, 255), 2)
	Tema.texto({ Name = "Texto", Text = "!", TextColor3 = Color3.new(1, 1, 1), TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 1), Max = 18, Contorno = false, ZIndex = 6, Parent = alertaMochila })

	criarMissaoAtual(tela)

	-- ===== Painéis =====
	janelas.Mochila = PainelMochila.criar(telaPaineis)
	janelas.Oficina = OficinaFisica.criar(telaPaineis)
	janelas.Mapa = PainelMapa.criar(telaPaineis)
	janelas.Loja = PainelLoja.criar(telaPaineis)
	janelas.Batalhas = PainelBatalhas.criar(telaPaineis)
	janelas["Missões"] = PainelEmBreve.missoes(telaPaineis)
	janelas.Configuracoes = PainelConfig.criar(telaPaineis)
	for nome, j in janelas do
		j.aoFechar.Event:Connect(function()
			if abertaAtual == nome then
				abertaAtual = nil
			end
		end)
	end

	-- tecla E na porta da casinha da Oficina (ProximityPrompt criado pelo servidor)
	local ProximityPromptService = game:GetService("ProximityPromptService")
	-- tecla E na porta da Loja: abre o painel da loja
	ProximityPromptService.PromptTriggered:Connect(function(prompt)
		if prompt.Name == "PromptOficina" then
			HUD.abrir("Oficina")
		elseif prompt.Name == "PromptLoja" then
			HUD.abrir("Loja")
		end
	end)
	ProximityPromptService.PromptShown:Connect(function(prompt)
		if prompt.Name == "PromptOficina" then
			prompt.ObjectText = Textos.t("Oficina")
			prompt.ActionText = Textos.t("Entrar")
		elseif prompt.Name == "PromptLoja" then
			prompt.ObjectText = Textos.t("Loja")
			prompt.ActionText = Textos.t("Abrir")
		end
	end)

	-- atalhos de teclado
	UserInputService.InputBegan:Connect(function(input, processado)
		if processado then
			return
		end
		if input.KeyCode == Enum.KeyCode.B then
			HUD.abrir("Mochila")
		elseif input.KeyCode == Enum.KeyCode.O then
			irParaOficina()
		elseif input.KeyCode == Enum.KeyCode.T or input.KeyCode == Enum.KeyCode.M then
			HUD.abrir("Mapa")
		end
	end)

	-- ===== Tempo real =====
	Estado.alterado.Event:Connect(atualizar)
	jogador:GetAttributeChangedSignal("AreaId"):Connect(atualizar)
	atualizar()
	-- dinheiro "contando" até o valor real + pulso ao ganhar
	RunService.RenderStepped:Connect(function(dt)
		local alvo = Estado.dados and Estado.dados.Dinheiro or 0
		if dinheiroExibido ~= alvo then
			local antes = math.floor(dinheiroExibido)
			dinheiroExibido += (alvo - dinheiroExibido) * math.min(1, dt * 12)
			if math.abs(alvo - dinheiroExibido) < 0.5 then
				dinheiroExibido = alvo
			end
			if math.floor(dinheiroExibido) ~= antes then
				rotuloDinheiro.Text = Tema.formatarDinheiro(dinheiroExibido)
				if alvo > antes then
					Tema.pulsar(rotuloDinheiro, 0.06)
				end
			end
		end
	end)
end

return HUD
