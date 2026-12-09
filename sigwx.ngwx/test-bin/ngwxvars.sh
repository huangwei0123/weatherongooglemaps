#!/bin/bash
pathadd() {
  if [ -d "$1" ] && [[ ":$PATH:" != *":$1:"* ]]; then
    PATH="$1:${PATH:+"$PATH"}"
  fi
}

export NGWX_HOME=$( cd "$( dirname "${BASH_SOURCE[0]}" )/.." && pwd )
#export NCARG_ROOT=$NGWX_HOME/ncl
export NCARG_ROOT=/usr/local/ncarg
pathadd $NCARG_ROOT/bin # why was this commented out?
#export PATH=$NCARG_ROOT/bin:$PATH

