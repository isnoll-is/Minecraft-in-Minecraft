-- LUA FUNDA: BOSQUE v2 (GPU, teclado e mouse do Tom's Peripherals)
local gpu = peripheral.find("tm_gpu")
assert(gpu, "GPU nao encontrada")
local teclado = peripheral.find("tm_keyboard")
if teclado then teclado.setFireNativeEvents(true) end
gpu.refreshSize()
gpu.setSize(64)
sleep(0)

local PIXEL = 4             -- resolucao parado
local PIXEL_MOVENDO = 5     -- igual ao PIXEL = nunca baixa
local SENSIBILIDADE = 0.012 -- velocidade do mouse
local N, ALT, META = 32, 18, 10

local GRAMA, TERRA, PEDRA, TRONCO, FOLHA, CRISTAL, TABUA = 1, 2, 3, 4, 5, 6, 7
local BANCADA, GRAVETO = 8, 9
local PICARETA, MACHADO, PA, LAJE, ESCADA, CERCA, PORTA, DEGRAUS, BAU =
  10, 11, 12, 13, 14, 15, 16, 17, 18
local nomes = {"Grama", "Terra", "Pedra", "Tronco", "Folha", "Cristal", "Tabua", "Bancada", "Graveto",
  "Picareta", "Machado", "Pa", "Laje", "Escada", "Cerca", "Porta", "Escada de mao", "Bau"}
local cor = {
  {86, 172, 70}, {140, 98, 62}, {125, 125, 135}, {104, 74, 44},
  {48, 128, 62}, {80, 225, 235}, {200, 160, 95},
  {170, 112, 62}, {150, 110, 60},
  {0, 0, 0}, {0, 0, 0}, {0, 0, 0}, {200, 160, 95}, {200, 160, 95},
  {180, 135, 80}, {165, 115, 65}, {150, 110, 60}, {175, 120, 50},
}

local mundo = {}
local function chave(x, y, z) return x + z * N + y * N * N end
local function fora(x, z) return x < 0 or x >= N or z < 0 or z >= N end

local function altura(x, z)
  return 6 + math.floor(1.6 * math.sin(x / 4) + 1.4 * math.cos(z / 5) + 0.5)
end

for x = 0, N - 1 do
  for z = 0, N - 1 do
    local topo = altura(x, z)
    for y = 0, topo do
      local b = TERRA
      if y == topo then b = GRAMA end
      if y < topo - 2 then
        b = PEDRA
        if math.random() < 0.05 then b = CRISTAL end
      end
      mundo[chave(x, y, z)] = b
    end
  end
end

-- arvores
for x = 3, N - 4, 5 do
  for z = 3, N - 4, 5 do
    local ax, az = x + math.random(-1, 1), z + math.random(-1, 1)
    local longe = math.abs(ax - N / 2) > 3 or math.abs(az - N / 2) > 3
    if longe and math.random() < 0.6 then
      local base = altura(ax, az)
      for dx = -2, 2 do
        for dz = -2, 2 do
          for dy = 3, 5 do
            local raio_copa = dy == 5 and 1 or 2
            if math.abs(dx) + math.abs(dz) <= raio_copa then
              mundo[chave(ax + dx, base + dy, az + dz)] = FOLHA
            end
          end
        end
      end
      for dy = 1, 4 do mundo[chave(ax, base + dy, az)] = TRONCO end
    end
  end
end

local function ver(x, y, z)
  if y < 0 then return PEDRA end
  if fora(x, z) or y >= ALT then return nil end
  return mundo[chave(x, y, z)]
end

local function solido(x, y, z)
  return fora(x, z) or ver(x, y, z) ~= nil
end

-- texturas 16x16, calculadas uma vez so (uma por face)
local function argb(r, g, b)
  r, g, b = math.min(255, r), math.min(255, g), math.min(255, b)
  -- numero com sinal, que a GPU entende sem estourar
  return -16777216 + math.floor(r) * 65536 + math.floor(g) * 256 + math.floor(b)
end

local function textura(tipo, face, brilho)
  local t = {}
  for v = 0, 15 do
    for u = 0, 15 do
      local c, k = cor[tipo], brilho * (0.88 + math.random() * 0.2)
      if tipo == GRAMA and face ~= "y" and v > 2 + math.random(0, 1) then
        c = cor[TERRA]
      end
      if tipo == TRONCO then
        if face == "y" then
          local anel = math.max(math.abs(u - 7.5), math.abs(v - 7.5))
          if math.floor(anel) % 3 == 0 then c = cor[TABUA] end
        elseif u % 4 == 0 then k = k * 0.7 end
      end
      if tipo == TABUA and (v % 4 == 0 or (u == (v < 8 and 4 or 11))) then k = k * 0.65 end
      if tipo == BANCADA then
        if face == "y" then
          if u % 5 == 0 or v % 5 == 0 then k = k * 0.55 end
        elseif v < 3 or u < 2 or u > 13 then k = k * 0.6
        elseif v == 9 then c = cor[TABUA] end
      end
      if tipo == PORTA and (u < 2 or u > 13 or v % 8 < 2) then k = k * 0.65 end
      if tipo == BAU and (v == 6 or u == 0 or u == 15 or v == 0 or v == 15) then k = k * 0.5 end
      if tipo == FOLHA and math.random() < 0.2 then k = k * 0.55 end
      if tipo == PEDRA and math.random() < 0.08 then k = k * 0.7 end
      if tipo == CRISTAL and (u + v) % 7 == 0 then k = k * 1.35 end
      t[v * 16 + u + 1] = argb(c[1] * k, c[2] * k, c[3] * k)
    end
  end
  return t
end

local tex = { x = {}, y = {}, z = {} }
for i = 1, BAU do
  tex.x[i] = textura(i, "x", 0.72)
  tex.y[i] = textura(i, "y", 1)
  tex.z[i] = textura(i, "z", 0.58)
end

local floor, abs, sin, cos = math.floor, math.abs, math.sin, math.cos

-- cada caixa: x1,y1,z1,x2,y2,z2. desenhadas olhando para +z e giradas depois
local function girar(c, d)
  local x1, y1, z1, x2, y2, z2 = table.unpack(c)
  for _ = 1, d do x1, z1, x2, z2 = z1, 1 - x2, z2, 1 - x1 end
  return { x1, y1, z1, x2, y2, z2 }
end

local modelos = {
  [LAJE] = { {0, 0, 0, 1, .5, 1} },
  [ESCADA] = { {0, 0, 0, 1, .5, 1}, {0, .5, .5, 1, 1, 1} },
  [PORTA] = { {0, 0, 0, 1, 1, .2} },
  [DEGRAUS] = { {0, 0, .88, .2, 1, 1}, {.8, 0, .88, 1, 1, 1},
                {0, .15, .9, 1, .3, 1}, {0, .65, .9, 1, .8, 1} },
  [BAU] = { {.06, 0, .06, .94, .88, .94} },
}
local prontos = {}
for id, m in pairs(modelos) do
  for estado = 0, 7 do
    local lista = {}
    for i, c in ipairs(m) do
      -- porta aberta gira um quarto de volta
      lista[i] = girar(c, (estado % 4 + (estado >= 4 and 1 or 0)) % 4)
    end
    prontos[id + 32 * estado] = lista
  end
end

local function caixas(b, x, y, z)
  if b % 32 ~= CERCA then return prontos[b] end
  local lista = { {.375, 0, .375, .625, 1, .625} }
  local lados = { {0, 1}, {1, 0}, {0, -1}, {-1, 0} }
  for d, p in ipairs(lados) do
    local nx, nz = x + p[1], z + p[2]
    if nx >= 0 and nx < N and nz >= 0 and nz < N then
      local v = mundo[chave(nx, y, nz)]
      if v and (v <= BANCADA or v == CERCA) then
        lista[#lista + 1] = girar({.44, .4, .625, .56, .55, 1}, d - 1)
        lista[#lista + 1] = girar({.44, .75, .625, .56, .9, 1}, d - 1)
      end
    end
  end
  return lista
end

-- onde o raio entra na caixa mais proxima do bloco
local function acerta(b, x, y, z, ox, oy, oz, dx, dy, dz)
  local melhor, face, sinal
  for _, c in ipairs(caixas(b, x, y, z)) do
    local ax, bx_ = (x + c[1] - ox) / dx, (x + c[4] - ox) / dx
    local ay, by_ = (y + c[2] - oy) / dy, (y + c[5] - oy) / dy
    local az, bz_ = (z + c[3] - oz) / dz, (z + c[6] - oz) / dz
    if ax > bx_ then ax, bx_ = bx_, ax end
    if ay > by_ then ay, by_ = by_, ay end
    if az > bz_ then az, bz_ = bz_, az end
    local entra, sai = math.max(ax, ay, az), math.min(bx_, by_, bz_)
    if entra <= sai and entra > 0 and (not melhor or entra < melhor) then
      melhor = entra
      if entra == ax then face, sinal = "x", dx > 0 and -1 or 1
      elseif entra == ay then face, sinal = "y", dy > 0 and -1 or 1
      else face, sinal = "z", dz > 0 and -1 or 1 end
    end
  end
  return melhor, face, sinal
end
local VELOCIDADE, GRAVIDADE, PULO, QUEDA_MAX = 3.5, 20, 7.1, 12
local OLHOS, ALTURA, MEIA = 1.62, 1.8, 0.3 -- proporcao do jogador

local px, py, pz = N / 2 + 0.5, ALT - 1, N / 2 + 0.5
local vy, chao = 0, false
local giro, olhar = 0, -0.3
local aviso = "Junte 10 cristais"
local sujo = true
-- inventario: 1 a 7 sao a barra, 8 a 28 a mochila
local VAGAS, PILHA = 28, 64
local RESULTADO = 38 -- vagas 29 a 37 sao a grade de criacao (3x3)
local grade = 2
local BAU1, BAU2 = 39, 59 -- vagas mostradas quando um bau esta aberto
local baus, bau = {}, nil
local vagas = {}
local escolhido = 1
local aberto, na_mao = false, nil
local versao = 0 -- muda quando a tela precisa ser toda redesenhada

local function mudou_hud() versao = versao + 1; sujo = true end

local function contar(item)
  local n = 0
  for i = 1, VAGAS do
    if vagas[i] and vagas[i].item == item then n = n + vagas[i].qtd end
  end
  return n
end

-- completa as pilhas existentes e depois usa vagas vazias
local function guardar(item, qtd)
  for passada = 1, 2 do
    for i = 1, VAGAS do
      local v = vagas[i]
      if qtd > 0 and ((passada == 1 and v and v.item == item) or (passada == 2 and not v)) then
        v = v or { item = item, qtd = 0 }
        local n = math.min(qtd, PILHA - v.qtd)
        v.qtd, qtd, vagas[i] = v.qtd + n, qtd - n, v
      end
    end
  end
  return qtd
end

local function gastar(i)
  vagas[i].qtd = vagas[i].qtd - 1
  if vagas[i].qtd == 0 then vagas[i] = nil end
  mudou_hud()
end

local function raio(ox, oy, oz, dx, dy, dz, alcance)
  if dx == 0 then dx = 1e-9 end
  if dy == 0 then dy = 1e-9 end
  if dz == 0 then dz = 1e-9 end
  local x, y, z = floor(ox), floor(oy), floor(oz)
  local sx, sy, sz = 1, 1, 1
  local ix, iy, iz = abs(1 / dx), abs(1 / dy), abs(1 / dz)
  local tx, ty, tz = (x + 1 - ox) * ix, (y + 1 - oy) * iy, (z + 1 - oz) * iz
  if dx < 0 then sx, tx = -1, (ox - x) * ix end
  if dy < 0 then sy, ty = -1, (oy - y) * iy end
  if dz < 0 then sz, tz = -1, (oz - z) * iz end
  local N2 = N * N
  while true do
    local ax, ay, az = x, y, z
    local t, lado
    if tx < ty and tx < tz then
      t, lado, x, tx = tx, "x", x + sx, tx + ix
    elseif ty < tz then
      t, lado, y, ty = ty, "y", y + sy, ty + iy
    else
      t, lado, z, tz = tz, "z", z + sz, tz + iz
    end
    if t > alcance then return nil end
    -- saiu do mundo: para de procurar (e ceu)
    if x < 0 or x >= N or z < 0 or z >= N or y >= ALT and dy > 0 then return nil end
    local b
    if y < 0 then b = PEDRA else b = mundo[x + z * N + y * N2] end
    if b then
      if b <= BANCADA then return b, lado, x, y, z, ax, ay, az, t end
      local th, face, sinal = acerta(b, x, y, z, ox, oy, oz, dx, dy, dz)
      if th and th <= alcance then
        local nx, ny, nz = x, y, z
        if face == "x" then nx = x + sinal elseif face == "y" then ny = y + sinal
        else nz = z + sinal end
        return b, face, x, y, z, nx, ny, nz, th
      end
    end
  end
end

local function frente()
  local c = cos(olhar)
  return sin(giro) * c, sin(olhar), cos(giro) * c
end

local function medidas()
  local w, h = gpu.getSize()
  local tam = math.min(floor(w / 7), 24)
  return tam, floor((w - tam * 7) / 2), h - tam
end

-- posicao na tela da vaga i
local function canto(i)
  local tam, x0, y0 = medidas()
  if i >= BAU1 then
    local k = i - BAU1
    return x0 + (k % 7) * tam + 1, y0 - tam * 6 - 10 + floor(k / 7) * tam, tam
  end
  if i > VAGAS then
    local topo = y0 - tam * 3 - 10 - tam * grade
    if i == RESULTADO then
      return x0 + 5 * tam + 1, topo + floor((grade - 1) * tam / 2), tam
    end
    local k = i - VAGAS - 1
    return x0 + (1 + k % 3) * tam + 1, topo + floor(k / 3) * tam, tam
  end
  local col, lin = (i - 1) % 7, floor((i - 1) / 7)
  if lin > 0 then y0 = y0 - tam * (4 - lin) - 6 end
  return x0 + col * tam + 1, y0, tam
end

local function visivel(i)
  if not aberto then return i <= 7 end
  if i <= VAGAS then return true end
  if bau then return i >= BAU1 end
  if i >= BAU1 then return false end
  if i == RESULTADO then return true end
  local k = i - VAGAS - 1
  return k % 3 < grade and floor(k / 3) < grade
end

local function vaga_em(x, y)
  for i = 1, BAU2 do
    if visivel(i) then
      local vx, vy_, tam = canto(i)
      if x >= vx and x < vx + tam and y >= vy_ and y < vy_ + tam then return i end
    end
  end
end

-- receitas: o formato importa, a posicao na grade nao
local receitas = {
  { "4", TABUA, 4 },       -- 1 tronco
  { "7/7", GRAVETO, 4 },   -- 2 tabuas em pe
  { "77/77", BANCADA, 1 }, -- 4 tabuas em quadrado
  { "777/.9./.9.", PICARETA, 1 },
  { "77/79/.9", MACHADO, 1 },
  { "7/9/9", PA, 1 },
  { "777", LAJE, 6 },
  { "7../77./777", ESCADA, 4 },
  { "797/797", CERCA, 3 },
  { "77/77/77", PORTA, 1 },
  { "9.9/999/9.9", DEGRAUS, 3 },
  { "777/7.7/777", BAU, 1 },
}

local function resultado()
  local x1, x2, y1, y2 = 9, -1, 9, -1
  for k = 0, 8 do
    if vagas[VAGAS + 1 + k] then
      local c, l = k % 3, floor(k / 3)
      x1, x2 = math.min(x1, c), math.max(x2, c)
      y1, y2 = math.min(y1, l), math.max(y2, l)
    end
  end
  local linhas = {}
  for l = y1, y2 do
    local texto = ""
    for c = x1, x2 do
      local v = vagas[VAGAS + 1 + l * 3 + c]
      texto = texto .. (v and v.item or ".")
    end
    linhas[#linhas + 1] = texto
  end
  local forma = table.concat(linhas, "/")
  for _, r in ipairs(receitas) do
    if r[1] == forma then return { item = r[2], qtd = r[3] } end
  end
end

local ceu = {}
for i = 0, 15 do ceu[i] = argb(150 - 6 * i, 200 - 5 * i, 255) end

local cache, chave_tela, camera = {}, "", ""

-- icones em uma grade de 16x16: {x, y, largura, altura}
local MADEIRA, METAL = argb(150, 110, 60), argb(215, 185, 130)
local icones = {
  [GRAVETO] = { {2,11,4,4}, {5,8,4,4}, {8,5,4,4}, {11,2,4,4} },
  [PICARETA] = { {7,3,3,13,cabo=true}, {2,2,12,3}, {1,4,3,3}, {13,4,3,3} },
  [MACHADO] = { {8,3,3,13,cabo=true}, {3,1,8,7} },
  [PA] = { {7,6,3,10,cabo=true}, {5,0,7,7} },
  [LAJE] = { {1,8,14,7} },
  [ESCADA] = { {1,8,14,7}, {8,1,7,7} },
  [CERCA] = { {2,2,3,13}, {11,2,3,13}, {0,5,16,2}, {0,10,16,2} },
  [PORTA] = { {4,0,9,16}, {10,8,2,2,cabo=true} },
  [DEGRAUS] = { {2,0,3,16}, {11,0,3,16}, {2,3,12,2}, {2,8,12,2}, {2,13,12,2} },
  [BAU] = { {1,3,14,12}, {1,7,14,1,cabo=true}, {7,6,2,4,cabo=true} },
}

local function icone(item, x, y, tam)
  local forma = icones[item]
  if not forma then
    gpu.filledRectangle(x + 4, y + 3, tam - 8, tam - 8, argb(table.unpack(cor[item])))
    if item == BANCADA then gpu.filledRectangle(x + 4, y + 3, tam - 8, 3, argb(90, 56, 30)) end
    return
  end
  local k = (tam - 6) / 16
  local ferramenta = item >= PICARETA and item <= PA
  local tinta = ferramenta and METAL or (item == GRAVETO and MADEIRA or argb(table.unpack(cor[item])))
  for _, r in ipairs(forma) do
    gpu.filledRectangle(x + 3 + floor(r[1] * k), y + 2 + floor(r[2] * k),
      math.max(1, floor(r[3] * k)), math.max(1, floor(r[4] * k)),
      r.cabo and (ferramenta and MADEIRA or argb(70, 45, 20)) or tinta)
  end
end

local function desenhar()
  local inicio = os.epoch("utc")
  local w, h = gpu.getSize()
  -- camera se mexendo: metade da resolucao (4x menos raios)
  local nova_camera = px .. " " .. py .. " " .. pz .. " " .. giro .. " " .. olhar
  local passo = PIXEL
  if nova_camera ~= camera and PIXEL_MOVENDO > PIXEL then
    passo = PIXEL_MOVENDO; sujo = true
  end
  camera = nova_camera
  -- mudou resolucao ou texto da tela: redesenha tudo
  local nova_chave = passo .. " " .. versao
  if nova_chave ~= chave_tela then cache, chave_tela = {}, nova_chave end
  local colunas, linhas = floor(w / passo), floor(h / passo)
  local ox, oy, oz = px, py + OLHOS, pz
  local fx, fy, fz = frente()
  local rx, rz = cos(giro), -sin(giro)
  local s = sin(olhar)
  local ux, uy, uz = -sin(giro) * s, cos(olhar), -cos(giro) * s
  local linha = {}
  for l = 1, linhas do
    local v = (1 - (l - 0.5) / linhas * 2) * 0.7 * linhas / colunas
    for c = 1, colunas do
      local q = ((c - 0.5) / colunas * 2 - 1) * 0.7
      local dx, dy, dz = fx + rx * q + ux * v, fy + uy * v, fz + rz * q + uz * v
      local tipo, lado, _, _, _, _, _, _, t = raio(ox, oy, oz, dx, dy, dz, 16)
      if tipo then
        local a, b
        if lado == "x" then a, b = oz + dz * t, 1 - (oy + dy * t) % 1
        elseif lado == "z" then a, b = ox + dx * t, 1 - (oy + dy * t) % 1
        else a, b = ox + dx * t, (oz + dz * t) % 1 end
        local tu, tv = floor((a % 1) * 16), floor(b * 16)
        if tv > 15 then tv = 15 end
        linha[c] = tex[lado][tipo % 32][tv * 16 + tu + 1]
      else
        local i = floor(dy * 16)
        if i < 0 then i = 0 elseif i > 15 then i = 15 end
        linha[c] = ceu[i]
      end
    end
    -- so manda para a GPU as linhas que mudaram
    local velha = cache[l]
    local mudou = not velha
    if velha then
      for c = 1, colunas do
        if velha[c] ~= linha[c] then mudou = true break end
      end
    end
    if mudou then
      gpu.drawBuffer(1, (l - 1) * passo + 1, colunas, passo,
                     table.unpack(linha, 1, colunas))
      cache[l], linha = linha, {}
    end
  end
  local cx, cy = floor(w / 2), floor(h / 2)
  gpu.filledRectangle(cx - 4, cy, 9, 1, -1)
  gpu.filledRectangle(cx, cy - 4, 1, 9, -1)
  for i = 1, BAU2 do
    if visivel(i) then
      local x, y, tam = canto(i)
      gpu.filledRectangle(x, y, tam, tam, i == escolhido and -1 or argb(20, 20, 20))
      gpu.filledRectangle(x + 1, y + 1, tam - 2, tam - 2, argb(60, 60, 60))
      local v
      if i == RESULTADO then v = resultado() else v = vagas[i] end
      if v then
        icone(v.item, x, y, tam)
        gpu.drawText(x + 3, y + tam - 10, tostring(v.qtd), -1, argb(0, 0, 0))
      end
    end
  end
  if aberto and not bau then
    local x, y, tam = canto(RESULTADO)
    gpu.drawText(x - tam + 9, y + 8, ">", -1, argb(0, 0, 0))
  end
  local item = na_mao or vagas[escolhido]
  local texto = item and (nomes[item.item] .. (na_mao and (" x" .. item.qtd) or "")) or "Vazio"
  gpu.drawText(3, 3, texto, -1, argb(0, 0, 0))
  if not aberto then gpu.drawText(3, 13, aviso, -1, argb(0, 0, 0)) end
  gpu.sync()
  term.setCursorPos(1, 2)
  term.write("Quadro: " .. (os.epoch("utc") - inicio) .. " ms   ")
end

local apertadas = {}

-- colisao: o jogador tem 0.6 de largura e 1.8 de altura
local CUBO = { {0, 0, 0, 1, 1, 1} }
local function livre(x, y, z)
  for bx = floor(x - MEIA), floor(x + MEIA) do
    for bz = floor(z - MEIA), floor(z + MEIA) do
      if fora(bx, bz) then return false end
      for by = floor(y) - 1, floor(y + ALTURA) do
        local b = ver(bx, by, bz)
        if b and b % 32 ~= DEGRAUS then
          for _, c in ipairs(b <= BANCADA and CUBO or caixas(b, bx, by, bz)) do
            local topo = b == CERCA and 1.5 or c[5]
            if x + MEIA > bx + c[1] and x - MEIA < bx + c[4]
               and z + MEIA > bz + c[3] and z - MEIA < bz + c[6]
               and y + ALTURA > by + c[2] and y < by + topo then
              return false
            end
          end
        end
      end
    end
  end
  return true
end

local function mover(nx, nz)
  if livre(nx, py, nz) then
    px, pz, sujo = nx, nz, true
  elseif chao and livre(nx, py + 0.5, nz) then
    -- sobe sozinho em laje e escada
    px, py, pz, sujo = nx, py + 0.5, nz, true
  end
end

local function fisica(dt)
  local f, l = 0, 0
  if apertadas[keys.w] then f = f + 1 end
  if apertadas[keys.s] then f = f - 1 end
  if apertadas[keys.d] then l = l + 1 end
  if apertadas[keys.a] then l = l - 1 end
  if f ~= 0 or l ~= 0 then
    -- diagonal nao e mais rapida: a velocidade maxima e sempre a mesma
    local passo = VELOCIDADE * dt / math.sqrt(f * f + l * l)
    local mx = (sin(giro) * f + cos(giro) * l) * passo
    local mz = (cos(giro) * f - sin(giro) * l) * passo
    mover(px + mx, pz)
    mover(px, pz + mz)
  end
  if apertadas[keys.space] and chao then vy, chao = PULO, false end

  vy = math.max(-QUEDA_MAX, vy - GRAVIDADE * dt)
  local aqui = ver(floor(px), floor(py + 0.1), floor(pz))
  if aqui and aqui % 32 == DEGRAUS then
    vy = (apertadas[keys.space] or apertadas[keys.w]) and 2.5 or -1.5
  end
  local resto = vy * dt
  while resto ~= 0 do
    local passo = math.max(-0.2, math.min(0.2, resto))
    if livre(px, py + passo, pz) then
      py = py + passo
      resto = resto - passo
      chao = false
      sujo = true
    else
      if passo < 0 then
        while livre(px, py - 0.01, pz) do py = py - 0.01; sujo = true end
        chao = true
      end
      vy, resto = 0, 0
    end
  end
end

local function mira()
  local fx, fy, fz = frente()
  return raio(px, py + OLHOS, pz, fx, fy, fz, 5)
end

local function segurando(item)
  return vagas[escolhido] and vagas[escolhido].item == item
end

local function quebrar(x, y, z)
  local b = mundo[chave(x, y, z)]
  local id = b % 32
  if id == BAU and next(baus[chave(x, y, z)] or {}) then
    aviso = "Esvazie o bau antes"; return
  end
  local cai = id == GRAMA and TERRA or id
  if (id == PEDRA or id == CRISTAL) and not segurando(PICARETA) then
    cai, aviso = nil, "Precisa de picareta"
  end
  if cai and guardar(cai, 1) > 0 then aviso = "Inventario cheio"; return end
  mundo[chave(x, y, z)], baus[chave(x, y, z)] = nil, nil
  if id == PORTA then
    for _, oy in ipairs({y - 1, y + 1}) do
      local o = ver(x, oy, z)
      if o and o % 32 == PORTA then mundo[chave(x, oy, z)] = nil; break end
    end
  end
end

local function cavar()
  local tipo, _, x, y, z = mira()
  if not tipo or y < 0 then return end
  local id = tipo % 32
  if id == TRONCO and segurando(MACHADO) then
    -- derruba o tronco inteiro
    local alto = y
    while alto < ALT and mundo[chave(x, alto, z)] == TRONCO do
      quebrar(x, alto, z); alto = alto + 1
    end
  elseif (id == TERRA or id == GRAMA) and segurando(PA) then
    for ax = x - 1, x + 1 do
      for az = z - 1, z + 1 do
        local o = ver(ax, y, az)
        if o == TERRA or o == GRAMA then quebrar(ax, y, az) end
      end
    end
  else
    quebrar(x, y, z)
  end
  if contar(CRISTAL) >= META then aviso = "Voce venceu! Siga jogando" end
  mudou_hud()
end

local function usar(tipo, x, y, z)
  local id = tipo % 32
  if id == BANCADA then
    grade, aberto = 3, true
  elseif id == BAU then
    bau, aberto = chave(x, y, z), true
    for i = 1, 21 do vagas[BAU1 + i - 1] = (baus[bau] or {})[i] end
  elseif id == PORTA then
    for oy = y - 1, y + 1 do
      local o = ver(x, oy, z)
      if o and o % 32 == PORTA then
        mundo[chave(x, oy, z)] = o >= 128 and o - 128 or o + 128
      end
    end
  else
    return false
  end
  apertadas = {}
  mudou_hud()
  return true
end

local function colocar()
  local tipo, _, bx, by, bz, x, y, z = mira()
  if not tipo then return end
  if usar(tipo, bx, by, bz) then return end
  local v = vagas[escolhido]
  if not v or (v.item >= GRAVETO and v.item <= PA) then return end
  if fora(x, z) or y < 0 or y >= ALT or mundo[chave(x, y, z)] then return end
  local porta = v.item == PORTA
  if porta and (y + 1 >= ALT or mundo[chave(x, y + 1, z)]) then return end
  local dir = floor(giro / (math.pi / 2) + 0.5) % 4
  local codigo = v.item <= BANCADA and v.item or v.item + 32 * dir
  mundo[chave(x, y, z)] = codigo
  if porta then mundo[chave(x, y + 1, z)] = codigo end
  -- nao deixa colocar um bloco dentro de voce
  if not livre(px, py, pz) then
    mundo[chave(x, y, z)] = nil
    if porta then mundo[chave(x, y + 1, z)] = nil end
    return
  end
  gastar(escolhido)
end

local function guardar_bau()
  if not bau then return end
  local dentro = {}
  for i = 1, 21 do dentro[i] = vagas[BAU1 + i - 1] end
  baus[bau] = dentro
end

-- esquerdo: pega, solta, junta ou troca. direito: metade ou um so
local function clicar_vaga(i, direito)
  local v = vagas[i]
  if not na_mao then
    if not v then return end
    if direito and v.qtd > 1 then
      local n = math.ceil(v.qtd / 2)
      na_mao, v.qtd = { item = v.item, qtd = n }, v.qtd - n
    else
      na_mao, vagas[i] = v, nil
    end
  elseif not v or v.item == na_mao.item then
    v = v or { item = na_mao.item, qtd = 0 }
    local n = math.min(direito and 1 or na_mao.qtd, PILHA - v.qtd)
    v.qtd, na_mao.qtd, vagas[i] = v.qtd + n, na_mao.qtd - n, v
    if na_mao.qtd == 0 then na_mao = nil end
  else
    vagas[i], na_mao = na_mao, v
  end
  mudou_hud()
end

local function criar()
  local r = resultado()
  if not r then return end
  if na_mao then
    if na_mao.item ~= r.item or na_mao.qtd + r.qtd > PILHA then return end
    na_mao.qtd = na_mao.qtd + r.qtd
  else
    na_mao = r
  end
  for i = VAGAS + 1, VAGAS + 9 do
    if vagas[i] then gastar(i) end
  end
  mudou_hud()
end

local function fechar()
  if bau then
    guardar_bau()
    for i = BAU1, BAU2 do vagas[i] = nil end
    bau = nil
  end
  -- devolve o que ficou na grade
  for i = VAGAS + 1, VAGAS + 9 do
    local v = vagas[i]
    if v then
      v.qtd = guardar(v.item, v.qtd)
      if v.qtd == 0 then vagas[i] = nil end
    end
  end
  if na_mao then
    local sobra = guardar(na_mao.item, na_mao.qtd)
    na_mao = sobra > 0 and { item = na_mao.item, qtd = sobra } or nil
  end
  aberto = na_mao ~= nil -- sem espaco: continua aberto
  for i = VAGAS + 1, VAGAS + 9 do
    if vagas[i] then aberto = true end
  end
  if not aberto then grade = 2 end
  mudou_hud()
end

local function salvar()
  local celulas = {}
  for i = 0, N * N * ALT - 1 do celulas[i + 1] = string.char(mundo[i] or 0) end
  guardar_bau()
  local minhas = {}
  for i = 1, RESULTADO do minhas[i] = vagas[i] end
  local f = fs.open("luafunda.tmp", "w")
  if not f then aviso = "Erro ao salvar"; mudou_hud(); return end
  f.write(textutils.serialize({
    v = 2, mundo = table.concat(celulas), vagas = minhas, baus = baus, na_mao = na_mao,
    px = px, py = py, pz = pz, giro = giro, olhar = olhar, escolhido = escolhido,
  }))
  f.close()
  -- so troca o save antigo depois de gravar o novo
  if fs.exists("luafunda.sav") then fs.delete("luafunda.sav") end
  fs.move("luafunda.tmp", "luafunda.sav")
end

local function carregar()
  local nome = fs.exists("luafunda.sav") and "luafunda.sav" or "luafunda.tmp"
  if not fs.exists(nome) then return end
  local f = fs.open(nome, "r")
  local d = textutils.unserialize(f.readAll())
  f.close()
  assert(d, "Save corrompido: apague " .. nome .. " para comecar de novo")
  for i = 0, N * N * ALT - 1 do
    local b = d.mundo:byte(i + 1) - (d.v == 2 and 0 or 48)
    mundo[i] = b > 0 and b or nil
  end
  vagas, na_mao, baus = d.vagas, d.na_mao, d.baus or {}
  -- se salvou com o inventario aberto, devolve a grade para a mochila
  for i = VAGAS + 1, VAGAS + 9 do
    local v = vagas[i]
    if v then
      v.qtd = guardar(v.item, v.qtd)
      if v.qtd == 0 then vagas[i] = nil end
    end
  end
  px, py, pz, giro, olhar, escolhido = d.px, d.py, d.pz, d.giro, d.olhar, d.escolhido
  for i = VAGAS + 1, VAGAS + 9 do
    if vagas[i] then grade, aberto = 3, true end
  end
  if na_mao then aberto = true end
  return true
end

local acoes = {
  [keys.e] = cavar,
  [keys.r] = colocar,
  [keys.c] = function() -- 1 tronco vira 4 tabuas
    for i = 1, VAGAS do
      if vagas[i] and vagas[i].item == TRONCO then
        gastar(i)
        if guardar(TABUA, 4) > 0 then aviso = "Inventario cheio" end
        return
      end
    end
  end,
  [keys.left] = function() giro = giro - 0.26 end,
  [keys.right] = function() giro = giro + 0.26 end,
  [keys.up] = function() olhar = math.min(1.4, olhar + 0.2) end,
  [keys.down] = function() olhar = math.max(-1.4, olhar - 0.2) end,
}
local numeros = {keys.one, keys.two, keys.three, keys.four,
                 keys.five, keys.six, keys.seven}
for i, tecla in ipairs(numeros) do
  acoes[tecla] = function() escolhido = i; mudou_hud() end
end

if not carregar() then
  while not solido(floor(px), floor(py) - 1, floor(pz)) do py = py - 1 end
end
term.clear()
term.setCursorPos(1, 1)
print("Jogando no monitor. Q salva e sai.")

local mx, my, botao, arrastou
local antes = os.epoch("utc")
local ultimo_save = antes
local relogio = os.startTimer(0)
while true do
  local nome, a, b, c, d = os.pullEvent()
  -- alguns eventos trazem o nome do periferico antes dos numeros
  if nome:find("^tm_monitor_mouse") and type(a) == "string" then
    a, b, c = b, c, d
  end

  if nome == "key" then
    if a == keys.q then break end
    if a == keys.f then
      if aberto then fechar() else aberto = true; apertadas = {}; mudou_hud() end
    elseif a == keys.k then
      salvar(); aviso = "Jogo salvo"; mudou_hud()
    elseif not aberto then
      apertadas[a] = true
      if acoes[a] then acoes[a](); sujo = true end
    end
  elseif nome == "key_up" then
    apertadas[a] = nil
  elseif nome == "tm_monitor_mouse_click" then
    mx, my, botao, arrastou = a, b, c, 0
  elseif nome == "tm_monitor_mouse_drag" and mx and not aberto then
    local dx, dy = a - mx, b - my
    mx, my = a, b
    arrastou = arrastou + abs(dx) + abs(dy)
    giro = giro + dx * SENSIBILIDADE
    olhar = math.max(-1.4, math.min(1.4, olhar - dy * SENSIBILIDADE))
    sujo = true
  elseif nome == "tm_monitor_mouse_up" and mx then
    if aberto or arrastou < 4 then
      local i = vaga_em(mx, my)
      if aberto then
        if i == RESULTADO then
          criar()
        elseif i then
          clicar_vaga(i, botao == 2)
        end
      elseif i then
        escolhido = i
        mudou_hud()
      elseif botao == 1 then
        cavar()
      else
        colocar()
      end
    end
    mx = nil
  elseif nome == "timer" and a == relogio then
    local agora = os.epoch("utc")
    fisica(math.min(0.2, (agora - antes) / 1000))
    antes = agora
    if agora - ultimo_save > 60000 then salvar(); ultimo_save = agora end
    if sujo then sujo = false; desenhar() end -- pode pedir outro quadro nitido
    relogio = os.startTimer(0.05)
  end
end

salvar()
if teclado then teclado.setFireNativeEvents(false) end
sleep(0.1)
gpu.fill(argb(0, 0, 0))
gpu.sync()
term.clear()
term.setCursorPos(1, 1)
print("Ate a proxima!")
