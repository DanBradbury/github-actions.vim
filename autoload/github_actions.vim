vim9script

import './github_actions/picker.vim' as ui

const Level = {Workflows: "Workflows", Runs: "Runs", Jobs: "Jobs", Steps: "Steps"}

const TIPS = ['Enter      Drill down', 'o          Open in browser',
  'y          Copy URL to unnamed register', 'w or gf    Edit local workflow',
  'L          View job log', 'F / C      Rerun failed jobs / cancel run', 'R          Switch repository']
var origin: number
var localRepo: string

def Badge(item: dict<any>): tuple<string, string>
  var state: string = item.conclusion ?? item.status
  if state ==# 'success'
    return ('✓ success', 'MoreMsg')
  elseif index(['failure', 'timed_out', 'startup_failure', 'action_required'], state) >= 0
    return ('✗ ' .. state, 'ErrorMsg')
  elseif index(['cancelled', 'skipped', 'neutral', 'stale'], state) >= 0
    return ('– ' .. state, 'Comment')
  endif
  return ('● ' .. state, 'Special')
enddef

def Row(level: string, item: dict<any>): dict<any>
  if level == Level.Workflows
    var suffix: string = item.state ==# 'active' ? '' : $' [{item.state}]'
    return {text: item.name .. suffix .. '  ·  ' .. fnamemodify(item.path, ':t'), item: item}
  endif
  const badge = Badge(item)
  var text: string = item.name ?? ''
  if level == Level.Runs
    text = $'#{item.run_number}  {item.head_branch}  ·  {item.display_title}  ·  {item.event}  {item.created_at[: 9]}'
  endif
  return {text: badge[0] .. '  ' .. text, style: badge[1], item: item}
enddef

def EditWorkflow(repo: string, workflow: dict<any>): void
  if repo !=# localRepo || workflow.path !~# '^\.github/workflows/[^/]\+\.ya\?ml$'
    echomsg 'No local workflow for this selection. Use o to open GitHub.'
    return
  endif
  ui.Request(['git', 'rev-parse', '--show-toplevel'], (root) => {
    var file: string = trim(root) .. '/' .. workflow.path
    if !filereadable(file) || !win_gotoid(origin)
      ui.Message('Workflow unavailable in this checkout · r refresh')
      return
    endif
    ui.Close()
    execute (&modified && !&hidden ? 'split ' : 'edit ') .. fnameescape(file)
  })
enddef

def Log(repo: string, task: dict<any>): void
  def Show(data: string): void
    if !win_gotoid(origin)
      ui.Close()
      return
    endif
    ui.Close()
    botright new
    setlocal buftype=nofile bufhidden=wipe noswapfile nomodeline nowrap
    setline(1, empty(data) ? ['No log output'] : split(data, '\n'))
    setlocal nomodifiable nomodified
    nnoremap <silent> <buffer> q <Cmd>close<CR>
  enddef
  ui.Request(['gh', 'run', 'view', '--repo', repo, '--job', string(task.id), '--log'], Show)
enddef

def Browser(repo: string, level: string, item: dict<any>): void
  var args: list<string> = level == Level.Workflows ? ['workflow', 'view', string(item.id)]
    : level == Level.Runs ? ['run', 'view', string(item.id)]
    : ['run', 'view', '--job', string(item.id)]
  ui.Run(['gh'] + args + ['--repo', repo, '--web'], (err, _) => {
    if !empty(err)
      echomsg err
    endif
  })
enddef

# A mutation requires an explicit Y on a separate page. Never repeat it on
# refresh or stop it when the user closes the picker.
def ConfirmRun(repo: string, run: dict<any>, retry: bool): void
  var prompt: string = retry ? 'Rerun failed jobs' : 'Cancel run'
  var args: list<string> = retry ? ['rerun', string(run.id), '--failed'] : ['cancel', string(run.id)]
  def Handle(key: string, _: dict<any>): void
    if key ==# 'Y'
      ui.Close()
      ui.Run(['gh', 'run'] + args + ['--repo', repo], (err, _) => {
        echomsg empty(err) ? $'{prompt} requested for {repo} #{run.run_number}' : err
      })
    elseif key ==# 'n'
      ui.Back()
    endif
  enddef
  ui.Push($'{repo}  ›  #{run.run_number}', () => ui.Rows([
    {text: prompt .. '?  Y confirm   n back', style: 'WarningMsg'},
    {text: run.display_title},
  ]), Handle, ['Y          Confirm', 'n          Go back'])
enddef

def Browse(repo: string, level: string, workflow: dict<any> = {}, run: dict<any> = {}, task: dict<any> = {}, num: number = 1): void
  var title: string = repo .. '  ›  '
  var endpoint: string
  var field: string
  if level == Level.Workflows
    title ..= 'Workflows'
    endpoint = 'workflows'
    field = 'workflows'
  elseif level == Level.Runs
    title ..= workflow.name
    endpoint = $'workflows/{workflow.id}/runs'
    field = 'workflow_runs'
  elseif level == Level.Jobs
    title ..= $'#{run.run_number}  ›  Jobs'
    endpoint = $'runs/{run.id}/jobs'
    field = 'jobs'
  else
    title ..= $'#{run.run_number}  ›  {task.name}'
  endif
  var first: bool = true
  def Steps(data: dict<any>): void
    ui.Rows(mapnew(data.steps, (_, item) => Row(level, item)), 'No steps · L job log')
  enddef
  def Load(): void
    if level == Level.Steps
      if first
        first = false
        Steps(task)
      else
        ui.Json(['api', $'repos/{repo}/actions/jobs/{task.id}'], Steps)
      endif
      return
    endif
    ui.Json(['api', $'repos/{repo}/actions/{endpoint}?per_page=50&page={num}'], (data) => {
      var rows: list<dict<any>> = mapnew(data[field], (_, item) => Row(level, item))
      if data.total_count > num * 50
        rows->add({text: 'Next page →', more: true, style: 'Special'})
      endif
      ui.Rows(rows, 'No ' .. tolower(level) .. ' · r refresh   R repositories')
    })
  enddef
  def Handle(key: string, row: dict<any>): void
    if key ==# 'R'
      ui.Repositories((name) => Browse(name, Level.Workflows))
      return
    endif
    if has_key(row, 'more') && key ==# 'enter'
      Browse(repo, level, workflow, run, task, num + 1)
      return
    endif
    var item: dict<any> = level == Level.Steps ? task : get(row, 'item', {})
    if empty(item)
      return
    endif
    if key ==# 'o' || key ==# "\<C-O>"
      Browser(repo, level, item)
    elseif level == Level.Runs && (key ==# 'C' || key ==# 'F')
      ConfirmRun(repo, item, key ==# 'F')
    elseif key ==# 'y'
      setreg('"', item.html_url)
      echomsg 'Copied ' .. item.html_url
    elseif key ==# 'w' || key ==# 'gf'
      EditWorkflow(repo, level == Level.Workflows ? item : workflow)
    elseif key ==# 'L' && (level == Level.Jobs || level == Level.Steps)
      Log(repo, item)
    elseif key ==# 'enter'
      if level == Level.Workflows
        Browse(repo, Level.Runs, item)
      elseif level == Level.Runs
        Browse(repo, Level.Jobs, workflow, item)
      elseif level == Level.Jobs
        Browse(repo, Level.Steps, workflow, run, item)
      else
        Log(repo, task)
      endif
    endif
  enddef
  ui.Push(title, Load, Handle, TIPS)
enddef

export def OpenPopup(repo: string = ''): void
  if ui.Active() && empty(repo)
    ui.Close()
    return
  endif
  if !empty(repo) && repo !=# '*' && !ui.ValidRepo(repo)
    echoerr 'Use :GithubActions [OWNER/REPO] or :GithubActions *'
    return
  endif
  origin = win_getid()
  localRepo = ''
  ui.Open('GitHub Actions', get(g:, 'github_actions_window_size', 76), get(g:, 'github_actions_window_side', 'center'))
  if repo ==# '*'
    ui.Repositories((name) => Browse(name, Level.Workflows))
  elseif !empty(repo)
    Browse(repo, Level.Workflows)
  else
    BrowseLocal()
  endif
enddef

def BrowseLocal(): void
  def Load(): void
    ui.Json(['repo', 'view', '--json', 'nameWithOwner'], (data) => {
      ui.Reset()
      localRepo = data.nameWithOwner
      Browse(localRepo, Level.Workflows)
    })
  enddef
  ui.Push('Current repository · R repositories', Load, (key, _) => {
    if key ==# 'R'
      ui.Repositories((name) => Browse(name, Level.Workflows))
    endif
  }, TIPS)
enddef
