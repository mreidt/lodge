<p align="center">
  <img src="docs/assets/logo.png" alt="Logo do Lodge: um castor" width="320">
</p>

<h1 align="center">Lodge</h1>

<p align="center">Plugin do Claude Code com o fluxo de specs: gerar, endurecer, executar bloco a bloco, revisar o código pronto e preparar repositórios com <code>AGENTS.md</code>.</p>

## O que é

O Lodge transforma um pedido de feature em PRs revisados, com o mesmo método em qualquer repositório e em qualquer stack.

- **Spec antes do código.** A spec é dividida em blocos pequenos e independentes. Cada bloco declara o problema, o estado atual do código, a solução, o risco e os critérios de aceite.
- **Um bloco por vez, com revisão.** Cada bloco é implementado por um agent dimensionado pelo risco: Haiku nos de risco Baixo ou Médio, Sonnet nos de risco Alto. Depois, outro agent revisa o bloco contra a spec, em modo somente leitura. O bloco volta para correção até ser aprovado, e só então os testes rodam.
- **Um PR por fase.** Fases dependentes viram PRs empilhados. O merge fica sempre com um humano.
- **Comandos de validação explícitos.** Os comandos vêm de um contrato no `AGENTS.md` de cada repositório e não são escritos no texto dos agents.

```
pedido ─▶ spec-generator ─▶ spec-hardener ─▶ run-spec ─▶ PR por fase ─▶ post-implementation-review
                                              │
                               implementar ─▶ revisar ─▶ testar   (por bloco, até aprovar)
```

## O que o Lodge traz

| Skill | Comando | Para que serve |
|---|---|---|
| `lodge-repo` | `/lodge:lodge-repo` | Prepara um repositório: detecta as stacks pelos manifestos e gera `AGENTS.md`, `CLAUDE.md`, `docs/specs/EXECUCAO.md` e `.claude/settings.json`. Em repositório vazio, sugere a stack pelo objetivo do projeto e gera uma spec de scaffold. |
| `spec-generator` | `/lodge:spec-generator` | Analisa o código e os pedidos de feature e produz uma spec dividida em blocos independentes, com dependências e paralelismo. |
| `spec-hardener` | `/lodge:spec-hardener` | Faz uma segunda passada numa spec recém-gerada: confere cada bloco contra o código real e aponta lacunas. Aceita modo `headless`. |
| `run-spec` | `/lodge:run-spec` | Executa uma fase ou a spec inteira bloco a bloco, com implementador, revisor e loop de correção até aprovação. |
| `post-implementation-review` | `/lodge:post-implementation-review` | Revisa o código que um agente escreveu depois de implementar uma spec ou um trabalho ad hoc, e pode gerar uma spec de correção. Aceita modo `headless`. |

Agents usados pelo `run-spec`: `spec-implementer-light` (Haiku, risco Baixo ou Médio), `spec-implementer-heavy` (Sonnet, risco Alto), `spec-reviewer` (Sonnet, somente leitura), `spec-test-runner` (Haiku, somente leitura) e `spec-pr-creator` (Haiku).

Agent usado pelo `spec-hardener` e pelo `post-implementation-review`: `spec-reviewer-heavy` (Opus, somente leitura). É a revisão final da spec ou do PR. Com `modelo=sonnet`, roda em Sonnet; se a chamada em Opus falhar, repete uma vez em Sonnet.

## Instalação

Pelo marketplace local, a partir do clone deste repositório:

```
/plugin marketplace add ~/workspace/lodge
/plugin install lodge@lodge
```

Pelo GitHub:

```
/plugin marketplace add mreidt/lodge
/plugin install lodge@lodge
```

Depois da instalação, as skills aparecem com o prefixo `lodge:` (por exemplo, `/lodge:run-spec`).

## Atualização

Para o marketplace local, atualize o clone (`git pull` em `~/workspace/lodge`) e atualize o marketplace:

```
/plugin marketplace update lodge
```

Para o marketplace do GitHub, a atualização traz a versão publicada na branch padrão. A versão do plugin fica em `.claude-plugin/plugin.json`; uma atualização só é percebida pelo Claude Code quando essa versão muda. Se o comando acima não existir na sua versão do Claude Code, use o menu `/plugin` para atualizar o marketplace `lodge`.

## Uso

1. Num repositório com código, rode `/lodge:lodge-repo` para gerar `AGENTS.md`, `CLAUDE.md`, `docs/specs/EXECUCAO.md` e `.claude/settings.json`. Nenhum arquivo existente é sobrescrito sem confirmação.
2. Gere a spec com `/lodge:spec-generator` e endureça-a com `/lodge:spec-hardener`. A spec fica em `docs/specs/<NN-slug>.md`.
3. Execute com `/lodge:run-spec <caminho-da-spec>`, informando a fase ou a spec inteira.
4. Ao terminar um bloco ou uma fase, revise o código com `/lodge:post-implementation-review` quando quiser uma segunda leitura.

## Modo headless

`spec-hardener` e `post-implementation-review` rodam sem humano na conversa quando os argumentos contêm `headless`. Um chamador (por exemplo, um orquestrador que usa `claude -p`) lê só o JSON de resultado, gravado no caminho `saida`:

```
claude -p "/lodge:spec-hardener headless spec=docs/specs/02-foo.md"
claude -p "/lodge:post-implementation-review headless base=main spec=docs/specs/02-foo.md rodada=1 max_rodadas=3"
```

Ciclo recomendado para o chamador, na branch do PR:

1. revisar o PR;
2. com `fix_spec_path`, implementar a spec de correção na mesma branch, com o mecanismo do próprio chamador;
3. fazer push;
4. revisar de novo com `rodada+1`;
5. ao receber `round_limit_reached` ou `error`, escalar para um humano.

O contrato completo (argumentos, regras, códigos de erro e invariantes do JSON) está em [`docs/headless.md`](docs/headless.md). O schema do resultado está em `schemas/result.schema.json`, com exemplos em `schemas/examples/`.

Push, comentários no PR e merge são responsabilidade do chamador: as skills nunca fazem nenhum dos três. O diretório de `saida` (padrão `.lodge/`) deve estar no `.gitignore` do repositório alvo, para o JSON nunca ser commitado.

## Contrato de comandos

O `run-spec` não adivinha comandos de validação. Ele lê, nesta ordem:

1. A seção `## Perfil de execução` da própria spec, ou `## Comandos`. Se a spec e o `AGENTS.md` definem a mesma chave, vale a spec.
2. A seção `## Comandos de validação` do `AGENTS.md` (tabela `Chave | Comando`).

As chaves são:

| Chave | Uso |
|---|---|
| `format:check` | formatação (parte de `verificar`) |
| `lint` | análise estática (parte de `verificar`) |
| `typecheck` | checagem de tipos (parte de `verificar`) |
| `test` | testes unitários (`testar`) |
| `test:integration` | testes de integração (`testes_extras`) |
| `e2e` | ponta a ponta (`testes_extras`) |
| `validate` | validação antes do PR (`validar`) |

`n/a (<motivo>)` pula a chave. `pendente` significa que o comando ainda não existe. Chave ausente sem `n/a` faz o `run-spec` usar a detecção por manifesto e registrar essa escolha no plano; se `verificar` ou `testar` ficar sem comando, ele para e pergunta.

### Presets por linguagem

Quando o repositório está vazio, o `lodge-repo` sugere uma stack a partir do objetivo do projeto. A tabela completa está em `skills/lodge-repo/stacks.md`.

| Perfil | Padrão | Alternativas |
|---|---|---|
| Landing page / site de conteúdo | Astro + TypeScript + Tailwind, deploy estático | Next.js, HTML + Vite |
| SPA | React + Vite + TypeScript | — |
| API HTTP | Fastify + TypeScript + Zod | FastAPI (Python) |
| Worker / jobs | Node + TypeScript | Python |
| CLI | TypeScript (Node) | Python (Typer), Rust |
| Biblioteca | TypeScript | Python |

Em repositórios com código, a detecção segue o manifesto (`package.json`, `pyproject.toml`, `go.mod`, `Cargo.toml`), e o `lodge-repo` monta o contrato com os comandos que existem de fato.

## Migração das cópias anteriores

Antes do plugin, as skills de spec eram copiadas para `~/.claude/skills/`. Depois de instalar o plugin e confirmar que `/lodge:run-spec` e `/lodge:spec-generator` respondem, remova as cópias globais antigas:

```
rm -rf ~/.claude/skills/spec-generator ~/.claude/skills/spec-hardener ~/.claude/skills/post-implementation-review
```

Não remova antes de instalar o plugin, para não ficar sem as skills.

Repositórios que têm cópia local de `run-spec` e dos agents `spec-*` (caso do WatsonBrain) não migram por este README. A migração de cada um é uma spec própria naquele repositório: apagar `.claude/skills/run-spec` e `.claude/agents/spec-*` e declarar o Lodge em `.claude/settings.json`, com `extraKnownMarketplaces` e `enabledPlugins` (`lodge@lodge`). O `lodge-repo` faz essa mescla com confirmação.

## Desenvolvimento

- `scripts/check.sh` faz a verificação estrutural: JSON válido, frontmatter e nome de skills e agents, termos proibidos, marcadores de template e as invariantes dos exemplos do contrato headless. Dependência: `jq`.
- Convenções do repositório: `AGENTS.md`.
- Specs em `docs/specs/`, registro de execução em `docs/specs/EXECUCAO.md`.
