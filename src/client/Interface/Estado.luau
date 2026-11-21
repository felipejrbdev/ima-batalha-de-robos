--!strict
-- Estado do jogador no cliente: recebe os snapshots do servidor e avisa a interface.
-- O cliente nunca altera dados direto: ações passam por Remotos.AcaoInventario (validado no servidor).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Pecas = require(ReplicatedStorage.Shared.Pecas)

local remotos = ReplicatedStorage:WaitForChild("Remotos")

local Estado = {}

Estado.dados = nil :: any
Estado.alterado = Instance.new("BindableEvent")
Estado.configAlterada = Instance.new("BindableEvent")
Estado.config = {
	Musica = true,
	Efeitos = true,
	Sombras = true,
	DinheiroFlutuante = true,
}

local ordemRaridade: { [string]: number } = {}
for i, r in Config.Raridades do
	ordemRaridade[r.Nome] = i
end

function Estado.ordemRaridade(nome: string): number
	return ordemRaridade[nome] or 1
end

export type PecaCliente = { Uid: string, Id: string, Favorita: boolean, Ordem: number, Dados: Pecas.Peca, Equipada: string? }

-- peças montadas em QUALQUER robô (uid -> slot) e em qual robô (uid -> índice)
local function equipadasPorUid(): ({ [string]: string }, { [string]: number })
	local t, quem = {}, {}
	if Estado.dados then
		for i, r in Estado.dados.Robos or {} do
			for slot, uid in r.Uids or {} do
				t[uid] = slot
				quem[uid] = i
			end
		end
		if not Estado.dados.Robos then
			for slot, uid in Estado.dados.Robo do
				t[uid] = slot
			end
		end
	end
	return t, quem
end

-- índice do robô onde a peça está montada (nil = solta na mochila)
function Estado.roboDaPeca(uid: string): number?
	local _, quem = equipadasPorUid()
	return quem[uid]
end

-- Todas as peças possuídas (opcionalmente filtradas por slot), ordenadas por raridade e data.
function Estado.pecas(filtroSlot: string?, incluirEquipadas: boolean?): { PecaCliente }
	local lista: { PecaCliente } = {}
	if not Estado.dados then
		return lista
	end
	local eq = equipadasPorUid()
	for _, p in Estado.dados.Pecas do
		local d = Pecas.obter(p.Id)
		if d and (not filtroSlot or d.Slot == filtroSlot) and (incluirEquipadas or not eq[p.Uid]) then
			table.insert(lista, { Uid = p.Uid, Id = p.Id, Favorita = p.Favorita, Ordem = p.Ordem, Dados = d, Equipada = eq[p.Uid] })
		end
	end
	table.sort(lista, function(a, b)
		if (a.Equipada ~= nil) ~= (b.Equipada ~= nil) then
			return a.Equipada ~= nil
		end
		local ra, rb = ordemRaridade[a.Dados.Raridade] or 0, ordemRaridade[b.Dados.Raridade] or 0
		if ra ~= rb then
			return ra > rb
		end
		return a.Ordem > b.Ordem
	end)
	return lista
end

-- Peça da loja que o jogador JÁ pode comprar e que é melhor (mais "poder") que a equipada no mesmo slot.
-- Devolve o id da melhor melhoria (a de maior ganho) ou nil.
function Estado.melhorCompra(): string?
	if not Estado.dados then
		return nil
	end
	local dinheiro = Estado.dados.Dinheiro or 0
	local melhor, ganho = nil, 0
	for id, p in Pecas.Catalogo do
		local preco = Config.raridade(p.Raridade).Compra
		if preco and preco <= dinheiro then
			local eq = Estado.equipadaNoSlot(p.Slot)
			local atual = eq and Pecas.poder(eq.Dados.Atributos :: any) or 0
			local d = Pecas.poder(p.Atributos :: any) - atual
			if d > ganho then
				melhor, ganho = id, d
			end
		end
	end
	return melhor
end

function Estado.equipadaNoSlot(slot: string): PecaCliente?
	if not Estado.dados then
		return nil
	end
	local uid = Estado.dados.Robo[slot]
	if not uid then
		return nil
	end
	for _, p in Estado.pecas(slot, true) do
		if p.Uid == uid then
			return p
		end
	end
	return nil
end

function Estado.idsEquipados(): { string }
	local ids = {}
	for _, slot in Pecas.Slots do
		local p = Estado.equipadaNoSlot(slot)
		if p then
			table.insert(ids, p.Id)
		end
	end
	return ids
end

function Estado.acao(acao: string, arg: any): (boolean, string)
	local ok, sucesso, msg = pcall(function()
		return (remotos:WaitForChild("AcaoInventario") :: RemoteFunction):InvokeServer(acao, arg)
	end)
	if not ok then
		return false, "Falha de conexão."
	end
	return sucesso == true, msg or ""
end

function Estado.definirConfig(chave: string, valor: boolean)
	(Estado.config :: any)[chave] = valor
	Estado.configAlterada:Fire(chave, valor)
end

function Estado.iniciar()
	(remotos:WaitForChild("DadosJogador") :: RemoteEvent).OnClientEvent:Connect(function(d)
		Estado.dados = d
		Estado.alterado:Fire()
	end)
	task.spawn(function()
		local d = (remotos:WaitForChild("PedirDados") :: RemoteFunction):InvokeServer()
		if d and not Estado.dados then
			Estado.dados = d
			Estado.alterado:Fire()
		end
	end)
end

return Estado
