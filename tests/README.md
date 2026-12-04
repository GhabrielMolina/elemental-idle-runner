# Testes de regressão e de balanceamento

Os testes usam as cenas e os scripts do jogo no Godot 4. Não dependem de GUT,
plugins, serviços externos ou pacotes Python.

## Executar

Na pasta do projeto, com Python 3 e Godot 4 disponíveis:

```bash
python tests/run_tests.py --godot godot
python tests/run_tests.py --godot godot --balance
```

No Windows, informe o executável do Godot, se ele não estiver no PATH:

```powershell
py tests/run_tests.py --godot "C:\Godot\Godot_v4.7.2-stable_win64_console.exe" --balance
```

O comando importa os SVGs e as cenas antes de rodar os testes. A saída termina
com `REGRESSION_RESULT` e, com `--balance`, `BALANCE_RESULT`; cada objeto JSON
contém o resultado e as falhas. O processo retorna código diferente de zero
quando alguma expectativa não é satisfeita.

## Proteção dos saves

O wrapper cria uma pasta temporária e usa `XDG_DATA_HOME` no Linux e `APPDATA`
no Windows. Antes de instanciar `Main`, os testes conferem o caminho que o Godot
resolveu para `user://`. Se esse caminho não estiver dentro da pasta de testes,
eles encerram sem carregar nem salvar progresso. Não execute os `.gd` diretamente
sobre o perfil de uso normal. Em plataformas que não aceitem esses diretórios,
o bloqueio é intencional; use Linux/Windows para essa execução automatizada.

## Cobertura

- Voltar/Avançar, primeiro desbloqueio, limites e avanço único por conclusão.
- XP de nível e elemental no mesmo evento; gasto exato; saldo no nível máximo;
  leitura e escrita de save; preservação durante troca de wave e derrota.
- `E` fora e dentro do alcance, incluindo duas chamadas no mesmo frame.
- `Q` com carga insuficiente, consumo de três essências, ativação única e duração.
- Tiro automático respeitando recarga; impacto único; frame longo; alvo morto;
  remoção imediata de entidades ao trocar/reiniciar.
- Troca de elemento respeitando a cadência do ataque anterior, distribuição do
  Disparo múltiplo entre alvos distintos e empurrão do Ar proporcional à recarga.
- Queimadura preservando os ticks em frames longos e Tufão detectando todo o
  segmento percorrido sem acertar duas vezes ou ultrapassar o alcance.
- Contato inimigo não conta como eliminação e permite reposição da wave.
- Abertura/fechamento do painel de Evolução, preservação de pausa anterior e
  presença de todos os cards.
- Derrota, nova tentativa e reset completo explícito, incluindo sincronização do HUD.
- Dicas por perda rápida de HP, tempo sem eliminações com inimigos presentes e
  derrotas consecutivas; duração, intervalo entre dicas e ação de voltar/farmar.
- Migração de saves anteriores, saneamento de níveis/saldos, navegação depois da
  Wave 5 e crescimento dos atributos na transição entre ciclos.
- Retângulos do HUD e dos cards, limites dos seus rótulos e escala lógica estável
  em uma janela maior. Essas verificações não são uma inspeção dos pixels renderizados.
- Destruição da cena com passes de layout pendentes, sem callbacks retomando uma
  instância já liberada.

## Provas de balanceamento

`balance_probe.gd` roda o combate real com seeds 7, 42 e 2026, em 60 frames
simulados por segundo. `--fixed-fps 60` elimina a espera de relógio, sem multiplicar
o delta do jogo. Cada cenário dura no máximo 180 segundos simulados e não usa
coleta, bônus, troca ativa de elemento nem comandos de debug durante o combate.

Os cenários com evolução aplicam os aprimoramentos pelo método de evolução real
e verificam o orçamento. As duas comparações principais são Wave 1 sem progresso
anterior e Wave 2 com/sem Disparo múltiplo + Queimadura. Wave 3 com/sem os mesmos
aprimoramentos verifica o ponto em que evoluir passa a ser necessário e se a
passagem cabe no orçamento de XP disponível. Wave 5 mostra o efeito
dos aprimoramentos em uma região posterior. A saída informa tempo, menor HP,
contatos, eliminações, nível e XP elemental restante.

Essas simulações verificam a curva e as regras; tipografia, recortes, animações,
conforto dos atalhos, sensação de ritmo e compreensão das dicas ainda exigem
playtesting visual no editor e no export de destino.
