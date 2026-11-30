--!strict
-- Loja de Robux (Developer Products de Config.ProdutosRobux).
-- • Compra real: o cliente chama MarketplaceService:PromptProductPurchase(ProdutoId); o Roblox cobra e
--   chama ProcessReceipt aqui, que entrega o item (dinheiro / espaço de robô).
-- • Produto ainda sem ID (ProdutoId = 0): só no Studio, o remoto CompraRobuxTeste entrega direto (teste).

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Dados = require(script.Parent.Dados)
local Remotos = require(script.Parent.Remotos)

local LojaRobux = {}

local function produto(campo: string, valor: any): any
	for _, p in Config.ProdutosRobux do
		if p[campo] == valor then
			return p
		end
	end
	return nil
end

local function entregar(j: Player, prod: any): boolean
	if not Dados.obter(j) then
		return false
	end
	if prod.Tipo == "Dinheiro" then
		Dados.adicionarDinheiro(j, prod.Valor)
	elseif prod.Tipo == "EspacoRobo" then
		Dados.adicionarEspacoRobo(j, prod.Valor)
	else
		return false
	end
	Dados.notificar(j, "Evento", { Icone = prod.Icone or "⭐", Titulo = prod.Nome .. " recebido!", Duracao = 3 })
	return true
end

function LojaRobux.iniciar()
	-- Recibos entregues ficam no perfil SALVO (p.Recibos): se o Roblox repetir o recibo, não entrega de novo.
	-- Só confirma (PurchaseGranted) depois que o perfil com a compra foi salvo no DataStore.
	MarketplaceService.ProcessReceipt = function(recibo)
		local j = Players:GetPlayerByUserId(recibo.PlayerId)
		local p = j and Dados.obter(j) :: any
		local prod = produto("ProdutoId", recibo.ProductId)
		if not j or not p or not prod then
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end
		p.Recibos = p.Recibos or {}
		if not p.Recibos[recibo.PurchaseId] then
			if not entregar(j, prod) then
				return Enum.ProductPurchaseDecision.NotProcessedYet
			end
			p.Recibos[recibo.PurchaseId] = true
		end
		if not Dados.salvar(j) then
			return Enum.ProductPurchaseDecision.NotProcessedYet -- tenta de novo depois (sem entregar 2x)
		end
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	Remotos.CompraRobuxTeste.OnServerEvent:Connect(function(j: Player, chave: any)
		local prod = produto("Chave", chave)
		if not RunService:IsStudio() or not prod or prod.ProdutoId ~= 0 then
			return
		end
		entregar(j, prod)
	end)
end

return LojaRobux
