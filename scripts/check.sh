#!/usr/bin/env bash
set -euo pipefail

if ! command -v jq >/dev/null 2>&1; then
  echo "erro: jq não encontrado; instale jq para rodar scripts/check.sh" >&2
  exit 2
fi

cd "$(git rev-parse --show-toplevel)"

failures=0
fail() {
  echo "$1: $2" >&2
  failures=$((failures + 1))
}

# 1. JSON válido em todo arquivo versionado ou pronto para versionar (sem ignorados).
json_count=0
while IFS= read -r f; do
  [ -z "$f" ] && continue
  json_count=$((json_count + 1))
  if ! jq empty "$f" >/dev/null 2>&1; then
    fail "$f:1" "JSON inválido"
  fi
done < <(git ls-files --cached --others --exclude-standard -- '*.json')

# 2. Frontmatter e nome em skills/*/SKILL.md e agents/*.md.
skill_count=0
agent_count=0
check_frontmatter() {
  local file="$1" expected_name="$2"
  if [ "$(sed -n '1p' "$file")" != "---" ]; then
    fail "$file:1" "frontmatter ausente (a linha 1 deve ser ---)"
    return
  fi
  local close
  close=$(awk 'NR>1 && /^---$/ {print NR; exit}' "$file")
  if [ -z "$close" ]; then
    fail "$file:1" "frontmatter sem fechamento (---)"
    return
  fi
  local header name desc
  header=$(sed -n "2,$((close - 1))p" "$file")
  name=$(printf '%s\n' "$header" | sed -n 's/^name:[[:space:]]*//p' | head -1)
  desc=$(printf '%s\n' "$header" | sed -n 's/^description:[[:space:]]*//p' | head -1)
  if [ -z "$name" ]; then
    fail "$file:1" "frontmatter sem 'name:' não vazio"
  elif [ "$name" != "$expected_name" ]; then
    fail "$file:1" "name '$name' diferente do esperado '$expected_name'"
  fi
  if [ -z "$desc" ]; then
    fail "$file:1" "frontmatter sem 'description:' não vazio"
  fi
}

while IFS= read -r f; do
  [ -z "$f" ] && continue
  skill_count=$((skill_count + 1))
  check_frontmatter "$f" "$(basename "$(dirname "$f")")"
done < <(find skills -mindepth 2 -maxdepth 2 -name SKILL.md 2>/dev/null | sort)

while IFS= read -r f; do
  [ -z "$f" ] && continue
  agent_count=$((agent_count + 1))
  check_frontmatter "$f" "$(basename "$f" .md)"
done < <(find agents -maxdepth 1 -name '*.md' 2>/dev/null | sort)

# 3. Nenhum placeholder de template.
while IFS= read -r line; do
  [ -z "$line" ] && continue
  file="${line%%:*}"
  rest="${line#*:}"
  lineno="${rest%%:*}"
  fail "$file:$lineno" "placeholder de template [TODO"
done < <(grep -rn --include='*.md' -F '[TODO' skills agents 2>/dev/null || true)

# 4. Termos proibidos, com escopo. Linha com <!-- check:allow --> é ignorada.
# scan <regex> <motivo> <modo: i|s> <caminho>...
scan() {
  local pattern="$1" reason="$2" mode="$3"; shift 3
  local -a opts=(-rn -E)
  [ "$mode" = "i" ] && opts+=(-i)
  local line file rest lineno
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    case "$line" in *'check:allow'*) continue ;; esac
    file="${line%%:*}"
    rest="${line#*:}"
    lineno="${rest%%:*}"
    fail "$file:$lineno" "$reason"
  done < <(grep "${opts[@]}" -e "$pattern" "$@" 2>/dev/null || true)
}

scan 'npm run|npm test|\.nvmrc' "termo específico de projeto proibido (npm/.nvmrc)" i agents skills/run-spec
scan 'watson|corvus|ownerId|apps/api|v2/' "termo específico de projeto proibido" i agents skills
scan '\b[a-z]+Cents\b' "termo específico de projeto proibido (*Cents)" s agents skills

# 5. Todo marcador {{nome}} dos templates está documentado na skill lodge-repo.
if [ -d templates ]; then
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    file="${line%%:*}"
    rest="${line#*:}"
    lineno="${rest%%:*}"
    marker="${rest#*:}"
    if ! grep -qF -- "$marker" skills/lodge-repo/SKILL.md 2>/dev/null; then
      fail "$file:$lineno" "marcador $marker não documentado em skills/lodge-repo/SKILL.md"
    fi
  done < <(grep -rnoE --include='*.tmpl' '\{\{[a-z_]+\}\}' templates 2>/dev/null || true)
fi

# 6. Contrato do modo headless: arquivos obrigatórios e invariantes dos exemplos.
headless_schema="schemas/result.schema.json"
for required_file in docs/headless.md "$headless_schema" agents/spec-reviewer-heavy.md; do
  [ -e "$required_file" ] || fail "$required_file:1" "arquivo do contrato headless ausente"
done

# Campos obrigatórios e enums vêm do próprio schema, para não duplicar a regra aqui.
if [ -f "$headless_schema" ] && [ -d schemas/examples ]; then
  headless_required=$(jq -c '.required' "$headless_schema")
  headless_finding_required=$(jq -c '.["$defs"].finding.required' "$headless_schema")
  headless_enums=$(jq -c '{
    kind: .properties.kind.enum,
    verdict: .properties.verdict.enum,
    severity: .["$defs"].finding.properties.severity.enum,
    code: .["$defs"].error.properties.code.enum
  }' "$headless_schema")

  # Cada problema sai como "âncora<TAB>motivo"; a âncora é o trecho do JSON usado para achar a linha.
  headless_check='
    def out(a; m): [a, m] | @tsv;
    . as $d
    | ($req[] as $k | select(($d | has($k)) | not) | out("\"\($k)\":"; "campo obrigatório ausente: \($k)")),
      (if $d.schema_version != 1 then out("\"schema_version\":"; "schema_version deve ser 1") else empty end),
      (if ($enums.kind | any(. == $d.kind)) | not then out("\"kind\":"; "kind fora do enum: \($d.kind)") else empty end),
      (if ($enums.verdict | any(. == $d.verdict)) | not then out("\"verdict\":"; "verdict fora do enum: \($d.verdict)") else empty end),
      (if $d.verdict == "error" and $d.error == null then out("\"error\":"; "verdict error exige error não nulo") else empty end),
      (if $d.verdict != "error" and $d.error != null then out("\"error\":"; "error deve ser null quando verdict não é error") else empty end),
      (if $d.error != null and (($enums.code | any(. == $d.error.code)) | not)
         then out("\"error\":"; "error.code fora do enum: \($d.error.code)") else empty end),
      (($d.findings // [])[] as $f
        | ($freq[] as $k | select(($f | has($k)) | not) | out("\"findings\":"; "achado sem campo obrigatório: \($k)")),
          (if ($enums.severity | any(. == $f.severity)) | not
             then out("\"findings\":"; "severity fora do enum: \($f.severity)") else empty end),
          (if $f.blocking != ($f.severity == "critical" or $f.severity == "high")
             then out("\"id\": \"\($f.id)\""; "blocking deve ser true só para critical e high (achado \($f.id))") else empty end)
      ),
      (if $d.verdict == "approved" and ([($d.findings // [])[] | select(.blocking == true)] | length) > 0
         then out("\"verdict\":"; "approved com achado bloqueante") else empty end),
      (if $d.verdict == "changes_requested" and ([($d.findings // [])[] | select(.blocking == true)] | length) == 0
         then out("\"verdict\":"; "changes_requested sem achado bloqueante") else empty end)
  '

  while IFS= read -r f; do
    [ -z "$f" ] && continue
    # JSON inválido já foi reportado no item 1.
    jq empty "$f" >/dev/null 2>&1 || continue
    if ! problems=$(jq -r --argjson req "$headless_required" --argjson freq "$headless_finding_required" \
      --argjson enums "$headless_enums" "$headless_check" "$f" 2>/dev/null); then
      fail "$f:1" "exemplo com estrutura que não permite avaliar as invariantes"
      continue
    fi
    while IFS=$'\t' read -r anchor msg; do
      [ -z "$anchor" ] && continue
      lineno=$(grep -n -m1 -F -- "$anchor" "$f" 2>/dev/null | cut -d: -f1 || true)
      [ -n "$lineno" ] || lineno=1
      fail "$f:$lineno" "$msg"
    done <<< "$problems"
  done < <(find schemas/examples -maxdepth 1 -name '*.json' 2>/dev/null | sort)
fi

if [ "$failures" -gt 0 ]; then
  echo "falhou: $failures problema(s) em $skill_count skills, $agent_count agents, $json_count json" >&2
  exit 1
fi

echo "ok: $skill_count skills, $agent_count agents, $json_count json"
