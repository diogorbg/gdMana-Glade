#!/usr/bin/env bash
# Roda as cenas de teste automáticas em paralelo, no headless, e mostra um resumo.
# Uso: bash testes/rodarTodos.sh [nome...]   (ex.: Godette Mobs; sem nome, todas)
# GODOT=<binário> troca o executável. Sai com 1 se alguma falhar.

cd "$(dirname "$0")/.." || exit 1
GODOT=${GODOT:-godot}
# o que vem depois de -- vai como argumento da cena
TODAS=(testeGodette testePagina testeSalvar testeInventario testeLoja testeMagias testeMobs testeArea testeChat testeJogadores testeRedeLocal testeSemServidor testeCliente testeCliente--rede)

cenas=()
if (($#)); then
	for c in "${TODAS[@]}"; do
		for filtro in "$@"; do [[ ${c,,} == *${filtro,,}* ]] && { cenas+=("$c"); break; }; done
	done
else
	cenas=("${TODAS[@]}")
fi
((${#cenas[@]})) || { echo "nenhuma cena com: $*"; exit 1; }

logs=$(mktemp -d "${TMPDIR:-/tmp}/gdmana-testes.XXXXXX")
antes=$(git status --porcelain 2>/dev/null)
inicio=$(date +%s.%N)

for c in "${cenas[@]}"; do
	(
		s=$(date +%s.%N)
		"$GODOT" --headless --path . "res://testes/${c%%--*}.tscn" $([[ $c == *--* ]] && echo "-- --${c#*--}") >"$logs/$c.log" 2>&1
		echo "$? $(echo "$(date +%s.%N) - $s" | bc)" >"$logs/$c.fim"
	) &
done
echo "rodando ${#cenas[@]} cena(s)..."
wait

falhou=0
for c in "${cenas[@]}"; do
	read -r rc tempo <"$logs/$c.fim"
	resumo=$(sed 's/\x1b\[[0-9;]*m//g' "$logs/$c.log" | grep -E 'cenário\(s\)|verificação\(ões\) ok|falha\(s\)' | tail -1)
	vazou=$(grep -cE 'leaked|still in use at exit' "$logs/$c.log")
	# o erro corta a função no meio: as verificações dali em diante somem, e o resumo sai "ok"
	erros=$(sed 's/\x1b\[[0-9;]*m//g' "$logs/$c.log" | grep -A1 'SCRIPT ERROR')
	if ((rc != 0)) || [[ -z $resumo || -n $erros ]]; then
		falhou=1; marca='FALHOU'
	else
		marca='ok'
	fi
	printf '%-7s %-18s %5.1fs  %s\n' "$marca" "$c" "$tempo" "${resumo:-(sem resumo, saída $rc)}"
	[[ -n $erros ]] && head -10 <<<"$erros" | sed 's/^/        /'
	((vazou)) && printf '        %s: %d aviso(s) de vazamento na saída\n' "$c" "$vazou"
done
printf 'total: %.1fs  (logs em %s)\n' "$(echo "$(date +%s.%N) - $inicio" | bc)" "$logs"

[[ $(git status --porcelain 2>/dev/null) != "$antes" ]] && echo 'atenção: o git status mudou (reimportação?)'
exit $falhou
