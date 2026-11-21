--!strict
-- Teleporte (GDD 14.2): o mapa do HUB + zonas, onde dá para viajar para o HUB e para cada 5ª zona
-- (5, 10, 15...). Entre elas não há teleporte. Clique no destino e depois em "Teleportar".
-- Zonas bloqueadas aparecem com "?" no nome (o jogador ainda não sabe o nome delas).
-- Marca "VOCÊ" na área atual.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Tema = require(script.Parent.Tema)
local Estado = require(script.Parent.Estado)
local Janela = require(script.Parent.Janela)
local Textos = require(script.Parent.Textos)

local criar = Tema.criar
local jogador = Players.LocalPlayer
local FONTE = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)

local PainelMapa = {}

-- posições no quadro (px), inspiradas no desenho (HUB embaixo à esquerda, zonas subindo)
local POS = {
	HUB = Vector2.new(130, 310),
	Zona1 = Vector2.new(270, 220),
	Zona2 = Vector2.new(170, 100),
	Zona3 = Vector2.new(360, 70),
	Zona4 = Vector2.new(520, 140),
	Zona5 = Vector2.new(580, 290),
}
local LIGACOES = { { "HUB", "Zona1" }, { "Zona1", "Zona2" }, { "Zona2", "Zona3" }, { "Zona3", "Zona4" }, { "Zona4", "Zona5" } }

local janela: Janela.Janela
local quadro: Frame
local nos: { [string]: TextButton } = {}
local numeros: { [string]: number? } = {}
local selecionado: string? = nil
local botaoTp: TextButton
local rotuloDestino: TextLabel

local function linha(a: Vector2, b: Vector2)
	local meio = (a + b) / 2
	local d = b - a
	local f = criar("Frame", {
		Name = "Corredor",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(meio.X, meio.Y),
		Size = UDim2.fromOffset(d.Magnitude, 14),
		Rotation = math.deg(math.atan2(d.Y, d.X)),
		BackgroundColor3 = Color3.fromRGB(214, 176, 136),
		BorderSizePixel = 0,
		ZIndex = 1,
		Parent = quadro,
	})
	Tema.contorno(f, Tema.Cor.Borda, 2)
end

local function liberada(id: string): boolean
	local d = Estado.dados
	local z = d and d.ZonasDesbloqueadas or { Zona1 = true }
	return id == "HUB" or z[id] == true
end

local function podeTeleportar(id: string): boolean
	return liberada(id) and Config.temTeleporte(numeros[id])
end

local function no(id: string, numero: number?, raio: number)
	local p = POS[id]
	if not p then
		return
	end
	numeros[id] = numero
	local f = criar("TextButton", {
		Name = "No_" .. id,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(p.X, p.Y),
		Size = UDim2.fromOffset(raio * 2, raio * 2),
		BackgroundColor3 = Tema.Cor.FundoClaro,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 2,
		Parent = quadro,
	})
	Tema.cantos(f, raio)
	criar("UIStroke", { Name = "Borda", Thickness = 3, Color = Tema.Cor.Borda, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = f })
	Tema.texto({ Name = "Numero", Text = numero and ("Z" .. numero) or "HUB", TextXAlignment = Enum.TextXAlignment.Center, Size = UDim2.fromScale(1, 0.6), Position = UDim2.fromScale(0, 0.2), Max = 24, ZIndex = 3, Parent = f })
	Tema.texto({ Name = "Nome", Text = "", TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 4), Size = UDim2.fromOffset(170, 20), Max = 16, ZIndex = 3, Parent = f })
	Tema.texto({ Name = "Estado", Text = "", TextXAlignment = Enum.TextXAlignment.Center, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 24), Size = UDim2.fromOffset(170, 18), Max = 14, ZIndex = 3, Parent = f })
	local voce = criar("TextLabel", {
		Name = "MarcaVoce",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 0, -4),
		Size = UDim2.fromOffset(70, 24),
		BackgroundColor3 = Tema.Cor.Vermelho,
		Font = Tema.Fonte,
		Text = Textos.t("VoceMapa"),
		TextScaled = true,
		TextColor3 = Tema.Cor.Texto,
		Visible = false,
		ZIndex = 4,
		Parent = f,
	})
	Tema.cantos(voce, 6)
	Tema.contorno(voce, Tema.Cor.Borda, 2)
	f.Activated:Connect(function()
		if podeTeleportar(id) then
			selecionado = id
			Tema.pulsar(f, 0.12)
			PainelMapa.atualizar()
		end
	end)
	nos[id] = f
end

function PainelMapa.atualizar()
	if not janela or not janela.Raiz.Visible then
		return
	end
	local areaAtual = jogador:GetAttribute("AreaId") or ""
	if selecionado and not podeTeleportar(selecionado) then
		selecionado = nil
	end
	for id, f in nos do
		local lib = liberada(id)
		local tp = podeTeleportar(id)
		f.BackgroundColor3 = lib and (id == "HUB" and Tema.Cor.FundoClaro or Tema.Cor.Amarelo) or Tema.Cor.FundoEscuro
		f.BackgroundTransparency = (lib and not tp) and 0.45 or 0
		local borda = f:FindFirstChild("Borda") :: UIStroke
		borda.Color = id == selecionado and Color3.fromRGB(70, 200, 90) or Tema.Cor.Borda
		borda.Thickness = id == selecionado and 6 or 3
		local num = f:FindFirstChild("Numero") :: TextLabel
		num.TextColor3 = lib and Tema.Cor.Texto or Tema.Cor.TextoSuave
		local nome = f:FindFirstChild("Nome") :: TextLabel
		local est = f:FindFirstChild("Estado") :: TextLabel
		if id == "HUB" then
			nome.Text = "HUB"
		else
			local r
			for _, x in Config.Regioes do
				if x.Id == id then
					r = x
				end
			end
			nome.Text = lib and r.Nome or "?"
		end
		if tp then
			est.Text = "🌀 " .. Textos.t("Teleporte")
			est.TextColor3 = Tema.Cor.Verde
		elseif lib then
			est.Text = Textos.t("SemTeleporte")
			est.TextColor3 = Tema.Cor.TextoSuave
		else
			est.Text = "🔒"
			est.TextColor3 = Tema.Cor.TextoSuave
		end
		local voce = f:FindFirstChild("MarcaVoce") :: TextLabel
		voce.Visible = (id == areaAtual)
	end
	-- barra de baixo: destino escolhido + Teleportar
	if selecionado then
		local f = nos[selecionado]
		rotuloDestino.Text = (f:FindFirstChild("Nome") :: TextLabel).Text
		botaoTp.BackgroundColor3 = Color3.fromRGB(86, 186, 64)
		botaoTp.AutoButtonColor = true
	else
		rotuloDestino.Text = Textos.t("EscolhaDestino")
		botaoTp.BackgroundColor3 = Color3.fromRGB(150, 146, 150)
		botaoTp.AutoButtonColor = false
	end
end

function PainelMapa.criar(pai: Instance): Janela.Janela
	janela = Janela.nova(pai, "Mapa", string.upper(Textos.t("Teleporte")), "🌀", Vector2.new(760, 560))
	quadro = criar("Frame", {
		Name = "Quadro",
		Size = UDim2.new(1, 0, 1, -64),
		BackgroundColor3 = Color3.fromRGB(226, 228, 232),
		ClipsDescendants = true,
		Parent = janela.Conteudo,
	})
	Tema.cantos(quadro, 10)
	Tema.contorno(quadro, Tema.Cor.Borda, 3)
	criar("UIGradient", { Name = "Gradiente", Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 170, 170)), Parent = quadro })
	for _, l in LIGACOES do
		if POS[l[1]] and POS[l[2]] then
			linha(POS[l[1]], POS[l[2]])
		end
	end
	no("HUB", nil, 40)
	for _, r in Config.Regioes do
		no(r.Id, r.Numero, 34)
	end
	-- barra inferior: destino + botão Teleportar
	rotuloDestino = criar("TextLabel", {
		Name = "Destino",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 6, 1, -6),
		Size = UDim2.new(1, -230, 0, 46),
		BackgroundTransparency = 1,
		FontFace = FONTE,
		Text = "",
		TextScaled = true,
		TextColor3 = Tema.Cor.Texto,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = janela.Conteudo,
	}, { criar("UITextSizeConstraint", { MaxTextSize = 24 }) })
	botaoTp = criar("TextButton", {
		Name = "BotaoTeleportar",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -4, 1, -4),
		Size = UDim2.fromOffset(210, 50),
		BackgroundColor3 = Color3.fromRGB(150, 146, 150),
		FontFace = FONTE,
		Text = "🌀 " .. Textos.t("Teleportar"),
		TextScaled = true,
		TextColor3 = Color3.new(1, 1, 1),
		Parent = janela.Conteudo,
	}, { criar("UITextSizeConstraint", { MaxTextSize = 24 }), criar("UIPadding", { PaddingTop = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }) })
	Tema.cantos(botaoTp, 12)
	criar("UIStroke", { Thickness = 3, Color = Tema.Cor.Borda, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, Parent = botaoTp })
	botaoTp.Activated:Connect(function()
		if not selecionado then
			return
		end
		local destino = selecionado
		selecionado = nil
		janela:fechar()
		-- flash rápido e o servidor leva o jogador
		local tela = jogador.PlayerGui:FindFirstChild("HUD")
		if tela then
			local flash = criar("Frame", { Name = "FlashTeleporte", Position = UDim2.fromOffset(0, -60), Size = UDim2.new(1, 0, 1, 120), BackgroundColor3 = Color3.fromRGB(200, 240, 255), BackgroundTransparency = 0.15, ZIndex = 50, Parent = tela })
			TweenService:Create(flash, TweenInfo.new(0.5), { BackgroundTransparency = 1 }):Play()
			task.delay(0.55, function()
				flash:Destroy()
			end)
		end
		(ReplicatedStorage:WaitForChild("Remotos"):WaitForChild("Teleportar") :: RemoteEvent):FireServer(destino)
	end)
	Estado.alterado.Event:Connect(PainelMapa.atualizar)
	jogador:GetAttributeChangedSignal("AreaId"):Connect(PainelMapa.atualizar)
	-- pulso suave na marca "VOCÊ"
	task.spawn(function()
		while true do
			task.wait(0.8)
			for _, f in nos do
				local v = f:FindFirstChild("MarcaVoce") :: TextLabel
				if v and v.Visible then
					Tema.pulsar(v, 0.15)
				end
			end
		end
	end)
	return janela
end

return PainelMapa
