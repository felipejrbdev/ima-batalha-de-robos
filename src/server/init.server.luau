--!strict
-- Ponto de entrada do servidor. Cada sistema fica num módulo filho deste script.

require(script.Remotos) -- cria ReplicatedStorage.Remotos antes de tudo
require(script.Dados).iniciar()
require(script.Sucatas).iniciar()
require(script.Coleta).iniciar()
require(script.Mochila).iniciar()
require(script.Areas).iniciar()
require(script.Interacoes).iniciar()
require(script.Batalha).iniciar()
require(script.Missoes).iniciar()
require(script.Robos).iniciar()
require(script.LojaRobux).iniciar()
require(script.Matchmaking).iniciar()
require(script.Arena).iniciar()
