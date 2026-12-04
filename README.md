# Elemental Idle Runner

Auto-battler 2D em esteira, desenvolvido em **Godot 4.7 / GDScript**. O Avatar ataca automaticamente; o jogador escolhe os quatro elementos, coleta essências e aplica XP em evoluções para enfrentar waves mais fortes.

## Executar

1. Abra `project.godot` no Godot **4.7.2** (versão usada na validação).
2. Abra `scenes/Main.tscn` e pressione **F5**.
3. Na primeira execução, acompanhe o tutorial por wave. A interface apresenta os controles gradualmente, conforme a sequência abaixo.

A arena usa resolução lógica **960 × 540**, `canvas_items` e aspecto `keep`. Janelas maiores escalam a interface sem alterar distâncias de combate. Os SVGs originais de `assets/` foram preservados.

## Controles

| Controle | Ação |
|---|---|
| `1`, `2`, `3`, `4` ou ícones inferiores | Selecionar Fogo, Água, Terra ou Ar quando desbloqueados. O disparo é automático. |
| **E — Coletar** | Recolher uma essência próxima ao Avatar. Cada cristal vale uma carga. |
| **Q — Bônus** | Consumir **3 cargas** para dobrar o dano por **5 segundos** de simulação. |
| **P / Esc** | Abrir/fechar **Evolução de XP**, que também pausa o combate. |
| **< Voltar** | Retornar à wave anterior desbloqueada e ativar o modo Farmar. |
| **Avançar >** | Acessar a próxima wave já desbloqueada. |
| **Farmar / Progredir** | Repetir a wave concluída ou avançar automaticamente. |
| **F1** | Abrir/fechar ferramentas de teste. |

Trocar elementos preserva a recarga do ataque em andamento. Manter uma tecla pressionada não dispara ataques adicionais. Os rótulos e as cores base de E/Q permanecem fixos; indicadores visuais e contadores curtos mostram o estado. A HUD usa ícones e barras, com explicações ao passar o mouse sobre os controles. O painel F1 aparece acima da HUD e permanece acessível durante a pausa.

### Tutorial progressivo

| Momento | Apresentação |
|---|---|
| Wave 1 | Boas-vindas, combate automático e Fogo. |
| Wave 2 | Painéis de XP e progresso da wave. |
| Primeira derrota | Evolução de XP; a dica aparece ao tentar novamente. |
| Wave 3 | Evolução de XP, caso ainda não tenha sido apresentada, e essências com E/Q. |
| Wave 4 | Modo Farmar/Progredir e navegação entre waves desbloqueadas. |

Os elementos continuam sendo liberados por nível. Saves com o tutorial concluído mantêm os controles disponíveis. **F1 → Zerar progresso** também apaga as etapas vistas e restaura essa sequência desde a Wave 1; **Reiniciar partida** preserva o tutorial já aprendido.

Se uma dica de dificuldade levar ao farm antes da Wave 4, o botão **Retomar avanço** permite sair da repetição e continuar a jornada. A apresentação completa dos controles de estratégia permanece na Wave 4.

## XP, evolução e essências

Cada eliminação concede a mesma recompensa a dois registros, até o limite do nível:

- **XP de nível permanente:** libera Água no nível 2, Terra no 3 e Ar no 4. Os limiares acumulados são 100, 200, 300 e 400 XP; o nível 5 concede +25% de dano. Aplicar evoluções nunca reduz esse XP.
- **XP elemental disponível:** pertence ao elemento do golpe final e evolui seus cards. Continua acumulando no nível máximo. Os cards Gerais usam a soma dos saldos, descontando primeiro do maior.
- **Essências:** cristais coletados com E. São cargas para Q, separadas dos dois registros de XP.

O painel **Evolução de XP** apresenta cinco categorias com ícones, nível atual, próximo efeito, custo e saldo. Um clique aplica um nível quando há XP suficiente. Cards indisponíveis explicam o requisito e continuam acessíveis por teclado.

## Waves e recuperação

A campanha repete cinco regiões, mantendo a numeração real das waves. Apenas eliminações contam para concluir uma wave. Inimigos que encostam no Avatar causam dano, não concedem XP e são repostos até a meta de eliminações ser cumprida.

Morrer, tentar novamente ou trocar de wave mantém XP, evoluções e cargas restantes. A tentativa começa com vida cheia, sem efeitos/projéteis antigos, recargas zeradas e contador de eliminações em zero. Cargas já consumidas por Q não reaparecem.

A derrota oferece **Tentar novamente**, **Voltar e farmar** e **Evolução de XP**. Durante o combate, uma dica dispensável sugere farm quando há queda rápida de vida ou muito tempo sem eliminações. Duas derrotas na mesma wave também produzem orientação explícita. A dica não troca a wave nem pausa o jogo por conta própria.

### Curva inicial

| Wave | Região / inimigos | Eliminações | HP | Velocidade (px/s) | Dano de contato | Grupo máximo | XP por eliminação |
|---|---|---:|---:|---:|---:|---:|---:|
| 1 | Floresta de Água / Água | 8 | 44 | 40 | 8 | 2 | 12–16 |
| 2 | Montanha de Terra / Terra | 10 | 64 | 43 | 10 | 2 | 14–18 |
| 3 | Vulcão de Fogo / Fogo | 12 | 100 | 46 | 12 | 3 | 16–20 |
| 4 | Templo do Ar / Ar | 14 | 148 | 49 | 14 | 4 | 18–22 |
| 5 | Santuário do Equilíbrio / mistos | 16 | 205 | 52 | 16 | 4 | 20–24 |

Espaçamento: 150 px. Intervalo entre grupos: 10–11 s na Wave 1; 9–10 s nas demais. O primeiro grupo aparece após 1,2 s. Após a apresentação das essências pelo tutorial, elas surgem a cada 6 s, com a primeira em 2,5 s do início da wave.

A cada ciclo completo, a meta aumenta em duas eliminações por região; velocidade aumenta 1,5 px/s (limite 64) e dano de contato aumenta 2. O incremento de HP por ciclo é `último_HP - primeiro_HP + round(primeiro_HP * crescimento)`: com os valores atuais, +179 HP. A Wave 6 começa com 223 HP, sem regressão para a dificuldade inicial.

## Onde ajustar no Inspector

Selecione **Main** em `scenes/Main.tscn`:

- **Ritmo das waves:** contagens, grupos, espaçamento e intervalos.
- **Atributos e recompensas:** HP, velocidades, dano, XP e frequência de essências.
- **Ajuda para farm:** derrotas, tempo sem eliminação, janela de dano e intervalo entre dicas.

Selecione **Player** para danos, alcances, recargas, vida, limiares e desbloqueios. Os custos e efeitos dos cards ficam em `scripts/upgrade_catalog.gd`.

A HUD é criada por código, seguindo a arquitetura original. Para inspecioná-la durante a execução, use a árvore **Remote → Main → HUD → Interface**. O debug fica em **Remote → Main → DebugLayer → DebugPanel**; confira **Layer = 20** em `DebugLayer`. As instruções completas de cenas, diagnóstico e checklist estão em [docs/IMPLEMENTACAO_FINAL.md](docs/IMPLEMENTACAO_FINAL.md).

## Testes reproduzíveis

Com Python 3 e Godot no PATH:

```bash
python tests/run_tests.py --balance
```

No Windows, informe o executável se necessário:

```powershell
py tests/run_tests.py --godot "C:\Godot\Godot_v4.7.2-stable_win64_console.exe" --balance
```

Os testes usam cenas reais e uma pasta temporária isolada para `user://`, sem alterar o save da partida. Consulte [tests/README.md](tests/README.md) e [docs/VALIDACAO.md](docs/VALIDACAO.md) para cobertura, resultados e limites da simulação.

## Persistência e estrutura

O save continua em `user://progress.cfg`, usando `ConfigFile`. A versão 2 acrescenta a maior wave desbloqueada e migra saves anteriores, preservando XP, evoluções, essências e tutorial. Um save com progresso anterior ao tutorial continua com a interface liberada.

| Arquivo | Responsabilidade |
|---|---|
| `scripts/main.gd` | Waves, spawn, recursos, recuperação, HUD e persistência. |
| `scripts/player.gd` | Ataques, recargas, transações de XP, níveis e evoluções. |
| `scripts/enemy.gd` | Movimento, dano, status, morte e identificação elemental. |
| `scripts/projectile.gd`, `scripts/tornado.gd` | Impactos únicos, inclusive em frames longos. |
| `scripts/shop_panel.gd` | Painel visual de Evolução de XP. Caminho interno mantido para compatibilidade. |
| `scripts/tutorial_panel.gd` | Tutorial por wave, revelação gradual da HUD, pausas e persistência das etapas. |
| `scripts/ui_theme.gd` | Estilos, cores e barras compartilhados da HUD. |

**F1 → Zerar progresso** é a única ação que apaga XP e evoluções, após confirmação. **Reiniciar partida** volta à Wave 1 mantendo a progressão.

## Exportação Web

A pasta `export-web/` contém o export anterior do repositório. Após validar a versão no editor, instale os templates da mesma versão do Godot e reexporte pelo preset **Web** para `export-web/index.html`. Alterar os scripts não atualiza um `.pck` já exportado. Esta revisão entrega o projeto-fonte; não substitui os binários de exportação existentes.
