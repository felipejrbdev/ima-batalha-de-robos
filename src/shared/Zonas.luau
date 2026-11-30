--!strict
-- Detecta se uma posição está dentro de uma zona de coleta.
-- Zonas são Parts invisíveis com a tag "ZonaColeta" (ex.: Map.Zona1_FerroVelho.AreaColeta.Volume_Zona1).

local CollectionService = game:GetService("CollectionService")

local Zonas = {}

Zonas.TAG = "ZonaColeta"

function Zonas.pontoDentro(volume: BasePart, pos: Vector3): boolean
	local p = volume.CFrame:PointToObjectSpace(pos)
	local h = volume.Size / 2
	local raio = volume:GetAttribute("RaioArea") :: number?
	if raio then -- volume circular (ex.: HUB)
		return Vector2.new(p.X, p.Z).Magnitude <= raio and math.abs(p.Y) <= h.Y
	end
	return math.abs(p.X) <= h.X and math.abs(p.Y) <= h.Y and math.abs(p.Z) <= h.Z
end

function Zonas.zonaEm(pos: Vector3): BasePart?
	for _, volume in CollectionService:GetTagged(Zonas.TAG) do
		if volume:IsA("BasePart") and Zonas.pontoDentro(volume, pos) then
			return volume
		end
	end
	return nil
end

-- Áreas nomeadas (HUB, zonas): volumes com a tag "AreaNomeada" e atributos AreaId, Nome, Numero.
Zonas.TAG_AREA = "AreaNomeada"

function Zonas.areaEm(pos: Vector3): BasePart?
	for _, volume in CollectionService:GetTagged(Zonas.TAG_AREA) do
		if volume:IsA("BasePart") and Zonas.pontoDentro(volume, pos) then
			return volume
		end
	end
	return nil
end

return Zonas
