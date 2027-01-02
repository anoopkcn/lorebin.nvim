if exists('b:current_syntax')
  finish
endif

syntax match lorebinTree /[│├└─]\+/
syntax match lorebinId /\v<%([a-z0-9-]+\/)?%([acdps]-)?%(\l*\d)@=[0-9a-hjkmnp-tv-z]{12,}>\/@!/
syntax match lorebinId /\v<%([a-z0-9-]+\/)?%([acdps]-)?[0-9a-hjkmnp-tv-z]{12,}\ze +\[\l/ nextgroup=lorebinType,lorebinHint skipwhite
syntax match lorebinId /\v^ *\zs%([a-z0-9_-]+\.)+[a-z0-9_-]+\ze \[\l+\]/ nextgroup=lorebinType skipwhite
syntax match lorebinType /\[[^]]*\]/ contained nextgroup=lorebinTitle
syntax match lorebinHint /\[shared task\].*/ contained contains=lorebinSlug
syntax match lorebinTitle /.*/ contained contains=lorebinSlug

syntax match lorebinSlug / · \zs[a-z0-9-]\+$/ contained
syntax match lorebinSlug /\v^%2l%(\u[a-z ]* · )?\zs[a-z0-9-]+$/
syntax match lorebinSlug /\%#=1\v%(^  Slug +)@<=[a-z0-9-]+$/

syntax match lorebinAction /^- ACTION: .*/
syntax match lorebinLabel /\v^  \zs\u\l*%( \l+)*\ze {2,}%17v\S/
syntax match lorebinLabel /\v^  \zs%(Superseded by|Omitted lines|Conflicts with|Earlier record)\ze /
syntax match lorebinLabel /\v^\u\l*%( \l+)*\ze {2,}%13v\S/
syntax match lorebinReview /\v^%(Review|Needs review)$/
syntax match lorebinHint /\v^%(Inbox|Records) \zs%(\d+ \l+ · .*|empty)$/
syntax match lorebinHint /\v^%(\d+ more>|Not shown: |Created \d|To read one, run |Run '|Choose an open task ).*/
syntax match lorebinHint /\v^No %(open|matching|relevant|recorded) .*\.$/
syntax match lorebinHint /\v^%(This|Neither|None of these) results? has \l+ recorded check\.$/

syntax match lorebinOption /\v^ {2,}\zs--?\a.{-}\ze {2,}\S/
syntax match lorebinOption /\v^  \zs\l+\ze {2,}\u/

highlight default link lorebinId Function
highlight default link lorebinSlug Function
highlight default link lorebinOption Function
highlight default link lorebinType Special
highlight default link lorebinReview WarningMsg
highlight default link lorebinLabel Comment
highlight default link lorebinHint Comment
highlight default link lorebinTree NonText

let b:current_syntax = 'lorebin'
