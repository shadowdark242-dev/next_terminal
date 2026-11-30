# Next Terminal: settings for the Alpine Linux environment.
# Installed as /etc/profile.d/00-next-terminal.sh

export LANG=C.UTF-8
export PAGER=less
export EDITOR=vi
# Allow "pip install" like in Termux (Alpine marks Python as externally managed).
export PIP_BREAK_SYSTEM_PACKAGES=1
export PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"

alias ls='ls --color=auto'
alias ll='ls -la'
alias grep='grep --color=auto'

if [ -n "$BASH_VERSION" ]; then
  PS1='\[\e[1;32m\]\u@alpine\[\e[0m\]:\[\e[1;34m\]\w\[\e[0m\]\$ '

  if [ -r /usr/share/bash-completion/bash_completion ]; then
    . /usr/share/bash-completion/bash_completion
  fi

  # Like Termux: when a command is missing, say which package provides it
  # and offer to install it.
  command_not_found_handle() {
    local cmd=$1 pkg answer
    pkg=$(apk search -x -- "cmd:$cmd" 2>/dev/null \
      | sed -E 's/-[^-]+-r[0-9]+$//' \
      | { c=$(cat); [ -n "$c" ] || exit 0
          b=$(printf '%s\n' "$c" | grep -x -- "$cmd" | head -n 1)
          [ -n "$b" ] || b=$(printf '%s\n' "$c" | grep -- '-default$' | head -n 1)
          [ -n "$b" ] || b=$(printf '%s\n' "$c" | grep -v -- '-current$' | head -n 1)
          [ -n "$b" ] || b=$(printf '%s\n' "$c" | head -n 1)
          printf '%s\n' "$b"; })

    if [ -z "$pkg" ]; then
      printf 'bash: %s: command not found\n' "$cmd" >&2
      return 127
    fi

    printf "The program '%s' is not installed. Install it with:\n\n  pkg install %s\n\n" \
      "$cmd" "$pkg" >&2
    if [ -t 0 ] && [ -t 2 ]; then
      read -r -p "Install it now? [Y/n] " answer
      case $answer in
        ''|[Yy]*)
          apk add -- "$pkg" && hash -r && "$@"
          return $?
          ;;
      esac
    fi
    return 127
  }
else
  PS1='\u@alpine:\w\$ '
fi
