--!strict
-- Painel de modos de batalha (GDD 10.1): Treinamento, PvE (com dificuldade), Casual e Competitivo.
-- Casual e Competitivo (PvP) ficam "em breve": as regras de combate já são as mesmas (Shared.Combate),
-- falta o matchmaking (GDD 10.2).
-- Só 1 robô luta: a faixa de cima escolhe qual (< Robô N >), mostrando o poder dele.

local TweenService = game:GetService("TweenService")

local Tema = require(script.Parent.Tema)
local Textos = require(script.Parent.Textos)
local Janela = require(script.Parent.Janela)
local Estado = require(script.Parent.Estado)
local Pecas = require(game:GetService("ReplicatedStorage").Shared.Pecas)
local BatalhaCliente = require(script.Parent.BatalhaCliente)
local Notificacoes = require(script.Parent.Notificacoes)

local criar = Tema.criar
local FONTE = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)

local PainelBatalhas = {}

local MODOS = {
	{ Id = "Treino", Icone = "🎯", Cor = Color3.fromRGB(80, 160, 240) },
	{ Id = "PvE", Icone = "🤖", Cor = Color3.fromRGB(96, 196, 72) },
	{ Id = "Casual", Icone = "🤝", Cor = Color3.fromRGB(246, 150, 40), PvP = true },
	{ Id = "Competitivo", Icone = "🏆", Cor = Color3.fromRGB(226, 72, 60), PvP = true },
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
	require(script.Parent.Arte).superficie(b, cor, 6)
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
	local remotos = game:GetService("ReplicatedStorage"):WaitForChild("Remotos")
	local cardsPvP: { [string]: any } = {}
	local buscaAtiva: string? = nil
	local function desenharBusca(modo: string, txt: string, procurando: boolean)
		local c = cardsPvP[modo]
		if not c then
			return
		end
		c.Status.Text = txt
		c.Botao.Text = procurando and Textos.t("Cancelar") or Textos.t("ProcurarPartida")
		c.Botao.BackgroundColor3 = procurando and Color3.fromRGB(150, 146, 150) or c.Cor
	end
	local janela = Janela.nova(pai, "Batalhas", string.upper(Textos.t("Batalha")), "⚔️", Vector2.new(820, 490))
	-- escolha do robô que vai lutar
	local roboEscolhido = 1
	local faixa = criar("Frame", { Name = "EscolhaRobo", Size = UDim2.new(1, 0, 0, 56), BackgroundTransparency = 1, Parent = janela.Conteudo })
	texto(faixa, Textos.t("RoboDaLuta"), UDim2.fromOffset(0, 8), UDim2.new(0, 230, 0, 40), 24)
	local esq = botao(faixa, "RoboAnterior", "<", Color3.fromRGB(70, 68, 76), UDim2.fromOffset(240, 4), UDim2.fromOffset(50, 48))
	local nomeRobo = texto(faixa, "", UDim2.fromOffset(296, 8), UDim2.fromOffset(300, 40), 24)
	local dir = botao(faixa, "RoboProximo", ">", Color3.fromRGB(70, 68, 76), UDim2.fromOffset(602, 4), UDim2.fromOffset(50, 48))
	local function desenharRobo()
		local robos = Estado.dados and Estado.dados.Robos or {}
		if #robos == 0 then
			nomeRobo.Text = Textos.t("Robo") .. " 1"
			return
		end
		roboEscolhido = math.clamp(roboEscolhido, 1, #robos)
		local r = robos[roboEscolhido]
		local ids = {}
		for _, id in r.Pecas or {} do
			table.insert(ids, id)
		end
		if Pecas.completo(r.Pecas or {}) then
			nomeRobo.Text = string.format("%s %d  ·  ⚡%d", Textos.t("Robo"), roboEscolhido, Pecas.poder(Pecas.somar(ids)))
			nomeRobo.TextColor3 = Color3.fromRGB(32, 30, 34)
		else
			nomeRobo.Text = string.format("%s %d  ·  ⚠ %s", Textos.t("Robo"), roboEscolhido, Textos.t("FaltamPecas"))
			nomeRobo.TextColor3 = Color3.fromRGB(214, 90, 40)
		end
		esq.Visible = #robos > 1
		dir.Visible = #robos > 1
	end
	local function mudar(lado: number)
		local n = Estado.dados and Estado.dados.Robos and #Estado.dados.Robos or 1
		roboEscolhido = ((roboEscolhido - 1 + lado) % n) + 1
		desenharRobo()
	end
	esq.Activated:Connect(function()
		mudar(-1)
	end)
	dir.Activated:Connect(function()
		mudar(1)
	end)
	Estado.alterado.Event:Connect(desenharRobo)
	janela.Raiz:GetPropertyChangedSignal("Visible"):Connect(function()
		if janela.Raiz.Visible then
			roboEscolhido = Estado.dados and Estado.dados.RoboAtual or roboEscolhido
			desenharRobo()
		end
	end)
	desenharRobo()
	local lista = criar("Frame", { Name = "Modos", Position = UDim2.fromOffset(0, 66), Size = UDim2.new(1, 0, 1, -66), BackgroundTransparency = 1, Parent = janela.Conteudo })
	criar("UIGridLayout", { CellSize = UDim2.new(0.25, -9, 1, 0), CellPadding = UDim2.fromOffset(12, 0), SortOrder = Enum.SortOrder.LayoutOrder, Parent = lista })
	local function comecar(modo: string, dif: string?)
		janela:fechar()
		task.spawn(BatalhaCliente.iniciar, modo, dif, nil, roboEscolhido)
	end
	for i, m in MODOS do
		local card = Tema.painel({ Name = "Modo_" .. m.Id, BackgroundColor3 = Color3.fromRGB(250, 248, 244), LayoutOrder = i, ZIndex = 12, Parent = lista })
		local faixa = criar("Frame", { Name = "Faixa", Size = UDim2.new(1, 0, 0, 10), BackgroundColor3 = m.Cor, ZIndex = 13, Parent = card })
		Tema.cantos(faixa, 6)
		require(script.Parent.Arte).icone(card, ({ PvE = "Cabeca", Casual = "Batalha" })[m.Id] or m.Id, 0.5, 0.19, 0.18, Color3.fromRGB(36, 83, 85))
		texto(card, Textos.t("Modo" .. m.Id), UDim2.fromOffset(8, 86), UDim2.new(1, -16, 0, 34), 26)
		texto(card, Textos.t("ModoDesc" .. m.Id), UDim2.fromOffset(10, 122), UDim2.new(1, -20, 0, 56), 15, Color3.fromRGB(100, 96, 96))
		if m.PvP then
			-- matchmaking global: Procurar / Cancelar + status da busca
			local st = texto(card, "", UDim2.new(0, 10, 1, -112), UDim2.new(1, -20, 0, 40), 16, Color3.fromRGB(100, 96, 96))
			st.Name = "StatusBusca"
			local b = botao(card, "Procurar", Textos.t("ProcurarPartida"), m.Cor, UDim2.new(0, 14, 1, -66), UDim2.new(1, -28, 0, 50))
			cardsPvP[m.Id] = { Status = st, Botao = b, Cor = m.Cor }
			b.Activated:Connect(function()
				if buscaAtiva == m.Id then
					(remotos:WaitForChild("CancelarBusca") :: RemoteEvent):FireServer()
					return
				end
				if buscaAtiva then
					return
				end
				local ok, msg = (remotos:WaitForChild("ProcurarPartida") :: RemoteFunction):InvokeServer(m.Id, roboEscolhido)
				if ok then
					buscaAtiva = m.Id
					desenharBusca(m.Id, Textos.t("Procurando"), true)
				else
					Notificacoes.aviso("⚔️", tostring(msg), nil, Tema.Cor.Vermelho, 3)
				end
			end)
		elseif m.EmBreve then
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
	-- status vindo do servidor (a busca continua mesmo com a janela fechada)
	;(remotos:WaitForChild("StatusBusca") :: RemoteEvent).OnClientEvent:Connect(function(d)
		local modo = buscaAtiva
		if type(d) ~= "table" or not modo then
			return
		end
		if d.Estado == "Procurando" then
			local faixa = modo == "Competitivo" and string.format("±%d %s", d.Faixa or 0, Textos.t("Pontos")) or string.format("±%d %s", d.Faixa or 0, Textos.t("Niveis"))
			desenharBusca(modo, string.format("%s %d:%02d · %s", Textos.t("Procurando"), (d.Tempo or 0) // 60, (d.Tempo or 0) % 60, faixa), true)
		elseif d.Estado == "Achou" then
			desenharBusca(modo, "⚔️ " .. string.format(Textos.t("OponenteAchado"), tostring(d.Oponente or "?")), true)
			Notificacoes.aviso("⚔️", string.format(Textos.t("OponenteAchado"), tostring(d.Oponente or "?")), nil, Tema.Cor.Verde, 3)
		else
			buscaAtiva = nil
			local motivo = d.Estado == "Cancelado" and "" or Textos.t("Busca" .. tostring(d.Motivo or "Erro"))
			desenharBusca(modo, motivo, false)
			if d.Estado == "Erro" then
				Notificacoes.aviso("⚔️", motivo, d.Oponente and string.format(Textos.t("OponenteAchado"), d.Oponente) or nil, Tema.Cor.Amarelo, 5)
			end
		end
	end)
	BatalhaCliente.criar()
	return janela
end

return PainelBatalhas
