vim9script

execute 'set rtp^=. columns=100 lines=32'
setenv('PATH', getcwd() .. '/tests:' .. getenv('PATH'))
runtime plugin/github_actions.vim

def Lines(): list<string>
  return getbufline(winbufnr(popup_list()[0]), 1, '$')
enddef

def Await(pattern: string): void
  for i in range(200)
    sleep 10m
    if join(Lines()) =~# pattern
      return
    endif
  endfor
  throw $'Timed out waiting for {pattern} in {Lines()}'
enddef

def Press(keys: string): void
  feedkeys(keys, 'xt')
enddef

GithubActions
Await('Build 1')
Press('G')
Press("\<CR>")
Await('Extra')
Press('hggjy')
assert_equal('https://example.com/lint', getreg('"'))
Press('/lintpa')
assert_equal(2, len(Lines()))
Press("\<CR>1")
Await('failure.*#89.*main')
Press('F')
Await('Rerun failed jobs')
Press('nC')
Await('Cancel run')
Press('h')
Press('y')
assert_equal('https://example.com/89', getreg('"'))
Press('l')
Await('in_progress.*Linux')
Press('1')
Await('success.*Checkout')
assert_match('failure.*Test', Lines()[2])
Press('?')
assert_match('Keys', Lines()[0])
Press('?hhh')
assert_equal(2, len(Lines()))
Press("\<Esc>2")
Await('#89')
Press('1')
Await('Linux')
Press('L')
sleep 300m
assert_equal([], popup_list())
assert_equal(['line one', 'line two'], getline(1, '$'))
assert_false(&modifiable)
Press('q')

GithubActions test/error
Await('gh auth login')
Press('R')
Await('org/other')
Press('2')
Await('No workflows')
Press('q')
GithubActions test/bad
Await('Invalid gh response')
GithubActions test/slow
GithubActionsToggle
assert_equal([], popup_list())
GithubActions *
Await('org/other')
Press('1')
Await('Build 1')
sleep 300m
assert_match('Build 1', Lines()[1])
Press('q')

GithubActions
Await('Build 1')
Press('jgf')
sleep 300m
assert_equal('lint.yml', expand('%:t'))
assert_equal([], popup_list())

if !empty(v:errors)
  for error in v:errors
    echomsg error
  endfor
  cquit
endif
qa!
