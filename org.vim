" Org outlines for Vim. Loaded after Vim's stock Org filetype plugin.
let s:heading = '^\*\+\ze\%(\s\|$\)'
let s:states = ['', 'TODO', 'DOIN', 'WAIT', 'DONE']

function! s:Depth(text) abort
  return strlen(matchstr(a:text, s:heading))
endfunction

" A new fold starts even when two consecutive headings have the same depth.
function! s:Fold(lnum) abort
  let depth = s:Depth(getline(a:lnum))
  return depth ? '>' . depth : '='
endfunction

function! s:FoldHeading(lnum, depth) abort
  let text = strpart(getline(a:lnum), a:depth - 1)
  return trim(substitute(text, '\t', ' ', 'g'), '', 2)
endfunction

function! s:FoldText() abort
  let depth = s:Depth(getline(v:foldstart))
  return repeat('  ', depth - 1) . s:FoldHeading(v:foldstart, depth) . '…'
endfunction

" Vim gives a closed fold a single highlight. Overlay just the visible
" heading with its usual colors, leaving the ellipsis and gutter to Vim.
function! s:FoldLabel(win, lnum, row, depth) abort
  let offset = a:win.textoff + 2 * (a:depth - 1)
  let width = a:win.width - offset
  if width <= 0
    return
  endif
  let text = s:FoldHeading(a:lnum, a:depth)
  let col = a:win.wincol + offset
  let key = string([a:win.winid, a:lnum, text, col, width])
  if has_key(t:org_labels, key)
    let id = remove(t:org_labels, key)
    let pos = popup_getpos(id)
    if !empty(pos)
      if pos.line != a:row
        call popup_move(id, {'line': a:row})
      endif
      let t:org_visible[key] = id
      return
    endif
  endif

  let group = ['OrgTop', 'OrgBranch', 'OrgDetail'][min([a:depth, 3]) - 1]
  let id = popup_create(text, {'line': a:row, 'col': col, 'maxwidth': width,
        \ 'highlight': group, 'fixed': 1, 'wrap': 0, 'zindex': 1})
  let state = matchstr(text, '^\*\s\+\zs\S\+')
  if index(s:states, state) > 0
    call win_execute(id, "call matchadd('Org" . state . "', '^\\*\\s\\+\\zs" . state . "')")
  endif
  let t:org_visible[key] = id
endfunction

function! s:DrawFoldLabels() abort
  let win = getwininfo(win_getid())[0]
  let lnum = win.topline
  while lnum <= win.botline
    let last = foldclosedend(lnum)
    if last < 0
      let lnum += 1
      continue
    endif
    let depth = s:Depth(getline(lnum))
    let row = screenpos(win.winid, lnum, 1).row
    if depth && row
      call s:FoldLabel(win, lnum, row, depth)
    endif
    let lnum = last + 1
  endwhile
endfunction

function! s:SyncFoldLabels() abort
  if !exists('b:org_listener') && empty(get(t:, 'org_labels', {}))
    return
  endif
  let t:org_labels = get(t:, 'org_labels', {})
  let t:org_visible = {}
  for winid in gettabinfo(tabpagenr())[0].windows
    " Let Vim show the selection in Visual mode.
    if winid == win_getid() && mode() =~# '^[vV\x16]'
      continue
    endif
    if getwinvar(winid, '&filetype') ==# 'org'
      call win_execute(winid, 'call ' . expand('<SID>') . 'DrawFoldLabels()')
    endif
  endfor
  for id in values(t:org_labels)
    call popup_close(id)
  endfor
  let t:org_labels = t:org_visible
  unlet t:org_visible
endfunction

" Let clicks and wheel events reach the fold underneath the label.
function! s:FoldMouse() abort
  let id = getmousepos().winid
  if index(values(t:org_labels), id) >= 0
    call popup_close(id)
  endif
endfunction

function! s:ToggleNode() abort
  if foldclosed('.') >= 0
    normal! zo
    return
  endif
  let start = search(s:heading, 'bcnW')
  if !start || start == line('$')
    return
  endif
  " A heading with no content has nothing to hide. Leave its parent open.
  let next = s:Depth(getline(start + 1))
  if next && next <= s:Depth(getline(start))
    return
  endif
  normal! zc
endfunction

function! s:ToggleAll() abort
  if &l:foldlevel
    normal! zM
  else
    normal! zR
  endif
endfunction

function! s:CurrentNode() abort
  let closed = foldclosed('.')
  return closed < 0 ? search(s:heading, 'bcnW') : closed
endfunction

" Skip notes and descendants, stopping at a sibling or a parent's boundary.
function! s:Boundary(start, depth, direction) abort
  let lnum = a:start + a:direction
  while lnum >= 1 && lnum <= line('$')
    let level = s:Depth(getline(lnum))
    if level && level <= a:depth
      break
    endif
    let lnum += a:direction
  endwhile
  return lnum
endfunction

function! s:GoToParent() abort
  let start = s:CurrentNode()
  let depth = s:Depth(getline(start))
  if depth > 1
    let parent = s:Boundary(start, depth - 1, -1)
    if parent > 0
      call cursor(parent, 1)
    endif
  endif
endfunction

" :move can reopen folds at the end of a parent. Remember their new rows.
function! s:ClosedFolds(first, last, shift) abort
  let closed = []
  let lnum = a:first
  while lnum <= a:last
    let end = foldclosedend(lnum)
    if end >= 0
      call add(closed, lnum + a:shift)
      let lnum = end + 1
    else
      let lnum += 1
    endif
  endwhile
  return closed
endfunction

function! s:MoveNode(direction) abort
  let start = s:CurrentNode()
  if !start
    return
  endif
  let depth = s:Depth(getline(start))
  let sibling = s:Boundary(start, depth, a:direction)
  if s:Depth(getline(sibling)) != depth
    return
  endif

  let first = min([start, sibling])
  let second = max([start, sibling])
  let last = s:Boundary(second, depth, 1) - 1
  let down = last - second + 1
  let up = first - second
  let closed = s:ClosedFolds(first, second - 1, down)
        \ + s:ClosedFolds(second, last, up)

  " Swap the adjacent subtrees in one undo step, keeping the cursor in place
  " relative to the selected heading.
  let pos = getcurpos()
  silent execute first . ',' . (second - 1) . 'move ' . last
  for lnum in closed
    if foldclosed(lnum) < 0
      execute lnum . 'foldclose'
    endif
  endfor
  call cursor(pos[1] + (a:direction > 0 ? down : up), pos[2])
endfunction

function! s:NewChild() abort
  let parent = s:CurrentNode()
  let depth = parent ? s:Depth(getline(parent)) : 0
  let marker = repeat('*', depth + 1) . ' '

  " Keep the parent's notes above its first child.
  let last = parent ? parent : line('.')
  while last < line('$') && !s:Depth(getline(last + 1))
    let last += 1
  endwhile
  if last == line('.') && empty(getline(last))
    call setline(last, marker)
    let child = last
  else
    call append(last, marker)
    let child = last + 1
  endif
  call cursor(child, strlen(marker) + 1)
  normal! zv
  startinsert!
endfunction

function! s:CycleState(direction) abort
  " After zM or zc the cursor can still be on a hidden descendant.
  let closed = foldclosed('.')
  let lnum = closed < 0 ? line('.') : closed
  let text = getline(lnum)
  let depth = s:Depth(text)
  if !depth
    return
  endif
  let prefix = matchstr(text, '^\*\+\s*')
  let title = strpart(text, strlen(prefix))
  let word = matchstr(title, '^\S\+')
  let current = index(s:states, word)
  if current > 0
    let title = substitute(title, '^\S\+\s*', '', '')
  else
    let current = 0
  endif
  let state = s:states[(current + a:direction + len(s:states)) % len(s:states)]
  let parts = filter([state, title], '!empty(v:val)')
  if strlen(prefix) == depth
    let prefix .= ' '
  endif
  call setline(lnum, prefix . join(parts, ' '))
endfunction

" Body lines inherit the previous line's depth. Read the existing padding
" so editing a long section doesn't require scanning back to its heading.
function! s:BodyDepth(buf, lnum) abort
  let padding = prop_list(a:lnum, {'bufnr': a:buf, 'types': ['OrgIndent']})
  return empty(padding) ? 0 : strlen(padding[0].text) / 2
endfunction

" Vim draws the virtual indent on an empty line but leaves the cursor at
" column one. Offset it while waiting for input, then clear the offset before
" Vim can turn it into real spaces (including on a bracketed paste).
function! s:AlignCursor() abort
  if mode() ==# 'i' && empty(getline('.'))
    call listener_flush()
    call cursor([line('.'), 1, 2 * s:BodyDepth(bufnr(), line('.'))])
  endif
endfunction

function! s:ResetCursor() abort
  if mode() ==# 'i' && empty(getline('.'))
    call cursor([line('.'), 1, 0])
  endif
endfunction

" Org-indent-mode: each level adds two display cells. Leave the file alone.
function! s:Indent(buf, start, end, added, changes) abort
  let last = a:end + a:added - 1
  let depth = 0
  let previous = a:start - 1
  if previous > 0
    let depth = s:Depth(getbufline(a:buf, previous)[0])
    if !depth
      let depth = s:BodyDepth(a:buf, previous)
    endif
  endif

  let props = {'type': 'OrgIndent', 'bufnr': a:buf}
  let lnum = a:start
  while 1
    let lines = getbufline(a:buf, lnum)
    if empty(lines)
      break
    endif
    let level = s:Depth(lines[0])
    " Stop once the unchanged part of the outline is aligned again.
    if lnum > last && (level || s:BodyDepth(a:buf, lnum) == depth)
      break
    endif
    if level
      let depth = level
    endif
    let width = level ? level - 1 : depth
    call prop_remove(extend({'all': 1}, props), lnum)
    if width > 0
      call prop_add(lnum, 1, extend({'text': repeat('  ', width)}, props))
    endif
    let lnum += 1
  endwhile
endfunction

function! s:Colors() abort
  if &background ==# 'light'
    highlight OrgTop    cterm=bold ctermfg=30  gui=bold guifg=#007575
    highlight OrgBranch cterm=bold ctermfg=25  gui=bold guifg=#225ca0
    highlight OrgDetail cterm=bold ctermfg=97  gui=bold guifg=#80549d
    highlight OrgTODO   cterm=bold ctermfg=160 gui=bold guifg=#b32841
    highlight OrgDOIN   cterm=bold ctermfg=100 gui=bold guifg=#886700
    highlight OrgWAIT   cterm=bold ctermfg=130 gui=bold guifg=#a55116
    highlight OrgDONE   cterm=bold ctermfg=28  gui=bold guifg=#297143
  else
    highlight OrgTop    cterm=bold ctermfg=80  gui=bold guifg=#68d8cf
    highlight OrgBranch cterm=bold ctermfg=111 gui=bold guifg=#88baff
    highlight OrgDetail cterm=bold ctermfg=183 gui=bold guifg=#c5a6fa
    highlight OrgTODO   cterm=bold ctermfg=210 gui=bold guifg=#ff878c
    highlight OrgDOIN   cterm=bold ctermfg=221 gui=bold guifg=#ffda75
    highlight OrgWAIT   cterm=bold ctermfg=215 gui=bold guifg=#ffac66
    highlight OrgDONE   cterm=bold ctermfg=114 gui=bold guifg=#8cd98c
  endif
endfunction

function! s:Syntax() abort
  syntax match OrgTop    /^\*\%(\s.*\)\?$/ contains=OrgStars,OrgTODO,OrgDOIN,OrgWAIT,OrgDONE
  syntax match OrgBranch /^\*\*\%(\s.*\)\?$/ contains=OrgStars,OrgTODO,OrgDOIN,OrgWAIT,OrgDONE
  syntax match OrgDetail /^\*\{3,}\%(\s.*\)\?$/ contains=OrgStars,OrgTODO,OrgDOIN,OrgWAIT,OrgDONE
  syntax match OrgStars /\%2c\*\+/ contained conceal
  for state in s:states[1:]
    execute 'syntax match Org' . state . ' /\C\%(^\*\+\s\+\)\@<=' . state . '\ze\%(\s\|$\)/ contained'
  endfor
endfunction

call s:Colors()
call s:Syntax()
augroup OrgOutline
  autocmd!
  if has('popupwin')
    autocmd SafeState * call <SID>SyncFoldLabels()
    if exists('##KeyInputPre')
      autocmd KeyInputPre * if exists('t:org_labels') && keytrans(v:char) =~# 'Mouse\|ScrollWheel' | call <SID>FoldMouse() | endif
    endif
  endif
  autocmd ColorScheme * call <SID>Colors()
  autocmd OptionSet background call <SID>Colors()
  autocmd Syntax org call <SID>Syntax()
augroup END

augroup OrgCursor
  autocmd SafeState <buffer> call <SID>AlignCursor()
  if exists('##KeyInputPre')
    autocmd KeyInputPre <buffer> call <SID>ResetCursor()
  else
    autocmd InsertCharPre <buffer> call <SID>ResetCursor()
  endif
augroup END

setlocal virtualedit=insert
setlocal foldmethod=expr foldenable foldminlines=1
" The stock Org plugin treats a top-level star as a list marker and inserts
" real spaces after Enter. Body indentation is already provided visually.
setlocal comments-=fb:*
let &l:foldexpr = expand('<SID>') . 'Fold(v:lnum)'
let &l:foldtext = expand('<SID>') . 'FoldText()'
setlocal conceallevel=2 concealcursor=nc

call prop_type_add('OrgIndent', {'bufnr': bufnr()})
call s:Indent(bufnr(), 1, line('$') + 1, 0, [])
let b:org_listener = listener_add(function('s:Indent'))

nnoremap <silent><buffer> <Tab> :<C-U>call <SID>ToggleNode()<CR>
nnoremap <silent><buffer> <S-Tab> :<C-U>call <SID>ToggleAll()<CR>
nnoremap <silent><buffer> <S-Left> :<C-U>call <SID>CycleState(1)<CR>
nnoremap <silent><buffer> <S-Right> :<C-U>call <SID>CycleState(-1)<CR>
nnoremap <silent><buffer> <M-Left> <Cmd>call <SID>GoToParent()<CR>
inoremap <silent><buffer> <M-Left> <C-G>u<Cmd>call <SID>GoToParent()<CR>
" macOS terminals can send Option+Left as Meta-b (word back).
nmap <silent><buffer> <M-b> <M-Left>
imap <silent><buffer> <M-b> <M-Left>
nnoremap <silent><buffer> <M-S-Up> <Cmd>call <SID>MoveNode(-1)<CR>
nnoremap <silent><buffer> <M-S-Down> <Cmd>call <SID>MoveNode(1)<CR>
inoremap <silent><buffer> <M-S-Up> <C-G>u<Cmd>call <SID>MoveNode(-1)<CR>
inoremap <silent><buffer> <M-S-Down> <C-G>u<Cmd>call <SID>MoveNode(1)<CR>
nnoremap <silent><buffer> <M-CR> <Cmd>call <SID>NewChild()<CR>
inoremap <silent><buffer> <M-CR> <C-G>u<Cmd>call <SID>NewChild()<CR>
" Some terminals encode Option+Return as Escape followed by Return.
nmap <silent><buffer> <Esc><CR> <M-CR>
imap <silent><buffer> <Esc><CR> <M-CR>

function! s:Undo() abort
  autocmd! OrgCursor * <buffer>
  call listener_remove(b:org_listener)
  unlet b:org_listener
  " Reloading the file can discard its local property types before cleanup.
  if !empty(prop_type_get('OrgIndent', {'bufnr': bufnr()}))
    call prop_remove({'type': 'OrgIndent', 'all': 1})
    call prop_type_delete('OrgIndent', {'bufnr': bufnr()})
  endif
  setlocal foldmethod< foldexpr< foldtext< foldenable< foldminlines<
  setlocal conceallevel< concealcursor< virtualedit<
  nunmap <buffer> <Tab>
  nunmap <buffer> <S-Tab>
  nunmap <buffer> <S-Left>
  nunmap <buffer> <S-Right>
  nunmap <buffer> <M-Left>
  iunmap <buffer> <M-Left>
  nunmap <buffer> <M-b>
  iunmap <buffer> <M-b>
  nunmap <buffer> <M-S-Up>
  nunmap <buffer> <M-S-Down>
  iunmap <buffer> <M-S-Up>
  iunmap <buffer> <M-S-Down>
  nunmap <buffer> <M-CR>
  iunmap <buffer> <M-CR>
  nunmap <buffer> <Esc><CR>
  iunmap <buffer> <Esc><CR>
endfunction

let b:undo_ftplugin = get(b:, 'undo_ftplugin', '') . '|call ' . expand('<SID>') . 'Undo()'
