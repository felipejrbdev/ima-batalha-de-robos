--!strict
-- Painel de modos de batalha (GDD 10.1): Treinamento, PvE (com dificuldade), Casual e Competitivo.
-- Casual e Competitivo (PvP) ficam "em breve": as regras de combate já são as mesmas (Shared.Combate),
-- falta o matchmaking (GDD 10.2).

local TweenService = game:GetService("TweenService")

local Tema = require(script.Parent.Tema)
local Textos = require(script.Parent.Textos)
local Janela = require(script.Parent.Janela)
local BatalhaCliente = require(script.Parent.BatalhaCliente)

local criar = Tema.criar
local FONTE = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)

local PainelBatalhas = {}

local MODOS = {
	{ Id = "Treino", Icone = "🎯", Cor = Color3.fromRGB(80, 160, 240) },
	{ Id = "PvE", Icone = "🤖", Cor = Color3.fromRGB(96, 196, 72) },
	{ Id = "Casual", Icone = "🤝", Cor = Color3.fromRGB(246, 150, 40), EmBreve = true },
	{ Id = "Competitivo", Icone = "🏆", Cor = Color3.fromRGB(226, 72, 60), EmBreve = true },
}
local DIFICULDADES = { "Facil", "Normal", "Dificil" }

local function texto(pai: Instance, valor: string, pos: UDim2, tam: UDim2, max: number, cor: Color3?): TextLabel
	return criar("TextLabel", {
		Position = pos, Size = tam, BackgroundTransparency = 1, FontFace = FONTE, Text = valor, TextScaled = true, TextWrapped = true,
		TextColor3 = cor or Color3.fromRGB(32, 30, 34), ZIndex = 13, Parent = pai,
	}, { criar("UITextSizeConstraint", { MaxTextSize = max }) })
end

local function botao(pai: Instance, nome: string, valor: string, cor: Color3, pos: UDim2, tam: UDim2): TextButton
	local b = criar("TextButton", { Name = nome, Position = pos, Size = tam, BackgroundColor3 = cor, FontFace = FONTE, Text = valor, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), ZIndex = 13, Parent = pai })
	Tema.cantos(b, 10)
	Tema.contorno(b, Color3.fromRGB(52, 50, 58), 3)
	criar("UITextSizeConstraint", { MaxTextSize = 22, Parent = b })
	criar("UIStroke", { Thickness = 2, Color = Color3.fromRGB(52, 50, 58), ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual, Parent = b })
	local e = criar("UIScale", { Parent = b })
	b.MouseButton1Down:Connect(function()
		TweenService:Create(e, TweenInfo.new(0.06), { Scale = 0.93 }):Play()
	end)
	b.MouseButton1Up:Connect(function()
		TweenService:Create(e, TweenInfo.new(0.18, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end)
	return b
end

function PainelBatalhas.criar(pai: Instance): Janela.Janela
	local janela = Janela.nova(pai, "Batalhas", string.upper(Textos.t("Batalha")), "⚔️", Vector2.new(820, 420))
	local lista = criar("Frame", { Name = "Modos", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = janela.Conteudo })
	criar("UIGridLayout", { CellSize = UDim2.new(0.25, -9, 1, 0), CellPadding = UDim2.fromOffset(12, 0), SortOrder = Enum.SortOrder.LayoutOrder, Parent = lista })
	local function comecar(modo: string, dif: string?)
		janela:fechar()
		task.spawn(BatalhaCliente.iniciar, modo, dif)
	end
	for i, m in MODOS do
		local card = Tema.painel({ Name = "Modo_" .. m.Id, BackgroundColor3 = Color3.fromRGB(250, 248, 244), LayoutOrder = i, ZIndex = 12, Parent = lista })
		local faixa = criar("Frame", { Name = "Faixa", Size = UDim2.new(1, 0, 0, 10), BackgroundColor3 = m.Cor, ZIndex = 13, Parent = card })
		Tema.cantos(faixa, 6)
		texto(card, m.Icone, UDim2.fromOffset(0, 22), UDim2.new(1, 0, 0, 60), 52)
		texto(card, Textos.t("Modo" .. m.Id), UDim2.fromOffset(8, 86), UDim2.new(1, -16, 0, 34), 26)
		texto(card, Textos.t("ModoDesc" .. m.Id), UDim2.fromOffset(10, 122), UDim2.new(1, -20, 0, 56), 15, Color3.fromRGB(100, 96, 96))
		if m.EmBreve then
			local selo = criar("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -20), Size = UDim2.new(1, -30, 0, 44), BackgroundColor3 = Color3.fromRGB(60, 58, 64), Rotation = -3, ZIndex = 13, Parent = card })
			Tema.cantos(selo, 8)
			texto(selo, Textos.t("EmBreve"), UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 22, Color3.fromRGB(255, 206, 40))
		elseif m.Id == "PvE" then
			-- uma opção por dificuldade
			for k, d in DIFICULDADES do
				local cores = { Color3.fromRGB(96, 196, 72), Color3.fromRGB(240, 170, 30), Color3.fromRGB(226, 72, 60) }
				local b = botao(card, "Dif_" .. d, Textos.t("Dif" .. d), cores[k], UDim2.new(0, 14, 1, -158 + (k - 1) * 48), UDim2.new(1, -28, 0, 42))
				b.Activated:Connect(function()
					comecar("PvE", d)
				end)
			end
		else
			local b = botao(card, "Jogar", Textos.t("Jogar"), m.Cor, UDim2.new(0, 14, 1, -66), UDim2.new(1, -28, 0, 50))
			b.Activated:Connect(function()
				comecar(m.Id)
			end)
		end
	end
	BatalhaCliente.criar()
	return janela
end

return PainelBatalhas
