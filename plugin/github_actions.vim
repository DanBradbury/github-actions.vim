vim9script

if exists('g:loaded_github_actions')
  finish
endif
if !has('vim9script') || v:version < 902 || !has('popupwin') || !has('job')
  echoerr 'github-actions.vim requires Vim 9.2 with +popupwin and +job'
  finish
endif

import autoload 'github_actions.vim' as actions
command! -nargs=? GithubActions actions.OpenPopup(<q-args>)
command! GithubActionsToggle actions.OpenPopup()
g:loaded_github_actions = 1
