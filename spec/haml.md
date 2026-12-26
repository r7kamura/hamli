# Haml

Each example shows a template and its rendered HTML or the errors reported by the parser.
Each valid example includes the syntax tree produced by Hamli.

## Implicit div

### Haml

```haml
.notice Hello
```

### Syntax tree

```text
Document
  Tag "div"
    Class ".notice"
    Text "Hello"
```

### HTML

```html
<div class="notice">Hello</div>
```

## Nested tags

### Haml

```haml
%article
  %h2 Hello
```

### Syntax tree

```text
Document
  Tag "article"
    Tag "h2"
      Text "Hello"
```

### HTML

```html
<article>
<h2>Hello</h2>
</article>
```

## Escaping a local variable

### Haml

```haml
%p= greeting
```

### Local variables

```json
{"greeting":"A & B"}
```

### Syntax tree

```text
Document
  Tag "p"
    Output "= greeting"
```

### HTML

```html
<p>A &amp; B</p>
```

## Unclosed object reference

### Haml

```haml
%p[user
```

### Parse errors

```text
unclosed object reference
```

## A div

### Haml

```haml
%div
```

### Syntax tree

```text
Document
  Tag "div"
```

### HTML

```html
<div></div>
```

## Inline text

### Haml

```haml
%div Hello world
```

### Syntax tree

```text
Document
  Tag "div"
    Text "Hello world"
```

### HTML

```html
<div>Hello world</div>
```

## Nested divs

### Haml

```haml
%div
  %div
```

### Syntax tree

```text
Document
  Tag "div"
    Tag "div"
```

### HTML

```html
<div>
<div></div>
</div>
```

## A slash in inline text

### Haml

```haml
%p /docs
```

### Syntax tree

```text
Document
  Tag "p"
    Text "/docs"
```

### HTML

```html
<p>/docs</p>
```

## Inline Ruby output

### Haml

```haml
%div= title
```

### Local variables

```json
{"title":"News & events"}
```

### Syntax tree

```text
Document
  Tag "div"
    Output "= title"
```

### HTML

```html
<div>News &amp; events</div>
```

## Whitespace control and nested output

### Haml

```haml
%p<>
  = greeting
```

### Local variables

```json
{"greeting":"Hello"}
```

### Syntax tree

```text
Document
  Tag "p"
    Output "= greeting"
```

### HTML (no trailing newline)

```html
<p>Hello</p>
```

## Escaped inline output

### Haml

```haml
%p&= title
```

### Local variables

```json
{"title":"News & events"}
```

### Syntax tree

```text
Document
  Tag "p"
    Output "&= title"
```

### HTML

```html
<p>News &amp; events</p>
```

## Unescaped inline output

### Haml

```haml
%p!= title
```

### Local variables

```json
{"title":"News & events"}
```

### Syntax tree

```text
Document
  Tag "p"
    Output "!= title"
```

### HTML

```html
<p>News & events</p>
```

## A nested Haml comment

### Haml

```haml
%div
  -# Hidden note
```

### Syntax tree

```text
Document
  Tag "div"
    HamlComment "-# Hidden note"
```

### HTML

```html
<div>
</div>
```

## Inline interpolated text

### Haml

```haml
%p== Hello
```

### Syntax tree

```text
Document
  Tag "p"
    Text "Hello"
```

### HTML

```html
<p>Hello</p>
```

## A space before the equals sign

### Haml

```haml
%p = total
```

### Syntax tree

```text
Document
  Tag "p"
    Text "= total"
```

### HTML

```html
<p>= total</p>
```

## An implicit div and id

### Haml

```haml
#navigation
```

### Syntax tree

```text
Document
  Tag "div"
    Id "#navigation"
```

### HTML

```html
<div id="navigation"></div>
```

## An implicit div and class

### Haml

```haml
.card
```

### Syntax tree

```text
Document
  Tag "div"
    Class ".card"
```

### HTML

```html
<div class="card"></div>
```

## Class and id shortcuts

### Haml

```haml
.card#featured
```

### Syntax tree

```text
Document
  Tag "div"
    Class ".card"
    Id "#featured"
```

### HTML

```html
<div class="card" id="featured"></div>
```

## A hash attribute

### Haml

```haml
%a{ :href => url }
```

### Local variables

```json
{"url":"/docs"}
```

### Syntax tree

```text
Document
  Tag "a"
    HashAttributes "{ :href => url }"
```

### HTML

```html
<a href="/docs"></a>
```

## A nested attribute hash

### Haml

```haml
%div{ :data => { key => value } }
```

### Local variables

```json
{"key":"theme","value":"dark"}
```

### Syntax tree

```text
Document
  Tag "div"
    HashAttributes "{ :data => { key => value } }"
```

### HTML

```html
<div data-theme="dark"></div>
```

## A multiline attribute hash

### Haml

```haml
%a{ :href => url,
    :title => label }
```

### Local variables

```json
{"url":"/docs","label":"Documentation"}
```

### Syntax tree

```text
Document
  Tag "a"
    HashAttributes "{ :href => url,\n    :title => label }"
```

### HTML

```html
<a href="/docs" title="Documentation"></a>
```

## A boolean HTML attribute

### Haml

```haml
%div(custom)
```

### Syntax tree

```text
Document
  Tag "div"
    HtmlAttributes "(custom)"
      HtmlAttribute "custom"
```

### HTML

```html
<div custom="true"></div>
```

## A local variable attribute

### Haml

```haml
%a(href=url)
```

### Local variables

```json
{"url":"/docs"}
```

### Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(href=url)"
      HtmlAttribute "href"
        RubyExpression "url"
```

### HTML

```html
<a href="/docs"></a>
```

## Two HTML attributes

### Haml

```haml
%a(href=url title=label)
```

### Local variables

```json
{"url":"/docs","label":"Documentation"}
```

### Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(href=url title=label)"
      HtmlAttribute "href"
        RubyExpression "url"
      HtmlAttribute "title"
        RubyExpression "label"
```

### HTML

```html
<a href="/docs" title="Documentation"></a>
```

## Multiline HTML attributes

### Haml

```haml
%a(href=url
   title=label)
```

### Local variables

```json
{"url":"/docs","label":"Documentation"}
```

### Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(href=url\n   title=label)"
      HtmlAttribute "href"
        RubyExpression "url"
      HtmlAttribute "title"
        RubyExpression "label"
```

### HTML

```html
<a href="/docs" title="Documentation"></a>
```

## A quoted attribute

### Haml

```haml
%a(href="/docs")
```

### Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(href=\"/docs\")"
      HtmlAttribute "href"
        String "\"/docs\""
```

### HTML

```html
<a href="/docs"></a>
```

## Single quotes around HTML attribute values

### Haml

```haml
%a(href="/docs")
```

### Options

```json
{"attr_quote":"'"}
```

### Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(href=\"/docs\")"
      HtmlAttribute "href"
        String "\"/docs\""
```

### HTML

```html
<a href='/docs'></a>
```

## A closing brace inside a quoted attribute

### Haml

```haml
%div(@click.stop="}")
```

### Syntax tree

```text
Document
  Tag "div"
    HtmlAttributes "(@click.stop=\"}\")"
      HtmlAttribute "@click.stop"
        String "\"}\""
```

### HTML

```html
<div @click.stop="}"></div>
```

## A Ruby expression

### Haml

```haml
= greeting
```

### Local variables

```json
{"greeting":"Hello"}
```

### Syntax tree

```text
Document
  Output "= greeting"
```

### HTML

```html
Hello
```

## Escaped output

### Haml

```haml
&= title
```

### Local variables

```json
{"title":"Books & games"}
```

### Syntax tree

```text
Document
  Output "&= title"
```

### HTML

```html
Books &amp; games
```

## Unescaped output

### Haml

```haml
!= title
```

### Local variables

```json
{"title":"Books & games"}
```

### Syntax tree

```text
Document
  Output "!= title"
```

### HTML

```html
Books & games
```

## Preserved output

### Haml

```haml
~ snippet
```

### Local variables

```json
{"snippet":"<pre>first\nsecond</pre>"}
```

### Syntax tree

```text
Document
  Output "~ snippet"
```

### HTML

```html
&lt;pre&gt;first
second&lt;/pre&gt;
```

## A silent script

### Haml

```haml
- greeting
```

### Local variables

```json
{"greeting":"Hello"}
```

### Syntax tree

```text
Document
  Control "- greeting"
```

### HTML

```html
```

## Continued Ruby followed by output

### Haml

```haml
- total = subtotal + |
  tax |
= total
```

### Local variables

```json
{"subtotal":10,"tax":2}
```

### Syntax tree

```text
Document
  Control "- total = subtotal + tax"
  Output "= total"
```

### HTML

```html
12
```

## An inline HTML comment

### Haml

```haml
/ Main navigation
```

### Syntax tree

```text
Document
  HtmlComment "/ Main navigation"
```

### HTML

```html
<!-- Main navigation -->
```

## A nested tag

### Haml

```haml
/
  %div Preview
```

### Syntax tree

```text
Document
  HtmlComment "/"
    Tag "div"
      Text "Preview"
```

### HTML

```html
<!--
<div>Preview</div>
-->
```

## A conditional comment

### Haml

```haml
/[if IE]
  %div Legacy browser
```

### Syntax tree

```text
Document
  HtmlComment "/[if IE]"
    Tag "div"
      Text "Legacy browser"
```

### HTML

```html
<!--[if IE]>
<div>Legacy browser</div>
<![endif]-->
```

## An inline Haml comment

### Haml

```haml
-# Internal note
```

### Syntax tree

```text
Document
  HamlComment "-# Internal note"
```

### HTML

```html
```

## An indented Haml comment

### Haml

```haml
-#
  Draft
    Not published
```

### Syntax tree

```text
Document
  HamlComment "-#\n  Draft\n    Not published"
```

### HTML

```html
```

## Plain JavaScript

### Haml

```haml
:javascript
  showMenu();
```

### Syntax tree

```text
Document
  Filter "javascript"
```

### HTML

```html
<script>
  showMenu();
</script>
```

## Plain text

### Haml

```haml
Hello
```

### Syntax tree

```text
Document
  Text "Hello"
```

### HTML

```html
Hello
```

## An explicit text marker

### Haml

```haml
== Hello
```

### Syntax tree

```text
Document
  Text "Hello"
```

### HTML

```html
Hello
```

## Interpolation followed by text

### Haml

```haml
#{greeting} Ruby
```

### Local variables

```json
{"greeting":"Hello"}
```

### Syntax tree

```text
Document
  InterpolatedText "\#{greeting} Ruby"
    Interpolation "\#{greeting}"
```

### HTML

```html
Hello Ruby
```

## Interpolation after a leading backslash

### Haml

```haml
\#{greeting}
```

### Local variables

```json
{"greeting":"Hello"}
```

### Syntax tree

```text
Document
  InterpolatedText "\#{greeting}"
    Interpolation "\#{greeting}"
```

### HTML

```html
Hello
```

## A local named like an internal variable

### Haml

```haml
- _hamli_attribute_0 = 'en'
%a{title: name, lang: _hamli_attribute_0}
= _hamli_attribute_0
```

### Local variables

```json
{"name":"x"}
```

### Syntax tree

```text
Document
  Control "- _hamli_attribute_0 = 'en'"
  Tag "a"
    HashAttributes "{title: name, lang: _hamli_attribute_0}"
  Output "= _hamli_attribute_0"
```

### HTML

```html
<a lang="en" title="x"></a>
en
```

## Nested tags and untrusted output

### Haml

```haml
%ul
  - items.each do |item|
    %li.row{title: item}= item
```

### Local variables

```json
{"items":["<&"]}
```

### Syntax tree

```text
Document
  Tag "ul"
    Control "- items.each do |item|"
      Tag "li"
        Class ".row"
        HashAttributes "{title: item}"
        Output "= item"
```

### HTML

```html
<ul>
<li class="row" title="&lt;&amp;">&lt;&amp;</li>
</ul>
```

## Whitespace control across branches

### Haml

```haml
- if true
  a
- else
  b
%br>
c
```

### Syntax tree

```text
Document
  Control "- if true"
    Text "a"
  Control "- else"
    Text "b"
  Tag "br"
  Text "c"
```

### HTML

```html
a<br>c
```

## Interpolation inside a compact tag

### Haml

```haml
%div<
  hello
  #{name}!
  world
```

### Local variables

```json
{"name":"Ruby"}
```

### Syntax tree

```text
Document
  Tag "div"
    Text "hello"
    InterpolatedText "\#{name}!"
      Interpolation "\#{name}"
    Text "world"
```

### HTML

```html
<div>hello
Ruby!world</div>
```

## A duplicated attribute name

### Haml

```haml
%a{'aria-a': 2, aria: {a: 1}}
```

### Syntax tree

```text
Document
  Tag "a"
    HashAttributes "{'aria-a': 2, aria: {a: 1}}"
```

### HTML

```html
<a aria-a="1" aria-a="2"></a>
```

## False and nil class and id values

### Haml

```haml
%p{class: false, id: nil}
```

### Syntax tree

```text
Document
  Tag "p"
    HashAttributes "{class: false, id: nil}"
```

### HTML

```html
<p class="" id=""></p>
```

## False boolean and ordinary attributes

### Haml

```haml
%div{custom: false, nomodule: false, pubdate: false, scoped: false, seamless: false, sortable: false, truespeed: false, typemustmatch: false}
```

### Syntax tree

```text
Document
  Tag "div"
    HashAttributes "{custom: false, nomodule: false, pubdate: false, scoped: false, seamless: false, sortable: false, truespeed: false, typemustmatch: false}"
```

### HTML

```html
<div custom="false" nomodule="false"></div>
```

## A dynamic HTML attribute

### Haml

```haml
%p(title="Hi #{name}")
```

### Local variables

```json
{"name":"<&"}
```

### Syntax tree

```text
Document
  Tag "p"
    HtmlAttributes "(title=\"Hi \#{name}\")"
      HtmlAttribute "title"
        InterpolatedString "\"Hi \#{name}\""
          Interpolation "\#{name}"
```

### HTML

```html
<p title="Hi &lt;&amp;"></p>
```

## Single-quoted attribute values

### Haml

```haml
%a(title='Hi #{name}'){alt: 'Hi #{name}'}
```

### Local variables

```json
{"name":"Alice"}
```

### Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(title='Hi \#{name}')"
      HtmlAttribute "title"
        InterpolatedString "'Hi \#{name}'"
          Interpolation "\#{name}"
    HashAttributes "{alt: 'Hi \#{name}'}"
```

### HTML

```html
<a alt="Hi #{name}" title="Hi Alice"></a>
```

## Escaped interpolation and literal backslashes

### Haml

```haml
%a(title='あ "Hi" it\'s \#{name} \\#{name} &')
```

### Local variables

```json
{"name":"<"}
```

### Syntax tree

```text
Document
  Tag "a"
    HtmlAttributes "(title='あ \"Hi\" it\\'s \\\#{name} \\\\\#{name} &')"
      HtmlAttribute "title"
        InterpolatedString "'あ \"Hi\" it\\'s \\\#{name} \\\\\#{name} &'"
          Interpolation "\#{name}"
```

### HTML

```html
<a title="あ &quot;Hi&quot; it&#39;s #{name} \&lt; &amp;"></a>
```

## A continued attribute string

### Haml

```haml
%div{title: "hello
  world #{name}"}
```

### Local variables

```json
{"name":"<&"}
```

### Syntax tree

```text
Document
  Tag "div"
    HashAttributes "{title: \"hello\n  world \#{name}\"}"
```

### HTML

```html
<div title="hello
world &lt;&amp;"></div>
```

## Overlapping id and data names

### Haml

```haml
%p{id: 'k', data: {a: value, a_b: 1}}
```

### Local variables

```json
{"value":"x"}
```

### Syntax tree

```text
Document
  Tag "p"
    HashAttributes "{id: 'k', data: {a: value, a_b: 1}}"
```

### HTML

```html
<p data-a="x" data-a-b="1" id="k"></p>
```

## Shorthand and computed attributes

### Haml

```haml
.box{props}
```

### Local variables

```json
{"props":{"class":["box","large"]}}
```

### Syntax tree

```text
Document
  Tag "div"
    Class ".box"
    HashAttributes "{props}"
```

### HTML

```html
<div class="box large"></div>
```

## An attribute name starting with a hash

### Haml

```haml
%p(#foo=name)
```

### Local variables

```json
{"name":"<&"}
```

### Syntax tree

```text
Document
  Tag "p"
    HtmlAttributes "(#foo=name)"
      HtmlAttribute "#foo"
        RubyExpression "name"
```

### HTML

```html
<p #foo="&lt;&amp;"></p>
```

## Rescue and ensure inside an output block

### Haml

```haml
= 1.times do
  - raise 'error'
- rescue
  recovered
- ensure
  done
%p after
```

### Syntax tree

```text
Document
  Output "= 1.times do"
    Control "- raise 'error'"
  Control "- rescue"
    Text "recovered"
  Control "- ensure"
    Text "done"
  Tag "p"
    Text "after"
```

### HTML

```html
1<p>after</p>
```

## An empty else

### Haml

```haml
- if false
  a
- else
b
```

### Syntax tree

```text
Document
  Control "- if false"
    Text "a"
  Control "- else"
  Text "b"
```

### HTML

```html
b
```

## Ruby assignments and LF line endings

### Haml

```haml
:ruby
  x = 42
  line = __LINE__
= x
= line
= __LINE__
```

### Syntax tree

```text
Document
  Filter "ruby"
  Output "= x"
  Output "= line"
  Output "= __LINE__"
```

### HTML

```html
42
3
6
```

## Multiline plain text and LF line endings

### Haml

```haml
:plain
  a#{1 +
    __LINE__}b
= __LINE__
```

### Syntax tree

```text
Document
  Filter "plain"
    Interpolation "\#{1 +\n    __LINE__}"
  Output "= __LINE__"
```

### HTML

```html
a4b

4
```

## Skipped blank lines

Hamli reports the original line numbers inside the filters. Haml 7.5.2 reports 1 and 5 instead of 3 and 6.

### Haml

```haml
:preserve

  #{__LINE__}
:javascript

  #{__LINE__}
= __LINE__
```

### Syntax tree

```text
Document
  Filter "preserve"
    Interpolation "\#{__LINE__}"
  Filter "javascript"
    Interpolation "\#{__LINE__}"
  Output "= __LINE__"
```

### HTML

```html
3&#x000A;
<script>
  6
</script>
7
```

## A template literal in a second JavaScript filter

### Haml

```haml
:javascript
 void 0;
:javascript
   const text = `a
   b`;
```

### Syntax tree

```text
Document
  Filter "javascript"
  Filter "javascript"
```

### HTML

```html
<script>
  void 0;
</script>
<script>
    const text = `a
    b`;
</script>
```

## Nested JavaScript

### Haml

```haml
%div
  :javascript
    if (ok) {
      run();
    }
```

### Syntax tree

```text
Document
  Tag "div"
    Filter "javascript"
```

### HTML

```html
<div>
<script>
  if (ok) {
    run();
  }
</script>
</div>
```

## A multiline JavaScript interpolation

### Haml

```haml
:javascript
  x = #{[1,
    2].size};
```

### Syntax tree

```text
Document
  Filter "javascript"
    Interpolation "\#{[1,\n    2].size}"
```

### HTML

```html
<script>
  x = 2;
</script>
```

## Multiline expressions in an escaped filter

### Haml

```haml
:escaped
  <#{[1,
    2].join('&')}>
```

### Syntax tree

```text
Document
  Filter "escaped"
    Interpolation "\#{[1,\n    2].join('&')}"
```

### HTML

```html
&lt;1&amp;2&gt;
```

## Escaped and unescaped occurrences of the same expression

### Haml

```haml
:plain
  \#{1} #{1}
```

### Syntax tree

```text
Document
  Filter "plain"
    Interpolation "\#{1}"
```

### HTML

```html
#{1} 1

```

## An empty plain filter before a multiline expression

### Haml

```haml
:plain
= { :a => "Bar",      |
    :b => "Baz" }[:a] |
```

### Syntax tree

```text
Document
  Filter "plain"
  Output "= { :a => \"Bar\",      :b => \"Baz\" }[:a]"
```

### HTML

```html

Bar
```

## An empty plain filter between preformatted lines

### Haml

```haml
%pre
  Foo
  :plain
  Bar
```

### Syntax tree

```text
Document
  Tag "pre"
    Text "Foo"
    Filter "plain"
    Text "Bar"
```

### HTML

```html
<pre>Foo

Bar</pre>
```

## Line numbers across a Ruby filter

### Haml

```haml
:ruby
  line = __LINE__
= line
= __LINE__
```

### Syntax tree

```text
Document
  Filter "ruby"
  Output "= line"
  Output "= __LINE__"
```

### HTML

```html
2
4
```

## An HTML5 doctype

### Haml

```haml
!!! 5
```

### Syntax tree

```text
Document
  Doctype "!!! 5"
```

### HTML

```html
<!DOCTYPE html>
```

## Multiple lines inside code

### Haml

```haml
%code
  a
  b
```

### Syntax tree

```text
Document
  Tag "code"
    Text "a"
    Text "b"
```

### HTML

```html
<code>a
b</code>
```

## Quotes in a literal

### Haml

```haml
= "'>\""
```

### Syntax tree

```text
Document
  Output "= \"'>\\\"\""
```

### HTML

```html
&#39;&gt;&quot;
```

## Interpolated text

### Haml

```haml
%p Hello #{name}
```

### Local variables

```json
{"name":"<Ruby>"}
```

### Syntax tree

```text
Document
  Tag "p"
    InterpolatedText "Hello \#{name}"
      Interpolation "\#{name}"
```

### HTML

```html
<p>Hello &lt;Ruby&gt;</p>
```

## A trimmed tag in else and LF line endings

### Haml

```haml
- if true
  A
- else
  %b> B
```

### Syntax tree

```text
Document
  Control "- if true"
    Text "A"
  Control "- else"
    Tag "b"
      Text "B"
```

### HTML

```html
A
```

## A conditional inside pre and LF line endings

### Haml

```haml
%pre
  A
  - if true
    B
  C
```

### Syntax tree

```text
Document
  Tag "pre"
    Text "A"
    Control "- if true"
      Text "B"
    Text "C"
```

### HTML

```html
<pre>A
BC</pre>
```

## An empty else inside textarea and LF line endings

### Haml

```haml
%textarea
  - if true
    B
  - else
    -# empty
  C
```

### Syntax tree

```text
Document
  Tag "textarea"
    Control "- if true"
      Text "B"
    Control "- else"
      HamlComment "-# empty"
    Text "C"
```

### HTML

```html
<textarea>B
C</textarea>
```

## A conditional inside another branch and LF line endings

### Haml

```haml
%pre
  - if true
    - if true
      B
    - else
      D
  - else
    E
  C
```

### Syntax tree

```text
Document
  Tag "pre"
    Control "- if true"
      Control "- if true"
        Text "B"
      Control "- else"
        Text "D"
    Control "- else"
      Text "E"
    Text "C"
```

### HTML

```html
<pre>B
C</pre>
```

## A final branch inside a compact tag and LF line endings

### Haml

```haml
%span<
  - if false
    A
  - else
    B
  C
```

### Syntax tree

```text
Document
  Tag "span"
    Control "- if false"
      Text "A"
    Control "- else"
      Text "B"
    Text "C"
```

### HTML

```html
<span>BC</span>
```

## A loop inside pre and LF line endings

### Haml

```haml
%pre
  - 2.times do
    %i B
  C
```

### Syntax tree

```text
Document
  Tag "pre"
    Control "- 2.times do"
      Tag "i"
        Text "B"
    Text "C"
```

### HTML

```html
<pre><i>B</i><i>B</i>C</pre>
```

## A skipped loop inside pre and LF line endings

### Haml

```haml
%pre
  A
  - 0.times do
    B
  C
```

### Syntax tree

```text
Document
  Tag "pre"
    Text "A"
    Control "- 0.times do"
      Text "B"
    Text "C"
```

### HTML

```html
<pre>A
C</pre>
```

## Pipe-continued hash attributes

### Haml

```haml
%input{ |
  type: "checkbox" |
} |
%hr
```

### Syntax tree

```text
Document
  Tag "input"
    HashAttributes "{ |\n  type: \"checkbox\" |\n}"
  Tag "hr"
```

### HTML

```html
<input type="checkbox">
<hr>
```

## Ruby operators and block parameters in multiline attributes

Hamli accepts this block parameter list. Haml 7.5.2 raises a Ruby syntax error.

### Haml

```haml
%p{title: [1].map { |x |
  x |
  2 }.first || 0}
```

### Syntax tree

```text
Document
  Tag "p"
    HashAttributes "{title: [1].map { |x |\n  x |\n  2 }.first || 0}"
```

### HTML

```html
<p title="3"></p>
```

## Trailing whitespace in joined inline text

### Haml

```haml
%p a |
  b |
```

### Syntax tree

```text
Document
  Tag "p"
    Text "a |\n  b |"
```

### HTML

```html
<p>a b</p>
```

## Literal pipes and block parameters

### Haml

```haml
a|
- [1].each do |x |
  = x
```

### Syntax tree

```text
Document
  Text "a|"
  Control "- [1].each do |x |"
    Output "= x"
```

### HTML

```html
a|
1
```

## Pipe-terminated Ruby followed by text

### Haml

```haml
= 'a' +  |
  'b' + |
  'c' |
'd'
```

### Syntax tree

```text
Document
  Output "= 'a' +  'b' + 'c'"
  Text "'d'"
```

### HTML

```html
abc
'd'
```

## Line numbers after multiline attributes in a branch

### Haml

```haml
- if true
  %p{a: 1 + 1,
    b: 2 + 2}
  = __LINE__
```

### Syntax tree

```text
Document
  Control "- if true"
    Tag "p"
      HashAttributes "{a: 1 + 1,\n    b: 2 + 2}"
    Output "= __LINE__"
```

### HTML

```html
<p a="2" b="4"></p>
4
```

## A disabled button

### Haml

```haml
%button(disabled)
```

### Syntax tree

```text
Document
  Tag "button"
    HtmlAttributes "(disabled)"
      HtmlAttribute "disabled"
```

### HTML

```html
<button disabled></button>
```

## An explicit slash on a void element

### Haml

```haml
%br/
```

### Syntax tree

```text
Document
  Tag "br"
```

### HTML

```html
<br>
```

## Escaping a leading percent sign

### Haml

```haml
\%article
```

### Syntax tree

```text
Document
  Text "%article"
```

### HTML

```html
%article
```

## A boolean attribute controlled by a local

### Haml

```haml
%input(checked=selected)
```

### Local variables

```json
{"selected":true}
```

### Syntax tree

```text
Document
  Tag "input"
    HtmlAttributes "(checked=selected)"
      HtmlAttribute "checked"
        RubyExpression "selected"
```

### HTML

```html
<input checked>
```
