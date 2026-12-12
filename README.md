# slurmmjr

Submit and inspect jobs on Linux with Bash and your site's Slurm commands on
`PATH`. WSL also needs a configured Slurm client with access to the cluster.
Run `slurmmjr --help` for the full command list.

## Submit a job

```bash
slurmmjr sbatch 'my job.sh' -- --mem=4G --time=2:00:00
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
slurmmjr sintx 4 --time=00:30:00
slurm-sintx --srun --ntasks=1 --pty bash
slurmmjr sintx --salloc --nodes=1
slurm-squeue --states=RUNNING
```

The default uses ROC's `sintx --ntasks=2 --nodes=1`. Supply the task count
first to override it, followed by site options. Where `sintx` is unavailable,
explicitly select `--srun` or `--salloc`. These forward only the arguments you
supply. Choose resources, partition and account according to site policy.
`slurmmjr squeue` runs `squeue -u "$USER"` with your additional options.

## Migrating from setupmjr

The names `slurm-sbatch`, `slurm-sintx` and `slurm-squeue` remain available as
symlinks to `slurmmjr`. Existing job scripts can keep their command lines.
Tools reading old flat submission logs should use the per-attempt directories
above. The wrapper leaves `.gitignore` unchanged. To exclude local logs,
add `/_tmp/log/sbatch/` to the repository's `.git/info/exclude` yourself.

Run `./test.sh` from a checkout to exercise both entrypoints with fake
scheduler commands, without submitting jobs.

## Install or upgrade

From v0.2.0 the executable is `slurmmjr`. Replace calls to `slurm-utils` with
`slurmmjr`. The older hyphenated helper names still work. If you installed
v0.1.0, use setupmjr to migrate its links or review and move them aside before
following the direct installation steps. Remove the old `slurm-utils` link only
if you recognise it as your own previous installation.

On Linux (including WSL), use Bash and GNU coreutils. Check `setupmjr --help` first.
If your build lists `--slurmmjr`, run `setupmjr install --slurmmjr`.
For a direct
installation without sudo, run this from a login node with GitHub access.
Use the same steps with a newer release tag to upgrade.

```bash
(
  set -eu
  bin="$HOME/.local/bin"
  mkdir -p "$bin"
  stage=$(mktemp -d "$bin/.slurmmjr.XXXXXXXX")
  trap 'rm -rf "$stage"' EXIT
  cd "$stage"
  url=https://github.com/MiguelRodo/slurmmjr/releases/download/v0.2.0
  for file in slurmmjr checksums.txt; do
    curl -fsSL "$url/$file" -o "$file"
  done
  sha256sum --check --strict checksums.txt
  target=.slurmmjr-$(sha256sum slurmmjr | cut -d' ' -f1)
  for cmd in slurmmjr slurm-sbatch slurm-sintx slurm-squeue; do
    if [[ -e "$bin/$cmd" || -L "$bin/$cmd" ]]; then
      link=$(readlink "$bin/$cmd" || true)
      if [[ $cmd == slurmmjr && $link =~ ^\.slurmmjr-[a-f0-9]{64}$ ]] ||
         [[ $cmd != slurmmjr && $link == slurmmjr ]]; then
        continue
      fi
      echo "Review existing $bin/$cmd before installing" >&2
      exit 1
    fi
  done
  chmod 755 slurmmjr
  if [[ -e "$bin/$target" || -L "$bin/$target" ]]; then
    [[ -f "$bin/$target" && ! -L "$bin/$target" && -x "$bin/$target" ]] || exit 1
    cmp slurmmjr "$bin/$target"
    rm slurmmjr
  else
    ln -T slurmmjr "$bin/$target"
    rm slurmmjr
  fi
  ln -s "$target" slurmmjr
  mv -T slurmmjr "$bin/slurmmjr"
  for cmd in slurm-sbatch slurm-sintx slurm-squeue; do
    [[ -L "$bin/$cmd" ]] || ln -s slurmmjr "$bin/$cmd"
  done
)
export PATH="$HOME/.local/bin:$PATH"
```

The executable is a single architecture-independent Bash file. Old versions
remain under their hidden digest names. Use setupmjr to migrate unmodified
legacy scripts or move existing files aside after reviewing them.

## Maintainers

Run `bash test.sh` with the bundled fake commands. To publish a changed
executable, run **Test and release** on `main` from GitHub Actions. Enter the
next patch, minor or major version as `X.Y.Z`. After tests pass, the workflow
publishes `slurmmjr` and `checksums.txt` together under `vX.Y.Z`.
Pushes and pull requests only run tests.
