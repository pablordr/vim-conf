set nocompatible
set encoding=utf-8
set autoread
set hidden
set clipboard=unnamed
set nobackup
set nowritebackup
set noswapfile
set noerrorbells
set visualbell
set t_vb=
set shortmess+=F
set updatetime=1000

set autoindent
set smartindent
set expandtab
set smarttab
set tabstop=2
set shiftwidth=2
set backspace=eol,start,indent

set ignorecase
set smartcase
set hlsearch
set showmatch

set wrap
set textwidth=79
set formatoptions=qrn1

set wildmenu
set wildoptions+=pum
set wildmode=full
set wildcharm=<Tab>

set ruler
set number
set ttyfast
set t_Co=256
set ttymouse=sgr
set mouse=a
set splitbelow
set splitright
set laststatus=2
set noshowmode

set fillchars=eob:\ 
set fillchars+=fold:\ 
set fillchars+=vert:│
set listchars=tab:»\»,eol:¬,space:·

let g:ruby_fold = 1
let g:ruby_foldable_groups = 'def class module do begin case if for << __END__'
let g:sh_fold_enabled = 7

syntax on
filetype plugin indent on

let s:grey = {
      \ 'dark':  {'cterm': '235', 'gui': '#262626'},
      \ 'light': {'cterm': '253', 'gui': '#dadada'},
      \ }

function! s:Hi(group, spec) abort
  let l:grey = s:grey[&background]
  let l:spec = substitute(a:spec, '\V{greygui}', l:grey.gui, 'g')
  let l:spec = substitute(l:spec, '\V{grey}', l:grey.cterm, 'g')
  execute 'highlight ' . a:group . ' ' . l:spec
endfunction

function! s:ApplyHighlights() abort
  if &background ==# 'light'
    call s:Hi('StatusLine',   'cterm=NONE ctermfg=238 ctermbg={grey} gui=NONE guifg=#444444 guibg={greygui}')
    call s:Hi('StatusLineNC', 'cterm=NONE ctermfg=245 ctermbg={grey} gui=NONE guifg=#8a8a8a guibg={greygui}')
    highlight LineNr ctermfg=246
    highlight TabLine ctermfg=238 ctermbg=253
    highlight TabLineSel ctermfg=15 ctermbg=241
    highlight TabLineFill cterm=underline ctermfg=black ctermbg=255
    highlight StatuslineGit cterm=NONE ctermfg=238 ctermbg=252 gui=NONE guifg=#444444 guibg=#d0d0d0
    highlight StatuslinePosition cterm=NONE ctermfg=238 ctermbg=250 gui=NONE guifg=#444444 guibg=#bcbcbc
  else
    call s:Hi('StatusLine',   'cterm=NONE ctermfg=248 ctermbg={grey} gui=NONE guifg=#a8a8a8 guibg={greygui}')
    call s:Hi('StatusLineNC', 'cterm=NONE ctermfg=243 ctermbg={grey} gui=NONE guifg=#767676 guibg={greygui}')
    highlight LineNr ctermfg=237
    highlight TabLine ctermfg=white ctermbg=233
    highlight TabLineSel ctermfg=0 ctermbg=244
    highlight TabLineFill cterm=underline ctermfg=white ctermbg=black
    highlight StatuslineGit cterm=NONE ctermfg=223 ctermbg=238 gui=NONE guifg=#ffd7af guibg=#444444
    highlight StatuslinePosition cterm=NONE ctermfg=252 ctermbg=237 gui=NONE guifg=#d0d0d0 guibg=#3a3a3a
  endif

  call s:Hi('VertSplit',    'cterm=NONE ctermfg={grey} ctermbg={grey} gui=NONE guifg={greygui} guibg={greygui}')
  call s:Hi('CursorLine',   'term=NONE cterm=NONE ctermbg={grey} gui=NONE guibg={greygui}')
  call s:Hi('netrwTreeBar', 'cterm=NONE ctermfg={grey} ctermbg=NONE gui=NONE guifg={greygui} guibg=NONE')

  highlight Folded ctermbg=NONE ctermfg=6
  highlight StatuslineMode cterm=bold ctermfg=16 ctermbg=107 gui=bold guifg=#1c1c1c guibg=#87af5f
  highlight StatuslineClock cterm=bold ctermfg=16 ctermbg=110 gui=bold guifg=#1c1c1c guibg=#87afd7
endfunction

function! s:TerminalBackground() abort
  let l:rgb = matchlist(v:termrbgresp, 'rgb:\(\x\+\)/\(\x\+\)/\(\x\+\)')
  if empty(l:rgb)
    return ''
  endif
  let l:channels = map(l:rgb[1:3], 'str2nr(strpart(v:val, 0, 2), 16)')
  let l:luma = (l:channels[0] * 299 + l:channels[1] * 587 + l:channels[2] * 114) / 1000
  return l:luma < 128 ? 'dark' : 'light'
endfunction

function! s:WantedBackground() abort
  let l:wanted = s:TerminalBackground()
  if !empty(l:wanted)
    return l:wanted
  endif
  if !has('gui_running') && !empty(get(s:, 'remembered_background', ''))
    return s:remembered_background
  endif
  if has('macunix')
    return system('defaults read -g AppleInterfaceStyle 2>/dev/null') =~? 'dark'
          \ ? 'dark' : 'light'
  endif
  return &background
endfunction

let s:background_cache = expand('~/.vim/last-background')

function! s:RememberBackground() abort
  if empty(s:TerminalBackground())
    return
  endif
  if get(s:, 'remembered_background', '') ==# &background
    return
  endif
  let s:remembered_background = &background
  let l:directory = fnamemodify(s:background_cache, ':h')
  if !isdirectory(l:directory)
    silent! call mkdir(l:directory, 'p')
  endif
  silent! call writefile([&background], s:background_cache)
endfunction

function! s:RecallBackground() abort
  if !filereadable(s:background_cache)
    return
  endif
  let l:remembered = get(readfile(s:background_cache), 0, '')
  if l:remembered !=# 'dark' && l:remembered !=# 'light'
    return
  endif
  let s:remembered_background = l:remembered
  let &background = l:remembered
endfunction

function! s:SyncBackground() abort
  let l:wanted = s:WantedBackground()
  if &background !=# l:wanted
    let &background = l:wanted
  else
    call s:ApplyHighlights()
  endif
  call s:RememberBackground()
endfunction

function! s:AdoptBackground(retries, timer) abort
  if empty(v:termrbgresp) && a:retries > 0
    call timer_start(150, function('s:AdoptBackground', [a:retries - 1]))
    return
  endif
  call s:SyncBackground()
endfunction

if !has('gui_running') && empty(&t_RB)
      \ && (!empty($TMUX) || &term =~# '^\%(tmux\|screen\)')
  let &t_RB = "\<Esc>]11;?\<Esc>\\"
endif

function! s:RefreshBackground() abort
  if has('gui_running') || empty(&t_RB) || !exists('*echoraw')
    call s:SyncBackground()
    return
  endif
  call echoraw(&t_RB)
  call timer_start(100, function('s:AdoptBackground', [3]))
endfunction

call s:RecallBackground()
call s:ApplyHighlights()

augroup Appearance
  autocmd!
  autocmd VimEnter,FocusGained * call <SID>RefreshBackground()
  autocmd TermResponseAll background call <SID>SyncBackground()
  autocmd OptionSet background call <SID>ApplyHighlights()
  autocmd ColorScheme * call <SID>ApplyHighlights()
augroup END

let &statusline = '%#StatuslineMode# %{StatuslineMode()} %#StatuslineGit#%{StatuslineGit()}%#StatusLine# %<%{expand("%:~:.")} %h%m%r%=%#StatuslinePosition# %l:%c %#StatuslineClock# %{strftime("%H:%M")} '

function! s:Warn(message) abort
  echohl ErrorMsg
  echomsg a:message
  echohl None
endfunction

function! StatuslineMode() abort
  let l:mode = mode(1)
  if l:mode =~# '^n'
    return 'NORMAL'
  elseif l:mode =~# '^i'
    return 'INSERT'
  elseif l:mode =~# '^R'
    return 'REPLACE'
  elseif l:mode ==# 'v'
    return 'VISUAL'
  elseif l:mode ==# 'V'
    return 'V-LINE'
  elseif l:mode ==# "\<C-v>"
    return 'V-BLOCK'
  elseif l:mode =~# '^s'
    return 'SELECT'
  elseif l:mode =~# '^c'
    return 'COMMAND'
  elseif l:mode ==# 't'
    return 'TERMINAL'
  endif
  return toupper(l:mode)
endfunction

let s:git_info = {}

function! s:ForgetGitInfo() abort
  let s:git_info = {}
endfunction

function! s:GitInfo(directory) abort
  if has_key(s:git_info, a:directory)
    return s:git_info[a:directory]
  endif

  let l:info = {'branch': '', 'revision': ''}
  let l:git = 'git -C ' . shellescape(a:directory) . ' '
  let l:branch = systemlist(l:git . 'branch --show-current')
  if v:shell_error == 0 && !empty(l:branch)
    let l:info.branch = l:branch[0]
  endif
  let l:revision = systemlist(l:git . 'rev-parse --short HEAD')
  if v:shell_error == 0 && !empty(l:revision)
    let l:info.revision = l:revision[0]
  endif

  let s:git_info[a:directory] = l:info
  return l:info
endfunction

function! StatuslineUpdateGit() abort
  let b:statusline_git_branch = ''
  let b:statusline_git_revision = ''
  let l:directory = expand('%:p:h')
  if empty(l:directory) || !isdirectory(l:directory)
    return
  endif

  let l:info = s:GitInfo(l:directory)
  let b:statusline_git_branch = l:info.branch
  let b:statusline_git_revision = l:info.revision
endfunction

function! StatuslineGit() abort
  let l:branch = get(b:, 'statusline_git_branch', '')
  let l:revision = get(b:, 'statusline_git_revision', '')
  if empty(l:branch) && empty(l:revision)
    return ''
  endif
  let l:label = empty(l:branch) ? l:revision : l:branch
  if !empty(l:branch) && !empty(l:revision)
    let l:label .= '@' . l:revision
  endif
  return ' ' . l:label . ' '
endfunction

function! CustomFoldText() abort
  return '▶︎ ' . getline(v:foldstart) . '···'
endfunction

function! HierarchyFoldLevel(lnum) abort
  let l:line = getline(a:lnum)
  if l:line =~# '^\s*$'
    return '='
  endif

  let l:width = max([1, &l:shiftwidth])
  let l:depth = indent(a:lnum) / l:width
  let l:next = nextnonblank(a:lnum + 1)
  let l:next_depth = l:next > 0 ? indent(l:next) / l:width : 0
  if l:next_depth > l:depth
    return '>' . (l:depth + 1)
  endif
  return l:depth == 0 ? 0 : l:depth
endfunction

function! DockerfileFoldLevel(lnum) abort
  let l:line = getline(a:lnum)
  if l:line =~? '^\s*FROM\>'
    return '>1'
  endif
  let l:previous = a:lnum > 1 ? getline(a:lnum - 1) : ''
  if l:line =~# '\\\s*$' && l:previous !~# '\\\s*$'
    return '>2'
  elseif l:previous =~# '\\\s*$'
    return 2
  endif
  return a:lnum == 1 ? 0 : 1
endfunction

function! s:NetrwEntryPath() abort
  let l:word = netrw#Call('NetrwGetWord')
  if empty(l:word) || l:word =~# '/$' || l:word =~# '^\.\.\=$'
    return ''
  endif
  if get(w:, 'netrw_liststyle', 0) == 3 && exists('w:netrw_treetop')
    let l:directory = netrw#Call('NetrwTreePath', w:netrw_treetop)
  else
    let l:directory = get(b:, 'netrw_curdir', '')
  endif
  if empty(l:directory)
    return ''
  endif
  let l:path = substitute(l:directory, '/\=$', '/', '') . l:word
  return filereadable(l:path) ? l:path : ''
endfunction

function! CustomVimNetrwOpenSplit() abort
  let l:path = s:NetrwEntryPath()
  if empty(l:path)
    return
  endif
  for l:window in range(1, winnr('$'))
    if getwinvar(l:window, '&filetype') !=# 'netrw'
      execute l:window . 'wincmd w'
      break
    endif
  endfor
  execute 'vsplit ' . fnameescape(l:path)
endfunction

function! CustomVimExplorerSidebar() abort
  if &filetype !=# 'netrw' || winnr('$') != 1
    return
  endif
  let l:directory = get(b:, 'netrw_curdir', getcwd())
  enew
  execute 'Lexplore ' . fnameescape(l:directory)
  for l:buffer in range(1, bufnr('$'))
    if bufexists(l:buffer) && buflisted(l:buffer) && empty(bufname(l:buffer))
          \ && bufwinnr(l:buffer) == -1 && !getbufvar(l:buffer, '&modified')
      execute 'bwipeout ' . l:buffer
    endif
  endfor
endfunction

function! ConfigureNetrw() abort
  setlocal statusline=%#Normal# cursorline
  nmap <buffer> <Space> mf
  nmap <buffer> <leader>d md
  nnoremap <buffer> <silent> <nowait> O :call CustomVimNetrwOpenSplit()<CR>
endfunction

function! NotifyExternalFileReload() abort
  echohl WarningMsg
  echomsg 'File reloaded from disk: ' . expand('%:~:.')
  echohl None
endfunction

let s:fuzzy_menus = {}

function! s:SelectFuzzyItem(popup_id, selection) abort
  if !has_key(s:fuzzy_menus, a:popup_id)
    return
  endif

  let l:state = remove(s:fuzzy_menus, a:popup_id)
  if a:selection < 1 || a:selection > len(l:state.filtered)
    return
  endif
  call call(l:state.callback, [l:state.filtered[a:selection - 1]])
endfunction

function! s:FuzzyMenuFilter(popup_id, key) abort
  if !has_key(s:fuzzy_menus, a:popup_id)
    return popup_filter_menu(a:popup_id, a:key)
  endif
  let l:state = s:fuzzy_menus[a:popup_id]

  if l:state.mode ==# 'normal'
    if a:key ==# 'j'
      return popup_filter_menu(a:popup_id, "\<Down>")
    elseif a:key ==# 'k'
      return popup_filter_menu(a:popup_id, "\<Up>")
    elseif a:key ==# 'h'
      return popup_filter_menu(a:popup_id, "\<Esc>")
    elseif a:key ==# 'l'
      return popup_filter_menu(a:popup_id, "\<CR>")
    elseif a:key ==# 'i' || a:key ==# '/'
      let l:state.mode = 'filter'
      call popup_setoptions(a:popup_id, {'title': ' ' . l:state.title . ' [filter] '})
      return 1
    elseif a:key =~# '^[[:print:]]$'
      let l:state.mode = 'filter'
    else
      return popup_filter_menu(a:popup_id, a:key)
    endif
  elseif a:key ==# "\<Esc>"
    let l:state.mode = 'normal'
    call popup_setoptions(a:popup_id, {'title': ' ' . l:state.title . ' '})
    return 1
  endif

  if a:key ==# "\<BS>" || a:key ==# "\<C-H>"
    let l:state.query = strcharpart(
          \ l:state.query, 0, max([0, strchars(l:state.query) - 1]))
  elseif a:key ==# "\<C-U>"
    let l:state.query = ''
  elseif a:key =~# '^[[:print:]]$'
    let l:state.query .= a:key
  else
    return popup_filter_menu(a:popup_id, a:key)
  endif

  let l:state.filtered = empty(l:state.query)
        \ ? copy(l:state.entries)
        \ : matchfuzzy(l:state.entries, l:state.query, {'key': 'name'})
  let l:items = empty(l:state.filtered)
        \ ? ['  [No matches]']
        \ : map(copy(l:state.filtered), 'v:val.label')
  call popup_settext(a:popup_id, l:items)
  call popup_setoptions(a:popup_id, {
        \ 'title': empty(l:state.query)
        \   ? ' ' . l:state.title . ' [filter] '
        \   : ' ' . l:state.title . ': ' . l:state.query . ' [filter] ',
        \ })
  call win_execute(a:popup_id, 'call cursor(1, 1)')
  return 1
endfunction

function! s:OpenFuzzyMenu(entries, title, callback) abort
  if !exists('*popup_menu')
    call s:Warn('This Vim build does not support popup menus')
    return -1
  endif
  if empty(a:entries)
    echo 'No ' . tolower(a:title) . ' available'
    return -1
  endif

  let l:popup_id = popup_menu(map(copy(a:entries), 'v:val.label'), {
        \ 'title': ' ' . a:title . ' ',
        \ 'callback': function('s:SelectFuzzyItem'),
        \ 'filter': function('s:FuzzyMenuFilter'),
        \ 'maxheight': 15,
        \ 'minwidth': 32,
        \ })
  let s:fuzzy_menus[l:popup_id] = {
        \ 'entries': a:entries,
        \ 'filtered': copy(a:entries),
        \ 'query': '',
        \ 'mode': 'normal',
        \ 'title': a:title,
        \ 'callback': a:callback,
        \ }
  return l:popup_id
endfunction

function! s:SelectBuffer(entry) abort
  if bufexists(a:entry.value)
    execute 'buffer ' . a:entry.value
  endif
endfunction

function! CustomVimBufferMenu() abort
  let l:entries = []
  for l:buffer in filter(range(1, bufnr('$')), 'buflisted(v:val)')
    let l:name = bufname(l:buffer)
    let l:name = empty(l:name) ? '[No Name]' : fnamemodify(l:name, ':~:.')
    let l:current = l:buffer == bufnr('%') ? '%' : ' '
    let l:modified = getbufvar(l:buffer, '&modified') ? '+' : ' '
    call add(l:entries, {
          \ 'value': l:buffer,
          \ 'name': fnamemodify(l:name, ':t'),
          \ 'label': printf('%3d %s%s %s', l:buffer, l:current, l:modified, l:name),
          \ })
  endfor
  return s:OpenFuzzyMenu(l:entries, 'Buffers', function('s:SelectBuffer'))
endfunction

function! s:GitRoot() abort
  let l:directory = expand('%:p:h')
  if empty(l:directory) || !isdirectory(l:directory)
    let l:directory = getcwd()
  endif
  let l:result = systemlist('git -C ' . shellescape(l:directory) . ' rev-parse --show-toplevel')
  return v:shell_error == 0 && !empty(l:result) ? l:result[0] : ''
endfunction

function! s:RunGitSwitch(root, arguments, description) abort
  let l:command = 'git -C ' . shellescape(a:root) . ' switch ' . a:arguments . ' 2>&1'
  let l:output = systemlist(l:command)
  if v:shell_error != 0
    call s:Warn(empty(l:output) ? 'Git switch failed' : join(l:output, ' | '))
    return
  endif
  checktime
  call s:ForgetGitInfo()
  call StatuslineUpdateGit()
  redrawstatus
  echom a:description
endfunction

function! s:SelectGitBranch(entry) abort
  call s:RunGitSwitch(a:entry.root, shellescape(a:entry.value),
        \ 'Switched to branch ' . a:entry.value)
endfunction

function! CustomVimGitBranchMenu() abort
  let l:root = s:GitRoot()
  if empty(l:root)
    call s:Warn('Current file is not inside a Git repository')
    return -1
  endif
  let l:current = systemlist('git -C ' . shellescape(l:root) . ' branch --show-current')
  let l:current = v:shell_error == 0 && !empty(l:current) ? l:current[0] : ''
  let l:branches = systemlist('git -C ' . shellescape(l:root)
        \ . ' for-each-ref --format=' . shellescape('%(refname:short)') . ' refs/heads')
  if v:shell_error != 0
    call s:Warn('Unable to list Git branches')
    return -1
  endif
  let l:entries = []
  for l:branch in l:branches
    call add(l:entries, {
          \ 'value': l:branch,
          \ 'root': l:root,
          \ 'name': l:branch,
          \ 'label': (l:branch ==# l:current ? '* ' : '  ') . l:branch,
          \ })
  endfor
  return s:OpenFuzzyMenu(l:entries, 'Branches', function('s:SelectGitBranch'))
endfunction

function! s:SelectGitCommit(entry) abort
  call s:RunGitSwitch(a:entry.root, '--detach ' . shellescape(a:entry.value),
        \ 'Switched to commit ' . a:entry.value . ' (detached HEAD)')
endfunction

function! CustomVimGitCommitMenu() abort
  let l:root = s:GitRoot()
  if empty(l:root)
    call s:Warn('Current file is not inside a Git repository')
    return -1
  endif
  let l:commits = systemlist('git -C ' . shellescape(l:root)
        \ . ' log --all -n 200 --date=short --pretty=format:'
        \ . shellescape('%h%x09%ad%x09%s'))
  if v:shell_error != 0
    call s:Warn('Unable to list Git commits')
    return -1
  endif
  let l:entries = []
  for l:commit in l:commits
    let l:parts = split(l:commit, "\t", 1)
    if len(l:parts) >= 3
      call add(l:entries, {
            \ 'value': l:parts[0],
            \ 'root': l:root,
            \ 'name': join(l:parts, ' '),
            \ 'label': printf('%-10s %s  %s', l:parts[0], l:parts[1], join(l:parts[2:], "\t")),
            \ })
    endif
  endfor
  return s:OpenFuzzyMenu(l:entries, 'Commits', function('s:SelectGitCommit'))
endfunction

function! CustomVimCopyClaudeRef() abort
  let l:start = line("'<")
  let l:end = line("'>")
  let l:file = fnamemodify(expand('%:p'), ':.')
  let l:ref = l:start ==# l:end
        \ ? printf('@%s#%d', l:file, l:start)
        \ : printf('@%s#%d-%d', l:file, l:start, l:end)
  call system('pbcopy', l:ref)
  echom 'Copied: ' . l:ref
endfunction

let g:netrw_keepdir = 0
let g:netrw_winsize = 30
let g:netrw_banner = 0
let g:netrw_liststyle = 3

set foldtext=CustomFoldText()
set foldlevelstart=20

augroup LanguageFolding
  autocmd!
  autocmd FileType ruby,sh,bash,zsh,hcl,terraform,terraform-vars setlocal foldmethod=syntax foldtext=CustomFoldText() foldenable
  autocmd FileType eruby,yaml setlocal foldmethod=expr foldexpr=HierarchyFoldLevel(v:lnum) foldtext=CustomFoldText() foldenable
  autocmd FileType dockerfile setlocal foldmethod=expr foldexpr=DockerfileFoldLevel(v:lnum) foldtext=CustomFoldText() foldenable
augroup END

augroup ConfigFiles
  autocmd!
  autocmd FocusGained,BufEnter,CursorHold,CursorHoldI * checktime
  autocmd FileChangedShellPost * call NotifyExternalFileReload()
  autocmd FileType netrw call ConfigureNetrw()
  autocmd VimEnter * call timer_start(0, {-> CustomVimExplorerSidebar()})
  autocmd BufWritePost * if resolve(expand('<afile>:p')) ==# resolve(expand('$MYVIMRC')) | source $MYVIMRC | echom 'Reloaded ' . $MYVIMRC | endif
augroup END

augroup StatuslineGit
  autocmd!
  autocmd FocusGained * call <SID>ForgetGitInfo()
  autocmd BufEnter,BufWritePost,FocusGained * call StatuslineUpdateGit()
augroup END

command! BufferPicker call CustomVimBufferMenu()
command! GitBranchPicker call CustomVimGitBranchMenu()
command! GitCommitPicker call CustomVimGitCommitMenu()

let mapleader = ';'

nnoremap <leader>v :vsplit<CR>
nnoremap <leader>h :split<CR>
nmap <leader>z <Plug>(zoom-toggle)
nnoremap <silent> <C-L> :set hlsearch!<CR>
nnoremap <silent> <S-L> :set list!<CR>
nnoremap <silent> <C-N> :set number!<CR>
nnoremap <leader>+ :vertical resize -5<CR>
nnoremap <leader>- :vertical resize +5<CR>
nnoremap <leader>t :tabnew<CR>
nnoremap <leader>= <C-w>=
nnoremap <leader>e :Lexplore<CR>
nnoremap <silent> <leader>b :call CustomVimBufferMenu()<CR>
nnoremap <silent> <leader>g :call CustomVimGitBranchMenu()<CR>
nnoremap <silent> <leader>c :call CustomVimGitCommitMenu()<CR>
nnoremap <leader>l :if empty(&colorcolumn) \| set colorcolumn=80 \| else \| set colorcolumn= \| endif<CR>
nnoremap <leader>w :if &textwidth == 79 \| set textwidth=0 \| else \| set textwidth=79 \| endif<CR>
nnoremap <leader>r :source $MYVIMRC<CR>
nnoremap gw <C-w>w

inoremap <silent> <C-x><C-b> <C-o>:call CustomVimBufferMenu()<CR>
nnoremap <silent> <C-x><C-b> :call CustomVimBufferMenu()<CR>
inoremap <C-x>b <C-o>:buffer <Tab>
nnoremap <C-x>b :buffer <Tab>

xnoremap <silent> <leader>y :<C-u>call CustomVimCopyClaudeRef()<CR>
