<div align="center">
  <h1>github-actions.vim</h1>
  <a href="https://github.com/DanBradbury/github-actions.vim/actions/workflows/tests.yml"><img alt="CI" src="https://img.shields.io/github/actions/workflow/status/DanBradbury/github-actions.vim/tests.yml?branch=main&style=flat-square&label=CI"></a>
  <a href="https://github.com/DanBradbury/github-actions.vim/actions/workflows/lint.yml"><img alt="Vinter lint" src="https://img.shields.io/github/actions/workflow/status/DanBradbury/github-actions.vim/lint.yml?branch=main&style=flat-square&label=vinter"></a>
  <a href="https://www.vim.org"><img alt="Vim 9.2+" src="https://img.shields.io/badge/Vim-9.2%2B-019733?style=flat-square"></a>
  <a href="LICENSE"><img alt="License" src="https://img.shields.io/badge/license-MIT-blue?style=flat-square"></a>
</div>

Follow a failed GitHub Actions run from its workflow to the exact job log in Vim. Search the log with `/`, close it with `q`, or jump to the workflow YAML in your checkout.

```text
╔ GitHub Actions  ·  / find   ? keys   q close ═══════════════╗
║ octo/widgets  ›  CI                                         ║
║ 1  ✗ failure  #89  main  ·  Update build image               ║
║ 2  ● in_progress  #88  docs  ·  Check links                 ║
║ 3  ✓ success  #87  main  ·  Refresh dependencies            ║
╚═════════════════════════════════════════════════════════════╝
```

## Get started

Install Vim 9.2 with popup windows and jobs, then install [GitHub CLI](https://cli.github.com/) and run `gh auth login`. Add the plugin with your package manager, for example with vim-plug.

```vim
Plug 'DanBradbury/github-actions.vim'
```

Run `:GithubActions` from a checkout. Use `:GithubActions OWNER/REPO` anywhere or `:GithubActions *` to browse your repositories. Press **Enter** to follow a workflow through runs, jobs and steps. A final Enter opens the job log.

| Key | Action |
| --- | --- |
| `j` / `k`, arrows, `gg` / `G` | Move, jump to first or last |
| `Enter`, `l`, `1`–`9` | Open selection or numbered row |
| `/`, then Enter | Fuzzy filter this page. Esc clears |
| `h`, Backspace | Go back with selection and filter intact |
| `r` / `R` | Refresh / switch repository |
| `o` / `y` | Open on GitHub / copy URL to the unnamed register |
| `w`, `gf` | Edit local workflow YAML from any level |
| `L` | Open a job log in a read-only split |
| `F` / `C` on a run | Rerun failed jobs / cancel run. Confirm with uppercase `Y` |
| `?` / `q` | Show keys / close |

## Personalize

```vim
let g:github_actions_window_side = 'right'  " center (default), left or right
let g:github_actions_window_size = 68       " default 76, limited by screen width
nnoremap <leader>ga <Cmd>GithubActions<CR>
```

For more detail see [Vim help](doc/github_actions.txt) or `:help github-actions`. See [CONTRIBUTING.md](CONTRIBUTING.md) for local tests and development.
