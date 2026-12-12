# Modo headless do Lodge

Contrato único das skills de revisão (`spec-hardener` e `post-implementation-review`) quando rodam sem humano na conversa, por exemplo a partir de um orquestrador que chama `claude -p`. Quem chama lê apenas o JSON de resultado; o texto no chat é para leitura humana.

## Ativação

O modo headless liga quando os argumentos da skill contêm a palavra `headless`. Sem ela, o comportamento interativo atual fica intacto.

## Argumentos comuns

Formato `chave=valor`, separados por espaço.

| Argumento | Padrão | Uso |
|---|---|---|
| `headless` | — | liga o modo |
| `saida=<caminho>` | `.lodge/result.json` | JSON de resultado, relativo à raiz do repositório |
| `rodada=<N>` | `1` | rodada atual, inteiro ≥ 1 |
| `max_rodadas=<M>` | `3` | limite de rodadas, inteiro ≥ 1 |
| `modelo=<opus\|sonnet>` | `opus` | modelo do `spec-reviewer-heavy` |

Os argumentos específicos de cada skill (`spec`, `base`) ficam na seção headless de cada uma.

## Regras do modo headless

Valem para todas as skills.

1. **Nunca perguntar.** Todo ponto que hoje pergunta ao usuário vira um código de erro ou segue uma regra documentada.
2. **Apagar o resultado anterior.** Ao iniciar, apagar o arquivo de `saida`, se existir. Assim o chamador nunca lê o resultado de uma execução anterior quando a atual morre no meio.
3. **Sempre terminar escrevendo o JSON**, inclusive em erro. Escrever num arquivo temporário no mesmo diretório e renomear com `mv`, para nunca haver JSON pela metade.
4. **Proibido**: `git push`, `gh`, merge, troca de branch, `--no-verify`, `--amend` e `reset`.
5. **Commitar só o que a skill criou ou alterou**, com `git add <caminhos>` explícito, nunca `-A`. O arquivo de `saida` e o diretório dele nunca são commitados.
6. **Árvore suja no início**: se `git status --porcelain` mostrar qualquer entrada fora do diretório de `saida`, terminar com `error` e código `dirty_worktree`, sem fazer nada.
7. **O resumo em texto continua no chat**, mas o JSON é a única fonte para o chamador.

## Regra de rodadas

- `rodada > max_rodadas` → `invalid_arguments`.
- Cada skill define o que faz quando `rodada == max_rodadas` e ainda haveria trabalho. Nesse caso marca `round_limit_reached: true` no resultado.

## Códigos de erro

| Código | Quando |
|---|---|
| `invalid_arguments` | argumento ausente, malformado ou fora da faixa (inclui `rodada > max_rodadas`) |
| `dirty_worktree` | árvore suja no início (regra 6) |
| `spec_not_found` | o caminho da spec não existe ou não foi informado quando exigido |
| `base_not_found` | a branch ou commit `base` não existe |
| `reviewer_unavailable` | o `spec-reviewer-heavy` não rodou nem com o fallback para Sonnet |
| `commit_failed` | o commit da skill falhou |
| `internal` | qualquer outra falha da execução |

## Resultado

O JSON segue `schemas/result.schema.json`. Exemplos válidos em `schemas/examples/`.

Invariantes:

- `error` é `null` se e só se `verdict` é diferente de `error`.
- `blocking` é `true` exatamente para `critical` e `high`.
- `approved` se e só se nenhum achado tem `blocking: true`. Vale para `approved` e `changes_requested` (este exige ao menos um achado bloqueante). Em `error` a regra não se aplica: a lista de achados pode estar vazia.
- `error` é o terceiro veredito: a falha da própria execução não se confunde com "o código tem problemas".
