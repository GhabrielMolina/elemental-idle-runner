# Implementação final: diagnóstico e decisões

Base analisada: commit `4e7d7f6ae54a09efb4da5e889b57ec430442f087`. A revisão mantém GDScript, cenas pequenas, UI criada em código e os SVGs originais. Não exige addons.

## 1. Diagnóstico por requisito

| Pedido | Achado na base | Alteração aplicada |
|---|---|---|
| Terminologia de XP | A UI usava linguagem de aquisição monetária, apesar de descontar XP elemental. O painel não diferenciava claramente XP de nível e saldo disponível. | Nome público único **Evolução de XP**. HUD, cards e instruções distinguem XP permanente, XP elemental disponível e essências. |
| Navegação | Um `OptionButton` selecionava cinco regiões. `current_wave` crescia indefinidamente, mas a seleção retornava ao índice da região. | Remoção do `OptionButton`; botões **< Voltar / Avançar >**, maior wave desbloqueada real, migração do save e Farmar ao retornar. O tutorial apresenta a navegação na Wave 4. |
| Balanceamento e farm | HP dobrava de 50 para 100 entre Waves 1/2, mantendo grupos de quatro; faltava detector de dificuldade. Contato do inimigo contava como derrota para o progresso da wave. | Curva de HP/velocidade/dano/grupos/recompensas explícita no Inspector; abertura mais espaçada; contato repõe o inimigo e não dá XP/progresso. Dicas automáticas e ações de recuperação. |
| HUD e morte | XP e wave ocupavam o mesmo painel; o XP elemental ficava invisível. `add_xp` emitia o salvamento antes de `add_element_xp`. No nível máximo, não emitia esse sinal. Retry restaurava um snapshot antigo de essências. | Dois painéis separados e uma transação `grant_experience`; persistência via `progression_changed`, inclusive no nível máximo. Retry preserva saldos atuais sem recriar cargas gastas. |
| Pausa / evolução | Painel de botões textuais, sem ícones de cada evolução e com pouco espaço para explicar o efeito. | Categorias com SVGs e cards clicáveis, nível, efeito, custo, saldo, estado, detalhes e navegação por teclado. Pausa restaurada ao fechar. |
| E / Q | A dica alternava frases conforme proximidade e disponibilidade; o painel do bônus desaparecia fora de uso. | Botões/rótulos fixos **E — Coletar** e **Q — Bônus**, cores base estáveis, estado em linha separada. Custo de três cargas e duração de cinco segundos explícitos. |
| Polish e bugs adicionais | Cor era o principal identificador do inimigo; projéteis podiam ultrapassar alvo em frames longos ou impactar um cadáver em animação; alternar elementos explorava recargas independentes; Ar empurrava mais rápido que a aproximação. | Nome e SVG elemental no inimigo, vida hostil coral, tema compartilhado, impactos únicos, movimento até o alvo, colisão por segmento no tornado, barreira de cadência e empurrão de Ar recalibrado. |

## 2. Contratos de gameplay

### Revisão de HUD, F1 e tutorial

A HUD apresenta ícones, barras e contadores curtos. As explicações de XP, função dos elementos e ações ficam no tutorial e nas dicas ao passar o mouse, reduzindo o texto permanente sobre a arena. Os rótulos **E — Coletar** e **Q — Bônus** permanecem fixos.

O tutorial volta a revelar os recursos por etapa: **Wave 1**, boas-vindas e Fogo; **Wave 2**, XP e progresso da wave; **Wave 3**, essências e E/Q; **Wave 4**, modo Farmar/Progredir e navegação. Evolução de XP é apresentada ao tentar novamente após a primeira derrota ou na Wave 3, caso ainda não tenha sido ensinada. Desbloqueios de elementos continuam vinculados ao nível.

Durante um farm iniciado pela recuperação antes da Wave 4, o botão temporário **Retomar avanço** permite voltar à progressão automática. Isso evita uma repetição sem saída enquanto os controles completos de estratégia ainda estão ocultos. Antes de ensinar a evolução, as dicas da Wave 1 também não oferecem um botão de evolução indisponível.

`reset_all_progress()` também limpa dicas vistas, fila de dicas e recursos revelados, restaurando o tutorial desde a Wave 1. Saves com tutorial concluído continuam com a interface liberada. O reset volta ao menu inicial sem herdar uma pausa anterior do painel de evolução ou do tutorial.

O painel F1 usa um `CanvasLayer` próprio, `DebugLayer`, acima da camada da HUD. A correção permite ver e interagir com o debug mesmo com menus abertos; aumentar somente o `z_index` do painel na camada do jogo não resolveria essa sobreposição.

### XP sem dessincronização

`Player.grant_experience(element, amount)` credita primeiro o XP elemental e o XP de nível, deriva os níveis e só depois emite os sinais. `Main` salva e atualiza a HUD a partir de `progression_changed`.

```gdscript
# Main: uma recompensa completa por eliminação real.
player.grant_experience(element, amount)

# Player: os dois registros estão consistentes antes de qualquer sinal.
func grant_experience(element: String, amount: int) -> void:
	if amount <= 0:
		return
	if element_xp.has(element):
		element_xp[element] += amount
	var gained_levels := apply_level_xp(amount)
	notify_progression_changed(gained_levels)
```

XP de nível é acumulado até 400, sem gasto. O saldo elemental continua crescendo depois desse limite. `purchase()` mantém o nome interno, mas representa aplicar XP em um card. A UI usa exclusivamente evolução/aprimoramento. Métodos e caminhos internos anteriores foram mantidos para minimizar mudanças em referências e saves.

### Tentativas e navegação

`start_wave()` centraliza a limpeza de entidades, vida, recargas, status, timers e contador da tentativa. `clear_runtime_entities()` retira nós da árvore antes de `queue_free()`, impedindo que alvos/projéteis antigos permaneçam acessíveis durante o restante do frame.

| Estado | Morte / Retry / Troca de wave |
|---|---|
| XP de nível e nível | Preservados |
| XP elemental disponível e evoluções | Preservados |
| Cargas de essência restantes | Preservadas |
| Cargas consumidas por Q | Continuam consumidas |
| Bônus ativo, projéteis, efeitos e recargas | Limpos |
| Vida | Restaurada ao iniciar a nova tentativa |
| Eliminações e contatos da tentativa | Zerados |
| Elemento escolhido | Preservado, se desbloqueado |

Só `reset_all_progress()`, acessível após confirmação no debug, apaga o progresso. A morte não dispara uma sequência silenciosa de retries: o jogador recebe ações claras de recuperação.

A conclusão é verificada no controlador, fora do sinal de morte do inimigo. Apenas `killed_by_attack` incrementa a meta. O desbloqueio ocorre mesmo em Farmar, mas esse modo permanece na wave atual; Avançar permite entrar manualmente na wave liberada.

### Detector de dificuldade

Valores exportados em `Main`:

| Parâmetro | Padrão | Comportamento |
|---|---:|---|
| `farm_hint_defeats` | 2 | Orientação explícita após derrotas na mesma wave. |
| `farm_hint_stall_seconds` | 22 s | Sugere farm sem eliminações, havendo inimigos ativos, após a abertura da wave. |
| `farm_hint_damage_window` | 8 s | Janela móvel de dano recebido. |
| `farm_hint_damage_ratio` | 45% | Queda de vida que aciona a dica. |
| `farm_hint_cooldown` | 45 s | Evita repetição insistente da dica. |

A mensagem durante o combate dura 14 s, tem botão de ação e opção de dispensar, sem pausar ou navegar automaticamente. Na Wave 1 recomenda evolução e nova tentativa; nas demais, oferece voltar uma wave e farmar. Completar a wave limpa suas derrotas consecutivas. Os tempos consideram segundos de simulação, inclusive quando o debug acelera o jogo.

### Elementos e combate

| Elemento | Dano base | Recarga | Alcance | Papel |
|---|---:|---:|---:|---|
| Fogo | 28 | 1,8 s | 330 px | Dano; evoluções de múltiplos alvos, queimadura e explosão. |
| Água | 18 | 1,15 s | 310 px | Lentidão; evoluções de afogamento, onda e congelamento. |
| Terra | 34 | 2,4 s | 290 px | Atordoamento de 1 s; evoluções de lama, tremor e vulnerabilidade. |
| Ar | 12 | 0,65 s | 350 px | Ataques rápidos e repulsão; evoluções de ricochete, tufão e propagação. |

Os timers individuais continuam presentes, mas `action_timer` preserva a cadência do último disparo ao trocar de elemento. O disparo múltiplo atinge até 2/3/4 **alvos diferentes** por ataque, um projétil por alvo. Sem essa evolução, o ataque base lança um projétil.

Ar agora empurra 18 px por ataque base, e a distância acompanha o multiplicador de recarga: com Recarga 3, 9 px a cada 0,325 s. Assim, o recuo médio teórico permanece perto de 27,7 px/s, abaixo da aproximação inicial de 40–52 px/s. Isso não é uma garantia sobre toda combinação de status; os controles de Água/Terra e evoluções ainda produzem sinergias intencionais.

## 3. Cenas, nós e Inspector

### `Main.tscn`

Mantém `Main`, `Background`, `GroundTile01` a `GroundTile06` e `Player`. A HUD continua sendo criada por `build_hud()`. **Não crie uma segunda HUD manualmente**, pois isso duplicaria os controles.

Na árvore **Remote**, confira:

```text
Main/HUD/Interface/XPProgress
Main/HUD/Interface/WaveProgress
Main/HUD/Interface/Actions
Main/HUD/Interface/Collect
Main/HUD/Interface/Bonus
Main/HUD/Interface/Elements
Main/HUD/Interface/FarmHint
Main/HUD/CampaignMenu
Main/HUD/EvolutionPanel
Main/DebugLayer/DebugPanel
```

Esses caminhos são nomes de nós, não uma lista de conexões a criar. Todos os sinais da HUD são conectados pelo script. O painel de evolução e o tutorial usam `PROCESS_MODE_ALWAYS` para receber entrada durante a pausa; o combate permanece pausável.

**Inspector de DebugLayer:** durante a execução, selecione **Remote → Main → DebugLayer** e confira **Layer = 20**. O `DebugPanel` deve estar dentro dessa camada e continuar recebendo entrada durante a pausa. Pressione F1 com a HUD visível e com Evolução de XP aberta para conferir a sobreposição e os cliques.

**Inspector de Main:** ajustar os grupos `Ritmo das waves`, `Atributos e recompensas` e `Ajuda para farm`. Os arrays usam ordem Água, Terra, Fogo, Ar, Equilíbrio; seus índices representam a região dentro do ciclo, e a wave real mantém numeração crescente.

### `Enemy.tscn`

Dois nós foram acrescentados na cena e já vêm configurados:

| Nó | Tipo | Conferência no Inspector |
|---|---|---|
| `ElementIcon` | Sprite2D | Position `(-38, -96)`, Scale `(0.38, 0.38)`. Textura definida pelo script conforme o elemento. |
| `ElementName` | Label | Offsets `(-34, -122, 34, -104)`, tamanho da fonte 13, alinhamento central. |

O `Main` substitui `max_health`, `speed`, `contact_damage` e `element` ao gerar um inimigo. Para balancear waves, ajuste o `Main`; os padrões da cena isolada não são o valor final da campanha.

### `Player.tscn`, `ShopPanel.tscn` e `TutorialPanel.tscn`

Não exigem reconstrução manual. Os scripts atualizados preservam as referências das cenas. Em Player, confira os parâmetros de dano/alcance/recarga e o novo empurrão padrão de Ar, 18 px. No painel de evolução/tutorial, confirme **Process > Mode = Always**; as cenas e scripts já definem isso.

### Project Settings

`Display > Window`: viewport 960 × 540; stretch `canvas_items`; aspect `keep`. A escolha mantém a arena lógica constante em 16:9 e em janelas maiores. Teste também em 1280 × 720 e 1920 × 1080 no editor da apresentação.

## 4. Checklist de aceite no editor

- [ ] Iniciar com save novo: objetivo e combate automático claros; nenhum botão de tiro manual é necessário.
- [ ] Confirmar a revelação gradual: Wave 1, boas-vindas/Fogo; Wave 2, progresso; Wave 3, essências; Wave 4, modo e navegação.
- [ ] Sofrer a primeira derrota e tentar novamente: receber a dica de Evolução de XP. Sem derrota, receber essa dica na Wave 3.
- [ ] Zerar progresso com o tutorial aberto e com Evolução de XP aberta: voltar ao menu sem pausa presa e reiniciar as etapas na Wave 1.
- [ ] Fechar/reabrir o jogo durante o tutorial: preservar as etapas já vistas e apresentar as próximas na wave correspondente.
- [ ] Abrir F1 durante o combate, tutorial e Evolução de XP: painel visível acima da HUD, com controles clicáveis.
- [ ] Concluir Wave 1 sem evolução, verificando que o primeiro saldo de XP foi acumulado.
- [ ] Jogar Wave 2 com Fogo básico e depois com evolução; observar aumento gradual de exigência.
- [ ] Com a navegação já apresentada pelo tutorial, voltar da Wave 2 para a 1, ver Farmar ativado e XP preservado.
- [ ] Com a navegação visível, confirmar Voltar indisponível na Wave 1 e Avançar indisponível para uma wave bloqueada.
- [ ] Concluir uma wave em Farmar: repetir e liberar Avançar, sem trocar automaticamente de modo.
- [ ] Morrer com XP parcial e no nível máximo: barras e saldos corretos; retry zera apenas a tentativa.
- [ ] Gastar Q e morrer: cargas gastas não voltam; cargas restantes são mantidas.
- [ ] Pressionar E longe de um cristal: nada é coletado; pressionar perto: exatamente uma carga por cristal.
- [ ] Pressionar Q com 0/1/2 cargas: não ativa; com 3: dano ×2 por 5 s; pressionar durante o bônus não gasta novamente.
- [ ] Confirmar os rótulos e as cores base de E/Q em todos esses estados.
- [ ] Abrir P/Esc: combate congela; cards, categorias, foco e fechamento continuam funcionando.
- [ ] Aplicar um card: efeito e custo exatos; XP de nível não diminui. Card sem XP explica quanto falta.
- [ ] Trocar 1/2/3/4 rapidamente: seleção muda, sem disparos instantâneos fora da cadência.
- [ ] Disparo múltiplo: com um alvo, um projétil; com vários alvos, respeita nível do card e alvos distintos.
- [ ] Inimigo encosta: vida cai, mas XP e eliminações não aumentam.
- [ ] Duas derrotas na mesma wave, pouca eliminação e queda rápida de vida: dica de recuperação clara e dispensável.
- [ ] Fechar/reabrir o jogo: XP, evoluções, maior wave, seleção e cargas restaurados.
- [ ] Carregar save anterior: nenhum progresso perdido e navegação disponível.
- [ ] Conferir contraste, acentos, hover/foco, icons, flashes, fades e ausência de sobreposição nas resoluções da apresentação.
- [ ] Reexportar o preset Web após o aceite no editor; verificar que a versão publicada usa o novo PCK.

## 5. Relação com os documentos de design

O conceito de combate automático, progressão por waves, quatro papéis elementais e aprimoramento foi preservado. O pedido atual e o playtesting orientam a nomenclatura de XP e os controles de navegação.

Os documentos iniciais também descrevem chefes, melee, cura/escudo de Água, loadouts e Resources `.tres`, além de haver referências diferentes ao número de slots. Esses sistemas não estavam implementados na base e não fazem parte desta correção de playtesting. A interface descreve apenas as mecânicas presentes; esta entrega não deve ser apresentada como implementação integral de todos os itens do GDD original.

Resultados executados e limites de validação estão em [VALIDACAO.md](VALIDACAO.md).
