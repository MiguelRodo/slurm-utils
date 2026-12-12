#!/usr/bin/env bash
set -euo pipefail
root=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp" PATH="$tmp:$PATH" USER=fixture
unset SBATCH_ARRAY_INX
for cmd in slurm-utils slurm-sbatch slurm-sintx slurm-squeue; do
    ln -s "$root/slurm-utils" "$tmp/$cmd"
done
cat > "$tmp/sbatch" <<'FAKE'
#!/usr/bin/env bash
set -eu
if [[ ${0##*/} != sbatch ]]; then
    printf '<%s>' "${0##*/}" "$@"
    exit 0
fi
[[ $PWD == "$HOME/work dir" ]]
printf '%s\n' "$@" > "$(dirname "${@: -2:1}")/args"
echo "${RESPONSE-Submitted batch job 424242}"
echo "scheduler diagnostic" >&2
exit "${STATUS:-0}"
FAKE
chmod +x "$tmp/sbatch"
for cmd in sintx srun salloc squeue; do ln -s sbatch "$tmp/$cmd"; done
mkdir -p "$tmp/work dir/.git"
cd "$tmp/work dir"
echo keep > .gitignore
printf '#!/bin/bash\necho hello\n' > 'my job.sh'
slurm-sbatch 'my job.sh' -- --job-name 'test job' > first &
pid=$!
slurm-utils sbatch 'my job.sh' -- --job-name 'test job' > second
wait "$pid"
[[ $(<.gitignore) == keep ]]
runs=(_tmp/log/sbatch/myjob/run_*)
[[ ${#runs[@]} == 2 ]]
for run in "${runs[@]}"; do
    cmp 'my job.sh' "$run/script"
    printf '%s\n' --job-name 'test job' -o "$PWD/$run/run_%j_out.txt" "$PWD/my job.sh" | cmp - "$run/args"
    grep -Fq 'test\ job' "$run/command"
    grep -Fq "$run/run_424242_out.txt" first second
    [[ $(<"$run/status") == 0 ]]
done

RESPONSE='123;roc' slurm-utils sbatch -d -n -l 'log dir' 'my job.sh' -- --parsable --array=1-3 > array
grep -Fq 'run_123_%a_out.txt' array
grep -Fq 'run_%A_%a_out.txt' 'log dir'/run_*/args
printf '#!/bin/bash\n#SBATCH -a 0-9\n' > array.sh
slurm-sbatch array.sh > array
grep -Fq 'run_424242_%a_out.txt' array
RESPONSE='warning 100' slurm-sbatch 'my job.sh' > unknown
grep -Fq 'run_%j_out.txt' unknown

status=0
STATUS=17 RESPONSE=rejected slurm-sbatch --no-sub-dir --log-dir "$PWD/fail" 'my job.sh' > out 2> err || status=$?
[[ $status == 17 && $(<out) == rejected ]]
grep -q 'scheduler diagnostic' err
cmp out fail/run_*/stdout
grep -q 'scheduler diagnostic' fail/run_*/stderr
grep -qx 17 fail/run_*/status
if slurm-sbatch -l 2>/dev/null; then exit 1; fi

[[ $(slurm-sintx) == '<sintx><--ntasks=2><--nodes=1>' ]]
[[ $(slurm-utils sintx 4 --account team) == '<sintx><--ntasks=4><--nodes=1><--account><team>' ]]
[[ $(slurm-sintx --srun --pty bash) == '<srun><--pty><bash>' ]]
[[ $(slurm-sintx --salloc -N2) == '<salloc><-N2>' ]]
[[ $(slurm-squeue --format 'a b') == '<squeue><-u><fixture><--format><a b>' ]]
