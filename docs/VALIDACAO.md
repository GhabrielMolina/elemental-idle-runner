# Validação e aceite

A implementação foi executada em **Godot 4.7.2**, Linux, usando as cenas reais em modo headless. A suíte está no próprio projeto e não exige plugins de teste.

O registro detalhado e os dados por seed estão em:

- [Resultado dos testes](../tests/RESULTS.md)
- [Dados JSON das simulações](../tests/results.json)
- [Instruções e cobertura](../tests/README.md)

## Comandos

```bash
python tests/run_tests.py --godot godot --balance
```

Para apenas importar e abrir o projeto pelo editor:

```bash
godot --editor --path .
```

O wrapper de testes cria uma pasta descartável para o save e encerra se o engine não resolver `user://` dentro desse diretório. Não é necessário apagar o progresso da partida para testar.

## Critérios aplicados

- O jogo precisa abrir/importar sem erros de script ou de engine, inclusive ao desmontar uma cena com ajustes de layout pendentes.
- A Wave 1 deve ser concluível por um perfil novo usando somente o ataque automático básico.
- A Wave 2 deve oferecer espaço para aprendizagem e melhorar perceptivelmente com uma evolução acessível ao saldo inicial.
- O perfil sem evolução deve encontrar uma necessidade real de aprimorar seus ataques nas waves seguintes.
- O saldo disponível deve ser salvo no mesmo evento da eliminação, inclusive após o nível máximo.
- Morte, troca de wave, pausa, coleta e bônus devem preservar seus contratos e não duplicar recompensas/entidades.
- Layouts devem caber na resolução lógica de 960 × 540 e manter seus limites ao ampliar a janela.

## Conferência visual ainda necessária

A geometria foi verificada por retângulos de controles, mínimos de containers e dimensões dos textos. Não foi possível renderizar capturas neste ambiente; portanto, esses testes não comprovam contraste percebido, qualidade da animação nem sensação de ritmo.

No editor da apresentação, conferir:

1. `Main/HUD/Interface`: margens entre XP, wave, ações, elementos e E/Q.
2. Menu inicial e instruções: o painel inicial tem 510 × 452, centrado em (225, 44); o texto longo de instruções deve rolar sem deslocar o botão de retorno.
3. `Main/HUD/EvolutionPanel`: cards, foco, hover, custo, saldo e texto do efeito em todas as categorias.
4. `Enemy/ElementIcon` e `Enemy/ElementName`: símbolo e nome acima da barra, sem recorte durante hit/morte.
5. Mudança de elemento, coleta, bônus, derrota, retorno para farm e transição de mapa.
6. Teclado e mouse em 960 × 540, 1280 × 720 e na resolução final da apresentação.
7. O export Web depois de gerar novamente o `.pck` com templates compatíveis com a versão do editor.

O checklist funcional completo está em [IMPLEMENTACAO_FINAL.md](IMPLEMENTACAO_FINAL.md). As simulações documentadas são uma base reproduzível para o ajuste; não representam todas as combinações possíveis de evolução e estratégia.
