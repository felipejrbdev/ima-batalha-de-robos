--!strict
-- As sucatas pequenas ficam paradas NO CHÃO, só girando devagar em volta do próprio centro.
-- Só visual, no cliente (o servidor não mexe nelas depois do surgimento).
-- Guarda a posição ORIGINAL de cada sucata (tabela forte, limpa quando a sucata some): assim ela nunca
-- "sobe" aos poucos. Sucata sendo puxada (atributo Puxada) é largada para a animação do voo.

local RunService = game:GetService("RunService")

local VELOCIDADE = 0.7 -- rad/s
local DISTANCIA = 110 -- só anima as que estão perto da câmera

local pasta = workspace:WaitForChild("Sucatas")

type Info = { Pivo: CFrame, Centro: Vector3, Fase: number }
local info: { [Model]: Info } = {}

local function registrar(m: Instance)
	if not m:IsA("Model") or info[m] then
		return
	end
	local pivo = m:GetPivot()
	local cf = m:GetBoundingBox()
	info[m] = { Pivo = pivo, Centro = cf.Position, Fase = math.random() * math.pi * 2 }
	m.AncestryChanged:Connect(function()
		if not m:IsDescendantOf(pasta) then
			info[m] = nil
		end
	end)
end

for _, m in pasta:GetChildren() do
	registrar(m)
end
pasta.ChildAdded:Connect(function(m)
	-- espera as peças da sucata chegarem antes de medir o centro
	task.defer(registrar, m)
end)
pasta.ChildRemoved:Connect(function(m)
	info[m :: Model] = nil
end)

RunService.RenderStepped:Connect(function()
	local t = os.clock()
	local cam = workspace.CurrentCamera.CFrame.Position
	for m, i in info do
		if m:GetAttribute("Puxada") then
			info[m] = nil -- daqui em diante quem mexe é a animação do voo
			continue
		end
		if (i.Centro - cam).Magnitude > DISTANCIA then
			continue
		end
		-- gira em volta do eixo vertical que passa pelo centro da sucata (sem sair do lugar)
		local ang = (t * VELOCIDADE + i.Fase) % (math.pi * 2)
		m:PivotTo(CFrame.new(i.Centro) * CFrame.Angles(0, ang, 0) * CFrame.new(-i.Centro) * i.Pivo)
	end
end)
