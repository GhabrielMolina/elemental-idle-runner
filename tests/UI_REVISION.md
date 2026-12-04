# Regressão da revisão de HUD, F1 e tutorial

Executado com Godot **4.7.2.stable.official.ed1daf0bf**:

```bash
python tests/run_tests.py --godot /usr/local/bin/godot
```

Resultado: **266 verificações aprovadas**, nenhuma falha, retorno 0 e nenhum
erro de script ou do motor. O wrapper usou um diretório temporário de save.

## Cobertura desta revisão

- F1 pelo input do viewport, inclusive durante a pausa do tutorial; camada do
  debug acima da HUD; cliques de mouse no debug sobre a HUD e sobre o backdrop
  do painel de Evolução.
- Tutorial progressivo: boas-vindas e Fogo na Wave 1; XP/progresso na Wave 2;
  Evolução sem derrota prévia e coleta/bônus na Wave 3; navegação/farm na Wave 4.
- Dica de Evolução após a primeira derrota e nova tentativa; fila de dicas
  retomada somente depois de fechar os cards; rótulos fixos de E/Q.
- Saves parciais nas Waves 1/2 preservando a HUD ainda limitada, save completo
  mantendo os recursos apresentados e retorno a uma wave sem repetir as dicas.
- Reset com Evolução aberta a partir de pausa anterior e reset durante uma dica;
  ambos permitem começar novamente pela Wave 1 sem pausa ou dicas antigas presas.
- Dica de dificuldade na Wave 1 sem botão de Evolução ainda bloqueada; retorno
  para farm antes da Wave 4 com `Retomar avanço` acessível. Sair desse farm permite
  avançar por conclusão e mantém as lições das Waves 3/4 na ordem normal.
- Regressões existentes de combate, XP, navegação, coleta, bônus, morte e
  retângulos da HUD/cards continuaram aprovadas.

## Geometria observada

Medidas após os passes de layout, no viewport lógico de 960 × 540:

| Controle | Posição (x, y) | Tamanho (largura × altura) |
| --- | --- | --- |
| XPProgress | 14, 14 | 300 × 96 |
| WaveProgress | 326, 14 | 300 × 96 |
| Actions | 638, 14 | 252 × 96 |
| Botão F1 | 902, 14 | 44 × 36 |
| Painel Q, pendente/pronto/ativo | 732, 470 | 214 × 58 |
| Status Q pendente/pronto (`1 / 3`, `3 / 3`) | 865, 502 | 23 × 16 |
| Status Q ativo (`×2 · 5.0 s`) | 853, 502 | 46 × 16 |

Os três painéis superiores terminam em **Y = 110**, sem crescimento dos
Containers além dos 96 px planejados. Actions termina em X = 890 e F1 começa
em X = 902, deixando 12 px entre eles. O botão Q e seu status permanecem dentro
do painel nos três estados, preservando o rótulo `Q — Bônus`.

A execução foi headless: verifica estado, input e geometria dos controles, mas
não substitui a inspeção de tipografia, ícones, animações e contraste no editor
e no export. As simulações opcionais de balanceamento não foram repetidas nesta
revisão restrita à interface e ao tutorial.
