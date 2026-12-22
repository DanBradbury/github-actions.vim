# Contributing to github-actions.vim
Contributions are what makes the open source community such an amazing place to learn, inspire, and create. Any contributions you make are greatly appreciated.

## House rules
- Before submitting a new issue or PR, check if it already exists in issues or PRs.

## Developing
The development branch is `main`. This is the branch that all pull requests should be made against.

To develop locally:
1. Fork this repository on your own GitHub account and then clone it to your local device
2. Create a new branch
```
git checkout -b my_new_branch
```
3. Make changes in repo as required
4. Start Vim from this directory with `vim --cmd 'set rtp^=.'`.

## Testing

Run `vim -Nu NONE -n -i NONE -es -V1 -S tests/test.vim` with Vim 9.2.
The suite puts a fake gh on PATH inside Vim. Tests run offline and do not
modify GitHub. Run `vinter .` with [Vinter](https://github.com/DanBradbury/vinter).

## Extending the picker

The picker is a standalone Vim9 module under the plugin's autoload namespace.
Open it once, then push pages with a title, loader, key handler and help lines.
Use Json for gh reads and Rows for display. Each row has text, an optional
highlight style, and any domain data needed by the handler. Keep IDs separate
from display text. Push a child page for drill-down and use Back to restore
the parent. Run is for independent jobs that should outlive the popup.

## Making a Pull Request
- If your PR refers to or fixes an issue, be sure to add `fixes #XXX` to the PR description. Replacing `XXX` with the respective issue number.

[issues]: https://github.com/DanBradbury/github-actions.vim/issues
[PRs]: https://github.com/DanBradbury/github-actions.vim/pulls

## Maintainer Merge Policy (for maintainers only)
To ensure a clean and linear commit history, we follow a rebase-and-push policy. Maintainers do not use GitHub's "Merge Pull Request" button.

### How maintainers merge PRs
1. Fetch the contributor’s branch
```
git remote add contributor https://github.com/username/their-fork.git
git fetch contributor
git checkout -b pr-branch contributor/branch-name
```
2. Rebase onto `main` (squash / reword as needed `git rebase -i origin/main`)
3. Push to `main`
```
git checkout main
git merge --ff-only pr-branch
git push origin main
```
4. Close open PR on GitHub with comment referencing the commit
> Merged via rebase in commit `abcd123`
