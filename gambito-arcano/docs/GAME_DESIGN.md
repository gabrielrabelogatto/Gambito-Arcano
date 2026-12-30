# GAMBITO ARCANO — Game Design Document (GDD)

> **Versão:** 1.0  
> **Engine:** Godot 4.7 (`Forward Plus`, `Jolt Physics`, `d3d12`)  
> **Linguagem:** GDScript (tipagem estática)  
> **Pipeline 3D:** Modelos gerados em `C:\sculta_props\gambito-arcano\` e importados em `res://assets/models/`  
> **Plataforma Alvo:** PC (Windows)  

---

## 1. Visão Geral e Identidade

### 1.1 Conceito Central (High Concept)
**Gambito Arcano** é um RPG narrativo 3D de xadrez tático com mecânicas de feitiçaria e trapaça furtiva. Você joga como um jovem de 15 anos que parte em uma jornada para se tornar Mestre Enxadrista, mas descobre da pior forma — ao ser humilhado na sua primeira partida oficial — que a elite do xadrez esconde uma ordem secreta de magos que manipulam o tabuleiro com magia. Para sobreviver e subir no ranking, você precisa treinar, despertar o poder arcano e dominar a arte perigosa de **jogar xadrez de verdade enquanto trapaceia sem ser pego**.

### 1.2 Pilares de Design
1. **Xadrez de Verdade na Base:** Todas as regras oficiais (roque, *en passant*, promoção, xeque-mate, empate, relógio) funcionam de forma autêntica. Quebrar as regras só é emocionante porque as regras existem e importam.
2. **Trapaça como Risco e Recompensa:** Usar magia nunca é gratuito. Cada feitiço consome **Éter (Mana)** e eleva o **Medidor de Suspeita**. Se o Juiz ou o adversário flagrar o truque, você sofre punições reais.
3. **Furtividade na Mesa 3D:** A câmera em primeira/terceira pessoa na mesa faz o ambiente importar: observar para onde o oponente e o Juiz estão olhando define o momento exato de conjurar um feitiço sem deixar rastros.
4. **Duelo de Mentes e Magos:** A dificuldade cresce em duas frentes — rivais cada vez mais fortes no cálculo enxadrístico e feiticeiros que também tentam trapacear contra você, exigindo contra-feitiços e leitura de blefe.

---

## 2. História, Mundo e Progressão

### 2.1 Premissa e Protagonista
- **Protagonista:** **Kael** (nome editável), 15 anos. Cresceu jogando no tabuleiro de madeira antigo do avô e sai de casa no dia do seu aniversário de 15 anos para disputar o Circuito Continental e conquistar o título de Mestre.
- **Tom:** Mistério, rivalidade de torneio, tensão psicológica e fantasia sombria estilizada (clima de salões clássicos de madeira iluminados por velas e abajures contrastando com energia arcana oculta).

### 2.2 Estrutura em 4 Atos

#### Ato I — O Sonho e a Queda (Prólogo / Tutorial)
- **Local:** Quarto de Kael → Clube Local de Xadrez → Salão do Torneio Regional.
- **Eventos:**
  - Partida introdutória honesta contra seu amigo **Léo** (ensina câmera, seleção de peças, regras e relógio).
  - Na estreia do Torneio Regional, Kael enfrenta **Mestre Vaelor**, membro disfarçado da *Ordem dos Magos do Tabuleiro*.
  - Kael consegue uma posição vencedora, mas Vaelor usa um feitiço sutil (altera a posição de uma peça e drena o relógio de Kael). Kael acusa trapaça, o Juiz não vê prova alguma e Kael perde de forma humilhante.

#### Ato II — O Despertar nas Sombras (Treino e Primeiras Trapaças)
- **Local:** Biblioteca Subterrânea / Clube Esquecido.
- **Eventos:**
  - **Velho Orin**, um ex-mago expulso da Ordem, percebe que Kael conseguiu *enxergar* o rastro mágico de Vaelor — sinal de aptidão arcana.
  - Orin inicia o treinamento: tática pura de xadrez + despertar da **Visão Arcana** + primeiros feitiços discretos (Tier 1).
  - Kael volta aos clubes menores para recuperar seu Rating (ELO), testar trapaças em partidas reais e acumular ouro e experiência.

#### Ato III — A Escalada dos Salões (Circuitos e Rivalidades)
- **Locais:** Academia de Prata, Salão do Relógio, Clube da Névoa.
- **Eventos:**
  - Kael enfrenta jogadores cada vez melhores: especialistas em blitz, mestres posicionais, árbitros rigorosos e novos magos da Ordem.
  - Cada torneio eleva o nível de cálculo da IA e a vigilância dos Juízes.
  - **Sistema de Reputação (Honesto vs. Sombrio):**
    - Jogar limpo mantém a vigilância baixa e destrava respeito/convites tradicionais.
    - Abusar de trapaças acelera vitórias impossíveis, mas aumenta o nível base de desconfiança dos juízes nos torneios seguintes.

#### Ato IV — A Torre de Obsidiana (Clímax)
- **Local:** Torre de Obsidiana (Sede secreta do Campeonato Arcano).
- **Eventos:**
  - Revanche definitiva contra **Mestre Vaelor**.
  - Final contra o **Grão-Mago Malakor**, onde ambos manipulam o tabuleiro, o tempo e ilusões — exigindo domínio total do xadrez clássico, contra-feitiços e leitura psicológica.

---

## 3. Loop de Gameplay (Core Loop)

```
[1. Exploração 3D / Hub]
   Conversar com NPCs, treinar com Orin, comprar relíquias, escolher torneio/rival
            │
            ▼
[2. Preparação Pré-Partida]
   Equipar até 4 Feitiços no Grimório de Bolso + 1 Relíquia passiva
   Analisar perfil do rival (ELO, estilo, percepção)
            │
            ▼
[3. Partida 3D no Tabuleiro]
   Jogar xadrez real ↔ Ativar Visão Arcana ↔ Observar Juiz/Rival ↔ Conjurar Trapaça
            │
            ▼
[4. Pós-Partida e Evolução]
   Ganhar ELO, Ouro, XP Arcano, novos feitiços e desbloquear o próximo salão/capítulo
```

---

## 4. Sistemas de Jogo Detalhados

### 4.1 Motor de Xadrez (Regras Oficiais)
- **Representação:** Tabuleiro 8×8 (`Array[int]` de 64 casas) com suporte a importação/exportação em **FEN** (facilita salvar partidas, criar puzzles de treino e integrar engines).
- **Regras Completas:** Movimentos legais de todas as peças, detecção de xeque, xeque-mate, afogamento, empate por material insuficiente, repetição tripla, regra dos 50 lances, roque (curto e longo), *en passant* e promoção.
- **Relógio de Xadrez:** Suporte a controles de tempo por torneio (ex.: 5+0 Blitz, 10+5 Rápido, 15+10 Clássico) ou sem relógio em partidas casuais/treino.

### 4.2 Sistema de Éter (Mana) e Feitiços (Trapaças)
- **Éter (Mana):** Barra de 0 a 100 (ou 0 a 10 pontos).
  - Regeneração passiva: `+1` ponto por turno jogado.
  - Bônus tático: capturar peças ou aplicar xeque concede Éter extra, incentivando jogo agressivo e criativo.

#### Catálogo Inicial de Feitiços

| Tier | Feitiço | Custo (Éter) | Suspeita Base | Efeito no Tabuleiro |
| :--- | :--- | :---: | :---: | :--- |
| **1** | **Olho do Oráculo** | 2 | +10% | Destaca com brilho sutil a melhor resposta ou o lance provável do rival. |
| **1** | **Sussurro no Relógio** | 2 | +15% | Congela seu relógio por 15s ou drena 10s do relógio do adversário. |
| **1** | **Mão de Névoa** | 3 | +20% | Desfaz o seu último lance sem que o adversário perceba a alteração. |
| **2** | **Âncora Gélida** | 4 | +25% | Congela uma peça inimiga por 1 turno (ela fica impedida de se mover). |
| **2** | **Troca Sombria** | 5 | +35% | Troca de lugar duas peças suas adjacentes (exceto o Rei em xeque). |
| **2** | **Passo Fantasma** | 5 | +30% | Permite que um Peão, Bispo ou Torre atravesse 1 peça bloqueando o caminho. |
| **3** | **Ressurreição Sombria** | 7 | +45% | Traz de volta uma peça capturada (Peão ou Cavalo) para uma casa livre na 1ª/2ª fileira. |
| **3** | **Coroação Precoce** | 8 | +50% | Promove um Peão na 6ª ou 7ª fileira instantaneamente. |
| **3** | **Ruptura (Contra-Feitiço)** | 4 | +5% | Anula uma trapaça recém-lançada por um Mago rival e transfere a suspeita para *ele*. |

### 4.3 Sistema de Suspeita e Furtividade 3D na Mesa
- **Barra de Suspeita (`0%` a `100%`):**
  - `0% – 39%` (**Limpo**): Partida normal, Juiz circula pelo salão normalmente.
  - `40% – 69%` (**Desconfiança**): O oponente olha mais vezes para você; o Juiz passa mais perto da mesa.
  - `70% – 99%` (**Sob Investigação**): Juiz dá advertência verbal e fica de olho; qualquer magia sem cobertura tem risco crítico.
  - `100%` (**Flagrante!**):
    - *Clube informal:* Lance anulado + perda de 2 minutos no relógio + perda de Éter.
    - *Torneio oficial:* Derrota imediata por desclassificação.
- **Mecânica de Linha de Visão (Stealth na Mesa):**
  - O **Juiz** patrulha o salão 3D entre mesas usando waypoints.
  - O **Oponente** alterna estados de olhar (`OLHANDO_TABULEIRO`, `OLHANDO_RELOGIO`, `ANOTANDO_LANCE`, `OLHANDO_JOGADOR`).
  - Lançar feitiço enquanto ambos estão distraídos reduz o ganho de Suspeita em **60% a 70%**.
  - Lances limpos consecutivos reduzem a Suspeita gradualmente (`-5%` por turno honesto).

### 4.4 Câmera e Controles na Partida 3D
- **Modo Mesa (1ª Pessoa):** Permite olhar para o tabuleiro, levantar a câmera para checar o rosto do oponente, ver o relógio e acompanhar o Juiz caminhando ao fundo.
- **Modo Tático (Top-Down 3D):** Botão rápido (`Tab` ou `Botão Direito`) aproxima a visão ortogonal/inclinada limpa sobre o tabuleiro para calcular com clareza.
- **Visão Arcana (`Q` ou `Shift`):** Aplica shader sutil nas bordas da tela, revela linhas de fluxo mágico e abre o menu radial/barra do Grimório de Bolso.

### 4.5 Inteligência Artificial dos Oponentes
- **Camada 1 — Engine GDScript (Protótipo e ELO 400–1600):**
  - Algoritmo **Minimax com Poda Alfa-Beta** + tabelas de valor posicional (PeSTO) + ordenação de capturas.
  - Controle de força via profundidade de busca (`depth 1` a `4`) + probabilidade controlada de imprecisões para simular erros humanos realistas.
- **Camada 2 — Mestres e Chefes (ELO 1700–2400+):**
  - Arquitetura preparada para plugar uma engine UCI externa (como Stockfish) com limite de `Skill Level` / `depth` ou buscas assíncronas em `Thread` na Godot para não travar os FPS.
- **Personalidade & IA Arcana:**
  - Cada oponente é um Resource (`.tres`) com: `elo`, `playstyle` (Agressivo, Sólido, Blitz, Caótico), `perception` (quão rápido nota trapaças), `is_mage` (bool) e `equipped_spells`.

---

## 5. Elenco Principal e Escada de Rivais

| Personagem | Papel / Título | ELO | Magia? | Característica Principal |
| :--- | :--- | :---: | :---: | :--- |
| **Kael** | Protagonista (15 anos) | 500 → 2400+ | Sim (Desperta) | Evolui conforme as escolhas e treino do jogador. |
| **Velho Orin** | Mentor / Ex-Mago | 1800 | Sim (Professor) | Ensina puzzles táticos, Éter e discrição na mesa. |
| **Léo** | Amigo do Clube Local | 600 | Não | Tutorial amigável; joga aberto e comete gafes. |
| **Clara "Relâmpago"** | Campeã Juvenil de Blitz | 1050 | Não | Joga muito rápido para pressionar seu relógio. |
| **Arthur, o Metódico** | Mestre do Clube Central | 1400 | Não | Jogo posicional sólido e alta atenção (difícil de enganar). |
| **Mestre Vaelor** | Mago da Ordem (Rival) | 1650 | Sim (Ilusão) | Te derrota no Ato I; usa *Troca Sombria* e *Mão de Névoa*. |
| **Dama Isolde** | Maga Cronomante | 1950 | Sim (Tempo) | Manipula o relógio e congela peças-chave. |
| **Grão-Mago Malakor** | Chefe Final (Torre) | 2350 | Sim (Proibida) | Combina cálculo brutal com feitiços de Tier 3 e contra-feitiços. |

---

## 6. Direção de Arte, Pipeline 3D e Áudio

### 6.1 Estética Visual
- **Renderização:** Godot 4.7 `Forward Plus` com iluminação dinâmica quente (abajures de mesa, velas, janelas) contrastando com brilhos arcanos frios (violeta, azul-ciano e dourado espectral).
- **Tabuleiro Vivo:** Peças deslizam ou saltam fisicamente com leve peso, poeira/partículas sutis em capturas e distorção de shader quando um feitiço é conjurado.

### 6.2 Pipeline de Modelos 3D (`C:\sculta_props`)
- **Pasta de origem externa:** `C:\sculta_props\gambito-arcano\` (organizada por categoria: `pieces/`, `board/`, `props/`, `environments/`).
- **Formato de importação na Godot:** `.glb` (glTF Binary) copiado para `res://assets/models/`.
- **Padrões técnicos:**
  - Escala: `1 unidade = 1 metro` (ex.: casa do tabuleiro ~`0.06m`, altura do Rei ~`0.095m`).
  - Pivô/Origem: centralizado na base (`Y = 0`) de cada peça para encaixe exato no topo das casas do tabuleiro.
  - Colisão: gerada via `BoxShape3D` / `CylinderShape3D` simples no nó da peça (evitar `Trimesh` pesado nas 32 peças).

### 6.3 Lista Prioritária de Assets 3D (MVP)
1. **Conjunto de Xadrez (6 modelos):** Peão, Torre, Cavalo, Bispo, Dama, Rei (reutilizados com materiais Branco, Preto e Variante Arcana).
2. **Tabuleiro 3D:** Moldura de madeira esculpida com grade 8×8 alinhada.
3. **Relógio de Xadrez Analógico/Digital:** Com botões animados ao fim do turno.
4. **Mobília da Mesa de Partida:** Mesa de madeira, 2 cadeiras, luminária/vela, bloco de anotações e caneta.
5. **Ambiente Inicial:** Sala do Clube de Xadrez (paredes, estantes, troféus, janelas) e Biblioteca do Orin.

### 6.4 Áudio
- **SFX Essenciais:** Madeira batendo na casa (variações de pitch), captura com impacto, clique do relógio, sussurro arcano, som de gelo/névoa, alerta de suspeita (batimento cardíaco), fanfarra de xeque-mate.
- **Trilha Dinâmica:** Tema calmo de piano/violoncelo na abertura → camada de tensão percussiva quando o tempo acaba ou a suspeita ultrapassa 60%.

---

## 7. Arquitetura e Organização do Projeto (Godot 4.7)

```text
gambito-arcano/
├── project.godot
├── docs/
│   └── GAME_DESIGN.md              # Este documento (fonte da verdade)
├── scenes/
│   ├── main/                       # Main.tscn, menus, transições de cena
│   ├── world/                      # Salões 3D (Clube, Biblioteca, Torneios)
│   ├── match/                      # MatchScene.tscn, ChessBoard3D.tscn, Piece3D.tscn, Clock3D.tscn
│   ├── characters/                 # PlayerController, NPCs, Juiz (patrulha)
│   └── ui/                         # MatchHUD, SpellBar, SuspicionMeter, DialogueBox, PauseMenu
├── scripts/
│   ├── autoload/                   # GameManager.gd, AudioManager.gd, SaveManager.gd, EventBus.gd
│   ├── chess/                      # ChessState.gd, MoveGenerator.gd, ChessRules.gd, ChessAI.gd
│   ├── magic/                      # SpellData.gd, SpellSystem.gd, SuspicionSystem.gd
│   ├── world/                      # Interações, gatilhos de diálogo, progressão de salões
│   └── ui/                         # Controladores de interface e feedback visual
├── resources/
│   ├── spells/                     # Arquivos .tres de cada feitiço
│   ├── opponents/                  # Arquivos .tres de cada rival/chefe
│   ├── relics/                     # Amuletos e itens passivos (.tres)
│   └── dialogues/                  # Roteiros de diálogo estruturados (.tres ou .json)
├── assets/
│   ├── models/                     # Modelos .glb importados de C:\sculta_props\gambito-arcano
│   ├── textures/                   # Texturas PBR, ícones de feitiços e UI
│   ├── audio/                      # sfx/ e music/
│   └── fonts/                      # Fontes tipográficas da UI
└── shaders/                        # Visão Arcana, destaque de casas, congelamento, contorno
```

### 7.1 Autoloads (Singletons Planejados)
- **`EventBus.gd`:** Sinais globais desacoplados (`move_executed`, `spell_cast`, `suspicion_changed`, `match_ended`, `turn_changed`).
- **`GameManager.gd`:** Estado da campanha (ato atual, ELO do jogador, ouro, reputação, grimório equipado, rival selecionado).
- **`SaveManager.gd`:** Salva e carrega progresso em `user://gambito_arcano_save.json`.
- **`AudioManager.gd`:** Pool de SFX 2D/3D e crossfade da trilha musical.

### 7.2 Convenções de Código (GDScript)
- Tipagem estática obrigatória (`var elo: int = 500`, `func get_legal_moves(square: int) -> Array[int]:`).
- Lógica pura de xadrez (`scripts/chess/`) **100% separada** dos nós 3D (`scenes/match/`), permitindo testar regras, IA e feitiços sem depender da câmera ou de modelos 3D.
- Uso de `Resource` customizado (`class_name SpellData extends Resource`) para criar novos feitiços e oponentes direto no Inspector da Godot sem duplicar código.

---

## 8. Roadmap de Desenvolvimento

### Fase 1 — Vertical Slice do Tabuleiro 3D (MVP Jogável)
- [x] Configurar Autoloads base (`EventBus`, `GameManager`).
- [x] Implementar motor completo de xadrez em GDScript (`ChessState`, `MoveGenerator`, `ChessRules`).
- [x] Criar cena `ChessBoard3D.tscn` (usando placeholders geométricos até os `.glb` de `sculta_props` chegarem) com seleção via Raycast 3D e destaque de casas legais.
- [x] Implementar `ChessAI.gd` (Minimax + Alfa-Beta) e alternância de câmera (Mesa ↔ Tática).
- [x] Adicionar Relógio de Xadrez e tela de fim de partida (Xeque-Mate / Empate / Tempo).

### Fase 2 — Magia, Trapaça e Suspeita
- [ ] Implementar `SpellData`, barra de Éter e `SuspicionSystem`.
- [ ] Criar a **Visão Arcana** (shader + UI do Grimório de Bolso).
- [ ] Implementar os 3 primeiros feitiços jogáveis (*Olho do Oráculo*, *Sussurro no Relógio*, *Âncora Gélida*).
- [ ] Adicionar estados de atenção do Oponente e patrulha básica do Juiz 3D no salão.

### Fase 3 — Campanha, Exploração 3D e Treino
- [ ] Montar cenas 3D iniciais: Clube Local e Biblioteca do Velho Orin.
- [ ] Sistema de diálogos e interação em 1ª/3ª pessoa.
- [ ] Implementar o prólogo (vitória inicial + derrota roteirizada contra Mestre Vaelor + despertar arcano).
- [ ] Integrar os modelos 3D finais de `C:\sculta_props\gambito-arcano\`.

### Fase 4 — Conteúdo Completo e Polimento
- [ ] Implementar todos os 9 feitiços (incluindo *Ruptura* contra magos rivais) e sistema de Relíquias.
- [ ] Adicionar toda a escada de rivais até o Grão-Mago Malakor.
- [ ] Sistema completo de Save/Load, efeitos sonoros, trilha dinâmica e menus finais.
- [ ] Testes de balanceamento, otimização e exportação para Windows.
