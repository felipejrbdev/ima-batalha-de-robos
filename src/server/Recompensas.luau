--!strict
-- Recompensa de cada sucata coletada (GDD 4.4, 5.2, 5.7, 6.3, 6.4, 9.1). Tudo calculado no servidor.
-- • Dinheiro: o Valor da sucata (faixa da classe, sorteado no spawn).
-- • XP geral por sucata.
-- • Chance de peça com proteção contra azar (cresce a cada sucata sem peça; zera ao achar).
-- • Mochila cheia: continua dando dinheiro, mas não dá peça (GDD 6.4) e avisa.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Pecas = require(ReplicatedStorage.Shared.Pecas)
local Dados = require(script.Parent.Dados)
local Missoes = require(script.Parent.Missoes)

local Recompensas = {}

local rng = Random.new()

-- sorte (do ímã) puxa a chance para as raridades melhores: cada raridade acima da Comum ganha peso
-- proporcional à sorte e à sua posição (a Lendária ganha mais).
local function sortearRaridade(sorte: number): string
	local pesos = {}
	local total = 0
	for i, r in Config.Raridades do
		local w = r.Chance * (1 + sorte * (i - 1) * 1.5)
		pesos[i] = w
		total += w
	end
	local x = rng:NextNumber(0, total)
	for i, r in Config.Raridades do
		x -= pesos[i]
		if x <= 0 then
			return r.Nome
		end
	end
	return "Comum"
end

local function sortearPeca(sorte: number): string?
	local raridade = sortearRaridade(sorte)
	local candidatos = {}
	for id, p in Pecas.Catalogo do
		if p.Raridade == raridade then
			table.insert(candidatos, id)
		end
	end
	if #candidatos == 0 then
		for id, p in Pecas.Catalogo do
			if p.Raridade == "Comum" then
				table.insert(candidatos, id)
			end
		end
	end
	table.sort(candidatos) -- ordem estável antes do sorteio (auditável)
	return candidatos[rng:NextInteger(1, #candidatos)]
end

function Recompensas.sucataColetada(jogador: Player, sucata: Model)
	local perfil = Dados.obter(jogador)
	if not perfil then
		return
	end
	local valor = (sucata:GetAttribute("Valor") :: number?) or 1
	local classe = (sucata:GetAttribute("Classe") :: string?) or "Comum"

	Dados.adicionarDinheiro(jogador, valor)
	Dados.adicionarXP(jogador, Config.Progressao.XPPorSucata[classe] or 1)
	Dados.notificar(jogador, "Dinheiro", { Valor = valor, Classe = classe })
	Missoes.evento(jogador, "Sucata", 1)

	-- drop de peça
	perfil.SucatasSemPeca += 1
	local chance = Config.Drop.ChanceBase + perfil.SucatasSemPeca * Config.Drop.IncrementoAzar
	if classe ~= "Comum" then
		chance *= Config.Drop.MultiplicadorIncomum
	end
	if rng:NextNumber() >= chance then
		return
	end

	local id = sortearPeca(Config.ima((perfil :: any).ImaEquipado).Sorte)
	if not id then
		return
	end
	local uid = Dados.adicionarPeca(jogador, id)
	if not uid then
		return
	end
	perfil.SucatasSemPeca = 0
	local primeira = not perfil.PecasVistas[id]
	perfil.PecasVistas[id] = true
	if primeira then
		Dados.adicionarXP(jogador, Config.Progressao.XPPrimeiraPeca)
	end
	Dados.notificar(jogador, "Peca", { Id = id, Nova = primeira })
end

return Recompensas
