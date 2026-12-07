unset DOCKER_HOST
export WINDOWS_USER=$USER
export CONTAINER_SHARE_HOME=$HOME

# mount args for crunner/cssh; arrays keep paths with spaces intact, but arrays can't be exported,
# so only functions sourced into this shell can see them
CONTAINER_SHARE_ARGS=()
CONTAINER_SHARE_SSH=()
[[ -d "$CONTAINER_SHARE_HOME"/tmp ]] && CONTAINER_SHARE_ARGS+=(-v "$(realpath "$CONTAINER_SHARE_HOME"/tmp):/host:rw")
[[ -f "$CONTAINER_SHARE_HOME"/.bashrc ]] && CONTAINER_SHARE_ARGS+=(-v "$(realpath "$CONTAINER_SHARE_HOME"/.bashrc):/etc/bash.bashrc:ro")
[[ -d "$CONTAINER_SHARE_HOME"/.bashrc.d ]] && CONTAINER_SHARE_ARGS+=(-v "$(realpath "$CONTAINER_SHARE_HOME"/.bashrc.d):/etc/bashrc.d:ro")
[[ -f "$CONTAINER_SHARE_HOME"/.bash_aliases ]] && CONTAINER_SHARE_ARGS+=(-v "$(realpath "$CONTAINER_SHARE_HOME"/.bash_aliases):/etc/bash.bash_aliases:ro")
[[ -f "$CONTAINER_SHARE_HOME"/.bash_functions ]] && CONTAINER_SHARE_ARGS+=(-v "$(realpath "$CONTAINER_SHARE_HOME"/.bash_functions):/etc/bash.bash_functions:ro")
[[ -f "$CONTAINER_SHARE_HOME"/.gitconfig ]] && CONTAINER_SHARE_ARGS+=(-v "$(realpath "$CONTAINER_SHARE_HOME"/.gitconfig):/etc/gitconfig:ro")
[[ -f "$CONTAINER_SHARE_HOME"/.config/starship.toml ]] && CONTAINER_SHARE_ARGS+=(-v "$(realpath "$CONTAINER_SHARE_HOME"/.config/starship.toml):/etc/starship.toml:ro" -e STARSHIP_CONFIG=/etc/starship.toml)
[[ -d "$CONTAINER_SHARE_HOME"/.ssh ]] && CONTAINER_SHARE_SSH=(-v "$(realpath "$CONTAINER_SHARE_HOME"/.ssh):$CONTAINER_SHARE_HOME/.ssh:ro")
[[ -n $DISPLAY ]] && command -v xhost >/dev/null 2>&1 && xhost +SI:localuser:"$USER" >/dev/null 2>&1

########################################################################
# global
########################################################################
export CONTAINER_ENGINE=podman
export DBX_CONTAINER_MANAGER=$CONTAINER_ENGINE
export DBX_CONTAINER_IMAGE="docker.io/library/debian:stable-slim"
export DBX_CONTAINER_ALWAYS_PULL="0"
export DBX_NON_INTERACTIVE="0"

# If you're using just podman, you could uncomment this to have
# docker/podman clients work more cleanly together.
#
# command -v podman >/dev/null 2>&1 && \
#   [[ -n "$UID" ]] && \
#   [[ -e "/run/user/$UID/podman/podman.sock" ]] && \
#   export DOCKER_HOST="unix:///run/user/$UID/podman/podman.sock"
#
# Or, for macOS with podman machine:
#
# command -v podman >/dev/null 2>&1 && \
#   [[ -e "$HOME/.local/share/containers/podman/machine/podman-machine-default/podman.sock" ]] && \
#   export DOCKER_HOST="unix://$HOME/.local/share/containers/podman/machine/podman-machine-default/podman.sock"

########################################################################
# aliases and helper functions for docker / podman
########################################################################

# fill the named array with -i, plus -t only when stdin and stdout are both terminals,
# so these functions still work when piped or redirected. it fills an array instead of
# printing because inside $(...) stdout is a pipe and the -t 1 test would always fail.
function ctty_args() {
  local -n _ctty_out="$1"
  _ctty_out=(-i)
  [[ -t 0 && -t 1 ]] && _ctty_out+=(-t)
  return 0
}

########################################################################
# media
########################################################################

# ffmpeg (mwader/static-ffmpeg or linuxserver/ffmpeg) containerized
function ffmpegc() {
  local DIR="$(pwd)"
  local -a TTY_ARGS
  ctty_args TTY_ARGS

  local CONTAINER_PUID=0
  local CONTAINER_PGID=0
  if [[ "$CONTAINER_ENGINE" != "podman" ]]; then
    CONTAINER_PUID=$(id -u)
    CONTAINER_PGID=$(id -g)
  fi

  if cis 2>/dev/null | grep -q mwader/static-ffmpeg >/dev/null 2>&1; then
    $CONTAINER_ENGINE run "${TTY_ARGS[@]}" --rm \
      -u $CONTAINER_PUID:$CONTAINER_PGID \
      --security-opt label=disable \
      -v "$DIR:$DIR:rw" \
      -w "$DIR" \
      mwader/static-ffmpeg "$@"

  elif cis 2>/dev/null | grep -q linuxserver/ffmpeg >/dev/null 2>&1; then
    $CONTAINER_ENGINE run "${TTY_ARGS[@]}" --rm \
      -e PUID=$CONTAINER_PUID \
      -e PGID=$CONTAINER_PGID \
      --security-opt label=disable \
      -v "$DIR:$DIR:rw" \
      -w "$DIR" \
      linuxserver/ffmpeg "$@"

  else
    echo "Please pull either mwader/static-ffmpeg or linuxserver/ffmpeg" >&2
  fi
}
function ffmpegd() { CONTAINER_ENGINE=docker ffmpegc "$@"; }
function ffmpegp() { CONTAINER_ENGINE=podman ffmpegc "$@"; }

# yt-dlp (mmguero/yt-dlp) containerized
function ytdlpc() {
  local DIR="$(pwd)"
  local -a TTY_ARGS
  ctty_args TTY_ARGS

  local CONTAINER_PUID=0
  local CONTAINER_PGID=0
  if [[ "$CONTAINER_ENGINE" != "podman" ]]; then
    CONTAINER_PUID=$(id -u)
    CONTAINER_PGID=$(id -g)
  fi

  $CONTAINER_ENGINE run "${TTY_ARGS[@]}" --rm \
    -e PUID=$CONTAINER_PUID \
    -e PGID=$CONTAINER_PGID \
    --security-opt label=disable \
    -v "$DIR:$DIR:rw" \
    -w "$DIR" \
    --pull=never \
    oci.guero.org/yt-dlp:latest "$@"
}
function ytdlpd() { CONTAINER_ENGINE=docker ytdlpc "$@"; }
function ytdlpp() { CONTAINER_ENGINE=podman ytdlpc "$@"; }

function ytmusicc() {
  local format="$1"
  local search="$2"
  local quality="${3:-2}"
  if [[ "$search" =~ ^http ]]; then
    ytdlpc -f bestaudio --extract-audio --audio-format "$format" --audio-quality $quality -q --max-downloads 1 "$search"
  else
    ytdlpc -f bestaudio --extract-audio --audio-format "$format" --audio-quality $quality -q --max-downloads 1 --no-playlist --default-search ytsearch "$search"
  fi
}
function ytmusicd() { CONTAINER_ENGINE=docker ytmusicc "$@"; }
function ytmusicp() { CONTAINER_ENGINE=podman ytmusicc "$@"; }

function ytmp3c() { ytmusicc mp3 "$@"; }
function ytmp3d() { CONTAINER_ENGINE=docker ytmp3c "$@"; }
function ytmp3p() { CONTAINER_ENGINE=podman ytmp3c "$@"; }

function ytoggc() { ytmusicc vorbis "$@"; }
function ytoggd() { CONTAINER_ENGINE=docker ytoggc "$@"; }
function ytoggp() { CONTAINER_ENGINE=podman ytoggc "$@"; }

function ytaudioc() { ytmusicc best "$@"; }
function ytaudiod() { CONTAINER_ENGINE=docker ytaudioc "$@"; }
function ytaudiop() { CONTAINER_ENGINE=podman ytaudioc "$@"; }

function ytplaylistc() {
  local format="$1"
  local quality="$2"
  local playlist="$3"
  ytdlpc -f bestaudio --extract-audio --audio-format "$format" --audio-quality $quality "$playlist"
}
function ytplaylistd() { CONTAINER_ENGINE=docker ytplaylistc "$@"; }
function ytplaylistp() { CONTAINER_ENGINE=podman ytplaylistc "$@"; }

function ytplaylistoggc() { ytplaylistc vorbis 2 "$@"; }
function ytplaylistoggd() { CONTAINER_ENGINE=docker ytplaylistoggc "$@"; }
function ytplaylistoggp() { CONTAINER_ENGINE=podman ytplaylistoggc "$@"; }

function ytplaylistmp3c() { ytplaylistc mp3 2 "$@"; }
function ytplaylistmp3d() { CONTAINER_ENGINE=docker ytplaylistmp3c "$@"; }
function ytplaylistmp3p() { CONTAINER_ENGINE=podman ytplaylistmp3c "$@"; }

function ytplaylistaudioc() { ytplaylistc best 2 "$@"; }
function ytplaylistaudiod() { CONTAINER_ENGINE=docker ytplaylistaudioc "$@"; }
function ytplaylistaudiop() { CONTAINER_ENGINE=podman ytplaylistaudioc "$@"; }

########################################################################
# kubernetes
########################################################################
if [[ -f /usr/local/bin/k3s ]]; then
  alias k3s="sudo --preserve-env=KUBECONFIG /usr/local/bin/k3s"
  alias kubectl="sudo --preserve-env=KUBECONFIG /usr/local/bin/kubectl"
  alias crictl="sudo /usr/local/bin/crictl"
fi
command -v kubectl >/dev/null 2>&1 && alias k=kubectl
alias k9s='k9s --logoless --splashless'

function kctl () { kubectl "$@"; }
function kstern () { stern "$@"; }

function kpods () {
  local NAMESPACE="${1:-$KUBESPACE}"
  local NAMESPACE_ARGS=
  if [[ -n "$NAMESPACE" ]]; then
    NAMESPACE_ARGS=( --namespace "${NAMESPACE}" )
  else
    NAMESPACE_ARGS=( --all-namespaces )
  fi
  kctl get pods --no-headers "${NAMESPACE_ARGS[@]}"
}

function knodes () {
  local re="${1:-}"   # optional regex matched against "key=value"; nodes with no matching label are hidden

  kctl get nodes -o json \
  | jq -r --arg re "$re" '
    def roles:
      (.metadata.labels // {})
      | to_entries
      | map(select(.key|startswith("node-role.kubernetes.io/")))
      | map(.key | sub("^node-role\\.kubernetes\\.io/";""))
      | map(select(length>0))
      | unique
      | sort
      | join(",");

    def status:
      (.status.conditions // [])
      | map(select(.type=="Ready"))
      | (if length>0 and .[0].status=="True" then "Ready" else "NotReady" end);

    # Keep only labels matching $re (if provided). Match against "key=value".
    def filtered_labels:
      (.metadata.labels // {})
      | to_entries
      | sort_by(.key)
      | map(select($re == "" or ((.key + "=" + (.value|tostring)) | test($re))))
      | map("  - " + .key + "=" + (.value|tostring))
      | join("\n");

    .items[]
    | . as $n
    | (filtered_labels) as $labels
    # If a regex was provided, only show nodes that have at least one matching label
    | select($re == "" or ($labels | length) > 0)
    | ($n.metadata.name + " (" + status + ", " + (roles | if .=="" then "none" else . end) + "):\n"
       + $labels
       + "\n")
  '
}

# print "namespace pod" for the best pod match for SERVICE, in NAMESPACE or across all namespaces.
# prefers pods named SERVICE plus a generated suffix (deployment, daemonset/job, statefulset),
# then falls back to any pod with SERVICE as a whole word in its name
function kpod_find () {
  local SERVICE="$1"
  local NAMESPACE="$2"
  local -a NAMESPACE_ARGS=()
  local PODS MATCH

  if [[ -n "$NAMESPACE" ]]; then
    NAMESPACE_ARGS=( --namespace "${NAMESPACE}" )
  else
    NAMESPACE_ARGS=( --all-namespaces )
  fi

  PODS="$(kctl get pods --no-headers "${NAMESPACE_ARGS[@]}" \
            -o custom-columns=NS:.metadata.namespace,NAME:.metadata.name)" || return 1

  MATCH="$(grep -P "^\S+\s+${SERVICE}(-[a-z0-9]{5,10}-[a-z0-9]{5}|-[a-z0-9]{5}|-[0-9]+)\s*$" <<< "$PODS" | sort -k2 | head -n 1)"
  [[ -n "$MATCH" ]] || \
    MATCH="$(grep -P "^\S+\s+\S*\b${SERVICE}\b" <<< "$PODS" | sort -k2 | head -n 1)"

  [[ -n "$MATCH" ]] && printf '%s\n' "$MATCH"
}

function kshell () {
  local SERVICE="${1}"
  local NAMESPACE="${2:-$KUBESPACE}"
  local POD_SHELL="${3:-/bin/bash}"
  local POD= POD_NAMESPACE=
  local -a TTY_ARGS

  if [[ -z "${SERVICE}" ]]; then
    echo "No service specified" >&2
    return 1
  fi

  read -r POD_NAMESPACE POD < <(kpod_find "${SERVICE}" "${NAMESPACE}")
  if [[ -z "${POD}" ]]; then
    echo "Unable to identify pod for ${SERVICE}" >&2
    return 1
  fi

  ctty_args TTY_ARGS
  kctl exec --namespace "${POD_NAMESPACE}" "${TTY_ARGS[@]}" "${POD}" -- "${POD_SHELL}"
}

function klogs () {
  local SERVICE="${1:-}"
  local NAMESPACE="${2:-$KUBESPACE}"
  local -a NAMESPACE_ARGS=()
  local POD=
  local POD_NAMESPACE=
  local QUERY='.*'

  if [[ -n "$NAMESPACE" ]]; then
    NAMESPACE_ARGS=( --namespace "${NAMESPACE}" )
  else
    NAMESPACE_ARGS=( --all-namespaces )
  fi

  if [[ -n "${SERVICE}" ]]; then
    read -r POD_NAMESPACE POD < <(kpod_find "${SERVICE}" "${NAMESPACE}")
    if [[ -z "${POD}" ]]; then
      echo "Unable to identify pod for ${SERVICE}" >&2
      return 1
    fi
    NAMESPACE_ARGS=( --namespace "${POD_NAMESPACE}" )
    QUERY="^${POD}\$"
  fi

  if command -v stern >/dev/null 2>&1; then
    kstern "${QUERY}" "${NAMESPACE_ARGS[@]}" \
      --container '.*' \
      --container-state all \
      --max-log-requests 999
  elif [[ -n "${POD}" ]]; then
    kctl logs --follow=true --all-containers --prefix "${POD}" "${NAMESPACE_ARGS[@]}"
  else
    echo "No service specified (kubectl logs needs a pod; stern can tail everything)" >&2
    return 1
  fi
}

function kresources () {
  local NAMESPACE="${1:-$KUBESPACE}"
  local -a NAMESPACE_ARGS=()
  local -a KCTL_OUTPUT=()
  local RESOURCE=

  if [[ -n "$NAMESPACE" ]]; then
    NAMESPACE_ARGS=( --namespace "${NAMESPACE}" )
  else
    NAMESPACE_ARGS=( --all-namespaces )
  fi

  for RESOURCE in $(kctl api-resources --verbs=list --namespaced -o name); do
    [[ "$RESOURCE" =~ ^events ]] && continue
    readarray -t KCTL_OUTPUT < <(kctl get --ignore-not-found "${NAMESPACE_ARGS[@]}" "$RESOURCE")
    if (( ${#KCTL_OUTPUT[@]} > 0 )); then
      echo "============================="
      echo "${RESOURCE}"
      echo "-----------------------------"
      printf '%s\n' "${KCTL_OUTPUT[@]}"
    fi
  done
}

########################################################################
# communications
########################################################################

########################################################################
# web
########################################################################
# cyberchef (mpepping/cyberchef) containerized
function cyberchef() {
  local CHEF_PORT="${1:-8000}"
  local CHEF_CONF=
  local -a CHEF_ARGS=()

  # no /proc/net/if_inet6 means IPv6 is off in the kernel; strip the [::] listen from the image's nginx config
  if [[ ! -e /proc/net/if_inet6 ]]; then
    CHEF_CONF="$(mktemp --suffix=.conf)"
    if $CONTAINER_ENGINE run --rm --pull=never --entrypoint cat mpepping/cyberchef /etc/nginx/conf.d/default.conf \
         | sed '/\[::\]:8000/d' > "$CHEF_CONF" && [[ -s "$CHEF_CONF" ]]; then
      chmod 644 "$CHEF_CONF"
      CHEF_ARGS+=(-v "$CHEF_CONF:/etc/nginx/conf.d/default.conf:ro,Z")
    fi
  fi

  $CONTAINER_ENGINE run -d --rm -p "$CHEF_PORT":8000 --name cyberchef --pull=never "${CHEF_ARGS[@]}" mpepping/cyberchef
  local RET=$?

  [[ -n "$CHEF_CONF" ]] && rm -f "$CHEF_CONF"
  (( RET == 0 )) && command -v xdg-open >/dev/null 2>&1 && xdg-open "http://localhost:$CHEF_PORT"
  return $RET
}

########################################################################
# network misc.
########################################################################

# fill the named array with args that run the container as you: same uid/gid, HOME=$HOME,
# and a passwd entry for you, so tools that look up the current user (ssh, git) work and
# anything they write into mounted dirs is owned by you. docker gets the passwd entry from
# a file: pass a scratch path as the second arg and remove it after the run.
function cuser_args() {
  local -n _cuser_out="$1"
  local PASSWD_FILE="$2"
  local ENTRY="$(id -un):x:$(id -u):$(id -g)::$HOME:/bin/sh"

  _cuser_out=(-e HOME="$HOME")
  case "$CONTAINER_ENGINE" in
    podman)
      _cuser_out+=(--userns=keep-id --passwd-entry "$ENTRY")
      ;;
    *)
      printf '%s\n' "$ENTRY" > "$PASSWD_FILE" || return 1
      chmod 644 "$PASSWD_FILE"
      _cuser_out+=(-u "$(id -u):$(id -g)" -v "$PASSWD_FILE:/etc/passwd:ro")
      ;;
  esac
  return 0
}

function cssh() {
  local DIR="$(pwd)"
  local -a TTY_ARGS USER_ARGS
  local PASSWD_FILE RET
  ctty_args TTY_ARGS
  PASSWD_FILE="$(mktemp)" || return 1
  cuser_args USER_ARGS "$PASSWD_FILE" || { rm -f "$PASSWD_FILE"; return 1; }

  $CONTAINER_ENGINE run "${TTY_ARGS[@]}" --rm \
    "${USER_ARGS[@]}" \
    --security-opt label=disable \
    -v "$DIR:$DIR:rw" \
    "${CONTAINER_SHARE_SSH[@]}" \
    -w "$DIR" \
    --pull=never \
    --entrypoint=ssh \
    oci.guero.org/debian:latest \
    -o StrictHostKeyChecking=no \
    -o UserKnownHostsFile=/dev/null \
    "$@"
  RET=$?

  rm -f "$PASSWD_FILE"
  return $RET
}
function dssh() { CONTAINER_ENGINE=docker cssh "$@"; }
function pssh() { CONTAINER_ENGINE=podman cssh "$@"; }

function cclient() {
  local DIR="$(pwd)"
  local -a TTY_ARGS USER_ARGS
  local PASSWD_FILE RET
  local CLIENT_EXE="$1"

  if [[ -z "$CLIENT_EXE" ]]; then
    echo "No client specified" >&2
    return 1
  fi
  shift

  ctty_args TTY_ARGS
  PASSWD_FILE="$(mktemp)" || return 1
  cuser_args USER_ARGS "$PASSWD_FILE" || { rm -f "$PASSWD_FILE"; return 1; }

  $CONTAINER_ENGINE run "${TTY_ARGS[@]}" --rm \
    "${USER_ARGS[@]}" \
    --security-opt label=disable \
    -v "$DIR:$DIR:rw" \
    -w "$DIR" \
    --pull=never \
    --entrypoint="$CLIENT_EXE" \
    oci.guero.org/debian:latest \
    "$@"
  RET=$?

  rm -f "$PASSWD_FILE"
  return $RET
}
function dclient() { CONTAINER_ENGINE=docker cclient "$@"; }
function pclient() { CONTAINER_ENGINE=podman cclient "$@"; }

########################################################################
# desktop
########################################################################
# full XFCE-based desktop (oci.guero.org/xfce) via x11docker
function x11desktop() {
  local -a X11_ARGS=(
    --nxagent
    --backend="$CONTAINER_ENGINE"
    --clipboard
    --dbus
    --desktop
    --home
    --network=host
    --printer
    --pulse
    --webcam
    --share /var/run/libvirt/
    --group-add=fuse
    --group-add=libvirt
  )

  case "$CONTAINER_ENGINE" in
    docker)
      X11_ARGS+=(--share /var/run/docker.sock --group-add=docker)
      ;;
    podman)
      ;;
    *)
      echo "\$CONTAINER_ENGINE invalid or unspecified" >&2
      return 1
      ;;
  esac

  nohup x11docker "${X11_ARGS[@]}" oci.guero.org/xfce:latest </dev/null >/dev/null 2>&1 &
}

function ciso_ports_format() {
  local CONTAINER_NAME=
  local CONTAINER_ENGINE=$1
  local CONTAINER_ID=$2
  [[ -n "$CONTAINER_ID" ]] && \
    command -v jq >/dev/null 2>&1 && \
    CONTAINER_NAME=$($CONTAINER_ENGINE inspect $CONTAINER_ID | jq -r '.[0].Name')
  [[ -n "$CONTAINER_NAME" ]] || CONTAINER_NAME=$CONTAINER_ID
  echo -e "Name:\t\t$CONTAINER_NAME"
  command -v jq >/dev/null 2>&1 && \
    $CONTAINER_ENGINE inspect $CONTAINER_ID | \
    jq -r '.[0].NetworkSettings.Ports | to_entries[] | select(.value != null) | "\(.key)=\(.value[0].HostPort)"' | \
    grep -v "^22/tcp" | \
    sed "s@5900/tcp=@VNC:\t\tvnc://localhost:@" | \
    sed "s@8000/tcp=@Download:\thttp://localhost:@" | \
    sed "s@8081/tcp=@Web View:\thttp://localhost:@"
}

# run an ISO in QEMU-KVM (oci.guero.org/qemu-live-iso)
function ciso() {
    local cid
    if [[ -e /dev/kvm ]]; then
        if [[ "$1" ]]; then
          cid=$($CONTAINER_ENGINE run \
                  --detach \
                  --publish-all \
                  --rm \
                  -e QEMU_CPU=${QEMU_CPU:-2} \
                  -e QEMU_RAM=${QEMU_RAM:-4096} \
                  --device /dev/kvm \
                  --volume "$(realpath "$1")":/image/live.iso:ro,z \
                  --pull=never \
                  oci.guero.org/qemu-live-iso:latest) || return
          ciso_ports_format "$CONTAINER_ENGINE" "$cid"
        else
            echo "No image file specified" >&2
        fi
    else
        echo "/dev/kvm not found" >&2
    fi
}
function diso() { CONTAINER_ENGINE=docker ciso "$@"; }
function piso() { CONTAINER_ENGINE=podman ciso "$@"; }

# run oci.guero.org/deblive in QEMU-KVM
function deblive() {
    local cid
    if [[ -e /dev/kvm ]]; then
      cid=$($CONTAINER_ENGINE run \
              --detach \
              --publish-all \
              --rm \
              -e QEMU_CPU=${QEMU_CPU:-2} \
              -e QEMU_RAM=${QEMU_RAM:-4096} \
              -e QEMU_CDROM=/image/live.iso \
              --device /dev/kvm \
              --pull=never \
              oci.guero.org/deblive:latest) || return
      ciso_ports_format "$CONTAINER_ENGINE" "$cid"
    else
      echo "/dev/kvm not found" >&2
    fi
}
function deblived() { CONTAINER_ENGINE=docker deblive "$@"; }
function deblivep() { CONTAINER_ENGINE=podman deblive "$@"; }

########################################################################
# helper functions for docker / podman
########################################################################

function cstopped(){
  local name=$1
  local state
  state=$($CONTAINER_ENGINE inspect --format "{{.State.Running}}" "$name" 2>/dev/null)

  if [[ "$state" == "false" ]]; then
    $CONTAINER_ENGINE rm "$name"
  fi
}
function dstopped() { CONTAINER_ENGINE=docker cstopped "$@"; }
function pstopped() { CONTAINER_ENGINE=podman cstopped "$@"; }

# clean dangling build artifacts, images, leftover containers, etc.
function cclean() {
    $CONTAINER_ENGINE rm -v $($CONTAINER_ENGINE ps --filter status=exited -q 2>/dev/null) 2>/dev/null
    $CONTAINER_ENGINE rmi $($CONTAINER_ENGINE images --filter dangling=true -q 2>/dev/null) 2>/dev/null
    $CONTAINER_ENGINE buildx prune -f 2>/dev/null
    $CONTAINER_ENGINE network prune -f 2>/dev/null
}
function dclean() { CONTAINER_ENGINE=docker cclean "$@"; }
function pclean() { CONTAINER_ENGINE=podman cclean "$@"; }

# run a new container and remove it when done
function crunner() {
  local -a TTY_ARGS
  ctty_args TTY_ARGS
  $CONTAINER_ENGINE run "${TTY_ARGS[@]}" -P --rm \
    -e HISTFILE=/tmp/.bash_history \
    --security-opt label=disable \
    "${CONTAINER_SHARE_ARGS[@]}" \
    --pull=never \
    "$@"
}
function drun() { CONTAINER_ENGINE=docker crunner "$@"; }
function prun() { CONTAINER_ENGINE=podman crunner "$@"; }
function drbash() { CONTAINER_ENGINE=docker crunner --entrypoint=/bin/bash "$@"; }
function prbash() { CONTAINER_ENGINE=podman crunner --entrypoint=/bin/bash "$@"; }
function drsh() { CONTAINER_ENGINE=docker crunner --entrypoint=/bin/sh "$@"; }
function prsh() { CONTAINER_ENGINE=podman crunner --entrypoint=/bin/sh "$@"; }

function debian()  { crunner -e GITHUB_TOKEN "$@" oci.guero.org/debian:latest; }
function debiand() { CONTAINER_ENGINE=docker crunner -e GITHUB_TOKEN "$@" oci.guero.org/debian:latest; }
function debianp() { CONTAINER_ENGINE=podman crunner -e GITHUB_TOKEN "$@" oci.guero.org/debian:latest; }

# compose
# the "podman compose" help says:
#   This command is a thin wrapper around an external compose provider such as docker-compose
#     or podman-compose.  This means that podman compose is executing another tool that
#     implements the compose functionality but sets up the environment in a way to let the
#     compose provider communicate transparently with the local Podman socket.
#     The specified options as well the command and argument are passed directly to the compose provider.
#   The default compose providers are docker-compose and podman-compose.  If installed, docker-compose
#     takes precedence since it is the original implementation of the Compose specification and is
#     widely used on the supported platforms.
# In other words, I can just call $CONTAINER_ENGINE compose and have it do the right thing.
function dc() { docker compose "$@"; }
function pc() { podman compose "$@" 2> >(grep -v 'Executing external compose provider' >&2); }

# Get latest container ID
function clid() { $CONTAINER_ENGINE ps -l -q "$@"; }
function dl() { CONTAINER_ENGINE=docker clid "$@"; }
function pl() { CONTAINER_ENGINE=podman clid "$@"; }

# Get container process
function cps() { $CONTAINER_ENGINE ps "$@"; }
function dps() { CONTAINER_ENGINE=docker cps "$@"; }
function pps() { CONTAINER_ENGINE=podman cps "$@"; }

# Get process included stop container
function cpa() { $CONTAINER_ENGINE ps -a "$@"; }
function dpa() { CONTAINER_ENGINE=docker cpa "$@"; }
function ppa() { CONTAINER_ENGINE=podman cpa "$@"; }

# List images without details (just names)
function cis() { $CONTAINER_ENGINE images --format '{{.Repository}}:{{.Tag}}' "$@" | sort; }
function dis() { CONTAINER_ENGINE=docker cis "$@"; }
function pis() { CONTAINER_ENGINE=podman cis "$@"; }

# List images with details, newest at the bottom
function ci() {
  $CONTAINER_ENGINE images --format 'table {{.Repository}}\t{{.Tag}}\t{{.ID}}\t{{.CreatedSince}}\t{{.Size}}' "$@" \
    | { IFS= read -r HEADER; printf '%s\n' "$HEADER"; tac; }
}
function di() { CONTAINER_ENGINE=docker ci "$@"; }
function pi() { CONTAINER_ENGINE=podman ci "$@"; }

# Get container IP
function cip()   { $CONTAINER_ENGINE inspect -f '{{range .NetworkSettings.Networks}}{{.IPAddress}}{{end}}' "$@"; }
function dip()   { CONTAINER_ENGINE=docker cip "$@"; }
function podip() { CONTAINER_ENGINE=podman cip "$@"; }

# Execute in existing interactive container, e.g., dex base /bin/bash
function cex() {
  local -a TTY_ARGS
  ctty_args TTY_ARGS
  $CONTAINER_ENGINE exec "${TTY_ARGS[@]}" "$@"
}
function dex() { CONTAINER_ENGINE=docker cex "$@"; }
function pex() { CONTAINER_ENGINE=podman cex "$@"; }

# a slimmed-down stats
function cstats() { $CONTAINER_ENGINE stats --format 'table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}' "$@"; }
function dstats() { CONTAINER_ENGINE=docker cstats "$@"; }
function pstats() { CONTAINER_ENGINE=podman cstats "$@"; }

# container health (if health check is provided)
function chealth() {
  for CONTAINER in "$@"; do
    $CONTAINER_ENGINE inspect --format "{{json .State.Health }}" "$CONTAINER" | python3 -mjson.tool
  done
}
function dhealth() { CONTAINER_ENGINE=docker chealth "$@"; }
function phealth() { CONTAINER_ENGINE=podman chealth "$@"; }

# backup *all* images!
function docker_backup() {
  local FN
  for IMAGE in $(dis | grep -Pv "(<none>|malcolm)"); do
    FN=$(echo "$IMAGE" | sed -e 's/[^A-Za-z0-9._-]/_/g')
    docker save "$IMAGE" | pv | pigz > "$FN.tgz"
  done
}
function podman_backup() {
  local FN
  for IMAGE in $(pis | grep -Pv "(<none>|malcolm)"); do
    FN=$(echo "$IMAGE" | sed -e 's/[^A-Za-z0-9._-]/_/g')
    podman save --format oci-archive "$IMAGE" | pv | pigz > "$FN.tgz"
  done
}

# pull updates for images
function contup() {
  cis | grep -Piv "(^localhost/|<none>|facefusion|mimic|monkeyplug|malcolm|network-architecture-verification-and-validation|navv|strelka)" | xargs -r -l $CONTAINER_ENGINE pull
}
function dockup() { CONTAINER_ENGINE=docker contup "$@"; }
function podup()  { CONTAINER_ENGINE=podman contup "$@"; }

# run a command in the last container launched
function cxl() {
  local CONTAINER=$($CONTAINER_ENGINE ps -l -q)
  local -a TTY_ARGS
  ctty_args TTY_ARGS
  $CONTAINER_ENGINE exec "${TTY_ARGS[@]}" $CONTAINER "$@"
}
function dxl() { CONTAINER_ENGINE=docker cxl "$@"; }
function pxl() { CONTAINER_ENGINE=podman cxl "$@"; }

# list virtual networks
function cnl() { $CONTAINER_ENGINE network ls "$@"; }
function dnl() { CONTAINER_ENGINE=docker cnl "$@"; }
function pnl() { CONTAINER_ENGINE=podman cnl "$@"; }

# inspect virtual networks
function cnins() { $CONTAINER_ENGINE network inspect "$@"; }
function dnins() { CONTAINER_ENGINE=docker cnins "$@"; }
function pnins() { CONTAINER_ENGINE=podman cnins "$@"; }

# Stop all containers
function cstop() { $CONTAINER_ENGINE ps -q | xargs -r "$CONTAINER_ENGINE" stop; }
function dstop() { CONTAINER_ENGINE=docker cstop "$@"; }
function pstop() { CONTAINER_ENGINE=podman cstop "$@"; }

# Dockerfile build, e.g., $dbuild tcnksm/test
function cbuild() { $CONTAINER_ENGINE build -t=$1 .; }
function dbuild() { CONTAINER_ENGINE=docker cbuild "$@"; }
function pbuild() { CONTAINER_ENGINE=podman cbuild "$@"; }

# list container registry
function dregls() { curl -k -X GET "https://"$1"/v2/_catalog"; }
function pregls() { dregls "$@"; }

# fill the named array with the args that mount $CONTAINER_ENGINE's API socket at
# /var/run/docker.sock, for tools inside a container that talk the Docker API.
# podman needs its API socket enabled: systemctl --user enable --now podman.socket
function csock_args() {
  local -n _csock_out="$1"
  local SOCK=
  case "$CONTAINER_ENGINE" in
    docker)
      SOCK=/var/run/docker.sock
      ;;
    podman)
      if (( EUID == 0 )); then
        SOCK=/run/podman/podman.sock
      else
        SOCK="${XDG_RUNTIME_DIR:-/run/user/$UID}/podman/podman.sock"
      fi
      ;;
    *)
      echo "Unknown container engine: $CONTAINER_ENGINE" >&2
      return 1
      ;;
  esac

  if [[ ! -S "$SOCK" ]]; then
    echo "$CONTAINER_ENGINE API socket not found at $SOCK" >&2
    if [[ "$CONTAINER_ENGINE" == "podman" ]]; then
      (( EUID == 0 )) && echo "try: systemctl enable --now podman.socket" >&2 \
                      || echo "try: systemctl --user enable --now podman.socket" >&2
    fi
    return 1
  fi

  _csock_out=(-v "$SOCK:/var/run/docker.sock")
  # SELinux blocks containers from connecting to the host's podman socket unless labeling is off
  [[ "$CONTAINER_ENGINE" == "podman" ]] && _csock_out+=(--security-opt label=disable)
  return 0
}

# container visualization
function dockviz () {
  local -a TTY_ARGS SOCK_ARGS
  ctty_args TTY_ARGS
  csock_args SOCK_ARGS || return 1
  $CONTAINER_ENGINE run --rm "${TTY_ARGS[@]}" \
    "${SOCK_ARGS[@]}" \
    nate/dockviz images --tree
}
function dockvizd() { CONTAINER_ENGINE=docker dockviz "$@"; }
function dockvizp() { CONTAINER_ENGINE=podman dockviz "$@"; }

function dive () {
  local -a TTY_ARGS SOCK_ARGS
  ctty_args TTY_ARGS
  csock_args SOCK_ARGS || return 1
  $CONTAINER_ENGINE run --rm "${TTY_ARGS[@]}" \
    "${SOCK_ARGS[@]}" \
    --pull=never \
    ghcr.io/wagoodman/dive:latest "$@"
}
function dived() { CONTAINER_ENGINE=docker dive "$@"; }
function divep() { CONTAINER_ENGINE=podman dive "$@"; }


cpot() {
    local container=${OPEN_TERMINAL_CONTAINER:-open-terminal}
    local home_dir=${OPEN_TERMINAL_HOME:-/home/user}
    local source work_dir status
    local -a sources=()

    if (( $# == 0 )); then
        printf 'Usage: cpot FILE...\n' >&2
        printf 'Environment: OPEN_TERMINAL_CONTAINER and OPEN_TERMINAL_HOME\n' >&2
        return 2
    fi

    if [[ -z $container || -z $home_dir ]]; then
        printf 'error: container name and home directory must not be empty\n' >&2
        return 2
    fi

    if ! command -v docker >/dev/null 2>&1; then
        printf 'error: docker was not found in PATH\n' >&2
        return 127
    fi

    for source in "$@"; do
        if [[ ! -e $source && ! -L $source ]]; then
            printf 'error: source does not exist: %s\n' "$source" >&2
            return 1
        fi
        sources+=("$(realpath -s -- "$source")") || return 1
    done

    work_dir=$(docker exec "$container" mktemp -d "$home_dir/work-$(date +%Y%m%d-%H%M%S)-XXXXXX") || return 1

    for source in "${sources[@]}"; do
        docker cp -L "$source" "$container:$work_dir/" >&2 || {
            status=$?
            docker exec "$container" rm -rf -- "$work_dir" >/dev/null 2>&1
            return "$status"
        }
    done

    printf '%s\n' "$work_dir"
}
