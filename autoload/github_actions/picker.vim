vim9script

# Standalone picker for gh subcommands. Each plugin ships its own copy under
# its autoload namespace, so installations can be upgraded independently.
var win: number = 0
var product: string
var cwd: string
var page: dict<any>
var history: list<dict<any>>
var visible: list<dict<any>>
var pending: job
var generation: number = 0
var searching: bool = false
var notice: string
var width: number
var afterG: bool = false

export def Active(): bool
  return win > 0 && !empty(popup_getpos(win))
enddef

def Stop(): void
  generation += 1
  if job_status(pending) ==# 'run'
    job_stop(pending)
  endif
enddef

def Closed(id: number, result: any): void
  if id == win
    win = 0
    Stop()
    history = []
    page = {}
    visible = []
  endif
enddef

export def Close(): void
  if Active()
    popup_close(win)
  endif
enddef

# Wait for both EOF and exit. Either callback can arrive first, and gh can
# split JSON across arbitrary channel chunks.
export def Run(argv: list<string>, Done: func, dir: string = '', stdin: string = ''): job
  if !executable(argv[0])
    Done('Install ' .. argv[0] .. ' and check your PATH', '')
    return null_job
  endif
  var out: list<string> = []
  var err: list<string> = []
  var exited: bool = false
  var closed: bool = false
  var status: number = -1
  def Finish(): void
    if closed && exited
      var problem: string = trim(join(err, ''))
      Done(status == 0 ? '' : (empty(problem) ? $'{argv[0]} exited with {status}' : problem), join(out, ''))
    endif
  enddef
  def Exit(j: job, code: number): void
    status = code
    exited = true
    Finish()
  enddef
  def EOF(ch: channel): void
    closed = true
    Finish()
  enddef
  var task: job = job_start(argv, {
    cwd: empty(dir) ? getcwd() : dir,
    env: {GH_PROMPT_DISABLED: '1', GH_PAGER: 'cat', NO_COLOR: '1'},
    mode: 'raw', out_cb: (_, data) => add(out, data),
    err_cb: (_, data) => add(err, data), exit_cb: Exit, close_cb: EOF,
  })
  if job_status(task) ==# 'fail'
    Done('Could not start ' .. argv[0], '')
  else
    if !empty(stdin)
      ch_sendraw(task, stdin)
    endif
    ch_close_in(task)
  endif
  return task
enddef

def Clean(s: string): string
  return substitute(s, '[[:cntrl:]]', ' ', 'g')
enddef

def Clip(s: string): string
  if strdisplaywidth(s) <= width
    return s
  endif
  var short: string = strcharpart(s, 0, width - 1)
  while strdisplaywidth(short) >= width
    short = strcharpart(short, 0, strchars(short) - 1)
  endwhile
  return short .. '…'
enddef

def Select(pos: number): void
  if !empty(visible)
    page.pos = (pos + len(visible)) % len(visible)
    win_execute(win, $'call cursor({page.pos + 2}, 1)')
  endif
enddef

def Line(s: string, style: string): dict<any>
  var text: string = Clip(Clean(s))
  return {text: text, props: [{col: 1, length: strlen(text), type: style}]}
enddef

def Draw(): void
  visible = empty(page.query) ? page.rows : matchfuzzy(page.rows, page.query, {key: 'text'})
  var header: string = page.title
  if searching || !empty(page.query)
    header = '/ ' .. page.query .. (searching ? '▏' : '') .. '   ·   ' .. page.title
  endif
  var lines: list<dict<any>> = [Line(header, 'Title')]
  if !empty(notice)
    visible = []
    lines->add(Line(notice, 'WarningMsg'))
  elseif empty(visible)
    lines->add(Line(empty(page.rows) ? page.empty : 'No matches', 'Comment'))
  else
    for i in range(len(visible))
      var row: dict<any> = visible[i]
      var prefix: string = i < 9 ? $'{i + 1}  ' : '   '
      lines->add(Line(prefix .. row.text, get(row, 'style', 'Normal')))
    endfor
  endif
  popup_settext(win, lines)
  popup_setoptions(win, {cursorline: !empty(visible),
    title: ' ' .. product .. '  ·  ' .. (searching ? 'Enter apply   Esc clear' : '/ find   ? keys   q close') .. ' '})
  Select(page.pos)
enddef

export def Message(msg: string): void
  notice = msg
  Draw()
enddef

export def Rows(rows: list<dict<any>>, emptyText: string = 'Nothing here yet'): void
  notice = ''
  page.rows = rows
  page.empty = emptyText
  Draw()
enddef

export def Request(argv: list<string>, Done: func): void
  Stop()
  var ticket: number = generation
  Message('Loading…')
  pending = Run(argv, (err, data) => {
    if ticket != generation || !Active()
      return
    endif
    if !empty(err)
      Message('r retry · ' .. err)
      echomsg product .. ' · ' .. Clean(err)
      return
    endif
    Done(data)
  }, cwd)
enddef

export def Json(args: list<string>, Done: func): void
  Request(['gh'] + args, (data) => {
    var result: any
    try
      result = json_decode(data)
      if type(result) != v:t_list && type(result) != v:t_dict
        throw 'Expected an object or array'
      endif
    catch
      Message('Invalid gh response · r retry')
      return
    endtry
    try
      Done(result)
    catch /E\(716\|715\|714\|1013\|1001\):/
      Message('Unexpected gh response · r retry')
      echomsg v:exception
    endtry
  })
enddef

export def Reset(): void
  page = {}
  history = []
enddef

export def Push(title: string, Load: func, Handle: func, help: list<string>): void
  Stop()
  if !empty(page)
    history->add(page)
  endif
  page = {title: title, load: Load, handle: Handle, help: help,
    pos: 0, query: '', rows: [], empty: 'Nothing here yet'}
  searching = false
  Load()
enddef

export def Back(): void
  if !empty(history)
    Stop()
    page = remove(history, -1)
    notice = ''
    searching = false
    if empty(page.rows)
      page.load()
    else
      Draw()
    endif
  endif
enddef

def Help(): void
  var tips: list<string> = page.help + [
    'j/k  ↑/↓   Move     gg/G First/last',
    '1–9        Open numbered item',
    '/          Fuzzy find     Esc  Clear',
    'r          Refresh        q    Close',
    'h or BS    Back           ?    Toggle help',
  ]
  Push('Keys', () => Rows(mapnew(tips, (_, s) => ({text: s}))),
    (key, _) => Back(), [])
enddef

export def Filter(id: number, key: string): bool
  if id != win
    return false
  endif
  var prefixed: bool = afterG
  afterG = !searching && key ==# 'g'
  if searching
    if key ==# "\<Esc>"
      page.query = ''
      searching = false
    elseif key ==# "\<CR>"
      searching = false
    elseif key ==# "\<BS>" || key ==# "\<C-H>"
      page.query = strcharpart(page.query, 0, strchars(page.query) - 1)
    elseif key ==# "\<C-U>"
      page.query = ''
    elseif key =~# '^[[:print:]]$'
      page.query ..= key
    endif
    page.pos = 0
    Draw()
    return true
  endif
  if key ==# "\<Esc>" && !empty(page.query)
    page.query = ''
    page.pos = 0
    Draw()
  elseif index(['q', "\<Esc>", "\<C-C>"], key) >= 0
    Close()
  elseif index(['h', "\<Left>", "\<BS>", "\<C-H>"], key) >= 0
    Back()
  elseif key ==# 'r'
    page.load()
  elseif key ==# '?'
    if empty(page.help)
      Back()
    else
      Help()
    endif
  elseif key ==# '/' && empty(notice)
    searching = true
    Draw()
  elseif index(['j', "\<Down>", "\<ScrollWheelDown>"], key) >= 0
    Select(page.pos + 1)
  elseif index(['k', "\<Up>", "\<ScrollWheelUp>"], key) >= 0
    Select(page.pos - 1)
  elseif prefixed && (key ==# 'f' || key ==# 'g')
    if key ==# 'f' && !empty(visible)
      page.handle('gf', visible[page.pos])
    else
      Select(0)
    endif
  elseif key ==# 'G'
    Select(-1)
  elseif key ==# "\<LeftMouse>" || key ==# "\<2-LeftMouse>"
    var mouse: dict<number> = getmousepos()
    if mouse.winid != win
      Close()
    elseif mouse.line >= 2 && mouse.line <= len(visible) + 1
      Select(mouse.line - 2)
      if key ==# "\<2-LeftMouse>"
        page.handle('enter', visible[page.pos])
      endif
    endif
  elseif key =~# '^[1-9]$'
    if str2nr(key) <= len(visible)
      Select(str2nr(key) - 1)
      page.handle('enter', visible[page.pos])
    endif
  else
    var action: string = index(["\<CR>", ' ', 'l', "\<Right>"], key) >= 0 ? 'enter' : key
    page.handle(action, empty(visible) ? {} : visible[page.pos])
  endif
  return true
enddef

export def Open(name: string, size: number, side: string): void
  Close()
  cwd = getcwd()
  afterG = false
  product = name
  width = max([12, min([size, &columns - 8])])
  var opts: dict<any> = {
    border: [], padding: [0, 1, 0, 1], mapping: false, wrap: false,
    minwidth: width, maxwidth: width, maxheight: max([2, &lines - 6]),
    pos: 'center', drag: true, close: 'button', filter: Filter, callback: Closed,
  }
  if side ==# 'left' || side ==# 'right'
    opts.pos = side ==# 'left' ? 'topleft' : 'topright'
    opts.line = 2
    opts.col = side ==# 'left' ? 1 : &columns
  endif
  win = popup_create('', opts)
  for style in ['Title', 'Normal', 'Comment', 'WarningMsg', 'MoreMsg', 'ErrorMsg', 'Special']
    var group: string = 'GithubPicker' .. style
    execute 'highlight default link ' .. group .. ' ' .. style
    prop_type_add(style, {bufnr: winbufnr(win), highlight: group, combine: true})
  endfor
enddef

export def ValidRepo(repo: string): bool
  return repo =~# '^[a-zA-Z0-9_][a-zA-Z0-9_-]*/[a-zA-Z0-9_.-]\+$' && repo !~# '/\.\.\=$'
enddef

export def Repositories(Choose: func, num: number = 1): void
  var path: string = $'user/repos?sort=pushed&per_page=100&page={num}'
  def Load(): void
    Json(['api', path], (repos) => {
      var rows: list<dict<any>> = mapnew(repos, (_, repo) => ({text: repo.full_name}))
      if len(rows) == 100
        rows->add({text: 'Next 100 repositories →', more: true, style: 'Special'})
      endif
      Rows(rows, 'No more repositories · h back')
    })
  enddef
  def Handle(key: string, row: dict<any>): void
    if key ==# 'enter' && !empty(row)
      if has_key(row, 'more')
        Repositories(Choose, num + 1)
      else
        Choose(row.text)
      endif
    endif
  enddef
  Push($'Repositories  ·  page {num}', Load, Handle, ['Enter      Select repository'])
enddef
