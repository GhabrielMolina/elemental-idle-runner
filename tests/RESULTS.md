# Resultado da validação da versão final

**Ambiente:** Godot `4.7.2.stable.official.ed1daf0bf`, Linux, execução headless,
Python 3, `user://` isolado em diretório temporário.

**Comando:**

```bash
python tests/run_tests.py --godot godot --balance
```

**Resultado:** 193 verificações de regressão aprovadas, 21 simulações concluídas,
nenhum erro de script ou de engine na execução final, código de saída `0`.
Os dados por cenário estão em [results.json](results.json).

## Combate real, sem intervenção

Cada linha reúne as seeds `7`, `42` e `2026`. O jogo foi executado em 60 frames
simulados por segundo, sem coleta de essências, bônus, troca de elemento ou
intervenção de debug durante o combate. O elemento escolhido foi Fogo.
Os tempos abaixo são do jogo; não são tempos de espera do teste.

| Cenário | XP elemental inicial | Evoluções aplicadas | Resultado nas 3 seeds | Tempo simulado | Menor HP observado |
| --- | ---: | --- | --- | --- | --- |
| Wave 1, perfil novo | 0 | Nenhuma | 3 conclusões; 8 eliminações | 49,30–50,30 s | 100/100 |
| Wave 2, sem evolução | 112 | Nenhuma | 3 conclusões; 10 eliminações | 75,22–82,92 s | 70–80/100 |
| Wave 2, evoluída | 112 | Disparo múltiplo 1 + Queimadura 1 | 3 conclusões; 10 eliminações | 54,53–56,12 s | 100/100 |
| Wave 3, sem evolução | 272 | Nenhuma | 3 derrotas; 1 eliminação por tentativa | 45,55–47,07 s | 0/100 |
| Wave 3, evoluída | 272 | Disparo múltiplo 1 + Queimadura 1 | 3 conclusões; 12 eliminações | 49,38–51,13 s | 100/100 |
| Wave 5, sem evolução | 400 | Nenhuma | 3 derrotas; 0 eliminações | 30,83–31,45 s | 0/100 |
| Wave 5, evoluída | 1.000 | Disparo múltiplo 2, Queimadura 2, Explosão 1, Alcance 1, Recarga 1 | 3 conclusões; 16 eliminações | 52,87–72,77 s | 52–84/100 |

Na Wave 1 foram obtidos `107`, `115` e `118` XP elemental nas três seeds.
O conjunto de evoluções das Waves 2 e 3 custa **100 XP**; o da Wave 5 custa **710 XP**.
Os aprimoramentos foram aplicados pelo método real de evolução, com verificação
de orçamento, antes do início de cada cenário.

A curva observada permite aprender nas duas primeiras waves, e os aprimoramentos
reduzem o tempo e o dano recebido. O perfil sem evolução encontra uma barreira
na Wave 3, quando já pode voltar e farmar nas waves anteriores. A mesma build de
100 XP supera a Wave 3 nos três testes, confirmando que a passagem é acessível
com os recursos obtidos anteriormente. As derrotas dos
perfis sem evolução são resultados de balanceamento esperados, e não falhas da
suíte de regressão. A Wave 5 evoluída ainda tem variação de dano e duração entre
seeds por causa da composição de inimigos e do ritmo de chegada.

## Regressões verificadas

Foram exercitados os fluxos de navegação e desbloqueio, morte/nova tentativa,
reset completo, preservação dos dois registros de XP, evolução elemental e geral,
salvamento no nível máximo e migração de saves anteriores. A navegação além da
Wave 5 e o aumento de HP na transição entre ciclos também passaram.

As verificações de combate incluem disparos únicos, alvos distintos no Disparo
múltiplo, recarga compartilhada durante troca de elemento, impacto idempotente,
frames longos, alvo já morto, ticks de queimadura e colisão pelo trajeto do Tufão.
O empurrão médio do Ar permanece limitado mesmo com Recarga no nível máximo.

Os testes de interação cobrem `E` dentro/fora de alcance e repetido no mesmo frame,
o requisito de três essências para `Q`, consumo único e duração do bônus, além
de abrir/fechar Evolução preservando uma pausa anterior. Dicas de farm foram
verificadas por HP caindo rápido, ausência de eliminações com inimigos presentes
e duas derrotas na mesma wave. A dica não pausa nem muda a wave automaticamente;
seu botão volta à wave anterior em modo de farm.

No layout foram conferidos os retângulos dos painéis e de todos os cards/rótulos
a `960×540`, a separação entre XP e wave e a conservação da área lógica ao mudar
a janela para `1280×720`. A regressão foi executada novamente após o ajuste final
de layout, incluindo destruir a cena enquanto os passes de layout da Evolução
ainda estavam pendentes; os callbacks são liberados sem erros.

## Limites desta validação

Três seeds e sete perfis não representam todas as combinações de evolução e
estratégias. O teste de retângulos não substitui inspeção dos pixels renderizados.
É necessário playtesting visual para avaliar fontes, contraste, animações,
sensação de ritmo, compreensão dos textos, teclado/mouse e o export de destino.
O wrapper oferece comandos para Windows, mas esta execução ocorreu em Linux.
