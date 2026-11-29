# nexus-dev init LANGUAGE [FOLDER]: set a project up with its tools, the Nix
# way: a flake.nix with a development shell and an .envrc, so the tools are
# there whenever you are in the folder (direnv) and nowhere else, at the
# versions this NexusOS was built with (no download when they are already here).
#   python node rust go java dotnet c cloud ml
#   (ml: Python with PyTorch, NumPy, pandas, scikit-learn, Matplotlib and
#   JupyterLab, from this NixOS's own build; an NVIDIA GPU's driver is on the
#   library path for CUDA wheels installed with pip)
# nexus-dev init [FOLDER] (or init auto [FOLDER]): look at the project's files
# (package.json, pyproject.toml, Cargo.toml, go.mod, pom.xml, *.csproj,
# CMakeLists.txt...) and set up every language it uses.
# nexus-dev db postgres|mysql|redis [stop]: a database for development, in a
# container (Podman) that only this computer can reach (127.0.0.1), with its
# data kept in a named volume between starts. The password is "dev".
set -eu
usage() { echo "nexus-dev init [python|node|rust|go|java|dotnet|c|cloud|ml|auto] [folder]" >&2
          echo "nexus-dev db postgres|mysql|redis [stop]" >&2; exit 2; }

if [ "${1:-}" = db ]; then
  kind="${2:-}"
  case "$kind" in
    postgres) image=docker.io/library/postgres:17; port=5432; data=/var/lib/postgresql/data; env="POSTGRES_PASSWORD=dev"
              url="postgresql://postgres:dev@127.0.0.1:5432/postgres" ;;
    mysql)    image=docker.io/library/mysql:8.4; port=3306; data=/var/lib/mysql; env="MYSQL_ROOT_PASSWORD=dev"
              url="mysql://root:dev@127.0.0.1:3306" ;;
    redis)    image=docker.io/library/redis:7; port=6379; data=/data; env=""
              url="redis://127.0.0.1:6379" ;;
    *) usage ;;
  esac
  name="nexus-$kind"
  if [ "${3:-}" = stop ]; then podman stop "$name" >/dev/null && echo "$kind stopped; its data stays (volume $name)."; exit 0; fi
  [ -z "${3:-}" ] || usage
  if podman container exists "$name"; then
    podman start "$name" >/dev/null
  else
    set -- run -d --name "$name" -p "127.0.0.1:$port:$port" -v "$name:$data"
    [ -z "$env" ] || set -- "$@" -e "$env"
    podman "$@" "$image" >/dev/null
  fi
  echo "$kind is running for this computer only: $url"
  echo "Stop it with: nexus-dev db $kind stop"
  exit 0
fi
[ "${1:-}" = init ] || usage
known="python node rust go java dotnet c cloud ml"
lang="${2:-auto}"; dir="${3:-.}"
# "nexus-dev init FOLDER": the language is worked out from the folder.
case " $known auto " in *" $lang "*) ;; *) if [ -z "${3:-}" ] && [ -d "$lang" ]; then dir="$lang"; lang=auto; fi ;; esac
has() { for f in "$@"; do [ -e "$dir/$f" ] && return 0; done; return 1; }
hasglob() { for f in "$dir"/$1; do [ -e "$f" ] && return 0; done; return 1; }
detect() {
  found=""
  has pyproject.toml requirements.txt setup.py setup.cfg Pipfile && found="$found python"
  has package.json && found="$found node"
  has Cargo.toml && found="$found rust"
  has go.mod && found="$found go"
  has pom.xml build.gradle build.gradle.kts && found="$found java"
  { has global.json || hasglob '*.csproj' || hasglob '*.fsproj' || hasglob '*.sln'; } && found="$found dotnet"
  { has CMakeLists.txt meson.build Makefile configure.ac || hasglob '*.c' || hasglob '*.cpp'; } && found="$found c"
  has main.tf terraform.tf Chart.yaml kustomization.yaml && found="$found cloud"
  if hasglob '*.ipynb' || grep -qsiE '^(torch|tensorflow|jax|scikit-learn|transformers)\b' "$dir/requirements.txt"; then
    rest=""; for l in $found; do [ "$l" = python ] || rest="$rest $l"; done   # ml brings its own Python
    found="$rest ml"
  fi
  echo "$found"
}
if [ "$lang" = auto ]; then
  langs=$(detect)
  if [ -z "$langs" ]; then
    echo "No project files found in $dir to tell the language from. Say which: nexus-dev init python (or node, rust, go, java, dotnet, c, cloud)." >&2
    exit 2
  fi
else
  langs="$lang"
fi
pkgs=""; hook=""
for l in $langs; do
  case "$l" in
    python) p="python3 python3Packages.pip python3Packages.virtualenv uv ruff pyright"; h='[ -d .venv ] || python -m venv .venv; . .venv/bin/activate' ;;
    node)   p="nodejs_22 pnpm typescript typescript-language-server"; h='' ;;
    rust)   p="cargo rustc rust-analyzer clippy rustfmt pkg-config openssl"; h='' ;;
    go)     p="go gopls golangci-lint"; h='' ;;
    java)   p="jdk21 maven gradle jdt-language-server"; h='' ;;
    dotnet) p="dotnet-sdk_8 omnisharp-roslyn"; h='export DOTNET_CLI_TELEMETRY_OPTOUT=1' ;;
    c)      p="gcc gnumake cmake ninja gdb pkg-config clang-tools"; h='' ;;
    cloud)  p="kubectl kubernetes-helm k9s awscli2 azure-cli google-cloud-sdk opentofu"; h='' ;;
    ml)     p="@mlpython uv ruff pyright"
            # shellcheck disable=SC2016  # written into flake.nix as it is, and expanded there
            h='export LD_LIBRARY_PATH=/run/opengl-driver/lib:$LD_LIBRARY_PATH; [ -d .venv ] || python -m venv --system-site-packages .venv; . .venv/bin/activate' ;;
    *) usage ;;
  esac
  for q in $p; do case " $pkgs " in *" $q "*) ;; *) pkgs="$pkgs $q" ;; esac; done
  [ -z "$h" ] || hook="${hook:+$hook; }$h"
done
lang=$(echo "$langs" | sed 's/^ *//; s/  */, /g')
mkdir -p "$dir"
cd "$dir"
if [ -e flake.nix ]; then echo "There is a flake.nix here already; nothing changed." >&2; exit 1; fi
list=""
for p in $pkgs; do
  case "$p" in
    @mlpython) list="$list (pkgs.python3.withPackages (ps: with ps; [ torch numpy pandas scikit-learn matplotlib jupyterlab ipykernel ]))" ;;
    *) list="$list pkgs.$p" ;;
  esac
done
cat > flake.nix <<NIX
{
  description = "A $lang project (made with nexus-dev)";
  # The nixpkgs this computer is built with (nix registry): no download for
  # tools that are already on it.
  inputs.nixpkgs.url = "nixpkgs";
  outputs = { self, nixpkgs }:
    let pkgs = nixpkgs.legacyPackages.x86_64-linux; in {
      devShells.x86_64-linux.default = pkgs.mkShell {
        packages = [$list ];
        shellHook = ''
          $hook
        '';
      };
    };
}
NIX
[ -e .envrc ] || echo "use flake" > .envrc
if [ -d .git ] || git rev-parse --git-dir > /dev/null 2>&1; then git add flake.nix .envrc 2>/dev/null || true; fi
direnv allow . 2>/dev/null || true
echo "Ready: the $lang tools are here whenever you are in $(pwd). Add more to flake.nix (packages = [ ... ]). The first time may take a moment."
