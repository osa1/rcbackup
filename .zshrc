####################
# History settings #
####################

HISTFILE=~/.history-zsh
HISTSIZE=10000000
SAVEHIST=10000000

# Allow multiple sessions to append to one history.
setopt append_history

# Treat ! special during command expansion.
setopt bang_hist

# Write history in :start:elasped;command format.
setopt extended_history

# Expire duplicates first when trimming history.
setopt hist_expire_dups_first

# When searching history, don't repeat.
setopt hist_find_no_dups

# Ignore duplicate entries of previous events.
setopt hist_ignore_dups

# Prefix command with a space to skip it's recording.
setopt hist_ignore_space

# Remove extra blanks from each command added to history.
setopt hist_reduce_blanks

# Don't execute immediately upon history expansion.
setopt hist_verify

# Write to history file immediately, not when shell quits.
setopt inc_append_history

# Share history among all sessions.
setopt share_history

# More duplication stuff .. while I don't know what exactly these do, it seems
# like they're necessary to be able to get no dups whatsoever in C-r.
setopt hist_find_no_dups
setopt hist_ignore_all_dups
HISTCONTROL=erasedups

setopt extended_glob

histignore_cmds=(
  ls ll cd cdr pwd clear cat fg mv man jobs nvim vim
  git tig gs gst gd gdc gb gcb gp gpom ga gam gm
  htop top zshrc vimrc
)

HISTORY_IGNORE="(${(j:|:)histignore_cmds})(|[[:space:]]*)"

unset histignore_cmds

# Per-directory history
source $HOME/rcbackup/per-directory-history.zsh

functions -c _per-directory-history-addhistory _pdh-addhistory-orig

_per-directory-history-addhistory() {
  emulate -L zsh
  local -a words=(${(z)${1%%$'\n'}})
  local i=1
  # Skip leading VAR=value assignments and transparent prefixes so that
  # e.g. `sudo gi tpush` is still rejected on `gi`.
  while [[ ${words[i]} == *=* || \
           ${words[i]} == (sudo|env|command|builtin|nohup|nice|time|doas|exec) ]]; do
    ((i++))
  done
  # Expand the word (e.g. $HOME/..., ~/..., $(...)) before checking, so that
  # commands invoked via a parameter/tilde aren't mistaken for typos.
  whence -- ${(e)~words[i]} >/dev/null 2>&1 || return 1   # typo -> not saved
  _pdh-addhistory-orig "$1"                               # real command -> normal path
}

function per-directory-history-sync() {
  [[ $_per_directory_history_is_global == true ]] && return
  fc -RI $_per_directory_history_directory
  zle -I
  echo "Per-directory shell history reloaded"
}

zle -N per-directory-history-sync

####################
# Completion stuff #
####################

# Copied from https://github.com/fatih/dotfiles/blob/master/zshrc

autoload -Uz compinit
compinit

zmodload -i zsh/complist

unsetopt menu_complete   # do not autoselect the first completion entry
unsetopt flowcontrol
setopt auto_menu         # show completion menu on successive tab press
setopt complete_in_word
setopt always_to_end

zstyle ':completion:*:*:*:*:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}' 'r:|=*' 'l:|=* r:|=*'
zstyle ':completion:*' list-colors ''
zstyle ':completion:*:*:kill:*:processes' list-colors '=(#b) #([0-9]#) ([0-9a-z-]#)*=01;34=0=01'
zstyle '*' single-ignored show

# Automatically update PATH entries
zstyle ':completion:*' rehash true

# Keep directories and files separated
zstyle ':completion:*' list-dirs-first true

##########
# Prompt #
##########

# Adapted from https://github.com/fatih/dotfiles/blob/master/zshrc

autoload -U colors && colors
setopt promptsubst

local ret_status="%(?:%{$fg_bold[green]%}$:%{$fg_bold[red]%}$)"
PROMPT='${_llvm_cmake_line}%{$fg[cyan]%}%c%{$reset_color%} $(git_prompt_info)${ret_status}%{$reset_color%} '

ZSH_THEME_GIT_PROMPT_PREFIX="%{$fg_bold[blue]%}\uE0A0 %{$fg[red]%}"
ZSH_THEME_GIT_PROMPT_SUFFIX="%{$fg[blue]%}%{$reset_color%} "
ZSH_THEME_GIT_PROMPT_DIRTY="%{$fg[red]%}"
ZSH_THEME_GIT_PROMPT_CLEAN="%{$fg[green]%}"

# Outputs current branch info in prompt format
function git_prompt_info() {
    local ref
    if [[ "$(command git config --get customzsh.hide-status 2>/dev/null)" != "1" ]]; then
        ref=$(command git symbolic-ref HEAD 2> /dev/null) || \
        ref=$(command git rev-parse --short HEAD 2> /dev/null) || return 0
        echo "$ZSH_THEME_GIT_PROMPT_PREFIX$(parse_git_dirty)${ref#refs/heads/}$ZSH_THEME_GIT_PROMPT_SUFFIX"
    fi
}

# Checks if working tree is dirty
function parse_git_dirty() {
    local STATUS=''
    local FLAGS
    FLAGS=('--porcelain')

    if [[ "$(command git config --get customzsh.hide-dirty)" != "1" ]]; then
        FLAGS+='--ignore-submodules=dirty'
        STATUS=$(command git status ${FLAGS} 2> /dev/null | tail -n1)
    fi

    if [[ -n $STATUS ]]; then
        echo "$ZSH_THEME_GIT_PROMPT_DIRTY"
    else
        echo "$ZSH_THEME_GIT_PROMPT_CLEAN"
    fi
}

##########

# Show CMake config of LLVM checkouts under ~/llvm above the prompt. Only
# stats build/CMakeCache.txt on each prompt, re-parses when it changes.
zmodload -F zsh/stat b:zstat

typeset -g _llvm_cmake_line=''
typeset -gA _llvm_cmake_mtimes _llvm_cmake_lines

function _llvm_cmake_precmd() {
  _llvm_cmake_line=''
  [[ $PWD == $HOME/llvm/* ]] || return
  local cache=$HOME/llvm/${${PWD#$HOME/llvm/}%%/*}/build/CMakeCache.txt
  local -a mtime
  zstat -A mtime +mtime -- $cache 2>/dev/null || return

  # Re-parse only when the cache file changed.
  if [[ ${_llvm_cmake_mtimes[$cache]} != $mtime[1] ]]; then
    local -a lines=(${(M)${(f)"$(<$cache)"}:#(LLVM_ENABLE_PROJECTS|LLVM_TARGETS_TO_BUILD|LLVM_ENABLE_ASSERTIONS|CMAKE_BUILD_TYPE|BUILD_SHARED_LIBS):*})
    local -A v
    local l
    for l in $lines; do v[${l%%:*}]=${l#*=}; done
    _llvm_cmake_lines[$cache]="${v[CMAKE_BUILD_TYPE]:-?} | shared=${v[BUILD_SHARED_LIBS]:-OFF} | asserts=${v[LLVM_ENABLE_ASSERTIONS]:-?} | targets=${v[LLVM_TARGETS_TO_BUILD]:-?} | projects=${v[LLVM_ENABLE_PROJECTS]:--}"
    _llvm_cmake_mtimes[$cache]=$mtime[1]
  fi
  _llvm_cmake_line="%{$fg[yellow]%}${_llvm_cmake_lines[$cache]//\%/%%}%{$reset_color%}"$'\n'
}

precmd_functions+=(_llvm_cmake_precmd)

##########
function set_terminal_title() {
  print -Pn "\e]2;%~\a"
}

precmd_functions+=(set_terminal_title)

##########

# C-w deletes these characters
WORDCHARS='*?_-.[]~=&;!#$%^(){}<>│'

# Don't remember what this is
stty -ixon

# Change dirs without cd
setopt auto_cd

unsetopt correct_all

export EDITOR='nvim'

unset SSH_ASKPASS

export LD_LIBRARY_PATH=$HOME/lib:$HOME/lib64:/usr/local/lib64
export LIBRARY_PATH=$HOME/lib:$HOME/lib64
export CPLUS_INCLUDE_PATH=$HOME/include
export C_INCLUDE_PATH=$HOME/include
export PKG_CONFIG_PATH=$HOME/lib/pkgconfig:$HOME/lib64/pkgconfig
export PYTHONPATH=$HOME/pythonpath

alias open=xdg-open
alias xclip="xclip -selection c"

alias gd="git diff --color"
alias gdc="git diff --color --cached"
# alias gc="git clean -xfd && git submodule foreach --recursive git clean -xfd"
alias gb="git checkout"
alias gcb="git checkout -b"
alias gpom="git push origin master"
alias gp="git push"
alias gs="git status"
alias ga="git commit --amend --no-edit"
alias gam="git commit --amend"

alias gdb="gdb -q"
alias ls="ls --color"
alias ll="ls -ltrh"

alias cb="cargo build"
alias cbr="cargo build --release"
alias cc="cargo check"
alias cr="cargo run"

git_root() {
    (git rev-parse --show-toplevel 2>/dev/null) || echo "."
}

cdr() {
    cd `git_root`
}

# edit-command-line, requires zsh-contrib
autoload edit-command-line
zle -N edit-command-line
bindkey "^X^E" edit-command-line

# Fix ctrl-left/ctrl-right
bindkey "^[[1;5C" forward-word
bindkey "^[[1;5D" backward-word

# Fix delete (use C-v + key to get the sequence)
bindkey "^[[P" delete-char

# Emacs style C-a, C-e, C-k etc.
bindkey -e

# Emacs style C-u
bindkey \^U backward-kill-line

bindkey "^O" per-directory-history-sync

add_path() {
    export PATH=$1:$PATH
}

reset_path() {
    export PATH=$ORIG_PATH
}

mc() {
    mkdir $1 && cd $1
}

gst() {
    git stash show -p stash@{$1}
}

tops() {
    htop --pid "$(pgrep -x $1 | tr '\n' ',')"
}

zshrc() {
    # Move to rcbackup first otherwise git/fugitive commands don't work
    cd $HOME/rcbackup && nvim $HOME/rcbackup/.zshrc
}

vimrc() {
    # Move to rcbackup first otherwise git/fugitive commands don't work
    cd $HOME/rcbackup && nvim nvim/init.vim
}

export ORIG_PATH=\
$HOME/bin:\
$HOME/.local/bin:\
$HOME/.cargo/bin:\
$PATH
export PATH=$ORIG_PATH

eval "$(direnv hook zsh)"

export XDG_CONFIG_HOME=$HOME/.config

export RUST_BACKTRACE=1

export RIPGREP_CONFIG_PATH=$HOME/rcbackup/.ripgreprc

# These is needed (in addition to .gitconfig lines) to make delta use pager always
# See: https://github.com/dandavison/delta/discussions/604#discussioncomment-756079
export LESS=

alias p3=python3
alias vim=nvim
alias vi=nvim

if (( $+commands[fzf] )); then
    if (( $+commands[rg] )); then
        export FZF_DEFAULT_COMMAND="rg --files --hidden --follow --glob '!.git'"
        export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
    fi
    source <(fzf --zsh)
fi

(( $+commands[just] )) && source <(just --completions zsh)
