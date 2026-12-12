# slurm-utils

Submit and inspect jobs on Linux with Bash and your site's Slurm commands on
`PATH`. WSL also needs a configured Slurm client with access to the cluster.
Run `slurm-utils --help` for the full command list.

## Submit a job

```bash
slurm-utils sbatch 'my job.sh' -- --mem=4G --time=2:00:00
slurm-sbatch -l 'my logs' -n array.sh -- --array=1-20
```

Run from the intended submission directory. The wrapper passes options after
`--` to `sbatch`, then adds `-o` for job output and the absolute script path.
It leaves the working directory alone. Use a directory visible on compute
nodes. The default is `_tmp/log/sbatch/<script-name>/` with the final extension
and characters other than letters, digits, hyphens and underscores removed
from the name. Use `-l` or `--log-dir` to change the base directory and `-n` or
`--no-sub-dir` to omit the script name. Use `-d` or `--debug` to print the command.

Each attempt gets a private, unique `run_*` directory containing the script
snapshot (`script`), Bash-quoted invocation with its working directory (`command`),
and the native `stdout`, `stderr` and exit `status`. The command references the
original script. Keep secrets out of scripts and arguments.

The wrapper returns the submission status. Slurm may still queue or fail the
job. On success the wrapper prints a prospective output path. It recognises
standard and `--parsable` job IDs, including cluster names. For machine-readable
output use the record's `stdout`. Unknown responses leave `%j` for Slurm to
expand. With `--array` or `-a` on the command line or in a `#SBATCH` directive,
the pattern uses [Slurm's array ID and task index](https://slurm.schedmd.com/job_array.html)
(`%A_%a`). Replace `%a` with the index of interest when reading a task log.

## Interactive sessions and queue

```bash
slurm-sintx
slurm-utils sintx 4 --time=00:30:00
slurm-sintx --srun --ntasks=1 --pty bash
slurm-utils sintx --salloc --nodes=1
slurm-squeue --states=RUNNING
```

The default uses ROC's `sintx --ntasks=2 --nodes=1`. Supply the task count
first to override it, followed by site options. Where `sintx` is unavailable,
explicitly select `--srun` or `--salloc`. These forward only the arguments you
supply. Choose resources, partition and account according to site policy.
`slurm-utils squeue` runs `squeue -u "$USER"` with your additional options.

## Migrating from setupmjr

The names `slurm-sbatch`, `slurm-sintx` and `slurm-squeue` remain available as
symlinks to `slurm-utils`. Existing job scripts can keep their command lines.
Tools reading old flat submission logs should use the per-attempt directories
above. The wrapper leaves `.gitignore` unchanged. To exclude local logs,
add `/_tmp/log/sbatch/` to the repository's `.git/info/exclude` yourself.

Run `./test.sh` from a checkout to exercise both entrypoints with fake
scheduler commands, without submitting jobs.

## Install or upgrade

On Linux (including WSL), use Bash and GNU coreutils. With setupmjr's
HPC release installer, run `setupmjr install --slurm-utils`. For a direct
installation without sudo, run this from a login node with GitHub access.
Use the same steps with a newer release tag to upgrade.

```bash
(
  set -eu
  bin="$HOME/.local/bin"
  mkdir -p "$bin"
  stage=$(mktemp -d "$bin/.slurm-utils.XXXXXXXX")
  trap 'rm -rf "$stage"' EXIT
  cd "$stage"
  url=https://github.com/MiguelRodo/slurm-utils/releases/download/v0.1.0
  for file in slurm-utils checksums.txt; do
    curl -fsSL "$url/$file" -o "$file"
  done
  sha256sum --check --strict checksums.txt
  target=.slurm-utils-$(sha256sum slurm-utils | cut -d' ' -f1)
  for cmd in slurm-utils slurm-sbatch slurm-sintx slurm-squeue; do
    if [[ -e "$bin/$cmd" || -L "$bin/$cmd" ]]; then
      link=$(readlink "$bin/$cmd" || true)
      if [[ $cmd == slurm-utils && $link =~ ^\.slurm-utils-[a-f0-9]{64}$ ]] ||
         [[ $cmd != slurm-utils && $link == slurm-utils ]]; then
        continue
      fi
      echo "Review existing $bin/$cmd before installing" >&2
      exit 1
    fi
  done
  chmod 755 slurm-utils
  mv -T slurm-utils "$bin/$target"
  ln -s "$target" slurm-utils
  mv -T slurm-utils "$bin/slurm-utils"
  for cmd in slurm-sbatch slurm-sintx slurm-squeue; do
    [[ -L "$bin/$cmd" ]] || ln -s slurm-utils "$bin/$cmd"
  done
)
export PATH="$HOME/.local/bin:$PATH"
```

The executable is a single architecture-independent Bash file. Old versions
remain under their hidden digest names. Use setupmjr to migrate unmodified
legacy scripts or move existing files aside after reviewing them.
Run `bash test.sh` to test with fake commands. Releases use semantic version
tags and publish the tested executable and its SHA-256 checksums.
