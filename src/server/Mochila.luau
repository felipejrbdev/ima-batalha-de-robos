--!strict
-- Monta a mochila-ímã em todos os personagens (GDD 4.1), com o visual do ímã equipado (Config.Imas).
-- Formato (desenho do criador): um tubo sai do topo da mochila, sobe num ARCO liso por cima da cabeça
-- e desce na frente do rosto, onde fica o ímã em ferradura com a ABERTURA virada para a frente.
-- Entre as pontas fica o Attachment "PontaIma" (alvo do voo das sucatas).
-- Tudo no espaço local do tronco, preso com WeldConstraint (Massless, sem colisão).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Dados = require(script.Parent.Dados)

local Mochila = {}

local ModeloIma = require(ReplicatedStorage.Shared.ModeloIma)

local function montar(personagem: Model, imaId: string?)
	local tronco = (personagem:WaitForChild("UpperTorso", 5) or personagem:FindFirstChild("Torso")) :: BasePart?
	if not tronco then
		return
	end
	local antiga = personagem:FindFirstChild("MochilaIma")
	if antiga then
		antiga:Destroy()
	end
	local modelo = ModeloIma.construir(imaId, tronco.CFrame, tronco.Size)
	-- solda tudo no tronco (Massless, sem colisão)
	for _, peca in modelo:GetChildren() do
		if peca:IsA("BasePart") then
			local solda = Instance.new("WeldConstraint")
			solda.Name = "Solda"
			solda.Part0 = tronco
			solda.Part1 = peca
			solda.Parent = peca
		end
	end
	modelo.Parent = personagem
end

function Mochila.iniciar()
	local function imaDe(j: Player): string?
		local p = Dados.obter(j) :: any
		return p and p.ImaEquipado or (j:GetAttribute("ImaId") :: string?)
	end
	local function aoEntrar(jogador: Player)
		jogador.CharacterAdded:Connect(function(personagem)
			montar(personagem, imaDe(jogador))
		end)
		if jogador.Character then
			task.spawn(montar, jogador.Character, imaDe(jogador))
		end
	end
	Players.PlayerAdded:Connect(aoEntrar)
	for _, j in Players:GetPlayers() do
		aoEntrar(j)
	end
	-- trocou de ímã: remonta
	table.insert(Dados.aoTrocarIma, function(j: Player)
		if j.Character then
			montar(j.Character, imaDe(j))
		end
	end)
end

return Mochila
