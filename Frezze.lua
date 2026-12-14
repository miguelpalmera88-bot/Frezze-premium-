local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local lp = Players.LocalPlayer
local parentGui = (lp and (lp:FindFirstChildOfClass("PlayerGui") or lp:WaitForChild("PlayerGui", 5))) or game:GetService("CoreGui")

pcall(function()
	if parentGui:FindFirstChild("GatitoNpcExpanderGui") then
		parentGui.GatitoNpcExpanderGui:Destroy()
	end
end)

local CONFIG = {
	MaxRangeStuds = 100,
	HitboxSizeValue = 14,
	MinHitboxSize = 4,
	MaxHitboxSize = 60,
	StepHitboxSize = 2,
	HitboxTransparency = 0.65,
	HitboxColor = Color3.fromRGB(255, 60, 60),
	ScanInterval = 0.25,
	FreezeNpcs = true,
}

local ESTADO = {
	Minimizado = false,
	ListaAberta = false,
	NpcSelecionadoNome = nil,
	UltimoScan = 0,
	HitboxesModificadas = {},
	NpcsCongelados = {},
}

local sg = Instance.new("ScreenGui")
sg.Name = "GatitoNpcExpanderGui"
sg.ResetOnSpawn = false
sg.DisplayOrder = 999999
sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
sg.Parent = parentGui

local circleImageId = "rbxassetid://15427646624"

local function getLocalRoot()
	local char = lp and lp.Character
	if not char then
		return nil
	end
	return char:FindFirstChild("HumanoidRootPart") or char:FindFirstChild("Torso") or char:FindFirstChild("UpperTorso")
end

local function isPlayerCharacter(model)
	if not model or not model:IsA("Model") then
		return false
	end
	return Players:GetPlayerFromCharacter(model) ~= nil
end

local function getNpcRoot(model)
	if not model or not model:IsA("Model") then
		return nil
	end
	return model:FindFirstChild("HumanoidRootPart")
		or model:FindFirstChild("Torso")
		or model:FindFirstChild("UpperTorso")
		or model.PrimaryPart
end

local function obterNpcsNoAlcance()
	local myRoot = getLocalRoot()
	if not myRoot then
		return {}
	end

	local encontrados = {}
	local vistos = {}

	for _, desc in ipairs(Workspace:GetDescendants()) do
		if desc:IsA("Humanoid") and desc.Health > 0 then
			local model = desc.Parent
			if model and model:IsA("Model") and not vistos[model] and not isPlayerCharacter(model) then
				vistos[model] = true
				local npcRoot = getNpcRoot(model)
				if npcRoot and npcRoot:IsA("BasePart") then
					local dist = (myRoot.Position - npcRoot.Position).Magnitude
					if dist <= CONFIG.MaxRangeStuds then
						table.insert(encontrados, {
							Model = model,
							Name = model.Name,
							Humanoid = desc,
							Root = npcRoot,
							Distance = dist,
						})
					end
				end
			end
		end
	end

	return encontrados
end

local function obterNomesUnicosNoAlcance()
	local lista = obterNpcsNoAlcance()
	local grupos = {}
	local ordem = {}

	for _, info in ipairs(lista) do
		local nome = info.Name
		if not grupos[nome] then
			grupos[nome] = {
				Name = nome,
				Count = 0,
				MinDist = info.Distance,
			}
			table.insert(ordem, grupos[nome])
		end
		grupos[nome].Count = grupos[nome].Count + 1
		if info.Distance < grupos[nome].MinDist then
			grupos[nome].MinDist = info.Distance
		end
	end

	table.sort(ordem, function(a, b)
		return a.MinDist < b.MinDist
	end)

	return ordem
end
local function descongelarNpcModelo(model)
	local registro = ESTADO.NpcsCongelados[model]
	if registro and model and model.Parent then
		for part, anchoredOrig in pairs(registro.Partes) do
			if part and part.Parent then
				pcall(function()
					part.Anchored = anchoredOrig
				end)
			end
		end

		local hum = model:FindFirstChildOfClass("Humanoid")
		if hum then
			pcall(function()
				if registro.WalkSpeed ~= nil then
					hum.WalkSpeed = registro.WalkSpeed
				end
				if registro.JumpPower ~= nil then
					hum.JumpPower = registro.JumpPower
				end
				if registro.JumpHeight ~= nil then
					hum.JumpHeight = registro.JumpHeight
				end
			end)
		end
	end
	ESTADO.NpcsCongelados[model] = nil
end

local function descongelarTodosNpcs()
	for model, _ in pairs(ESTADO.NpcsCongelados) do
		descongelarNpcModelo(model)
	end
	ESTADO.NpcsCongelados = {}
end

local function congelarNpcModelo(model, hum)
	if not model or not model.Parent then
		return
	end

	if not ESTADO.NpcsCongelados[model] then
		local registro = {
			Partes = {},
			WalkSpeed = hum and hum.WalkSpeed or nil,
			JumpPower = hum and hum.JumpPower or nil,
			JumpHeight = hum and hum.JumpHeight or nil,
		}
		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("BasePart") then
				registro.Partes[desc] = desc.Anchored
			end
		end
		ESTADO.NpcsCongelados[model] = registro
	end

	local registroAtual = ESTADO.NpcsCongelados[model]
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			if registroAtual.Partes[desc] == nil then
				registroAtual.Partes[desc] = desc.Anchored
			end
			pcall(function()
				desc.AssemblyLinearVelocity = Vector3.zero
				desc.AssemblyAngularVelocity = Vector3.zero
				desc.Anchored = true
			end)
		end
	end

	if hum then
		pcall(function()
			hum.WalkSpeed = 0
			hum.JumpPower = 0
			hum.JumpHeight = 0
		end)
	end
end

local function restaurarHitboxParte(part)
	local orig = ESTADO.HitboxesModificadas[part]
	if orig and part and part.Parent then
		pcall(function()
			part.Size = orig.Size
			part.Transparency = orig.Transparency
			part.CanCollide = orig.CanCollide
			part.Material = orig.Material
			part.Color = orig.Color
		end)
	end
	ESTADO.HitboxesModificadas[part] = nil
end

local function restaurarTodasHitboxes()
	for part, _ in pairs(ESTADO.HitboxesModificadas) do
		restaurarHitboxParte(part)
	end
	ESTADO.HitboxesModificadas = {}
end

local function expandirHitboxParte(part)
	if not part or not part:IsA("BasePart") or not part.Parent then
		return
	end

	if not ESTADO.HitboxesModificadas[part] then
		ESTADO.HitboxesModificadas[part] = {
			Size = part.Size,
			Transparency = part.Transparency,
			CanCollide = part.CanCollide,
			Material = part.Material,
			Color = part.Color,
		}
	end

	local sz = CONFIG.HitboxSizeValue
	pcall(function()
		part.Size = Vector3.new(sz, sz, sz)
		part.Transparency = CONFIG.HitboxTransparency
		part.CanCollide = false
		part.Material = Enum.Material.Neon
		part.Color = CONFIG.HitboxColor
	end)
end

local function atualizarNpcsSelecionados()
	if not ESTADO.NpcSelecionadoNome then
		restaurarTodasHitboxes()
		descongelarTodosNpcs()
		return 0
	end

	local npcsNoAlcance = obterNpcsNoAlcance()
	local partesAtivas = {}
	local modelosAtivos = {}
	local totalAfetados = 0

	for _, info in ipairs(npcsNoAlcance) do
		if info.Name == ESTADO.NpcSelecionadoNome then
			local root = info.Root
			local model = info.Model
			if root and root.Parent then
				partesAtivas[root] = true
				expandirHitboxParte(root)
				totalAfetados = totalAfetados + 1
			end
			if model and model.Parent then
				modelosAtivos[model] = true
				if CONFIG.FreezeNpcs then
					congelarNpcModelo(model, info.Humanoid)
				else
					descongelarNpcModelo(model)
				end
			end
		end
	end

	for part, _ in pairs(ESTADO.HitboxesModificadas) do
		if not partesAtivas[part] or not part.Parent then
			restaurarHitboxParte(part)
		end
	end

	for model, _ in pairs(ESTADO.NpcsCongelados) do
		if not modelosAtivos[model] or not model.Parent then
			descongelarNpcModelo(model)
		end
	end

	return totalAfetados
end

local gradients = {}
local function registrarGrad(g)
	table.insert(gradients, g)
end

local function criarBordaAnimada(instancia, espessura)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = espessura or 2.5
	stroke.Color = Color3.new(1, 1, 1)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = instancia

	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.25, Color3.fromRGB(15, 15, 15)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.75, Color3.fromRGB(15, 15, 15)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
	})
	grad.Parent = stroke
	registrarGrad(grad)
	return stroke, grad
end

local toggleBtn = Instance.new("ImageButton")
toggleBtn.Name = "GatitoNpcToggle"
toggleBtn.Size = UDim2.fromOffset(52, 52)
toggleBtn.Position = UDim2.fromOffset(18, 120)
toggleBtn.BackgroundColor3 = Color3.fromRGB(20, 20, 20)
toggleBtn.BorderSizePixel = 0
toggleBtn.Image = circleImageId
toggleBtn.ScaleType = Enum.ScaleType.Crop
toggleBtn.Active = true
toggleBtn.Draggable = true
toggleBtn.Visible = false
toggleBtn.ZIndex = 120
toggleBtn.Parent = sg

local toggleCorner = Instance.new("UICorner")
toggleCorner.CornerRadius = UDim.new(1, 0)
toggleCorner.Parent = toggleBtn
criarBordaAnimada(toggleBtn, 3)

local mainFrame = Instance.new("Frame")
mainFrame.Name = "GatitoNpcFrame"
mainFrame.Size = UDim2.fromOffset(336, 148)
mainFrame.Position = UDim2.fromOffset(195, 65)
mainFrame.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
mainFrame.BorderSizePixel = 0
mainFrame.Active = true
mainFrame.Draggable = true
mainFrame.ZIndex = 100
mainFrame.Parent = sg
criarBordaAnimada(mainFrame, 3)

local function criarCelula(xScale, yScale, wScale, hScale, texto, corFundo, corTexto, tamanhoTexto)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(wScale, 0, hScale, 0)
	btn.Position = UDim2.new(xScale, 0, yScale, 0)
	btn.BackgroundColor3 = corFundo
	btn.BorderColor3 = Color3.fromRGB(20, 20, 20)
	btn.BorderSizePixel = 1
	btn.Text = texto
	btn.TextColor3 = corTexto or Color3.new(1, 1, 1)
	btn.Font = Enum.Font.SourceSansBold
	btn.TextSize = tamanhoTexto or 18
	btn.ZIndex = 102
	btn.Parent = mainFrame
	criarBordaAnimada(btn, 1.5)
	return btn
end

local btnFechar = criarCelula(0, 0, 0.18, 0.25, "X", Color3.fromRGB(255, 0, 0), Color3.fromRGB(15, 15, 15), 22)
local btnMin = criarCelula(0.18, 0, 0.18, 0.25, "-", Color3.fromRGB(245, 145, 225), Color3.fromRGB(15, 15, 15), 24)
local barraTitulo = criarCelula(0.36, 0, 0.64, 0.25, "GATITO NPC (100 STUDS)", Color3.fromRGB(10, 10, 10), Color3.fromRGB(255, 255, 255), 16)

local btnEscolherNpc = criarCelula(0, 0.25, 0.76, 0.25, "NPC: NENHUM (100 studs)", Color3.fromRGB(32, 32, 42), Color3.fromRGB(255, 255, 255), 15)
local btnLimparNpc = criarCelula(0.76, 0.25, 0.24, 0.25, "OFF", Color3.fromRGB(165, 35, 35), Color3.fromRGB(255, 255, 255), 16)

local btnMenosSize = criarCelula(0, 0.50, 0.24, 0.25, "-", Color3.fromRGB(130, 240, 255), Color3.fromRGB(15, 15, 15), 24)
local lblHitboxSize = criarCelula(0.24, 0.50, 0.52, 0.25, "HITBOX: " .. tostring(CONFIG.HitboxSizeValue), Color3.fromRGB(255, 115, 0), Color3.fromRGB(15, 15, 15), 18)
lblHitboxSize.AutoButtonColor = false
local btnMaisSize = criarCelula(0.76, 0.50, 0.24, 0.25, "+", Color3.fromRGB(105, 130, 255), Color3.fromRGB(15, 15, 15), 24)

local btnFreezeNpc = criarCelula(0, 0.75, 1, 0.25, "FREEZE NPC: ON", Color3.fromRGB(45, 145, 220), Color3.fromRGB(15, 15, 15), 17)

local npcListFrame = Instance.new("ScrollingFrame")
npcListFrame.Name = "NpcListFrame"
npcListFrame.Size = UDim2.fromOffset(336, 150)
npcListFrame.Position = UDim2.new(0, 0, 1, 6)
npcListFrame.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
npcListFrame.BorderSizePixel = 0
npcListFrame.ScrollBarThickness = 5
npcListFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
npcListFrame.Visible = false
npcListFrame.ZIndex = 130
npcListFrame.Parent = mainFrame
criarBordaAnimada(npcListFrame, 2.5)
local function atualizarDisplaySize()
	lblHitboxSize.Text = "HITBOX: " .. tostring(CONFIG.HitboxSizeValue)
end

local function atualizarDisplayFreeze()
	btnFreezeNpc.Text = CONFIG.FreezeNpcs and "FREEZE NPC: ON" or "FREEZE NPC: OFF"
	btnFreezeNpc.BackgroundColor3 = CONFIG.FreezeNpcs and Color3.fromRGB(45, 145, 220) or Color3.fromRGB(45, 45, 55)
	btnFreezeNpc.TextColor3 = CONFIG.FreezeNpcs and Color3.fromRGB(15, 15, 15) or Color3.fromRGB(235, 235, 235)
end

local function atualizarBotaoNpc(qtdAfetados)
	if ESTADO.NpcSelecionadoNome then
		local qtdTxt = qtdAfetados and (" [" .. tostring(qtdAfetados) .. "]") or ""
		btnEscolherNpc.Text = "NPC: " .. ESTADO.NpcSelecionadoNome .. qtdTxt
		btnEscolherNpc.BackgroundColor3 = Color3.fromRGB(32, 110, 58)
	else
		btnEscolherNpc.Text = "NPC: NENHUM (100 studs)"
		btnEscolherNpc.BackgroundColor3 = Color3.fromRGB(32, 32, 42)
	end
end

local function reconstruirListaNpcs()
	for _, child in ipairs(npcListFrame:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end

	local gruposUnicos = obterNomesUnicosNoAlcance()
	local y = 6

	local btnRefresh = Instance.new("TextButton")
	btnRefresh.Size = UDim2.new(1, -14, 0, 26)
	btnRefresh.Position = UDim2.fromOffset(6, y)
	btnRefresh.BackgroundColor3 = Color3.fromRGB(45, 45, 65)
	btnRefresh.BorderSizePixel = 0
	btnRefresh.TextColor3 = Color3.new(1, 1, 1)
	btnRefresh.Font = Enum.Font.SourceSansBold
	btnRefresh.TextSize = 14
	btnRefresh.Text = "ATUALIZAR LISTA (<= 100 STUDS)"
	btnRefresh.ZIndex = 132
	btnRefresh.Parent = npcListFrame
	btnRefresh.MouseButton1Click:Connect(function()
		reconstruirListaNpcs()
	end)
	y = y + 32

	if #gruposUnicos == 0 then
		local vazio = Instance.new("TextLabel")
		vazio.Size = UDim2.new(1, -14, 0, 32)
		vazio.Position = UDim2.fromOffset(6, y)
		vazio.BackgroundTransparency = 1
		vazio.TextColor3 = Color3.fromRGB(200, 200, 200)
		vazio.Font = Enum.Font.SourceSansBold
		vazio.TextSize = 14
		vazio.Text = "Nenhum NPC encontrado dentro de 100 studs"
		vazio.ZIndex = 132
		vazio.Parent = npcListFrame
		y = y + 36
	else
		for _, grupo in ipairs(gruposUnicos) do
			local itemBtn = Instance.new("TextButton")
			itemBtn.Size = UDim2.new(1, -14, 0, 28)
			itemBtn.Position = UDim2.fromOffset(6, y)
			local selecionado = (ESTADO.NpcSelecionadoNome == grupo.Name)
			itemBtn.BackgroundColor3 = selecionado and Color3.fromRGB(32, 110, 58) or Color3.fromRGB(28, 28, 36)
			itemBtn.BorderSizePixel = 0
			itemBtn.TextColor3 = Color3.new(1, 1, 1)
			itemBtn.Font = Enum.Font.SourceSansBold
			itemBtn.TextSize = 14
			itemBtn.TextXAlignment = Enum.TextXAlignment.Left
			itemBtn.Text = string.format("  %s  (%dx | %.0f studs)", grupo.Name, grupo.Count, grupo.MinDist)
			itemBtn.ZIndex = 132
			itemBtn.Parent = npcListFrame

			itemBtn.MouseButton1Click:Connect(function()
				ESTADO.NpcSelecionadoNome = grupo.Name
				ESTADO.ListaAberta = false
				npcListFrame.Visible = false
				local afetados = atualizarNpcsSelecionados()
				atualizarBotaoNpc(afetados)
			end)

			y = y + 32
		end
	end

	npcListFrame.CanvasPosition = Vector2.zero
	npcListFrame.CanvasSize = UDim2.fromOffset(0, y + 6)
end

btnEscolherNpc.MouseButton1Click:Connect(function()
	ESTADO.ListaAberta = not ESTADO.ListaAberta
	npcListFrame.Visible = ESTADO.ListaAberta
	if ESTADO.ListaAberta then
		reconstruirListaNpcs()
	end
end)

btnLimparNpc.MouseButton1Click:Connect(function()
	ESTADO.NpcSelecionadoNome = nil
	ESTADO.ListaAberta = false
	npcListFrame.Visible = false
	restaurarTodasHitboxes()
	descongelarTodosNpcs()
	atualizarBotaoNpc(0)
end)

btnFreezeNpc.MouseButton1Click:Connect(function()
	CONFIG.FreezeNpcs = not CONFIG.FreezeNpcs
	atualizarDisplayFreeze()
	if not CONFIG.FreezeNpcs then
		descongelarTodosNpcs()
	elseif ESTADO.NpcSelecionadoNome then
		local qtd = atualizarNpcsSelecionados()
		atualizarBotaoNpc(qtd)
	end
end)

btnMaisSize.MouseButton1Click:Connect(function()
	CONFIG.HitboxSizeValue = math.clamp(CONFIG.HitboxSizeValue + CONFIG.StepHitboxSize, CONFIG.MinHitboxSize, CONFIG.MaxHitboxSize)
	atualizarDisplaySize()
	if ESTADO.NpcSelecionadoNome then
		local qtd = atualizarNpcsSelecionados()
		atualizarBotaoNpc(qtd)
	end
end)

btnMenosSize.MouseButton1Click:Connect(function()
	CONFIG.HitboxSizeValue = math.clamp(CONFIG.HitboxSizeValue - CONFIG.StepHitboxSize, CONFIG.MinHitboxSize, CONFIG.MaxHitboxSize)
	atualizarDisplaySize()
	if ESTADO.NpcSelecionadoNome then
		local qtd = atualizarNpcsSelecionados()
		atualizarBotaoNpc(qtd)
	end
end)

local function setMinimizado(estado)
	ESTADO.Minimizado = estado
	local visivel = not ESTADO.Minimizado

	btnEscolherNpc.Visible = visivel
	btnLimparNpc.Visible = visivel
	btnMenosSize.Visible = visivel
	lblHitboxSize.Visible = visivel
	btnMaisSize.Visible = visivel
	btnFreezeNpc.Visible = visivel

	if ESTADO.Minimizado then
		ESTADO.ListaAberta = false
		npcListFrame.Visible = false
		btnFechar.Position = UDim2.new(0, 0, 0, 0)
		btnFechar.Size = UDim2.new(0.18, 0, 1, 0)
		btnMin.Position = UDim2.new(0.18, 0, 0, 0)
		btnMin.Size = UDim2.new(0.18, 0, 1, 0)
		barraTitulo.Position = UDim2.new(0.36, 0, 0, 0)
		barraTitulo.Size = UDim2.new(0.64, 0, 1, 0)
		btnMin.Text = "+"
		mainFrame.Size = UDim2.fromOffset(336, 38)
	else
		btnFechar.Position = UDim2.new(0, 0, 0, 0)
		btnFechar.Size = UDim2.new(0.18, 0, 0.25, 0)
		btnMin.Position = UDim2.new(0.18, 0, 0, 0)
		btnMin.Size = UDim2.new(0.18, 0, 0.25, 0)
		barraTitulo.Position = UDim2.new(0.36, 0, 0, 0)
		barraTitulo.Size = UDim2.new(0.64, 0, 0.25, 0)
		btnMin.Text = "-"
		mainFrame.Size = UDim2.fromOffset(336, 148)
	end
end

btnMin.MouseButton1Click:Connect(function()
	setMinimizado(not ESTADO.Minimizado)
end)

btnFechar.MouseButton1Click:Connect(function()
	mainFrame.Visible = false
	toggleBtn.Visible = true
end)

toggleBtn.MouseButton1Click:Connect(function()
	mainFrame.Visible = true
	toggleBtn.Visible = false
end)

local dragging = false
local dragInput = nil
local dragStart = Vector2.zero
local startPos = UDim2.new()

barraTitulo.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		dragging = true
		dragStart = input.Position
		startPos = mainFrame.Position
		input.Changed:Connect(function()
			if input.UserInputState == Enum.UserInputState.End then
				dragging = false
			end
		end)
	end
end)

barraTitulo.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
		dragInput = input
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if dragging and input == dragInput then
		local delta = input.Position - dragStart
		mainFrame.Position = UDim2.new(
			startPos.X.Scale,
			startPos.X.Offset + delta.X,
			startPos.Y.Scale,
			startPos.Y.Offset + delta.Y
		)
	end
end)

local anguloBorda = 0

RunService.Heartbeat:Connect(function(dt)
	anguloBorda = (anguloBorda + (dt * 180)) % 360
	for _, g in ipairs(gradients) do
		if g and g.Parent then
			g.Rotation = anguloBorda
		end
	end

	local agora = os.clock()
	if (agora - ESTADO.UltimoScan) >= CONFIG.ScanInterval then
		ESTADO.UltimoScan = agora
		if ESTADO.NpcSelecionadoNome then
			local qtd = atualizarNpcsSelecionados()
			atualizarBotaoNpc(qtd)
		end
	end
end)

atualizarDisplaySize()
atualizarDisplayFreeze()
atualizarBotaoNpc(0)
