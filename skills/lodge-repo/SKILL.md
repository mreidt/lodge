---
name: lodge-repo
description: "Prepara um repositório para o fluxo do Lodge: detecta as stacks pelos manifestos, monta o contrato de comandos de validação a partir do que existe de fato e gera AGENTS.md, CLAUDE.md, docs/specs/EXECUCAO.md e .claude/settings.json. Em repositório vazio, sugere a stack pelo objetivo do projeto e gera uma spec de scaffold. Nunca sobrescreve arquivo existente sem confirmação. Gatilhos: preparar repositório, configurar lodge, bootstrap do AGENTS.md, lodge-repo, iniciar fluxo de specs."
---

# lodge-repo

Prepara o repositório atual para o fluxo `spec-generator` → `spec-hardener` → `run-spec`. Esta skill escreve arquivos, mas **nunca commita**.

## Templates e marcadores

Os modelos ficam em `templates/` do plugin. Cada marcador `{{nome}}` usado neles é preenchido assim:

| Marcador | Valor |
|---|---|
| `{{projeto}}` | Nome do projeto (padrão: nome da pasta da raiz do repositório). |
| `{{stack}}` | Repositório com código: descrição curta das stacks detectadas e da estrutura de pastas observada. Repositório vazio: a stack escolhida e o motivo em uma linha. |
| `{{idioma_ui}}` | Idioma da UI e das mensagens ao usuário final (padrão: pt-BR). |
| `{{comandos}}` | Tabela `Chave \| Comando` com as sete chaves do contrato. |
| `{{stack_nome}}` | Só repositório vazio: nome curto da stack escolhida, como aparece em `stacks.md` (ex.: `Astro + TypeScript + Tailwind`). |
| `{{data}}` | Só repositório vazio: data de hoje no formato AAAA-MM-DD. |
| `{{ferramentas}}` | Só repositório vazio: ferramentas da stack escolhida, resolvidas na escolha (manifesto, tipos, lint, testes), em texto curto. A skill copia a coluna `Ferramentas` do perfil escolhido em `stacks.md`; o plugin não é referenciado pela spec gerada. |

Arquivos de template: `AGENTS.md.tmpl`, `CLAUDE.md.tmpl`, `EXECUCAO.md.tmpl`, `scaffold-spec.md.tmpl`. Tabela de perfis de stack: `stacks.md`, nesta pasta.

## Contrato de comandos

As sete chaves, sempre nesta ordem: `format:check`, `lint`, `typecheck`, `test`, `test:integration`, `e2e`, `validate`. A interface é o código de saída (0 passa). Valores possíveis: o comando, `n/a (<motivo>)` ou `pendente`.

## Fluxo

1. **Raiz do repositório.** Rode `git rev-parse --show-toplevel`. Fora de um repositório git, pare e sugira `git init`. Trabalhe sempre a partir dessa raiz.
2. **Arquivos existentes.**
   - `AGENTS.md` existe: **não sobrescreva**. Compare com `templates/AGENTS.md.tmpl`, mostre as seções e as chaves do contrato que faltam e proponha um diff. Aplique só com confirmação explícita.
   - `CLAUDE.md` existe: se não apontar para o `AGENTS.md`, proponha acrescentar a linha de `templates/CLAUDE.md.tmpl`, também só com confirmação.
   - `docs/specs/EXECUCAO.md` existe: não toque.
   - `.claude/settings.json` existe: valide agora com `jq empty .claude/settings.json`, **antes de qualquer escrita em qualquer arquivo**. JSON inválido: pare tudo e reporte, sem escrita parcial. Se `enabledPlugins` ou `extraKnownMarketplaces` existir e não for objeto (`jq -e '(.enabledPlugins // {} | type) == "object" and (.extraKnownMarketplaces // {} | type) == "object"'`), também pare e reporte.
   - A confirmação explícita vale para os três arquivos existentes: `AGENTS.md`, `CLAUDE.md` e `.claude/settings.json`.
3. **Detectar stacks** pelos manifestos e lockfiles, com a mesma tabela de detecção do `run-spec` (`Cargo.toml`, `package.json`, `pyproject.toml`, `go.mod`, `Makefile`/`justfile`). Monorepos podem ter várias stacks: junte os comandos de cada uma. Nenhum manifesto encontrado: é um repositório vazio. Não siga os passos 4 a 7 deste fluxo; siga a seção **Fluxo de repositório vazio** abaixo.
4. **Montar a tabela de comandos a partir do que existe de fato:**
   - `package.json`: scripts existentes, com o gerenciador indicado pelo lockfile (`pnpm-lock.yaml`, `yarn.lock`, `bun.lockb`, senão o padrão do ecossistema).
   - `Makefile`/`justfile`: alvos existentes.
   - `pyproject.toml`, `Cargo.toml`, `go.mod`: ferramentas realmente configuradas.
   - Comando que não existe vira `pendente`. **Nunca invente um comando.**
   - Linguagem em que o build já checa tipos: `typecheck` recebe `n/a (coberto pelo build)`.
5. **Presets de referência** (para conferir o que foi detectado, não para preencher às cegas):

   | Stack | format:check | lint | typecheck | test |
   |---|---|---|---|---|
   | TS/Node | script `format:check` | script `lint` | script `typecheck` | script `test` |
   | Python | `ruff format --check` se configurado | `ruff check` se configurado | `mypy` se configurado | `pytest` |
   | Rust | `cargo fmt --check` | `cargo clippy --all-targets -- -D warnings` | n/a (coberto pelo build) | `cargo test` |
   | Go | `gofmt -l .` (falha se listar algo) | `go vet ./...` | n/a (coberto pelo build) | `go test ./...` |

   Um preset só entra na tabela se o projeto realmente o suporta (ferramenta configurada ou script existente). Divergência entre preset e detecção: prevalece o que existe no projeto; cite a divergência ao usuário.
6. **Perguntar só o que faltar, em uma única rodada**: nome do projeto (padrão: nome da pasta), idioma da UI (padrão: pt-BR) e correções na tabela de comandos. Mostre a tabela proposta junto.
7. **Gerar** (só o que não existe, ou o que o usuário confirmou alterar):
   - `AGENTS.md` a partir do template, preenchendo os marcadores. Mantenha o comentário HTML de `## Regras de domínio`.
   - `CLAUDE.md` e `docs/specs/EXECUCAO.md` a partir dos templates, se não existirem (crie `docs/specs/` se preciso).
   - `.claude/settings.json` com o marketplace e o plugin:

     ```json
     {
       "extraKnownMarketplaces": {
         "lodge": { "source": { "source": "github", "repo": "mreidt/lodge" } }
       },
       "enabledPlugins": { "lodge@lodge": true }
     }
     ```

     Antes de gravar, confira as chaves na documentação de settings do Claude Code (`extraKnownMarketplaces` e `enabledPlugins`); se a documentação divergir, use a da documentação e avise o usuário.

     Regras para `settings.json`:
     - Não existe: crie com o conteúdo acima.
     - Existe (já validado no passo 2): gere a mescla num arquivo temporário, **sem tocar no original**, com `jq -s '.[1] * .[0]' .claude/settings.json novo.json > settings.mesclado.json`. A ordem `.[1] * .[0]` faz o valor existente prevalecer sobre o novo (por exemplo, um `enabledPlugins."lodge@lodge": false` ou um `extraKnownMarketplaces.lodge` que o usuário já tem). Mostre o diff entre o original e o mesclado e só substitua o original depois de confirmação explícita. Sem confirmação, descarte o temporário.
     - O JSON novo não pode conter arrays, porque o `*` do `jq` substitui arrays inteiros em vez de mesclá-los.
8. **Não commite.** Termine listando os arquivos criados ou alterados e as chaves do contrato que ficaram `pendente`.

## Fluxo de repositório vazio

Usado só quando o passo 3 não encontra manifesto. Os passos 1 e 2 continuam valendo (raiz do git e arquivos existentes). Nenhum passo deste fluxo cria tooling.

1. **Objetivo.** Pergunte, em texto livre, o que vai ser o projeto. Nome do projeto (padrão: nome da pasta) e idioma da UI (padrão: pt-BR) seguem o passo 6 do fluxo de código: pergunte-os na mesma rodada só se o usuário quiser outros valores.
2. **Perfil e stack.** Mapeie o objetivo para um perfil da tabela de `stacks.md`. Proponha a stack padrão, o motivo em uma linha e as alternativas. Aceite outra stack digitada pelo usuário. Objetivo que não bate com nenhum perfil: pergunte a stack diretamente. Não avance sem a stack confirmada.
3. **AGENTS.md.** Gere a partir de `templates/AGENTS.md.tmpl`:
   - `{{stack}}` com a stack escolhida e o motivo;
   - `{{comandos}}` com as sete chaves do contrato, **todas** como `pendente`.

   Se `AGENTS.md` já existe, aplique a regra do passo 2: não sobrescreva e só altere com confirmação explícita.
4. **Spec de scaffold.** Gere `docs/specs/<NN>-scaffold.md` a partir de `templates/scaffold-spec.md.tmpl`, preenchendo `{{projeto}}`, `{{stack}}`, `{{stack_nome}}`, `{{ferramentas}}` e `{{data}}`. A spec gerada não pode citar arquivos do plugin: todo o conteúdo necessário vai inline. A spec traz `## Perfil de execução` próprio: `format:check`, `lint`, `typecheck`, `test:integration` e `e2e` ficam `n/a (repositório sem manifesto; o Bloco 1 cria o tooling)`, e `test` e `validate` usam `test -f AGENTS.md && test -f docs/specs/EXECUCAO.md`. Decisão: sem esse perfil, o `run-spec` para em `verificar` e `testar` vazios, então o scaffold travaria no primeiro uso. O `AGENTS.md` continua com as sete chaves `pendente`. `<NN>` é o próximo número livre em `docs/specs/`: sem nenhum `docs/specs/NN-*`, use `01`; com `01-*` existente, use `02`, e assim por diante. Crie `docs/specs/` se preciso. Nunca sobrescreva uma spec existente.
5. **Nenhum gerador.** Não rode `npm create`, `cargo init`, `uv init` nem equivalente. A skill escreve só os arquivos dos passos 3 e 4.
6. **Termine** listando os arquivos criados ou alterados e as chaves `pendente`. Informe o caminho da spec de scaffold e peça para revisá-la com `/lodge:spec-hardener` antes de rodar `/lodge:run-spec`. Não commite.
