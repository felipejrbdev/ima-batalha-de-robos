--!strict
-- Interações no mundo (ProximityPrompt). A ação em si roda no cliente (ver Client.Interface.HUD).
-- • Porta da Oficina (Map.HUB.Oficina.Entrada): tecla E abre a oficina física.
-- • Porta da Loja (Map.HUB.Loja.Entrada): tecla E abre a loja.
-- • Portões das zonas (Parts com a tag "PortaoZona", atributo ZonaId): E = liberar a zona (paga o custo).

local Interacoes = {}

local function prompt(pai: Instance, nome: string, objeto: string, acao: string)
	local p = Instance.new("ProximityPrompt")
	p.Name = nome
	p.ObjectText = objeto
	p.ActionText = acao
	p.KeyboardKeyCode = Enum.KeyCode.E
	p.GamepadKeyCode = Enum.KeyCode.ButtonX
	p.HoldDuration = 0
	p.MaxActivationDistance = 14
	p.RequiresLineOfSight = false
	p.Parent = pai
	return p
end

-- cria o prompt na porta (Map.HUB.<predio>.Entrada) quando o mapa carregar
local function porta(predio: string, nome: string, objeto: string, acao: string)
	task.spawn(function()
		local mapa = workspace:WaitForChild("Map", 30)
		local hub = mapa and mapa:WaitForChild("HUB", 30)
		local modelo = hub and hub:WaitForChild(predio, 30)
		local entrada = modelo and modelo:WaitForChild("Entrada", 30)
		if not entrada then
			warn("[Interacoes] Map.HUB." .. predio .. ".Entrada não encontrada; tecla E desativada.")
			return
		end
		prompt(entrada, nome, objeto, acao)
	end)
end

-- Posições dos destinos da linha-guia publicadas em ReplicatedStorage (o mapa usa streaming:
-- longe deles o cliente não tem as peças, então a linha não acharia o destino).
local function publicarDestinos()
	task.spawn(function()
		local RS = game:GetService("ReplicatedStorage")
		local CS = game:GetService("CollectionService")
		local mapa = workspace:WaitForChild("Map", 30)
		if not mapa then
			return
		end
		local function centro(inst: Instance?): Vector3?
			if not inst then
				return nil
			end
			if inst:IsA("BasePart") then
				return inst.Position
			elseif inst:IsA("Model") then
				return (inst :: Model):GetBoundingBox().Position
			end
			return nil
		end
		local hub = mapa:WaitForChild("HUB", 30)
		RS:SetAttribute("DestinoCorredor", centro(mapa:WaitForChild("Corredor_Z1", 30)))
		-- porta: ponto do lado de FORA, 5 studs à frente, na altura do chão (não no telhado)
		local function frenteDaPorta(predio: string): Vector3?
			local m = hub and hub:WaitForChild(predio, 30)
			local e = m and m:WaitForChild("Entrada", 30) :: BasePart?
			if not e then
				return nil
			end
			local frente = Vector3.new(e.CFrame.LookVector.X, 0, e.CFrame.LookVector.Z).Unit
			local p = e.Position + frente * 5
			return Vector3.new(p.X, e.Position.Y - e.Size.Y / 2, p.Z)
		end
		RS:SetAttribute("DestinoOficina", frenteDaPorta("Oficina"))
		RS:SetAttribute("DestinoLoja", frenteDaPorta("Loja"))
		-- centro de cada zona (DestinoZona = Zona1, compatível) e de cada portão
		for _, v in CS:GetTagged("ZonaColeta") do
			if v:IsA("BasePart") then
				local id = (v:GetAttribute("ZonaId") :: string?) or v.Name
				RS:SetAttribute("DestinoZona_" .. id, Vector3.new(v.Position.X, 0, v.Position.Z))
				if id == "Zona1" then
					RS:SetAttribute("DestinoZona", v.Position)
				end
			end
		end
		for _, b in CS:GetTagged("PortaoZona") do
			if b:IsA("BasePart") then
				RS:SetAttribute("DestinoPortao_" .. tostring(b:GetAttribute("ZonaId")), Vector3.new(b.Position.X, 0, b.Position.Z))
			end
		end
	end)
end

-- portões das zonas: E na barreira = liberar (o servidor cobra; o cliente abre a passagem localmente)
local function portoes()
	local CS = game:GetService("CollectionService")
	local Dados = require(script.Parent.Dados)
	local function ligar(b: Instance)
		if not b:IsA("BasePart") or b:FindFirstChild("PromptPortao") then
			return
		end
		local zonaId = b:GetAttribute("ZonaId") :: string?
		local pr = prompt(b, "PromptPortao", "Zona", "Liberar")
		pr.MaxActivationDistance = 16
		pr.HoldDuration = 0.4
		pr.Triggered:Connect(function(j: Player)
			local perfil = Dados.obter(j)
			if not perfil or not zonaId then
				return
			end
			local ok, msg = Dados.Acoes.LiberarZona(j, perfil, zonaId)
			if not ok then
				Dados.notificar(j, "Evento", { Icone = "🔒", Titulo = msg, Duracao = 3 })
			end
		end)
	end
	for _, b in CS:GetTagged("PortaoZona") do
		ligar(b)
	end
	CS:GetInstanceAddedSignal("PortaoZona"):Connect(ligar)
end

function Interacoes.iniciar()
	publicarDestinos()
	porta("Oficina", "PromptOficina", "Oficina", "Entrar")
	porta("Loja", "PromptLoja", "Loja", "Abrir")
	portoes()
end

return Interacoes
